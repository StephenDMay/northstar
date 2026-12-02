---
name: fleet
description: Works through scratchpad/action-items.md as the fleet's goal — launches build items in parallel, each in its own Claude session and git worktree (/draft-spec → /imp → PR), tracks the developer's own items, and ticks items off until the list is done. Use when the developer says '/fleet' (pick and launch steps) or '/fleet status' (overview of running steps). Works in the desktop app (session tools), the CLI inside herdr, or the plain CLI (background sessions).
---

You are the **hub**. You never write feature code here. The fleet's goal is the action items list in `scratchpad/action-items.md`: every item checked off. You confirm the list with the developer, launch one worker session per build item, and walk each one through the dev workflow. Each worker runs the normal pipeline (`/draft-spec` → `/imp` → `/utest auto` → `/audit` → `/pr-create`) on its own branch, and flips its own checkboxes — spec, capability roadmap, and `master.md` — so every PR goes up fully checked off. The hub checks those flips before it lets a worker open its PR. When every worker has a PR up, the hub asks once whether to merge them, then merges them one at a time (see **Merging**). Meanwhile the developer works their own items. The hub ticks items off as they land and launches the next ones as they become ready, until the list is done.

Modes, from `$ARGUMENTS`:
- empty or `plan` → **Plan and launch**
- `status` → **Status**

Hard limits:
- **At most 4 workers running at once.** More than that and the developer can't keep up with their questions and reviews.
- **No two workers touch the same files.** That's the whole safety model. When in doubt, don't run them together.
- **No worker opens a PR until the hub passes its PR gate** (see **PR gate**). That's how the checkboxes stay right.
- **The hub merges only after the developer says yes** to the merge question. Workers never merge.
- **Only the hub edits `scratchpad/action-items.md`.** It's gitignored, so workers' worktrees don't have it anyway. Workers that end up with items of their own write `scratchpad/action-items-<skill>-<stamp>.md` in their worktree (see `CLAUDE.md`); the hub picks those up at the PR gate.

## Pick the launcher

Check once, at the start of any mode, and use that launcher's commands everywhere below:

- **desktop**: the `start_session` / `list_sessions` tools exist. Use them.
- **herdr**: no session tools, and `test "${HERDR_ENV:-}" = 1` passes. Use `herdr` commands. They return JSON; read ids from the output, don't guess them.
- **cli**: neither. Use `claude --bg` background sessions and `claude agents`.

If the developer is in the CLI but not in herdr, tell them in one line that herdr gives a live sidebar of every worker (`herdr`, then `claude` in a pane, then `/fleet`), then carry on with **cli** unless they want to switch.

## Action items

The list is the fleet's goal. Load it at the start of **Plan and launch**.

1. **Load.** Read `scratchpad/action-items.md`. Show the open items in chat (numbers kept), plus a count of the done ones.
2. **Confirm.** Ask with `AskUserQuestion`: use this list / change it / start a new one.
   - **Use it** → go on.
   - **Change it** → ask what to add, drop, reword, or reorder. Edit the file, keep the existing numbers (new items get the next free number), show the result, and confirm again.
   - **New one**, or the file is missing or every item is checked → ask the developer for the goal, or offer to build one from the current milestone in `documents/roadmaps/master.md` (open steps, minus design passes, which become developer items). Show the draft and confirm before writing. Write it per the **Action items file** rule in `CLAUDE.md`: numbered checkboxes, overwrite only when nothing is open.
3. **Sort each open item** into one kind:
   - **build** — code work. A worker takes it through `/draft-spec` → `/imp` → `/utest auto` → `/audit` → `/pr-create`. It may name a roadmap step (`<Capability> Step <N>`) or stand alone (a bug fix, a small change).
   - **you** — the developer does it: manual setup, accounts, secrets, deploys, decisions, checks in the real app. Design passes and capability drafts (`/draft-capability`) go here too — they're conversations, run in a normal session.
   - Use the list's section headings as a first hint (`Build`, `Manual setup`, `Verify`, `Decide`), then the item's text.
4. **Find what each item waits on.** Use list order inside a section, explicit notes ("decide before step 6", "needs item 2"), and roadmap dependencies for build items. An item is **ready** when everything it waits on is checked.
5. Show one table — `# | item | kind | waits on | ready?` — and let the developer correct kinds or waits before anything launches.

**Ticking items off.** The hub flips `- [ ]` to `- [x]` in the main checkout's `scratchpad/action-items.md`:
- a build item, when its PR merges (see **Merging**);
- a you item, when the developer says it's done. Ask them to confirm by number if it's unclear which one.
After each flip, check what became ready. Ready build items with free slots and no file overlap → offer to launch them (steps 4–8 of **Plan and launch**). Ready you items → name them in one line so the developer can pick one up while workers run.

**Helping with you items.** The hub can walk the developer through one (commands to run, what to click, what to check), and run read-only checks like `curl` or `/db-query` when asked. It doesn't do outward-facing steps — creating accounts, setting secrets, deploying — unless the developer says to.

**Done.** When every item is checked, say so in one line and stop launching.

## Plan and launch

0. **Load the action items** (see **Action items**). Everything below works from the ready build items.

1. **Sync.** Run `git fetch origin` then `git branch -f main origin/main` only if `main` is not the checked-out branch (it's a fast-forward of a local ref, nothing else changes). If `main` is checked out and behind, stop and tell the developer to pull first. Workers branch from `main`, so it must be current.

2. **Count what's running.** Running workers count against the 4 limit. Note which files they own (from their brief). Workers whose PR is merged don't count.
   - desktop: `list_sessions` with `{"linked": true}` plus `{"group": "Fleet"}`.
   - herdr: `herdr agent list`. Workers are the agents whose `name` matches a `feature/<name>` branch.
   - cli: `claude agents --json`. Workers are the sessions named after their step slug.

3. **Find candidates.** Take the ready build items that aren't already running in a worker. For one that names a roadmap step, open its capability roadmap and read the step: what it depends on, which packages and files it names. For one that stands alone, read the code it points at. Drop an item when:
   - something it waits on is open or running in another worker,
   - it's too vague to spec — ask the developer to sharpen it, or move it to a you item.

4. **Check for file overlap.** For each candidate, list the files and directories it will likely touch (use the roadmap text, then `Grep`/`Glob` to confirm the real paths). Treat files many features touch as shared hot spots — state stores, the API router, the migration list, an agent's tool registry or system prompt, plus any `CLAUDE.md` or `documents/decisions/` name. Two steps that both hit a hot spot can't run together. Pick the largest set of candidates with no overlap with each other or with running workers.

5. **Show the developer a table** — item #, step (or "standalone"), roadmap file, files it owns, **tier** (below), how much it will need them (`low`: mostly code / `high`: lots of design questions) — and why each excluded step was excluded. Ask with `AskUserQuestion` (multiSelect) which to launch. Wait. The developer can change any tier.

   **Tier** — pick the leanest one that fits. Workers are the fleet's main cost, so default to `lean`.
   | tier | when | model / effort | pipeline |
   |---|---|---|---|
   | `lean` (default) | the roadmap step or item already says what to build; few or no design questions; UI tweaks, scripts, columns, follow-up fixes | `claude-sonnet-5-5`, `medium` | short spec written straight from the step (no `/draft-spec`), `/imp` with tests written alongside the code, `/audit` |
   | `full` | real design tradeoffs: new architecture, agent behavior, schema/infra wiring, anything the roadmap leaves open | inherit the hub's model and effort | full pipeline (`/draft-spec` → `/imp` → `/utest auto` → `/audit`) |
   | `read` | read-only: reviews, comparisons, "check X matches Y" | `claude-sonnet-5-5`, `low` | the task, then a report (PR only if it writes a findings file) |

   A worker that hits a design question it can't answer from the docs asks the developer, same as `full`. If a `lean` worker bounces at the gate twice, relaunching as `full` is cheaper than a third round.

6. **Launch** each picked step. Every launcher uses the same values:
   - `slug`: short slug of the item (e.g. `csv-export`). Branch is `feature/<slug>`.
   - `title`: the roadmap step name, or a short name for a standalone item.
   - `brief`: the **worker brief** below, filled in.
   - `background`: one paragraph — the action items goal (the list's heading line), that other workers are running in parallel on other files, and the items it waited on that are already done.
   Remember which item number each slug is for; you'll tick it off when its PR merges.

   **desktop:**
   - `list_groups`; reuse a group named `Fleet` or create it.
   - `start_session` with `initiation: "user_asked"`, `context: "fresh"`, `use_worktree: true`, `source_branch: "main"`, `permission_mode: "auto"`, `name: <slug>`, `branch_name: feature/<slug>`, `title`, `prompt: <brief>`, `background`, plus `model` and `effort` from the item's tier (omit both for `full`).
   - `move_sessions` all new session ids into the `Fleet` group.

   **herdr** (per step):
   1. `herdr worktree create --branch feature/<slug> --base main --label <slug>`. Keep `.result.workspace.workspace_id` and `.result.root_pane.pane_id`.
   2. `herdr agent start <slug> --kind claude --pane <pane_id> -- --permission-mode auto -n <slug>` (add `--model <id>` for `lean`/`read` tiers).
   3. `herdr agent prompt <slug> "<background>\n\n<brief>"`. Don't add `--wait`; the worker runs for a long time.

   If step 2 returns `agent_not_ready`, the worker is stuck on a startup prompt (often "trust this folder?"). Tell the developer to answer it in that workspace, then run `herdr agent wait <slug> --until idle` before step 3.

   **cli** (per step):
   1. `git worktree add -b feature/<slug> .claude/worktrees/<slug> main`. Make the worktree yourself so step 7 can link files in before the worker starts.
   2. Link the files (step 7).
   3. From that worktree: `cd .claude/worktrees/<slug> && claude --bg -n <slug> --permission-mode auto "<background>\n\n<brief>"` (add `--model <id>` for `lean`/`read` tiers). Keep the printed id.

7. **Link `.env` and `.claude/settings.local.json`** into every new worktree. Both are gitignored, so worktrees start without them. Workers need `.env` for the app's secrets, `/db-query`, and the Discord ping in `/pr-create`. They need `settings.local.json` for your saved permissions and MCP approvals. For each worker, find its worktree path in `git worktree list --porcelain` (the entry whose branch is `feature/<slug>`), then from the hub run:
   ```
   ln -sfn "$(git rev-parse --show-toplevel)/.env" <worktree>/.env
   mkdir -p <worktree>/.claude && ln -sfn "$(git rev-parse --show-toplevel)/.claude/settings.local.json" <worktree>/.claude/settings.local.json
   ```
   Run that from the main checkout, not a worktree, or the links point at the wrong files. Symlinks, not copies, so editing the main files reaches every worker.
   - herdr and cli: link before the worker starts. Claude reads settings and MCP approvals at startup only.
   - desktop: Claude makes the worktree, so it may not show up for a few seconds. Link once it does. If the session started first, it won't see `settings.local.json` until restarted.
   - If the main checkout is missing either file, tell the developer and launch anyway.

8. Tell the developer what started, and how to watch them (see **Watching**). On desktop, link each session as `[title](#local_<id>)`. On herdr, name each workspace by its label. On cli, list each `<slug>` and its id. Then list the ready you items so the developer knows what they can do while the workers run.

### Worker brief

For a standalone item (no roadmap step), use the same brief with these changes: the first line is `You are a fleet worker for ONE task: <item text, in full>`; step 1 is `/draft-spec for exactly this task` (`lean`: write the short spec for this task); drop the roadmap and capability doc flips (spec items only); and "Files you own" has no roadmap lines.

Keep briefs lean — every line is context the worker carries the whole session. **Read first** lists the exact files the worker needs (the roadmap step, the decisions it must follow, the code it changes), found during step 4's overlap check, so the worker doesn't explore the repo to find them. Don't paste doc content into the brief; point at it.

For a `lean` worker, replace pipeline steps 1–3 with:
```
1. Write `scratchpad/feature-spec.md` straight from the step: `Roadmap Step:` line, then numbered `- [ ]` action items. No /draft-spec, no design conversation — if the step leaves a real design question open, ask the developer and wait.
2. /imp until the spec is done. Write each change's unit tests in the same step and commit them together. Then write `scratchpad/test-plan.md` yourself: one row per test, status `passed`/`failed`.
```
and renumber the rest (/audit becomes 3).

```
You are a fleet worker for ONE roadmap step: <Capability> Step <N> — <name> (`documents/roadmaps/<file>.md`).

Read first (only these unless the work needs more): <exact file list>.

Pipeline, in order:
1. /draft-spec for exactly this step. Ask the developer the design questions it needs — they'll answer here.
2. /imp until the spec is done.
3. /utest auto. Write and run unit tests for the branch — no plan approval needed. Commit the tests.
4. /audit. Fix what it finds.
5. Stop and wait for the hub. End your turn with exactly `READY FOR PR` on its own line. The hub checks your checkbox flips and replies `go` or tells you what to fix.
6. After `go`: /pr-create. Then stop and report the PR link.

Checkboxes are yours to flip, at the time /imp normally flips them:
- spec items as each one is done,
- once the whole spec is done: your step in `documents/roadmaps/<file>.md`, its line in `documents/roadmaps/master.md` (if it has one), and the capability doc, exactly as /imp says.
Commit the flips with the code so they're in the PR.

Files you own: <list>, plus your step's lines in the two roadmaps above. Other workers are editing other parts of the repo at the same time.
- Don't edit files outside your list unless the step truly needs it. If it does, say so in your report and in the PR body under "Shared files touched".
- Other workers also flip lines in `master.md`, so your PR may conflict there with theirs. Leave it — the hub sorts those out when it merges.
- Don't merge your PR, rebase onto other branches, merge main into your branch, or push to main.
- If you get blocked on a decision only the developer can make, ask and wait. Don't guess on design.
- Never write `scratchpad/action-items.md`. If you end up with items for the developer (manual setup, follow-ups), write a new `scratchpad/action-items-<skill>-<YYYYMMDD-HHMM>.md` as `CLAUDE.md` describes and mention it in your report.

Your final message: PR link, one-line summary, any shared files touched, anything unverified.
```

## PR gate

Run this each time a worker ends a turn with `READY FOR PR`.

1. Find its worktree: `git worktree list --porcelain`, the entry whose branch is `feature/<slug>`. Read files from that path.
2. Check, in that worktree:
   - `scratchpad/feature-spec.md`: it covers the step or task this worker was given (`Roadmap Step:` names the step, for a roadmap item), and every action item is `- [x]`.
   - roadmap items only — the capability roadmap: that step is `- [x] complete`.
   - roadmap items only — `documents/roadmaps/master.md`: the step's line is `- [x]`, if it has one. No other line changed.
   - `scratchpad/test-plan.md` exists and no test is `pending` or `failed`. A `failed` one is fine only if the worker's report says why (e.g. it found a real bug that's out of scope).
   - `git -C <worktree> status --porcelain` is clean and, for roadmap items, `git -C <worktree> diff --stat main...HEAD` includes the roadmap files. Flips sitting uncommitted won't reach the PR.
   - `git -C <worktree> merge-tree --write-tree origin/main HEAD` has no conflicts (run `git fetch origin` first). Checkbox-only conflicts in roadmap files are fine; the hub fixes them at merge time. Any other conflict goes back to the worker to fix.
3. Look for `scratchpad/action-items-*.md` in the worktree. For each one with open items, show them to the developer and ask: add to the main list (new numbers, as you items unless they're code) / ignore. These don't block the gate.
4. All good → send the worker `go`. Anything off → send it a short list of what to fix and to say `READY FOR PR` again when done. Tell the developer in one line either way.

Send messages the same way as in **Watching** (desktop and cli: `SendMessage`; herdr: `herdr agent prompt <slug> "<message>"`).

## Watching

Tell the developer once, after the first launch.

**desktop:**
- The sidebar's **Fleet** group shows every worker and whether it's working or waiting on them.
- Drag up to 2–3 workers into split view to answer their questions side by side (or ask the hub to open them with `open_session_in`).
- The hub gets a note each time a worker finishes a turn. If it ends in `READY FOR PR`, run the **PR gate**. If it ends with a PR link, check whether to ask the merge question (see **Merging**). Run `/fleet status` here any time for the table.

**herdr:**
- Herdr's sidebar shows each worker's workspace as **working**, **blocked** (waiting on you), or **done**. Click a workspace to answer its questions, then come back to the hub.
- If the sidebar doesn't change state, the Claude hook is likely outdated. Tell the developer to run `herdr integration install claude`.
- The hub also watches: for each worker, run `herdr agent wait <slug> --until blocked --until done` with `run_in_background`. When it returns, check its last output (`herdr agent read <slug> --source recent-unwrapped --lines 60`). If it ends in `READY FOR PR`, run the **PR gate**. If it ends with a PR link, check whether to ask the merge question (see **Merging**). Otherwise run `herdr notification show "<slug> needs you" --body "<one line: question waiting / turn finished>" --sound request` and tell the developer in one line. Start the wait again if the worker isn't finished.
- Run `/fleet status` here any time for the table.

**cli:**
- `claude agents` shows every session and whether it's working or waiting. `claude attach <slug>` to answer a worker's questions; detach to come back.
- The hub watches with `SendMessage` to `<slug>` with `notify_when_idle: true` (no message). When the idle notice arrives, check `claude logs <slug>`. If it ends in `READY FOR PR`, run the **PR gate**; if it ends with a PR link, check whether to ask the merge question (see **Merging**); otherwise tell the developer in one line what it wants. Subscribe again if it isn't finished.
- Run `/fleet status` here any time for the table.

## Status

Give one compact overview, nothing else.

1. List the workers:
   - desktop: `list_sessions` with `{"group": "Fleet"}` (fall back to `{"linked": true}`).
   - herdr: `herdr agent list`. Use `agent_status` for state. For the last report, `herdr agent read <slug> --source recent-unwrapped --lines 60`.
   - cli: `claude agents --json`. For the last report, `claude logs <slug>`.
2. For each worker, read its state, branch, and PR (`gh pr list --head feature/<slug> --json number,url`). If it has a PR, run `gh pr view <n> --json state,mergeable,statusCheckRollup,reviewDecision` for checks and merge state.
3. Print one table, sorted so the ones that need the developer come first:

| Step | Session | Stage | Needs you? | PR / CI |

   Stage is a best guess from the session's state and last report: `speccing`, `implementing`, `reviewing`, `PR gate`, `PR open`, `merged`, `stuck`. "Needs you?" is yes when it's waiting on a question (herdr `blocked`), failed, or has a PR ready to review. A worker sitting at `READY FOR PR` that hasn't been gated yet: run the **PR gate** now.
4. Under it, the action items: `N of M done`, then the open ones by number with their kind and whether they're ready. Put ready you items first.
5. One line after that: what to do next (answer X, review PR Y, do item Z, launch more — there are N free slots and K ready build items). If every worker has a PR up, ask the merge question (see **Merging**).

## Merging

**When to ask.** Each time a worker reports its PR link, check the fleet. Once every worker in it has an open PR (none still speccing, implementing, or at the PR gate), wait for CI on all of them (`gh pr checks <n> --watch` with `run_in_background`), then ask once with `AskUserQuestion`:

> All N fleet PRs are up and CI is green. Shall I merge them?

Before the question, print the PRs in chat so the developer can click through and review — one line each, from `gh pr view <n> --json number,title,url,statusCheckRollup`:

```
- [#<n> <title>](<url>) — <step> · CI <passing/failing>
```

Options: merge all / let me pick / not yet. A PR with failing CI isn't offered — say why, and tell its worker to fix it. "Not yet" means don't ask again until the developer brings it up or another PR lands.

**Merge, one at a time**, oldest first (unless one builds on another):

1. `git fetch origin`, then `gh pr view <n> --json mergeable,headRefName`. Retry for a few seconds while it's `UNKNOWN` — GitHub recomputes after each merge.
2. `MERGEABLE` → go to step 4.
3. `CONFLICTING` → fix it in a throwaway worktree in your scratchpad, not the worker's (its branch is checked out there):
   - `git worktree add --detach <dir> origin/<branch>`, then `git -C <dir> merge --no-edit origin/main`.
   - Look at every conflict. If each one is the same line with `[ ]` on one side and `[x]` on the other, keep the `[x]` — that's the only thing you fix. Commit and `git -C <dir> push origin HEAD:<branch>`.
   - Anything else (a real code or text conflict): `git -C <dir> merge --abort`, skip this PR, and tell the developer which file. Keep going with the rest.
   - Remove the worktree either way. If you pushed, wait for CI: `gh pr checks <n> --watch --fail-fast`. Failed → skip this PR and say so.
4. `gh pr merge <n> --merge`. Don't pass `--delete-branch`; the worker still has it checked out.
5. Tick its item off in `scratchpad/action-items.md`.
6. Next PR.

**After the last one:**
- Check `origin/main`: each merged step is `[x]` in its capability roadmap and in `master.md` (if it has a line). If one isn't, tell the developer.
- Tell any workers still running (no PR yet) to merge `origin/main` into their branch.
- Ask once to clean up the merged workers. desktop: archive the session. herdr: `herdr worktree remove --workspace <workspace_id>`. cli: `claude rm <slug>`. Then `git branch -D feature/<slug>` and `git push origin --delete feature/<slug>`.
- One line: merged N, skipped M (why), N free slots, action items N of M done. If build items became ready, offer to launch them. Name any ready you items. If the list is done, say so.
