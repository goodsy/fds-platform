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
