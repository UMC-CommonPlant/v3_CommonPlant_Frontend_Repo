# 장소 기본 이미지 선택 #352

- 이슈 [#352](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/352)
- 디자인 [장소 등록 이미지 액션 시트](https://www.figma.com/design/aczb7WXctn1R3YFjmkgtXf/Common-Plant?node-id=1-4341)
- 기준 develop `3c4b24c`

| 단계 | 범위와 완료 조건 | 검증 |
| --- | --- | --- |
| 1 | 저장된 사진 유지, 새 사진 선택, 기본 이미지 변경을 장소 폼 상태에서 구분한다. API 비사용 모드는 목록과 수정 화면 재진입에 사진 초안을 반영한다. | Controller에서 기본 이미지 선택·취소·교체, 원격 요청과 로컬 라운드트립 검증 |
| 2 | 등록·수정의 이미지 영역에서 앨범, 기본 이미지, 취소를 제공한다. 기본 이미지로 변경하면 미리보기에 바로 반영하고 제출 시 저장한다. | 폼 위젯에서 액션 시트, 기본 이미지, 취소 및 앨범 옵션 검증 |
| 3 | 전체 포맷·분석·테스트를 실행하고 실제 서버·기기 QA 결과를 기록한다. | FVM 포맷·분석·테스트, Git diff 검사 |

백엔드 develop `437ec26`의 PlaceServiceImpl과 PlaceDto에 따르면 장소 수정 요청에 새 파일과 imageKey를 모두 생략하면 기존 장소 사진이 삭제된다. 사용자가 기본 이미지를 명시적으로 선택한 경우 이 요청을 보낸다. 기존 사진이 있는 장소의 사진 유지 요청에는 imageKey가 필요하다.

| 후속 확인 | 관련 코드 | 확인할 계약과 검증 |
| --- | --- | --- |
| 사진 유지 상태의 장소 이름·주소 수정 | 장소 조회 DTO·mapper, PlaceFormEditInfo, PlaceFormController | 조회에서 기존 imageKey를 반환하는 계약이 확정되면 유지 요청에 해당 값을 전달하고 사진이 그대로 표시되는지 재조회한다. |
| dev API·기기 QA | PlaceFormPage, PlaceFormController, PlaceRepository | 처분 가능한 장소에서 사진 업로드 → 기본 이미지 저장 → 상세 재조회 → 새 사진 저장 → 재조회 순서로 확인한다. |

사진 설정은 화면 하단에서 올라오는 모달 시트로 연다. 시트 내부는 CommonPlant 버튼과 표면 색상으로 구성한다.

## 검증 기록

- FVM 포맷과 정적 분석, Git diff 검사 통과
- 장소 폼 테스트는 로컬 실행 환경의 loopback 소켓 제한으로 시작하지 못했다. PR의 Flutter CI에서 전체 테스트를 실행한다.
- 실제 서버 저장과 Android·iOS 앨범은 기기 QA 범위로 남긴다.
