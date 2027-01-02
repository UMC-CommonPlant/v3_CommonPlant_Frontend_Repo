# 홈 장소·식물 목록 스켈레톤

[모션 개선 #429](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/429)의 [1B단계 #431](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/431)입니다. 기준은 `develop`의 `59dcc06`입니다.

## 구현과 검증 계획

1. HomeBody의 최초 대기 화면을 카드 크기와 간격에 맞추고, 목록마다 로딩 문구를 한 번만 제공합니다.
2. 실제 카드가 도착한 영역만 교차 페이드합니다. 빈 목록·검색 결과 없음·오류·재시도와 가로 스크롤을 유지합니다.
3. 응답 순서 두 가지와 실패 복구를 제어합니다. 320·375·430 폭과 확대 글자에서 크기, 입력, 지연 생성을 확인합니다.

모션 축소 시 최종 상태를 바로 표시합니다. 전환이 요청·응답이나 화면 이동을 지연시키지 않는지 위젯 테스트로 확인합니다. 각 구현에 회귀 테스트를 포함하고 FVM 포맷·분석·전체 테스트 후 기기 검증 범위를 기록합니다.

참고한 Transitions.dev 예시는 [Skeleton loader and reveal](https://transitions.dev/detail.html?t=skeleton-loader-and-reveal)입니다.

## 작업 이력

| 커밋 | 변경 범위 | 검증 |
| --- | --- | --- |
| `d4350eb` | 범위와 완료 조건, 단계별 검증 계획 | `git diff --check` 통과 |
| `0629a39` | 두 목록의 첫 대기 표시와 카드 전환, 제목 영역의 공간 확보 | 홈 테스트 36개 통과 |

## 확인 결과

320×640(글자 200%), 375×812, 430×932에서 두 목록의 응답 순서를 바꾸어 첫 카드의 위치·크기, 간격과 전환 중 입력·접근성을 확인했습니다. 빈 목록·오류·재시도·검색·스크롤 및 긴 목록의 지연 생성 테스트도 통과했습니다.

320×640에서 글자를 200%로 키웠을 때 응답 후 버튼이 다음 줄로 내려가며 카드가 40px 이동했습니다. 대기 중에도 같은 영역을 확보한 뒤 전환 전후의 카드 좌표가 일치하는지 검사합니다.

- `fvm dart format --output=none --set-exit-if-changed .`에서 430개 파일 변경 없음
- `fvm flutter analyze`와 `git diff --check` 통과
- `fvm flutter test`에서 1,410개 통과. macOS에서 Linux 전용 온보딩 골든 1개 제외
- 위젯 테스트로 동작과 배치를 확인했습니다. 실기기 시각 검수는 포함하지 않았습니다.
