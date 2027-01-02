# 장소 친구 요청 처리 상태 전환

[모션 개선 #429](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/429)의 [4단계 #434](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/434)입니다. 기준은 `develop`의 `59dcc06`입니다.

## 구현과 검증 계획

1. 요청별 버튼 영역 안에서 처리 중 상태와 수락·삭제 결과를 구분합니다. 대기를 강제하지 않습니다.
2. 동일 요청의 추가 입력을 막고 다른 행, 실패 복구와 기존 목록 재조회를 유지합니다.
3. 동시 요청·재탭, 지연·즉시 처리, 오류·이미 처리된 요청, 계정 전환, 작은 폭과 확대 글자에서 배치와 안내를 확인합니다.

모션 축소 시 최종 상태를 바로 표시합니다. 전환이 요청·응답이나 화면 이동을 지연시키지 않는지 위젯 테스트로 확인합니다. 각 구현에 회귀 테스트를 포함하고 FVM 포맷·분석·전체 테스트 후 기기 검증 범위를 기록합니다.

참고한 Transitions.dev 예시는 [Button loading](https://transitions.dev/detail.html?t=button-loading)입니다.

## 작업 이력

| 커밋 | 변경 범위 | 검증 |
| --- | --- | --- |
