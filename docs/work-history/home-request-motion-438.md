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
