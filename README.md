# Pair Programming Skills (`pp-*`)

개발자와 AI 에이전트가 호흡을 맞추며 기획(Specify) → 설계(Architect)까지 단계적으로 진행하는 Pair Programming 스킬 모음입니다.

## 포함된 스킬

| 스킬 | 버전 | 설명 |
| --- | --- | --- |
| [`pp-specify`](./skills/pp-specify/README.md) | `0.1.0` | 모호한 요구사항을 소크라틱 인터뷰로 명확화하고 `specs/`에 기록 |
| [`pp-architect`](./skills/pp-architect/README.md) | `0.1.0` | 확정된 spec을 기반으로 구현 설계 및 실현 가능성을 검증하여 `designs/`에 기록 |
| [`pp-plan`](./skills/pp-plan/README.md) | `0.1.1` | `pp-specify`와 `pp-architect`를 조합해 기획부터 설계까지 일괄 수행 |

## 설치 및 관리

Node.js나 별도 패키지 매니저 없이 `curl`만으로 설치·업데이트·삭제할 수 있습니다.

### 대화형 매니저 실행 (추천)

하네스(Claude Code, Gemini/Antigravity, Codex, Cursor 등)를 선택하고, 현재 설치 여부와 최신 버전을 확인하며 설치/업데이트/삭제를 진행합니다.

```sh
curl -fsSL https://raw.githubusercontent.com/kkskcs/pair-programming-skills/main/install.sh | sh
```

### 원라이너 설치 / 관리

```sh
# Claude Code에 전체 스킬 설치/업데이트
curl -fsSL https://raw.githubusercontent.com/kkskcs/pair-programming-skills/main/install.sh | sh -s -- --claude --all

# 특정 스킬만 선택 설치 (예: Antigravity)
curl -fsSL https://raw.githubusercontent.com/kkskcs/pair-programming-skills/main/install.sh | sh -s -- --agy pp-specify pp-architect

# 임의 경로에 설치 (예: 프로젝트 로컬 .agents/skills)
curl -fsSL https://raw.githubusercontent.com/kkskcs/pair-programming-skills/main/install.sh | sh -s -- --target ./.agents/skills --all

# 지원 종료/제거된 pp-* 스킬 정리
curl -fsSL https://raw.githubusercontent.com/kkskcs/pair-programming-skills/main/install.sh | sh -s -- --claude --clean
```

### 지원 하네스

| 옵션 | 하네스 | 설치 경로 |
| --- | --- | --- |
| `--agy` | Antigravity (`agy`) | `~/.gemini/config/skills` |
| `--claude` | Claude Code | `~/.claude/skills` |
| `--codex` | Codex | `~/.codex/skills` |
| `--cursor` | Cursor | `~/.cursor/skills` |
| `--copilot` | GitHub Copilot | `~/.copilot/skills` |
| `--kiro` | Kiro | `~/.kiro/skills` |
| `--cline` | Cline | `~/.cline/skills` |
| `--kimi` | Kimi Code | `~/.kimi-code/skills` |
| `--pi` | Pi | `~/.agents/skills` |
| `--opencode` | OpenCode | `~/.agents/skills` |
| `--agents` | Shared (`.agents`) | `~/.agents/skills` |
| `--target <dir>` | 사용자 지정 경로 | `<dir>` |

### 로컬 클론에서 사용

```sh
git clone https://github.com/kkskcs/pair-programming-skills.git
cd pair-programming-skills
./install.sh
```

로컬 개발 중에는 `--link` 옵션을 붙이면 복사 대신 심볼릭 링크로 연결됩니다 (`./install.sh --claude --link --all`).
