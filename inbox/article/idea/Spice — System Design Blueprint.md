# Spice — System Design Blueprint

Oct 22, 2026 · @Sefat Anam

## Overview

Spice is a local-first personal command center where AI does the work and you come out sharper. It watches your Claude Code sessions, GitHub repos and notes, turns shipped work into lessons, and feeds your growing knowledge back into every future AI session.

**Tagline:** AI does the work. You get sharper.

**North star metric:** understanding gained per shipped task, not tasks completed. Every feature is judged by whether it keeps you cognitively engaged while AI handles execution.

**Why this matters:** Anthropic's January 2026 randomized study found developers learning a new library with AI scored about 50% on a mastery quiz versus about 67% without it, but engaged interaction patterns scored 65–86% ([Anthropic research](https://www.anthropic.com/research/AI-assistance-coding-skills)). Spice is built to keep you in the engaged pattern.

### Design principles

1. **Learning over output.** Delegate what you have mastered; learn what you have not. Spice knows the difference from your knowledge graph.
2. **Git is the source of truth.** Every note, ship log and skill is a plain markdown file in your private Spice Brain repo. Databases are rebuildable indexes.
3. **Local first, zero spinners.** Runs on your machine in Docker. UI reads from a local cache and updates within one frame.
4. **Capture is automatic, reflection is deliberate.** Hooks record everything silently; Spice asks for two minutes of your thinking at the right moment (after you ship).
5. **Your experience compounds.** Decisions, gotchas and workflows become context and portable skills that every AI tool you use can read.
6. **Nothing risky without a nod.** Tiered approvals for anything that writes to GitHub, Slack or your files.
7. **Built by hand.** No component library. Every component is custom, square-edged and orange, so the app looks like nothing else.

## Services and stack

Spice is one TypeScript monorepo (pnpm + Turborepo) that runs as five Docker services, one shared brain volume, and Ollama on the host. One language from the UI to the agents keeps a solo build manageable.

| Service | Responsibility | Tech | Rejected alternative |
| --- | --- | --- | --- |
| `spice-web` | The UI: Core view, Chronicle, Learn, Review Studio, Graph, Agents | Vite + React 19 + TanStack Router, hand-written CSS, Motion, React Three Fiber for the graph | Next.js (SSR adds nothing for a local single-user app) |
| `spice-core` | API, WebSocket streams, hook receiver, approval gate, audit log, MCP client hub, MCP server for Claude Code | Node + Hono, Mastra runtime on Vercel AI SDK 7 | Python backend (splits the codebase in two) |
| `spice-worker` | Background jobs: transcript distilling, ship detection, flashcards, weekly review, skill mining, git sync | Mastra workflows + schedules on Postgres | Temporal (too heavy for one user) |
| `postgres` | App state, edges table for the graph, pgvector embeddings, Mastra memory | Postgres 17 + pgvector | Neo4j (a second database to run) |
| `zero-cache` | Syncs Postgres to the browser's local cache for instant UI | Rocicorp Zero | Polling REST (adds latency everywhere) |
| `spice-brain` volume | The cloned Spice Brain git repo, mounted read-write into core and worker | git + markdown | Notes only in the database (not portable) |
| Ollama (host) | Local models for distilling, embeddings and private notes | Ollama, reached at `host.docker.internal:11434` | Ollama in Docker (no GPU on macOS) |

**Model roles, not model names.** Config maps each role to a provider so models can change without code changes:

| Role | Default provider | Used for |
| --- | --- | --- |
| `deep` | Claude | Ship logs, after-ship questions, code review, skill drafts, weekly review |
| `fast` | Gemini Flash-class | Triage, summaries, CI failure explanations, voice |
| `local` | Ollama (Qwen/Llama-class) | First-pass transcript distilling, embeddings, anything marked private |
| `code` | Claude Agent SDK | Sandboxed coding tasks that open PRs |

Rule: raw transcripts and code only ever go to `local` unless you approve otherwise. Cloud models see distilled, scrubbed summaries.

## Data model

The Spice Brain repo holds everything you would want to keep forever; Postgres holds indexes and live state that can be rebuilt from the repo plus GitHub.

### Spice Brain repo (private GitHub repo)

```
spice-brain/
  projects/<repo>/
    index.md                       project overview, stack, links
    ship-log/2026-10-22-pr-123-auth-refactor.md
    decisions/0007-use-pkce.md     ADR-style decisions
    gotchas.md                     traps you hit, injected into future sessions
  sessions/2026/10/<session-id>.md distilled session notes (no raw transcript)
  learnings/
    concepts/oauth-pkce.md         one note per concept, [[wikilinks]]
    checks/2026-10-22-pr-123.md    your after-ship answers
    cards/oauth-pkce.yaml          flashcards + review schedule
  skills/<skill-name>/SKILL.md     your Agent Skills, synced to ~/.claude/skills
  daily/2026-10-22.md              auto-journal
  weekly/2026-W43.md               growth review
```

### Note frontmatter

```yaml
---
type: ship-log            # ship-log | session | concept | decision | check | skill
project: spice
repo: you/spice
pr: 123
sessions: [a1b2c3, d4e5f6]
concepts: [oauth-pkce, zero-sync]
mode: learn               # learn | delegate
understanding: 0.7        # from the after-ship check, 0-1
created: 2026-10-22
---
```

### Postgres tables

| Table | Key columns | Purpose |
| --- | --- | --- |
| `sessions` | id, repo, branch, cwd, started\_at, ended\_at, mode, transcript\_path, distilled\_at | One row per Claude Code session |
| `ships` | id, repo, pr\_number, merged\_at, head\_sha, ship\_log\_path | One row per merged PR or push to main |
| `session_ships` | session\_id, ship\_id | Links sessions to what they shipped |
| `concepts` | slug, title, strength (0-1), last\_seen, last\_reviewed | The skill radar |
| `concept_events` | concept\_slug, kind (used, asked, corrected, explained, delegated), source\_id, at | Evidence behind each strength score |
| `checks` | ship\_id, question, answer, grade, concept\_slug | After-ship answers and grades |
| `cards` | id, concept\_slug, front, back, due\_at, stability, difficulty | Spaced-repetition state |
| `notes` | path, type, title, frontmatter (jsonb), body\_hash, embedding (vector) | Index of every brain file |
| `edges` | src\_path, dst\_path, kind (link, concept, shipped-in, decided-in) | The knowledge graph |
| `skills` | name, path, source (mined, manual), status (draft, active), uses | Skill Forge state |
| `tasks`, `approvals`, `audit_log` |  | Agent work and every tool call it made |

Understanding debt for a concept = how often it appears in shipped code minus the evidence that you engaged with it (asked, explained, edited, answered checks).

## Chronicle: from session to ship log

Chronicle records every Claude Code session silently and writes the real note only when the work ships, so notes describe finished work instead of half-done experiments.

### Hook configuration

Claude Code hooks can POST event JSON to a URL, so Spice only needs to listen on localhost. Each event carries `session_id`, `transcript_path` and `cwd` ([hooks reference](https://code.claude.com/docs/en/hooks)).

```json
// ~/.claude/settings.json
{
  "hooks": {
    "SessionStart": [{ "hooks": [{ "type": "command", "command": "spice-context" }] }],
    "SessionEnd":   [{ "hooks": [{ "type": "http", "url": "http://localhost:7777/hooks/session-end", "timeout": 5 }] }],
    "Stop":         [{ "hooks": [{ "type": "http", "url": "http://localhost:7777/hooks/turn", "timeout": 3 }] }]
  }
}
```

- `spice-context` is a tiny CLI that asks spice-core for this repo's memory and prints it. SessionStart adds plain stdout to Claude's context, and can also set `reloadSkills` after syncing skills.
- SessionEnd hooks share a 1.5-second budget by default, so the endpoint only queues the event and returns. The worker reads the transcript afterward.
- The transcript file is written asynchronously, so the worker waits a few seconds before reading it.
- `~/.claude/projects` is mounted read-only into the worker for a one-time backfill of past sessions.

### Pipeline

1. **Record.** On SessionEnd, core stores the session row with repo, branch (from `git rev-parse` in `cwd`), time and transcript path.
2. **Distill.** The worker sends the transcript through a secret scrubber, then the `local` model writes a session note: goal, what changed, questions you asked, errors hit, corrections Claude made, concepts touched.
3. **Track concepts.** Each concept touched becomes a `concept_events` row (used, asked, corrected, delegated), which updates the skill radar.
4. **Detect the ship.** Every few minutes the worker polls GitHub for merged PRs and pushes to main on repos with recent sessions (no public webhook needed when running locally). It links sessions to the ship by repo, branch and time window.
5. **Write the ship log.** The `deep` model combines the linked session notes, PR description and diff stats into one ship-log note: what you built, why, key decisions, problems, and what was new to you.
6. **Ask the after-ship check.** Spice raises a notification with two or three questions about your own change (see Learning engine).
7. **Commit.** New and changed files are committed to Spice Brain in a batch and pushed.

## Learning engine

The learning engine is Spice's core: it decides when you should delegate, asks you to think at the moment it matters most, and keeps an honest record of what you actually understand.

| Feature | Trigger | What happens | Data it writes |
| --- | --- | --- | --- |
| Delegate / Learn mode | SessionStart | If the repo's concepts are strong, Delegate: Claude just works. If a weak or new concept is likely, Learn: the hook tells Claude to explain reasoning, ask you to predict before acting, and leave key pieces for you to write. You can override with `/spice learn` or `/spice delegate`. | `sessions.mode` |
| After-ship check | Ship detected | Two or three questions about your own change ("Why does this fix work?", "What breaks if X changes?"). The `deep` model grades your answer and explains gaps. About 2 minutes. | `checks`, concept strength |
| Understanding debt | Nightly | Concepts that appear in shipped code but have little evidence of engagement are flagged and ranked. Shown as a meter on the home screen. | `concepts.strength`, debt score |
| Guess first | CI failure, bug, PR review | Spice hides its explanation for a moment and asks for your guess. In Review Studio you review AI-written code before seeing Spice's review, then compare. | `concept_events` (kind: predicted) |
| Flashcards | After each ship and check | Cards built from your real bugs and decisions, scheduled with the FSRS spaced-repetition algorithm (`ts-fsrs`). Five-minute daily review. | `cards` |
| Weekly growth review | Sunday | What you learned, what you only delegated, which debts grew, one deep-dive to do next week with sources. | `weekly/2026-Wxx.md` |
| Explain-back | On demand | Pick any ship log; Spice asks you to explain it as if teaching, then critiques the explanation. | `checks` |

### How concept strength is scored

Strength starts at 0.2 when a concept first appears and moves with evidence:

- Up: you answered a check well, predicted correctly, explained it unprompted, wrote the code yourself, reviewed cards on time.
- Down: Claude corrected you on it, you asked the same question again, you delegated it in a session, cards lapsed.
- Decay: slow decay without use, so old skills resurface for review.

The weights are a starting guess and should be tuned after a month of real data.

## Agent brain, skills and memory

One Mastra runtime hosts every agent; MCP is the only way agents reach outside tools, and Spice is itself an MCP server so Claude Code can read your memory.

### Memory flowing back into Claude Code

- **At session start:** `spice-context` returns the repo's `gotchas.md`, the last three ship logs, active decisions, and your weak concepts for that repo. Capped at about 2,000 tokens so it never crowds the context.
- **During a session:** the Spice MCP server exposes `search_notes`, `get_project_memory`, `get_concept`, `log_learning` and `create_task`. Claude can look things up or record a lesson when you say so.

### Skill Forge

1. **Mine.** Weekly, the worker clusters similar prompts and tool sequences across sessions (embeddings + `local` model). A pattern seen three or more times becomes a candidate.
2. **Draft.** The `deep` model writes a `SKILL.md` in the open Agent Skills format: name, description, steps, and references to your own gotchas.
3. **Review.** You edit and approve it in Spice. Nothing is activated without approval.
4. **Publish.** Approved skills are committed to `skills/` in Spice Brain and synced to `~/.claude/skills`. The SessionStart hook pulls the latest and sets `reloadSkills`. Other tools that read Agent Skills can point at the same folder.
5. **Measure.** Spice counts how often each skill is used and whether sessions using it ship faster or with fewer corrections.

### Council

For big decisions, `/council` sends the question to Claude, Gemini and a local model in parallel. Each ranks the others' anonymized answers, then a rotating chairman writes the synthesis, with an Agree / Clash / Blind spots panel. A council turn costs roughly 3–5 normal turns, so it is always explicit.

### Approval tiers

| Tier | Examples | Approval |
| --- | --- | --- |
| Green | Read repos, search notes, summarize | Automatic |
| Amber | Comment on a PR, add a label, draft a PR, write a note | One tap |
| Red | Merge, delete, send a Slack message as you, run a workflow, spend over the daily budget | Passkey re-auth |

Every tool call lands in `audit_log`. An agent run that has read untrusted text (issue bodies, PR descriptions, Slack messages) cannot hold Red-tier tools in the same run.

## GitHub and Review Studio

Spice talks to GitHub two ways: the UI uses Octokit directly for fast, predictable reads, and agents use the official GitHub MCP server with only the toolsets each task needs.

### Auth and limits

- A GitHub App installed on your personal account, not a personal access token. Installation tokens start at 5,000 requests/hour and rise with repo count ([rate limits](https://docs.github.com/en/rest/using-the-rest-api/rate-limits-for-the-rest-api)).
- Locally there is no public URL, so Spice polls with ETag caching (unchanged responses don't count against the limit). Webhooks can be added later through a tunnel.
- The GitHub MCP server loads `context, repos, issues, pull_requests, users` by default; enable `actions` for workflow runs and job logs.

### What Spice shows

- PR queue: yours, review requested, stale.
- Issues across repos, with "Assign to Spice" for sandboxed coding tasks.
- Actions runs with job logs and "Explain this failure" (guess-first applies).

### Review Studio flow

1. Fetch the PR's files and diff; render with a custom diff viewer (see Frontend) pinned to the head SHA.
2. **Guess first:** you review before any AI comments are shown.
3. Select one line or a range; a comment box anchors to the selection. Spice maps it to GitHub's model: `path`, `line` (last line), `side` (RIGHT for added or context lines, LEFT for removed), and `start_line` + `start_side` for ranges.
4. Optional suggestion: wrap replacement code in a ```` ```suggestion ```` block; the selected range must equal the lines replaced.
5. Drafts are saved locally so they survive reloads and show on your phone.
6. **Compare:** reveal Spice's AI review as ghost comments. Accept, edit or discard each; misses you caught or Spice caught become concept evidence.
7. **Submit once:** `POST /repos/{owner}/{repo}/pulls/{n}/reviews` with `event` (COMMENT, APPROVE or REQUEST\_CHANGES) and all comments in `comments[]`. One review, one notification ([reviews API](https://docs.github.com/en/rest/pulls/reviews)).

Edge cases: comments must sit inside diff hunks; if the PR gets new commits, re-fetch and re-anchor drafts; file-level comments use the single-comment endpoint.

## Slack and Teams

Slack comes in Phase 2 and is simple; Teams waits for Phase 3 because of Microsoft's app registration and tenant consent.

|  | Slack | Microsoft Teams |
| --- | --- | --- |
| Read and send | Official Slack MCP server (OAuth, search, threads, send) | Microsoft Graph with delegated permissions |
| Live events | Bolt app in Socket Mode: no public URL, fits a local setup | Teams SDK bot; needs Entra app registration and Azure Bot resource |
| Main blocker | None significant | Tenant admin consent on a work account |
| Learning angle | Star a thread to save it as a note linked to a project or concept | Same, once connected |
| Approval | Sending as you is Red tier | Same |

## Frontend and design language

Spice's look is warm black, one hot orange, square corners and hairline structure, built entirely from custom components with no UI library. The full token set and live component previews live in the Spice design system artifact.

### Rules for "no component library"

- **Allowed:** headless utilities that render nothing on their own: Shiki (syntax highlighting), `@tanstack/react-virtual` (virtualized lists), Motion (animation), React Three Fiber (3D graph), `ts-fsrs` (scheduling).
- **Not allowed:** any package that ships styled or unstyled UI components (shadcn, Radix, MUI, Mantine, Headless UI, React Aria components).
- **Native first:** `<dialog>` for modals, the Popover API for menus and tooltips, `:focus-visible` for focus. Spice writes its own hooks for focus trapping, roving tabindex, typeahead and positioning.
- **Styling:** CSS custom properties for tokens, CSS Modules per component, no Tailwind. Every component accepts only token-based props (`tone`, `size`), never raw colors.

### Visual language

| Element | Rule |
| --- | --- |
| Base | Warm near-black `#0B0A09`, surfaces step up `#141210` and `#1C1916`; light theme on warm paper `#F7F3EE` |
| Accent | Spice orange `#FF6A00`, hover `#FF8A33`, pressed `#E05500`. At most about 10% of any screen. Means: action, active, or "Spice is speaking" |
| Status | Needs you: amber `#FFB020`. Good: mint `#3DDC97`. Broken: crimson `#FF3355` (kept clearly apart from orange) |
| Corners | Radius 0. Signature: an 8px chamfered corner (clip-path) on primary buttons and key panels |
| Structure | 1px hairlines `#2A2622`, no drop shadows, depth by surface steps; faint 24px grid backdrop at 3% |
| Type | Space Grotesk for UI and display; JetBrains Mono for data, code and labels. Scale 11 / 12 / 13 / 14 / 16 / 20 / 28 / 40 / 56 |
| Labels | Mono, uppercase, 11px, letter-spacing 0.08em, dim text |
| Spacing | 4px grid; panel padding 16 or 24 |
| Focus | 2px orange outline, 2px offset, plus corner brackets on panels |
| Motion | 120 / 180 / 280 ms, ease `cubic-bezier(0.2, 0.8, 0.2, 1)`, no bounce; respects reduced motion |
| Progress | Segmented blocks, never rounded bars |

### Custom component inventory

- **Primitives:** Button (primary, ghost, danger; notched), IconButton, Kbd, Input, TextArea, Select (own listbox), Checkbox (square), Toggle, Tabs, Chip, Badge.
- **Structure:** Panel (header strip + corner brackets), Rail (left nav), CommandBar, Split, DataTable, Dialog, Popover, Tooltip, Toast.
- **Spice-specific:** UnderstandingMeter (segmented), DebtGauge, ConceptChip, ShipLogCard, CheckPrompt (after-ship question), FlashCard, ApprovalCard, AgentStream (live terminal tail), SkillCard, SkillRadar (SVG), Sparkline (SVG), Timeline.
- **Heavy:** DiffView (own diff parser + Shiki + virtualization + line and range selection + anchored comments), CommandPalette (`⌘K`, fuzzy search, actions), KnowledgeGraph (R3F, 2D fallback on mobile).

### Screens

| Screen | Purpose |
| --- | --- |
| Core | Home: today's ships, understanding debt, Needs-you stack, active agents, flashcards due |
| Chronicle | Timeline of sessions and ship logs per project |
| Learn | Concept radar, debt list, after-ship checks, flashcard review, weekly review |
| Review Studio | Guess-first PR review and batched submit |
| Graph | Knowledge graph of projects, concepts, decisions and skills |
| Forge | Skill drafts, active skills, usage |
| Agents | Running tasks, approvals, traces, cost |
| Brain | Notes editor and search |

Layout: 56px icon rail on the left, command bar on top, 12-column main grid, and a Needs-you drawer on the right. Keyboard first: every action reachable from `⌘K`.

### Desktop and mobile later

The web app is a single-page app, so the same build runs inside a Tauri 2 shell for desktop (global hotkey, tray) and later mobile. Until then it installs as a PWA.

## Local deployment, sync and security

Spice runs with one `docker compose up` on your machine; the only things that leave it are API calls to model providers, GitHub, and pushes to your private Spice Brain repo.

```yaml
# docker-compose.yml (sketch)
services:
  postgres:
    image: pgvector/pgvector:pg17
    volumes: [pgdata:/var/lib/postgresql/data]
  zero-cache:
    image: rocicorp/zero        # pin a version
    depends_on: [postgres]
  spice-core:
    build: ./apps/core
    ports: ["127.0.0.1:7777:7777"]          # hooks + API, localhost only
    volumes:
      - brain:/brain                        # Spice Brain git checkout
      - ~/.claude/projects:/claude-projects:ro
    environment:
      OLLAMA_URL: http://host.docker.internal:11434
    env_file: .env.secrets                  # encrypted at rest with age/SOPS
  spice-worker:
    build: ./apps/worker
    volumes: [brain:/brain, ~/.claude/projects:/claude-projects:ro]
  spice-web:
    build: ./apps/web
    ports: ["127.0.0.1:5173:80"]
volumes: { pgdata: {}, brain: {} }
```

### Sync

- On start, the worker pulls Spice Brain. Changes are committed in batches (on ship, or every 15 minutes if something changed) and pushed.
- Files are named by date, session or concept, so two machines rarely edit the same file. Conflicts in a concept note are merged by the `local` model and shown to you before pushing.
- Postgres can be rebuilt any time with `spice reindex`, which re-reads the repo and re-embeds notes.

### Security and privacy

- Ports bind to `127.0.0.1` only. Remote access later through Tailscale, never a public port.
- Secret scrubbing (gitleaks rules plus `.env`-style patterns) runs before any text reaches a cloud model or a commit.
- Raw transcripts never leave your machine; only distilled notes are committed. A `private: true` flag in frontmatter keeps a note local-only.
- API keys live only in core's environment, never in the browser or in agent context.
- Coding agents run in disposable containers with no host mounts and network limited to GitHub and package registries.
- Passkey login even on localhost, so a stray browser tab can't act as you.

## Performance budgets

These are targets to measure against from week one, at p95 on your own laptop, not guarantees.

| Interaction | Budget | How |
| --- | --- | --- |
| Navigate between screens | < 50 ms | SPA routes, data already in the Zero local cache |
| Open `⌘K` and see results | < 30 ms | In-memory fuzzy index of notes, repos, actions |
| Local data change reaches UI | 1 frame (\~16 ms) | Zero local mutation, synced in background |
| First streamed AI token | < 800 ms (cloud), < 300 ms (local small model) | WebSocket streaming, no buffering |
| SessionEnd hook response | < 100 ms | Queue and return; work happens in the worker |
| SessionStart context | < 500 ms | Precomputed per-repo memory, refreshed after each ship |
| Diff of 5,000 lines scrolls | 60 fps | Virtualized rows, highlighting in a web worker |
| Initial JS on Core screen | < 200 KB gzipped | Route-level code splitting; R3F loads only on Graph |
| Knowledge graph, 2,000 nodes | 60 fps desktop | Instanced meshes, render on demand when idle |

## Risks and open decisions

| Risk | Why it matters | Mitigation |
| --- | --- | --- |
| Notes become noise | Auto-written notes nobody reads defeat the purpose | Write only on ship; keep ship logs under \~300 words; prune unused notes monthly |
| Learning features feel like homework | You'll skip checks and the radar becomes fiction | Two-minute cap, skip button, streaks only as an option; measure skip rate |
| Secrets in transcripts | Keys or client code could reach GitHub or a cloud model | Scrub before every send and commit; raw transcripts stay local |
| Token cost | Distilling every session with a cloud model adds up | `local` model for first pass, `deep` only on ship; daily budget cap |
| Fast-moving specs | Claude Code hooks, MCP and SDKs change often | Pin versions; wrap hooks, MCP and providers behind small interfaces |
| Scope creep | "So many capabilities" stalls shipping | Phase 1 exit test before any 3D or voice work |
| Custom components take time | No library means building accessibility yourself | Build the ten primitives first with keyboard and screen-reader tests; reuse everywhere |

### Open decisions

- [ ] Which local model is good enough for distilling on your hardware (test 2–3 on ten real transcripts)
- [ ] Concept naming: free-form tags vs a curated list you seed by hand
- [ ] Whether ship detection also counts direct pushes to main, or merged PRs only
- [ ] Whether to keep a local-only archive of raw transcripts, and for how long
