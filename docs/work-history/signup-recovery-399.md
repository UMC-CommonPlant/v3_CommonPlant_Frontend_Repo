# 회원가입 실패 복구 #399

[이슈 #399](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/399) · [Android 소셜 가입 QA #383](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/383)

## 재현과 완료 조건

가입 응답이 유실되면 재요청에서 이미 가입된 계정(A011) 또는 만료·무효인 가입 인증(A004, A003, A013)을 받을 수 있다. 기존에는 가입 상태가 계속 유지돼 뒤로가기도 프로필로 돌아왔다. 단발성 500 이후 재시도 성공 경로는 유지한다.

| 단계 | 변경 범위와 완료 조건 | 검증 |
| --- | --- | --- |
| 1 | 가입 시도 종료 시 현재 가입 세션만 폐기한다. 이전 응답은 새 인증 상태와 저장된 토큰을 바꿀 수 없다. | 인증 상태·저장 순서 단위 테스트, 로그인 복귀 라우팅 테스트 |
| 2 | 가입 요청의 오류를 구분한다. 서버 장애·연결 오류·시간 초과에는 닉네임, 사진, 약관 동의를 유지한다. 이름 오류는 입력창에 표시한다. | Controller 테스트, 중복 제출과 재시도 횟수 확인 |
| 3 | 공용 Dialog에서 재시도, 계정 선택, 이미 가입된 계정의 로그인을 안내한다. 작성 중 뒤로가기는 상단과 시스템 모두 중단 여부를 확인한다. | 앱 라우터와 모의 HTTP로 재시도 성공, 가입 완료 응답 유실, 재인증, 중단·유지, 약관 복귀 확인 |
| 4 | 전체 품질 검사와 Android 모의 응답 확인 후 실서버 확인 항목을 남긴다. | FVM 포맷 검사, 정적 분석, 전체 테스트, Android 에뮬레이터, git diff --check |

## 구현 이력

GitHub에 올린 커밋과 로컬 커밋의 파일 트리가 일치하는지 확인했다. 아래 테스트 경로는 저장소 루트를 기준으로 한다.

| GitHub | 로컬 | 변경 범위 | 검증 명령 |
| --- | --- | --- | --- |
| `27487e3` | `aa474c4` | 복구 범위와 검증 계획 | `git diff --cached --check` |
| `0d9cf83` | `2e66903` | 가입 세션 종료와 지연된 저장 차단 | `fvm flutter test test/features/login/presentation/providers/auth_session_controller_test.dart` |
| `a2d0c77` | `80ba3e7` | 인증 종료 시 프로필 순환 방지, 기존 회원 복귀 경로 보존 | `fvm flutter test test/app/router/auth_route_redirect_test.dart` |
| `3d27a56` | `4e17912` | 가입 요청 오류 분류, 재시도 입력 보존 | `fvm flutter test test/features/login/presentation/providers/profile_setup_controller_test.dart` |
| `ddc8c26` | `da730f9` | 공용 Dialog의 기본 크기 유지, 큰 글자 줄바꿈과 스크롤 | `fvm flutter test test/shared/widgets/common_dialog_test.dart` |
| `eefe2f4` | `d8ff456` | 가입 재시도·중단·만료 화면과 계정 선택 연결 | `fvm flutter test test/app/router/social_login_flow_test.dart` |
| `3204083` | `b96dc79` | A003 무효 인증의 재사용 차단 추가 | `fvm flutter test test/app/router/social_login_flow_test.dart test/features/login/presentation/providers/profile_setup_controller_test.dart` |

## 계정 경계와 실제 환경 확인

소셜 계정 선택 후 서버의 `isNewUser`로 분기한다. 가입 인증이 바뀌면 이전 프로필과 약관 동의를 새 계정으로 전달하지 않는다. 자동 소셜 인증과 가입 요청 자동 재전송은 하지 않는다.

| 후속 확인 | 관련 파일·계약 | 재검증 |
| --- | --- | --- |
| dev API와 실제 Google·카카오 계정 | AuthRepository, ProfileSetupController, AuthSessionController · 가입 API의 HTTP 상태와 오류 코드 | 신규 가입, 응답 유실 이후 기존 회원 진입, 인증 만료, 다른 계정의 프로필·동의 초기화, 앱 재시작 |
| 재인증 뒤 같은 계정의 초안을 복원할 경우 | AuthResult, AuthSessionState, ProfileSetupController · 이전 계정과 동일함을 확인할 서버 계약 필요 | 다른 계정과 인증 취소 시 정보 격리, 이미지·동의 처리 정책 확인 |

## 검증 결과

2026-12-30에 Flutter 3.35.7로 확인했다.

- `fvm dart format --output=none --set-exit-if-changed .`, `fvm flutter analyze`, `git diff --check` 통과.
- `fvm flutter test`에서 1,037개 통과. Linux 전용 온보딩 골든 테스트 1개는 macOS에서 제외됐다.
- 모의 HTTP를 연결한 앱 테스트로 500 응답 뒤 재시도, 503 뒤 정상 가입, 이름 필드 수정, 중복 제출 차단, 이전 세션 무효화와 새 인증으로 가입 완료를 확인했다.
- Pixel 6 Android 36.1 에뮬레이터에 임시 테스트를 설치했다. 실제 앱 라우터와 모의 계정·사진·HTTP를 사용해 수신 시간 초과 뒤 수동 재시도 결과가 성공, A011, A004, A003, A013인 다섯 경우를 확인했다. A004에서는 “가입 인증 시간이 지났어요. 회원가입을 처음부터 다시 시작해 주세요.”와 “다시 시작하기”가 표시됐다. 다시 인증한 뒤에는 이전 닉네임, 사진, 동의가 남지 않았다.
- 같은 에뮬레이터에서 `fvm flutter test integration_test/app_smoke_test.dart -d emulator-5584 --dart-define=COMMONPLANT_USE_API=false` 통과. 온보딩, 가입, 홈, 장소 친구 요청 이동을 확인했다.
- 실제 소셜 SDK와 dev 서버는 사용하지 않았다. #383에서 승인된 테스트 계정으로 제공자별 신규 가입과 기존 회원 진입 및 앱 재시작을 확인한다. 실제 서버 데이터를 만들거나 변경하지 않았다.
