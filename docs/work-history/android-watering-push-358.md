# Android 물주기 푸시 수신 준비 #358

Android 출시를 먼저 준비합니다. 팀 개발용 Firebase 프로젝트에 연결해 콘솔 푸시를 받고, 알림을 누르면 기존 식물 상세로 이동하는 범위입니다. 백엔드의 물주기 일정, 수신 대상 및 설정 연동은 서버 계약 확정 후 진행합니다.

## 작업 순서

1. Android에 Firebase Messaging SDK와 알림 권한, 채널, 테스트 기기 등록을 추가합니다. 설정 파일이 없는 기존 앱 실행도 유지합니다.
2. 사용 중 수신한 알림과 OS가 표시한 알림의 탭을 기존 식물 상세 라우트에 연결합니다. 알림 데이터가 비어 있거나 알려지지 않은 경우 앱을 정상적으로 엽니다.
3. 포맷·정적 분석·테스트로 검증한 뒤, 팀 Firebase 설정으로 개발 기기의 실행 중·백그라운드·종료 상태를 확인합니다.

## 백엔드 연동 시점에 확인할 항목

| 계약 | 프론트 연결 지점과 검증 |
| --- | --- |
| 기기 등록·해제 | 인증된 세션에서 FCM의 Firebase Installation ID를 서버에 등록합니다. 등록 변경과 로그아웃·계정 전환·탈퇴 시 서버 연결 해제를 다루고 이전 계정의 알림 수신 여부를 확인합니다. |
| 계정별 알림 설정 | 마이페이지의 알림 설정 Provider를 조회·저장 API와 연결합니다. 앱 내 계정 설정과 기기 권한을 각각 표시하고 재로그인 및 기기 간 동기화를 확인합니다. |
| 물주기 일정과 발송 | 서버가 물주기 주기와 마지막 물주기 날짜로 대상과 일정을 결정합니다. 공유 장소에서 다른 멤버가 물을 준 뒤 예전 일정이 발송되지 않는지 확인합니다. |
| 알림 데이터 | 콘솔 검증에는 `type=watering_reminder`, `plantId`, 필요시 `placeCode`를 사용합니다. `placeCode`는 기존 식물 수정 화면이 사용하는 장소 코드입니다. 프로덕션 키와 타입은 서버 계약으로 확정합니다. |

## iOS 재개 시점

iOS 출시는 연기되었습니다. 재개할 때 팀 Firebase 프로젝트에 Bundle ID `com.commonplant.umc`를 등록하고 APNs 인증 키, Xcode Push Notifications capability와 서명을 설정합니다. 당시 FlutterFire SDK의 Flutter·Dart·iOS 최소 버전을 확인한 뒤 앱의 iOS 13 지원 정책을 결정합니다. iOS 실기기에서 권한, 수신, 알림 탭, 계정 전환을 다시 검증합니다.

- [Firebase Android 프로젝트 설정](https://firebase.google.com/docs/android/setup)
- [Firebase Android 메시지 수신](https://firebase.google.com/docs/cloud-messaging/android/receive-messages)
- [Firebase Flutter 설정](https://firebase.google.com/docs/flutter/setup)
