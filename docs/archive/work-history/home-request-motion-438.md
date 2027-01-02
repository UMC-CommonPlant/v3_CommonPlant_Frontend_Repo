# 홈 친구 요청 건수 전환

[모션 개선 #429](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/429)의 [7단계 #438](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/438)입니다. 기준은 `develop`의 `59dcc06`입니다.

## 구현과 검증 계획

1. 같은 계정에서 확인한 요청 수만 비교합니다. 0건에서 양수로 바뀔 때 버튼을 표시하고 이후에는 바뀐 숫자만 교체합니다.
2. 처리와 앱 복귀 후 기존 공급자의 응답을 따릅니다. 로딩·오류·재시도와 장소 추가 동작을 유지합니다.
3. 최초 조회, 0 → 1 → 2, 10 → 9와 마지막 요청 처리, 같은 값 재조회, 실패 복구, 계정 전환과 작은 화면을 확인합니다.

모션 축소 시 최종 상태를 바로 표시합니다. 전환이 요청·응답이나 화면 이동을 지연시키지 않는지 위젯 테스트로 확인합니다. 각 구현에 회귀 테스트를 포함하고 FVM 포맷·분석·전체 테스트 후 기기 검증 범위를 기록합니다.

참고한 Transitions.dev 예시는 [Notification badge](https://transitions.dev/detail.html?t=notification-badge) · [Number subtle change](https://transitions.dev/detail.html?t=number-subtle-change)입니다.

## 작업 이력

| 커밋 | 변경 범위 | 검증 |
| --- | --- | --- |
| `c9661d0` | 범위와 완료 조건, 단계별 검증 계획 | `git diff --check` 통과 |
| `8f44023` | 신규 요청 등장과 자릿수 교체, 접근성 안내 | 홈·초대·공용 버튼과 숫자 테스트 46개 통과 |
| `4e01b84` | 앱 복귀, 처리 실패와 재시도, 계정·화면 크기별 회귀 검증 | 홈·초대·공용 버튼과 숫자 테스트 51개 통과 |

## 확인 결과

0 → 1 → 2, 10 → 9, 1 → 0과 최초 조회·재빌드, 앱 복귀와 재시도, 마지막 요청 수락·삭제 실패 이후의 성공, 계정 변경을 확인했습니다. 320×640 화면에서 200% 글자로 두 버튼의 위치와 경로를 각각 검증했습니다.

기존 placeInvitationRequestCountProvider의 확정 값만 비교합니다. #432와 같은 CommonCountText 및 테스트를 포함해 두 PR을 독립적으로 검토할 수 있습니다.

- `fvm dart format --output=none --set-exit-if-changed .`에서 431개 파일 변경 없음
- `fvm flutter analyze`와 `git diff --check` 통과
- `fvm flutter test`에서 1,417개 통과. macOS에서 Linux 전용 온보딩 골든 1개 제외
- 위젯 테스트로 동작과 배치를 확인했습니다. 실기기 시각 검수는 포함하지 않았습니다.
