# 저장 요청 중 화면 이탈 방지 #405

[버그 #405](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/405) · [Android 통합 QA #381](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/381)

## 문제와 결정

기준은 develop `f47d136`이다. 식물 등록 도중 취소하면 성공 응답 전에 폼이 폐기되어 홈의 식물 목록이 갱신되지 않았다. 메모 삭제, 장소 수정, 팀짱 위임도 요청 중 구독을 종료하면 같은 문제가 발생했다.

사용자가 선택한 C안에 따라 저장 중에는 사용자의 화면 이탈을 막는다. 성공하면 기존 갱신과 이동을 수행한다. 실패하면 현재 초안과 오류 안내를 유지하고 다시 제출하거나 화면을 나갈 수 있게 한다. 이전에 누른 뒤로가기를 예약하지 않는다.

## 단계별 계획

| 단계 | 범위와 완료 조건 | 검증 |
| --- | --- | --- |
| 1 | 식물·장소·회원정보 등 폼에서 기존 제출 상태로 뒤로가기와 취소를 막는다. 입력 변경·자식 선택 화면·중복 제출에 관한 기존 정책을 유지한다. | 지연된 성공·실패에서 취소와 뒤로가기, 초안, 재시도, 성공 이동과 목록 갱신 |
| 2 | 친구 요청과 팀짱 위임, 메모 삭제, 상세 화면의 삭제·나가기 등에서도 사용자 이탈을 막는다. | 진행 중 이탈 경로와 처리 후 잠금 해제, 상세·목록 재조회 |
| 3 | 가입과 기존 보호 화면을 검토하고 세션이 교체되면 이전 응답이 새 세션의 이동·갱신을 일으키지 않는지 확인한다. | 인증·메모·회원탈퇴와 계정 전환 회귀 검사 |
| 4 | 정책과 검증 결과를 기록한다. | FVM 포맷·분석·전체 테스트, Git diff 검사와 Android 모의 요청 |

앱 강제 종료와 영구 초안 저장은 범위에서 제외한다. 서버 자동 재시도·중복 처리 계약을 변경하지 않으며 실제 서버에 데이터를 쓰지 않는다.

## 구현과 검증 결과

- 시스템 뒤로가기와 상단 뒤로가기는 기존 제출 상태를 사용한다. 취소·건너뛰기·홈으로 등 화면을 닫는 동작도 제출 중에 막는다. 이름·주소·날짜 등 기존에 허용된 입력은 유지한다.
- 장소 등록 중 주소 검색을 다시 열어 둔 경우 성공 시 검색을 닫고 제출한 폼을 친구 추가 화면으로 교체한다. 실패 시 폼을 유지한다.
- 삭제·나가기·위임 중에는 관련 화면의 다른 조작과 포커스도 막는다. 받은 초대는 처리 중인 항목이 모두 끝나야 뒤로갈 수 있다.
- 물주기는 카드별로 동작하며 화면이 닫혀도 같은 세션에서 성공하면 목록과 상세를 갱신한다. 같은 식물의 수정은 물주기 완료 후 시작해 응답에 따른 편집 정보 갱신으로 초안이 초기화되지 않게 했다.
- 가입은 전용 뒤로가기와 약관 열기를 제어한다. 메모 작성과 회원탈퇴는 기존 이탈 방지를 유지한다. 세션 변경에 따른 라우팅과 이전 세션의 늦은 응답 폐기 기준은 그대로다.

### 커밋별 범위

로컬과 GitHub 커밋은 생성 경로가 다르며 각 단계에서 파일 트리의 일치를 확인했다.

| 로컬 | GitHub | 범위와 검증 |
| --- | --- | --- |
| `3783d7a` | [`1b038f4`](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/1b038f4a7ddfafad173597af09c1fd4c572693ff) | 범위와 검증 계획 |
| `8055eaa` | [`0321a8a`](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/0321a8a115be1d0c88c3946af0eae7e09d7da86a) | 공통 뒤로가기, iOS 스와이프, 탭·포커스 복구 |
| `49d0db9` | [`defb20c`](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/defb20c67545dda2f564050284266e0703b8a11a) | 식물 등록과 수정, 같은 식물 물주기 지연 |
| `02f5f0d` | [`849b949`](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/849b949b76eb1066aed082e4c0113f5b21c3559b) | 장소 등록·수정과 주소 검색, 친구 요청·초대·위임 |
| `678a9c5` | [`678f925`](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/678f92580536997fa907559fe0f0287d9f1d8512) | 메모·식물·장소 삭제와 나가기, 다른 화면에서 물주기 완료 |
| `a5db6f1` | [`2dae73e`](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/2dae73ead9269bd969d6457b93a6b72b54860e56) | 가입과 회원정보 변경 중 뒤로가기, 실패 후 입력과 재시도 |
| `1da5708` | [`b8c434d`](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/commit/b8c434d572d9b3bdca13fb6f26a015009e77b73e) | 홈에서 폼을 연 경우와 직접 진입하는 경우의 라우팅 |

### 검사

| 환경 | 결과 |
| --- | --- |
| `fvm dart format --output=none --set-exit-if-changed .` | 394개 파일, 변경 없음 |
| `fvm flutter analyze` | 지적 사항 없음 |
| `fvm flutter test -r expanded` | macOS에서 1,023개 통과, Linux 전용 온보딩 골든 1개 제외 |
| `git diff --check` | 통과 |
| Android 36.1 에뮬레이터, 모의 Dio 응답 | 지연 성공·타임아웃 2개 통과. 식물 등록 요청 중 취소·상단·시스템 뒤로가기를 눌러도 폼 유지. 성공 시 등록 1회, 목록 조회 1→2회, 홈 복귀. 타임아웃 시 조회 1회 유지, 오류·입력·버튼 복구와 뒤로가기 확인 |
| 별도 임시 폴더에서 #398·#400·#402·#404 코드와 합산 | #398과 #402의 `place_remote_data_source.dart`에 추가된 두 import를 모두 유지하고 이름순으로 정렬했다. 분석 통과, 테스트 1,106개 통과, Linux 전용 1개 제외. PR이나 브랜치를 병합하지 않았다. |

Android 검증은 실제 API 대신 지연시킨 응답을 사용했다. iOS 스와이프는 위젯 테스트로 확인했다. 실제 서버, 실기기, 앱 프로세스 종료 후 복원은 검증 범위에 포함하지 않았다.
