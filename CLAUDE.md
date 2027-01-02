# FDS Platform — Claude Code

신규·레거시 금융 및 결제 서비스에 연동하는 독립형 FDS를 구축한다. PG를 최초 적용 도메인으로 한다. FDS는 위험 판단·대응 요청을 담당하고 실제 업무 조치는 연계 서비스가 수행한다.

@AGENTS.md

## 작업 진입점

- 문서 인덱스: [docs/README.md](docs/README.md)
- 개발 절차: [development-process](docs/00-project/development-process.md)
- 기능과 승인 상태: [features](docs/00-project/features.md)
- 요구사항: [requirements](docs/02-business/requirements.md)
- 열린 쟁점: [decision-log](docs/06-decisions/decision-log.md)

작업 시작 시 기능과 승인 상태를 확인한다. 세부 업무 문서는 필요한 시점에만 읽는다. .claude/rules의 관련 규칙을 적용하고 반복 작업은 .claude/skills의 해당 절차를 활용한다. 승인되지 않은 정책·설계는 구현하지 않는다.

## 하네스

| 구분 | 이름 | 용도 |
|---|---|---|
| 경로별 규칙 | `api`, `code-style`, `data-protection`, `database`, `frontend`, `test-code` | 해당 코드·화면 파일을 다룰 때만 읽힘. 구현 착수 승인을 뜻하지 않음 |
| 스킬 | `requirements-review`, `design-review`, `fds-research` | G0~G3 검토·조사 |
| 스킬 | `code-review` | 변경분 두 축(기준·승인) 검토 |
| 스킬 | `tdd` | 구현 승인 뒤 RED→GREEN→REFACTOR. 승인 전에는 시험 설계까지만 |
| 스킬 | `handoff` (사용자 호출) | 세션 인계 문서 작성 |
| 스킬 | `writing-for-agents` | 지침·스킬·agent 문서 작성 |
| agent | `fds-reviewer` | 읽기 전용 독립 검토 |
| agent | `fds-verifier` | 지정 검증 명령 실행·증거 확인, 파일 수정 없음 |
| hook | `.claude/hooks/guard.sh` | git push·reset --hard·clean -fd·위험한 재귀 삭제·`gh pr merge` 거부, 운영 DB·endpoint·비밀 접근·gh 쓰기, 작업을 버리는 git 작업(checkout --·restore·branch -D·stash drop 등), 정밀 판정 밖의 push·재귀 삭제 문자열은 확인 요구. 문자열 패턴 기반 보조 장치이며 알려진 한계는 guard.sh 머리말에 있다 |
| hook | `.claude/hooks/preflight.sh` | 종료 전 문서·Git 상태 점검(`--report`로 수동 실행). Gradle·시험은 실행하지 않음 |

구현 승인 전 보류: 구현 agent, Gradle·시험을 실행하는 Stop hook, 소스 기반 자동 품질 Gate, 의존성 변경. 구현 승인 후 해당 Gate에서 추가한다. push와 병합은 사용자가 직접 한다.

참고 출처(2027-01-01 확인, 규칙 원천이 아닌 참고): pg-lab `github.com/soomin81/pg-lab` 019ed9c4 — `tdd`·`handoff`·`writing-for-agents`·두 축 검토는 pg-lab에 포함된 Matt Pocock skills를 FDS에 맞게 고쳐 썼고, MIT 고지는 이 네 가지에만 적용된다([고지](.claude/skills/LICENSE-mattpocock-skills)). 일하는 원칙과 경로별 규칙은 pg-lab 자체 내용의 관점만 참고해 FDS 설계 기준으로 새로 썼다. PayCore — 검증 판정 구분·역할 분리·안전 규칙의 방식만 참고했고 실제 실행 여부는 확인하지 않았다. 두 프로젝트의 기술 스택·모듈 규칙, 구현 agent, 도메인별 조사 순서는 가져오지 않았다.
