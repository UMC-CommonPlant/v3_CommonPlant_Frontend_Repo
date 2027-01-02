# 식물 목록과 상세 사진 연결

[모션 개선 #429](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/429)의 [3단계 #433](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/433)입니다. 기준은 `develop`의 `59dcc06`입니다.

## 구현과 검증 계획

1. 홈과 장소 카드에서 표시가 확인된 사진만 상세 첫 프레임에 전달합니다. 같은 식물의 여러 진입점은 구분합니다.
2. 상세 사진과 목록 사진의 Hero를 연결합니다. 원본 부재, 실패, 계정 전환, 직접 진입에는 기본 이동을 유지합니다.
3. 두 경로의 진입과 복귀, 지연·실패, 빠른 뒤로가기, 확대·재시도, 스크롤과 추가 요청 여부를 확인합니다.

모션 축소 시 최종 상태를 바로 표시합니다. 전환이 요청·응답이나 화면 이동을 지연시키지 않는지 위젯 테스트로 확인합니다. 각 구현에 회귀 테스트를 포함하고 FVM 포맷·분석·전체 테스트 후 기기 검증 범위를 기록합니다.

참고한 Transitions.dev 예시는 [Card resize](https://transitions.dev/detail.html?t=card-resize)입니다.

## 작업 이력

| 커밋 | 변경 범위 | 검증 |
| --- | --- | --- |
