# FDS Platform

독립형 이상거래 탐지 시스템. 신규 및 레거시 금융·결제 서비스에 연동하며 PG를 최초 적용 도메인으로 한다.

**2027-01-01 · 합성 MVP G3 설계 최종 승인**　G0·G1 v1.1과 G2 v0.8.2 A안 데스크톱 핵심 기준선을 유지한다. [G3 설계](docs/04-design/g3/README.md) 및 [승인 범위](docs/06-decisions/decision-log.md#g3-mvp)의 최신 기록이 이전 대기 문구에 우선한다. G2 잔여 검증과 G4 시험 설계를 이어간다. 실제 구현·운영·PG 연동·기술 버전 채택은 미승인이다.

이전 기록 · 현재 상태: G0·G1 v1.1 승인. G2 Mock UI v0.4 사용자 화면 검토 대기, G2 최종 승인 보류. [로드맵](docs/00-project/roadmap.md)에 따라 화면 의존성이 낮은 [G3 설계 초안](docs/04-design/g3/README.md)을 정리함(2026-12-28). G3 미승인, 구현 미착수.

핵심 흐름: 이벤트 수집 → 탐지 → 위험 판단 → 대응 → 조사 → 개선. 실제 업무 조치는 연계 서비스의 책임이다.

## 시작하기

| 문서 | 역할 |
|---|---|
| [제품 목표](docs/00-project/overview.md) | 목적, 범위, 책임 |
| [로드맵](docs/00-project/roadmap.md) | 구축 단계 |
| [기능 관리](docs/00-project/features.md) | 기능 범위 및 승인 상태 |
| [개발 프로세스](docs/00-project/development-process.md) | 작업 순서와 승인 Gate |
| [전체 업무 문서](docs/README.md) | 영역별 기준 문서 및 상태 |
| [AGENTS.md](AGENTS.md) | AI 공통 작업 원칙 |
| [CLAUDE.md](CLAUDE.md) | Claude Code 진입점 |
| [.claude/rules](.claude/rules) | 필수 개발·설계·보안·테스트 규칙 |
| [.claude/skills](.claude/skills) | 반복 작업 절차 |

## 문서 구조

| 영역 | 역할 |
|---|---|
| docs/00-project | 목표, 로드맵, 기능, 개발 절차 |
| docs/01-research | 규제·업계 조사 |
| docs/02-business | 요구사항, 용어, 업무·도메인 |
| docs/03-policy | 탐지·위험 판단·대응 정책 |
| docs/04-design | UI, API, DB, 아키텍처, 연동 |
| [docs/05-verification](docs/05-verification/test-strategy.md) | 테스트 전략 및 검증 결과 |
| docs/06-decisions | 업무 결정 및 기술 ADR |
| docs/07-operations (예정) | 배포, 모니터링, 장애 대응 |

예정 디렉터리는 실제 산출물이 준비될 때 생성한다. 상세 목록과 기준 문서는 [docs/README.md](docs/README.md)를 따른다.

공개 저장소에는 회사 내부 자료, 실제 고객·거래정보, 보안 현황, 운영 설정 및 비밀을 등록하지 않는다.
