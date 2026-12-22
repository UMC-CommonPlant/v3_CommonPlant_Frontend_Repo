# Android P2 등록·공유·메모 점검 #364

2026-12-22 기준으로 [프론트 develop](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/tree/51e1ac4)과 [백엔드 develop](https://github.com/UMC-CommonPlant/v3_CommonPlant_Backend_Repo/tree/0cae165)을 대조했다. [#363](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/pull/363)의 학명 없는 식물 조회 및 상세 갱신은 별도 PR이다. 해당 변경과 함께 회귀 검증한다. API 비사용 예시와 실제 계정 데이터는 분리한다.

## 구현 순서와 완료 기준

| 단계 | 변경 범위 | 자동 검증과 수동 재확인 |
| --- | --- | --- |
| 1 | 03·05·06·10·11 소속 장소, 초대 수락, 재생성 방지, 사진과 역할 | 공유 장소만 있는 계정, 취소 후 뒤로 가기, 생성·수락 직후 목록, 팀짱 위임 확인 |
| 2 | 02·07~09·14 직접 등록, 장소 기본값과 재확인, 페이지, 이미지 대체 | 장소 B 선택과 소속 해제, 공백 애칭, 21번째 식물, 이미지 실패를 검증하고 #363과 상세 재조회 |
| 3 | 12·13·15 닉네임 검증, 탈퇴 안내, 알림 안내 | 가입·수정의 문자 규칙 일치, 고정 호칭 제거, 저장되지 않는 스위치 차단 |
| 4 | 20 메모 목록·상세·작성·수정·삭제 | 서버 #199의 multipart와 이미지 키, 본인 여부, 실패·빈 목록·세션 변경 검증 |
| 5 | 전체 검증 | git diff --check, fvm dart format --output=none --set-exit-if-changed ., fvm flutter analyze, fvm flutter test |

## 확정 또는 외부 검증이 필요한 부분

| 항목 | 대상 | 필요한 계약·재검증 |
| --- | --- | --- |
| 01·04 | AddressSearchController, PlaceFormController, TermsPage, 가입 처리 | 주소 검색 연동 전 직접 입력과 이번 약관 변경은 보류. 주소 신규 등록·변경은 여전히 막히며 임시 약관도 남는다. 약관 원문·동의 버전 확정 후 가입 검증 |
| 15 | UserSettingsController, #361 | BE #189의 기기·계정 연결 및 발송 설정 저장, Android 수신과 탭 확인 |
| 16·17 | PlantFormController, PlantDetail, PlaceWeatherView | BE #188 주기·예정일과 #16 주소별 격자 확인 후 재조회. 마지막 물주기만 #355에 반영 |
| 18·19 | PlaceFormController, PlaceFriendRequestController | BE #187 사진 유지 키, #150·#195 식별자와 부분 성공, #193 거절 후 재조회. 동명이인 및 기존 자료 검증 |
| 20 | 메모 저장소와 목록·작성 화면 | 두 계정으로 작성자 권한·원본 보존·식물 삭제 후 잔여 자료를 확인. 사진 변경 UI는 보류하며 재개 시 교체·삭제 검증 |
| 21 | MainTabShell | 정보·이야기·캘린더의 노출과 경로 확정 후 탭 이동 검증 |

모의 응답 테스트는 개발 서버 저장·재조회, 재시작, Android 실기기 검증을 대신하지 않는다. 서명·스토어 준비는 #215에서 추적한다.

## 구현 및 검증 결과

| 점검 번호 | GitHub 커밋 | 적용한 동작 |
| --- | --- | --- |
| 03·05·06·10·11 | `d534beb`, `bff4469` | 소속 장소 목록과 식물 ID 대조, 생성 폼 교체, 생성·초대 수락 후 조회, 계정 격리, 친구 사진과 멤버 역할 |
| 02·07~09·14 | `4a30af8`, `8874bfd` | 직접 등록, 빈 애칭과 장소 선택, 제출 전 소속 재확인, 전체 페이지 조회 및 이미지 오류 대체 |
| 12·13·15 | `b164d7c` | 가입·수정 문자 검사 통일, 기존 2~10자 길이 유지, 고정 호칭 제거, API 모드 알림 준비 중 표시 |
| 20 | `2eb5cf0`, `e3f6deb` | 내 메모 권한 재확인, 목록·미리보기 갱신과 원본 사진 키 보존, 연습 모드의 임시저장 표시 |
| A17 | `69d116d` | 연습 모드에서 식물 삭제와 장소 나가기 불가 안내 |

- `fvm dart format --output=none --set-exit-if-changed .`는 변경 0건이고 `fvm flutter --no-version-check analyze --no-pub`와 `git diff --check`도 통과했다.
- 로컬 `fvm flutter --no-version-check test --no-pub`는 테스트용 루프백 소켓을 열 수 없었다. Flutter 3.35.7의 `flutter_tester`로 131개 파일 중 130개를 실행해 929건 통과, Linux 전용 검사 1건 건너뜀을 확인했다. 이미지 사전 로드가 끝나지 않은 `plant_detail_widgets_test.dart`를 포함한 표준 전체 검증은 PR의 Flutter CI에서 확인한다.
- #363의 `aa5b0ec`과 임시로 합친 트리는 충돌 없이 분석을 통과했다. 같은 범위의 테스트 936건이 통과했고 1건은 건너뛰었다. 학명 없는 식물의 상세 조회와 등록·삭제 후 갱신을 위해 #363을 먼저 반영한다.
- 개발 서버, Android 기기, 푸시, 스토어 서명은 미검증이다. 주소 정책 때문에 장소 생성 직후의 경로는 테스트용 주소 결과로 확인했다.
