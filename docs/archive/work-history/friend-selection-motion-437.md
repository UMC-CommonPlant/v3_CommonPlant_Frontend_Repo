# 친구 선택과 프로필 목록 전환

[모션 개선 #429](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/429)의 [6단계 #437](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/437)입니다. 기준은 `develop`의 `59dcc06`입니다.

## 구현과 검증 계획

1. 사용자 ID를 기준으로 새로 선택한 후보의 체크를 표시하고 선택 여부와 이름을 안내합니다.
2. 선택한 프로필과 여백을 함께 열고 닫습니다. 첫 선택·마지막 해제 시 높이와 중간 해제 시 순서, 검색 상태를 유지합니다.
3. 동명인·긴 이름·사진 오류, 검색·포커스와 가로 스크롤, 연속 탭·해제, 전송 대상과 세션 초기화를 확인합니다.

모션 축소 시 최종 상태를 바로 표시합니다. 전환이 요청·응답이나 화면 이동을 지연시키지 않는지 위젯 테스트로 확인합니다. 각 구현에 회귀 테스트를 포함하고 FVM 포맷·분석·전체 테스트 후 기기 검증 범위를 기록합니다.

참고한 Transitions.dev 예시는 [Chip add and remove](https://transitions.dev/detail.html?t=chip-add-and-remove) · [Checkbox check](https://transitions.dev/detail.html?t=checkbox-check)입니다.

## 작업 이력

| 커밋 | 변경 범위 | 검증 |
| --- | --- | --- |
| `4240554` | 범위와 완료 조건, 단계별 검증 계획 | `git diff --check` 통과 |
| `38fb016` | 친구별 선택 표시와 제출 대상 보호 | 체크·친구 위젯·계약 테스트 59개 통과 |
| `b882ddc` | 프로필과 여백 전환, 해제 버튼의 터치 영역 보완 | 친구 관련 테스트 63개 통과 |

## 확인 결과

동명이인, 첫 선택과 중간·마지막 해제, 검색어 변경과 포커스, 35ms 간격의 해제와 재선택, 제출 대상과 중복 방지, 계정 전환, 모션 축소를 확인했습니다. 320×640 화면과 200% 글자, 긴 이름과 사진 오류가 겹쳐도 가로로 스크롤한 뒤 해제할 수 있습니다.

프로필 한 명과 양옆의 여백을 같은 항목으로 묶어 빠른 조작 중에도 순서가 일치하도록 했습니다. 친구 관리 화면은 기존 목록 표시를 유지하며 해제 버튼의 터치 영역 보완만 공유합니다.

- `fvm dart format --output=none --set-exit-if-changed .`에서 431개 파일 변경 없음
- `fvm flutter analyze`와 `git diff --check` 통과
- `fvm flutter test`에서 1,413개 통과. macOS에서 Linux 전용 온보딩 골든 1개 제외
- 위젯 테스트로 동작과 배치를 확인했습니다. 실기기 시각 검수는 포함하지 않았습니다.
