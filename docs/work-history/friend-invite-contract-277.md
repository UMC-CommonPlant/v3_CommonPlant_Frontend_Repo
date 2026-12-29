# 친구 초대 식별자 전환 #277

## 2026-12-29 전환 범위와 완료 조건

백엔드 [#195](https://github.com/UMC-CommonPlant/v3_CommonPlant_Backend_Repo/pull/195)가 develop `0b74b32`에 병합됐다. [dev OpenAPI](https://commonplant-dev.okbear.dev/api/v1/api-docs/json)에서 `receiverNanoId` 배열과 받은 요청 삭제 경로를 확인했다. 아래 12월 27일 기록은 전환 전 기준이다.

1. 검색 결과의 `id`로만 초대한다. 동명이인의 선택 순서, 잘못된 ID 차단, 중복 제출 방지, F202~F205 안내와 실패 시 이름 재전송이 없음을 검증한다.
2. 받은 요청 화면의 ‘삭제’는 본인이 받은 요청의 숫자 `friendId`로 `DELETE /friends/request/{friendId}`를 호출한다. 기존 수락과 거절 API를 보존하고 삭제 성공 시 목록·배지가 갱신되는지, 실패 시 항목이 유지되는지 확인한다.
3. FVM으로 포맷·분석·전체 테스트와 `git diff --check`를 실행한다. 실계정 발송·수락·삭제 및 기존 요청 이관 여부는 #388의 별도 Android QA로 남긴다.

### 구현과 검증 결과

- `cef3fbe`에서 검색 응답의 문자열 `id`만 사용하고, 비어 있거나 중복된 수신자 ID는 전송 전에 차단했다. 동명이인을 B, A 순으로 선택하면 `{"receiverNanoId":["nano-b","nano-a"],"placeCode":"aBcDeF"}`를 한 번 보낸다. F202~F205와 일반 오류에서 자동 재전송하지 않는다.
- `704189c`에서 받은 요청 삭제를 본문 없는 DELETE로 전환했다. 수락과 삭제 모두 F201이면 목록을 다시 읽고, 마지막 요청이 없어져도 안내를 유지한다. 그 밖의 실패는 재시도할 수 있도록 항목을 남긴다.
- `fvm dart format --output=none --set-exit-if-changed .` 392개 파일 변경 없음. `fvm flutter analyze` 이상 없음. `fvm flutter test -r expanded` 1,026개 통과, macOS에서 Linux 전용 온보딩 골든 1개 제외. `git diff --check` 통과.
- 검증에는 모의 HTTP 전송 계층을 사용했다. 인증된 서버 요청과 실기기 검증은 진행하지 않았다.

| 남은 확인 | 관련 코드 | 확인 방법 |
| --- | --- | --- |
| 중복·재시도 규칙 | `FriendRepository.sendRequest`, `PlaceFriendRequestController` | 서버가 같은 트랜잭션에서 전원을 검증하고 저장한다. `receiverList`는 수신자 ID 목록을 그대로 돌려주므로 개별 성공으로 해석하지 않는다. 응답 유실 뒤 재요청 시 중복 저장 여부를 확인한다. |
| 기존 대기 요청과 재초대 | `remotePlaceInvitationsProvider`, `PlaceInvitationController` | #388에서 기존 요청 조회, 삭제 후 배지와 재초대, 수락 후 멤버·장소 재조회를 검증한다. 거절 API는 별도로 유지하며 앱의 삭제 동작과 구분한다. |

## 2026-12-27 사전 조사

2026-12-27 · 프론트 `develop 3bd0ad4`에서 서버 [PR #195](https://github.com/UMC-CommonPlant/v3_CommonPlant_Backend_Repo/pull/195)의 변경 영향을 확인한다. 서버 develop에 아직 반영되지 않은 계약이므로 현재 앱의 네트워크 요청은 변경하지 않는다.

### 순서와 완료 조건

1. 개발 브랜치와 서버 PR의 전송·조회·삭제 계약을 실제 DTO와 서비스로 대조한다. 전환 대상과 서버 결정이 필요한 항목을 분리한다.
2. 실제 프론트 검색 응답 파싱부터 선택까지 동명이인 식별자가 유지되는지 검사한다. HTTP 요청을 메모리에서 가로채 현재 요청 본문과 실패 시 중복 전송 여부를 확인한다.
3. 수락·거절은 초대 ID를 사용한다는 점을 확인하고, 배포 후 전환할 테스트와 실제 두 계정 검증 절차를 기록한다. 실제 발송이나 삭제는 수행하지 않는다.

남은 멤버 쓰기·일괄 결과 계약과 기기 검증은 [기존 #277 기록](place-api-update-277.md)에서 이어 간다.

### 서버 소스 대조와 전환 범위

[개발 브랜치 DTO](https://github.com/UMC-CommonPlant/v3_CommonPlant_Backend_Repo/blob/0cae165d8a8b616622648e6622b819046997d618/src/main/java/com/commonplant/garden/friend/dto/FriendDto.java)와 [#195 DTO](https://github.com/UMC-CommonPlant/v3_CommonPlant_Backend_Repo/blob/f5a8cdd80a64887cddcf627f4975caa885e17e78/src/main/java/com/commonplant/garden/friend/dto/FriendDto.java), [서비스](https://github.com/UMC-CommonPlant/v3_CommonPlant_Backend_Repo/blob/f5a8cdd80a64887cddcf627f4975caa885e17e78/src/main/java/com/commonplant/garden/friend/service/FriendServiceImpl.java), [컨트롤러](https://github.com/UMC-CommonPlant/v3_CommonPlant_Backend_Repo/blob/f5a8cdd80a64887cddcf627f4975caa885e17e78/src/main/java/com/commonplant/garden/friend/controller/FriendController.java)를 대조했다. 기준 커밋은 각각 `0cae165`와 `f5a8cdd`다. 서버 배포 여부는 확인하지 않았다.

| 흐름 | 현재 동작과 변경 지점 | 전환 조건과 재검증 |
| --- | --- | --- |
| `GET /users/{keyword}` | [현행](https://github.com/UMC-CommonPlant/v3_CommonPlant_Backend_Repo/blob/0cae165d8a8b616622648e6622b819046997d618/src/main/java/com/commonplant/garden/user/dto/UserResponse.java)과 [#195](https://github.com/UMC-CommonPlant/v3_CommonPlant_Backend_Repo/blob/f5a8cdd80a64887cddcf627f4975caa885e17e78/src/main/java/com/commonplant/garden/user/dto/UserResponse.java) 모두 `id`에 nanoId를 담는다. `user_mapper.dart` → `UserProfile.id` → `placeFriendSearchProvider` → `PlaceFriendProfile.id`로 전달한다. | 동명이인을 각각 선택·해제한다. ID 누락 시 검색 실패를 확인한다. 실제 서버 응답에서 `id`가 nanoId인지 확인한다. |
| `POST /friends/request` | `place_friend_request_controller.dart`에서 `friend.name`을 모으고 `friend_requests.dart`의 `SendFriendRequest`가 `receiverName` 배열과 `placeCode`를 보낸다. | 서버 배포와 구버전 호환 범위가 확인되면 `friend.id`를 검증하고 `receiverNanoId` 배열로 교체한다. 이름과 ID를 혼합하거나 실패 후 다른 형식으로 재전송하지 않는다. |
| 전송 결과 | #195의 `receiverList`는 ID 목록이다. 현재 `FriendRemoteDataSource.sendRequest`는 응답 본문을 사용하지 않는다. | #195는 발신자 소속 및 수신자 전원을 저장 전에 확인한다. 부분 성공·중복 요청·재시도 결과는 미확정이다. 오류 후 성공으로 표시하거나 자동 재발송하지 않는지 확인한다. |
| 목록·수락·거절 | `GET /friends/requests`의 `result.requests`와 `POST /friends/accept`, `POST /friends/decline`의 숫자 `friendId`를 유지한다. | 기존 이름 기반 대기 요청의 이관·조회 가능 여부를 서버와 확인한다. 수락 후 멤버와 장소 목록, 거절 후 받은 요청을 재조회한다. |
| 받은 요청 삭제 | `place_invitation_controller.dart`의 `delete`는 현재 거절을 호출한다. #195는 별도로 `DELETE /friends/request/{friendId}`를 추가한다. | 거절과 삭제의 차이, 목록 노출과 재초대 정책이 결정될 때까지 호출을 유지한다. 발신자의 취소로 사용하지 않는다. |

### 재현과 테스트

- `915a2a3`의 `place_friend_contract_test.dart`는 Dio 전송 어댑터만 대체한다. 검색 응답 파싱, 동명이인 선택·해제, 누락 ID 오류, 200·400 응답별 단일 POST와 수락·거절 본문을 총 5건으로 확인했다. HTTP 400은 모의 오류이며 서버의 확정 응답 코드로 가정하지 않는다.
- 별도 로컬 사본에서 동명이인 B, A를 선택하고 새 규격을 기대하면 현행 전송은 `{"receiverName":["초록","초록"],"placeCode":"aBcDeF"}`여서 성공·실패 2건 모두 불일치했다. 컨트롤러와 DTO를 임시로 전환하자 `{"receiverNanoId":["nano-b","nano-a"],"placeCode":"aBcDeF"}`를 확인했다. 전환 코드는 이 브랜치에 포함하지 않는다.
- 전환 시 갱신할 테스트는 `friend_requests_test.dart`, `friend_remote_data_source_test.dart`, `friend_repository_test.dart`, `place_friend_add_page_test.dart`, `place_friend_request_controller_test.dart`, `place_friend_contract_test.dart`다. 임시 전환본에서 이 6개 파일의 28개 검사가 통과했다.
- 현행 브랜치는 포맷·정적 분석·`git diff --check` 통과. 로컬 소켓 제한으로 FVM의 Flutter 엔진에서 단독 972개, #370·#371·#373·#375 및 #376을 포함한 로컬 통합본에서 1,001개 통과. 각각 Linux 전용 골든 1개는 macOS에서 제외했다.

### 서버 배포 후 Android 확인

1. 테스트 발신자와 수신자 계정으로 기존 요청의 조회 여부를 먼저 확인한다. 동명이인 오발송 검증에는 같은 이름의 비교 계정을 추가한다.
2. ID 전환 빌드에서 대상 한 명에게만 요청을 보낸 뒤 선택한 계정에만 도착했는지 대조한다. 수락과 거절은 각각 새 요청으로 시험한다.
3. 다중 요청에 이미 가입한 멤버가 섞인 경우, 잘못된 ID, 재시도 시 실제 저장 건수와 양쪽 목록을 확인한다. 결과 계약이 정해지기 전에는 #277을 열어 둔다.
