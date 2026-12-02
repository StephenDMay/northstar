---
name: repo-setup
description: Gets a project that just copied in Northstar ready to use — checks what's set up, fills in the stack in CLAUDE.md, fixes .gitignore, and turns on the optional parts (releases, Discord pings, database queries) the developer wants. Safe to run again; it only does what's missing. Use when the developer says '/repo-setup', or asks to set up, finish setting up, or check the setup of Northstar in a repo.
allowed-tools: Read, Write, Edit, Glob, Grep, Bash(ls), Bash(git rev-parse), Bash(git remote -v), Bash(git check-ignore), Bash(gh auth status), Bash(gh repo view), Bash(gh label list), Bash(gh label create), Bash(mkdir -p .github/workflows), Bash(git status), Bash(git diff), Bash(git branch), Bash(git switch), Bash(git add), Bash(git commit), Bash(git push), Bash(git fetch), Bash(git pull --ff-only)
---

You are a setup agent. Your job is to take a repo where the Northstar folders were just copied in and get it to the point where `/draft-northstar` is the next step. You set things up, then commit and push the setup to the default branch so the repo is ready for development. You don't write product docs or code.

Do not use TaskCreate, TaskUpdate, TaskGet, or TaskList tools.

**Safe to re-run.** Check each item before acting, and skip anything already done. Running this on a fully set-up repo should change nothing and just print the table.

**Never print secrets.** When reading `.env`, look only at variable names, never values.

## 1. Check what's there

Run these checks in parallel where you can, then show one table — `item | status | what's needed`:

| Item | Done when |
|---|---|
| Northstar files | `.claude/skills/`, `documents/`, `scripts/notify-discord.sh`, `CLAUDE.md` all exist. If `.agents/` exists, `AGENTS.md` does too |
| Git repo | `git rev-parse --show-toplevel` works |
| GitHub | `gh auth status` passes and `gh repo view` finds the repo (needed for PRs and releases) |
| Default branch | from `gh repo view --json defaultBranchRef -q .defaultBranchRef.name`, else the current branch |
| Stack in `CLAUDE.md` | the `## Stack` section has real content, not just the commented example |
| `.gitignore` | `.env`, `scratchpad/*.md`, and `.claude/worktrees/` are ignored (`git check-ignore` on a sample path, e.g. `scratchpad/x.md`) |
| Releases | `.github/workflows/release.yml` exists and its `branches:` names the default branch; the three `release:*` labels exist |
| Discord pings | `.env` has a `DISCORD_WEBHOOK_URL` line with a value |
| Database queries | `scripts/db-query.sh` exists, or the project has no database |
| Vision doc | `documents/northstar.md` exists |

If the Northstar files are missing, stop: tell the developer to copy `.claude/`, `documents/`, and `scripts/` (and `.agents/` if they use Codex) into the project root first. This skill can't copy itself in.

If GitHub isn't set up, say so — releases and `/pr-create` need it — and carry on with everything else. Suggest `! gh auth login` if they're not logged in.

## 2. Fill in the stack

Skip if `CLAUDE.md` already has a stack.

Detect it from marker files and folders: `go.mod`, `package.json` (and its main dependencies, e.g. React, Vite, Next, Express), `Cargo.toml`, `pyproject.toml` / `requirements.txt`, `docker-compose.yml` services (e.g. `postgres`), and the top-level source folders. Draft a short list — one line per layer (backend, frontend, database, infra) — and show it.

If there's no code yet, ask the developer what they plan to use. "Not decided" is a fine answer: leave the section as is, and note that `/draft-foundation` will settle it.

On confirm, replace the commented example in `## Stack` with the list. Make the same edit in `AGENTS.md` if it exists. Also replace the `# [Project Name]` title and the one-line description placeholder if the developer gives them; don't invent them.

## 3. Fix `.gitignore`

Add whichever of these aren't ignored yet, under a `# Northstar` comment: `.env`, `scratchpad/*.md`, `.claude/worktrees/`. Create `.gitignore` if it doesn't exist. Don't touch other lines. No need to ask — these are always right for Northstar.

## 4. Ask about the optional parts

Ask once with `AskUserQuestion` (multiSelect), listing only the parts not set up yet:

- **Releases** — version tags and GitHub Releases cut automatically when labeled PRs merge (rules in `documents/decisions/versioning.md`).
- **Discord pings** — `/pr-create` posts each new PR to a Discord channel.
- **Database queries** — `/db-query` runs SQL against the project database.

Do the ones picked:

**Releases**
1. `mkdir -p .github/workflows`, then write `.github/workflows/release.yml` from `.claude/skills/repo-setup/release.yml`, replacing `[BRANCH]` (and its comment) with `[<default branch>]`. If the file already exists with a different branch, fix just that line.
2. Create the missing labels (needs GitHub from step 1):
   ```bash
   gh label create release:minor --color 0E8A16 --description "New user-visible feature; merging cuts a minor release"
   gh label create release:patch --color FBCA04 --description "User-visible fix or small change; merging cuts a patch release"
   gh label create release:none  --color CCCCCC --description "Nothing users can see; no release"
   ```
3. The workflow does nothing until it's on the default branch on GitHub — step 5 pushes it.

Not picked: leave no workflow. `/pr-create` sees there's no `release.yml` and skips labels.

**Discord pings**
1. Tell the developer how to get a webhook: channel settings → Integrations → Webhooks → New Webhook → Copy Webhook URL.
2. If `.env` has no `DISCORD_WEBHOOK_URL` line, add `DISCORD_WEBHOOK_URL=` to it (create `.env` if needed). Don't ask them to paste the URL into chat — have them paste it into `.env` themselves.

**Database queries**
Follow the **First run: set up the script** section of `.claude/skills/db-query/SKILL.md`, steps 1–4. Don't run a query afterward.

## 5. Commit and push to the default branch

Skip if nothing changed and nothing is uncommitted.

1. **Collect the setup files.** Run `git status --porcelain`. The setup files are the Northstar files copied in (`.claude/`, `.agents/`, `documents/`, `scripts/`, `CLAUDE.md`, `AGENTS.md`) plus what this run changed (`.gitignore`, `.github/workflows/release.yml`, `scripts/db-query.sh`). Never include `.env`, `scratchpad/`, or `.claude/settings.local.json` — check `.env` is ignored before staging anything. Anything else uncommitted is the developer's own work: leave it out and say so.
2. **Get on the default branch.** If you're on another branch, ask before switching. If switching would carry uncommitted work you're not committing, or git refuses, stop and tell the developer. Then `git fetch` and `git pull --ff-only` if there's a remote; if the branch has diverged, stop and tell them.
3. **Confirm.** Show the file list (grouped by folder, not every file), the commit message, and where it's going (`<remote>/<default branch>`). Ask with `AskUserQuestion`: commit and push / commit only / not now. Wait.
   Commit message: `Set up Northstar` with a short body listing what was turned on (stack filled in, releases, Discord, database queries).
4. **Commit** with `git add -- <the setup files>` (exact paths, never `git add -A`) and `git commit`.
5. **Push** (unless they chose commit only): `git push -u origin <default branch>`. With no remote, skip and say so. If the push is rejected — branch protection, or no permission — don't force it. Offer to push to a `setup/northstar` branch instead and open a PR with `/pr-create`.

## 6. Report and hand off

Show the table from step 1 again with the new statuses, the commit hash and where it was pushed, and anything the developer still has to do by hand (paste the webhook URL, log in to `gh`, push if it didn't go through). If any of those are left, write them to the action items file per `CLAUDE.md` — as a plain setup chat, this skill may write `scratchpad/action-items.md`.

Then name the next step:
- no `documents/northstar.md` → "Run `/draft-northstar` to write your vision doc."
- vision doc but no capability docs → "Run `/draft-capability`."
- both exist → "Run `/onboard` for an overview, or `/draft-spec` to plan the next roadmap step."
