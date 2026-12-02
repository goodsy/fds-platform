# FDS Platform

독립형 이상거래 탐지 시스템. 신규·레거시 금융 및 결제 서비스에 적용하며 PG를 최초 적용 도메인으로 고려한다.

> 상태: 업무 설계 검토안. 구현 및 운영 검증 전.

## 시작하기
- [문서 안내](docs/README.md)
- [제품 목표](docs/00-project/overview.md)
- [로드맵](docs/00-project/roadmap.md)
- [업무 요구사항](docs/02-business/requirements.md)
- [미확정 정책](docs/06-decisions/decision-log.md)
- [작업 지침](AGENTS.md)

핵심 목표는 이벤트 수집 → 탐지 → 위험 판단 → 대응 → 조사 → 개선의 완결된 업무 흐름이다. 실제 업무 조치는 연계 서비스의 책임으로 유지한다.

공개 저장소에는 회사 내부 자료, 실제 거래정보, 비밀키 및 운영 설정을 등록하지 않는다.
