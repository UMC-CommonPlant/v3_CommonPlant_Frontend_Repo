# 장소 상세 물주기 버튼 누름과 저장 대기 표시

[모션 개선 #429](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/429)의 [1A단계 #430](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/430)입니다. 장소 상세의 `CommonWateringButton`에만 적용합니다. 집계 숫자 전환은 #432, 정렬·필터에 따른 카드 전환은 #436에서 다룹니다.

## 구현과 검증 계획

| 커밋 단위 | 범위와 완료 조건 | 검증 |
| --- | --- | --- |
| 누름과 복귀 | [누름 예시](https://transitions.dev/detail.html?t=button-press-and-hover)를 참고해 버튼만 0.96배로 줄입니다. 해제·취소 시 원래 크기로 돌아가며 터치 영역과 카드 배치를 유지합니다. `AppMotion.fast`와 `standardCurve`를 사용하고 모션 축소 시 크기를 바꾸지 않습니다. | 터치 경계, 해제 즉시 콜백, 취소·스크롤, 비활성 상태와 모션 축소를 위젯 테스트로 확인합니다. |
| 저장 대기와 결과 | [버튼 로딩](https://transitions.dev/detail.html?t=button-loading)과 [진행 표시](https://transitions.dev/detail.html?t=spinner)를 참고합니다. 기존 컨트롤러의 장소·식물별 `isSaving`으로 즉시 입력을 막고 300ms 이상 저장 중일 때만 아이콘을 바꿉니다. 화면 읽기 도구에는 ‘물주기 기록 저장 중’을 안내하고 모션 축소 시 정적인 표시를 씁니다. | 빠른 성공·실패, 300ms 경계, 실패 후 재시도, 행 이동·화면 이탈·계정 변경을 확인합니다. 저장 중과 성공 직후의 연속 탭으로 상세 이동이나 다른 식물 저장이 발생하지 않는지 [#423 회귀 기준](../../work-history/android-plant-qa-423.md)으로 확인합니다. |
| 최종 검증 | 기존 성공 안내와 당일 버튼 숨김을 유지합니다. 저장 요청·응답을 애니메이션에 맞춰 지연하지 않습니다. 서버 계약과 전역 상태는 변경하지 않습니다. | 작은 화면·확대 글자와 일반·모션 축소 환경을 확인합니다. 포맷, 정적 분석, 전체 테스트와 문서 링크를 검사하고 실제 기기·서버 검증 범위를 구분합니다. |

## 작업 이력

기준 브랜치는 `develop`의 `59dcc06`입니다. 변경 전 물주기 위젯과 컨트롤러 테스트 21개가 통과했습니다.

| 커밋 | 변경 범위 | 검증 |
| --- | --- | --- |
| `4211554` | 작업 계획과 완료 조건 | `git diff --cached --check` 통과 |
| `046ec34` | 누름·해제·취소와 터치 경계 | `fvm flutter analyze --no-pub`으로 변경 파일 2개 검사, `fvm flutter test --no-pub`으로 버튼·장소 상세·목록·컨트롤러 51개 통과 |
| `a22dcb2` | 저장 대기, 화면 읽기 안내, 저장 중 카드 탭 차단, [공용 위젯 가이드](../../shared-widget-guide.md#commonwateringbutton) | `fvm flutter test --no-pub`으로 장소 복귀를 포함한 관련 테스트 60개 통과 |

## 검증 결과

- Flutter 3.35.7 환경에서 `fvm dart format --output=none --set-exit-if-changed .`은 430개 파일 변경 없음, `fvm flutter analyze`는 문제 없음, `fvm flutter test`는 1,413개 통과입니다. macOS에서 Linux 전용 온보딩 골든 1개는 건너뛰었습니다.
- 위젯 테스트에서 299ms에는 물주기 아이콘, 300ms에는 원형 진행 표시 또는 모래시계를 확인했습니다. 저장 중과 성공 직후의 연속 탭, 실패 후 재시도, 정렬·필터, 계정 교체와 화면 이탈을 확인했습니다. 접근성 트리에서 저장 안내와 탭 비활성화를 검사했습니다.
- Android 16 에뮬레이터에서 장소 상세 화면과 모의 저장소를 연결한 임시 통합 테스트 2개를 실행했습니다. 일반 모션과 모션 축소·글자 200%에서 스크롤 취소, 지연 저장, 실패 후 재시도와 성공 직후의 연속 탭을 확인했습니다. 첫 프레임에도 원이 보이도록 배경 선을 더하고 두 시나리오를 다시 통과했습니다.
- 실제 기기의 화면 읽기 도구와 배포 서버는 이번 검증에 포함하지 않았습니다. 기존 [물주기 저장·재조회 검증 기록](../../work-history/place-watering-354.md)을 함께 참고합니다.
