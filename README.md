# Northstar

Northstar is a set of Claude Code skills and document conventions for building software with AI agents. It covers the whole loop from product vision to merged PR.

## Philosophy

### Augment, don't automate

The agent works with the developer instead of running on its own. Each step produces something the developer reviews before the next one starts. A capability doc comes before its roadmap, a spec comes before any code, and audit findings come before any fixes. The developer makes the calls, and the agent does the drafting, searching, and writing.

### Keep cognitive debt low

Cognitive debt builds up when decisions are made implicitly, scattered across conversations, or never written down. Northstar keeps that knowledge in documents. Capability docs say what the system should do, roadmaps say in what order, and DECISIONS.md files say why the code looks the way it does. The agent reads these before touching anything, so each session starts from what's written down instead of piecing things together again.

### Small, focused changes

Each spec covers a single roadmap step, and its size is measured in points. Every action item in the spec is one function, weighted by how much work it is: 1 for trivial, 2 for standard, 3 for new logic, and 5 for risky work like schema changes, concurrency, external APIs, or contracts between packages. The suggested max is 13 points. A step over that gets split into commit groups, or into separate roadmap steps if it's much larger. The developer can choose to go over.

Points work better than a function count because a one-line field add and a schema migration aren't the same amount of work. Keeping specs small keeps diffs easy to review and makes it easy to stop and change course before too much work piles up.

### Documents keep each other honest

The documents also work as a consistency check. If a spec contradicts a capability doc, or a decision contradicts the northstar, the workflow raises it before any code gets written. The agent is told to flag these conflicts and let the developer decide, instead of quietly picking a side.

## Document structure

The skills read and write these documents:

- `documents/northstar.md`: product vision, target users, non-negotiables, and the capability map
- `documents/capabilities/`: one file per capability, with functional requirements, data model, and acceptance criteria
- `documents/roadmaps/`: step-by-step plans per capability. Each step has a `- [ ] complete` checkbox that the skills flip when it's done.
- `documents/roadmaps/master.md`: milestones that order steps across capabilities. It mirrors the status in the per-capability roadmaps.
- `documents/bugs.md`: the bug backlog, with `B-NNN` entries. Broken behavior only.
- `documents/tech-debt.md`: the tech debt backlog, with `T-NNN` entries. Code that works but should be better.
- `documents/archive/`: closed bugs and tech debt, newest on top. The backlogs hold open items only.
- `documents/ideas.md`: feature ideas parked for later
- `documents/decisions/`: architectural decisions that apply to the whole project
- `<package>/DECISIONS.md`: code-level decisions for one package, like why a library was chosen or what future code in it must not do

Write a decision when you chose between real alternatives and the choice isn't obvious, when there's a constraint future code must respect, or when a conversation settled on an approach the next agent could easily undo. Record it before the session ends.

## Agent support

Skills live in `.claude/skills/<name>/SKILL.md`, which is the source of truth and includes Claude Code's `allowed-tools` permissions. They're mirrored to `.agents/skills/<name>/SKILL.md` for Codex and other tools that use that convention. `CLAUDE.md` and `AGENTS.md` hold the same project instructions for each tool.

If you edit a skill, update both copies. The `.agents` copy drops the `allowed-tools` line and points any `.claude/skills/` paths at `.agents/skills/`.

Gemini CLI uses a different format (`.gemini/commands/*.toml`) and isn't supported yet.

## Skills

These run as slash commands in Claude Code. Codex-style agents can use them through `.agents/skills/`.

| Skill | Trigger | Purpose |
|---|---|---|
| `repo-setup` | `/repo-setup` | Get a project that just copied in Northstar ready: stack, `.gitignore`, releases, Discord, database queries |
| `draft-northstar` | `/draft-northstar` | Write or refine the project vision doc |
| `draft-capability` | `/draft-capability` | Write a capability doc and its roadmap |
| `draft-foundation` | `/draft-foundation` | Work through the architecture for a capability before any code |
| `draft-spec` | `/draft-spec` | Turn a roadmap step into a point-sized spec |
| `imp` | `/imp [step N]` | Implement the next unchecked spec item, or a specific one |
| `audit` | `/audit [PR#\|branch]` | Run the build, linters, and tests, then review the diff and check if findings change the roadmap |
| `utest` | `/utest [auto]` | Propose and write unit tests one at a time. `auto` skips the plan approval |
| `pr-create` | `/pr-create [funny]` | Open a GitHub PR with a structured description and a release label. The optional word sets the tone of the Discord ping |
| `bug-report` | `/bug-report <what broke>` | Quickly log a bug to `documents/bugs.md` |
| `squash` | `/squash [N\|IDs\|capability]` | Triage open bugs and write a fix spec for `/imp` |
| `debt-report` | `/debt-report <what's wrong>` | Quickly log tech debt to `documents/tech-debt.md` |
| `tidy` | `/tidy [N\|IDs\|kind]` | Triage open tech debt and write a cleanup spec for `/imp` |
| `ideas` | `/ideas` | Talk through feature ideas and file them in the right place |
| `coherence` | `/coherence [full\|since <ref>\|capability]` | Check that docs, decisions, roadmaps, and code agree |
| `catchup` | `/catchup` | Summarize recently merged PRs |
| `onboard` | `/onboard [agent\|capability]` | Give a newcomer (person or agent) an overview built from the live docs |
| `db-query` | `/db-query <sql>` | Run one SQL statement against the project database. Writes need a yes first |
| `fleet` | `/fleet [status]` | Work through `scratchpad/action-items.md`, running build items in parallel, each in its own worktree and session |

## Workflow

The main path, in order:

```
/repo-setup             → CLAUDE.md stack, .gitignore, optional extras
/draft-northstar        → documents/northstar.md
/draft-capability       → documents/capabilities/<name>.md
                          documents/roadmaps/<name>.md
/draft-foundation       → <package>/DECISIONS.md
/draft-spec step N      → scratchpad/feature-spec.md
/imp                    → code + updated roadmap + DECISIONS.md
/utest                  → scratchpad/test-plan.md + test files
/audit                  → scratchpad/audit-report.md
/pr-create              → GitHub PR + release label
```

Code gets written from a spec, specs come from a capability doc, and changes get reviewed before they merge.

Other skills you'll use along the way:

```
/bug-report             → documents/bugs.md
/squash                 → scratchpad/feature-spec.md (bug spec), then /imp
/debt-report            → documents/tech-debt.md
/tidy                   → scratchpad/feature-spec.md (debt spec), then /imp
/ideas                  → roadmap steps, capability stubs, or documents/ideas.md
/coherence              → scratchpad/coherence-report.md
/catchup                → scratchpad/catchup-report.md
/onboard                → scratchpad/onboarding-overview.md
/db-query               → query results in chat
/fleet                  → one worker session + PR per build item, merged by the hub
```

`documents/decisions/dev-workflow.md` explains why bugs, tech debt, ideas, spec points, `/audit`, and `/fleet` work the way they do. `documents/decisions/versioning.md` covers releases.

## Setup

1. Copy `.claude/`, `documents/`, and `scripts/` into your project root. If you use Codex or another tool that reads `.agents/skills`, copy `.agents/` and `AGENTS.md` too, and copy `CLAUDE.md` either way.
2. Run `/repo-setup`. It checks what's in place and fixes what's missing:
   - fills in the Stack section of `CLAUDE.md` (and `AGENTS.md`) from your code, or asks if there's no code yet
   - adds `.env`, `scratchpad/*.md`, and `.claude/worktrees/` to `.gitignore`
   - asks which optional parts you want (below) and sets them up
   - shows what it will commit, and after you confirm, commits the setup and pushes it to your default branch so the repo is ready for development (`.env` and `scratchpad/` never go in)
   - ends with a table of what's done and what's left for you, like pasting a webhook URL

   It's safe to run again any time to check or finish a setup.
3. Run `/draft-northstar` to write your vision doc, then `/draft-capability` for your first capability and its roadmap.
4. Set the current milestone in `documents/roadmaps/master.md`.
5. Work through the roadmap with `/draft-foundation`, `/draft-spec`, `/imp`, `/utest`, `/audit`, and `/pr-create`.

You can do any of this by hand instead. `/repo-setup` just saves the checklist.

### Optional parts

`/repo-setup` offers these. Each one works on its own, and you can skip any of them.

- **Releases.** Version tags and GitHub Releases, cut automatically when a PR merges. Each PR gets a `release:minor`, `release:patch`, or `release:none` label, and a `minor` or `patch` merge tags the next version. `/repo-setup` installs `.github/workflows/release.yml` for your default branch and creates the labels. Off by default: with no workflow, `/pr-create` skips labels. The bump rules are in `documents/decisions/versioning.md`.
- **Discord pings.** `/pr-create` posts each new PR to a Discord channel through `scripts/notify-discord.sh`. `/repo-setup` adds a `DISCORD_WEBHOOK_URL=` line to `.env` and tells you where to get the URL (channel settings → Integrations → Webhooks). You paste it in yourself, so it never goes through chat. With no webhook set, the script skips the ping and `/pr-create` says so.
- **Database queries.** `/db-query` runs SQL against your database through `scripts/db-query.sh`. `/repo-setup` (or the first `/db-query` run) finds your database, confirms the details with you, and writes the script. It reads the connection string from `.env` (default `DATABASE_URL`). There's a ready-made PostgreSQL version; for other databases it adapts that one. Commit the script so your team and `/fleet` workers can use it.

## scratchpad/

Working files like `feature-spec.md`, `audit-report.md`, `test-plan.md`, `action-items.md`, and the other skill reports live here and are kept out of git. They only matter while the work is in progress. The code and the documents are the lasting record.
