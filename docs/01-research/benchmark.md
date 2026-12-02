# 국내외 FDS 벤치마킹

상태: 1차 조사 검토안 | 확인일: 2026-12-03
관련: [업무 요구사항](../02-business/requirements.md), [로드맵](../00-project/roadmap.md)

## 1. 목적 및 조사 기준
주요 국내 결제사 → 기타 국내 PG → 해외 결제 및 유사 금융 서비스 순서로 공개 기능을 비교한다. 공개 자료의 확인 사실과 본 프로젝트의 제안을 구분한다. 실제 내부 임계값·알고리즘·DB·운영 절차는 확인되지 않았다.

## 2. 주요 국내 결제사

| 업체 | 공개 자료에서 확인한 내용 | FDS 적용 제안 |
|---|---|---|
| 토스페이먼츠 | RMS에서 가맹점 심사와 모니터링 자동화, 위험 신호 대응 및 사전 시뮬레이션 | 거래 탐지와 가맹점 위험관리 경계 구분, 관찰 모드 우선 |
| 카카오페이 | 룰 기반 의심거래 탐지 및 ML 모델 운영·데이터 변화 대응 사례 | 룰 우선, 사고 피드백 및 모델 확장 고려 |
| 네이버페이 | 도용 의심 결제 대응, 결제 인증 판단 및 가맹점별 정책 협의 | 위험별 인증·차단 결정, 연계 서비스의 실행 책임 |

공식 출처:
- BEN-01 [토스페이먼츠 RMS 도입](https://www.tosspayments.com/blog/articles/RMS)
- BEN-02 [토스페이먼츠 리스크 예방법](https://www.tosspayments.com/blog/articles/38801)
- BEN-03 [카카오페이 FDS ML 기술 사례](https://tech.kakaopay.com/post/ifkakao2024-fds/)
- BEN-04 [네이버페이 FDS 운영 정책](https://developers.pay.naver.com/support/fds)

## 3. 기타 국내 PG
| 업체 | 확인 사실 또는 조사 상태 | 적용 제안 |
|---|---|---|
| KG이니시스 | KPAY 소개 및 출시 자료에서 사전·사후 FDS와 실시간 탐지 확인 | 거래 전후 이벤트 |
| NHN KCP, NICE페이먼츠, 스마트로, 다날, 헥토파이낸셜, KSNET | 기존 조사 후보. 이번 원문 재검증 미완료 | 결제수단·지급·가맹점 위험 정책 후속 조사 |

- BEN-05 [KG이니시스 KPAY](https://www.inicis.com/kpay/)
- BEN-06 [KG이니시스 출시 자료](https://www.inicis.com/blog/archives/41158)

## 4. 해외 결제 및 유사 도메인
| 업체 | 확인 내용 | 적용 제안 |
|---|---|---|
| Adyen Protect | 위험 프로파일, 사용자 정의 룰, 허용·차단·심사·3DS 등 대응, 백테스트 및 위험 성과 조회 | 서비스별 정책, 대응 분리, P1 시뮬레이션 |
| Checkout.com | 운영 거래에 영향을 주지 않는 shadow test 및 과거 데이터 backtest | P0 관찰 모드, P1 과거 거래 검증 |
| 카카오뱅크 | 고객 행동 순서 기반 FDS 모델 기술 사례 | 이벤트 순서 분석 및 ML 후속 확장 |
| Stripe Radar, Kount, Cybersource, Visa, Mastercard, Feedzai | 기존 조사 후보. 이번 원문 재검증 미완료 | 정책 관리·가맹점 심사·분쟁 및 사고 조사 후속 검토 |

- BEN-07 [Adyen 위험 프로파일](https://docs.adyen.com/risk-management/create-a-risk-profile)
- BEN-08 [Adyen 룰과 대응](https://docs.adyen.com/risk-management/configure-your-risk-profile)
- BEN-09 [Checkout.com 정책 검증](https://support.checkout.com/hc/en-us/articles/29396893252626-How-can-I-ensure-my-risk-strategies-are-effective)
- BEN-10 [카카오뱅크 시퀀스 기반 FDS](https://tech.kakaobank.com/posts/2606-sequence-based-fds-model/)

## 5. 제품 적용 방향 (자체 제안)
| 업무 | 참고 | 요구사항 | 단계 |
|---|---|---|---|
| 서비스별 정책 및 위험 프로파일 | Adyen | REQ-01,03 | P0 기본 |
| 실시간·사후 탐지 | 카카오페이, KG이니시스 | REQ-02,04 | P0 |
| 위험 판단 및 대응 분리 | 네이버페이, Adyen | REQ-05,06,08 | P0 |
| 조사와 운영 피드백 | 토스페이먼츠 RMS, 카카오페이 | REQ-07,10 | P0 기본 |
| 관찰 모드 | Checkout.com | REQ-03 | P0 |
| 과거 데이터 검증 | 토스페이먼츠, Adyen | REQ-03,10 | P1 |
| 가맹점 종합 위험평가 | 토스페이먼츠 RMS | 확장 후보 | P2 |
| ML 및 시퀀스 분석 | 카카오페이, 카카오뱅크 | REQ-04 | P2 |

## 6. 표준 흐름 제안
```mermaid
flowchart TD
 A[이벤트 수집] --> B[탐지 정책 평가]
 B --> C[위험 판단]
 C --> D[대응 결정]
 D --> E[연계 서비스 업무 조치]
 E --> F[조치 결과 확인]
 F --> G[필요 시 조사 및 종결]
 G --> H[정책 개선]
 H --> B
```
토스페이먼츠 RMS의 가맹점 입점·계약·사후 위험관리 전체는 목표 확장 영역으로 참고하되 MVP에서 구현하지 않는다. 타사 공개 기능을 본 제품의 법적 의무로 해석하지 않는다.
