# 상태관리 Provider 작성 기준

커먼플랜트는 `flutter_riverpod`를 상태관리와 의존성 주입의 기본 도구로 사용합니다. 앱 루트는 `ProviderScope`로 감싸져 있고, 라우터도 Provider로 관리합니다.

## 현재 구조

| 파일 | 내용 |
| --- | --- |
| `lib/main.dart` | `ProviderScope` 적용 |
| `lib/app/router/app_router.dart` | `appRouterProvider` 정의 |
| `lib/core/network/user_data_session.dart` | 인증과 분리된 사용자 데이터 세대·활성 상태 |
| `lib/core/network/auth_token_writer.dart` | 세션 전환을 넘어서 공유하는 token 저장·삭제 순서 |
| `lib/features/login/presentation/providers` | Auth 세션·로그인·회원가입 Controller |
| `lib/features/place/presentation/providers` | Place 목록/상세/form/action Provider와 Controller |
| `lib/features/plant/presentation/providers` | Plant 목록/상세/form/action Provider와 Controller |
| `lib/features/memo/presentation/providers` | local Memo 목록 상태 Provider |

## 기본 원칙

- 서버 상태와 UI 입력 상태를 구분합니다.
- 전역 상태는 인증, 라우팅, 사용자 세션처럼 앱 전체에 필요한 것만 둡니다.
- feature 내부 상태는 feature의 `presentation/providers`에 둡니다.
- route page는 `ConsumerWidget`을 기본으로 하고 화면 동작 상태를 직접 소유하지 않습니다.
- 화면 위젯에서 API 호출, JSON 파싱, 에러 매핑을 직접 하지 않습니다.
- 비동기 상태는 loading, success, empty, error가 명확해야 합니다.
- Provider는 화면 rebuild 범위를 고려해 필요한 값만 watch합니다.

## Provider 선택 기준

| 상황 | 권장 Provider |
| --- | --- |
| 변하지 않는 의존성 주입 | `Provider` |
| 단순 파생 값 | `Provider` |
| 단일 primitive 화면 입력 상태 | `StateProvider` |
| 여러 값과 규칙이 묶인 화면 상태 | `NotifierProvider`, `AsyncNotifierProvider` |
| API 호출 결과 | `FutureProvider`, `AsyncNotifierProvider` |
| 사용자 액션으로 상태 전이가 많음 | `NotifierProvider`, `AsyncNotifierProvider` |
| 앱 전역 인증 상태 | 별도 Auth Provider |

입력 필드의 `TextEditingController`, `FocusNode`처럼 위젯 생명주기에 밀접한 객체는 작은 form/leaf StatefulWidget에서 관리합니다. 검색어, 선택값, 폼 draft, 제출, 검증, API 호출처럼 화면 동작을 설명하는 상태는 Controller Provider로 분리합니다.

## StatefulWidget과 Riverpod 경계

feature route page는 기본적으로 `ConsumerWidget`으로 작성합니다. StatefulWidget은 없애는 것 자체가 목표가 아니라 Flutter 객체 생명주기를 캡슐화하는 용도로 제한합니다.

Riverpod으로 이동하는 상태:

- 검색 query와 필터 결과
- 선택 ID와 선택된 domain/presentation model
- form draft와 initial/current 비교
- 이미지 선택 여부처럼 사용자 동작으로 바뀌는 값
- loading, submitting, success, failure
- `canSubmit`, `hasChanges`처럼 관련 상태에서 계산되는 값

leaf StatefulWidget에 남기는 상태:

- `TextEditingController`
- `FocusNode`
- `AnimationController`
- `ScrollController`, `PageController`
- 공용 위젯 내부의 포커스와 일시적 시각 interaction

Provider state에는 위 Flutter 객체나 `BuildContext`, widget instance를 저장하지 않습니다. leaf widget은 callback으로 문자열과 사용자 event만 Controller에 전달합니다.

화면을 나가면 폐기되어야 하는 form/search/selection Provider는 `autoDispose`를 우선하고, route argument마다 별도 상태가 필요한 경우 `family`를 사용합니다. 관련 필드를 Provider 하나씩 흩뜨리지 않고 이름 있는 불변 State로 묶습니다.

## 권장 파일 배치

```text
lib/features/plant/
  presentation/
    pages/
      plant_detail_page.dart
    providers/
      plant_detail_provider.dart
      plant_create_controller.dart
    widgets/
```

Provider 파일이 커지면 read provider와 write controller를 분리합니다.

## 상태 모델 기준

서버 데이터를 표시하는 화면은 최소한 아래 상태를 표현할 수 있어야 합니다.

| 상태 | 의미 |
| --- | --- |
| Loading | 최초 로딩 또는 명시적 새로고침 중 |
| Success | 표시할 데이터가 있음 |
| Empty | 요청은 성공했지만 표시할 데이터가 없음 |
| Error | 복구 가능한 실패가 있음 |

Riverpod의 `AsyncValue<T>`를 사용하면 loading/error/data를 기본으로 표현할 수 있습니다. empty는 data 내부 값이 비어 있는지 확인해 별도 UI로 분기합니다.

## 화면에서의 사용 기준

좋은 예시:

```dart
final plants = ref.watch(placePlantsProvider(placeId));
```

화면은 Provider의 상태를 보고 위젯을 선택합니다.

```dart
return plants.when(
  loading: () => const PlantListLoadingView(),
  error: (error, stackTrace) => PlantListErrorView(onRetry: retry),
  data: (items) {
    if (items.isEmpty) {
      return const PlantListEmptyView();
    }

    return PlantListView(items: items);
  },
);
```

API 호출 결과를 `build` 안에서 직접 await하거나, 화면에서 DTO의 raw JSON을 파싱하지 않습니다.

## Controller 기준

생성, 수정, 삭제처럼 사용자 액션으로 상태가 바뀌는 기능은 Controller를 둡니다.

Controller 책임:

- 현재 제출 중인지 관리합니다.
- 입력값 검증 결과를 반영합니다.
- repository를 호출합니다.
- 실패를 사용자용 에러 상태로 변환합니다.
- 성공 후 route 이동 또는 Provider invalidate를 호출할 수 있게 결과를 반환합니다.

화면 책임:

- Controller 상태를 watch합니다.
- 버튼 disabled/loading UI를 표시합니다.
- 성공 결과에 따라 route 이동이나 안내를 수행합니다.
- dialog, snackbar, navigation처럼 `BuildContext`가 필요한 UI effect를 수행합니다.

### 입력 상태와 진행 중 제출

입력값을 수정하는 메서드는 진행 중 요청의 `submitting` 상태를 유지합니다. Place·Plant·회원정보 수정은 기존 `FormSubmitState`, 가입 프로필은 기존 `ProfileSetupSubmitStatus`를 사용하며, 같은 의미의 별도 잠금 flag나 공용 요청 프레임워크를 추가하지 않습니다.

`submit()`은 요청 중 재호출을 먼저 차단하고 첫 `await` 전에 사용할 입력을 확정합니다. 실패는 최신 초안을 남겨 재시도할 수 있게 하며, 성공은 최초 제출 호출에만 결과를 반환합니다. 이 규칙은 같은 Controller의 동시 요청 보호이며, 서로 다른 화면·기기나 서버 재처리의 멱등성을 보장하지 않습니다. 자세한 동작·검증은 [폼 가이드](form-validation-error-guide.md#제출-버튼-상태)와 [#250 이력](archive/work-history/form-submit-lock-250.md)을 따릅니다.

장소 카드에서 물주기를 기록하는 동안에는 Controller가 `ref.keepAlive()`로 요청을 유지합니다. 화면 이탈과 다른 카드의 동작은 계속 허용합니다. 같은 장소·식물의 수정 폼은 물주기가 끝난 뒤 편집 정보를 읽습니다. 물주기 성공으로 편집 정보가 갱신될 때 이미 열린 초안이나 제출 상태가 초기화되는 상황을 방지합니다([#405 검증](archive/work-history/submission-exit-405.md)).

### 폼에 필요한 원격 목록

식물 등록은 `userPlaceSummariesProvider` → `plantRegistrationPlaceProvider` → `PlantFormController`로 장소 목록을 전달합니다. API 모드의 loading/error/empty를 fixture 목록으로 대체하지 않으며, 현재 목록의 실제 선택값이 있을 때만 제출합니다. 선택·제출 직전에도 Provider를 읽어 재빌드 전 콜백의 오래된 상태 사용을 막습니다.

재조회 중에는 이전 장소와 선택값을 비우되 이름·날짜 초안과 진행 중 제출 상태를 유지합니다. 새 목록이 오면 유효한 선택값 또는 첫 실제 장소를 사용합니다. 계정 전환은 기존 데이터 세션 의존성에 따라 폼을 초기화합니다.

오류 재시도는 캐시된 실패를 다시 읽는 파생 Provider만 무효화하지 않고 실제 fetch를 소유한 `userPlaceSummariesProvider`를 갱신합니다. 등록 장소 Provider도 자동 재시도를 끄고 사용자 액션으로 복구합니다. [#251 검증·제한](archive/work-history/remote-plant-places-251.md)을 참고합니다.

### 수정 폼의 원격 정보 경계

수정 폼 진입 Provider는 API 비사용 fixture 선택과 원본 원격 `AsyncValue`의 순수 변환만 담당합니다. 원본 `.future`를 기다려 같은 loading/error를 다시 포장하는 중간 `FutureProvider`를 만들지 않습니다. Plant는 `remotePlantEditInfoProvider`, Place는 `placeSummaryProvider`가 실제 fetch·오류·재시도의 단일 원본이며, 폼 진입점은 `whenData`와 `unwrapPrevious()`로 nullable 정보와 계정 전환 표시 경계를 유지합니다.

재시도는 실제 fetch를 소유한 원본 Provider만 무효화합니다. unit test도 폼 변환을 검증할 때는 해당 원본 family instance를 override하고, repository 위임은 원본 Provider 테스트에서 별도로 확인합니다. API 비사용 fixture, loading/error/notFound, 세션 격리와 제출 잠금은 이 단순화로 바꾸지 않습니다([#256 이력](archive/work-history/form-edit-provider-flow-256.md)).

### 주소 선택처럼 비동기로 돌아오는 UI 결과

Place Form의 `applyAddressSelection`은 화면이 제공한 `Future<AddressSearchResult?>`를 기다리기 전에 Ref·세션을 캡처합니다. 취소·빈 주소·API 모드 fixture와 오래된 Ref·세션의 결과는 상태를 바꾸지 않습니다. 유효한 선택은 기존 `updateAddress`를 사용해 오류를 초기화하되 진행 중 제출 잠금은 유지합니다.

화면은 route 열기와 `context.mounted` 검사만 담당하고, Controller에는 `BuildContext`나 Widget을 전달하지 않습니다. Provider가 다른 구독자 때문에 살아 있어도 호출 화면이 폐기되면 화면에서 결과를 `null`로 바꿉니다. 실제 검색 adapter·네트워크 상태 모델은 서비스 결정 이후 별도이며 현재 API 검색은 unavailable입니다([#253 이력](archive/work-history/place-address-result-253.md)).

### 수정 성공 후 관련 조회 갱신

원격 저장 결과는 시작 시점의 세션과 Ref가 유효할 때만 반영합니다. 장소는 장소 목록과 해당 상세, 식물은 식물 목록·해당 식물과 소속 장소 상세를 갱신합니다. 다른 항목의 편집 초안은 유지합니다.

- 제출 화면을 그대로 닫는 경우 편집용 원본은 다음 진입에서 가져옵니다. 같은 경로가 새 페이지로 열렸거나 제출 화면이 교체되면 열린 편집 정보도 다시 읽어 저장 전 사진 키를 재사용하지 않습니다.
- 저장 중 다시 연 폼에서 새로 입력한 이름·주소·물 준 날짜·등록 장소만 같은 세션의 다음 원본에 반영합니다. 이전 화면에서 제출한 사진이나 주소는 다음 등록으로 넘기지 않습니다. 읽기에 실패해도 같은 세션에서 재시도할 수 있습니다.
- 화면과 데이터의 수명이 다를 수 있습니다. 장소·식물 폼은 전송 중인 요청의 결과를 반영하는 동안에만 `keepAlive()`를 유지하고 `finally`에서 해제합니다. 식물 등록 전 장소 확인 단계에서 폼이 폐기되면 새 등록 요청을 시작하지 않습니다.
- 식물 수정 폼은 첫 진입 때 이전 화면의 조회가 아직 끝나지 않았어도 원본을 무효화합니다. 같은 식물의 물주기 대기보다 먼저 처리해 실패 시에도 최신 사진 키와 날짜를 읽습니다.
- 프로필 초안은 화면별로 보관합니다. 같은 로그인에서 성공한 저장 중 제출 순서가 가장 최근인 응답만 공유 프로필에 반영합니다. 다시 열린 폼의 이름·사진을 보존하고 변경 여부의 기준을 갱신합니다.
- 탈퇴 화면이 가려지거나 교체되면 다음 삭제를 시작하지 않습니다. 이미 보낸 요청의 결과와 계정 확인에서 받은 404 U101은 해당 세션에만 반영합니다. 불확실한 회원 삭제의 재확인 여부는 설정을 닫아도 로그인 동안 유지합니다. 장소 정리 완료 여부는 같은 탈퇴 화면의 재시도에만 사용합니다.

[식물 수정 검증](archive/work-history/plant-edit-place-code-252.md)과 [화면 전환 및 세션 회귀 검증](work-history/frontend-quality-426.md)을 참고합니다.

### 앱 복귀와 목록 보기 조건 #412

- 장소와 식물 상세는 `localDayProvider`로 현지 날짜를 공유합니다. 구독 중에는 다음 자정에, 앱이 다시 보일 때는 즉시 날짜를 확인합니다. 마지막 구독이 끊기면 타이머를 취소합니다.
- `VisibleResumeListener`는 배경에서 현재 화면으로 돌아온 시점만 알립니다. 홈은 초대 목록, 장소 상세는 해당 장소 조회를 갱신합니다. 이미 진행 중인 조회는 그대로 두고 연습 모드와 종료된 세션에서는 요청하지 않습니다.
- 장소를 다시 읽을 때 기존 식물의 상세와 수정 정보도 무효화합니다. 다른 구성원이 바꾼 사진과 날짜를 다음 수정 시 다시 읽습니다. 이미 열린 편집 폼은 자동 갱신 대상으로 삼지 않습니다.
- 홈 애칭 검색은 `homePlantQueryProvider`, 장소 정렬·필터는 `placePlantOptionsProvider(placeId)`, 메모 보기는 `memoViewProvider(plantId)`에 둡니다. 사용자가 바뀌면 조건을 초기화합니다.
- 홈 검색어가 `null`이면 제목, 빈 문자열이면 검색 입력창과 전체 목록을 표시합니다. 취소 시 제목으로 돌아갑니다. 목록 재조회 중에는 입력을 유지합니다.
- 장소 하단 시트의 `placePlantDraftProvider(placeId)`는 현재 조건에서 시작합니다. 적용을 누르면 같은 세션에서만 목록 조건을 교체하고, 닫으면 임시 선택을 버립니다.
- 장소 전체의 물주기 집계는 필터 적용 전에 계산합니다. 성장 기록은 현재 식물의 `memoFeedProvider`를 공유하며 보기 전환만으로 API를 추가 호출하지 않습니다.

## 인증 상태 기준

인증 기능은 `authSessionControllerProvider`와 보안 토큰 저장소를 분리합니다.

```text
lib/features/login/
  data/
    datasources/
      auth_remote_data_source.dart
    gateways/
      social_auth_credential_gateway.dart
    repositories/
  presentation/
    providers/
      auth_session_controller.dart
      auth_session_state.dart
```

- 토큰 저장은 `core/network/auth_token_store.dart`의 `AuthTokenStore`와 `flutter_secure_storage` 구현으로 관리합니다.
- access token과 refresh token의 읽기는 token store, 인증 결과의 쓰기·삭제 순서는 `AuthTokenWriter`로 캡슐화합니다.
- 라우터는 인증 Provider의 결과만 보고 redirect하며, storage에 직접 접근하지 않습니다.
- 로그아웃 또는 token clear 요청 시 사용자 데이터 세션과 인증 상태를 먼저 닫고 저장소 삭제를 기다립니다. 느린 삭제 완료가 새 인증 상태를 덮지 않습니다.

### Auth state Provider 설계

인증 상태는 token 문자열 자체보다 앱이 판단해야 하는 route 상태를 중심으로 표현합니다.

| 상태 | 의미 | 라우터 처리 |
| --- | --- | --- |
| `checking` | 앱 시작 시 secure storage 또는 세션 복원 확인 중 | 현재 location 유지 |
| `unauthenticated` | 유효한 로그인 세션이 없음 | 인증 필요 route를 `/login`으로 redirect |
| `signupRequired` | 로그인은 성공했지만 신규 유저 프로필 설정이 필요함 | `profileSetup`, `terms` 외 route를 `/profile/setup`으로 redirect |
| `authenticated` | 홈과 도메인 화면에 접근 가능한 세션 | 공개/회원가입 route 진입 시 `/` 또는 보존된 target으로 redirect |

Provider 책임은 아래처럼 나눕니다.

| 대상 | 책임 |
| --- | --- |
| `AuthTokenStore` | access token, refresh token의 저장/읽기/삭제만 담당합니다. UI나 라우터 상태를 알지 않습니다. |
| `AuthTokenWriter` | 같은 ProviderScope의 인증 시도와 token 저장·삭제를 순서대로 처리합니다. 새 인증 시도·세션 전환 후 이전 저장을 차단합니다. |
| `AuthInterceptor` | 활성 데이터 세션의 요청에만 token을 첨부합니다. token 읽기 전후와 응답 시 세션을 검사하고, 확인된 인증 만료를 composition root의 handler에 한 번 알립니다. redirect는 직접 수행하지 않습니다. |
| `userDataSessionProvider` | token·개인정보 없이 데이터 수명의 세대와 활성 여부를 노출합니다. |
| `authSessionControllerProvider` | token 복원·인증 결과·로그아웃·확인된 인증 만료로 route 상태와 데이터 세션을 전환합니다. 만료 상태는 로그인 안내 이유를 보존합니다. |
| `SocialAuthCredentialGateway` | #285에서 Kakao access token, Google ID token, iPhone 앱의 Apple identity token을 로그인 Controller에 전달합니다. credential 미설정은 API 호출 전에 설정 안내로 종료합니다. |
| 로그인/회원가입 Controller | repository 호출과 유효한 결과의 인증 전환을 담당합니다. 실제 token 저장은 repository가 `AuthTokenWriter`를 통해 수행합니다. |
| 로그아웃 Controller | 사용자 데이터 세션을 즉시 닫고 `AsyncLoading`에서 로컬 token과 소셜 SDK 세션을 정리합니다. 같은 세션이면 정리 후 `unauthenticated`로 전환합니다. 서버 로그아웃 API 연동은 현재 우선순위에서 제외합니다. |

온보딩은 인증과 수명이 다르므로 같은 상태나 secure storage에 넣지 않습니다.

| 대상 | 책임 |
| --- | --- |
| `OnboardingLocalStore` | `SharedPreferencesAsync`로 온보딩 완료 bool만 읽고 씁니다. |
| `onboardingControllerProvider` | 초기 로컬 값 확인, 완료 저장의 loading/error와 재시도를 관리합니다. |
| `appRouterProvider` | 온보딩 Provider가 완료된 뒤 인증 Provider 결과로 다음 route를 결정합니다. |

온보딩 저장 실패는 인증 상태를 변경하지 않고 현재 화면에 머뭅니다. 화면은 Controller의
loading 동안 중복 탭을 막고, 실패 안내 뒤 같은 Controller로 저장을 재시도합니다.

`authSessionControllerProvider`와 `socialAuthCredentialGatewayProvider`는 테스트에서 override할 수 있으며, router test는 `unauthenticated`, `signupRequired`, `authenticated` 상태별 redirect를 직접 검증합니다.

### 앱 시작 token 복원 정책

API 모드는 [인증 라우팅 기준](routing-guide.md#인증-라우팅-기준)에 따라 처리합니다. 읽기·갱신·저장 중 로그인 또는 로그아웃으로 세션이 바뀌면 이전 결과를 버립니다.

| access token | refresh token | 앱 시작 동작 |
| --- | --- | --- |
| 있음 | 있음 | 인증과 사용자 데이터 세션 복원 |
| 있음 | 없음 | 불완전한 token 정리 후 로그인 |
| 없음 | 있음 | bearer 없이 `POST /auth/refresh` 호출 후 저장이 끝나면 인증 |
| 없음 | 없음 | 로그인 |

갱신에는 새 access token이 필요합니다. 새 refresh token이 생략되거나 null이면 기존 refresh token을 사용합니다. 읽기나 갱신에 실패하면 해당 시도의 token을 정리하고 로그인으로 이동합니다.

활성 세션의 인증 요청에서 HTTP 401과 `A003`, `A004`, `A009` 중 하나가 확인되면 세션 종료를 한 번 알립니다. 원요청을 재전송하지 않습니다. Android 복원 표식 쓰기가 실패해도 보안 저장소의 로그아웃 표식과 구형 키 정리를 시도합니다. 복원이나 만료 처리 중 정리에 실패하면 같은 종료 세션에 `tokenCleanupFailed`를 표시합니다. 명시적 로그아웃의 정리 실패는 `logoutCleanupFailed`, 가입 취소의 정리 실패는 `signupCleanupFailed`로 구분합니다. 모든 저장소가 실패하면 앱 재시작 후 상태까지 보장할 수 없습니다.

### 사용자 데이터 세션 격리

인증 상태의 `authenticated` 값만 구독하면 A에서 B로 바뀌어도 같은 상태로 보일 수 있습니다. #249는 로그인·회원가입 성공, 복원과 로그아웃·탈퇴에 새 `UserDataSession`을 부여합니다. `signupRequired`도 이전 데이터 세션을 닫습니다. 계정 ID나 token을 캐시 key에 넣지 않습니다.

폼의 `SessionCallbacks`는 화면을 구성할 때의 세션과 현재 세션이 같을 때만 입력과 동작을 전달합니다. 팝업·사진 선택·동의 결과를 받은 뒤에도 해당 세션과 화면 수명을 확인합니다.

- 사용자별 원격 조회의 build는 `requireUserDataSession(ref)`로 활성 세션을 확인하고 구독합니다. 비활성 상태에서는 repository를 호출하지 않습니다.
- API 모드의 폼·선택·알림 설정과 로컬 추가 상태도 세션을 구독해 초기화합니다. API 비사용 fixture 모드는 기존 상태 수명을 유지합니다.
- 원격 `FutureProvider`는 재로딩 중 이전 `AsyncValue` 값을 보존할 수 있습니다. 화면이나 화면용 Provider는 `unwrapPrevious()`로 loading/error 중 이전 사용자 데이터가 보이지 않도록 합니다. 원격 Provider의 `.value`를 바로 UI에 사용하지 않습니다.
- 변경 요청은 시작 시점의 `Ref`와 세션을 캡처하고 await 이후 성공·실패·캐시 갱신·이동 결과 반환 전에 검사합니다. Notifier가 재사용될 수 있으므로 완료 시점의 `ref.mounted`만 확인하는 것으로 대체하지 않습니다.

```dart
final requestRef = ref;
final session = ref.read(userDataSessionProvider);
if (!session.isActive) return;

await repository.update(request);
if (!isCurrentUserDataSession(requestRef, session)) return;

// 현재 세션에서만 상태 반영·캐시 갱신·이동 결과 반환
```

조회 의존성은 User 정보·검색, Place 목록·상세·요약·멤버, Plant 목록·상세·수정 정보, Friend 수신 요청에 적용됩니다. 수정 폼과 식물 등록 장소처럼 이를 변환하는 Provider도 같은 의존성을 이어받습니다.

`dioProvider`는 세션별 client를 생성하고 이전 client를 닫습니다. `AuthTokenWriter`는 반대로 세션마다 재생성하지 않아 진행 중 저장 뒤에 삭제 또는 새 계정 저장이 이어지도록 합니다. 새 로그인과 회원가입 요청은 저장 전에 인증 시도 번호도 확인합니다.

이 처리는 클라이언트 격리이며 서버에 이미 도착한 쓰기의 rollback을 보장하지 않습니다. OS 보안 저장소 삭제가 실패하면 현재 앱은 비인증을 유지하지만 재시작 시 남은 token 복원 가능성이 있습니다. [#249 검증·제한](archive/work-history/session-cache-isolation-249.md)을 참고합니다.

## Provider 네이밍

| 대상 | 예시 |
| --- | --- |
| 목록 조회 | `placeListProvider` |
| 상세 조회 | `plantDetailProvider` |
| 생성 controller | `placeCreateControllerProvider` |
| 수정 controller | `memoEditControllerProvider` |
| 전역 인증 | `authSessionControllerProvider` |

Provider 이름은 feature와 역할을 함께 드러냅니다.

## 금지 패턴

- 화면마다 서로 다른 상태관리 패턴을 도입하지 않습니다.
- 단순 화면 state를 모두 전역 Provider로 올리지 않습니다.
- route page의 `setState`로 검색, 선택, 폼, 제출 상태를 관리하지 않습니다.
- field별 Provider를 과도하게 만들어 한 화면의 상태를 흩뜨리지 않습니다.
- `TextEditingController`, `FocusNode`, `BuildContext`를 Provider state에 저장하지 않습니다.
- Provider 내부에서 UI 위젯이나 `BuildContext`에 의존하지 않습니다.
- API 에러 문자열을 화면에서 switch하지 않습니다.
- `ref.watch`를 과하게 넓은 위젯에서 호출해 불필요한 rebuild를 만들지 않습니다.

## 체크리스트

- [ ] Provider 위치가 feature 책임에 맞는가?
- [ ] route page가 `ConsumerWidget`이며 화면 동작 mutable state를 소유하지 않는가?
- [ ] StatefulWidget이 남아 있다면 Flutter 생명주기 객체 소유 이유가 분명한가?
- [ ] 관련 화면 상태가 이름 있는 불변 State로 묶였는가?
- [ ] route 범위 상태에 `autoDispose`/`family`가 적절히 적용됐는가?
- [ ] loading/success/empty/error가 화면에 반영되는가?
- [ ] API 호출과 파싱이 화면 밖에 있는가?
- [ ] 재시도 또는 새로고침 경로가 있는가?
- [ ] 버튼 중복 탭 방지 상태가 있는가?
- [ ] Provider 이름이 도메인과 역할을 설명하는가?
- [ ] 테스트에서 Provider override가 가능한 구조인가?
- [ ] 사용자별 조회·초안·변경 결과가 데이터 세션을 따르고 이전 계정의 값이 로딩 중 표시되지 않는가?
- [ ] 같은 ProviderScope의 계정 전환과 지연 응답·저장 순서를 검증했는가?

## 결정 필요

- API 공통 에러 타입과 사용자 메시지 매핑 기준이 필요합니다.
- Riverpod code generation 사용 여부는 아직 정해지지 않았습니다.

### 폼 사진 초안 #295

각 기존 Form State에 `SelectedImage? selectedImage`와 `isPickingImage`를 보관한다. SDK 선택은 `ImageSelectionGateway`, 제출과 세션 검증은 기존 Controller가 담당한다. 선택 중에는 제출을, 제출 중에는 사진 변경을 막는다. 취소/실패는 기존 초안을 보존하고 새 제출마다 multipart를 다시 만든다. 폼 재생성·세션 변경·dispose 이후 결과는 폐기한다. UI는 `CommonFormImageField`에 미리보기와 callback을 전달한다. [수명·검증·실기기 제한](work-history/form-image-selection-295.md)을 참고한다.
