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
| `501280a` | 범위와 완료 조건, 단계별 검증 계획 | `git diff --check` 통과 |
| `f6ca294` | 가입 동의 체크 표시와 약관 진입·비활성 검증 | 체크·프로필·가입 경로·소셜 로그인 테스트 48개 통과 |
| `b01cac2` | 메뉴 화살표와 선택 상태, 본문 스크롤 초기화 및 취소 처리 | 메모 목록·성장 기록·공용 화면 테스트 17개 통과 |

## 확인 결과

약관 확인과 취소·해제, 제출 중 입력, 메뉴 선택·취소·빠른 재진입, 스크롤 보존과 초기화, 세션 변경을 확인했습니다. 320×640 화면의 확대 글자와 모션 축소를 검사했고, 보기 변경 전후 원격 목록 조회가 한 번임을 검증했습니다.

체크 표시는 #437과 같은 공용 위젯과 테스트를 사용합니다. CommonScaffold의 선택 사항인 bodyKey로 메뉴를 유지하고 스크롤을 초기화하는 범위만 분리했습니다.

- `fvm dart format --output=none --set-exit-if-changed .`에서 431개 파일 변경 없음
- `fvm flutter analyze`와 `git diff --check` 통과
- `fvm flutter test`에서 1,415개 통과. macOS에서 Linux 전용 온보딩 골든 1개 제외
- 위젯 테스트로 동작과 배치를 확인했습니다. 실기기 시각 검수는 포함하지 않았습니다.
