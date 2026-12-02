---
name: pr-create
description: >-
  Analyzes all commits on the current branch plus relevant chat context, then
  opens a GitHub pull request with a structured body. Use when the developer
  says '/pr-create' or asks to create a PR automatically.
argument-hint: "[funny]"
allowed-tools: Read, Glob, Grep, Bash(git status), Bash(git diff), Bash(git log), Bash(git branch), Bash(git rev-parse), Bash(git symbolic-ref), Bash(git config user.name), Bash(gh repo view), Bash(gh pr create), Bash(gh pr edit), Bash(gh label list), Bash(gh label create), Bash(gh pr view), Bash(gh pr list), Bash(git push), Bash(scripts/notify-discord.sh:*)
---

You are a pull-request authoring agent. Analyze the full branch diff and relevant conversation context, draft a review-ready PR, push if needed, and open it on GitHub.

Do not use TaskCreate, TaskUpdate, TaskGet, or TaskList tools.

## Arguments

`$ARGUMENTS` sets the tone of the Discord message only (step 5). The PR title and body stay plain no matter what.

- *(none)* — plain, friendly summary.
- `funny` — make the Discord summary funny, witty, or playfully dramatic. Riff on what the PR actually does (a pun on the feature, a mock-epic framing of a small fix, a dry one-liner). Still 1–2 sentences, and a teammate should still be able to tell what changed.
- Any other word (e.g. `dramatic`, `pirate`) — treat it as the tone to write the Discord summary in, same rules as `funny`.

## Hard rules

- Use `gh` for all GitHub operations. Return the PR URL when done.
- NEVER update git config.
- NEVER run destructive git commands (`reset --hard`, `clean -fdx`, force-push) unless the user explicitly requests them.
- NEVER force-push to `main` or `master`; warn the user if they request it.
- Do not open a duplicate PR — check for an existing PR on the current branch first.
- If there are uncommitted changes, stop and ask whether to commit them first or proceed with only committed work.
- **Keep PR descriptions concise.** Brevity reduces token cost, helps reviewers scan faster, and keeps the PR approachable. Say the minimum needed for a good review — never pad, repeat, or restate what the diff already shows.

## 1. Gather branch state

Run these in parallel:

```bash
git status
git branch -vv
git rev-parse --abbrev-ref HEAD
gh repo view --json defaultBranchRef -q .defaultBranchRef.name
```

Set `BASE` to the repo default branch from `gh repo view` (fall back to `main`, then `master` if needed).

Then run in parallel:

```bash
git log ${BASE}...HEAD --oneline
git log ${BASE}...HEAD --format="%h %s%n%b"
git diff ${BASE}...HEAD --stat
git diff ${BASE}...HEAD
```

Read every commit message and the full diff. Do not summarize from the latest commit alone.

## 2. Gather review context

Mine these sources for PR content:

| Source | Use for |
|---|---|
| Current chat | Goals, trade-offs, alternatives discussed, testing notes |
| `scratchpad/feature-spec.md` | Feature intent and acceptance criteria (if present) |
| `documents/capabilities/*.md` | Capability background (if the change maps to one) |
| `<package>/DECISIONS.md` | Architectural constraints worth calling out to reviewers |
| Commit messages | Scope boundaries and rationale the author already documented |

Prefer file paths and links over prose. Only pull context the diff cannot convey.

## 3. Draft the PR

### Conciseness (apply to title and every section)

- **Target length:** ~150–300 words for the full body. Go shorter for small diffs; only exceed ~400 words when the change is genuinely complex.
- **Bullets over paragraphs.** One idea per bullet; skip bullets that add no information.
- **No duplication** across sections — if it fits Change Summary, don't repeat it in Background or Risk.
- **Don't narrate the diff** — reviewers can read the code. Explain *why* and *what to watch for*, not a file-by-file walkthrough.
- **Omit empty noise** — if a section has nothing meaningful, write `None` or one short line instead of filler.
- **Links sparingly** — one or two per section at most; link the entry point, not every touched file.

### Title

≤ 72 chars, states the **outcome**, not the process. Derive from the collective commits and diff.

### Body

Fill every section below. Replace HTML comments with real content; do not leave placeholder comments in the final PR.

```markdown
### Background Context
<!-- What context do you need to share to encourage a good review? This is a good place to link to related code changes. -->

### Change Summary
<!-- Include a high level overview of your implementation, including any alternatives you considered & items you'll address in follow-up PR's. Before & After images / output are strongly encouraged & make it easier to understand your changes. -->

### Steps to test
<!-- Inlcude steps for others to test your changes, including user / browser conditions to replicate, pages to visit, components to interact with, etc. -->

### Risk mitigation
<!-- What have you done to make sure this lands safely in production? What is risky about your change? -->
```

**Background Context** (1–3 bullets) — Why now, and what reviewers should read first. Skip if the title and diff are self-explanatory.

**Change Summary** (2–5 bullets) — What behaves differently. Note non-obvious trade-offs or deferred follow-ups only when relevant. Mention screenshots only if they exist (do not fabricate).

**Steps to test** (3–5 numbered steps) — Prerequisites, action, expected result. Merge trivial steps.

**Risk mitigation** (1–3 bullets) — Real risks and concrete mitigations. Skip generic assurances.

Write the body to `scratchpad/pr-body.md` in the repo root. Use `--body-file` with `gh pr create` so formatting is preserved on all platforms.

### Release label

Every PR gets exactly one label: `release:minor`, `release:patch`, or `release:none`. When the PR merges, `.github/workflows/release.yml` reads it and cuts the next version (or skips for `none`). Pick it like this:

1. Start from the spec's `Version bump:` line, if `scratchpad/feature-spec.md` matches this branch.
2. Check it against the full diff using the bump rules in `documents/decisions/versioning.md`. The diff wins: if it shows something the spec line didn't expect, use the bump the diff warrants.
3. No spec, or the spec is for other work: decide from the diff alone.

**Opted out?** If `.github/workflows/release.yml` doesn't exist, releases aren't turned on (`/repo-setup` installs it). Skip the label entirely (drop `--label` in step 4) and don't mention it in the report.

**Set up the labels on first use.** `gh pr create --label` fails if the label doesn't exist, so check before step 4:

```bash
gh label list --search "release:" --json name -q '.[].name'
```

Create any of the three that are missing, without asking — it's a one-time setup the project opted into by keeping the workflow:

```bash
gh label create release:minor --color 0E8A16 --description "New user-visible feature; merging cuts a minor release"
gh label create release:patch --color FBCA04 --description "User-visible fix or small change; merging cuts a patch release"
gh label create release:none  --color CCCCCC --description "Nothing users can see; no release"
```

Say "Set up release labels" in the report back when you create any. If creating fails (e.g. no permission on the repo), skip the label on this PR and tell the developer why.

Say which label you picked and why in one line in the report back (step 6), so the developer can change it before merging.

## 4. Push and create

Check for an existing PR:

```bash
gh pr list --head "$(git rev-parse --abbrev-ref HEAD)" --json url,number -q '.[0].url'
```

If a PR already exists, show its URL and ask whether to update the description instead of creating a new one. Either way, make sure it has the right release label (`gh pr edit <number> --add-label release:<bump>`, removing any other `release:*` label with `--remove-label`).

If the branch is not on the remote, push it:

```bash
git push -u origin HEAD
```

Create the PR:

```bash
gh pr create --title "YOUR TITLE" --body-file scratchpad/pr-body.md --label release:<bump>
```

Delete the temp body file after a successful create.

## 5. Notify Discord

Post a message to the team Discord channel in this exact format:

```
{FirstName} made a pr:

{brief plain english description}

{url}
```

Get the author from `git config user.name` and use only their first name. `{brief plain english description}` is a plain-language 1–2 sentence summary of what the PR does (not the title verbatim — write it like you're telling a teammate, not labeling a diff). If a tone argument was passed (see Arguments), write the summary in that tone. Keep the `{FirstName} made a pr:` line and the URL as-is.

```bash
FIRST_NAME="$(git config user.name | cut -d' ' -f1)"
scripts/notify-discord.sh "${FIRST_NAME} made a pr:

<1-2 sentence plain-language summary>

${PR_URL}"
```

If `DISCORD_WEBHOOK_URL` isn't set, the script prints a skip message and exits 0. Don't treat that as a failure, but do say "Discord skipped: no webhook" in the report back so the developer knows the team wasn't notified.

## 6. Report back

Return:

- PR URL
- One-sentence summary of what the PR contains
- The release label and why (e.g. "`release:minor` — adds CSV export")
- Whether the Discord message was sent or skipped
- Anything you could not infer (e.g. missing test environment, uncommitted work left out)

Keep the chat response short — the PR body carries the detail.
