#!/bin/bash
# PreToolUse 안전 hook. 위험한 git·삭제 명령은 거부하고, 운영 자원·비밀 접근으로 보이는 요청은 사용자 확인을 받는다.
# 문자열 패턴 기반 보조 장치이며 모든 우회를 막지 못한다. 실제 통제는 계정 권한·저장소 보호·CI로 한다.
# 사용: Claude Code가 stdin으로 hook JSON을 넘긴다. 결정이 없으면 아무것도 출력하지 않고 0으로 끝난다.

set -u
set -f # 인자 분리 시 *·? 가 파일 이름으로 펼쳐지지 않게 한다

input=$(cat)
command -v jq >/dev/null 2>&1 || {
  echo "guard.sh: jq가 없어 안전 검사를 수행하지 못했다" >&2
  exit 0
}

tool=$(printf '%s' "$input" | jq -r '.tool_name // empty')

deny_reasons=""
ask_reasons=""
add_deny() { deny_reasons="${deny_reasons}${deny_reasons:+; }$1"; }
add_ask() { ask_reasons="${ask_reasons}${ask_reasons:+; }$1"; }

# 비밀 파일 경로: .env(예시 파일 제외), 키·인증서, ssh·클라우드 자격 증명, 비밀 저장소
is_secret_path() {
  printf '%s' "$1" |
    sed -E 's/\.env\.(example|sample|template)//g' |
    grep -Eq '(^|[[:space:]/"'"'"'=])\.env(\.[A-Za-z0-9_-]+)?([[:space:]"'"'"';|&)]|$)|\.(pem|key|p12|pfx|jks|keystore|kdbx)([[:space:]"'"'"';|&)]|$)|(^|/)id_(rsa|ecdsa|ed25519)|(^|[[:space:]/"'"'"'~])\.ssh/|\.aws/credentials|\.netrc|(^|/)(credentials|secrets?)(\.[A-Za-z]+)?([[:space:]"'"'"';|&)]|$)'
}

check_path_tool() {
  local p
  p=$(printf '%s' "$input" | jq -r '[.tool_input.file_path, .tool_input.path, .tool_input.notebook_path] | map(select(. != null)) | join(" ")')
  [ -n "$p" ] || return 0
  if is_secret_path "$p"; then
    add_ask "비밀 파일로 보이는 경로($p)에 접근한다"
  fi
}

local_host() {
  case "$1" in
    ''|localhost|127.0.0.1|::1|0.0.0.0|host.docker.internal) return 0 ;;
    *) return 1 ;;
  esac
}

check_rm() {
  local seg="$1" args tok recursive=0 force=0 targets="" t
  args=$(printf '%s' "$seg" | sed -E 's/^[^[:space:]]*rm([[:space:]]+|$)//')
  for tok in $args; do
    case "$tok" in
      --recursive) recursive=1 ;;
      --force) force=1 ;;
      --no-preserve-root) add_deny "rm --no-preserve-root 사용" ;;
      --*) ;;
      -*)
        case "$tok" in *[rR]*) recursive=1 ;; esac
        case "$tok" in *f*) force=1 ;; esac
        ;;
      *) targets="$targets $tok" ;;
    esac
  done
  [ "$recursive" = 1 ] && [ "$force" = 1 ] || return 0
  [ -n "$targets" ] || return 0
  local project="${CLAUDE_PROJECT_DIR:-}"
  for t in $targets; do
    t=$(printf '%s' "$t" | sed -E "s/^[\"']//; s/[\"']$//")
    case "$t" in
      /|/\*|'~'|'~/'|'~/*'|\$HOME|\$HOME/|\$HOME/\*|\$\{HOME\}|\$\{HOME\}/|\$\{HOME\}/\*|.|./|./\*|..|../|../\*|\*|.git|.git/|.git/\*|docs|docs/|docs/\*|.claude|.claude/|.claude/\*)
        add_deny "rm -rf 위험 대상($t)"
        continue ;;
    esac
    if [ -n "$project" ] && { [ "$t" = "$project" ] || [ "$t" = "$project/" ]; }; then
      add_deny "rm -rf 저장소 루트($t)"
      continue
    fi
    case "$t" in
      */../*|../*|*/..) add_deny "rm -rf 상위 경로 포함($t)"; continue ;;
    esac
    # 최상위 또는 두 단계 이하 절대 경로(/Users/x, /usr/local 등)
    if printf '%s' "$t" | grep -Eq '^/[^/]+/?$|^/[^/]+/[^/]+/?$'; then
      case "$t" in
        /tmp/*|/private/tmp/*) ;;
        *) add_deny "rm -rf 시스템·홈 상위 경로($t)"; continue ;;
      esac
    fi
    case "$t" in
      /tmp/?*|/private/tmp/?*|/private/var/folders/?*|\$TMPDIR/?*|\$\{TMPDIR\}/?*) ;;
      *) add_ask "rm -rf 대상 확인 필요($t)" ;;
    esac
  done
}

check_git() {
  local seg="$1" rest sub args has_f=0 has_d=0
  rest=$(printf '%s' "$seg" | sed -E 's/^git(([[:space:]]+(-[Cc][[:space:]]+[^[:space:]]+|--[A-Za-z-]+(=[^[:space:]]+)?|-[pP]))*)[[:space:]]*//')
  sub=${rest%%[[:space:]]*}
  args=${rest#"$sub"}
  case "$sub" in
    push) add_deny "git push는 사용자가 직접 수행한다" ;;
    reset)
      printf '%s' "$args" | grep -Eq '(^|[[:space:]])--hard([[:space:]]|$)' && add_deny "git reset --hard 차단"
      ;;
    clean)
      printf '%s' "$args" | grep -Eq '(^|[[:space:]])(-[A-Za-z]*f[A-Za-z]*|--force)([[:space:]]|$)' && has_f=1
      printf '%s' "$args" | grep -Eq '(^|[[:space:]])-[A-Za-z]*d[A-Za-z]*([[:space:]]|$)' && has_d=1
      if [ "$has_f" = 1 ] && [ "$has_d" = 1 ]; then
        add_deny "git clean -fd 차단"
      elif [ "$has_f" = 1 ]; then
        add_ask "git clean -f는 추적되지 않은 파일을 지운다"
      fi
      ;;
  esac
}

check_db_client() {
  local seg="$1" host
  host=$(printf '%s' "$seg" | sed -nE 's/.*(-h[[:space:]]*|--host[=[:space:]]+)([^[:space:]]+).*/\2/p' | head -1)
  if ! local_host "$host"; then
    add_ask "원격 DB 접속으로 보인다(host=$host)"
  fi
}

check_segment() {
  local seg="$1" prog
  # 앞쪽의 sudo/env/환경변수 지정 제거
  seg=$(printf '%s' "$seg" | sed -E 's/^[[:space:]]*(((sudo|command|exec|nohup|time|env)[[:space:]]+|[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+))*//')
  [ -n "$seg" ] || return 0
  prog=${seg%%[[:space:]]*}
  case "$prog" in
    git) check_git "$seg" ;;
    rm|/bin/rm) check_rm "$seg" ;;
    mysql|mariadb|psql|mysqldump|mariadb-dump|pg_dump|pg_restore|mongo|mongosh|redis-cli|sqlcmd|sqlplus) check_db_client "$seg" ;;
    ssh|scp|sftp|kubectl|helm|aws|gcloud|az|terraform|vault|op|doppler) add_ask "원격·클라우드 운영 도구($prog) 사용" ;;
    printenv) add_ask "환경변수 전체·비밀 출력 가능(printenv)" ;;
    security)
      printf '%s' "$seg" | grep -Eq 'find-(generic|internet)-password|dump-keychain' && add_ask "키체인 비밀 조회"
      ;;
  esac
}

check_bash() {
  local cmd seg
  cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty')
  [ -n "$cmd" ] || return 0

  # 명령 전체 기준 검사
  if printf '%s' "$cmd" | grep -Eq '(^|[;&|(`[:space:]])env[[:space:]]*($|[;&|)])'; then
    add_ask "환경변수 전체 출력 가능(env)"
  fi
  if is_secret_path "$cmd"; then
    add_ask "비밀 파일로 보이는 경로를 참조한다"
  fi
  if printf '%s' "$cmd" | grep -Eq '\$\{?[A-Za-z0-9_]*(SECRET|PASSWORD|PASSWD|TOKEN|API_KEY|PRIVATE_KEY|CREDENTIAL)[A-Za-z0-9_]*'; then
    add_ask "비밀 환경변수를 참조한다"
  fi
  if printf '%s' "$cmd" | grep -Eiq '(https?|jdbc:[a-z]+|mysql|mariadb|postgres(ql)?|mongodb(\+srv)?|redis)://[^/[:space:]]*(prod|production|운영)|\b(PROD|PRODUCTION)_[A-Z0-9_]+'; then
    add_ask "운영 endpoint·설정으로 보이는 값을 참조한다"
  fi
  local url_host
  for url_host in $(printf '%s' "$cmd" | grep -Eo '(jdbc:[a-z]+|mysql|mariadb|postgres(ql)?|mongodb(\+srv)?|redis)://[^/:?[:space:]"'"'"']+' | sed -E 's#.*://##; s#.*@##'); do
    local_host "$url_host" || add_ask "원격 DB 연결 문자열($url_host)"
  done

  # 구분자(; && || | & 줄바꿈, 괄호, 명령 치환) 단위 검사
  while IFS= read -r seg; do
    check_segment "$seg"
  done <<EOF
$(printf '%s\n' "$cmd" | awk '{ gsub(/\|\||&&|[;|&()`]|\$\(/, "\n"); print }')
EOF
}

case "$tool" in
  Bash) check_bash ;;
  Read|Edit|Write|MultiEdit|NotebookEdit|Grep|Glob) check_path_tool ;;
esac

if [ -n "$deny_reasons" ]; then
  jq -n --arg r "FDS 안전 hook 거부: $deny_reasons" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
elif [ -n "$ask_reasons" ]; then
  jq -n --arg r "FDS 안전 hook 확인 필요: $ask_reasons" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "ask", permissionDecisionReason: $r}}'
fi
exit 0
