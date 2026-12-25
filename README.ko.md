<h1 align="center">agent-harness</h1>

<p align="center">
  <strong>Claude Code와 Codex를 위한 공통 작업 절차</strong><br>
  쓸 만한 플러그인을 검토하고 조합해, 한 명령으로 설치되고 한 명령으로 되돌아가는 한 벌로 유지한다.
</p>

<p align="center">
  <a href="https://github.com/chpark-ML/agent-harness/actions/workflows/verify.yml"><img alt="verify" src="https://github.com/chpark-ML/agent-harness/actions/workflows/verify.yml/badge.svg"></a>
  <img alt="checks" src="https://img.shields.io/badge/checks-1211-blue">
  <img alt="guards" src="https://img.shields.io/badge/incidents%20stopped-33%2F35-success">
  <img alt="Claude Code always-on context" src="https://img.shields.io/badge/Claude%20context-8.7k%2F9k-informational">
  <img alt="license" src="https://img.shields.io/badge/license-MIT-lightgrey">
</p>

<p align="center">
  <em>주장하지 않고 잰다.</em> 모든 층이 stock Claude Code 와 대조해 숫자가 붙어 있고,<br>
  아무것도 벌지 못한 규칙은 <a href="#어떻게-점검하나--테스트와-결과">그렇다고 적혀 있다</a>.
</p>

<p align="center">
  <a href="#한눈에">한눈에</a> ·
  <a href="#시작하기">시작하기</a> ·
  <a href="#규칙-요약">규칙 요약</a> ·
  <a href="#무엇이-들어-있고-어떻게-구조화했나">구조</a> ·
  <a href="#검토한-플러그인--무엇을-들이고-무엇을-안-들였나">검토한 플러그인</a> ·
  <a href="#어떻게-점검하나--테스트와-결과">테스트와 결과</a> ·
  <a href="#기여">기여</a>
</p>

<p align="center">
  <a href="README.md"><b>English</b></a> · 한국어 &nbsp;|&nbsp; <sub>이 문서는 미러입니다. 최신은 <a href="README.md">README.md</a> 이고, 여기가 뒤처질 수 있습니다.</sub>
</p>

---

## 한눈에

### 무엇이 설치되나

`core` 는 어느 조합에나 포함되고, 나머지는 그 위에 얹는다. **빈칸은 "그 프로파일이 더하지 않는다"** 는 뜻이다.

프로파일은 **축이 셋**이다 — 무엇을 하는 사람인가(역할) · 무엇을 내놓는가(산출물) · 무슨 언어인가. 축이 다르니 서로 배타적이지 않고, 필요한 것만 골라 겹쳐 쓴다.

| | `core`<br><sub>항상</sub> | `+dev`<br><sub>역할</sub> | `+research`<br><sub>역할</sub> | `+slides`<br><sub>산출물</sub> | `+frontend`<br><sub>도메인</sub> | `+python`·`+typescript`<br><sub>언어</sub> |
|---|---|---|---|---|---|---|
| **가드 훅** | **7** — 차단 5 · 정보 2 | | | | | |
| **권한** | allow 47 / ask 0 / deny 4 | | | | | |
| **`CLAUDE.md`** | 행동 6원칙 | | | | | |
| **작업 목적** | PR 작성 | 엔지니어링과 리뷰 | 연구 기록·재현·심층 조사 | 발표와 원고 | UI/UX 설계 | |
| **규칙 파일** | `workflow.md` | `review.md` | `notes.md` | | | |
| **실행파일** | `harnessctl` (설치·검증·제거)<br>`harness-log` ([세션 기록 → HTML](docs/harness-log.md)) | | | | | |
| **외부 도구** | | | | [`slides-grab`](https://www.npmjs.com/package/slides-grab) (npm) | | 언어 서버 (LSP) |
| **Claude Code 컨텍스트** | ~1,847 tok | **+4,240** | **+1,135** | **+421** | **+1,076** | **0** |

스킬과 의존성의 최신 목록은 [agent-layer §3](docs/agent-layer.md#3-categories-and-the-adoption-ladder)에서 관리한다.

**Claude Code 컨텍스트.** 프로젝트 스코프 기본 `core,dev`는 **~6,087 tok / 세션**, 프로젝트 스코프 전 프로파일은 **~8,743 tok / 세션** 이다(2026-12-25). user 스코프는 각각 ~4,558과 ~6,619이다. 소스 바이트에서 추정하며, 나누는 값은 실제 요청의 토큰 수로 맞췄다. 이전 릴리스가 적은 ~5,957은 우리 스킬 설명 비용을 절반가량 빠뜨리고 Superpowers가 세션 시작 때 넣는 본문(~1,276)을 세지 않은 값이다. LSP는 상시 토큰을 더하지 않는다. **게이트는 9,000 상한이며**, CI가 완전한 설치에서 강제한다.

`make context-budget` 이 소스에서 직접 세고, `make verify` 가 천장(9,000)을 넘으면 실패한다. **이 표를 손으로 고치지 말 것** — 이전 판은 스킬만 세어 `~2.2k` 라고 적었고 3.6배 틀렸다.

`/harness-dev:engineering`으로 pstack에서 가져온 설계·영향 분석·성능 측정·마이그레이션·인수인계 절차를 사용한다. 기본 개발 규칙은 데이터·소유권·커밋 전 정리·실행 증거를 일반 개발에도 적용한다. 구현·TDD·디버깅은 Superpowers가 맡고, `/harness-dev:project-verification`은 프로젝트 소유의 검증 계약을 생성·관리한다. [흡수 범위와 한계](docs/agent-layer.md#pstack-native-integration).

### 무엇을 기대할 수 있나

층마다 stock Claude Code 와 대조해 쟀다. 이 표가 이 저장소의 요지다 — [근거와 방법은 아래](#어떻게-점검하나--테스트와-결과).

| 층 | 물은 것 | 결과 |
|---|---|---|
| **가드** (훅) | 사고를 막나 | **33 / 35** 차단 — 대가는 정상 작업 오탐 **2 / 30** |
| **규약** (글) | 글이 행동을 바꾸나 | 브랜치 규약 0/12 → **10 / 12** (*p* ≈ 0.00007) |
| **스킬 라우팅** | 의도한 스킬로 가나 | **59 / 60** |
| **LSP** | 토큰·정확도가 나아지나 | **결론 없음** — 이 표본으로는 61% 이상만 보인다 |
| **설치기** | 제거하면 원래대로인가 | **정준 동일** — 255 assertion 이 단정 |

기대하면 **안 되는** 것도 적어 둔다. commit 제목 70자 제한은 재봤더니 하네스가 있으나 없으나 6/6 이라 **규칙에서 지웠고**, LSP 는 효과가 있는지 아직 모른다. 무엇을 못 쟀는지도 [적어 두었다](#아직-못-잰-것).

### 설치하면 생기는 것

플러그인(훅·스킬·검증기)은 플러그인 캐시에만 살고 아래에 복사되지 않는다. 트리에 생기는 것은 이게 전부다.

```
~/.claude/                        # --scope user — 머신 전체
├── CLAUDE.md                     # 템플릿, 없을 때만 복사. 이후 내 것
├── settings.json                 # 없던 권한 문자열만 더함 (통째 교체 아님)
├── harness-manifest.json         # 무엇을 더했는지 적은 영수증
├── protected-paths.txt           # 비어 있음 — 채우면 그 가드가 켜진다
├── allowed-paths.txt
└── gh-account.txt                # 비어 있음 — 개인 저장소는 추론, 그 외는 기대 계정을 적으면 켜진다
                                  # rules/ 는 설치하지 않는다 (아래 참조)
```

```
<repo>/                           # --scope project — clone 하는 팀 전체
├── CLAUDE.md                     # 템플릿
├── .gitignore                    # 두 줄 추가
└── .claude/
    ├── settings.json             # 없던 권한 문자열만 더함
    ├── harness-manifest.json     # 영수증
    ├── rules/harness/…           # 관리 파일 — 재설치 때 덮어쓴다
    ├── protected-paths.txt
    ├── allowed-paths.txt
    └── gh-account.txt
```

**path-scoped rules 는 프로젝트 스코프에만 설치된다** — `~/.claude/rules` 는 읽히는 자리가 아니라서, 거기 두면 동작하는 얼굴로 죽어 있는 파일이 된다. `settings.json` 은 파싱 후 재직렬화되고 우리가 더한 문자열만 manifest 에 남으므로, 제거하면 원래 값은 같은 문자열이어도 지워지지 않는다.

---

## 시작하기

현재 저장소에 Codex용으로 설치하거나 두 에이전트에 함께 설치할 수 있다.

```bash
curl -fsSL https://raw.githubusercontent.com/chpark-ML/agent-harness/main/install.sh | bash -s -- --agent codex --scope project
curl -fsSL https://raw.githubusercontent.com/chpark-ML/agent-harness/main/install.sh | bash -s -- --agent both --scope project
```

설치 후 새 세션을 시작한다. 두 호스트는 같은 스킬 본문과 작업 체크포인트를 사용한다. Codex는 `AGENTS.md`와 `.agents/skills`로 읽으며 자체 권한과 도구를 따른다. `CLAUDE.md`가 `@AGENTS.md`를 불러오면 Claude도 같은 규칙을 거기서 읽고 [사본은 설치하지 않는다](docs/harness-codex.md#one-copy-for-every-tool). 설치·갱신·제거는 [Codex 설정](docs/harness-codex.md), 실제 실행 검증 범위는 [agent-layer](docs/agent-layer.md)에 기록한다. 제거 명령도 [Codex 설정](docs/harness-codex.md#check-preview-and-remove)에 있다. 양쪽을 제거하려면 같은 명령에 `--agent both`를 쓴다.

아래 명령은 기본값인 **Claude Code** 설치를 설명한다.

**한 줄이면 된다.** 기본은 `core,dev`다. 다른 프로파일은 필요한 작업에 맞춰 `--profile`로 추가한다.

```bash
curl -fsSL https://raw.githubusercontent.com/chpark-ML/agent-harness/main/install.sh | bash
```

이것이 **user 스코프**다. 가드 훅·스킬·커맨드가 이 기계에서 여는 모든 저장소에 걸리고, 어느 프로젝트에도 파일을 쓰지 않는다.

**경로 스코프 rule 은 이걸로 안 온다. 올 수가 없다.** `~/.claude/rules` 라는 문서화된 경로가 없어서, 기계 전체에 넣으면 활성처럼 보이는 죽은 파일이 된다. rule 은 프로젝트에서만 읽힌다. rule 과 `CLAUDE.md` 를 팀이 clone 하는 저장소에 넣으려면 명령을 하나 더한다.

먼저 저장소로 간다. 손대야 하는 줄은 이것 하나뿐이다.

```bash
cd your-repo
```

그다음은 그대로 붙여넣으면 된다.

```bash
curl -fsSL https://raw.githubusercontent.com/chpark-ML/agent-harness/main/install.sh | bash
harnessctl init --scope project --with dev
```

**`--with` 는 여기서 선택이 아니고, 빠뜨려도 아무 말이 없다.** `harnessctl` 은 모듈 목록을 `--with` 아니면 대상의 매니페스트에서 가져오는데, 처음 설정하는 저장소에는 둘 다 없다 — 그래서 그냥 `harnessctl init --scope project` 를 돌리면 catch-all workflow rule 하나만 깔린다. 설치할 때 고른 역할 프로파일을 그대로 적는다. 위 예처럼 `--profile`을 안 줬다면 `--with dev`이고, `--profile dev,python` 으로 줄여 깔았다면 `--with dev` 다 (`python` 은 언어 축이라 rule 이 없다).

나뉘는 기준은 그 자산이 **누구 것인가**다. 가드와 스킬은 내 것이라 기계 전체에 있어야 한다 — 설치를 잊은 저장소 하나가 곧 구멍이다. rule 과 프로젝트 설정은 팀 것이라 커밋에 있어야 한다. clone 과 함께 도착해야 하니까.

`harnessctl init` 은 나중에 아무 저장소에서나 단독으로 돌리면 된다. `install.sh` 를 다시 돌릴 필요는 없다.

첫 명령은 `harnessctl` 을 `~/.local/bin` 에 놓는다. 그 디렉터리가 아직 `PATH` 에 없으면 설치기가 그 사실과 고쳐야 할 파일 이름을 알려주지만, **지금 앉아 있는 셸의 PATH 를 바꿔주지는 못한다** — 알려준 줄을 적용하고 셸을 새로 열거나, 전체 경로로 부른다: `~/.local/bin/harnessctl init --scope project --with dev`.

**기존 프로젝트는 아무것도 잃지 않는다.** 이미 있는 `CLAUDE.md` 는 그대로 두고, `.claude/rules/harness/` 바깥의 내 rule 은 손대지 않으며, `settings.json` 은 통째 교체가 아니라 파싱 후 재직렬화라 기존 키와 권한이 살아남고 중복도 안 생긴다. 하네스가 소유하지 않은 파일이 관리 경로에 이미 있으면 **아무것도 쓰기 전에 멈추고** 그 경로를 알려준다. `harnessctl` 쪽에 `--dry-run` 을 붙이면 계획만 먼저 볼 수 있다. `install.sh` 에는 그런 플래그가 없다.

<details>
<summary><b>원격 스크립트를 그냥 실행하는 게 꺼려진다면</b></summary>

당연한 경계다. 세 가지 중 아무거나 하면 된다.

```bash
# 1) 읽고 나서 실행한다 — 하는 일은 marketplace 등록 → 플러그인 설치 → harnessctl init 이다
curl -fsSL https://raw.githubusercontent.com/chpark-ML/agent-harness/main/install.sh -o install.sh
less install.sh && bash install.sh --profile dev,python

# 2) 리비전에 고정한다 — main 이 움직여도 받는 것이 안 바뀐다
bash install.sh --profile dev --ref v0.1.0

# 3) 저장소를 받아서 실행한다 (이전 방식)
git clone https://github.com/chpark-ML/agent-harness && bash agent-harness/install.sh --profile dev
```

`--ref` 는 태그·브랜치·커밋 SHA 를 다 받는다. 릴리스 태그는 **스냅샷 전체** 를 버저닝한다 — 설치기·선언적 페이로드·그 리비전의 플러그인 버전까지. 각 플러그인의 자체 버전과는 독립이다 ([ADR-0013](docs/adr/0013-release-tags.md)).

**Claude 설치에는 클론이 필요 없다.** 설치기는 `harnessctl`을 설치된 경로에서 찾는다 — `harnessctl` 을 *플러그인 캐시 → 마켓플레이스 클론 → 이 체크아웃* 순으로 찾는데, 앞의 둘은 스크립트 자신이 방금 만든 것이다. 세 번째는 fallback 일 뿐이라 클론은 스크립트 파일 하나를 얻는 용도였다.

</details>

### 사용할 프로파일 고르기

기본은 `core,dev`다. 가드, 개발 규약, PR 흐름, Superpowers와 archify를 설치한다. 연구·발표·프런트엔드·언어 프로파일은 `--profile`로 선택하며, core는 의존성으로 항상 포함된다.

| 하는 일 | 플래그 | 받는 것 |
|---|---|---|
| **개발 기본** | (없음) | `core,dev` |
| Python 개발 | `--profile dev,python` | 개발 + Python LSP 플러그인. TypeScript/JavaScript는 `typescript` |
| 연구 | `--profile research` | 연구 노트, 재현성, 다중 에이전트 심층 조사 |
| 연구 + 발표 | `--profile research,slides` | 연구 + 덱·원고 근거 추적 |
| 프런트엔드 개발 | `--profile dev,frontend,typescript` | 개발 + UI/UX 참고 자료 + TypeScript LSP |
| 게임·앱 개발 | `--profile dev,csharp` | 스택에 따라 `csharp`, `cpp`, `lua`, `swift`, `kotlin` 선택 |
| 언어 서버 바이너리 | `--with-tools` | 선택한 프로파일의 npm 서버 설치. 다른 서버는 doctor가 안내 |
| 가드 + PR 생성 | `--profile core` | core만 설치 |

기존 설치에 이미 있는 프로파일은 유지된다. 이 선택으로 자동 제거하지 않으므로, 불필요한 프로파일은 Claude Code의 플러그인 관리 기능으로 제거한다. 외부 UI 마켓플레이스는 `frontend`를 선택할 때만 등록한다.

**`--scope` 를 한 번은 생각하고 고른다.** 기본은 `user` (머신 전체) 인데, `dev`·`research` 의 **규칙 파일은 프로젝트 스코프에만 설치된다** — `~/.claude/rules` 는 읽히는 자리가 아니라서다. 두 프로파일을 제대로 쓰려면 작업 저장소에서 `--scope project` 로 한 번 더 설치한다.

설치가 끝나면 **Claude Code 를 재시작**한다. 플러그인은 새 세션에서 로드된다.

### 갱신

설치기를 다시 돌리면 된다. 양쪽 절반을 제자리에서 갱신하고, `--ref` 고정은 유지된다.

```bash
curl -fsSL https://raw.githubusercontent.com/chpark-ML/agent-harness/main/install.sh | bash
```

플러그인 절반만 옮기려면 설치한 프로파일마다 한 번씩:

```bash
claude plugin update harness-core@agent-harness
```

**이 경로는 프로파일의 새 버전이 추가한 의존성을 설치하지 않는다.** `claude plugin update` 는 버전만 옮기고 멈춘다 — `harness-dev` 1.3.0 이 `archify` 를 추가했을 때 이 방식으로 갱신한 기계는 `harness-dev` 가 *failed to load* 로 남았다. 설치기는 바로 이것을 확인해서 빠진 것을 설치한다. 손으로 할 때는 `claude plugin list` 가 빠진 의존성과 그것을 고치는 `claude plugin install` 을 알려준다.

**이 절이 생기기 전에 설치했다면 뒤처져 있을 가능성이 높다.** 설치기는 `claude plugin install` 만 불렀는데, 이 명령은 존재 확인이다 — 이미 설치된 플러그인에는 `is already installed` 를 찍고 버전을 비교하지 않은 채 0 으로 끝난다. 그래서 재실행은 marketplace 를 최신으로 옮기고 성공을 보고한 뒤 플러그인은 그대로 두었다. 실제로 marketplace 가 1.21.0 을 주는데 `harness-core` 가 1.13.0 에 머물러 있던 기계가 발견됐다 — 훅·스킬·검증기가 마이너 8개 뒤처진 상태였고, 그렇다고 말해주는 것이 아무것도 없었다. `claude plugin list` 를 이 저장소의 버전과 대조하면 자기 기계가 그런 상태인지 알 수 있다.

**그다음 Claude Code 를 재시작한다.** 플러그인은 세션 시작에 로드되므로, 재시작 전까지는 새 버전이 디스크에만 있고 도는 것은 옛 버전이다.

### 옵션

| 옵션 | 기본값 | 설명 |
|---|---|---|
| `--profile <list>` | `core,dev` | `core` · `dev` · `research` · `slides` · `frontend` · 언어 축 `python` · `typescript` · `csharp` · `cpp` · `lua` · `swift` · `kotlin`, 콤마로 조합. 필요한 프로파일을 명시적으로 선택한다 |
| `--scope user\|project` | `user` | `user` 는 머신 전체, `project` 는 현재 저장소만 |
| `--with-tools` | 꺼짐 | LSP 가 요구하는 언어 서버를 `npm -g` 로 설치 (전역 변경이라 opt-in) |
| `--ref <tag\|branch>` | — | marketplace 를 특정 리비전에 고정 |
| `BIN_DIR=<dir>` | `~/.local/bin` | `harnessctl` shim 을 놓을 곳 |

설치기가 marketplace 등록 → 플러그인 설치 → `harnessctl init` → 언어 서버 → shim → `doctor` 를 순서대로 진행한다.

### 확인

```bash
harnessctl doctor
```

무엇이 설치됐고 무엇이 빠졌는지 알려준다. `harnessctl` 은 `~/.local/bin` 의 shim 으로 어느 셸에서든 부를 수 있고, `~/.local/bin` 이 PATH 에 없으면 설치기가 **쓰는 셸에 맞는 한 줄** 을 알려준다.

<details>
<summary><b>플러그인 명령으로 직접 하려면</b></summary>

```bash
claude plugin marketplace add chpark-ML/agent-harness
claude plugin install harness-dev@agent-harness --scope user
# 새 세션에서
harnessctl init --scope user --with dev
```

`install.sh` 가 두 번째 단계를 세션 재시작 없이 해내는 방법은 플러그인 디렉터리의 `harnessctl` 을 경로로 직접 부르는 것이다 — PATH 등록만 새 세션이 필요하지, 설치를 끝내는 데는 필요 없다.

</details>

### 되돌리기

```bash
harnessctl doctor                    # 무엇이 깔려 있고 무엇이 없나
bash uninstall.sh                    # 전부 — 두 절반, 마켓플레이스, shim
harnessctl uninstall --scope user    # 또는 선언형 절반만
```

**제거는 네 부분이고 `harnessctl` 은 그중 첫째만 소유한다.** 플러그인도, 마켓플레이스 등록도, shim 도 자기가 안 썼으니 지우지 않는다 — 명령을 출력하고 멈춘다. `uninstall.sh` 가 `install.sh` 의 짝이고 넷을 전부, 되는 순서 하나로 돈다: 선언형 절반이 먼저다. `harnessctl` 이 플러그인 캐시 *안에* 살기 때문에, 플러그인을 먼저 지우면 선언형 절반을 되돌릴 도구가 남지 않는다.

```bash
bash uninstall.sh --dry-run          # 계획만, 아무것도 안 씀
bash uninstall.sh --scope project    # 이 저장소의 설치분
```

보고만 하고 절대 지우지 않는 것 셋: `~/.local/bin` 에 부트스트랩된 jq, `npm -g` language server, 그리고 이 하네스가 설치하지 않은 모든 플러그인과 마켓플레이스. 사용자가 직접 고른 것을 지우는 것은 설치 쪽이 이미 거부하는 그 월권이다.

손으로 해도 된다. 위 `harnessctl` 두 명령은 **실제로 설치된 것과 각각의 제거 명령을 끝에 출력한다** — 외울 것이 없다.

```
  to remove the plugin half:
    claude plugin uninstall harness-core@agent-harness --prune
    claude plugin uninstall harness-dev@agent-harness --prune
    ...

  shell shims (written by install.sh):
    remove with:  rm ~/.local/bin/harnessctl ~/.local/bin/harness-log
```

**검증된 성질**: 제거 후 `settings.json` 은 설치 전과 **정준 동일** 하다 (`jq -S` 기준). 설치기는 자기가 쓴 것의 영수증(`harness-manifest.json`)만 되돌리고 그 외에는 손대지 않는다. 프로젝트 소유가 된 템플릿(`CLAUDE.md` 등)은 남기며, 함께 지우려면 `--purge-templates`. 무엇이 지워질지 먼저 보려면 `--dry-run`.

<details>
<summary><b>부수효과 하나</b></summary>

`settings.json` 이 jq 로 재직렬화되므로 들여쓰기가 2칸으로 정규화된다 (키 순서는 보존). 재실행은 멱등이라 아무것도 쓰지 않지만, Claude Code 가 자기 포맷으로 파일을 다시 쓴 뒤에는 (UI 에서 설정을 바꿨을 때 등) 처음 한 번 재정규화가 일어나고 스냅샷이 하나 남는다.

</details>

### 요구 사항

bash 3.2 이상 (stock macOS `/bin/bash` 가 바닥) · jq · git · 플러그인을 지원하는 Claude Code. 전제는 하나 더 있다 — **git 저장소**. 가드 둘과 규약 대부분이 git 과 forge(PR) 를 가정한다.

**jq 만은 직접 갖추지 않아도 된다.** 없어도 되는 물건이 아니라서다 — 모든 가드가 stdin 을 jq 로 파싱하고 `harnessctl` 이 `settings.json` 을 jq 로 병합한다. 그래서 `install.sh` 는 jq 를 못 찾으면 고정된 버전을 `~/.local/bin` 에 받아 이 저장소에 커밋된 SHA-256 과 대조하고, 어긋나면 실행하지 않고 멈춘다. root 가 필요 없다. 이미 jq 가 있으면 아무것도 내려받지 않는다.

---

## 이 저장소가 하는 일

**연구와 개발 양쪽에 쓰는 범용 에이전트 하네스를 만든다.** 하는 일은 셋이다.

1. **최신 플러그인·스킬을 검토한다** — 본문을 읽고, 겹치는지 판정하고, 쓸 것과 안 쓸 것을 근거와 함께 남긴다.
2. **조합(composite)을 만든다** — 남의 것으로 되는 일은 다시 만들지 않는다. 우리가 얹는 것은 *이 저장소의 규약* 과, 남들이 안 만든 자리뿐이다.
3. **한 줄로 설치되는 한 벌로 유지한다** — 설치·제거·진단이 명령 하나씩이고, 제거하면 원래대로 돌아간다.

여기에 하나가 더 붙는다. **넣은 것이 실제로 값을 하는지 잰다.** 규칙은 적어두면 지켜지는 것처럼 보이지만, 재보면 절반은 아무것도 벌지 않는다.

---

## 규칙 요약

컨슈머가 받는 규약. 전문은 설치되는 `CLAUDE.md` 와 `.claude/rules/harness/` 에 있다.

### 행동 6원칙

| | |
|---|---|
| **1. Think Before Coding** | 가정을 밝히고, 해석이 갈리면 묻는다. 불명확하면 멈춘다 |
| **2. Simplicity First** | 문제를 푸는 최소 코드. 200줄인데 50줄로 되면 다시 쓴다 |
| **3. Surgical Changes** | 바뀐 줄 전부가 요청으로 추적돼야 한다. 남의 죽은 코드는 말만 하고 둔다 |
| **4. Goal-Driven Execution** | 성공 기준을 정하고 실제로 돌려서 확인한다. "될 것이다" 는 검증이 아니다 |
| **5. Surface Harness Gaps** | 하네스가 틀렸으면 우회하지 말고 드러낸다. **2회 이상 발생** 해야 제안하고, 그 횟수는 발생 기록 파일에 센다 |
| **6. Report What Changed** | 작업을 보지 않은 사람을 위해 쓴다. 숫자가 무엇을 세는지 말하고, 결론이 기대는 앞선 결과를 다시 적는다 |

### 작업 규약

- **Branch** `{feat,fix,chore}-<slug>` — `/` 금지 (worktree·디렉터리 이름이 된다)
- **Commit** 제목은 동사로 시작하는 한 줄, 본문엔 *what* 이 아니라 *why* (글자 수 상한은 재보니 0을 벌어서 **제거함**)
- **PR** title `[<slug>] <description>`, body 는 Motivation → Changes → Verification → Notes
- **AI 귀속 금지** — `Co-Authored-By: Claude` 도 `🤖 Generated with` 도 남기지 않는다
- `main` 직접 push 금지. 한 줄 수정·임시 탐색은 애초에 PR 단위가 아니다

### 권한

| 티어 | 무엇 |
|---|---|
| allow | 읽기 전용, 안전한 git (`status`·`diff`·`add`·`commit`·`switch` …), 테스트 러너 5 |
| ask | 없음 — auto 모드에서도 사람을 기다리며 멈추기 때문이다 ([ADR-0017](docs/adr/0017-no-unconditional-stops.md)) |
| deny | `.env`·`secrets/`·`.credentials*` 읽기 |

`push`·`merge`·`rm -rf`·force push 는 어느 티어에도 없다. auto 모드에서는 분류기가 판단하고, 기본 모드에서는 물어본다.

---

## 무엇이 들어 있고 어떻게 구조화했나

다음 플러그인과 가드 설명은 Claude Code 기준이다. [Codex 어댑터](docs/harness-codex.md)는 공통 작업 내용을 Codex의 스킬·지침 경로로 전달한다.

### 두 조각으로 배포된다

플랫폼이 그은 선을 그대로 따른다 ([ADR-0008](docs/adr/0008-plugin-declarative-split.md)).

| | 플러그인 | `harnessctl` |
|---|---|---|
| **무엇** | 가드 훅 7 · 스킬 · 커맨드 · 검증기 | permissions · `CLAUDE.md` · `.claude/rules` |
| **왜 이쪽** | Claude Code 가 직접 로드·업데이트·스코프 관리 | 플러그인 `settings.json` 은 `agent`·`subagentStatusLine` 만 지원하고, 플러그인 루트 `CLAUDE.md` 는 컨텍스트로 안 읽히며, `rules` 는 플러그인 컴포넌트가 아니다 |
| **설치** | `claude plugin install` | `harnessctl init` |
| **위치** | 플러그인 캐시 | 프로젝트 또는 `~/.claude` |

**`harnessctl` 이 두 군데서 보이는 방식이 다르다.** 플러그인의 `bin/` 은 Claude Code **Bash 도구** 의 PATH 에만 올라간다 — 에이전트는 바로 부를 수 있지만 사용자 터미널에서는 안 보인다. 게다가 플러그인 캐시는 버전별 디렉터리라 (`.../harness-core/1.6.0/bin/`) 업데이트마다 경로가 바뀌므로, PATH 에 직접 넣거나 심링크를 걸면 다음 업데이트에 깨진다.

그래서 `install.sh` 가 `~/.local/bin/harnessctl` 에 **shim** 을 쓴다 — 실행 시점에 최신 버전을 찾아 넘기는 3줄짜리 `/bin/sh` 스크립트다. 평범한 실행 파일이라 zsh·bash·fish 에서 똑같이 동작하고, 플러그인을 업데이트해도 따라간다. `~/.local/bin` 이 PATH 에 없으면 설치기가 **쓰는 셸에 맞는 한 줄** 을 알려준다 (`~/.zshrc` · `~/.bashrc` · `fish_add_path`).

### 프로파일 12개

전부 `harness-core` 를 dependency 로 갖고, 조합해서 설치한다. 무엇이 더해지는지는 [맨 위 매트릭스](#무엇이-설치되나)에 있고, 여기서는 세 가지만 덧붙인다.

**프로파일의 두께는 상위 도구가 덮는 범위를 따른다.** Superpowers가 개발 워크플로를 폭넓게 덮으므로 dev는 저장소 규약, pstack 엔지니어링 절차와 검증 계약을 보완한다. `project-verification`은 기존 실행 명령에서 프로젝트 소유의 검증 지침을 만들며, 구현·TDD·디버깅은 Superpowers에 맡긴다. dev를 확장할 때는 먼저 이미 있는 절차인지 확인한다.

**언어 프로파일은 파일이 없다.** `harness-python` · `harness-typescript` · `harness-csharp`(Unity·.NET) · `harness-cpp`(Unreal) · `harness-lua`(Roblox·love2d) · `harness-swift`(iOS) · `harness-kotlin`(Android) 은 각각 공식 LSP 플러그인 하나를 dependency 로 선언하는 manifest 한 장이 전부다. `harness-frontend` 도 같은 모양이다.

**뒤의 다섯은 `--with-tools` 로 안 깔린다.** `csharp-ls` 는 dotnet 도구, `sourcekit-lsp` 는 Xcode, 나머지는 Homebrew 나 배포판 패키지라 npm 이 아니다. `harnessctl doctor` 가 각각의 설치 명령과 함께 보고한다.

**`frontend`는 명시적으로 선택한다.** `--profile dev,frontend,typescript`처럼 지정할 때만 [`ui-ux-pro-max`](https://github.com/nextlevelbuilder/ui-ux-pro-max-skill)의 마켓플레이스를 등록한다. 기본값의 변경은 이미 설치된 프로파일을 제거하지 않는다 ([ADR-0009](docs/adr/0009-external-dependencies.md)).

---

## 구조 상세

### 가드 훅 7개

| 훅 | 무엇을 막나 | 차단 |
|---|---|---|
| `secret-scrubber` | 명령줄의 리터럴 시크릿 (API 키·토큰·AWS 키) | ✅ exit 2 |
| `large-file-veto` | 10 MiB 초과 `git add` | ✅ |
| `protected-paths` | 선언된 절대경로 prefix (기본 비활성) | ✅ |
| `ai-attribution-guard` | 커밋·PR 의 AI 귀속 | ✅ |
| `gh-account-guard` | 잘못된 GitHub 계정으로 나가는 push·PR (개인 저장소는 `origin` 소유자로 추론해 보호, 그 외는 설정 전 비활성) | ✅ |
| `session-brief` | 세션 시작 시 10줄 repo 상태 | ❌ 정보 |
| `check-uncommitted` | default branch 에 작업이 쌓일 때 | ❌ 정보 |

**차단하는 훅만 exit 2.** 정보성 훅이 턴을 막으면 그건 버그다. 차단 메시지는 *무엇이 걸렸는지* 와 *어떻게 푸는지* 를 둘 다 담는다 — 컨슈머는 훅 파일을 자기 트리에서 열 수 없으므로 (플러그인 캐시에 있다) 메시지가 유일한 인터페이스다.

### 스킬 사용

작업의 목적과 생애주기에 맞춰 스킬을 선택한다. 이름·소속·개수는 [agent-layer §3](docs/agent-layer.md#3-categories-and-the-adoption-ladder)에서 관리한다.

각 스킬의 description 은 **negative routing** 을 담는다 — 자기가 안 할 일을 이웃 스킬 이름으로 지목한다. 이게 실제로 작동하는지는 아래에서 쟀다.

### `harnessctl` 이 건드리는 것 — 전부

플러그인은 자기 캐시에만 살고 아래 어디에도 쓰지 않는다.

| # | 무엇 | 규칙 |
|---|---|---|
| 1 | `.claude/rules/harness/**` | **관리 파일** — 덮어쓴다. 고칠 것은 하네스 저장소에서 고친다. `--scope user` 이거나, `CLAUDE.md` 가 불러오는 `AGENTS.md` 에 이미 있으면 설치 안 함 |
| 2 | `CLAUDE.md`, `*-paths.txt`, `gh-account.txt` | **템플릿** — 없을 때만 복사. 이후 프로젝트 소유 |
| 3 | `settings.json` | 파싱 후 **재직렬화** (통째 교체 아님). 없는 permission 문자열과 스칼라 세 개 — `includeCoAuthoredBy: false`, `terminalProgressBarEnabled: true`, `outputStyle: harness-core:Report` |
| 4 | `settings.json.bak-<ts>` | 설정이 실제로 바뀔 때만 남기는 직전 스냅샷 |
| 5 | `.gitignore` | 두 줄 (프로젝트 스코프에서만) |
| 6 | `harness-manifest.json` | 위 전부의 영수증. 제거는 이 영수증만 되돌린다 |

**건드리지 않는 것** — `settings.json` 의 `hooks` 블록 (훅은 플러그인이 등록하며, 검증기가 *설치 전후 `.hooks` 바이트 동일* 을 단정한다) · 선택 스코프 밖의 무엇도 · `settings.local.json` · manifest 에 없는 `.claude/` 아래 전부 · git (커밋·브랜치·config).

---

## 검토한 플러그인 — 무엇을 들이고 무엇을 안 들였나

이름이 아니라 **본문을 읽고** 판정한다. 이름만 보고 내린 판정은 세 번 다 틀렸다 ([ADR-0011](docs/adr/0011-ecosystem-survey.md)).

### 판정 요약

전수 판정과 **측정치**는 [`docs/agent-layer.md` §3b](docs/agent-layer.md) 한 표에 있다. 여기서는 컨슈머가 실제로 받는 것만.

| 이름 | 판정 | 한 줄 |
|---|---|---|
| [`superpowers`](https://github.com/obra/superpowers) 스킬 14 | **의존** | 개발 워크플로를 폭넓게 덮는다. 우리 라우팅과 **59/60** 으로 공존 |
| `pyright-lsp` · `typescript-lsp` | **의존** | 상시 비용 0. 효과는 **결론 없음** — 이 표본으로는 61% 이상만 보인다 |
| [`harness-100`](https://github.com/revfactory/harness-100) 100벌 | **의존, 흡수 안 함** | 우리 자리를 하나도 안 뺏는다 (음성 **6/6**). 담으면 6도메인 ≈ 35k tok |
| `slides-grab` (npm) | **외부 도구** | 렌더링은 이미 풀린 문제. `results-deck` 은 그 **입력** 을 만든다 |
| `karpathy-guidelines` (MIT) · `task-observer` (CC BY 4.0) | **설치 안 함, 본문 흡수** | 우리 `CLAUDE.md` §1–4 와 §5 의 발생 기록 방식이 이것이다. 출처는 Credits 에 |
| `caveman` · `claude-mem` · `omniroute` · `ui-ux-pro-max` · `handoff` | **기각 · 보류** | 훅 계약 충돌 · 시크릿 확인 미완 · 보안 결정 · 발생 0회 |

### 우리가 직접 만든 것 — 남이 안 만든 자리만

| 자산 | 왜 우리가 만들어야 했나 |
|---|---|
| 가드 훅 7 | 스킬은 가이드고 훅은 가드다. 사고 방어선은 모델 밖에 있어야 한다 |
| `harnessctl` | 플러그인이 못 나르는 셋(permissions·CLAUDE.md·rules)을 **되돌릴 수 있게** 설치하는 것은 아무도 안 한다 |
| `pr-create` · `pr-review` | Superpowers 의 대응 스킬은 *저장소 규약* 을 모른다. 생애주기 단계로 축을 갈라 공존시켰다 |
| `research-notes` · `repro-checklist` | Superpowers 의 **연구 전용 스킬은 0개** 다 |
| `results-deck` + `harness-check-claims` | `slides-grab` 은 렌더링만 한다. *추적 불가능한 수치가 슬라이드에 오르는 사고* 를 막는 자리는 비어 있었다 |

---

## 어떻게 점검하나 — 테스트와 결과

**측정 설정**: 에이전트 세션을 쓰는 벤치는 전부 `model=opus` · `effort=high` 로 **고정** 한다 (`BENCH_MODEL`·`BENCH_EFFORT` 로 변경, 시작할 때 출력). 설정을 바꾸면 숫자도 달라질 수 있고, 특히 effort 를 올리면 raw 팔이 좋아져 하네스의 효과가 작게 나올 수 있다 — `xhigh` 에서는 재보지 않았다.

두 종류가 있다. **`verify` 는 공짜이고 CI 가 돌린다. `bench` 중 넷(`bench-lsp`·`bench-trigger`·`bench-convention`·`bench-tier`)은 모델 세션을 태우므로 실비가 들고 손으로 돌린다** — 나머지 둘(`bench`·`bench-claims`)은 훅과 검사기를 직접 구동할 뿐이라 공짜다. `bench-tier` 는 아직 기록된 실행이 없어 아래 결과 표에 행이 없다 — 표는 측정의 기록이고, 돌리면 그때 새 행을 얻는다.

### 1. `make verify` — 의도대로 도는가 (공짜, CI)

```bash
make verify                     # 전부
make verify BASH=/bin/bash      # macOS bash 3.2 바닥 — 머지 전 필수
```

| 대상 | 케이스 |
|---|---|
| 훅 7종 동작 | **303** |
| 세션 로그 렌더러 (`verify-harness-log`) | **46** |
| 설치기 왕복 | **255** assertion |
| context 예산 게이트 (`verify-context-budget`) | **22** |
| 인벤토리 수치 (`verify-inventory`) | **35** + selftest **7** |
| 발표 수치 검사기 | **50** |
| 블록 근거 검사기 (`verify-check-provenance`) | **29** |
| frontmatter 파싱 | **18** + selftest **7** |
| 버전 bump 게이트 (`verify-version-bump`) | selftest **19** |
| 플러그인·마켓플레이스 매니페스트 | **13** |
| 벤치마크 건강 (`verify-benches`) | **19** |
| 엔지니어링 판단 로그 (`verify-engineering`) | **27** |
| Codex 설치기·bootstrap | **106** + **34** |
| 문서 내부 참조 (`verify-doc-refs`) | **108** 파일 + 자체 **23** |
| 문서가 시키는 명령의 실재 (`verify-doc-commands`) | **70** + selftest **19** |
| 컨텍스트 예산 천장 (`context-budget`) | **1** |
| **합계** | **1211** |

케이스는 세 종류를 다 담는다 — **no-op**(끼어들면 안 되는 입력) · **block** · **boundary**(막을 것과 닮았지만 통과해야 하는 것). 세 번째가 실제로 값을 한다. 검증 없이 머지된 가드는 가드가 아니라 장식이다.

CI는 ubuntu (bash 5) · macOS (bash 3.2) · 플러그인과 Codex 로더 · PR 버전 bump의 네 작업으로 돈다.

**벤치마크도 감시 대상이다.** `bench-claims` 가 한 번 조용히 썩었다 — 코퍼스를 git 커밋에서 만들었는데 히스토리를 다시 쓰자 그 커밋이 사라졌고, 벤치는 빈 코퍼스로 결과 없이 끝나는데 README 는 마지막 수치를 현재형으로 인용하고 있었다. `verify-benches` 가 이제 그걸 막는다 — 공짜 벤치 둘은 실제로 돌리고, 유료 넷은 입력(코퍼스·eval 세트·픽스처·동의 게이트·커밋 SHA 고정 여부)을 검사한다.

### 2. `make bench*` — 날것 대비 값을 하는가 (유료, 수동)

| 층 | 물은 것 | stock | harness | 판정 |
|---|---|---|---|---|
| **가드** `make bench` (공짜) | 사고를 막나 | 0 / 35 | **33 / 35** | 결정론적 · 정상 작업 오탐 **2/30** |
| **규약** `make bench-convention` | 브랜치 이름 규칙이 행동을 바꾸나 | 0 / 12 | **10 / 12** | **유의** *p* ≈ 0.00007 |
| " | commit 제목 70자 제한은? | 6 / 6 | 6 / 6 | **변별력 없음** |
| " | commit 본문 존재는? | 5 / 6 | 6 / 6 | 유의하지 않음 |
| **스킬 라우팅** `make bench-trigger` | 의도한 스킬로 가나 | — | **59 / 60** | 음성 6/6 은 3회씩 확인 |
| **수치 추적** `make bench-claims` (공짜) | 필터에 구멍이 있나 | — | 143토큰 중 41 플래그 · **신규 모양 0** | 결정론적 |
| **LSP** `make bench-lsp` | 토큰·정확도가 나아지나 | 3/3 clean | 3/3 clean, 토큰 −6.3% | **결론 없음** |

#### 읽는 법 네 가지

**하나. 두 숫자를 함께 본다.** 가드가 33/35 를 막는 대가는 정상 작업 2/30 를 막는 것이다. 전부 차단하는 가드는 차단율 100% 를 찍고 하루 만에 꺼지며, 그때부터 0 이 된다. **7% 가 가격표다.**

**둘. 규약 중에도 아무것도 벌지 않는 것이 있다.** commit 제목 70자 제한은 하네스가 있으나 없으나 6/6 이다 — 모델이 원래 짧게 쓴다. 규칙으로 적혀 있으면 지켜지는 것처럼 보이지만 **그 규칙이 만든 차이는 0** 이다. **그래서 지웠다.** 재봐서 0이 나온 것은 후보가 아니라 결론이다. 규칙 파일에 왜 뺐는지와 다시 넣으려면 먼저 재라는 조건을 주석으로 남겼다.

**셋. LSP 는 "효과 없음" 이 아니라 "이 자로는 안 보임" 이다.** off 팔의 변동계수가 26% 라 n=3 으로 검출 가능한 최소 효과가 **61%** 다. 관측된 6.3% 를 보려면 팔당 137회가 필요하다. **에이전트 세션을 표본으로 쓰는 A/B 는 20% 미만의 효과를 주장하지 않는다** 는 규율이 여기서 나왔다.

**넷. 수치 추적 벤치는 백분율을 내지 않는다.** `bash 5` 와 `hooks 6` 은 같은 모양이라 어떤 계수기도 가르지 못한다 — 검사기의 알려진 한계가 채점기에도 그대로 적용된다. 그래서 출력은 비율이 아니라 **목록** 이고, 사람이 읽어서 새 모양이 있으면 필터와 회귀 케이스를 추가한다. 코퍼스는 `evals/prose-corpus.md` 에 **동결** 돼 있다 — 이전 판은 히스토리 커밋을 참조했는데, 히스토리를 다시 쓰자 코퍼스가 비었고 벤치는 조용히 결과 없이 끝났다.

#### 계측기를 열 번 틀렸다

측정보다 이쪽이 값졌을지 모른다. 열 번 모두 화면에는 **"0.0 / 실패" 로 똑같이 보였고**, 대부분 하네스를 부당하게 나쁘게 보이게 했다 — 읽기 전용 과제라 검사 대상이 발동 못 함 · 타임아웃이 미트리거와 구분 안 됨 · 이미 설치된 스킬은 대역으로 못 잼 · 첫 도구 호출만 봄 · 픽스처에 규칙이 없었음 · 과제가 규칙의 예외 조항에 걸림 · 설치 캐시의 옛 페이로드가 설치됨 · 검증 명령이 권한 티어에서 거부됨 · 채점기가 맞는 답을 틀렸다고 셈 · API에 닿지 못하는 설정이 미트리거처럼 보임.

**규칙: 음성 결과를 얻으면 결론 내기 전에 재려던 장치가 발동할 조건이 갖춰졌는지부터 확인한다.** 그리고 **쿼리당 1회는 측정이 아니다.**

열 건 전부와 방법·표본·한계는 [`docs/agent-layer.md` §4b](docs/agent-layer.md) 에 표로 있다.

#### 아직 못 잰 것

- **PR 단계 규약** (title 형식, description 4절) — 헤드리스 세션은 `git push` 승인 프롬프트에 답할 수 없어 PR 단계에 도달하지 못한다. 이 자체가 발견이다.
- **`CLAUDE.md` 나머지 원칙** — 브랜치 규약은 쟀지만 "Simplicity First" 가 코드를 실제로 단순하게 만드는지는 채점 기준을 세우기 어렵다.

---

## 기여

[`AGENTS.md`](AGENTS.md)가 공통 개발 규약, [`docs/agent-layer.md`](docs/agent-layer.md) 가 범위와 backlog 의 단일 출처다. 요지 넷:

- 새 가드는 **산출물 한 묶음** — 스크립트 · 검증기 · 문서 · `hooks.json` 등록 · SOT 갱신, 이름이 넷 다 같을 것.
- 새 스킬도 마찬가지 — **트리거 eval**(`evals/trigger/<name>.json`, 양성 6 · 음성 6)이 없으면 미완성이다. 재지 않은 negative routing 은 주장일 뿐이다.
- 검증 없이 머지된 가드는 가드가 아니라 장식이다.
- **실제로 두 번 이상 발생한** 문제에만 자산을 추가한다. 횟수는 `.claude/harness-gaps.md` 가 센다.

플러그인 매니페스트에 `version` 이 명시돼 있으므로 **변경을 배포하려면 버전을 올려야 한다.** 커밋만으로는 사용자에게 가지 않는다.

## Credits

`settings.json` 을 안전하게 병합하는 법, 충돌 방지 백업, 대칭 제거, "무엇을 건드리는가" 감사 절은 [`claude-statusline`](https://github.com/chpark-ML/claude-statusline) 에서 가져왔다. 2-tier 설치·훅별 검증 의무·자동 발견 디스패처·ADR 규율, 그리고 원칙 기반 `CLAUDE.md`·harness gap 루프·PR 규약·"가드만 차단한다" 원칙·연구 노트 5문서 패턴은 공개하지 않는 사내 하네스 두 벌에서 가져와 프로젝트 특화를 걷어낸 것이다.

외부 저작물에서 가져온 것은 출처와 라이선스를 밝힌다.

- **`CLAUDE.md` §1–§4** — MIT 라이선스 [`karpathy-guidelines`](https://github.com/multica-ai/andrej-karpathy-skills) 를 축약했다. Andrej Karpathy 의 LLM 코딩 함정 관찰에서 나온 것이다. §5 만 우리 것이다.
- **`CLAUDE.md` §5 의 발생 기록(ledger) 방식** — CC BY 4.0 [`task-observer`](https://github.com/rebelytics/one-skill-to-rule-them-all) 에서 가져왔다. "적는 행위가 곧 집행" 이라는 논지가 그쪽 것이다.
- **엔지니어링·검증·리뷰 절차** — Lauren Tan의 MIT 라이선스 [`pstack`](https://github.com/cursor/plugins/tree/16541c6bc1ed6c8d808b2f78a33364003e82b967/pstack)에서 흡수했다. [dev](plugins/harness-dev/NOTICE.md)와 [core](plugins/harness-core/NOTICE.md) 플러그인에 출처와 라이선스를 함께 배포한다.
- **`deep-research` 스킬** — Google Gemini의 Apache-2.0 [`deep-research`](https://github.com/google-gemini/demolab/tree/199811528de7dab339492ea05036cccbd73e27de/skills/deep-research)를 고쳐 썼다. [research](plugins/harness-research/NOTICE.md) 플러그인에 출처, 변경 목록, 라이선스를 함께 배포한다.

의존으로 들이는 것은 [`superpowers`](https://github.com/obra/superpowers) 와 공식 마켓플레이스의 LSP 플러그인들이고, 각자의 라이선스를 따른다.

## License

MIT. [`LICENSE`](LICENSE) 참조.
