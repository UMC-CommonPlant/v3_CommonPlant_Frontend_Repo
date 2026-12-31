# Android 2차 QA 후속 조치 #392–#395

2026-12-29 · [QA #381의 재현 기록](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/381#issuecomment-8187511823)은 프론트 [#391](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/pull/391)과 백엔드 `0b74b32`를 연결한 격리 환경에서 얻었다. 이번 수정은 `develop`의 `f47d136`에서 시작한다.

## 프론트 구현 순서와 완료 조건

1. [#394](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/394) · `UserRepository.searchUsers`에서만 HTTP 404와 `U101`이 함께 오면 빈 목록을 반환한다. 기존 빈 결과 안내와 정상 재검색을 확인한다. 통신 장애, 다른 상태·코드, 잘못된 응답, 내 정보 및 친구 요청 조회의 오류는 유지한다.
2. [#395](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/395) · `friend_mapper.dart`에서 발신자 사진이 저장 키이거나 URL 형식이 잘못되면 기본 이미지를 사용한다. 정상 HTTP(S) URL과 요청 정보는 보존한다. API 주소에 저장 키를 붙이거나 이름으로 발신자를 추정하지 않는다.
3. 변경별 단위·위젯 테스트 후 FVM 포맷, 정적 분석, 전체 테스트, `git diff --check`를 수행한다. #391과 함께 적용한 사본에서도 초대·검색 회귀를 확인한다.

## 백엔드 전달 및 재검증

| 이슈 | 서버 작업과 필요한 응답 | 프론트 확인 지점 | 재검증 |
| --- | --- | --- | --- |
| [#392](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/392) 장소 삭제 후 자료 잔존 | `PlaceServiceImpl.deletePlaceWithRelations`에서 개별 식물 삭제와 동일하게 메모·이미지 참조와 저장 객체를 정리한다. 기존 잔여 데이터도 점검한다. | `PlaceRemoteDataSource`, `UserAccountController`의 장소 삭제·탈퇴 호출을 유지한다. 앱이 식물을 먼저 삭제하면 위임할 자료가 사라질 수 있다. | 직접 삭제, 마지막 멤버 탈퇴, 전체 장소 탈퇴, 회원탈퇴 후 DB와 이전 URL에서 확인한다. 멤버가 남아 위임된 장소의 사진·메모는 유지돼야 한다. |
| [#393](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/393) 요청 목록 전체 실패 | 장소 삭제와 계정 탈퇴 때 관련 초대를 정리한다. `FriendServiceImpl.getFriendRequests`에서 기존에 발신자·장소가 사라진 건이 있어도 유효한 요청을 반환한다. 유효한 요청이 없으면 `200`과 `result.requests: []`를 반환한다. | `FriendRepository.fetchRequests`, `remotePlaceInvitationsProvider`의 오류·재시도를 유지한다. 목록 조회의 `P101`·`U101`은 검색 0건과 구분한다. | 서로 다른 초대 2건 중 한 장소를 삭제하거나 한 발신자가 탈퇴하면 남은 1건의 배지와 수락·삭제를 확인한다. 마지막 건이 사라지면 빈 목록을 확인한다. |
| [#395](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/395) 발신자 사진 | `FriendServiceImpl.getFriendRequests`에서 사용자 조회와 같은 URL 변환을 적용해 `senderImgUrl`에 접근 가능한 절대 URL 또는 사진이 없을 때 `null`을 반환한다. | `FriendInvitation.senderImageUrl` → `PlaceInvitationListItem`의 프로필 사진과 기본 이미지 표시를 확인한다. | 사진이 있는 발신자와 없는 발신자를 함께 초대 목록에서 확인한다. 로드 실패 때도 목록과 수락·삭제가 동작해야 한다. |

### 서버 담당자 참고 코드

- #392 · [장소 하위 데이터 삭제](https://github.com/UMC-CommonPlant/v3_CommonPlant_Backend_Repo/blob/0b74b326aaec0ff96d87a28735f7436e116aa466/src/main/java/com/commonplant/garden/place/service/PlaceServiceImpl.java#L302-L318)에서 [개별 식물 삭제](https://github.com/UMC-CommonPlant/v3_CommonPlant_Backend_Repo/blob/0b74b326aaec0ff96d87a28735f7436e116aa466/src/main/java/com/commonplant/garden/plant/service/PlantServiceImpl.java#L39-L46)의 메모 정리와 [커밋 후 파일 삭제](https://github.com/UMC-CommonPlant/v3_CommonPlant_Backend_Repo/blob/0b74b326aaec0ff96d87a28735f7436e116aa466/src/main/java/com/commonplant/garden/image/service/ImageServiceImpl.java#L108-L118)를 함께 적용할 수 있는지 확인한다.
- #393 · [회원탈퇴 트랜잭션](https://github.com/UMC-CommonPlant/v3_CommonPlant_Backend_Repo/blob/0b74b326aaec0ff96d87a28735f7436e116aa466/src/main/java/com/commonplant/garden/user/facade/UserWithdrawalFacade.java#L38-L47)과 [초대 정리 메서드](https://github.com/UMC-CommonPlant/v3_CommonPlant_Backend_Repo/blob/0b74b326aaec0ff96d87a28735f7436e116aa466/src/main/java/com/commonplant/garden/friend/service/FriendServiceImpl.java#L142-L148)의 연결을 확인한다. 요청을 조회하는 본인이 없는 경우의 오류는 유지한다.
- #395 · [받은 요청의 발신자](https://github.com/UMC-CommonPlant/v3_CommonPlant_Backend_Repo/blob/0b74b326aaec0ff96d87a28735f7436e116aa466/src/main/java/com/commonplant/garden/friend/service/FriendServiceImpl.java#L110-L125)에 [ImageService.getImageUrl](https://github.com/UMC-CommonPlant/v3_CommonPlant_Backend_Repo/blob/0b74b326aaec0ff96d87a28735f7436e116aa466/src/main/java/com/commonplant/garden/image/service/ImageServiceImpl.java#L52-L62)을 적용하면 저장 키를 노출하지 않고 사진이 없는 경우도 처리할 수 있다.

## 구현 및 검증 결과

| 커밋 | 범위 | 확인 결과 |
| --- | --- | --- |
| `49b191b` | 구현 순서 및 서버 재검증 항목 | `git diff --cached --check` 통과 |
| `7db31da` | 닉네임 검색 오류 구분 및 화면 재검색 | 수정 전 404 U101 실패 재현. `fvm flutter test` 사용자 데이터·친구 계약·친구 추가 화면 33건 통과 |
| `1419bdd` | 발신자 사진 URL 판정 및 요청 수락 | 수정 전 저장 키로 네트워크 이미지 생성 재현. `fvm flutter test` 친구 데이터·받은 요청 화면·컨트롤러 29건 통과 |

- Flutter 3.35.7 · `fvm dart format --output=none --set-exit-if-changed .` 392개 파일 변경 없음. `fvm flutter analyze` 이상 없음. `fvm flutter test -r expanded` 1,015건 통과.
- #391 `de63621`과의 임시 병합본에서도 분석 이상 없음, 전체 테스트 1,033건 통과. 두 실행에서 macOS 환경이라 Linux 전용 골든 1건씩 제외했다.
- 임시 병합본에서 Android API 36 에뮬레이터(360×800, 글자 130%)와 로컬 HTTP 응답 대역으로 추가 검증했다. 검색 404 U101의 빈 결과 → 정상 재검색 → 500 U101의 재시도 안내, 목록 404 P101·U101 재시도, 저장 키의 기본 이미지와 정상 URL 사진 표시, 요청 삭제 후 나머지 1건 유지를 확인했다. 이 검사는 개발 서버의 데이터 정리나 사진 URL 변환을 검증하지 않는다.

## 받은 요청 재조회 실패 점검 #393

1. 성공한 목록을 갱신할 때 장소 삭제(P101)와 발신자 탈퇴(U101)로 전체 조회가 실패하는 상황을 재현한다.
2. 원격 목록과 홈 요청 수가 오류를 빈 목록이나 0건으로 바꾸지 않는지 검사한다. 이전 초대가 이미 무효일 수 있으므로 확인·삭제 버튼을 노출하지 않는다. 수동 재시도 후 유효한 요청만 표시하고 처리한 뒤 0건을 확인한다.
3. 위젯 테스트와 기존 홈·세션 격리 테스트, 포맷·분석·전체 테스트로 검증한다.

| 서버 재개 조건 | 앱 확인 위치 | 재검증 |
| --- | --- | --- |
| 백엔드 #205에서 무효 초대가 섞여도 유효한 요청 목록 반환 | FriendRepository, remotePlaceInvitationsProvider, PlaceInvitationsPage, HomeBody | Android 두 계정으로 장소 삭제·발신자 탈퇴 후 배지, 남은 초대 처리, 마지막 요청 제거를 확인한다. |
