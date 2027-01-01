#!/bin/bash
# PreToolUse 안전 hook. 위험한 git·삭제·병합 명령은 거부하고, 운영 자원·비밀 접근으로 보이는 요청은 사용자 확인을 받는다.
# 문자열 패턴 기반 보조 장치이며 모든 우회를 막지 못한다. 실제 통제는 계정 권한·저장소 보호·CI로 한다.
# 알려진 한계: git alias, 스크립트 파일 안의 명령, 변수로 조립한 명령은 보지 못한다.
#   따옴표 안의 ; | & 도 구분자로 보므로 커밋 메시지 속 "rm -rf /" 같은 문자열은 안전 쪽으로 오탐한다.
# 사용: Claude Code가 stdin으로 hook JSON을 넘긴다. 결정이 없으면 아무것도 출력하지 않고 0으로 끝난다.

set -u
set -f # 인자 분리 시 *·? 가 파일 이름으로 펼쳐지지 않게 한다

input=$(cat)
if ! command -v jq >/dev/null 2>&1; then
  # ENVIRONMENT_ERROR: 판정할 수 없으므로 통과시키지 않고 사용자 확인으로 돌린다.
  printf '%s\n' '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"ENVIRONMENT_ERROR: jq가 없어 FDS 안전 hook이 판정하지 못했다"}}'
  exit 0
fi

if ! printf '%s' "$input" | jq -e 'type == "object"' >/dev/null 2>&1; then
  # 깨진 입력도 판정할 수 없으므로 통과시키지 않는다.
  printf '%s\n' '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"ENVIRONMENT_ERROR: hook 입력 JSON을 해석하지 못해 FDS 안전 hook이 판정하지 못했다"}}'
  exit 0
fi

tool=$(printf '%s' "$input" | jq -r '.tool_name // empty')

deny_reasons=""
ask_reasons=""
add_deny() { deny_reasons="${deny_reasons}${deny_reasons:+; }$1"; }
add_ask() { ask_reasons="${ask_reasons}${ask_reasons:+; }$1"; }

# 비밀 파일 경로: .env(예시 파일 제외), 키·인증서, ssh·클라우드 자격 증명, 비밀 저장소
is_secret_path() {
  printf '%s' "$1" |
    sed -E 's/\.env\.(example|sample|template)//g' |
    grep -Eq '(^|[[:space:]/"'"'"'=*])\.env(\.[A-Za-z0-9_-]+)?([[:space:]"'"'"';|&)*]|$)|[A-Za-z0-9_*-]\.(pem|key|p12|pfx|jks|keystore|kdbx)([[:space:]"'"'"';|&)]|$)|(^|/)id_(rsa|ecdsa|ed25519)|(^|[[:space:]/"'"'"'~])\.ssh/|\.aws/credentials|\.netrc|(^|/)(credentials|secrets?)(\.[A-Za-z]+)?([[:space:]"'"'"';|&)]|$)'
}

check_path_tool() {
  local p
  # Grep의 pattern은 내용 정규식이라 제외하고, 파일을 고르는 glob과 Glob의 pattern은 검사한다.
  p=$(printf '%s' "$input" | jq -r --arg t "$tool" '[.tool_input.file_path, .tool_input.path, .tool_input.notebook_path, .tool_input.glob, (if $t == "Glob" then .tool_input.pattern else null end)] | map(select(. != null)) | join(" ")')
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

strip_quotes() {
  printf '%s' "$1" | sed -E "s/^[[:space:]]*[\"']//; s/[\"'][[:space:]]*$//"
}

check_rm() {
  local seg="$1" args tok recursive=0 targets="" t
  args=$(printf '%s' "$seg" | sed -E 's/^[^[:space:]]*rm([[:space:]]+|$)//')
  for tok in $args; do
    case "$tok" in
      --recursive) recursive=1 ;;
      --no-preserve-root) add_deny "rm --no-preserve-root 사용" ;;
      --*) ;;
      -*) case "$tok" in *[rR]*) recursive=1 ;; esac ;;
      *) targets="$targets $tok" ;;
    esac
  done
  # 위험을 만드는 것은 -f가 아니라 재귀 삭제다.
  [ "$recursive" = 1 ] || return 0
  [ -n "$targets" ] || return 0
  local project="${CLAUDE_PROJECT_DIR:-}"
  for t in $targets; do
    t=$(strip_quotes "$t")
    # 정규화: 저장소 절대 경로 → 저장소 기준 상대 경로, 앞의 ./ 와 끝의 / 제거
    if [ -n "$project" ]; then
      case "$t" in
        "$project"/*) t=${t#"$project"/}; [ -n "$t" ] || t=. ;;
      esac
    fi
    while :; do
      case "$t" in
        ./?*) t=${t#./} ;;
        ?*/) t=${t%/} ;;
        *) break ;;
      esac
    done
    case "$t" in
      /|/\*|'~'|'~/'|'~/*'|\$HOME|\$HOME/|\$HOME/\*|\$\{HOME\}|\$\{HOME\}/|\$\{HOME\}/\*|.|./|./\*|..|../|../\*|\*|.git|.git/|.git/\*|docs|docs/|docs/\*|.claude|.claude/|.claude/\*)
        add_deny "재귀 삭제 위험 대상($t)"
        continue ;;
    esac
    if [ -n "$project" ] && { [ "$t" = "$project" ] || [ "$t" = "$project/" ]; }; then
      add_deny "재귀 삭제 저장소 루트($t)"
      continue
    fi
    case "$t" in
      */../*|../*|*/..) add_deny "재귀 삭제 상위 경로 포함($t)"; continue ;;
    esac
    # 최상위 또는 두 단계 이하 절대 경로(/Users/x, /usr/local 등)
    if printf '%s' "$t" | grep -Eq '^/[^/]+/?$|^/[^/]+/[^/]+/?$'; then
      case "$t" in
        /tmp/?*|/private/tmp/?*) ;;
        *) add_deny "재귀 삭제 시스템·홈 상위 경로($t)"; continue ;;
      esac
    fi
    case "$t" in
      /tmp/?*|/private/tmp/?*|/private/var/folders/?*|\$TMPDIR/?*|\$\{TMPDIR\}/?*) ;;
      *) add_ask "재귀 삭제 대상 확인 필요($t)" ;;
    esac
  done
}

check_git() {
  local seg="$1" rest sub args has_f=0 has_d=0
  # 전역 옵션: -C dir, -c k=v, 값을 받는 long option의 공백·= 형태, 값 없는 long option, -p/-P
  rest=$(printf '%s' "$seg" | sed -E 's/^git(([[:space:]]+(-[Cc][[:space:]]+[^[:space:]]+|--(git-dir|work-tree|namespace|exec-path|config-env|super-prefix)[[:space:]]+[^[:space:]]+|--[A-Za-z-]+(=[^[:space:]]+)?|-[pP]))*)[[:space:]]*//')
  sub=${rest%%[[:space:]]*}
  args=${rest#"$sub"}
  sub=${sub%%[<>]*}
  # 셸은 git "push", git pu\sh 도 push로 실행하므로 따옴표·역슬래시를 지우고 본다.
  sub=$(printf '%s' "$sub" | tr -d "\"'\\\\")
  case "$sub" in
    push) add_deny "git push는 사용자가 직접 수행한다" ;;
    reset)
      # git은 고유 접두 약어(--ha, --har)를 받는다.
      printf '%s' "$args" | grep -Eq '(^|[[:space:]])--ha(r(d)?)?([[:space:]]|$)' && add_deny "git reset --hard 차단"
      ;;
    clean)
      printf '%s' "$args" | grep -Eq '(^|[[:space:]])(-[A-Za-z]*f[A-Za-z]*|--f(o(r(c(e)?)?)?)?)([[:space:]]|$)' && has_f=1
      printf '%s' "$args" | grep -Eq '(^|[[:space:]])-[A-Za-z]*d[A-Za-z]*([[:space:]]|$)' && has_d=1
      if [ "$has_f" = 1 ] && [ "$has_d" = 1 ]; then
        add_deny "git clean -fd 차단"
      elif [ "$has_f" = 1 ]; then
        add_ask "git clean -f는 추적되지 않은 파일을 지운다"
      fi
      ;;
  esac
}

check_gh() {
  local seg="$1" rest
  rest=$(printf '%s' "$seg" | sed -E 's/^gh[[:space:]]+//')
  if printf '%s' "$rest" | grep -Eq '^pr[[:space:]]+merge([[:space:]]|$)'; then
    add_deny "PR 병합은 사용자가 직접 수행한다"
  elif printf '%s' "$rest" | grep -Eq '^((pr|issue|run|release|repo|workflow)[[:space:]]+(view|list|status|diff|checks)|auth[[:space:]]+status|search|--version|help)([[:space:]]|$)'; then
    :
  else
    add_ask "GitHub에 쓰거나 외부로 게시할 수 있는 gh 명령"
  fi
}

check_db_client() {
  local prog="$1" seg="$2" envhost="$3" host
  case "$prog" in
    sqlcmd|sqlplus) add_ask "원격 DB 접속 가능($prog)"; return ;;
  esac
  printf '%s' "$seg" | grep -Eq '(^|[[:space:]])(--help|-\?|--version|-V)([[:space:]]|$)' && return
  # 접속 서비스 이름(service=, PGSERVICE)은 실제 host를 알 수 없으므로 확인을 받는다.
  if [ "$envsvc" = 1 ] || printf '%s' "$seg" | grep -Eq '(^|[[:space:]"'"'"'])service='; then
    add_ask "접속 서비스 이름으로 DB에 연결한다(대상 host 미확인)"
    return
  fi
  host=$(printf '%s' "$seg" | sed -nE 's/.*(^|[[:space:]])(-h[[:space:]]*|--host[=[:space:]]+)([^[:space:]-][^[:space:]]*).*/\3/p' | head -1)
  [ -n "$host" ] || host=$(printf '%s' "$seg" | sed -nE 's/.*(^|[[:space:]"'"'"'])host=([^[:space:]"'"'"']+).*/\2/p' | head -1)
  [ -n "$host" ] || host="$envhost"
  host=$(strip_quotes "$host")
  if ! local_host "$host"; then
    add_ask "원격 DB 접속으로 보인다(host=$host)"
  fi
}

# 명령 문자열 하나를 구분자 단위로 나눠 검사한다. bash -c·eval·xargs 안의 명령은 다시 검사한다.
depth=0
envsvc=0
check_cmdstr() {
  local cmd="$1" seg
  depth=$((depth + 1))
  if [ "$depth" -gt 4 ]; then
    add_ask "중첩 명령이 깊어 판정하지 못했다"
    depth=$((depth - 1))
    return
  fi
  while IFS= read -r seg; do
    check_segment "$seg"
  done <<EOF
$(printf '%s\n' "$cmd" | awk '{ gsub(/\|\||&&|[;|&()`]|\$\(/, "\n"); print }')
EOF
  depth=$((depth - 1))
}

check_segment() {
  local seg="$1" prog envhost="" prev=""
  envsvc=0
  envhost=$(printf '%s' "$seg" | sed -nE 's/.*(PGHOST|MYSQL_HOST|MARIADB_HOST)=([^[:space:]]+).*/\2/p' | head -1)
  printf '%s' "$seg" | grep -Eq '(^|[[:space:]])PGSERVICE=' && envsvc=1
  # 앞쪽의 셸 키워드, 역슬래시, sudo/env/command 등 래퍼와 그 옵션, 환경변수 지정을 제거
  while [ "$seg" != "$prev" ]; do
    prev="$seg"
    seg=$(printf '%s' "$seg" | sed -E '
      s/^[[:space:]]+//
      s/^(if|then|else|elif|do|while|until|!|\{|\})([[:space:]]+|$)//
      s/^\\//
      s/^sudo([[:space:]]+(-[ugpCUrtDhRT][[:space:]]+[^[:space:]]+|-[A-Za-z]+|--[a-z-]+(=[^[:space:]]+)?))*([[:space:]]+|$)//
      s/^env([[:space:]]+(-[uPCS][[:space:]]+[^[:space:]]+|-[A-Za-z]+|--[a-z-]*))*([[:space:]]+|$)//
      s/^(command|exec|nohup|time|nice|caffeinate)([[:space:]]+-[A-Za-z]+)*([[:space:]]+|$)//
      s/^[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*([[:space:]]+|$)//
    ')
  done
  [ -n "$seg" ] || return 0
  prog=${seg%%[[:space:]]*}
  prog=${prog##*/}
  case "$prog" in
    git) check_git "git${seg#"${seg%%[[:space:]]*}"}" ;;
    rm) check_rm "$seg" ;;
    gh) check_gh "$seg" ;;
    bash|sh|zsh|dash|ksh)
      if printf '%s' "$seg" | grep -Eq '[[:space:]]-[A-Za-z]*c[A-Za-z]*[[:space:]]'; then
        check_cmdstr "$(strip_quotes "$(printf '%s' "$seg" | sed -E 's/^[^[:space:]]+([[:space:]]+-[A-Za-z]+)*[[:space:]]+//')")"
      fi
      ;;
    eval) check_cmdstr "$(strip_quotes "${seg#eval}")" ;;
    xargs) check_segment "$(printf '%s' "$seg" | sed -E 's/^xargs([[:space:]]+(-[IJLnPsE][[:space:]]*[^[:space:]]+|-[A-Za-z0-9]+))*[[:space:]]+//')" ;;
    find)
      printf '%s' "$seg" | grep -Eq '[[:space:]](-delete|-exec[[:space:]]+(/bin/)?rm|-execdir[[:space:]]+(/bin/)?rm)([[:space:]]|$)' && add_ask "find로 파일을 삭제한다"
      ;;
    mysql|mariadb|psql|mysqldump|mariadb-dump|pg_dump|pg_restore|mongo|mongosh|redis-cli|sqlcmd|sqlplus) check_db_client "$prog" "$seg" "$envhost" ;;
    ssh|scp|sftp|kubectl|helm|aws|gcloud|az|terraform|vault|op|doppler) add_ask "원격·클라우드 운영 도구($prog) 사용" ;;
    printenv) add_ask "환경변수 전체·비밀 출력 가능(printenv)" ;;
    security)
      printf '%s' "$seg" | grep -Eq 'find-(generic|internet)-password|dump-keychain' && add_ask "키체인 비밀 조회"
      ;;
  esac
}

check_bash() {
  local cmd url_host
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
  for url_host in $(printf '%s' "$cmd" | grep -Eo '(jdbc:[a-z]+|mysql|mariadb|postgres(ql)?|mongodb(\+srv)?|redis)://[^/:?[:space:]"'"'"']+' | sed -E 's#.*://##; s#.*@##'); do
    local_host "$url_host" || add_ask "원격 DB 연결 문자열($url_host)"
  done

  check_cmdstr "$cmd"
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
