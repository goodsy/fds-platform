#!/bin/bash
# 작업 종료 전 문서·Git 상태 점검. Gradle·애플리케이션 시험은 실행하지 않는다(구현 승인 후 별도 추가).
# Stop hook: 차단 항목이 있으면 한 번만 종료를 막고 이유를 Claude에게 돌려준다(stop_hook_active이면 알림만).
# 수동 실행: .claude/hooks/preflight.sh --report

set -u

mode=hook
[ "${1:-}" = "--report" ] && mode=report

input=""
[ "$mode" = hook ] && input=$(cat)

root="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null)}"
cd "$root" 2>/dev/null || exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0

blocking=""
notes=""
add_block() { blocking="${blocking}- $1
"; }
add_note() { notes="${notes}- $1
"; }

# 한글·따옴표·역슬래시 경로가 C 문자열로 바뀌지 않도록 -z 출력을 줄 단위로 바꾼다.
# 파일 이름에 줄바꿈이 든 경우는 두 줄로 나뉜다(알려진 한계).
changed=$( { git diff --name-only -z HEAD 2>/dev/null; git ls-files -z --others --exclude-standard; } | tr '\0' '\n' | sort -u)
untracked=$(git ls-files -z --others --exclude-standard | tr '\0' '\n')

# 1. 공백·충돌 표식
if ! out=$(git diff HEAD --check 2>&1); then
  add_block "git diff --check 실패: $(printf '%s' "$out" | head -5 | tr '\n' ' ')"
fi
while IFS= read -r f; do
  [ -f "$f" ] || continue
  grep -Iq . "$f" 2>/dev/null || continue
  if grep -nE '[[:space:]]+$|^(<<<<<<<|>>>>>>>) ' "$f" >/dev/null 2>&1; then
    add_block "추적되지 않은 파일의 줄끝 공백 또는 충돌 표식: $f"
  fi
done <<EOF
$untracked
EOF

# 2. 설정·hook 문법
for f in .claude/settings.json .claude/settings.local.json; do
  [ -f "$f" ] || continue
  if command -v jq >/dev/null 2>&1; then
    jq empty "$f" >/dev/null 2>&1 || add_block "JSON 문법 오류: $f"
  else
    add_note "ENVIRONMENT_ERROR: jq가 없어 $f 문법을 확인하지 못했다"
  fi
done
for f in .claude/hooks/*.sh; do
  [ -f "$f" ] || continue
  bash -n "$f" 2>/dev/null || add_block "Shell 문법 오류: $f"
done

# 3. 스킬 frontmatter(name이 디렉터리 이름과 같고 description이 있어야 한다)
for f in .claude/skills/*/SKILL.md; do
  [ -f "$f" ] || continue
  dir=$(basename "$(dirname "$f")")
  fm=$(awk 'NR==1 && $0!="---" {exit} NR>1 && $0=="---" {exit} NR>1 {print}' "$f")
  printf '%s\n' "$fm" | grep -Eq "^name:[[:space:]]*${dir}[[:space:]]*$" || add_block "스킬 name 불일치 또는 없음: $f"
  printf '%s\n' "$fm" | grep -Eq '^description:[[:space:]]*[^[:space:]]' || add_block "스킬 description 없음: $f"
done

# 4. 승인 전 변경 금지 범위
app=$(printf '%s\n' "$changed" | grep -E '^(src|apps|modules|libs|lib|frontend|build-logic)/|\.(kt|java|sql)$' | grep -vE '^(docs|\.claude)/' || true)
gradle=$(printf '%s\n' "$changed" | grep -E '(^|/)(build\.gradle(\.kts)?|settings\.gradle(\.kts)?|gradle\.properties|gradlew(\.bat)?)$|^gradle/' || true)
docs=$(printf '%s\n' "$changed" | grep -E '^docs/' || true)
[ -n "$app" ] && add_block "애플리케이션 소스 변경(구현 승인 필요): $(printf '%s' "$app" | tr '\n' ' ')"
[ -n "$gradle" ] && add_block "Gradle 파일 변경(구현 승인 필요): $(printf '%s' "$gradle" | tr '\n' ' ')"
[ -n "$docs" ] && add_note "docs 변경 있음. 승인 문서라면 승인 범위·상태 동기화를 확인한다: $(printf '%s' "$docs" | tr '\n' ' ')"

# 5. Git 상태 요약
branch=$(git branch --show-current 2>/dev/null)
head=$(git rev-parse --short HEAD 2>/dev/null)
count=$(printf '%s' "$changed" | grep -c . || true)
summary="preflight: ${branch:-detached}@${head}, 변경 파일 ${count}개"

if [ "$mode" = report ]; then
  echo "$summary"
  [ -n "$changed" ] && printf '%s\n' "$changed" | sed 's/^/  /'
  [ -n "$blocking" ] && printf '차단 항목:\n%s' "$blocking"
  [ -n "$notes" ] && printf '확인 항목:\n%s' "$notes"
  [ -z "$blocking" ] && echo "차단 항목 없음"
  [ -z "$blocking" ]
  exit $?
fi

# jq가 있으면 jq로 JSON을 만든다. 없을 때만 직접 이스케이프하며,
# 그 경우 줄바꿈 밖의 제어 문자는 지운다(잘못된 UTF-8은 그대로 남을 수 있다).
emit() {
  if [ "$has_jq" = yes ]; then
    jq -cn --arg k "$1" --arg v "$2" '{($k): $v}'
  else
    v=$(printf '%s' "$2" | LC_ALL=C tr -d '\000-\011\013-\037\177' | LC_ALL=C awk 'BEGIN { ORS = "" } { gsub(/\\/, "\\\\"); gsub(/"/, "\\\""); if (NR > 1) print "\\n"; print }')
    printf '{"%s":"%s"}\n' "$1" "$v"
  fi
}

has_jq=no
if command -v jq >/dev/null 2>&1; then
  has_jq=yes
  active=$(printf '%s' "$input" | jq -r '.stop_hook_active // false' 2>/dev/null)
else
  # ENVIRONMENT_ERROR: jq가 없으면 반복 여부를 문자열로 판정하고, 알림에 환경 오류를 함께 적는다.
  notes="${notes}- ENVIRONMENT_ERROR: jq가 없어 입력 해석과 JSON 문법 검사를 하지 못했다
"
  active=false
  printf '%s' "$input" | grep -Eq '"stop_hook_active"[[:space:]]*:[[:space:]]*true' && active=true
fi
if [ -n "$blocking" ] && [ "$active" != "true" ]; then
  reason="$summary
종료 전 확인이 필요한 항목:
${blocking}${notes}수정하거나, 의도된 변경이면 사용자에게 사유를 보고한다."
  if [ "$has_jq" = yes ]; then
    jq -cn --arg r "$reason" '{decision: "block", reason: $r}'
  else
    emit reason "$reason" | sed 's/^{/{"decision":"block",/'
  fi
elif [ -n "$blocking$notes" ]; then
  emit systemMessage "$summary
${blocking}${notes}"
fi
exit 0
