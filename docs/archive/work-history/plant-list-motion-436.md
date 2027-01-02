# 식물 정렬·필터 목록 전환

[모션 개선 #429](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/429)의 [5단계 #436](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/436)입니다. 기준은 `develop`의 `59dcc06`입니다.

## 구현과 검증 계획

1. 시트에서 임시 조건으로 예상 결과 수를 계산합니다. 적용할 때만 같은 계정의 목록과 선택 조건이 바뀝니다.
2. 식물 ID에 따라 남은 카드를 이동하고 출입하는 행과 조건은 여백을 포함해 접고 펼칩니다. 저장 성공 후 연속 탭이 다음 식물에 전달되지 않게 합니다.
3. 네 가지 정렬, 취소·초기화·개별 해제, 0건·빈 장소, 실패와 재조회, 연속 탭, 작은 폭과 확대 글자를 확인합니다.

모션 축소 시 최종 상태를 바로 표시합니다. 전환이 요청·응답이나 화면 이동을 지연시키지 않는지 위젯 테스트로 확인합니다. 각 구현에 회귀 테스트를 포함하고 FVM 포맷·분석·전체 테스트 후 기기 검증 범위를 기록합니다.

참고한 Transitions.dev 예시는 [Table sort reorder](https://transitions.dev/detail.html?t=table-sort-reorder) · [List row enter and exit](https://transitions.dev/detail.html?t=list-row-enter-and-exit) · [Chip add and remove](https://transitions.dev/detail.html?t=chip-add-and-remove) · [커뮤니티 필터 예시](https://transitions.dev/studio.html?id=c5e2RsHyTnv)입니다.

## 작업 이력

| 커밋 | 변경 범위 | 검증 |
| --- | --- | --- |
| `4fa5e45` | 범위와 완료 조건, 단계별 검증 계획 | `git diff --check` 통과 |
| `7197ca4` | 시트 임시 조건의 예상 건수 표시와 세션 교체 처리 | 옵션·물주기 테스트 13개 통과 |
| `3db821c` | 카드 위치와 높이, 조건 표시와 여백 전환 및 재탭 방어 | 장소·물주기·옵션 회귀 테스트 53개 통과 |

## 확인 결과

네 가지 정렬, 전환 중 정렬 왕복과 필터 해제, 적용·취소·초기화, 0건·빈 장소를 확인했습니다. 지연된 저장 실패·재시도와 원격 재조회, 마지막 카드 제거 중 재탭, 모션 축소, 320×640의 200% 글자에서 조건과 버튼 배치도 검사했습니다.

서버 재조회 중에는 경로 안에 ID 순서만 보존합니다. 복귀한 목록은 새 응답의 카드만 그립니다. 모션 축소에서도 남아 있는 카드의 상태와 입력 위치가 유지되는지 테스트합니다.

- `fvm dart format --output=none --set-exit-if-changed .`에서 430개 파일 변경 없음
- `fvm flutter analyze`와 `git diff --check` 통과
- `fvm flutter test`에서 1,410개 통과. macOS에서 Linux 전용 온보딩 골든 1개 제외
- 위젯 테스트로 동작과 배치를 확인했습니다. 실기기 시각 검수는 포함하지 않았습니다.

## 물주기 저장 중 연 필터 시트 재검증

물주기 도중 시트를 열면 저장 후에도 이전 건수가 표시되는 현상을 재현했습니다. 시트에서 같은 장소 상세 응답을 구독합니다. 재조회 중에는 ‘적용’을 표시하고 응답이 도착하면 새 목록과 임시 조건으로 건수를 계산합니다. 기존 목록 위젯이 사라져도 같은 세션에서 조건을 적용할 수 있습니다.

조회 중 적용, 조회 후 적용, 취소 모두 최초 조회 1회와 저장 후 재조회 1회로 끝났습니다. 관련 56개와 전체 1,413개가 통과했습니다. macOS에서 Linux 전용 골든 1개를 제외했고 포맷·정적 분석·공백 검사도 통과했습니다.
