# 가입 약관 체크와 메모 메뉴 전환

[모션 개선 #429](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/429)의 [8단계 #439](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/439)입니다. 기준은 `develop`의 `59dcc06`입니다.

## 구현과 검증 계획

1. 약관의 체크만 사용자 입력에 맞춰 전환합니다. 동의·약관 보기·제출 중 입력과 접근성 상태를 확인합니다.
2. 메뉴의 실제 열림 여부와 제목 옆 화살표를 연결하고 취소·복귀·선택에 맞춰 되돌립니다.
3. 메뉴 재진입, 바깥 탭과 뒤로가기, 스크롤 초기화와 조회 횟수, 확대 글자와 터치 영역을 확인합니다.

모션 축소 시 최종 상태를 바로 표시합니다. 전환이 요청·응답이나 화면 이동을 지연시키지 않는지 위젯 테스트로 확인합니다. 각 구현에 회귀 테스트를 포함하고 FVM 포맷·분석·전체 테스트 후 기기 검증 범위를 기록합니다.

참고한 Transitions.dev 예시는 [Checkbox check](https://transitions.dev/detail.html?t=checkbox-check) · [Icon swap](https://transitions.dev/detail.html?t=icon-swap)입니다.

## 작업 이력

| 커밋 | 변경 범위 | 검증 |
| --- | --- | --- |
