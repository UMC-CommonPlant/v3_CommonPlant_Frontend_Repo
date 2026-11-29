# Figma 프레임 매핑

이 문서는 Figma `phase 0` 화면을 구현할 때 화면, route, Figma frame 이름, node-id, 구현 PR을 빠르게 찾기 위한 탐색 지도입니다.
라우팅 정책은 `docs/routing-guide.md`를 기준으로 보고, 실제 Figma 노드 탐색은 이 문서를 먼저 확인합니다.

## 기준

- Figma 파일: `Common Plant 복제`
- Figma file key: `CyNKSHNXzhzhpy36ELMMbq`
- Figma page: `phase 0` (`0:1`)
- User 후속 화면 Figma 파일: `Common-Plant`
- User 후속 화면 file key: `aczb7WXctn1R3YFjmkgtXf`
- MCP tool에는 node-id를 `1:3308`처럼 콜론 형식으로 전달합니다.
- 브라우저 URL의 `node-id` query에는 `1-3308`처럼 하이픈 형식으로 전달합니다.
- Figma에 같은 이름의 프레임이 여러 개 있으면 이 문서의 `비고`에 적힌 기준을 우선합니다.

## 갱신 규칙

1. 새 화면을 구현하기 전에 이 문서에서 route와 frame 이름, node-id를 먼저 확인합니다.
2. node-id가 `확인 필요`이면 Figma metadata로 실제 프레임을 확인한 뒤 이 문서를 먼저 갱신합니다.
3. 검색 결과, 버튼 처리 결과, alert, bottom sheet는 별도 route가 아니라 `상태 프레임`으로 기록합니다.
4. 구현 PR이 생기면 `구현 PR` 칸에 PR 번호를 추가합니다.
5. 기존 Figma 프레임이 바뀌면 이전 node-id를 지우기보다 `비고`에 변경 근거를 남깁니다.

## Phase 0 Route-Level 화면

| 도메인 | 화면 | Route | Figma frame | node-id | 상태 | 구현 PR | 비고 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Home | 홈 | `/` | `#2 Main/D` | `1:2332` | 기본 | #16 | 2026-08-19 Figma 원본 metadata와 screenshot에서 장소 추가 CTA, 비활성 식물 추가 CTA가 있는 초기 상태로 확인. 같은 이름의 `1:6296` 로그인 필요 상태와 구분 |
| Home | 홈 | `/` | `#2 Main (요청있을 시)` | `1:6156` | 요청 있음 | #21 | 홈 요청 버튼 확인에 사용 |
| Home | 홈 | `/` | `#2 Main/D` | `1:6296` | 로그인 필요 안내 | #16 | route가 아닌 홈 상태 |
| Onboarding | 온보딩 | `/onboarding` | `#1-1` | `1:4822` | 기본 | #18 |  |
| Login | 로그인 | `/login` | `#1-2 Log in` | `2078:5377` | 기본 | #19 |  |
| Login | 프로필 설정 | `/profile/setup` | `#1-2-2 Log in` | `1:1660` | 기본 | #20 |  |
| Login | 프로필 설정 | `/profile/setup` | `#1-2-2 Log in / Clear` | `1:1772` | 입력 완료 | #20 |  |
| Login | 프로필 설정 | `/profile/setup` | `#1-2-2 Log in / Picture` | `1:1680` | 사진 선택 sheet | #20 | route가 아닌 상태 |
| Login | 프로필 설정 | `/profile/setup` | `#1-2-2 Log in / Picture` | `1:1702` | 사진 삭제 alert | #20 | 같은 frame 이름의 alert 상태 |
| Terms | 개인정보 이용약관 | `/terms/privacy` | `#1-2-3 Sign up / 2D` | `1:1747` | 기본 | #20 |  |
| Place | 장소 친구 요청 | `/places/invitations` | `#2-2 Main / 장소 친구 요청` | `1:4853` | 기본 | #21 |  |
| Place | 장소 친구 요청 | `/places/invitations` | `#2-2 Main / 장소 친구 요청 (BTN 결과값)` | `1:4914` | 버튼 처리 후 | #21 | route가 아닌 상태 |
| Place | 장소 등록 | `/places/new` | `#2-2-2 장소 등록` | `1:4132` | 기본 | #23 |  |
| Place | 장소 사진 설정 | `/places/new`, `/places/:placeId/edit` | `#2-2-2 장소 등록` | `1:4341` | 이미지 액션 시트 | #352 | 앨범·기본 이미지·취소 |
| Place | 주소 검색 | `/places/new/address-search` | `#2-2-2-2 장소 등록 / 주소 검색` | `1:4183` | 검색 전 | #24 | 결과 없는 기본 상태 |
| Place | 주소 검색 | `/places/new/address-search` | `#2-2-2-2 장소 등록 / 주소 검색` | `1:4201` | 키보드 표시 | #24 | route가 아닌 입력 상태 |
| Place | 주소 검색 | `/places/new/address-search` | `#2-2-2-2 장소 등록 / 주소 검색` | `1:4151` | 검색 결과 | #24 | 결과 리스트 기준 구현 |
| Place | 친구 추가 | `/places/new/friends` | `#2-2-2-2 장소 등록-친구 추가 (기존 친구x)` | `1:3308` | 기본 | #25 | 검색 전 결과 없음 |
| Place | 친구 추가 | `/places/new/friends` | `#2-2-2-2 장소 등록-친구 추가 (기존 친구x) 과정1` | `1:3351` | 검색 결과 | #25 | 검색어 `커먼` 입력 상태 |
| Place | 친구 추가 | `/places/new/friends` | `#2-2-2-2 장소 등록-친구 추가 (기존 친구x) 과정2` | `1:3660` | 친구 선택 후 | #29 | 검색어 `커먼` 입력 후 선택 친구 마크 표시 |
| Place | 장소 수정 | `/places/:placeId/edit` | `#2-2-2 장소 수정` | `1:4220` | 기본 | #31 | 중복 후보 `1:6261`보다 최신 위치의 프레임 우선 |
| Place | 친구 관리 | `/places/:placeId/friends` | `#2-3-2 친구 관리` | `1:3417` | 기본 | #32, #246 | #277 작업 브랜치: 실제 nanoId·팀짱 표시와 현재 팀짱의 위임 액션 연결. 추가·제거는 미지원, 실제 서버·실기기 QA 별도 |
| Place | 친구 관리 | `/places/:placeId/friends` | `#2-3-2 친구 관리 - 삭제 알럿 (리더` | `1:3491` | alert | #32 | fixture 모드에서 유지, API 모드는 삭제 endpoint 부재로 미노출 |
| Place | 장소 상세 | `/places/:placeId` | `#2-3 My place 리더화면` | `1:2393` | 리더 | #33 | #277 작업 브랜치 API 모드: 식물 추가·장소 수정·전체 삭제·나가기. 나가기 영향 경고는 새 서버 계약 기준, 실기기 QA 별도 |
| Place | 장소 상세 | `/places/:placeId` | `#2-3 My place 팀원화면` | `1:2708` | 팀원 | #33 | #277 작업 브랜치 API 모드: 식물 추가·본인 나가기, 전체 장소 삭제와 구분 |
| Plant | 식물 등록 검색 | `/plants/new/search` | `#2-2-3 식물 등록` | `1:4513` | 기본 | #34 | 검색 전 결과 없음 |
| Plant | 식물 등록 검색 | `/plants/new/search` | `#2-2-3 식물 등록(검색 후)` | `1:4610` | 검색 결과 | #34 | 검색어 `몬스테라` 입력 상태 |
| Plant | 식물 등록 정보 입력 | `/plants/new/details` | `#2-2-3-2 식물 등록` | `1:4362` | 기본 | #34 | 1단계 검색 결과 선택 후 입력 화면 |
| Plant | 식물 수정 | `/plants/:plantId/edit` | `#2-2-3-3 식물 수정` | `1:4254` | 기본 | #35 |  |
| Plant | 식물 상세 | `/plants/:plantId` | `#2-4 My plants` | `1:5186` | 기본 | #36 | 기본 상세 화면 |
| Plant | 식물 상세 | `/plants/:plantId` | `#2-4 My plants` | `1:5539` | 메뉴 | #36 | route가 아닌 더보기 수정/삭제 상태 |
| Memo | 메모 작성 | `/plants/:plantId/memos/new` | `#2-4-2 메모 작성` | `1:4984` | 기본 | #37 | 사진/본문 입력 전 기본 상태 |
| Memo | 메모 작성 | `/plants/:plantId/memos/new` | `#2-4-2 메모 작성` | `1:5035` | 입력 | #37 | 사진 1장 및 본문 입력 상태 |
| Memo | 메모 목록 | `/plants/:plantId/memos` | `#2-4-3 메모` | `1:3749` | 기본 | #38 | `375×1434` scroll content 전체 프레임 |
| Memo | 메모 목록 | `/plants/:plantId/memos` | `#2-4-3 메모 수정/삭제` | `1:3852` | 메뉴 | #38 | route가 아닌 `375×812` 수정/삭제 popup 상태 |
| Memo | 메모 목록 | `/plants/:plantId/memos` | `#2-4-3 메모 삭제 alert` | `1:3964` | alert | #38 | route가 아닌 `375×812` 게시물 삭제 dialog 상태 |
| User | 마이페이지 | `/me` | `04 마이페이지 - 메인` | `1:22439` | 기본 | #238 | `Common-Plant` 파일 기준, Home 하단 My 탭과 연결 |
| User | 설정 | `/me/settings` | `#4-3설정` | `1:22196` | 기본 | #238 | 알림 토글은 API 부재로 화면 세션 상태, 로그아웃 확인 dialog 상태 포함 |
| User | 회원탈퇴 | `/me/settings/withdrawal` | `#4-3-2 회원탈퇴` | `170:13129` | 기본 | #335 | 유의사항 확인 후 삭제 버튼 활성화 |
| User | 회원 정보 수정 | `/me/edit` | `#4 -2 수정` | `1:22313` | 기본 | #238 | 이름 수정은 `PUT /users`, 이미지 선택은 정책 확정 전까지 진입 안내만 제공 |

2026-11-05 #277의 멤버 역할·위임·나가기 설명은 업데이트된 API 계약과 작업 브랜치의
화면 동작을 반영한다. Figma 파일·프레임·node-id를 수정하거나 새 상태 프레임을
확인한 기록은 아니다. 계약과 검증 범위는 [멤버 조회](archive/work-history/place-members-contract-277.md),
[팀짱 위임](archive/work-history/place-owner-api-277.md), [장소 나가기](archive/work-history/place-leave-api-277.md)를 따른다.

## 메인 하단 탭 구현 경계

Figma 화면이나 route 계약이 확인된 정원과 마이만 실제 목적지로 연결합니다. 정보, 이야기, 캘린더는 탭을 비활성화하거나 임시 route를 만들지 않고, 선택하면 현재 화면에서 `준비 중인 기능입니다` Snackbar를 표시합니다.

| 탭 | 화면·Route | 현재 동작 | 추후 연결 조건 |
| --- | --- | --- | --- |
| 정보 | 없음 | 구현 예정 Snackbar | Information 화면·route 요구사항 확정 |
| 이야기 | 없음 | 구현 예정 Snackbar | Story 화면·route 요구사항 확정 |
| 정원 | Home `/` | 실제 화면 이동 | 구현 완료 |
| 캘린더 | 없음 | 구현 예정 Snackbar | Calendar 화면·route 요구사항 확정 |
| 마이 | User `/me` | 실제 화면 이동 | 구현 완료 |

## node-id 확인 로그

| 확인일 | 대상 | 확인 결과 | 판정 및 반영 |
| --- | --- | --- | --- |
| 2026-05-25 | Home `#2 Main` 기본 | MCP metadata에서 `#2 Main (요청있을 시)` (`1:6156`)와 `#2 Main/D` (`1:6296`)는 확인했지만, 기본 `#2 Main` exact frame은 확인하지 못했다. 요청 있음/로그인 필요 상태를 기본 화면 node-id로 대체하지 않는다. | Figma 원본에서 기본 홈 프레임을 직접 선택한 뒤 node-specific URL을 복사해 `node-id`를 콜론 형식으로 기록한다. |
| 2026-05-25 | Memo `#2-4-3 메모` 기본/메뉴/삭제 alert | #38 구현 기록에 route-level node-id가 직접 식별되지 않았다고 남아 있고, MCP metadata 재확인에서도 메모 작성(`1:4984`, `1:5035`) 이후 exact state frame을 확정하지 못했다. | Figma 원본에서 기본, 수정/삭제 popup, 삭제 alert 상태 프레임을 각각 직접 선택해 node-specific URL을 확보한다. |
| 2026-08-19 | Home 기본 | `phase 0` 전체 frame metadata에서 `#2 Main/D`가 `1:2332`, `1:6296` 두 개임을 확인했다. `1:2332` screenshot은 장소 추가 CTA와 비활성 식물 추가 CTA를 표시하고, `1:6296`은 로그인 필요 안내를 표시한다. | `1:2332`를 Home 기본으로 반영하고 `1:6156` 요청 있음, `1:6296` 로그인 필요 상태와 분리한다. |
| 2026-08-19 | Memo 기본/메뉴/삭제 alert | Figma 원본 metadata와 screenshot에서 `1:3749`, `1:3852`, `1:3964`가 각 frame 이름과 상태에 일치함을 확인했다. | 기본 `1:3749`, 메뉴 `1:3852`, 삭제 alert `1:3964`를 반영한다. |
| 2026-08-25 | User 마이페이지·설정·회원 정보 수정 | `Common-Plant` 파일의 node-specific design context와 screenshot에서 `1:22439`, `1:22196`, `1:22313`의 화면 구조, 텍스트, 간격, 상태를 확인했다. | 세 node를 `/me`, `/me/settings`, `/me/edit` route로 분리하고 설정·수정 화면은 마이페이지 action에서 push한다. |

## 갱신 이력

| ID | 이슈 | 커밋 | 변경 범위 | 검증 |
| --- | --- | --- | --- | --- |
| FIGMA-01 | #205 | `33c3e3d` | Home 기본과 Memo 기본/메뉴/삭제 alert의 node-id 및 중복 프레임 판정 근거 반영 | Figma 원본 read-only metadata·screenshot 확인, `git diff --check` |

## 구현 시 확인 순서

1. 위 표에서 대상 route와 상태 프레임을 찾습니다.
2. `node-id`가 있으면 `get_design_context`와 `get_screenshot`을 바로 호출합니다.
3. 같은 이름의 frame이 여러 개면 `상태`와 `비고`를 보고 구현 대상인지 확인합니다.
4. 구현 후 이 문서의 `구현 PR`과 상태 설명을 갱신합니다.
5. Figma와 코드가 다르게 결정된 부분은 PR 본문 또는 issue comment에 남깁니다.
