# 문서 안내

**2027-01-01 · 합성 MVP G3 설계 최종 승인**　G0·G1 v1.1과 G2 v0.8.2 A안 데스크톱 핵심 기준선을 유지한다. [G3 설계](04-design/g3/README.md) 및 [승인 범위](06-decisions/decision-log.md#g3-mvp)의 최신 기록이 이전 대기 문구에 우선한다. G2 잔여 검증과 G4 시험 설계를 이어간다. 실제 구현·운영·PG 연동·기술 버전 채택은 미승인이다.

이전 기록 · 현재 상태: G0 v1.1 및 G1 통합 기준선 v1.1 사용자 최종 승인(2026-12-10). 기존 G1 세부 23/23 및 CR-G1-01~10 B안 10/10 승인 유지(CR-G1-08~10 포함). 03·04 변경분 독립 재검토 완료, 잔여 G1 차단 0건. G2-D01~07 B안 7/7 사용자 승인(2026-12-12); G2 v0.5 핵심 UX 사용자 승인(사용자 전달 승인 상태); v0.7·v0.8 보존, v0.8.1 보존, v0.8.2 보정 Mock 및 재검토 기록 등록, 개별 27개 18 통과/9 부분/0 실패, 28개 회귀 및 12개 추가 모의 그룹 통과, 주요 데스크톱 브라우저 직접 검수 완료; G2 v0.8.2 데스크톱 중심 핵심 화면 기준선 사용자 최종 승인(A안, 2027-01-01; 잔여 화면 검증 유지·G3 상세 설계 진행 승인). 2026-12-24 [진행 계획](00-project/roadmap.md)에 따라 화면 의존성이 낮은 [G3 설계 초안](04-design/g3/README.md)을 정리함(2026-12-28). 2026-12-30 [G3 독립 재검토 20건 보완안](04-design/g3/precheck.md) 작성; 차단 6건 미해소 및 변경분 독립 재검토 대기. G3 미승인, 구현·시험·운영 미착수. 기존 승인 범위와 이력 보존. G0 v1.1 및 CR-G1-01~10 상세 승인 절이 충돌하는 과거 서술에 우선한다. 과거 승인 대기 문구는 당시 이력이며 후보 정책·기술 계약·운영값까지 확정된 것은 아니다.

| 영역 | 기준 문서 | 상태 |
|---|---|---|
| 제품 목표 | [overview](00-project/overview.md) | G0 v1.1 제품 방향 승인 · G1 v1.1 통합 승인 |
| 개발 계획 | [roadmap](00-project/roadmap.md) | 합성 MVP G3 승인, G4 시험 설계 |
| 개발 프로세스 | [development-process](00-project/development-process.md) | 승인 |
| 기능 관리 | [features](00-project/features.md) | FDS-001~008 G0·G1 v1.1 승인; FDS-009~010 후보; 구현·시험 미착수 |
| 벤치마킹 | [benchmark](01-research/benchmark.md) | 1차 조사 보강 검토안 · G0 제품 반영 범위 확정 |
| 규제 | [regulatory-requirements](01-research/regulatory-requirements.md) | 2차 조사 검토안 · D-21·23 원칙 승인 · 개별 적용성 및 일부 원문 미확인 · G0 제품 원칙 승인 |
| 요구사항 | [requirements](02-business/requirements.md) | REQ-01~10 · AC-01~10 및 CR-SEC-01~17 G0 v1.1 범위 승인(P1/P2 후보 유지) |
| 업무·도메인 | [glossary](02-business/glossary.md), [domain-model](02-business/domain-model.md), [business-flow](02-business/business-flow.md), [use-cases](02-business/use-cases.md) | G1 v1.1 통합 승인 · 검증 계획 미실행 |
| 탐지·대응·운영 정책 | [event-policy](03-policy/event-policy.md), [detection-policy](03-policy/detection-policy.md), [risk-policy](03-policy/risk-policy.md), [response-policy](03-policy/response-policy.md), [exception-policy](03-policy/exception-policy.md), [investigation-policy](03-policy/investigation-policy.md), [audit-policy](03-policy/audit-policy.md) | G1 v1.1 통합 승인 · 운영값/기술 계약 미승인 |
| G3 시스템 설계 | [전체 목차](04-design/g3/README.md), [기술 방향 ADR](06-decisions/adr/technology-direction.md) | 합성 MVP 설계 승인 · 실제 PG 연동 전 추가 근거 6건 유지 |
| UI·API·DB·연동 설계 | [화면 설계 입력](04-design/ui/screen-design.md), [Mock 검증 계획](04-design/ui/ui-verification.md) | 보안 UX 및 G2-D01~07 승인 · [Mock v0.8.2](04-design/ui/mock/FDS_G2_Mock_v0.8.2.html) 핵심 화면 승인 · [재검토 결과](04-design/ui/review-v0.8.md) · 모의 DOM 28개 회귀/12개 추가 그룹 통과, 27개 개별 18/9/0·[G3 인계](00-project/roadmap.md) 정리 · [최종 승인 검토 및 잔여 인계](04-design/ui/ui-verification.md#09--v082-최종-승인-검토-및-g3g4g6-인계-2027-01-01) · G2 핵심 화면 승인(A안), 잔여 검증 유지 · G3 합성 범위 승인 |
| 검증 | [G4 테스트 설계](05-verification/test-strategy.md) | 합성 MVP 초안 · 미실행 |
| 결정사항 | [decision-log](06-decisions/decision-log.md) | G0 v1.1 승인(D-01, D-02, D-07, D-09, D-21, D-23 및 MVP 범위/유형, CR-D01~08) · G1 세부 23/23 승인(D-03~06, D-07 상세, D-08, D-10, D-12~20, D-24~30) 및 CR-G1-01~10 · RV-01~09, CR-RV-01~10, BD/IR 24건 통합 · G1 v1.1 전체 승인; D-11 실제 강제 기간/해제 후속 범위, D-22 공동룰 원문/적용성 미확인 |
| 운영 | 07-operations/ | 미착수 |

## 영역별 산출물 계획

- 00-project: 목표, 로드맵, 기능 대장, 개발 절차.
- 01-research: 벤치마킹 및 규제 원문·적용 범위 조사.
- 02-business: requirements, glossary, business-flow, domain-model, use-cases.
- 03-policy: event, detection, risk, response, exception, investigation, audit 정책.
- 04-design: architecture, ui/, api/, database/, integration/.
- 05-verification: test-strategy, detection-scenarios, integration-test, performance-test, results/.
- 06-decisions: decision-log, adr/.
- 07-operations: deployment-guide, monitoring-guide, incident-response, rollback-guide.

예정 파일·디렉터리는 필요할 때 생성한다. 읽는 순서는 제품 목표 → 조사 근거 → 요구사항 → 업무·정책 → 설계 → 검증 → 운영이다.

문서는 목적, 상태, 관련 문서를 표시하고 필요한 경우 ID, 근거, 우선순위, 검증 기준을 관리한다. 상태는 작성 예정 / 검토안 / 승인 / 구현 완료 / 검증 완료로 구분한다. 조사 확인 수준과 업무 승인은 별개다. Git 이력이 기본 변경 기록이며 업무 결정은 decision-log, 기술 결정은 adr/에서 관리한다.

AI 지침은 [AGENTS.md](../AGENTS.md), [CLAUDE.md](../CLAUDE.md), [rules](../.claude/rules), [skills](../.claude/skills)를 참고한다.

## 이전 변경 기준선 (G0 승인 당시 이력)
2026-12-10: G0 v1.1 및 CR-D01~08 사용자 승인. [요구사항](02-business/requirements.md)의 v1.1 절과 [기능](00-project/features.md)의 v1.1 증분, [결정대장](06-decisions/decision-log.md)의 변경 승인 기록이 현재 범위 기준이다. 상단 v1.0 표기는 이전 승인 이력이며 충돌 시 v1.1 승인 절 우선. G1 기존 23/23 승인 유지, 변경 상세 및 전체 승인 대기. G2~G6·구현·검증 미착수.

## G1 v1.1 상세 변경 검토안 인덱스 (승인 전 이력)
03 업무 문서 4종 및 04 정책 문서 7종의 G1 v1.1 변경 검토 절 작성. [결정대장](06-decisions/decision-log.md)의 CR-G1-01~07 추천안은 승인 전. G0 v1.1 승인 범위와 기존 G1 세부 23/23 승인 이력을 구분한다. G1 통합 정합성 검토 및 사용자 재승인 후 G2 진입. 실제 시험 미수행.

## 이전 G1 통합 기준선 v1.1 최종 승인 검토 상태 (7/7 승인 당시 이력)
기존 G1 세부 결정 23/23 및 CR-G1-01~07 B안 7/7 승인(2026-12-10), [결정대장](06-decisions/decision-log.md)의 CR-RV-01~10 정합성 정비 및 최종 승인 검토안 참조. G0 v1.1 범위·기존 기능 의존성·REQ/AC 유지. 과거 v1.0 범위/상태 또는 G1 상세 미승인 표현은 당시 이력이며 이 절 우선. G1 전체 사용자 승인 전 G2 착수 금지. 실제 시험·독립 기술 설계 리뷰·운영 미수행.

## 이전 기준선 — 독립 재검토 반영 당시 이력
G0 v1.1 및 기존 G1 세부 23/23 + CR-G1-01~10 B안 10/10 상세 승인(2026-12-10). 독립 재검토 24건에 대한 총괄 문서 정비 반영; 변경분 독립 재검토 및 G1 전체 최종 승인 대기. G2 착수 금지; 기술·구현·시험·운영 미승인.
[결정대장](06-decisions/decision-log.md)의 CR-G1-08~10 승인 및 기존 CR-RV-01~10에 연결한 BD/IR 24건 대응표와 G3/G4/G6 필수 인계를 참조한다. 기존 G0 범위·REQ·AC·기능 ID와 승인 이력 변경 없음. 이전 7/7 상세 승인 및 승인 대기 표기는 당시 이력이며 이 절이 현재 상태 기준이다. 실제 시험/운영 미수행.


## G1 v1.1 최종 승인 상태 (2026-12-10)
G0 v1.1 및 G1 통합 기준선 v1.1 사용자 최종 승인(2026-12-10). 기존 G1 세부 23/23 및 CR-G1-01~10 B안 10/10 승인 유지(CR-G1-08~10 포함). 03·04 변경분 독립 재검토 완료, 잔여 G1 차단 0건. G2 화면/입출력 시나리오 설계 착수 가능(미착수); G2·G3 승인, 구현·시험·운영은 별도이며 미수행.
[결정대장](06-decisions/decision-log.md)의 G1 통합 기준선 v1.1 최종 승인 절 및 24건 독립 재검토 대응·필수 Gate 인계 참조. 과거 승인 대기 표현은 당시 이력이며 현재 승인 상태는 상단 및 이 절 우선. 기존 정책과 후보/제외 범위, 실제 적용성 미확인, G3/G4/G6 필수 검증·차단 조건 유지. 합성 시험 미실행, 실제 운영 미승인.


## G2 추가 보안 UX 통합 방향 승인 (2026-12-11)
G2 최초 검토 착수; 추가 보안 UX 통합 B안 사용자 승인(2026-12-11), 상세 설계/Mock 미완료, G2-D01~07 및 G2 최종 승인 대기; G3·구현·시험·운영 미승인/미수행.
[설계 입력](04-design/ui/screen-design.md) · [검증 계획](04-design/ui/ui-verification.md). 기존 G0/G1 승인·ID·범위·인계 유지; 이전 G2 미착수 표기는 당시 이력이다.

## G2 진행 현행화 (2026-12-12)
G2-D01~07 B안 7/7 사용자 승인(2026-12-12); 1차 핵심 UI-001~010 상세 초안 및 합성 Mock 제작, 사용자 화면 검토 대기; 2·3차 및 G2 최종 미승인; G3·실제 구현·시험·운영 미수행. 기존 G0/G1 및 추가 보안 B안 유지. 이전 상태는 당시 이력. [결정대장](06-decisions/decision-log.md).

## G2 v0.2 검토안 (2026-12-22)
[화면 상세 및 최소 통제 기준](04-design/ui/screen-design.md) · [Mock v0.2](04-design/ui/mock/index.html) · [검증](04-design/ui/ui-verification.md). 사용자 검토 대기, 2·3차 및 G2 최종 미승인. 기존 기준선/승인/필수 인계 유지.

## G2 v0.3 스타일 개선안 (2026-12-22)
[핵심 Mock v0.3](04-design/ui/mock/index.html) 및 [화면 설계](04-design/ui/screen-design.md) 사용자 검토 대기. 기존 범위 및 Gate 상태 유지.

## G2 v0.4 구조 개선안 (2026-12-22)
[핵심 Mock v0.4](04-design/ui/mock/index.html) 및 [화면 설계](04-design/ui/screen-design.md) 사용자 검토 대기. 범위 및 Gate 상태 유지.
