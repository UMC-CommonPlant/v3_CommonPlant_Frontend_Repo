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
| `b95996f` | 범위와 완료 조건, 단계별 검증 계획 | `git diff --check` 통과 |
| `e1d4bca` | 사진 안내와 원본 복구 영역 전환, 입력 상태와 연속 조작 검증 | 메모 작성·원격 흐름·성장 기록 테스트 22개 통과 |
| `e5a4e0c` | 사진 선택 취소·실패, 키 누락·저장 재시도와 확대 글자 검증 | 메모 작성·원격 흐름·성장 기록 테스트 25개 통과 |

## 확인 결과

원본 유지 → 교체 → 삭제 → 복구, 45ms 간격의 연속 조작, 선택 취소·실패, 원본 키 누락, 저장 실패 후 사진과 본문 재시도를 확인했습니다. 완료 전 저장 요청이 0건이었고 320×640과 200% 글자, 키보드가 열린 상태에서도 문구·버튼·커서·포커스를 확인했습니다.

기존 MemoWriteState의 조건과 완료 시점의 저장 계약을 유지합니다. 사진 선택기와 저장 요청은 테스트 대역으로 검증했습니다.

- `fvm dart format --output=none --set-exit-if-changed .`에서 430개 파일 변경 없음
- `fvm flutter analyze`와 `git diff --check` 통과
- `fvm flutter test`에서 1,412개 통과. macOS에서 Linux 전용 온보딩 골든 1개 제외
- 위젯 테스트로 동작과 배치를 확인했습니다. 실기기 시각 검수는 포함하지 않았습니다.
