# 기술 기준 변경 · Kotlin과 MariaDB

> **2027-01-01 합성 MVP 설계 승인**　[승인 범위](../../06-decisions/decision-log.md#g3-mvp)가 본문의 과거 검토 상태에 우선한다. 실연동·구현·버전 채택은 별도다.

[전체 목차](README.md) · [선택 기술 기반 상세 설계](kotlin-design.md) · [연동 조건·성능·복구 목표](integration-nfr.md) · [관련 ADR](../../06-decisions/adr/technology-direction.md)

**G3 · 06-9 검토안 ｜ 2027-01-01 KST ｜ 버전 미승인**

현재 검토 기준은 이 문서의 §6이다. §1~5는 2026-12-27~30의 조사 이력이다. 당시 값과 현재 연결되는 공식 페이지의 값은 달라질 수 있다.

> **사용자 지정**　애플리케이션은 Kotlin과 Spring Boot를 기반으로 작성하고 업무 SQL은 jOOQ, 데이터베이스는 MariaDB, 배치는 Spring Batch를 사용한다. 최신 기술 우선 요청은 정식 배포판을 기준으로 해석했다. 아래 버전은 검증 후보이며 구현·운영 승인과 구분한다.

기존 Java·JdbcClient·MySQL 중심의 추천과 Spring Batch 도입 보류 의견을 대체한다. 원천이 사용하는 언어·DB 변경은 요구하지 않는다. 단일 배포물과 9개 논리 책임은 이전 설계 제안으로 유지한다.

## 1. 2026-12-27 당시 정식판과 적용 후보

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

## 6. B06 최신 안정판과 조합 검증 (2027-01-01)

[기준 main 7bd860e](https://github.com/goodsy/fds-platform/commit/7bd860e139f2be101e0b15e2f9a7c9b731c1424e). Kotlin·Spring Boot·jOOQ·MariaDB·Spring Batch 방향을 유지한다. 아래 결과는 공식 GA, 관리 버전, 지원 범위와 공개 권고를 대조한 것이다. 제품 설치·컴파일·DB 실행·무결성 검사·운영 인증은 미수행이다.

**제안**　Boot 4.2.1 관리 조합을 공통 기준으로 두고 JDK 25 LTS와 보안 패치가 포함된 Gradle 9.9.4를 우선 검증한다. 이 조합의 Kotlin Gradle 플러그인(KGP)은 공식 완전 지원 범위를 벗어난다. 범위 밖 사용을 허용하지 않는 경우 JDK 21과 Gradle 8.14.9로 비교한다. 승인 전 지원표가 바뀌면 §6.2를 다시 산정한다.

### 6.1 공식 자료 대조

[Boot 시스템 요구](https://docs.spring.io/spring-boot/system-requirements.html)와 [의존성 관리표](https://docs.spring.io/spring-boot/appendix/dependency-versions/coordinates.html)의 조회 당시 제목은 모두 4.2.1이다. 아래 관리 버전은 직접 채택하거나 설치했다는 의미가 아니다. BOM은 라이브러리 버전의 기준이고 JDK 배포판·Gradle Wrapper·DB 서버·코드 생성 플러그인을 자동으로 결정하지 않는다.

| 구성 | 공식 발표 또는 관리 버전 | FDS 판단 |
|---|---|---|
| [Oracle JDK](https://www.oracle.com/java/technologies/downloads/) · [지원 기간](https://www.oracle.com/java/technologies/java-se-support-roadmap.html) | Oracle 배포판 27.0.1.1, 25.0.5.1, 21.0.13.1 | 27은 비LTS, 25·21은 LTS. 25 우선 비교. 실제 공급사 패치·라이선스·지원 계약은 선택 전 확인 |
| [Kotlin](https://kotlinlang.org/docs/releases.html) | 최신 2.5.0, Boot 관리 표준 라이브러리와 reflect 2.4.21 | 기본 2.4.21로 시작하고 2.5.0은 차이 검증. JVM·Spring 플러그인을 한 버전으로 맞춘다 |
| [Gradle](https://gradle.org/releases/) | 9.9.4 최신, 8.14.9 유지보수 계열 | §6.2의 지원 범위와 패치를 함께 적용 |
| [Spring Boot](https://spring.io/projects/spring-boot) | 4.2.1, Framework 7.1.1, Tomcat 11.0.30 | 기존 4.2.0 후보 갱신. Java 17~27, Gradle 8.14 이상 8.x와 9.x 지원 |
| [Spring Batch](https://docs.spring.io/spring-batch/reference/index.html) | 6.1.1, BOM 동일 | 4.2.0 조사 때의 관리값 6.1.0에서 변경. JDBC JobRepository와 업무 확정 분리 검증 |
| [jOOQ](https://www.jooq.org/download/) | 3.21.10, BOM 동일 | 3.21.9에서 변경. [생성 플러그인](https://www.jooq.org/doc/latest/manual/code-generation/codegen-execution/codegen-gradle/)·codegen·runtime을 맞추고 실제 해석 결과 확인. 3.22 개발판 제외 |
| [MariaDB Server](https://mariadb.org/mariadb/all-releases/) | 13.1.2 Stable, [12.3 LTS](https://mariadb.org/mariadb-server-12-3-lts-released/) 12.3.4 | 운영 부담을 고려해 12.3.4 우선. 13.1.2 비교. 13.2 RC·13.3 Preview 제외 |
| [Connector/J](https://mariadb.com/docs/connectors/mariadb-connector-j/about-mariadb-connector-j) | 최신 GA 4.0.0, BOM 3.5.11 | 기본 3.5.11. 4.0.0은 주버전 전환 시험 분리 |
| [Spring Security](https://docs.spring.io/spring-security/reference/index.html) | 7.2.1, BOM 동일 | B04의 세션·서비스·객체 인가, 감사 실패 및 권한 회수 검증 |
| JSON·연결 풀 | BOM 기준 Jackson 3.1.9, HikariCP 7.1.0 | tools.jackson의 databind와 Kotlin 모듈 정렬. 레거시 연동만으로 Jackson 2 동시 탑재를 전제하지 않음 |
| [JUnit](https://docs.junit.org/current/user-guide/) · [Testcontainers](https://github.com/testcontainers/testcontainers-java/releases/tag/2.0.5) | 6.1.3 · 2.0.5, BOM 동일 | testcontainers-mariadb도 2.0.5. 컨테이너 불가 시 같은 버전의 격리 MariaDB로 검증 |
| [Micrometer](https://docs.micrometer.io/micrometer/reference/index.html) · Actuator | 1.18.1 · 4.2.1, BOM 기준 Logback 1.6.8 | B05의 지연·오류·적체·포화·복구 신호에 한정. 관리 경로 및 민감 라벨 노출 검증 |
| [Modulith](https://docs.spring.io/spring-modulith/reference/) · [ArchUnit](https://github.com/TNG/ArchUnit/releases/tag/v1.5.1) | 2.2.0 · 1.5.1 후보 | 테스트 도구로 비교. Boot 4.2.1과 구조 검증 전체 조합 미확인. 9개 영역 위반을 잡는 최소 구성만 선택 |
| 스키마 이력 도구 | BOM의 flyway-core·flyway-mysql 12.11.0 | 관리값 참고용. DB 버전별 지원·라이선스와 기존 이행 절차를 확인하기 전 도입 미정 |

### 6.2 지원 범위와 보안 패치를 함께 본 결과

- [KGP 지원표](https://kotlinlang.org/docs/gradle-configure-project.html)는 2.4.21에 Gradle 7.6.3~9.7.0, 2.5.0에 8.14~9.8.1을 완전 지원 범위로 표시한다. Gradle 내장 Kotlin과 애플리케이션 KGP를 구별한다. [Boot Kotlin 문서](https://docs.spring.io/spring-boot/reference/features/kotlin.html)에 따르면 Boot 플러그인은 kotlin.version을 Kotlin 플러그인 버전에 맞춘다. 2.5.0 선택 시 BOM 표만 보고 실제 라이브러리가 2.4.21로 남는다고 단정하지 않는다.
- [Gradle JVM 표](https://docs.gradle.org/current/userguide/compatibility.html)상 Gradle 실행은 Java 21에서 8.5 이상, 25에서 9.1.0 이상, 27에서 9.8.0 이상이다. 툴체인·Gradle 실행 JVM·컴파일 바이트코드·운영 JVM은 각각 기록한다. 아래 비교는 같은 JDK 세대를 쓰는 경우다.
- [GHSA-586q-8676-p43g](https://github.com/gradle/gradle/security/advisories/GHSA-586q-8676-p43g)와 [GHSA-882j-w269-vr32](https://github.com/gradle/gradle/security/advisories/GHSA-882j-w269-vr32)는 8.14.9와 9.9.4를 패치 버전으로 명시한다. 실제 영향은 사전 컴파일 Kotlin DSL 플러그인, 저장소 필터 등 사용 조건에 따라 다르다. 이번 비교에서는 두 권고에 패치된 버전만 후보로 둔다.
- 따라서 확인한 패치 후보 중 **JDK 25 실행과 KGP 완전 지원 범위를 동시에 만족하는 Gradle은 없다**. 9.8.1로 낮추면 두 권고의 영향 버전 범위에 들어간다. 9.9.4에서 실제 빌드 실패가 입증된 것도 아니다. G4 통과만으로 공식 지원 범위가 넓어지지 않는다.

| 후보 | JDK / Gradle / Kotlin | 근거와 선택 조건 |
|---|---|---|
| C 기준 대조군 | 21 / 8.14.9 / 2.4.21 | Boot·JVM·KGP 및 두 패치 조건의 문서상 교집합. Gradle 유지보수 계열과 JDK 공급사 정책 재확인 |
| A 최신 LTS 우선 검증 | 25 / 9.9.4 / 2.4.21 | Boot 관리 버전 유지. KGP 상한 9.7.0 초과. 별도 위험 검토와 빌드·테스트가 필요 |
| A의 Kotlin 변경 비교 | 25 / 9.9.4 / 2.5.0 | Kotlin 최신화만 분리. 상한 9.8.1 초과는 여전함 |
| B 최신 세대 비교 | 27 / 9.9.4 / 2.5.0 | 비LTS, KGP 범위 초과, Connector/J 권장 Java 표에 27 미기재. Kotlin JVM 대상·도구 호환 확인 전 채택 보류 |

**비교 순서**　C → JDK 21에서 Gradle만 9.9.4 → JDK만 25(A) → Kotlin만 2.5.0으로 바꿔 실패 원인을 구분한다. C에서 2.5.0을 별도 비교하면 Gradle 지원 범위 안에서 Kotlin 차이를 확인할 수 있다. JDBC·서버 주버전 변경은 A 또는 C 중 통과한 기준에서 하나씩 검증한다. 모든 조합을 상시 유지하지 않는다.

### 6.3 데이터·보안·운영 경계

1. [jOOQ JDK 표](https://www.jooq.org/download/support-matrix-jdk)의 3.21 OSS는 Java 21 기준이다. Boot의 Java 17 최솟값만으로 공개판을 선택할 수 없다. [DB 지원표](https://www.jooq.org/download/support-matrix)의 3.21 OSS MariaDB 최소 표기는 11.5다. 이전 11.4 서버를 그대로 시험 기준으로 쓰지 않는다. 12.3·13.1의 개별 SQL과 실제 코드 생성 통과는 별도다.
2. MariaDB 12.3은 innodb_snapshot_isolation 기본값이 ON으로 바뀌었다. B03의 일관 읽기·잠금 읽기·정정 경합과 충돌 시 전체 롤백을 두 연결로 확인한다. [Connector/J 4.0.0](https://mariadb.com/docs/release-notes/connectors/java/4.0/4.0.0)은 Java 17 이상이며 TLS 기본 동작 및 LOB 처리 등이 달라졌다. 3.5와 4.0 모두 서버 신원 확인·인증서 갱신·타임아웃·재접속을 명시적으로 검증한다.
3. [Spring 권고 목록](https://spring.io/security/)에서 확인한 [CVE-2026-59402](https://spring.io/security/cve-2026-59402/) 및 [59421](https://spring.io/security/cve-2026-59421/)의 Authorization Server 관련 7.2 수정 버전은 7.2.1이다. 해당 구성의 실제 포함 여부를 확인한다. [Framework 권고](https://spring.io/security/cve-2026-123897/)와 [Micrometer 권고](https://spring.io/security/cve-2026-123887/)의 명시된 영향 범위에 각각 7.1.1과 1.18.1은 없다. 이는 일부 권고 대조이며 전체 취약점·전이 의존성 검사가 아니다.
4. 최소 운영 후보는 기존 지표 수집 경로와 Actuator·Micrometer다. DB 접속 정보·토큰·원문 SQL·객체 ID를 노출하지 않는다. 외부 모니터링 제품·브로커·분산 캐시는 B05의 실측 조건 없이 추가하지 않는다.

### 6.4 검증 단계와 종료 조건

| 검증 항목 | 구현 승인 후 G4에서 요구할 증거 |
|---|---|
| 빌드 재현 | 깨끗한 환경의 JDK 공급사·패치, Wrapper와 플러그인·저장소·배포 해시, 잠금 파일, 실제 해석된 컴파일·실행·테스트·코드 생성 의존성. 라이선스·알려진 취약점·예외 승인 대조 |
| Kotlin·jOOQ | 빈 DB에서 이행 → Kotlin 생성 → 재생성 차이 확인 → 컴파일. 금액·시간대·NULL·판본과 JSON 왕복, 다른 서비스 참조 차단 |
| B01·B03 | 동일 E4 동시 수신과 역순 정정, §15의 9개 경합 명세, 실제 연결·트랜잭션 관리자와 강제 롤백 대조 |
| B02·Batch | 영속 JobRepository 초기화·재시작, 업무 확정 전후 강제 중단, 복원 후 구 작업자와 중복 기여 차단 |
| B04 | 세션 만료·CSRF·직접 API 인가·회수·감사 실패·관리 경로 노출·금지 표식 검사 |
| B05 | 같은 부하에서 p95·p99·미완료·복구·메모리와 변경 전후 차이, 관측 경로 장애 시 원 업무 영향 확인 |
| 구조·AI 검증 | 허용 구조와 의도적 위반이 각각 통과·실패하는지, 대상 0개인데 통과하지 않는지, 독립 기대값과 테스트 발견 수 확인 |

**G3-B06 미해소**　사용자 지정 기술 방향은 유지한다. 공식 범위 내 비교군을 우선할지, JDK 25를 우선하고 KGP 지원 차이를 검증 대상으로 수용할지 결정이 필요하다. 선택 직전 최신 패치·지원 상태·보안 권고를 재확인하고 위험과 G4 기대값을 독립 검토한다. G3 승인, 구현 착수, G4 실행 검증 및 G6 운영 승인은 각각 별도다. G2 잔여 검증 및 BD/IR 24건 인계는 유지한다.

### 6.5 B06 합성 MVP 단일 검증 조합 제안 · 2027-01-01

**§6.2의 C를 우선 심사한다.** 개발 방향 A와 빌드 후보 기호는 별개다. 소규모 팀은 하나의 기준 빌드만 유지한다. §6.1의 최신판 목록과 실제 적용 후보를 구별한다.

| 영역 | 첫 검증 후보 | 선택 근거와 제외 조건 |
|---|---|---|
| 실행·빌드 | JDK 21 LTS · Gradle Wrapper 8.14.9 · Kotlin JVM/Spring 2.4.21 | 빌드 JVM·툴체인·컴파일 대상·실행 JVM을 21로 맞춘다. [Gradle JVM 표](https://docs.gradle.org/current/userguide/compatibility.html), [Boot 요구사항](https://docs.spring.io/spring-boot/system-requirements.html), [KGP 표](https://kotlinlang.org/docs/gradle-configure-project.html)와 §6.2의 두 보안 수정 버전 대조 |
| 프레임워크 | Spring Boot 4.2.1 · Spring Batch 6.1.1 | [Boot 관리표](https://docs.spring.io/spring-boot/appendix/dependency-versions/coordinates.html)의 Kotlin 라이브러리와 일치. JDBC JobRepository와 실제 업무 확정 대사 |
| 저장·생성 | jOOQ OSS 3.21.10 · MariaDB Server 12.3.4 LTS · Connector/J 3.5.11 | [jOOQ Java](https://www.jooq.org/download/support-matrix-jdk)·[DB 지원표](https://www.jooq.org/download/support-matrix), [MariaDB 릴리스](https://mariadb.org/mariadb/all-releases/) 및 Boot 관리표 대조. 생성 도구·런타임 버전을 정렬하고 실제 SQL·판본 경합은 G4 확인 |

위 표의 공식 자료와 §6.2의 두 보안 권고를 다시 확인했다. Kotlin 2.5.0의 Gradle 완전 지원 상한은 9.8.1, 2.4.21은 9.7.0이다. Gradle 9.9.4는 두 상한을 넘는다. JDK 25 실행은 Gradle 9.1 이상이 필요하다. 따라서 현재 두 권고의 수정 버전과 완전 지원을 함께 요구하면 JDK 25 조합을 우선하지 않는다. 지원 범위 밖이라는 사실만으로 빌드 실패를 단정하지 않는다.

**채택 조건**　C는 구세대 빌드 도구의 유지보수 부담이 있다. 사용자 채택 전 배포판·패치·지원 기한·라이선스와 최신 보안 공지를 확인한다. 유지 가능한 배포판이나 수정 경로가 없으면 채택을 보류한다. JDK 25와 패치된 Gradle 9 계열이 KGP 지원 범위에 함께 들어오면 그때 동일 시험으로 전환을 비교한다. 임의의 지원 예외나 보안 패치 하향은 제안하지 않는다.

**실행 증거**　§6.4 전체와 [B05 §8.9](integration-nfr.md)를 같은 잠금 파일과 DB 판본에서 검증한다. 깨끗한 환경 두 곳의 의존성 해석과 코드 생성 차이, 실제 테스트 발견 수, 경합·복구·보호·부하 결과를 기록한다. 차이가 설명되지 않거나 필수 시험이 누락되면 미통과다. 이번 대조는 문서 기준이며 전체 전이 의존성 검사·빌드·실측·버전 확정은 수행하지 않았다.

**유지보수 재점검(2027-01-01)**　[Gradle 지원표](https://gradle.org/services/)에 8.14.9는 직전 주버전의 마지막 부버전으로 공개 보안 수정 대상에 포함되며 수정 기한 보장은 없다. [8.14.9 릴리스 기록](https://docs.gradle.org/8.14.9/release-notes.html)에서 두 보안 수정을 확인했다. 공개 지원 종료·필요한 패치 부재·지원 범위 변경 시 §6.5 조합을 다시 검토한다. 유료 지원 도입을 전제하지 않는다.
