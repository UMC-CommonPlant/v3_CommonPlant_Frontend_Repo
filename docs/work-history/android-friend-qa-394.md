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
