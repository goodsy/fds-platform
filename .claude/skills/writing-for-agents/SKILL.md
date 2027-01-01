---
name: writing-for-agents
description: AGENTS.md, CLAUDE.md, .claude/rules, .claude/skills, .claude/agents 같은 AI 지침 문서를 만들거나 고칠 때 사용한다.
---
# writing-for-agents

AI가 읽는 지침 문서의 작성 기준이다. FDS에서 지침은 절차와 참조 위치만 담는다. 업무 정책·승인 범위·기대값은 승인 문서 한 곳에만 두고 지침에 복제하지 않는다.

## 배치

| 위치 | 담는 것 |
|---|---|
| AGENTS.md | 모든 AI 도구 공통 원칙과 진입점 |
| CLAUDE.md | Claude Code 전용 진입점, 스킬·agent·hook 안내 |
| `.claude/rules/*.md` | 항상 지켜야 할 규칙. 특정 경로에만 적용하면 `paths:` frontmatter를 쓴다 |
| `.claude/skills/*/SKILL.md` | 반복 작업의 순서 |
| `.claude/agents/*.md` | 분리된 역할과 허용 도구 |

## 작성 기준

- **포인터**: 항상 읽히는 한 줄(스킬 description, CLAUDE.md의 링크)은 무엇인지와 언제 읽을지만 적는다. 같은 경우를 다른 말로 반복하지 않는다. 필수 내용이 안 읽히면 먼저 포인터 문구를 고친다.
- **부담**: 항상 로드되는 문장은 매 턴 비용이다. 일부 경우에만 필요한 내용은 별도 파일로 빼고 포인터로 연결한다.
- **완료 기준**: 각 단계는 끝났는지 판정할 수 있는 조건으로 끝낸다. "이해한다"보다 "관련 ID 전부 연결" 같은 확인 가능한 조건을 쓴다.
- **긍정형**: 금지만 나열하지 말고 해야 할 동작을 적는다. 금지는 되돌릴 수 없는 위험(운영 접근, 승인 우회)에만 쓰고 대안 동작을 함께 적는다.
- **단일 기준**: 같은 의미는 한 곳에만 둔다. 설정 파일·디렉터리 구조처럼 직접 볼 수 있는 사실은 옮겨 적지 않는다. 기본 동작과 같은 문장, 낡은 문장은 통째로 지운다.

## 스킬 frontmatter

- `name`과 `description`은 필수이고, `name`은 디렉터리 이름과 같게 둔다.
- AI가 스스로 불러야 하면 description에 실행 조건을 적는다. 사용자가 직접 부를 때만 쓰는 스킬은 `disable-model-invocation: true`로 두고 description을 한 줄 요약으로 쓴다.

## 수정 후 확인

기존 문장과 ID를 보존하며 병합했는지, 승인 문서와 충돌하지 않는지, 링크가 열리는지, frontmatter가 유효한지 확인한다. 외부 저장소 내용을 옮겼으면 출처와 라이선스를 남긴다.

이 기준은 pg-lab `writing-for-agents` 스킬(Matt Pocock skills, MIT)을 FDS에 맞게 줄여 쓴 것이다. 고지는 [LICENSE-mattpocock-skills](../LICENSE-mattpocock-skills)에 있다.
