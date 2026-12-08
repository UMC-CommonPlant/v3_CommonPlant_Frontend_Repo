# Git 브랜치 및 커밋 전략

커먼플랜트는 기능 단위 브랜치와 작은 커밋을 기준으로 협업합니다. `develop`을 기본 개발 브랜치로 사용하고, `main`은 실제 publish/production 브랜치로만 사용합니다. `main`과 `develop`에는 직접 작업하지 않고, 작업 단위별 브랜치에서 PR을 통해 병합합니다.

## 브랜치 원칙

- `main`: 실제 publish/production 브랜치
- `develop`: 기본 개발/통합 브랜치
- `feature/*`: 기능 개발
- `fix/*`: 버그 수정
- `refactor/*`: 구조 개선
- `docs/*`: 문서 작업
- `chore/*`: 설정, 빌드, 의존성 등 기타 작업
- `release/*`: `develop`에서 생성하는 배포 후보 안정화 브랜치
- `hotfix/*`: 운영 긴급 수정 시에만 `main`에서 생성하는 예외 브랜치

브랜치 이름은 작업 의도를 드러내는 영어 kebab-case를 사용합니다.

```text
feature/login-page
feature/place-list
fix/plant-card-overflow
docs/project-guides
chore/update-lefthook
release/1.0.0
hotfix/1.0.1
```

## 작업 시작 기준

1. 요구사항을 도메인, 작업 유형, 영향 범위, 검증 범위로 나누어 분석합니다.
2. 기존 이슈와 중복되는지 확인합니다.
3. 기존 이슈가 있으면 이슈 번호와 범위를 확인합니다.
4. 기존 이슈가 없으면 작업 전 GitHub 이슈를 생성합니다.
5. 기준 브랜치인 `develop`을 최신화합니다.
6. `develop`에서 작업 브랜치를 생성합니다.
7. 한 브랜치에는 하나의 Feature 또는 Task 범위만 담습니다.

```bash
git switch develop
git pull --ff-only
git switch -c feature/place-list
```

`develop` 브랜치는 다음 배포를 준비하는 통합 브랜치이며, 모든 기능 브랜치는 `develop`에서 시작합니다.

## develop 품질 게이트

`develop` branch protection은 GitHub Actions app이 생성하는 `Flutter CI / quality` check를 필수로 요구하며 관리자에게도 같은 기준을 적용합니다. 이 check는 `develop` 대상 PR에서 아래 검증을 실행합니다.

- `flutter pub get`
- `flutter analyze`
- `flutter test`

feature branch의 단순 push에서는 기본 CI를 별도로 실행하지 않습니다. PR을 열거나 새 commit을 push하면 `pull_request` 이벤트로 검증하고, `develop` 병합 후에는 `push` 이벤트로 통합 상태를 다시 확인합니다. 최신 `develop` 반영 강제, 리뷰 승인 수, 대화 해결 같은 병합 정책은 이번 품질 게이트 설정에 포함하지 않습니다.

`Android Integration Smoke`는 required check가 아니며 관련 Android/app shell/route 변경과 release candidate에서 수동 실행합니다. required check나 branch protection 범위를 바꿀 때는 권한을 가진 팀 구성원의 승인을 받은 뒤 저장소 변경 이슈와 분리해 적용 결과를 기록합니다.

## GitHub 이슈 기반 작업 흐름

코드, 문서, 설정 등 저장소 변경이 필요한 요구사항은 GitHub 이슈를 기준으로 추적합니다. 단순 질의, 현황 확인, 명시적으로 보류된 요청은 이슈 생성 없이 답변할 수 있습니다.

### GitHub 작업 도구 기준

- 이슈, PR, 코멘트, Project 생성 및 수정은 인증된 `gh` CLI를 기본으로 사용합니다.
- 이슈와 PR 생성은 각각 `gh issue create`, `gh pr create`를 우선합니다.
- assignee와 milestone은 `gh issue edit`, `gh pr edit`로 설정하고, Project 필드와 Issue Type, parent issue는 `gh project`, `gh api`로 갱신합니다.
- GitHub 앱이나 커넥터는 `gh`로 해당 작업을 수행할 수 없거나 사용자가 명시적으로 요청한 경우에 검토합니다. 이 프로젝트의 Codex 작업에는 아래 접근 기준을 적용합니다.
- 네트워크가 가능한 환경에서 CLI로 GitHub에 쓰기 전에 `gh auth status`와 저장소 권한을 확인합니다. 권한 오류가 발생하면 필요한 권한을 보고합니다.

#### Codex의 GitHub 접근 기준

- 이 프로젝트의 Codex 실행 환경에서는 GitHub DNS 오류가 확인됐습니다. 사용자가 CLI 연결 확인을 명시적으로 요청하기 전까지 `gh auth status`, `gh issue/pr/project`, 원격 `git fetch/pull/push/ls-remote` 같은 네트워크 명령과 별도 DNS 진단을 실행하지 않습니다.
- GitHub 최신 상태는 저장소 접근이 확인된 GitHub 커넥터에서 조회합니다. 이슈·PR·브랜치 변경도 작업 범위와 저장소 권한에 맞고 커넥터가 지원하는 경우 같은 경로를 사용합니다. 커넥터에서 지원하지 않는 작업은 어떤 작업이 제한되는지 기록합니다.
- 로컬 `git status/log/show/diff`는 계속 사용할 수 있습니다. 로컬의 `origin/develop`은 마지막 fetch 시점의 원격 추적 브랜치이므로 현재 GitHub 상태는 커넥터에서 확인합니다.
- ChatGPT Library는 문서와 파일을 저장하고 조회합니다. 저장소·이슈·PR은 GitHub 커넥터에서 조회합니다.

작업 전 이슈 생성 기준:

- 요구사항 분석 후 `[Epic]`, `[Feature]`, `[Task]`, `[Bug]` 중 하나로 시작하는 제목을 작성합니다.
- 제목 타입과 같은 의미의 GitHub Issue Type을 입력합니다.
- 본문에는 작업 개요, 목표, 완료 조건, 검증 기준을 포함합니다.
- 관련 도메인이나 작업 유형에 맞는 라벨을 지정합니다.
- 신규 일반 이슈의 기본 assignee는 `ywkim95`만 지정합니다. `bbielo`를 자동 추가하지 않습니다.
- 신규 일반 이슈는 `v1.0.0 - MVP (핵심 기능 개발)` milestone을 지정합니다.
- 상위 범위가 있으면 parent issue를 연결합니다.
- 기존 이슈가 같은 범위를 이미 다루고 있으면 새 이슈를 만들지 않고 기존 이슈를 사용합니다.

작업 중 연결 기준:

- 브랜치, 커밋, PR에는 가능한 한 이슈 번호를 함께 남깁니다.
- 커밋 메시지는 `Type: 한글 설명 #이슈번호` 형식을 우선 사용합니다.
- 작업 범위가 커져 이슈의 완료 조건을 벗어나면 별도 이슈로 분리합니다.

작업 완료 처리 기준:

- 필요한 포맷, 분석, 테스트를 통과한 뒤 이슈에 완료 코멘트를 남깁니다.
- 완료 코멘트에는 관련 커밋, 검증 명령, 남은 후속 작업 여부를 포함합니다.
- 완료 조건을 충족한 이슈는 `completed` 사유로 닫습니다.
- 완료하지 않기로 결정한 이슈는 사유를 명시하고 `not planned`로 닫습니다.

## 배포 브랜치 전략

`main`은 실제 배포 가능한 코드만 유지합니다. 일반 기능 개발, 문서 작업, 리팩터링, 설정 변경은 모두 `develop`에서 파생한 브랜치로 진행하고 `develop`에 PR을 보냅니다.

배포가 필요할 때는 아래 흐름을 사용합니다.

```bash
git switch develop
git pull --ff-only
git switch -c release/1.0.0
```

`release/*` 브랜치에서는 버전, 빌드번호, 릴리즈 노트, 배포 전 QA 수정만 진행합니다. QA가 끝나면 `release/*`에서 `main`으로 PR을 보내고, `main` 병합 후 `vX.Y.Z` 태그를 생성합니다.

운영 배포 후 긴급 수정이 필요한 경우에만 `main`에서 `hotfix/*`를 생성할 수 있습니다.

```bash
git switch main
git pull --ff-only
git switch -c hotfix/1.0.1
```

`hotfix/*`는 `main`으로 먼저 PR을 보내 배포하고, 동일 수정 사항을 반드시 `develop`에도 반영합니다.

## 커밋 메시지 규칙

형식:

```text
Type: 한글 설명 #이슈번호
```

이슈 번호가 없는 작업은 이슈 번호를 생략할 수 있습니다.

```text
Docs: 프로젝트 문서 가이드 추가
Feat: 로그인 화면 입력 검증 구현 #12
Fix: 식물 카드 긴 이름 말줄임 처리 #18
Refactor: Place 상태관리 로직 분리 #24
```

커밋 제목은 30자 이내를 권장합니다.

## 커밋 유형

| 유형 | 사용 상황 |
| --- | --- |
| `Feat` | 사용자 기능 추가 |
| `Fix` | 버그 수정 |
| `Docs` | 문서 변경 |
| `Style` | 포맷, 세미콜론 등 동작 변화 없는 스타일 변경 |
| `Refactor` | 동작 변화 없는 코드 구조 개선 |
| `Test` | 테스트 추가 또는 수정 |
| `Chore` | 빌드, 설정, 의존성, 기타 관리 작업 |

## 커밋 본문

변경 이유나 리뷰 포인트가 있으면 본문을 작성합니다.

```text
Feat: 장소 목록 화면 추가 #21

- 장소 목록 empty/success 상태 UI 추가
- Place 목록 Provider 연결
- 공용 카드 컴포넌트 재사용
```

본문은 무엇을 했는지와 왜 했는지를 중심으로 씁니다.

## 커밋 단위

좋은 커밋 단위:

- 공용 위젯 하나 추가
- 특정 화면 퍼블리싱
- API DTO와 repository 추가
- 테스트 추가
- README와 문서 링크 정리

피해야 할 커밋:

- 여러 feature를 한 번에 섞은 커밋
- 포맷 변경과 기능 변경이 섞인 커밋
- WIP 상태 그대로 남은 커밋
- 사용하지 않는 파일 또는 임시 mock이 남은 커밋

### 작업 계획과 커밋별 이력

2026-09-20부터 구현 작업은 **문서 기록 → 구현 세분화 → 커밋 단위 구현·검증** 순서로 진행합니다. 먼저 작업 이력 문서에 단계별 범위·완료 조건·검증 방법을 작성하고 문서 커밋을 남깁니다. 이후 각 단계의 코드와 테스트를 함께 커밋합니다. 백엔드 미확정 항목은 확정 후 수정할 파일·계약·검증을 표로 남기며, 독립적으로 가능한 UI/상태 구현과 실제 서버 연결을 분리합니다. 문서·코드·서버 검증 완료는 각각 기록합니다.

여러 상태 경계나 계층을 함께 수정하는 Task는 구현 전에 이슈 본문 또는 실행 계획 문서에 커밋 계획을 먼저 작성합니다. 하나의 Task를 무조건 한 커밋으로 합치지 않고, 리뷰어가 각 단계의 의도와 검증 결과를 독립적으로 확인할 수 있는 단위로 나눕니다.

권장 분리 순서:

1. 작업 기준이나 실행 계획 문서 갱신
2. State/model public API와 해당 unit test
3. Controller/repository 로직과 해당 unit test
4. page/widget 연결과 widget test
5. 전체 검증 결과와 커밋별 작업 이력 문서화

모든 Task가 위 다섯 커밋을 기계적으로 가져야 하는 것은 아닙니다. 파일 수가 적거나 한 변경 없이는 다른 단계가 컴파일되지 않는 경우에는 합칠 수 있지만, 아래 기준은 지킵니다.

- 각 구현 커밋은 가능한 범위에서 format과 관련 대상 테스트를 통과한 상태로 남깁니다.
- 테스트는 검증 대상 구현과 같은 커밋에 포함하거나, 테스트만으로 독립적인 의도가 있을 때 별도 `Test` 커밋으로 둡니다.
- 단순 import 이동이나 이름 변경은 해당 원인을 만든 구현 커밋에 포함합니다.
- 계획 문서의 작업 이력에는 커밋 해시, 변경 범위, 검증 명령을 한 행씩 기록합니다.
- 이슈 완료 코멘트에도 같은 커밋 목록과 전체 검증 결과를 남깁니다.
- 작업 이력만 갱신하는 마지막 문서 커밋은 자기 자신의 해시를 같은 커밋에 기록하지 않아도 됩니다.

진행 중 작업 이력은 `docs/work-history/`에 기록하고, 완료된 구현·검증 기록은 `docs/archive/work-history/`로 옮깁니다. 미확정 계약·실제 서버/실기기 QA의 상세 재개 지침이 남은 기록은 현재 위치에 유지합니다. 이동할 때는 [문서 인덱스](README.md)와 하위 인덱스·들어오는 링크·문서 내부 상대 경로·heading anchor를 함께 갱신하며, 당시 검증의 한계를 보존합니다.

## PR 기준

PR에는 아래 항목을 포함합니다.

- 관련 이슈
- 구현 범위
- 주요 변경사항
- 테스트 여부
- 리뷰 포인트
- 문서 반영 여부
- Breaking change 여부

일반 PR은 `.github/pull_request_template.md`를 기본 본문으로 사용합니다. 템플릿은 위 항목의 누락을 줄이는 최소 골격이며 PR 유형별로 나누지 않습니다.

- HTML comment는 작성 안내용이므로 제출된 PR 본문에는 표시되지 않습니다.
- 해당 없는 항목은 빈 채로 두지 않고 `해당 없음` 또는 `없음`과 이유를 적습니다.
- 테스트 체크박스는 실제로 실행한 항목만 선택하고, 문서 전용 변경처럼 미실행한 명령은 이유를 남깁니다.
- 템플릿은 assignees, milestone, Project category/status 같은 GitHub metadata를 자동 설정하지 않습니다. 기존 Project 정리 절차는 별도로 수행합니다.

PR 제목 예시:

```text
Feat: Place 화면 퍼블리싱 및 상태관리 적용 #21
Docs: 프로젝트 작업 가이드 추가
```

## GitHub Project 연결

## GitHub 본문 작성 기준

`gh issue create`, `gh pr create`, `gh issue comment`, `gh pr comment`처럼 Markdown 본문을 남기는 명령은 실제 줄바꿈이 보존되도록 `--body-file -` 또는 heredoc 기반 입력을 사용합니다.
쉘 문자열 안에 백슬래시+n 조합을 넣으면 GitHub 화면에 줄바꿈이 아니라 문자 그대로 보일 수 있으므로 사용하지 않습니다.

권장 예시:

```bash
gh pr create --body-file - <<'EOF'
## 관련 이슈
- Closes #50

## 테스트
- git diff --check
EOF
```

코멘트도 여러 줄이면 같은 방식을 사용합니다.

일반 작업 PR을 생성한 뒤에는 CommonPlant GitHub Project 10에 PR을 함께 연결합니다.

- Project URL: https://github.com/orgs/UMC-CommonPlant/projects/10/views/1
- 이슈가 이미 Project에 있어도 PR은 별도 항목으로 추가합니다.
- 이슈와 PR 모두 assignees, milestone, category, status를 최신 상태로 맞춥니다.
- parent issue가 있으면 연결하고, parent의 Sub-issues progress가 자동 갱신되었는지 확인합니다.
- `gh` CLI를 사용할 수 있으면 아래 명령으로 추가합니다.

```bash
gh project item-add 10 --owner UMC-CommonPlant --url <PR_URL>
```

예시:

```bash
gh project item-add 10 --owner UMC-CommonPlant --url https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/pull/21
```

CLI 권한이 부족하면 GitHub UI의 PR 우측 `Projects` 영역에서 위 Project를 직접 연결합니다.

## Project 필드 최신화 기준

| 항목 | 기준 |
| --- | --- |
| Title | 이슈는 `[Epic]`, `[Feature]`, `[Task]`, `[Bug]` prefix를 사용합니다. |
| Issue Type | 제목 prefix와 같은 의미로 `Epic`, `Feature`, `Task`, `Bug` 중 선택합니다. |
| Assignees | 신규 일반 이슈와 PR은 기본적으로 `ywkim95`만 지정하며 `bbielo`를 자동 추가하지 않습니다. |
| Milestone | 신규 일반 이슈와 PR은 `v1.0.0 - MVP (핵심 기능 개발)`을 지정합니다. |
| Status | 작업 시작은 `In Progress`, PR 생성 후는 `In Review`, 완료 후는 `Done`입니다. |
| Category | 도메인 기준으로 `User`, `Place`, `Plant`, `Memo`, `Info`, `Story`, `Calendar` 중 선택합니다. |
| Parent issue | Epic/Feature/Task 계층이 있으면 parent issue를 연결합니다. |
| Sub-issues progress | parent issue의 하위 이슈 연결 상태로 자동 갱신되므로 연결 후 표시를 확인합니다. |

문서, 설정, 라우팅, 공통 인프라처럼 특정 도메인 하나에 묶기 어려운 작업은 category를 `Story`로 지정합니다.
화면 구현처럼 도메인이 분명한 작업은 해당 도메인 category를 우선합니다.

## PR 체크리스트

- [ ] 기준 브랜치가 올바른가?
- [ ] 일반 작업 PR의 base가 `develop`인가?
- [ ] 배포 PR의 base가 `main`이고 head가 `release/*`인가?
- [ ] PR이 CommonPlant GitHub Project 10에 연결되었는가?
- [ ] 이슈와 PR의 기본 assignee가 `ywkim95`만 지정되었고 `bbielo`가 자동 추가되지 않았는가?
- [ ] 이슈와 PR의 milestone이 지정되었는가?
- [ ] Project 10의 category와 status가 최신 상태인가?
- [ ] 이슈 제목 prefix와 GitHub Issue Type이 일치하는가?
- [ ] parent issue와 Sub-issues progress가 필요한 경우 연결되었는가?
- [ ] 커밋이 논리적 단위로 정리되었는가?
- [ ] `fvm dart format --output=none --set-exit-if-changed .`를 통과했는가?
- [ ] `fvm flutter analyze`를 통과했는가?
- [ ] `fvm flutter test`를 통과했는가?
- [ ] 관련 문서를 갱신했는가?
- [ ] 리뷰어가 집중해서 볼 부분을 PR 본문에 적었는가?

## 결정 기록

- GIT-01은 [#281](https://github.com/UMC-CommonPlant/v3_CommonPlant_Frontend_Repo/issues/281)에서 단일 기본 PR template을 추가하는 것으로 결정했습니다. 실제 반복 요구가 생기기 전에는 유형별 템플릿이나 자동 입력 계층을 추가하지 않습니다.
