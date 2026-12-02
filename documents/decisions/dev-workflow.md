# Decision: Development Workflow

These come with Northstar. Change them here if your project works differently, and update the skills to match.

## `/repo-setup` gets a new project going; extras are opt-in

Copying the Northstar folders is the only manual step. `/repo-setup` does the rest: it checks what's in place, fills in the stack in `CLAUDE.md`, fixes `.gitignore`, and sets up whichever optional parts the developer picks — releases, Discord pings, database queries. Then, after the developer confirms, it commits the setup and pushes it to the default branch, and hands off to `/draft-northstar`.

**Why:** Setup had grown to a list of manual steps, most of them checks the agent can do itself. And shipping the release workflow live meant every copy — Northstar's own repo included — started cutting releases on merge.

**Constraints:**
- Safe to re-run. It checks before it acts and only does what's missing.
- Setup only. It never writes product docs or code.
- It commits and pushes only after the developer confirms the file list, stages exact paths (never `.env`, `scratchpad/`, or the developer's own uncommitted work), and never force-pushes. A rejected push goes to a branch and a PR instead.
- Optional parts are off until picked. The release workflow ships as a template in `.claude/skills/repo-setup/release.yml`, not in `.github/`. Skills treat a missing piece as "off": no `release.yml` → no labels, no webhook → no ping, no `db-query.sh` → `/db-query` sets it up.
- Secrets never go through chat. It writes empty `.env` lines; the developer pastes the values.

## Bugs live in `documents/bugs.md`, not an issue tracker

Bugs go in one backlog file, `documents/bugs.md`, with IDs (`B-NNN`), severity, and status.

- `/bug-report` — fast capture while using the app. No investigation.
- `/squash` — triages open bugs one at a time (root cause → include / defer / won't fix / feature), then writes one spec to `scratchpad/feature-spec.md` with a `**Bugs:**` header instead of `**Roadmap Step:**`.
- `/imp` — runs a bug spec like any other; closes each bug in `bugs.md` once all its tagged items are done.

**Why:** Keeps everything readable by the same skills that read the rest of `documents/`. An issue tracker would split the source of truth.

**Constraint:** Three buckets stay separate. Broken behavior → `bugs.md`. Working-but-wrong code → `documents/tech-debt.md` (see below). New behavior → a roadmap step. `/squash` reroutes feature-shaped bugs to a roadmap rather than fixing them in a bug spec.

## Tech debt lives in `documents/tech-debt.md`

Working-but-wrong code (smells, slow paths, dead code, risky spots) gets its own backlog with `T-NNN` IDs, kind, impact, and status. It mirrors the bug flow:

- `/debt-report` — fast capture, including findings from a code analysis or review. No fixing.
- `/tidy` — triages open items one at a time (check it's still real → include / defer / drop), then writes one spec with a `**Debt:**` header.
- `/imp` — runs it like a bug spec; closes each item once all its tagged action items are done.

**Why:** A single master.md Maintenance list mixes small cleanups with milestone-sized work, and nothing works through it the way `/squash` works through bugs.

**Archive:** `bugs.md` and `tech-debt.md` hold open items only. Closed entries move to `documents/archive/bugs.md` and `documents/archive/tech-debt.md`, newest on top, so triage skills read just the live backlog. ID lookups check both files.

**Constraint:** Debt fixes don't change behavior. If a fix would change what users see, that part is a feature (roadmap step) or a bug. Debt big enough to need scheduling stays in master.md Maintenance.

## Feature ideas go through `/ideas`, parked ones live in `documents/ideas.md`

`/ideas` splits a ramble into ideas, gut-checks each against the northstar, decisions, cost, and roadmaps, then routes approved ones: a roadmap step (plus a master entry), a capability scope change, or a stub capability doc for `/draft-capability`. Parked ideas go in `documents/ideas.md`. Dropped ideas aren't written down.

**Why:** Ideas left in chat or agent memory are invisible to planning sessions and other skills.

**Constraint:** No edits without approval of the exact text. `/ideas` never writes a full capability doc — only a stub.

## `/coherence` checks that docs and code agree

One skill checks that the northstar, decisions, capabilities, roadmaps, DECISIONS.md files, backlogs, memory, and code agree — both structure (pairings, checkbox sync, links) and meaning (contradictions, "done" steps that aren't built, code that breaks a decision). Modes: delta since the last run (default), `since <ref>`, `full` (one subagent per capability), or one capability. Each finding names the workflow that fixes it.

**Why:** Drift is mostly in meaning, not structure — a doc claiming something is deferred after it was built.

**Constraint:** Report-only. It writes `scratchpad/coherence-report.md` before presenting, and only applies direct edits the developer approves. Every other fix goes through its own workflow. The last-run marker lives in that report, which is local (scratchpad is gitignored) — a fresh clone starts with `full` or `since <ref>`.

## `/audit` is the one review gate

One skill reviews a branch or PR: build, lint, full test suite, then a code review against `DECISIONS.md` and project decisions. It also checks whether a finding changes a remaining roadmap step or the capability doc.

**Why:** A separate code audit and PR review shared most of their checklist, scope, buckets, and decision rules, and would drift apart.

**Constraint:** Review-only — it never edits source. It writes `scratchpad/audit-report.md` before presenting, then keeps it current as items are fixed or deferred. Missing tests are never a finding (`/utest` handles those).

## Spec size is measured in points, not function count

Each spec action item gets a weight: 1 trivial, 2 standard, 3 new logic, 5 risky (schema, concurrency, external API, cross-package contract). Suggested max is **13 points** per spec. `/draft-spec` and `/squash` both flag specs over the max and offer a split, but the developer can proceed anyway.

**Why:** A function count treats a one-line field add the same as a schema migration. Points track how dense a spec actually is.

**Constraint:** The scale is defined once, in `.claude/skills/draft-spec/SKILL.md` step 3. `/squash` references it — change it there, not in copies.

## Parallel roadmap work runs through `/fleet`

`/fleet` runs in a "hub" session. Its goal is `scratchpad/action-items.md`: every item checked off. It sorts items into build items (code) and developer items (setup, decisions, checks), picks ready build items that don't share files, and starts one worker session per item — each in its own git worktree off `main`, in auto mode. Each worker runs the normal `/draft-spec` → `/imp` → `/utest auto` → `/audit` → `/pr-create` pipeline. Workers run at a tier — `lean` (cheaper model, short spec, tests written with the code) by default, `full` for real design work, `read` for read-only tasks. `/fleet status` gives one table of all workers and the action items.

**Why:** Running several steps by hand meant juggling branches and the shared `scratchpad/feature-spec.md`. Worktrees give each step its own folder, branch, and scratchpad, so they can't step on each other.

**Constraints:**
- At most 4 workers at once.
- No two workers touch the same files. Shared hot spots (stores, router, migrations, agent tool registry) count as overlap.
- Workers flip their own checkboxes (spec, capability roadmap, `master.md`) and commit them with the code. The hub checks the flips and the merge state before it lets a worker open its PR.
- The hub merges the PRs, not the workers. Once every worker has a PR up and CI is green, it asks once whether to merge, then merges them one at a time. If a PR conflicts after the one before it lands, the hub merges `origin/main` into it in a throwaway worktree, keeps the `[x]` on checkbox-only conflicts, pushes, waits for CI, and merges. Any other conflict skips that PR and goes to the developer.
- The hub symlinks the main checkout's `.env` and `.claude/settings.local.json` into each worktree at launch. Both are gitignored, so worktrees don't get them. Symlink, not copy, so there's one file of secrets. They must be linked before the worker starts, so on CLI the hub makes the worktree itself instead of `claude --bg -w`.
- Only the hub writes `scratchpad/action-items.md`. Any other skill or worker that ends up with items writes `scratchpad/action-items-<skill>-<YYYYMMDD-HHMM>.md` instead; the hub offers to merge those at the PR gate.
- Design passes and capability drafts are not fleet work — they're conversations.
- The hub picks a launcher at the start: desktop session tools, then herdr if the hub is inside herdr (`HERDR_ENV=1`), then plain CLI background sessions. Plan, the PR gate, and status work the same in all three; only launch, watching, and status differ.
