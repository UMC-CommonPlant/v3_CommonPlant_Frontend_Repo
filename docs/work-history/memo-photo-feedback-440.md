# 메모 사진 변경 안내와 원본 복구

[모션 개선 #429](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/429)의 [9단계 #440](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/440)입니다. 기준은 `develop`의 `59dcc06`입니다.

## 구현과 검증 계획

1. 기존 메모 초안에서 유지·교체·삭제 상태를 읽고 달라진 안내 문구만 교차 페이드합니다.
2. 원본 복구 버튼의 높이와 여백을 함께 전환합니다. 퇴장 중 입력을 막고 본문 포커스·커서와 저장 시점을 유지합니다.
3. 사진 선택 취소·실패, 변경과 복구, 원본 키 누락, 실패 후 재시도, 저장 횟수와 320×640 확대 글자·키보드 배치를 확인합니다.

모션 축소 시 최종 상태를 바로 표시합니다. 전환이 요청·응답이나 화면 이동을 지연시키지 않는지 위젯 테스트로 확인합니다. 각 구현에 회귀 테스트를 포함하고 FVM 포맷·분석·전체 테스트 후 기기 검증 범위를 기록합니다.

참고한 Transitions.dev 예시는 [Text states swap](https://transitions.dev/detail.html?t=text-states-swap) · [Accordion](https://transitions.dev/detail.html?t=accordion)입니다.

## 작업 이력

| 커밋 | 변경 범위 | 검증 |
| --- | --- | --- |
