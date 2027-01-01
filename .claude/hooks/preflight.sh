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

# 한글 경로가 "\355…"로 따옴표 처리되지 않도록 quotePath를 끈다.
changed=$( { git -c core.quotePath=false diff --name-only HEAD 2>/dev/null; git -c core.quotePath=false ls-files --others --exclude-standard; } | sort -u)
untracked=$(git -c core.quotePath=false ls-files --others --exclude-standard)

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

if ! command -v jq >/dev/null 2>&1; then
  # jq 없이 고정 문구로 ENVIRONMENT_ERROR를 알린다(세부 내용은 --report로 확인).
  printf '%s\n' '{"systemMessage":"ENVIRONMENT_ERROR: jq가 없어 preflight 결과를 출력하지 못했다. .claude/hooks/preflight.sh --report로 확인한다"}'
  exit 0
fi

active=$(printf '%s' "$input" | jq -r '.stop_hook_active // false' 2>/dev/null)
if [ -n "$blocking" ] && [ "$active" != "true" ]; then
  jq -n --arg r "$summary
종료 전 확인이 필요한 항목:
${blocking}${notes}수정하거나, 의도된 변경이면 사용자에게 사유를 보고한다." '{decision: "block", reason: $r}'
elif [ -n "$blocking$notes" ]; then
  jq -n --arg m "$summary
${blocking}${notes}" '{systemMessage: $m}'
fi
exit 0
