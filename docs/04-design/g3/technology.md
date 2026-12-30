# 기술 기준 변경 · Kotlin과 MariaDB

[전체 목차](README.md) · [선택 기술 기반 상세 설계](kotlin-design.md) · [연동 조건·성능·복구 목표](integration-nfr.md) · [관련 ADR](../../06-decisions/adr/technology-direction.md)

**G3 · 06-9 검토안 v0.2　｜　2026-12-27 KST　｜　기술 방향 반영**

> **사용자 지정**　애플리케이션은 Kotlin과 Spring Boot를 기반으로 작성하고 업무 SQL은 jOOQ, 데이터베이스는 MariaDB, 배치는 Spring Batch를 사용한다. 최신 기술 우선 요청은 정식 배포판을 기준으로 해석했다. 아래 버전은 검증 후보이며 구현·운영 승인과 구분한다.

기존 Java·JdbcClient·MySQL 중심의 추천과 Spring Batch 도입 보류 의견을 대체한다. 원천이 사용하는 언어·DB 변경은 요구하지 않는다. 단일 배포물과 9개 논리 책임은 이전 설계 제안으로 유지한다.

## 1. 최신 정식판과 프로젝트 적용 후보

| 구성 | 공식 자료에서 확인한 버전 | 적용 판단 |
|---|---|---|
| [Kotlin](https://kotlinlang.org/docs/releases.html) | 2.5.0 | 컴파일러·Spring 플러그인·표준 라이브러리·리플렉션 버전 정렬 |
| [JDK](https://www.oracle.com/java/technologies/java-se-support-roadmap.html) | 27 일반 지원, 25 LTS | 최신 기준 JDK 27 우선 검증. 비LTS이므로 다음 JDK 전환 일정을 함께 확인 |
| [Spring Boot](https://docs.spring.io/spring-boot/system-requirements.html) | 4.2.0 | JVM 기반 MVC 후보. Java 27과 Gradle 9.x 지원 범위 확인 |
| [Gradle](https://gradle.org/releases/) | 9.9.4 | 보안 패치된 최신판 우선 호환성 비교. 9.8.1은 공식 완전 지원 상한이지만 보안 검토 결과에 따라 실행 후보에서 제외 (§5) |
| [jOOQ](https://www.jooq.org/download/) | 3.21.10 | 공개판 우선. 코드 생성과 실행 버전을 함께 맞춘다 |
| [MariaDB Server](https://mariadb.org/mariadb/all-releases/) | 13.1.2 Stable | 13.2 RC·13.3 Preview 제외. 실제 서버 지원 기간·반입·복원 도구 확인 |
| [MariaDB Connector/J](https://mariadb.com/docs/release-notes/connectors/java/4.0/4.0.0) | 4.0.0 GA | 부트 기본 관리 버전과 주 버전이 다르므로 연결·타임아웃·자료형 매핑 회귀 우선 |
| [Spring Batch](https://docs.spring.io/spring-batch/reference/index.html) | 6.1.1 | 파일 수집·마감 대사·승인된 복구에 적용 |
| [Spring Modulith](https://docs.spring.io/spring-modulith/reference/) | 2.2.0 | 구조 검증 후보. Kotlin 패키지와 실제 의존 검출 확인 후 적용 |

**버전 경계**　[Kotlin Gradle 플러그인 지원표](https://kotlinlang.org/docs/gradle-configure-project.html)에 따르면 2.5.0의 완전 지원 범위는 Gradle 8.14~9.8.1이다. [Gradle JVM 호환표](https://docs.gradle.org/current/userguide/compatibility.html)에서 JDK 27 실행은 9.8.0부터 가능하다. 따라서 9.8.1은 두 호환성 조건을 충족하지만 보안 권고의 영향 범위에 있다(§5). 9.9.4는 KGP 완전 지원 상한 밖이며 동작 불가로 단정하지 않고 독립 호환성 확인 대상으로 둔다. 정식 채택 전 최신 패치와 지원 상태를 재조회한다.

### Spring Boot가 관리하는 버전과 차이

[Spring Boot 4.2.0 관리 목록](https://docs.spring.io/spring-boot/appendix/dependency-versions/coordinates.html)의 Kotlin 표준 라이브러리는 2.4.21, jOOQ는 3.21.9, Spring Batch는 6.1.0, MariaDB 드라이버는 3.5.11이다. 이 값은 DB 서버 버전과 별개다. 최신 조합을 만들려면 관리 버전과의 차이를 명시하고 실제 해석된 의존성 목록을 비교해야 한다. 기본 조합과 최신 조합을 같은 합성 사례로 시험하고 실패한 구성 요소를 개별 격리한다.

## 2. 데이터 접근과 모듈 경계

| 영역 | 설계 제안 | 검증 기준 |
|---|---|---|
| Kotlin | 업무 코드는 Kotlin 단일 언어, 빌드는 Gradle Kotlin DSL. 미확인·미수행·실패를 구분 | 알 수 없는 원천 코드나 빈 금액이 정상 또는 0원으로 바뀌지 않음 |
| jOOQ | FDS 스키마 변경 이력에서 임시 검증 DB를 만들고 Kotlin 타입 생성. 생성 코드는 소유 영역 안에서만 사용 | 변경된 열·타입을 다시 생성하고 컴파일한다. 타 영역의 테이블을 직접 수정하지 않는다 |
| MariaDB | 원천과 분리된 FDS 저장 범위에서 원 사건·시도·판본과 유효 기여 관리 | 같은 성공 두 번 전달 시 유효 성공 한 번. 상충 판본은 임의 덮어쓰기 금지 |
| Spring Batch | 실행 이력과 재시작 지점은 영속 저장한다. 업무상 중복 여부와 판정 이력은 소유 영역에서 확인 | 재기동·같은 파일 재실행·정정본 처리 후에도 유효 집계와 감사 근거 유지 |

[jOOQ 지원표](https://www.jooq.org/download/support-matrix)에서 3.21 공개판의 MariaDB 최소 버전은 11.5다. 13.1.2는 최소 조건을 충족한다. [KotlinGenerator](https://www.jooq.org/doc/latest/manual/code-generation/codegen-output-languages/kotlingenerator/)를 후보로 두고 실제 코드 생성과 SQL 실행은 별도 확인한다. 표에 기재된 최소 버전만으로 개별 조합의 동작을 보증하지 않는다.

## 3. 배치와 상시 탐지를 나누는 기준

| 처리 | 실행 후보 | 중단·복구 시 확인 |
|---|---|---|
| 거래 후 사건 수신과 평가 | 상시 수신 후 보존된 작업을 독립 처리 | FDS 장애가 원 승인 응답을 기다리게 하지 않는다. 예약 유실 시 미완료를 찾는다 |
| 레거시 마감 파일 | Spring Batch에서 마감 판본 확인, 행별 검증·변환, 소유 영역 반영 | 같은 파일의 재시작과 변경된 정정본 분리. 확정된 행이 다시 들어와도 중복 효과 없음 |
| 누락 대사 | Spring Batch에서 기대 목록과 유효 사건·미완료 대조 | 정상 0건·기대 불명·누락을 구분. 확인된 차이만 보완 후보로 제시 |
| 복구 | 승인된 서비스와 구간만 대상으로 제한 실행 | 신규 처리 지연과 원천 만료 기한을 함께 관찰한다. 외부 결과 불명은 자동 재발송 보류 |

[Spring Batch 저장소](https://docs.spring.io/spring-batch/reference/job/configuring-repository.html)는 재시작을 위해 JDBC 기반 영속 JobRepository를 검토한다. 업무 SQL을 jOOQ로 통일해도 프레임워크 내부의 JDBC 사용은 유지한다. 실행 시각만 바꿔 새 작업을 계속 생성하지 않는다. 서비스·원천·업무 구간·파일 판본 등 동일 작업을 설명할 근거를 검토한다. 별도 스케줄러 제품과 운영 주기는 미정이다. 과거 전체 위험 재탐지는 기존 P1 후보로 유지한다.

## 4. 구현 승인 이후의 검증 순서

1. §5의 보안 패치·호환성 후보 중 허용된 조합을 선택해 같은 컴파일·시험·코드 생성을 반복한다. 보안 위험이 남은 9.8.1은 직접 실행 기준으로 삼지 않는다.
2. 실제 MariaDB 계열 시험 환경에서 jOOQ 생성 타입, 금액·시간 정밀도, null 처리와 변경 행 수를 검증한다. 드라이버 변경에 따른 연결 실패·복구도 비교한다.
3. 카드 승인 성공 E4 120원을 동시에 전달하고 정정 후 구판을 재전송한다. 성공 1회·현재 110원, 최초 판단 근거 120원을 확인한다.
4. 배치의 업무 기여 확정 직후와 진행 기록 전후에 각각 중단한다. 재시작 후 중복 기여·누락·미완료와 합성 알림 접수 여부를 대조한다.
5. 같은 조건에서 신규 수신과 파일 복구 동시 부하를 비교한다. 원 승인 영향 및 허용 지연·복구 목표가 정해지기 전 성능 통과를 선언하지 않는다.

**상태**　공식 자료 기반 기술 검토와 문서 갱신만 수행했다. G2 입출력 재검증, G3 독립 검토와 승인, G4 실행 시험, G6 실운영 승인 및 BD/IR 24건 인계를 유지한다.

## 5. 독립 재검토 보완 — G3-B06 (2026-12-30, 버전 미승인)

**확인 사실** (2026-12-30 공식 자료 재조회, 실제 빌드 미실행):

- [KGP 지원표](https://kotlinlang.org/docs/gradle-configure-project.html): Kotlin 2.5.0은 Gradle 8.14~9.8.1, 2.4.21은 7.6.3~9.7.0 완전 지원.
- [Gradle JVM 호환표](https://docs.gradle.org/current/userguide/compatibility.html): JDK 25는 Gradle 9.1 이상, JDK 27은 9.8 이상. JDK 21은 8.14.x에서도 지원.
- [Gradle 보안 권고 GHSA-586q-8676-p43g](https://github.com/gradle/gradle/security/advisories/GHSA-586q-8676-p43g): 9.8.1은 영향 범위(9.0.0~9.9.3) 안에 있다. 공개 패치 버전은 9.9.4 및 8.14.9. 사전 컴파일 Kotlin DSL 플러그인 사용 등 실제 영향 조건을 확인해야 하며 모든 일반 Kotlin DSL 빌드가 취약하다고 단정하지 않는다. 영향 범위의 버전을 호환성만으로 채택하지 않는다. [전체 보안 권고](https://github.com/gradle/gradle/security/advisories)를 함께 대조한다.
- [Boot 시스템 요구](https://docs.spring.io/spring-boot/system-requirements.html): Boot 4.2.0은 Java 17~27, Gradle 8.14+ 및 9.x를 지원한다. 다른 라이브러리의 최소 JDK는 별도 조건이다.
- [MariaDB 릴리스](https://mariadb.org/mariadb/all-releases/)에서 12.3.4 LTS와 13.1.2 Stable을 확인. [12.3 LTS 발표](https://mariadb.org/mariadb-server-12-3-lts-released/)는 innodb_snapshot_isolation 기본값 변경을 명시한다. 실제 격리·정정·동시 갱신·복원 시험에 포함한다.

| 비교 후보 | 구성 | 장점 | 남은 검증 |
|---|---|---|---|
| A 안정 운영 중심 | JDK 25 LTS, Gradle 9.9.4, Boot 4.2 관리 Kotlin/jOOQ/Batch/Driver, MariaDB 12.3 LTS | 관리 의존성·지원 기간 우선 | Gradle이 KGP 완전 지원 상한 밖; 조합 시험·보안 재조회 |
| B 최신 중심 | JDK 27, Gradle 9.9.4, Kotlin 2.5.0, 최신 jOOQ/Batch/Driver와 MariaDB 13.1 | 최신 안정판 우선 요청에 부합 | 비LTS 지원 주기, KGP 지원 상한 밖, BOM 이탈·드라이버 주버전 변경 |
| C 보수적 비교 | JDK 21, Gradle 8.14.9, Boot 4.2 관리 조합, MariaDB 12.3 LTS | 확인한 KGP/JVM/Boot 범위와 해당 보안 권고 패치 교집합 | 최신성 낮음, 다른 보안 권고 및 jOOQ 배포판·실제 호환성 확인 |

jOOQ 3.21 공개판의 [다운로드 배포판](https://www.jooq.org/download/versions) Java 조건과 [DB 지원표](https://www.jooq.org/download/support-matrix)를 대조한다. 단일 보안 권고의 패치 여부가 전체 안전성을 보증하지 않는다. Wrapper 배포본 무결성, 의존 잠금·검증, 플러그인/전이 의존성·취약점·라이선스 및 사내 반입 조건을 확인한다. 선택된 조합의 빌드·코드생성·MariaDB 통합·Batch 재시작·동시성 시험은 구현 승인 후 G4에 인계한다. G3는 지원 근거/위험·검증 계획/기술 후보 결정을 사용자에게 요청하며, 기술 버전 확정이나 시험 통과는 기록하지 않는다.
