# 프론트엔드 상태 일관성과 회귀 검증 #426

## 기준과 보호 범위

2026-12-31 GitHub에서 확인한 [develop fb1b394](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/fb1b3940d69278c7f30b77265b9f4470fe6a6e29)에서 시작했다. 로컬 develop은 70aff3a로 181개 커밋 뒤에 있었다. #419의 [화면 조정](mvp-usability-412.md)과 #425의 [물주기·삭제 보완](android-plant-qa-423.md)이 포함된다. 기존 로컬 변경 두 건은 작업에서 제외한다.

Android를 우선한다. 주소 검색 #410, 약관 원문, iOS, 실제 알림 설정, 원격 물주기 주기와 예정일, 응답 유실 후 재시도 멱등성 #397·PR #398은 별도 작업이다. 기존 대표 이미지의 유지·교체·명시적 삭제 규칙을 보존한다. 서버, 계정, 배포 설정과 디자인은 변경하지 않는다.

## 병합 전 리뷰 후속 #435

2027-01-01 [PR #427의 e8e31d1](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/e8e31d1bd2807886c26364defb764e4b4de4e6f5)에서 확인한 [회귀 6건](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/435)을 기존 브랜치에서 수정했다. CommonPlant API와 외부 계정은 테스트 대역으로 격리했다.

| 순서 | 수정 범위 | 완료 기준 |
| --- | --- | --- |
| R1 · P0 | 물주기 중 다시 연 식물 편집 | 성공과 실패 모두 새 사진 키와 저장된 날짜를 유지한다. |
| R2 · P1 | 탈퇴 중 일시정지와 화면 종료 | 같은 탈퇴 화면에서 재시도하면 완료한 장소 정리를 건너뛴다. 화면을 새로 열면 미확정 삭제부터 확인하고 활성 계정의 장소를 다시 정리한다. 탈퇴가 확인된 세션만 종료한다. |
| R3 · P1 | 프로필의 지연된 저장 응답 | 새 초안과 더 최근에 저장한 이름을 이전 응답이 덮지 않는다. |
| R4 · P1 | 삭제된 식물의 알림 재진입 | 삭제된 상세에서 편집할 수 없고 다른 식물의 작성 중 메모가 남는다. |
| R5 · P1 | 같은 식물의 중첩 편집 | 작성 중인 이름과 사진을 지키고 실제로 폐기한 경우에만 새로 읽는다. |
| R6 · P2 | 메모 저장 실패 안내 | 다시 열린 동일 대상의 현재 폼에서 한 번만 알리고 글과 사진으로 재시도한다. |

### 재현과 수정 결과

원래 리뷰의 15건을 같은 순서로 실행했다. 수정 전 4건 통과·11건 실패, 수정 후 원본 패치와 저장소에 통합한 검사 각각 15건 통과다. 기존에 성공한 물주기 2건과 탈퇴 2건도 유지했다. 독립 리뷰에서 찾은 경계와 대조군을 포함해 호스트 테스트가 37건 늘었다.

| 범위 | 수정 전 통과 / 실패 | 수정 후 통과 / 실패 | 추가 확인 |
| --- | ---: | ---: | --- |
| R1 | 2 / 2 | 4 / 0 | 저장소 대역에 전달된 사진 키와 물 준 날짜를 확인했다. 첫 조회가 뒤늦게 끝나도 새 원본을 사용한다. |
| R2 | 2 / 3 | 5 / 0 | 터치와 알림이 같은 프레임에 겹치거나 설정을 모두 닫아도 미확정 삭제를 바로 재전송하지 않는다. 다른 로그인에는 확인 결과를 적용하지 않는다. |
| R3 | 0 / 2 | 2 / 0 | 편집을 다시 연 뒤 입력한 이름과 사진, 더 최근에 성공한 저장이 먼저 보낸 응답에 덮이지 않는다. |
| R4 | 0 / 1 | 1 / 0 | 삭제된 식물의 화면이 여러 개 쌓여도 다른 식물의 글과 사진을 지킨다. |
| R5 | 0 / 1 | 1 / 0 | 세 번째 편집을 열었다가 닫는 동안 누적 조회가 3회에서 2회로 줄었다. 초안을 폐기하면 다시 읽는다. |
| R6 | 0 / 2 | 2 / 0 | 중첩·교체 후 같은 폼에서 오류를 한 번만 알린다. 작성 화면 교체와 알림이 겹쳐도 다음 메모를 저장할 수 있다. |

R1의 별도 로컬 검사 2건은 테스트 수에 합산하지 않았다. HTTP 대역에서 Dio가 만든 multipart 바이트를 읽었다. 물주기 503 후 이름만 변경할 때 사진 키가 유지되고 날짜가 05-25에서 저장된 06-01로 바로잡혔다. 성공 시 06-03을 사용했다. 두 경우 모두 사진 파일을 다시 전송하지 않았다.

구현에 참여하지 않은 리뷰어가 이전 조회의 지연 응답, 탈퇴 화면의 수명과 터치 순서, 다른 식물의 초안 위에 쌓인 삭제 화면, 메모 작성 화면 교체를 지적했다. 추가 실패를 확인해 수정했고 재리뷰에서 새 차단 사항은 없었다.

- **호스트** · Flutter 3.35.7, Dart 3.9.2. 포맷 429개 변경 없음, 정적 분석 0건. macOS 전체 1,369건에서 1,406건으로 늘었고 실패는 0건이다. 실행 순서를 섞은 검사(시드 435)도 같았다. Linux 전용 골든 1건은 macOS에서 제외된다. Android 알림 채널 대역은 별도로 7건 통과했다.
- **커버리지** · 같은 LCOV 기준으로 전체 행 96.40% → 96.38%(8,707/9,034), 분기 91.31% → 91.36%(2,834/3,102). 핵심 행 97.62% → 97.60%(3,857/3,952), 분기 91.73% → 91.70%(1,646/1,795). 집계된 파일은 전체 236/259개, 핵심 126/130개다.
- **Android** · API를 끈 신규 debug APK 빌드 성공. API 36 전용 에뮬레이터에서 기본 패키지의 알림 진입점과 대상별 Intent 계측 2건이 통과했다. Flutter 통합 검사는 패키지명을 구분한 테스트 앱으로 실행했다. 앱 진입 1/1, 인증·탈퇴·사진 72/72, 폼 39/39가 통과했다. 폼 검사에는 원본 재현 15건이 모두 포함된다. 폼과 세션의 탈퇴 검사 10건은 겹친다. 첫 폼 실행에서 Android 키보드 여백으로 버튼 터치가 빗나간 1건은 기기의 배율을 적용하고 포커스를 해제해 다시 검증했다.
- **검증 경계** · CommonPlant 요청은 HTTP·저장소 대역으로 제어했다. 합성 사진과 앱 내부 경로 이동을 사용했다. 서버 저장, 실제 회원 탈퇴, 소셜 로그인, FCM 전송·수신은 이번에 실행하지 않았다. 아래의 실제 연동·실기기 이력은 당시 커밋의 결과다.
- **실기기** · ADB와 Flutter가 연결된 실기기를 인식하지 못해 이번 커밋의 기기 검증은 남아 있다. [Android 회귀 검사 절차](../testing-guide.md)에 따라 세션·폼·앱 진입을 확인한다. 실제 키보드에서 입력 후 저장, 알림으로 두 번 가렸다 돌아온 뒤 글·사진과 안내 횟수, 탈퇴 복귀 시 재시도 순서를 우선 확인한다.

## 구현 순서와 완료 조건

재현 또는 기존 동작 보호 테스트를 먼저 작성한다. 각 단위의 테스트와 코드를 함께 검증하고 커밋한다.

| 순서 | 조사에서 발견한 위험과 구현 범위 | 완료 조건과 검증 |
| --- | --- | --- |
| P0 · 인증 | 로그아웃 표식 한 곳의 실패가 나머지 정리까지 중단한다. 계정 전환 후 모달·동의 결과가 새 계정에 전달될 수 있다. | 저장소 실패를 주입하고 재시작한다. A가 연 확인창을 B에서 완료해도 탈퇴·삭제·수정 요청이 없어야 한다. |
| P0 · 데이터 | 상세 응답과 요청의 식별자 혼합, 이전 편집 정보로 사진 유실 가능성이 있다. | 정상·생략·불일치를 구분하고 복귀 후 최신 사진을 보호한다. 해당 장소 이외의 편집 초안을 유지한다. |
| P1 · 통신 | 일부 쓰기 요청은 명시적인 실패 응답도 성공 처리한다. 예외 상태에 요청 원문이 남는다. | Dio 대역으로 실패·오류·취소·재시도와 민감한 입력 미보존을 검증한다. 탈퇴의 엄격한 확인 기준을 유지한다. |
| P1 · 수명과 갱신 | 복원 실패 후 로그인, 온보딩 저장 실패, 늦은 초기 알림, 자정 이후 일수, 검색 캐시 및 삭제 후 재조회 경계를 확인한다. | 지연 응답과 가상 시계로 오류 복구·세션 격리·조회 횟수·날짜 전환을 확인한다. 기기 시계는 변경하지 않는다. |
| P2 · 성능과 계약 | 동시 요청의 동일 토큰 읽기, 홈 카드 선생성, 페이지·날짜·이미지 변환의 경계값과 중복을 점검한다. | 동시 읽기와 목록 접근 횟수를 비교하고, 지연·순서·예외·중복·사진 보존·연말과 윤년을 검사한다. |
| P3 · 유지보수 | 미사용 직접 의존성과 오래된 안내를 정리한다. | 실제 참조·APK 포함 여부와 잠금 파일을 비교한다. 보존하기로 한 공용 위젯은 유지한다. |
| 통합 | 독립 리뷰 후 발견 사항 재검증, FVM 품질 검사, API 비사용 Android 검증, 통합 PR | 변경 파일 전체, 기존 디자인·계약, 이전과 이후의 실패·커버리지·요청 수를 대조한다. |

## 변경 전 측정

추적 파일 655개를 분류했다. lib 254개 26,388행, test와 integration_test 157개 29,153행의 Dart에 대해 import, 참조, 상태 변경, 오류, 비동기·생명주기, 중복 패턴을 조사하고 관련 구현과 테스트를 대조했다. 앱 내부 import 간선 1,168개에 파일 순환은 없었다. 네이티브·빌드·CI 및 도구와 문서도 조사했다. 바이너리는 목록과 크기, 자산은 참조 및 기존 회귀 검사 중심으로 확인했다. 생성물, 외부 라이브러리 본문과 로컬 비밀 설정은 대상에서 제외했다.

- Flutter 3.35.7, Dart 3.9.2에서 포맷 변경 0개, 분석 지적 0건. macOS 호스트 1,158건 통과, Linux 전용 골든 1건 제외.
- 전체 LCOV 8,249/8,660행과 2,620/2,949분기. 핵심 로직 3,547/3,710행과 1,481/1,683분기.
- 전체는 Flutter가 보고한 lib 전 레코드다. 핵심은 core/network·config, shared/forms, 각 feature의 data·domain·providers·models·mappers와 feature 루트, 라우터의 인증 정책·인자·Android 알림 처리로 정했다. 상수·추상 계약 등 LCOV 레코드가 없는 파일에 가상 실행 행을 더하지 않는다.
- 로컬 기본 JDK 25에서 Gradle 8.12 초기화 실패. 프로세스별 JDK 17로 전환한 Android debug APK는 별도 빌드 산출물 없이 시작해 20.50초, 164,584,744바이트였다. SDK·Gradle 의존성 캐시는 유지했다. 단일 실행 시간은 성능 개선 근거로 사용하지 않는다.

## 서버 및 실환경 재검증

[백엔드 develop 0b74b32](https://github.com/UMC-CommonPlant/v3_CommonPlant_Backend_Repo/tree/0b74b326aaec0ff96d87a28735f7436e116aa466)의 인증·사용자·장소·식물·메모·친구 Controller와 DTO·서비스를 읽기 전용으로 대조했다. 아래는 별도 계약을 확인한 뒤 진행한다.

| 남은 계약·준비 | 프론트 연결 지점 | 재검증 |
| --- | --- | --- |
| 장소 조회의 기존 imageKey, 수정 시 보존 방법 | place_mapper, PlaceFormEditInfo, PlaceFormController | 이름만 편집, 명시적 기본 이미지, 교체 후 재조회와 앱 재시작 |
| 물주기 주기·알림 설정·대상 기기 등록 및 해제 | Plant 요청·mapper, UserNotificationSettingController, Android push | 공유 장소 마지막 기록과 발송, 로그아웃·권한 거절·설정 변경 실패 |
| 장소별 식물 수와 멤버 권한, 초대 중복 처리 | PlaceSummary, FriendRemoteDataSource, PlaceInvitationController | 격리된 두 계정에서 목록·상세, 거절·재초대·권한 변경 비교 |
| 인증된 원격 QA와 기기 설정 | [원격 검증 조건](../remote-integration-test-readiness.md), [소셜 로그인](social-login-verification-293.md), [사진](form-image-selection-295.md) | 실제 소셜 SDK, OS 보안 저장소, 앨범 선택·재실행, 데이터 정리 |

## 통합 검증 결과

### 변경과 검증 범위

- P0는 로그아웃 후 복원과 계정 경계, 응답 식별자, 대표 사진 보존, 탈퇴 중단 시점부터 확인했다. 실패를 주입하고 세션을 교체해 이전 사용자의 입력과 응답이 새 계정에 도달하지 않는지 검사했다.
- P1은 성공으로 오인한 응답, 페이지 병합, 초대 결과와 공유 목록, 날짜 갱신, 편집과 메모 등록 중 화면 전환을 보완했다. 저장 요청과 원래 화면의 수명을 분리했다.
- P2·P3은 보안 저장소 동시 읽기, 홈 카드 생성, 화면을 닫을 때의 조회와 사진 오류 처리 중복을 줄였다. 사용하지 않는 `cupertino_icons`와 잠금 항목을 제거했다. 패키지를 추가하거나 버전을 올리지 않았다.
- 출시 정책과 UI는 유지했다. 서버가 장소의 기존 사진 키를 주지 않는 경우 사진을 삭제할 수 있는 이름만 변경 요청은 기존 정책대로 막는다. 메모 사진 등록·유지·교체·삭제는 각각 검증했다.

| 같은 환경에서 측정한 항목 | 기준 | 변경 후 |
| --- | --- | --- |
| 포맷 대상과 변경 필요 | 411개 중 0 | 428개 중 0 |
| Dart 분석 지적 | 0 | 0 |
| macOS 호스트 통과 / 실패 / Linux 전용 제외 | 1,158 / 0 / 1 | 1,369 / 0 / 1 |
| 전체 행 | 8,249/8,660 · 95.25% | 8,633/8,955 · 96.40% |
| 전체 분기 | 2,620/2,949 · 88.84% | 2,806/3,073 · 91.31% |
| 핵심 행 | 3,547/3,710 · 95.61% | 3,817/3,910 · 97.62% |
| 핵심 분기 | 1,481/1,683 · 88.00% | 1,631/1,778 · 91.73% |
| Android 에뮬레이터 앱 진입 | 1건 통과 | 1건 통과 |
| Android 인증·탈퇴·사진 | 49건 통과, 1건 실패 | 60건 통과 |
| Android debug APK | 164,584,744바이트 · 20.50초 | 164,488,598바이트 · 15.21초 |
| 앱 내부 import 간선 / 순환 | 1,168 / 0 | 1,212 / 0 |
| 8행 중복 구간 종류 / 추가 출현 | 364 / 589 | 346 / 562 |

최종 추적 파일은 673개다. Dart는 lib 259개, test 167개, integration_test 2개다. 핵심에는 새 날짜 모듈과 제출 후 이동 판단도 포함한다. LCOV 레코드는 전체 231/254개에서 236/259개, 핵심 121/125개에서 126/130개로 바뀌었다. 레코드가 없는 핵심 파일은 이미지 제한 상수와 세 도메인의 추상 repository 계약이다. 누락된 파일이나 실행되지 않은 SDK 호출을 통과로 계산하지 않았다. 중복은 lib에서 빈 행과 주석 행, import·export·part 행을 빼고 양끝 공백을 지운 연속 8행을 비교했다. 겹치는 구간이 있어 제거한 코드 행 수와 다르다.

### 성능과 디자인

- 장소와 식물 각 500개로 홈 첫 화면을 그릴 때 목록에서 읽은 항목이 각각 500개에서 3개와 4개로 줄었다. 캐시 범위는 환경에 따라 달라지므로 테스트에서는 실제 생성 카드 수와 같고 각 1~5개인지 확인한다.
- 같은 세션의 동시 요청 4건에서 진행 중인 access token 읽기는 4회에서 1회가 됐다. 다음 요청에서는 저장소를 다시 읽는다.
- 장소 편집의 최초 진입·저장 직후·재진입 누적 조회는 1/2/3회에서 1/1/2회로 줄었다. 삭제·나가기 직후 사라질 상세 조회도 1회에서 0회가 됐다.
- 동일한 글꼴과 입력으로 기준 홈과 변경 홈을 320×640, 375×667, 375×812, 430×932에서 비교했다. 빈 목록, 단일 카드, 7개 목록의 시작과 끝 총 16개 조건에서 4,640,740픽셀 중 차이는 0이었다. 전체 화면에 대한 Figma 재대조나 기기 프레임 측정은 하지 않았다.

### 재현 명령과 한계

```bash
fvm flutter pub get --offline
fvm dart format --output=none --set-exit-if-changed .
fvm flutter analyze --no-pub
fvm flutter test --no-pub --coverage --branch-coverage
fvm flutter test --no-pub --test-randomize-ordering-seed 426
fvm flutter build apk --debug --no-pub --dart-define=COMMONPLANT_USE_API=false
git diff --check
```

Android 에뮬레이터(API 36)에서 [앱 시작 및 세션 검사](../testing-guide.md#integration-test-기준)를 실행했다. 기기 시계의 1ms 차이에 의존하던 탈퇴 재시도 검사를 호스트 가상 시간과 제어 가능한 대기 함수로 분리했다. 순서를 바꾼 호스트 검사도 1,369건 통과, Linux 전용 1건 제외였다. Android 알림은 호스트에서 테스트 플래그를 켜고 대역 7건을 별도로 통과했다. 같은 테스트를 호스트 합계에 더하지 않았다.

최초 에뮬레이터 검증에서는 실제 기기, 실제 소셜 SDK 인증, 운영체제 알림 권한 화면·FCM 수신, 인증된 서버 쓰기, 배포 서명을 확인하지 않았다. 타임아웃 후 쓰기 중복 방지는 별도 PR #398과 함께 확인한다. 장소 소유자 변경은 [기존 규칙](../archive/work-history/place-owner-api-277.md)에 따라 폐기된 화면의 늦은 응답으로 추가 갱신하지 않는다.

### Android 실기기 후속 검증 · PR #427

2027-01-01 KST, 삼성 SM-M536S(Android 16, API 36)에서 `a5da833`을 별도 패키지로 실행했다. [탈퇴 QA #389](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/389)의 원격 계정 조건은 계속 적용한다.

| 구분 | 관찰 결과와 후속 검증 |
| --- | --- |
| 실제 로컬 API | 백엔드 `0b74b32`와 일회용 PostgreSQL·Garage에서 33개 메서드·경로 조합별로 2xx를 확인했다. 외부 소셜 인증은 대역을 썼다. 테스트 계정 7개를 모두 삭제했고, 한 건은 성공 응답을 차단해 재조회 404 뒤 삭제를 반복하지 않는지 확인했다. |
| Android와 외부 서비스 | 보안 저장소, 시스템 사진 선택기, 알림 권한 거부·허용과 로컬 알림 이동을 확인했다. Firebase 등록과 수신은 대역이었다. 배포된 dev는 공개 명세만 조회했다. 실제 소셜 로그인·원격 사진 보존·FCM 수신은 승인된 QA 설정과 계정으로 재개한다. |
| Mock 회귀 | 세션 검사 첫 실행 59/60, 재실행 60/60. 탈퇴 검사 단독 교차 실행에서 원본은 1/8, 수정 후보는 8/8 통과했다. 원본은 대기 해제 후 한 프레임 안에 다음 DELETE가 기록되리라고 가정했다. |

후속 변경은 테스트에 한정한다. 재시도 대기와 요청 도착을 단계별로 확인하고 소셜 SDK 세션 정리를 격리한다. 자동 시도 3회, 500ms·1초 간격, 장소 나가기 1회, 수동 재시도 시 계정 단계만 실행하는 순서와 버튼 상태를 유지한다. 실기기 단독 반복과 전체 세션 검사, 호스트 전체 검사, PR의 Flutter CI 결과를 구분해 [PR #427](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/pull/427)에 기록한다.

### 독립 리뷰와 재검증

| 검토 기준 | 확인한 문제 | 결과 |
| --- | --- | --- |
| 1차 · 106개 | 중첩 편집 사진, 이전 계정 콜백, 동일 식물 삭제, 수락 응답 유실, 연속 메모, 시차 포함 날짜 | 여섯 경로 재현 후 수정 |
| 2차 · 123개 | 원본 폼을 교체한 뒤 재진입, 나가기 중 화면 종료, 다른 사용자 ID를 반환한 프로필 수정 | 세 경로 모두 회귀 검사 추가 |
| 3차 · 124개 | 첫 저장 응답이 도착하기 전 새 폼에 쓴 이름 유실 | 등록·수정과 중첩 편집에서 검증 |
| 4차 · 129개 | 두 번째 알림 아래의 편집, 로그아웃 시점 안내 | 이전 입력과 최신 사진 키를 함께 확인하고 문구 수정 |
| 5차 · 130개 | 누적 변경과 마지막 10개 파일을 대조하고 알림 대역까지 재검토 | 추가 출시 차단 문제 없음 |

로컬에서 #398과의 병합을 시뮬레이션하면 작업 이력 인덱스, Friend·Memo·Place·Plant 원격 datasource와 식물 폼 Controller 등 6개 파일에서 충돌한다. 병합 순서를 정한 뒤 실패 응답 검증과 재시도 키 처리를 함께 보존하고 관련 검사를 다시 실행해야 한다. 실제 병합은 수행하지 않았다.

## 커밋별 검증

로컬 작업 순서대로 기록했다. GitHub 커넥터는 커밋을 생성한 시각과 작성자 정보를 직접 기록한다. 각 단계의 Git 트리 해시로 두 이력의 파일 내용과 경로를 비교했다. 이 표 자체를 추가하는 마지막 문서 커밋은 PR에서 확인한다.

- D는 `git diff --check`와 문서·의존성 변경 확인이다.
- T는 `fvm flutter test --no-pub`에 해당 커밋의 테스트 경로를 지정한 검사 또는 그 경로를 포함한 상위 범위 검사다. 최종 전체 검사를 별도로 수행한다.
- B는 오프라인 패키지 해석과 Android 빌드, A는 Android 에뮬레이터의 인증·탈퇴·사진 통합 검사다.
- N은 [Android 알림 채널 대역 검사](../testing-guide.md#android-알림-채널-대역-검사)다.

| 순서 | 로컬 | GitHub | 작업 범위 | 검증 |
| --- | --- | --- | --- | --- |
| 1 | `7397e49` | [0fd7f44](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/0fd7f441ba21a91704b5d0a38e8c47e82f8d583a) | 품질 개선 기준과 검증 계획 | D |
| 2 | `da3969f` | [10a79b6](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/10a79b6dfc6759b7dc5d06f4feea7e57d2df9684) | 로그아웃 표식 실패 시 토큰 정리 | T |
| 3 | `639d410` | [889881a](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/889881a5d4bce93320b8ac6dc4548c5cffb2fafb) | 계정 전환 후 이전 폼 선택 차단 | T |
| 4 | `f3527af` | [d6f95d3](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/d6f95d384435a900ae9823179d742c41fa81e4c5) | 탈퇴 동의와 로그아웃 세션 격리 | T |
| 5 | `a495670` | [63c7b2d](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/63c7b2ddb556ae0b68a39c80a1fe366ae354f6a7) | 식물과 메모 메뉴 세션 확인 | T |
| 6 | `94a85ef` | [598d46f](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/598d46f74e3476c750dd24399bb279e29f5cca46) | 장소와 식물 응답 식별자 검증 | T |
| 7 | `6634d72` | [f753c8d](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/f753c8d9796349e96e047a1ab1864d5eb8bc6929) | 장소 복귀 후 대표 사진 재확인 | T |
| 8 | `8d4463b` | [9d29c43](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/9d29c4334a6594650634606bd682582faf7d5d7c) | 세션 복원 실패 후 로그인 복구 | T |
| 9 | `ac16ea1` | [1d31f17](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/1d31f176883029f11e96f301ea5a22da8cbe5af6) | 온보딩 저장 실패 후 화면 유지 | T |
| 10 | `328eeb6` | [afdee67](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/afdee67c4b811d3f37b22087d4ea2659dc472943) | 장소와 식물 달력 날짜 검증 | T |
| 11 | `adcfcdd` | [d9e2841](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/d9e28413a966b18d72a2f57e786fecde4ce01a87) | 상세 일수 자정 갱신과 타이머 해제 | T |
| 12 | `d46fe2f` | [b25a0df](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/b25a0dfc82dcf57162ae7d555eb9dc7148c3f854) | 검색 종료 후 사용자 캐시 해제 | T |
| 13 | `530e385` | [9009a26](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/9009a261c1141f8a6db5bd71f1c142837af827d4) | 이전 세션의 초기 알림 이동 차단 | T |
| 14 | `8591830` | [e158e61](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/e158e6118ead15962c4a914284763d14590b5f48) | 장소 편집 재진입 시 사진 보호 | T |
| 15 | `c399efa` | [77dfa52](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/77dfa52c2a5ae34e7a6827aba8b3bfe1ff828d6a) | 식물 편집 사진과 물주기 기록 보호 | T |
| 16 | `5fbf830` | [095c5dd](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/095c5dde0617f1ba5152e219ab782a19ed94bedb) | 초대 수락 결과와 공유 목록 동기화 | T |
| 17 | `8f83e60` | [b5d68b5](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/b5d68b54b311669ac70697f61155a1dc734d14b7) | 동시 요청의 토큰 읽기 공유 | T |
| 18 | `460c0bb` | [b7b9590](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/b7b95900cda10497f91ce7e1f1b97aae15f33881) | 계정 탈퇴 재시도 시점 제어 | T · A |
| 19 | `006593d` | [763552f](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/763552fbeecafce23293963656a027c57dc76650) | 홈 목록의 카드 지연 생성 | T |
| 20 | `208cf77` | [f819768](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/f819768a81b8f2bca9abc94eeb3e68646948b5f8) | 손상된 WebP 원본 변형 방지 | T |
| 21 | `b7b8404` | [8b0b47b](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/8b0b47bc55cdc135d8030564697618717d442469) | Android 저장소 실패 주입 안정화 | T · A |
| 22 | `50248f2` | [901c5ab](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/901c5ab049fe2cf27caf82d687d04479474c1953) | 장소 삭제와 나가기 후 조회 지연 | T |
| 23 | `4aa8a37` | [4486c9a](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/4486c9ad5b070467c1080562999450a776cdcf5b) | API 예외에서 요청 원문 제거 | T |
| 24 | `d5fbfca` | [160ebcb](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/160ebcb441a2ac069f515e1ef1b1edbec702d845) | 탈퇴 응답 유실 후 소속 목록 재확인 | T |
| 25 | `f5157e0` | [596864d](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/596864de132d6c907253a19932b0ceb64ae367b7) | API 실패 응답 공통 검증 | T |
| 26 | `1ae0cac` | [fa29bfa](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/fa29bfa6188a564841c4f326284839966b0e0945) | 목록 페이지와 메모 응답 검증 | T |
| 27 | `f17449c` | [fc7e067](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/fc7e06761076f412564aeafb52b96e277f4200c2) | 메모 저장 중 화면 전환 보호 | T |
| 28 | `01fc096` | [32c9bab](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/32c9bab39532e908b8916efce31a68cac57d1048) | 수정한 입력의 이전 오류 제외 | T |
| 29 | `c2d4999` | [bc574c3](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/bc574c32a5cc43313ab8c7f272424ddb63708696) | 복원 저장 실패 대역 상태 분리 | T |
| 30 | `82babbc` | [46f26e9](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/46f26e9a843f853e6cc692f6bb2e2a6f86fac39a) | 미사용 아이콘 패키지 제거 | D · B |
| 31 | `fc3cd27` | [2404837](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/2404837a39d98133fd401e77814807662c6cfe10) | 인증 만료 후 정리 실패 안내 | T |
| 32 | `fb9f6dd` | [98f3d66](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/98f3d66c6c23eabdb2358ec82c977ca39ca9ae8e) | 장소 저장 직후 중복 조회 제거 | T |
| 33 | `e04bd35` | [2e550d1](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/2e550d13113d2f9d0145340fad59d5aa55412c9b) | 동시 초대 처리 중 실패 안내 보존 | T |
| 34 | `4f110f3` | [20b146b](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/20b146b8daabcc1f5a8577ad8e859e3c9b9e6598) | 계정 변경 시 검색어와 요청 격리 | T |
| 35 | `cb34c83` | [e0b0378](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/e0b037816d1c494b77a8958979022443d622237a) | 제출 결과로 다른 화면 닫힘 방지 | T |
| 36 | `7fb7218` | [f84ab93](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/f84ab93a5ac656f91589ddc6e66568f19ad15a79) | 사진 선택기 미연결 시 앱 시작 보장 | T |
| 37 | `94107da` | [b57deac](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/b57deaceffd81085b177b6e485a3be7b3bf53075) | 중첩 편집의 사진과 삭제 상태 보호 | T |
| 38 | `cc24545` | [cee2525](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/cee2525908c7aae2cd0e6a1dc2ee8bfae8d75c3f) | 이전 계정의 초대와 물주기 차단 | T |
| 39 | `4c91c74` | [f022d70](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/f022d709260e6e4384a13e11190cefe3c78014bd) | 수락 응답 유실 시 공유 목록 갱신 | T |
| 40 | `611373f` | [13d98b2](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/13d98b21f8347a2969cc799e19377e77d2a427f2) | 물주기 표시와 수정 날짜 통일 | T |
| 41 | `9fbf3f3` | [e3191ac](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/e3191acdb33847ae47760311a12bd0bcce42856c) | 같은 식물의 다음 메모 작성 보호 | T |
| 42 | `f91ad66` | [777481c](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/777481c759af333b2c6bfe7dfc5f0f0814b4df28) | 사진 선택 오류 안내 공통화 | T |
| 43 | `12d680e` | [837ac7f](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/837ac7fcd3ebb6c40d535773a1cb66a003ab2466) | 재진입 시 폐기한 글과 사진 제거 | T |
| 44 | `426324f` | [3ad1335](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/3ad1335fc7c4d172f201f9907ea8ed0dd0b1e40a) | 계정 교체 전 폼 입력과 제출 차단 | T |
| 45 | `7cba5ce` | [5134bb0](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/5134bb076441e8814cd1a272f5cc3d92fb616abc) | 화면 종료 뒤 장소와 식물 저장 반영 | T |
| 46 | `f5ef39f` | [c999a76](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/c999a76341715b73b1ebd9b7cbb0850a8ab66a58) | 화면 교체 후 메모 삭제와 초대 반영 | T |
| 47 | `789312e` | [3306a54](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/3306a546f60dcb02573ba6d458da0967b9f644e2) | 화면 종료 후 확정된 탈퇴 반영 | T |
| 48 | `5e8fa91` | [fba40f4](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/fba40f46e67708a65fc2df0b5508fabd091424aa) | 늦은 조회로 프로필 수정 유실 방지 | T |
| 49 | `3bb0e78` | [922176c](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/922176c78489427a39d830c6943befbe6419c70f) | 앱 복귀 시 현지 날짜 재확인 | T |
| 50 | `4aa0bad` | [f812433](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/f812433da79705e2e94c0184812c98c113366707) | 교체된 폼의 사진과 재등록 보호 | T |
| 51 | `2ba8169` | [25c6e61](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/25c6e61a71dd9f45e31ee57fc08748a992e251b2) | 탈퇴 중단 시 소속 목록 재확인 | T |
| 52 | `25532b0` | [bed03a6](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/bed03a69450441f5382deabbc83865e39bdea8e6) | 프로필 수정 응답의 사용자 확인 | T |
| 53 | `5c69296` | [f91bf5a](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/f91bf5aa7ffb984604ba6387631b7fc56214b4e1) | 저장 중 다시 연 폼의 새 입력 보존 | T |
| 54 | `e08252a` | [9330e6c](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/9330e6cac4a3b3014c1b254afeadaa04d5f1f62f) | 세션 복원과 저장 후 검증 기준 현행화 | D |
| 55 | `81e4d4f` | [dad99c8](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/dad99c83612e8ddde7d9de94dd3070f1fb6364f4) | 로그아웃 대기와 오류 사유 구분 | D |
| 56 | `8da3039` | [7bd777d](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/7bd777d264a4b6f64b8f203b53a1ec8c25f82ac2) | 구독 해제 뒤 알림 기기 등록 차단 | T · N |
| 57 | `36fd165` | [ae3592b](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/ae3592bac36a320c8c4f657047eca04962c9889f) | 연속 알림에 가려진 편집 초안 보호 | T |
