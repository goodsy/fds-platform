---
name: code-review
description: 구현 변경분, 테스트 코드 및 금융 안전성 회귀 위험을 검토할 때 사용한다.
---
# code-review

1. 변경 diff, 승인 계약 및 테스트 기준을 확인한다.
2. 정책 위반, 데이터 정합성, 중복·재처리, 인증·인가, 민감정보, 장애 및 감사 결함을 검토한다.
3. 불필요한 복잡성, 범위 외 변경, 테스트 누락을 검토한다.
4. 지적 사항에 위험도·파일/위치·재현 조건·권장 수정안을 제시한다. 추정과 확인 사실을 구분한다.
5. 수정 후 영향 범위 테스트 및 최종 Gate를 확인한다. 미실행은 미검증으로 보고한다.

## 기준 고정과 두 축 검토

- 검토 기준점(커밋·브랜치)을 먼저 정하고 `git rev-parse`로 확인한다. 대상은 `git diff --merge-base <기준점>`과 추적되지 않은 파일이다. 기준점이 잘못됐거나 diff가 비어 있으면 검토를 시작하지 않고 보고한다.
- 기준점 고정과 diff·작업 트리 상태 수집은 요청자나 `fds-verifier`가 한다. 명령을 실행할 수 없는 `fds-reviewer`는 전달받은 diff 파일·revision·상태 목록으로 검토하고, 받지 못하면 `INSUFFICIENT_EVIDENCE`로 판정한다.
- **기준 축**: AGENTS.md, CLAUDE.md, `.claude/rules/*.md` 위반을 규칙 파일과 문장으로 인용한다.
- **승인 축**: features·requirements·정책·G3 설계 중 해당 승인 문서와 대조해 누락·부분 구현, 요청 없는 동작, 잘못 구현된 요구, 문서와 코드의 불일치를 승인 문장 인용과 함께 찾는다.
- 두 축의 결과는 합치거나 순위를 섞지 않고 나란히 보고한다. 한 축의 통과가 다른 축의 실패를 가리지 않게 하기 위해서다.
- 시험 삭제·비활성화·skip, 근거 없는 금액·상태·권한·탐지 기대값 변경은 지적 사항이다.
- 금융 안전성·거래 제한·보안·정합성 변경은 작성과 분리된 `fds-reviewer`로 검토한다. 분리 검토를 못 했으면 자체 점검으로 표시한다.

판정: `REVIEW_PASS` / `CHANGES_REQUIRED` / `INSUFFICIENT_EVIDENCE`(diff·승인 기준·실행 증거 부족). 리뷰 판정은 G3·G6 사용자 승인을 대신하지 않는다.

산출물: 리뷰 결과, 수정 우선순위, 검증 증거 및 잔여 위험.

두 축 검토 방식은 pg-lab `standards-review`(Matt Pocock skills, MIT)를 참고했다. 고지는 [LICENSE-mattpocock-skills](../LICENSE-mattpocock-skills)에 있다.
