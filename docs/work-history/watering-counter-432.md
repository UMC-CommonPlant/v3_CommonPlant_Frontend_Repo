# 오늘 물줌 숫자 전환

[모션 개선 #429](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/429)의 [2단계 #432](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/432)입니다. 기준은 `develop`의 `59dcc06`입니다.

## 구현과 검증 계획

1. 같은 장소·세션·현지 날짜의 확정된 분자만 이전 값과 비교하고 바뀐 자리를 교차 페이드합니다.
2. 원격 재조회로 카드가 잠시 사라져도 같은 화면의 집계만 연결합니다. 필터 결과 수와 전체 집계는 분리합니다.
3. 로컬·모의 원격 저장과 실패, 재조회, 9 → 10, 연속 변경, 자정·장소·계정 전환과 최종 접근성 문장을 확인합니다.

모션 축소 시 최종 상태를 바로 표시합니다. 전환이 요청·응답이나 화면 이동을 지연시키지 않는지 위젯 테스트로 확인합니다. 각 구현에 회귀 테스트를 포함하고 FVM 포맷·분석·전체 테스트 후 기기 검증 범위를 기록합니다.

참고한 Transitions.dev 예시는 [Number subtle change](https://transitions.dev/detail.html?t=number-subtle-change)입니다.

## 작업 이력

| 커밋 | 변경 범위 | 검증 |
| --- | --- | --- |
