# 폼 오류 안내와 하단 버튼 분리 #403

[버그 #403](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/403) · [Android 통합 QA #381](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/381)

## 재현과 범위

기준은 develop `f47d136`이다. Android 시간 초과 점검에서 식물 등록·메모 완료 버튼을 다시 탭해도 안내가 사라질 때까지 요청이 1회에 머물렀다. 위젯에서도 두 화면의 4가지 조건과 확대 글자의 프로필 수정에서 재현됐다. Scaffold 본문의 마지막에 버튼이 있고 고정 Snackbar가 본문 하단에 겹친다.

## 단계별 계획

| 단계 | 범위와 완료 조건 | 검증 |
| --- | --- | --- |
| 1 | 고정 버튼을 Scaffold의 하단 영역으로 분리한다. 기존 버튼과 간격을 유지하고 키보드와 하단 안전 여백을 중복 적용하지 않는다. | 좁은 화면, 확대 글자, 키보드 표시·해제, 새 안내 교체 시 버튼과 안내의 위치 및 탭 확인 |
| 2 | 식물 등록·수정, 메모 작성·수정, 프로필 수정에 적용한다. 실패 직후 입력이 유지되며 탭 한 번에 요청이 한 건만 추가돼야 한다. | 기존 실패 테스트 보강, 모의 HTTP를 사용한 화면 크기별 재현 및 Android 점검 |
| 3 | 장소 등록·수정과 친구 관련 화면의 같은 배치를 점검한다. 기존 오류 안내, 제출 잠금과 뒤로가기를 보존한다. | 실제 위젯 탭으로 재시도하고 관련 화면과 라우팅 테스트를 실행 |
| 4 | 공용 위젯 사용 기준과 검증 결과를 기록한다. | FVM 포맷·분석·전체 테스트, Git diff 검사, Android 모의 장애 결과를 구분해 기록 |

가입 프로필은 버튼과 동의 항목을 별도 Stack에 그린다. 키보드가 열려 세로 공간이 줄면 완료 버튼이 화면 아래에 맞닿으므로 이 배치도 검증한다. 기준 화면의 위치를 보존하고 프로필 설정에서 오류 안내와 동의·완료 영역이 겹치지 않아야 한다.

기존 오류 문구와 표시 시간, API 재시도 정책, 백엔드 중복 저장 계약은 유지한다. 실서버에 데이터를 쓰지 않는다.

## 구현과 결과

[CommonFormBottomBar](../../shared-widget-guide.md#commonformbottombar)에 하단 영역의 안전 여백을 맡겼다. 기존 버튼 위치와 하단 간격을 유지하고 기본 배치에는 안내와 버튼 사이에 `AppSpacing.x8`을 확보했다. 재제출을 시작할 때 현재 안내를 닫는다. 가입 프로필은 두 동의 항목과 완료 버튼을 한 영역으로 묶고 남은 높이에 따라 아래 여백을 조절한다.

| GitHub / 로컬 커밋 | 변경 범위 | 검증 |
| --- | --- | --- |
| `9e306bf` / `f77fa6c` | 재현과 단계별 계획 | `git diff --check` 통과 |
| `34ec404` / `30da015` | 공용 하단 바와 키보드·안전 여백 | `fvm flutter test --no-pub -r expanded test/shared/widgets/{common_form_bottom_bar_test,common_snack_bar_test}.dart` 2개 통과 |
| `f0880a0` / `e7e4942` | 식물·메모·프로필, 즉시 재시도 테스트 헬퍼 | 아래 폼 회귀 검사에 포함. 식물·메모의 시간 초과 8건 재검증 |
| `92fa76b` / `a6ecc7b` | 장소 등록·수정, 친구 추가·관리 | 아래 폼 회귀 검사 105개 통과 |
| `d61e73c` / `bfa802f` | 가입 프로필의 동의 및 완료 영역 | `fvm flutter test --no-pub -r expanded test/features/login/presentation/pages/profile_setup_page_test.dart test/app/router/social_login_flow_test.dart` 31개 통과 |

### 폼 회귀 검사

```bash
fvm flutter test --no-pub -r expanded \
  test/shared/widgets/{common_form_bottom_bar_test,common_snack_bar_test}.dart \
  test/features/plant/presentation/pages/plant_form_page_test.dart \
  test/features/memo/presentation/remote_memo_flow_test.dart \
  test/features/user/presentation/pages/user_profile_edit_page_test.dart \
  test/app/router/{plant_edit_place_code_flow_test,place_route_flow_test}.dart \
  test/features/place/presentation/pages/{place_friend_add_page_test,friend_management_page_test,place_form_page_test}.dart
```

### 시간 초과 재현과 Android 확인

별도 테스트 환경에서 첫 POST에 Dio 수신 시간 초과를 주입하고 입력이 남아 있는지 확인했다. 안내가 보일 때 실제 버튼 중심을 다시 탭했다. 안내가 사라진 뒤 한 번 더 누르는 우회 절차는 제거했다.

| 환경 | 식물 등록·메모 완료 결과 |
| --- | --- |
| 위젯 320×640, 375×812, 430×932의 기본 글자와 360×800의 1.3배 글자 | 기존 8건 모두 재탭 후 누적 1회. 수정 후 8건 모두 누적 2회 |
| Android 16 에뮬레이터 약 411×914, 기본 글자 | 식물 안내 하단 826.3, 버튼 상단 834.3. 메모는 818.3과 826.3. 두 건 모두 누적 2회 |
| 같은 에뮬레이터 360×800, 1.3배 글자 | 식물 안내 하단 712, 버튼 상단 720. 메모는 704와 712. 두 건 모두 누적 2회 |

좌표는 논리 픽셀이다. 실서버 및 실기기 검증은 수행하지 않았다. 이 검사는 사용자가 다시 누르면 요청이 한 건 더 전달되는지 확인한다. 응답이 유실된 첫 요청의 서버 중복 저장 방지는 [#397](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/397)에서 다룬다.

### 전체 검사

`fvm dart format --output=none --set-exit-if-changed .`에서 395개 파일 변경 없음. `fvm flutter analyze`와 `git diff --check` 통과. macOS에서 `fvm flutter test -r expanded` 1,014개 통과, Linux 전용 온보딩 화면 비교 1개 제외.
