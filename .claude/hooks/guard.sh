#!/bin/bash
# PreToolUse 안전 hook. 위험한 git·삭제·병합 명령은 거부하고, 운영 자원·비밀 접근으로 보이는 요청은 사용자 확인을 받는다.
# 문자열 패턴 기반 보조 장치이며 모든 우회를 막지 못한다. 실제 통제는 계정 권한·저장소 보호·CI로 한다.
# 판정 순서: 구분자 단위 정밀 판정 → 정밀 판정이 놓친 git push·재귀 삭제 문자열은 전체 명령 안전망에서 확인 요구.
# 알려진 한계(막지 않거나 확인 요구에 그침):
#   - git alias, 스크립트 파일 안의 명령, 변수로 조립한 명령
#   - 따옴표 안의 ; | & ( ) ` $( 와 줄바꿈도 구분자로 본다. 커밋 메시지 속 "rm -rf /"·"; git push"는 안전 쪽으로 오탐한다
#   - 안전망은 문자열만 보므로 grep -rn "git push" docs, echo "rm -rf x", git rm -r --cached dir,
#     git commit -m "… git push …" 같은 정상 작업도 확인 요구로 오탐한다(안전 쪽)
#   - git submodule foreach git push, git rebase --exec 'git push' 등 git 안의 git은 거부가 아니라 안전망의 확인 요구
#   - 저장소 경로를 ~·$HOME·$PWD·대소문자 다르게 쓰거나 rm -rf .* 로 쓰면 거부가 아니라 확인 요구
#   - /tmp, /private/tmp, /private/var/folders, $TMPDIR 아래 재귀 삭제는 허용
#   - git checkout -- ., git restore, git branch -D, git stash drop/clear, git worktree remove --force는 거부가 아니라 확인 요구
#     (약어형 --del --fo·--forc, branch -M/-f, checkout -B, -- 없이 경로만 쓴 checkout, reflog expire, gc --prune,
#      update-ref -d 등은 검사하지 않는다)
#   - gh api로 직접 호출한 병합(-X PUT …/merge)은 거부가 아니라 확인 요구
#   - env -u, set 출력 형태 일부, 최신 git 전역 옵션(--attr-source 등)
#   - 명령이 길면(16000자·조각 150개 초과), 재귀 삭제 대상이 50개를 넘거나 명령 앞 래퍼·변수 지정 제거 반복이
#     10회를 넘으면(한 번에 여러 래퍼가 벗겨질 수 있어 정확한 개수 상한은 아니다) 세부 판정 없이 확인 요구.
#     대상이 50개를 넘는 재귀 삭제는 ~ 같은 거부 대상이 있어도 거부가 아니라 확인 요구
#   - $'…'·$"…" 따옴표가 있으면 세부 판정과 별도로 확인 요구(echo $'\n' 같은 정상 명령도 오탐)
#   - 줄 끝 역슬래시 줄 이어쓰기는 한 줄로 합친 뒤 판정한다. 작은따옴표 안의 줄 끝 역슬래시도 합쳐 판정한다(안전 쪽)
#   - 벗기지 못하는 래퍼(arch, stdbuf, xcrun, doas, coproc, bash --rcfile f -c, env -S 등) 뒤의 명령은
#     거부가 아니라 안전망의 확인 요구
#   - /Users/<사용자>/* 처럼 세 단계 이상 절대 경로 glob은 거부가 아니라 확인 요구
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

# 비밀 파일 경로: .env(예시 파일 제외)와 그 glob, 키·인증서(중괄호 glob 포함), 자격 증명 디렉터리·파일, 비밀 저장소
is_secret_path() {
  printf '%s' "$1" |
    sed -E 's/\.env\.(example|sample|template)//g' |
    grep -Eq '(^|[[:space:]/"'"'"'=*{,])\.env([.*{][A-Za-z0-9_*{},.-]*)?([[:space:]"'"'"';|&)*},]|$)|[A-Za-z0-9_*}-]\.(pem|key|p12|pfx|jks|keystore|kdbx)([[:space:]"'"'"';|&)]|$)|\.\{[^}]*(pem|key|p12|pfx|jks|keystore|kdbx)[^}]*\}|(^|/)id_(rsa|ecdsa|ed25519)|(^|[[:space:]/"'"'"'~=])\.(ssh|aws|gnupg|kube|docker)(/|[[:space:]"'"'"';|&)*]|$)|(^|[[:space:]/"'"'"'~=])\.(netrc|pgpass|my\.cnf|git-credentials|npmrc|pypirc)([[:space:]"'"'"';|&)]|$)|(^|/)(credentials|secrets?)(\.[A-Za-z]+)?([[:space:]"'"'"';|&)]|$)'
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

# 조각 하나를 셸처럼 토큰화한다: 따옴표를 지우고 따옴표 안의 공백은 US(\037)로 바꿔 한 토큰으로 묶는다.
# 따옴표 밖의 역슬래시는 다음 글자를 그대로 남긴다(\rm → rm, g\it → git). 판정 뒤 사유 문구에서는 US를 공백으로 되돌린다.
US=$(printf '\037')
tokenize() {
  printf '%s' "$1" | awk -v us="$US" '{
    out = ""; q = ""; n = length($0)
    for (i = 1; i <= n; i++) {
      c = substr($0, i, 1)
      if (q == "") {
        if (c == "\\" && i < n) {
          i++; c = substr($0, i, 1)
          if (c == " " || c == "\t") c = us
          out = out c; continue
        }
        if (c == "\"" || c == "\047") { q = c; continue }
        out = out c
      } else {
        if (c == q) { q = ""; continue }
        if (q == "\"" && c == "\\" && i < n && index("\"\\$`", substr($0, i + 1, 1))) { i++; c = substr($0, i, 1) }
        if (c == " " || c == "\t") c = us
        out = out c
      }
    }
    print out
  }'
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
  rm_count=$((rm_count + 1))
  # 대상이 명령 치환·파이프(xargs)에서 오면 조각에 대상이 남지 않는다. 알 수 없는 대상은 통과시키지 않는다.
  if [ -z "$targets" ]; then
    add_ask "재귀 삭제 대상이 명령 치환·표준 입력에서 와서 확인할 수 없다"
    return 0
  fi
  # 대상이 많으면 대상마다 판정하는 비용이 hook 제한 시간을 넘길 수 있으므로 세부 판정 없이 확인을 받는다.
  set -- $targets
  if [ "$#" -gt 50 ]; then
    add_ask "재귀 삭제 대상이 많아($#개) 세부 판정 없이 확인을 받는다"
    return 0
  fi
  local project="${CLAUDE_PROJECT_DIR:-}"
  for t in $targets; do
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
    # 최상위 또는 두 단계 이하 절대 경로(/Users/x, /usr/local 등). 끝의 / 는 위에서 지웠다.
    case "$t" in
      /*/*/*) ;;
      /tmp/?*|/private/tmp/?*) ;;
      /*) add_deny "재귀 삭제 시스템·홈 상위 경로($t)"; continue ;;
    esac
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
    push) push_count=$((push_count + 1)); add_deny "git push는 사용자가 직접 수행한다" ;;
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
    # 커밋하지 않은 작업·브랜치·stash를 되돌릴 수 없게 지우는 작업은 정상 작업에도 쓰이므로 거부하지 않고 확인을 받는다.
    checkout)
      printf '%s' "$args" | grep -Eq '(^|[[:space:]])(--|\.|-f|--force)([[:space:]]|$)' && add_ask "git checkout이 작업 트리 변경을 버릴 수 있다"
      ;;
    restore)
      if ! printf '%s' "$args" | grep -Eq '(^|[[:space:]])(--staged|-S)([[:space:]]|$)' ||
        printf '%s' "$args" | grep -Eq '(^|[[:space:]])(--worktree|-W)([[:space:]]|$)'; then
        add_ask "git restore가 작업 트리 변경을 버린다"
      fi
      ;;
    branch)
      if printf '%s' "$args" | grep -Eq '(^|[[:space:]])-[A-Za-z]*D[A-Za-z]*([[:space:]]|$)' ||
        { printf '%s' "$args" | grep -Eq '(^|[[:space:]])(-[A-Za-z]*d[A-Za-z]*|--delete)([[:space:]]|$)' &&
          printf '%s' "$args" | grep -Eq '(^|[[:space:]])(-[A-Za-z]*f[A-Za-z]*|--force)([[:space:]]|$)'; }; then
        add_ask "git branch 강제 삭제"
      fi
      ;;
    stash)
      printf '%s' "$args" | grep -Eq '^[[:space:]]*(drop|clear)([[:space:]]|$)' && add_ask "git stash 삭제"
      ;;
    worktree)
      printf '%s' "$args" | grep -Eq '^[[:space:]]*remove([[:space:]].*)?[[:space:]](-f|--force)([[:space:]]|$)' && add_ask "git worktree 강제 삭제"
      ;;
  esac
}

check_gh() {
  local seg="$1" rest
  # 전역 저장소 지정(-R/--repo)은 벗기고 하위 명령을 본다.
  rest=$(printf '%s' "$seg" | sed -E 's/(^|[[:space:]])(-R|--repo)([[:space:]]+|=)[^[:space:]]+//g; s/^gh[[:space:]]*//')
  if printf '%s' "$rest" | grep -Eq '^pr[[:space:]]+merge([[:space:]]|$)'; then
    add_deny "PR 병합은 사용자가 직접 수행한다"
  elif printf '%s' "$rest" | grep -Eq '(^|[[:space:]])(-t|--show-token)([[:space:]]|$)|^auth[[:space:]]+token'; then
    add_ask "gh 인증 토큰을 출력한다"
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
  host=$(printf '%s' "$seg" | sed -nE "s/.*(^|[[:space:]${US}])(-h[[:space:]]*|--host[=[:space:]]+)([^[:space:]${US}-][^[:space:]${US}]*).*/\\3/p" | head -1)
  [ -n "$host" ] || host=$(printf '%s' "$seg" | sed -nE "s/.*(^|[[:space:]${US}\"'])host=([^[:space:]${US}\"']+).*/\\2/p" | head -1)
  [ -n "$host" ] || host="$envhost"
  host=$(strip_quotes "$host")
  if ! local_host "$host"; then
    add_ask "원격 DB 접속으로 보인다(host=$host)"
  fi
}

# 명령 문자열 하나를 구분자 단위로 나눠 검사한다. bash -c·eval·xargs 안의 명령은 다시 검사한다.
depth=0
envsvc=0
rm_count=0   # 정밀 판정이 본 재귀 삭제 조각 수. 안전망은 명령 문자열의 재귀 삭제 수가 이보다 많으면 확인을 받는다
push_count=0 # 정밀 판정이 본 git push 조각 수(같은 방식)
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
  local seg prog envhost="" prev="" loops=0
  seg=$(tokenize "$1")
  envsvc=0
  envhost=$(printf '%s' "$seg" | sed -nE "s/.*(PGHOST|MYSQL_HOST|MARIADB_HOST)=([^[:space:]${US}]+).*/\\2/p" | head -1)
  printf '%s' "$seg" | grep -Eq '(^|[[:space:]])PGSERVICE=' && envsvc=1
  # 앞쪽의 셸 키워드, 역슬래시, 절대 경로로 쓴 래퍼, sudo/env/command 등 래퍼와 그 옵션, 환경변수 지정을 제거
  while [ "$seg" != "$prev" ]; do
    loops=$((loops + 1))
    if [ "$loops" -gt 10 ]; then
      add_ask "명령 앞의 래퍼·변수 지정이 많아 세부 판정 없이 확인을 받는다"
      return 0
    fi
    prev="$seg"
    seg=$(printf '%s' "$seg" | sed -E '
      s/^[[:space:]]+//
      s#^/[^[:space:]]*/((sudo|env|nice|g?timeout|exec|command|nohup|time|caffeinate|xargs)([[:space:]]|$))#\1#
      s/^(if|then|else|elif|do|while|until|!|\{|\})([[:space:]]+|$)//
      s/^\\//
      s/^sudo([[:space:]]+(-[ugpCUrtDhRT][[:space:]]+[^[:space:]]+|-[A-Za-z]+|--([a-z-]+(=[^[:space:]]+)?)?))*([[:space:]]+|$)//
      s/^env([[:space:]]+(-[uPCS][[:space:]]+[^[:space:]]+|-[A-Za-z]+|--[a-z-]*))*([[:space:]]+|$)//
      s/^nice([[:space:]]+(-n[[:space:]]*[^[:space:]]+|--adjustment(=|[[:space:]]+)[^[:space:]]+|-[0-9]+))*([[:space:]]+|$)//
      s/^g?timeout([[:space:]]+(-[ks][[:space:]]+[^[:space:]]+|--[a-z-]+(=[^[:space:]]+)?|-[A-Za-z]+))*[[:space:]]+[0-9.]+[smhd]?([[:space:]]+|$)//
      s/^exec([[:space:]]+(-a[[:space:]]+[^[:space:]]+|-[cl]+))*([[:space:]]+|$)//
      s/^(command|nohup|time|caffeinate)([[:space:]]+-[A-Za-z]+)*([[:space:]]+|$)//
      s/^[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*([[:space:]]+|$)//
    ')
  done
  [ -n "$seg" ] || return 0
  # 셸은 "git", 'rm', g\it 도 같은 프로그램으로 실행하므로 따옴표·역슬래시를 지운 이름으로 판정한다.
  prog=${seg%%[[:space:]]*}
  seg="$(printf '%s' "$prog" | tr -d "\"'\\\\")${seg#"$prog"}"
  prog=${seg%%[[:space:]]*}
  prog=${prog##*/}
  case "$prog" in
    git) check_git "git${seg#"${seg%%[[:space:]]*}"}" ;;
    rm) check_rm "$seg" ;;
    gh) check_gh "$seg" ;;
    bash|sh|zsh|dash|ksh)
      if printf '%s' "$seg" | grep -Eq '[[:space:]]-[A-Za-z]*c[A-Za-z]*[[:space:]]'; then
        # -c 앞의 다른 옵션(--norc, -o pipefail 등)을 벗기고 -c 다음 인자를 꺼낸다.
        # -c 다음 토큰 하나가 실행할 명령이다. 토큰화로 묶인 공백(US)은 되돌려 다시 검사한다.
        local inner
        inner=$(printf '%s' "$seg" | sed -E 's/^[^[:space:]]+([[:space:]]+(-o[[:space:]]+[^[:space:]]+|\+o[[:space:]]+[^[:space:]]+|--[A-Za-z-]+|-[abd-zA-Z]+))*[[:space:]]+-[A-Za-z]*c[A-Za-z]*[[:space:]]+//')
        inner=${inner%%[[:space:]]*}
        check_cmdstr "$(printf '%s' "$inner" | tr "$US" ' ')"
      fi
      ;;
    eval) check_cmdstr "$(printf '%s' "${seg#eval}" | tr "$US" ' ')" ;;
    xargs) check_segment "$(printf '%s' "$seg" | sed -E 's/^xargs([[:space:]]+(-[IJLnPsE][[:space:]]*[^[:space:]]+|-[A-Za-z0-9]+))*[[:space:]]+//')" ;;
    find)
      printf '%s' "$seg" | grep -Eq '[[:space:]](-delete|-exec(dir)?[[:space:]]+[^[:space:]]*rm)([[:space:]]|$)' && add_ask "find로 파일을 삭제한다"
      ;;
    export)
      printf '%s' "$seg" | grep -Eq '^export([[:space:]]+-p)?[[:space:]]*$' && add_ask "환경변수 전체 출력 가능(export)"
      ;;
    declare|typeset)
      printf '%s' "$seg" | grep -Eq '^[a-z]+([[:space:]]+-[A-Za-z]*[xp][A-Za-z]*)?[[:space:]]*$' && add_ask "환경변수 전체 출력 가능($prog)"
      ;;
    set)
      printf '%s' "$seg" | grep -Eq '^set[[:space:]]*$' && add_ask "셸 변수 전체 출력 가능(set)"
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

  # 줄 끝 역슬래시(홀수 개)는 셸에서 줄 이어쓰기이므로 판정 전에 한 줄로 합친다.
  cmd=$(printf '%s\n' "$cmd" | awk '{
    line = $0; cont = 0
    if (match(line, /\\+$/) && RLENGTH % 2 == 1) { line = substr(line, 1, length(line) - 1); cont = 1 }
    buf = buf line
    if (!cont) { print buf; buf = "" }
  } END { if (buf != "") print buf }')

  # $'…'·$"…" 안의 이스케이프는 글자를 바꿀 수 있어 문자열로 판정할 수 없다.
  if printf '%s' "$cmd" | grep -Eq "\\\$['\"]"; then
    add_ask "\$'…' 또는 \$\"…\" 따옴표를 써서 판정할 수 없다"
  fi

  # 긴 명령은 조각마다 프로세스를 띄우면 hook 제한 시간을 넘겨 통과될 수 있으므로 세부 판정 없이 확인을 받는다.
  local segs
  segs=$(printf '%s\n' "$cmd" | awk '{ n += gsub(/\|\||&&|[;|&()`]|\$\(/, "") + 1 } END { print n }')
  if [ "${#cmd}" -gt 16000 ] || [ "$segs" -gt 150 ]; then
    add_ask "명령이 길어(${#cmd}자, 조각 ${segs}개) 세부 판정 없이 확인을 받는다"
    return 0
  fi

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
  # export·xargs·bash -c로 넘긴 DB 접속 환경변수
  if printf '%s' "$cmd" | grep -Eq '(^|[^A-Za-z0-9_])PGSERVICE='; then
    add_ask "접속 서비스 이름으로 DB에 연결할 수 있다(PGSERVICE)"
  fi
  # 한 명령에 여러 번 나오면 모든 값을 본다.
  for url_host in $(printf '%s' "$cmd" | grep -Eo '(PGHOST|MYSQL_HOST|MARIADB_HOST)=["'"'"']?[^[:space:]"'"'"';]+' | sed -E 's/^[^=]+=["'"'"']?//'); do
    local_host "$url_host" || add_ask "원격 DB 접속 환경변수($url_host)"
  done

  check_cmdstr "$cmd"

  # 안전망: 명령 문자열(따옴표·역슬래시 제거 후)의 git push·재귀 삭제 수가 정밀 판정이 본 수보다 많으면
  # 정밀 판정이 놓친 것이 있다는 뜻이므로 최소한 확인을 받는다(허용된 rm이 다른 숨은 rm을 가리지 않게 개수로 비교).
  local flat n
  # 구분자 양옆에 공백을 넣어, 한 일치가 구분자를 소비해 붙어 있는 다음 명령을 놓치지 않게 한다.
  flat=$(printf '%s' "$cmd" | tr -d "\"'\\\\" | sed -E 's/[;&|()`]/ & /g')
  n=$(printf '%s\n' "$flat" | grep -Eo '(^|[^A-Za-z0-9_.-])git([[:space:]]+-[^[:space:]]+([[:space:]]+[^-[:space:]][^[:space:]]*)?)*[[:space:]]+push([[:space:];&|<>)]|$)' | wc -l | tr -d ' ')
  if [ "$n" -gt "$push_count" ]; then
    add_ask "git push로 보이는 명령이 있다(정밀 판정 밖)"
  fi
  # 정밀 판정처럼 같은 조각 안 어느 위치의 -r도 센다(대상 뒤 옵션 포함). 안전망이 정밀 판정보다 적게 세면 가림이 생긴다.
  n=$(printf '%s\n' "$flat" | grep -Eo '(^|[^A-Za-z0-9_.-])rm([[:space:]]+[^[:space:];&|()`]+)*[[:space:]]+(-[A-Za-z]*[rR][A-Za-z]*|--recursive)([[:space:];&|()`]|$)' | wc -l | tr -d ' ')
  if [ "$n" -gt "$rm_count" ]; then
    add_ask "재귀 삭제로 보이는 명령이 있다(정밀 판정 밖)"
  fi
}

case "$tool" in
  Bash) check_bash ;;
  Read|Edit|Write|MultiEdit|NotebookEdit|Grep|Glob) check_path_tool ;;
esac

deny_reasons=$(printf '%s' "$deny_reasons" | tr "$US" ' ')
ask_reasons=$(printf '%s' "$ask_reasons" | tr "$US" ' ')
if [ -n "$deny_reasons" ]; then
  jq -n --arg r "FDS 안전 hook 거부: $deny_reasons" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
elif [ -n "$ask_reasons" ]; then
  jq -n --arg r "FDS 안전 hook 확인 필요: $ask_reasons" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "ask", permissionDecisionReason: $r}}'
fi
exit 0
