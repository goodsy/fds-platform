# FDS G3 설계 문서

**2026-12-30 · 독립 재검토 지적 보완안(미승인)**　[독립 검토 기준 커밋](https://github.com/goodsy/fds-platform/commit/ecf22693b7732b0d86c382da2fea495c776a0377) · 초안 작성 이력 5d83bec5

G0·G1 v1.1 및 G2 v0.8.2 데스크톱 중심 핵심 화면 기준선(A안, 2027-01-01)은 승인됐다. 잔여 화면 검증을 유지하며 [화면·비화면 입출력 대조](precheck.md#75-g2-a안-승인에-따른-대조-착수-2027-01-01)를 시작한다. 1차 독립 검토 지적 20건 보완안의 계약 구체화, 변경분 독립 검토 및 G3 승인은 남아 있다. 구현·운영은 미승인이다.

사용자 지정 기술 방향은 Kotlin, Spring Boot, jOOQ, MariaDB, Spring Batch다. [기술 방향 ADR](../../06-decisions/adr/technology-direction.md)을 우선하며 버전과 배포 구성은 검증 후 결정한다.

## 먼저 읽을 문서

- [승인 전 확인 목록](precheck.md)
- [선택 기술 기반 상세 설계](kotlin-design.md)
- [기술과 버전 후보](technology.md)
- [연동 조건·성능·복구 목표](integration-nfr.md)

## 단계별 설계

- [06-0·1 전체 구성과 책임](system-boundaries.md)
- [06-2 패키지와 의존성](module-boundaries.md)
- [06-3 원천 연동과 수신](event-ingestion.md)
- [06-4 Rule 실행과 판단](rule-engine.md)
- [06-5 데이터 저장과 정합성](data-model.md)
- [06-6~11 트랜잭션·복구·보호·운영·인계](reliability-and-gates.md)

## 사례와 검토 기록

- [카드 승인 합성 사례](card-scenarios.md)
- [동시성·복구 반례](recovery-scenarios.md)
- [AI 개발·테스트·리뷰](ai-workflow.md)
- [MVP 단순화 검토](mvp-review.md)
- [통합 검토 이력](architecture-review.md)

## 기술 의사결정 기록

- [Kotlin·Spring Boot·jOOQ·MariaDB·Spring Batch 방향](../../06-decisions/adr/technology-direction.md)
- [단일 모듈과 업무 경계 검증](../../06-decisions/adr/module-boundaries.md)
- [수신·평가·복구의 확정 경계](../../06-decisions/adr/recovery-boundaries.md)

## 변경 방법

- **Markdown**　같은 주제는 같은 경로에서 수정한다. 파일명에 버전을 덧붙여 사본을 늘리지 않는다. 본문 상단의 날짜와 검토 상태는 해당 원본의 이력이다. 변경 시 관련 기준과 검증 결과를 함께 갱신한다.
- **Mermaid**　도식은 해당 문서의 mermaid 코드 블록에서 편집한다. 별도 그림 사본을 관리하지 않는다.
- **HTML**　화면 Mock과 명시적으로 요청한 검토용 출력에만 쓴다. 기존 HTML은 당시 검토 기록으로 보존한다.
- **ADR**　기술 선택이 바뀌면 배경·대안·영향·검증·변경 조건을 남긴다. 승인 뒤 변경된 결정은 이전 기록과 새 기록을 연결한다. 업무 정책과 사용자 승인 이력은 기존 [결정대장](../../06-decisions/decision-log.md)을 따른다.
- **검증**　관련 문서 링크, 도식, 표, 기존 ID, BD/IR 24건의 G3·G4·G6 인계를 대조한다. 실행 시험과 문서 점검을 구분한다. 합성 예시만 사용한다.

## 읽을 때 주의할 점

기술 조합은 사용자 지정 방향을 우선한다. 개별 제품 버전은 검증 후 정한다. 과거 검토서에 나오는 파일명과 이전 추천은 작성 당시의 기록이다. 기준선과 다르면 [승인 전 확인 목록](precheck.md)과 원문을 먼저 대조한다.

현재 조치 추적 기준: [승인 전 확인 목록 §7](precheck.md). 기존 BD/IR 24건 별도 유지, G3 차단 6건은 모두 미해소이며 중요·일반·권고는 문서 보완 후 재검토 대기다.
