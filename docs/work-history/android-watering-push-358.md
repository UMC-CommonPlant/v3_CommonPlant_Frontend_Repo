# Android 물주기 푸시 수신 준비 #358

Android 출시를 먼저 준비합니다. 팀 개발용 Firebase 프로젝트에 연결해 콘솔 푸시를 받고, 알림을 누르면 기존 식물 상세로 이동하는 범위입니다. 백엔드의 물주기 일정, 수신 대상 및 설정 연동은 서버 계약 확정 후 진행합니다.

## 작업 순서

1. Android에 Firebase Messaging SDK와 알림 권한, 채널, 테스트 기기 등록을 추가합니다. 설정 파일이 없는 기존 앱 실행도 유지합니다.
2. 사용 중 수신한 알림과 OS가 표시한 알림의 탭을 기존 식물 상세 라우트에 연결합니다. 알림 데이터가 비어 있거나 알려지지 않은 경우 앱을 정상적으로 엽니다.
3. 포맷·정적 분석·테스트로 검증한 뒤, 팀 Firebase 설정으로 개발 기기의 실행 중·백그라운드·종료 상태를 확인합니다.

## Android 콘솔 테스트

1. 팀 개발용 Firebase 프로젝트에 application ID `com.plant.common`을 등록합니다. 받은 `google-services.json`을 `android/app/`에 두면 Gradle이 해당 설정을 적용합니다.
2. Google Play 서비스가 있는 Android 개발 기기 또는 Google API 에뮬레이터에서 다음 명령으로 시작합니다. 요구되는 API 환경값은 [개발 환경 가이드](../../README.md)의 기존 실행 설정을 사용합니다.

   ```sh
   fvm flutter run --debug --dart-define=COMMONPLANT_ANDROID_PUSH_TEST=true
   adb logcat -s CommonPlantPush
   ```

3. 운영체제 알림 요청을 허용하고 `Firebase Installation ID`를 확인합니다. 권한을 이미 거부한 경우 기기의 앱 알림 설정에서 허용한 뒤 앱을 다시 실행합니다.
4. Firebase 콘솔 Messaging에서 해당 설치 ID에 테스트 알림을 보냅니다. 제목과 본문으로 표시를 확인합니다. 알림 탭은 사용자 지정 데이터에 `type=watering_reminder`와 개발 환경에서 조회할 수 있는 `plantId`를 넣어 검증합니다. 작업 관리자에서 앱을 닫은 상태와 Android 설정의 강제 중지 상태는 별개입니다.
5. 허용·거부, 실행 중 표시, 백그라운드·종료 상태의 탭, 잠금 해제 후 이동을 확인합니다. 실제 API 모드에서는 로그인 상태와 해당 식물 접근 권한도 확인합니다.

설치 ID 등록을 테스트 플래그가 켜진 디버그 실행에 연결했습니다. 백엔드 API 연결 시점에 사용자 알림 설정과 세션에 연동합니다. Android 설정 파일은 개발 환경에서 제공하고, iOS의 Pod·패키지·앱 권한 변경은 재개 시 적용합니다.

## 백엔드 연동 시점에 확인할 항목

| 계약 | 프론트 연결 지점과 검증 |
| --- | --- |
| 기기 등록·해제 | 인증된 세션에서 FCM의 Firebase Installation ID를 서버에 등록합니다. 등록 변경과 로그아웃·계정 전환·탈퇴 시 서버 연결 해제를 다루고 이전 계정의 알림 수신 여부를 확인합니다. |
| 계정별 알림 설정 | 마이페이지의 알림 설정 Provider를 조회·저장 API와 연결합니다. 앱 내 계정 설정과 기기 권한을 각각 표시하고 재로그인 및 기기 간 동기화를 확인합니다. |
| 물주기 일정과 발송 | 서버가 물주기 주기와 마지막 물주기 날짜로 대상과 일정을 결정합니다. 공유 장소에서 다른 멤버가 물을 준 뒤 예전 일정이 발송되지 않는지 확인합니다. |
| 알림 데이터 | 콘솔 검증에는 `type=watering_reminder`, `plantId`, 필요시 `placeCode`를 사용합니다. `placeCode`는 기존 식물 수정 화면이 사용하는 장소 코드입니다. 프로덕션 키와 타입은 서버 계약으로 확정합니다. |

## iOS 재개 시점

iOS 출시는 연기되었습니다. 재개할 때 팀 Firebase 프로젝트에 Bundle ID `com.commonplant.umc`를 등록하고 APNs 인증 키, Xcode Push Notifications capability와 서명을 설정합니다. 당시 FlutterFire SDK의 Flutter·Dart·iOS 최소 버전을 확인한 뒤 앱의 iOS 13 지원 정책을 결정합니다. iOS 실기기에서 권한, 수신, 알림 탭, 계정 전환을 다시 검증합니다.

## 검증 상태

- Flutter 포맷과 정적 분석을 통과했습니다. 물주기 알림 데이터의 경로 변환 7건을 독립 실행으로 확인했고 Android 알림 리소스는 AAPT2로 컴파일했습니다.
- Flutter 전체 테스트와 Android APK 빌드는 현재 실행 환경의 로컬 소켓 제한으로 시작 단계에서 중단됐습니다. Firebase 프로젝트 설정 파일을 연결한 Android 실기기의 콘솔 푸시와 서버 API 연결은 후속 검증에 남아 있습니다.

- [Firebase Android 프로젝트 설정](https://firebase.google.com/docs/android/setup)
- [Firebase Android 메시지 수신](https://firebase.google.com/docs/cloud-messaging/android/receive-messages)
- [Firebase Flutter 설정](https://firebase.google.com/docs/flutter/setup)

## 로그인과 뒤로가기 회귀 검증 #368

2026-12-26에 `develop` 3bd0ad4에서 초기 알림이 세션 복원보다 빠르면 상세의 이전 화면이 없고, 미로그인 상태에서는 인증 후 로그인 화면에 남거나 목적지가 유실되는 현상을 재현했다. 기존 테스트는 인증이 없는 별도 라우터를 사용했다.

| 단계 | 완료 조건 | 검증 방법 |
| --- | --- | --- |
| 1 | 실제 앱의 세션 복원을 지연해 초기 알림의 순서 문제를 재현한다. | Android 채널과 토큰 저장소를 대체하고 실제 앱 라우터에서 로그인·비로그인 상태를 각각 시작한다. |
| 2 | 인증과 화면 준비가 끝난 후 알림을 한 번 처리한다. | 로그인 전 상세 비노출, 식물 ID·장소 코드 유지, 뒤로가기 한 번으로 홈 복귀를 확인한다. |
| 3 | 실행 중 탭과 일반 진입을 유지한다. | 잘못된 데이터, 알림 없는 로그인, 앱 실행 중 탭과 전체 회귀 테스트를 확인한다. |

기기에서는 앱 종료 상태·실행 중 각각 로그인 유무에 따라 탭 → 필요 시 로그인 → 상세 → 뒤로가기를 확인한다. 기기 등록과 실제 FCM 수신, 서버 발송·권한 검증은 별도 확인으로 남긴다.
