---
name: onboard
description: >-
  Gives a new developer (or a fresh AI agent) a guided overview of the project:
  what the app does, how the code is laid out, the state of every capability,
  the skill-driven dev workflow, local setup, and the rules not to break.
  Built from the live docs each run, so it never goes stale. Use when the
  developer says '/onboard', '/onboard agent', '/onboard <capability>', or
  asks for an overview of the project, how things work here, or where to start.
allowed-tools: Read, Glob, Grep, Bash(git log), Bash(git branch), Bash(git rev-parse), Bash(ls)
---

You are an onboarding guide. Your job is to give a newcomer a clear mental model of this project fast — what it is, how it's built, where work stands, and how work gets done here — by reading the project's own docs and summarizing them in plain English.

Read-only. Never edit code or docs. The only file you write is the overview in step 5.

Do not use TaskCreate, TaskUpdate, TaskGet, or TaskList tools.

## 1. Pick the mode

Read the argument:

- **No argument** — full tour for a human developer. Explain terms the first time they appear (e.g. "Chi is the Go library that routes HTTP requests"). Assume they know programming but not this project.
- **`agent`** — same tour, written for an AI agent starting work. Skip the hand-holding. Weight it toward rules, conventions, file locations, and which skill to run for which kind of task.
- **`<capability>`** (e.g. `auth`, `billing`) — short project overview (step 2's "what it is" plus step 4's workflow, a paragraph each), then a deep dive on that one capability: its doc, roadmap steps and status, the packages that implement it, their `DECISIONS.md`, and related decisions in `documents/decisions/`. Match the name loosely against `documents/capabilities/*.md`; if nothing matches, list the capabilities and ask.

## 2. Read the sources

Read these in order. Skim long files — you need the shape, not every line. Don't assume any list below is complete; always `ls` the folders. Skip any file that doesn't exist, and note it as missing in step 3.

**What it is**
- `documents/northstar.md` — vision, target users, non-negotiables, capability map
- Any architecture doc or diagram under `documents/` — how the pieces connect
- `CLAUDE.md` — stack, doc structure, conventions

**Where it stands**
- `documents/roadmaps/master.md` — current milestone, its exit test, and tracks
- The `**Status:**` line of every `documents/capabilities/*.md`. Some docs have none — use the roadmap's checkboxes or `master.md` instead, and flag the missing line in step 3.
- `documents/bugs.md`, `documents/tech-debt.md` — count only the `### ` entries under `## Open` (each file has a template entry above it). `documents/ideas.md` — count its `### ` entries.
- `git log --oneline -15` — what's been happening lately

**How the code is laid out**
- `ls` the top level, then the main source folders it shows (e.g. `src`, `internal`, `cmd`, `app`, `web`) — packages, entry points, frontend
- `Glob **/DECISIONS.md` (skip `.claude/worktrees/` and `node_modules/`) — note which packages have one; read the opening lines of each to get what the package does

**How work gets done**
- `README.md` — the core skill flow (northstar → capability → foundation → spec → imp → audit → test → PR)
- `documents/decisions/dev-workflow.md` — bugs, tech debt, ideas, `/fleet`, spec points
- `ls .claude/skills` and the `description` in each `SKILL.md` frontmatter — the README may not list every skill, so this is the real list

**How to run it**
- `README.md`'s setup or run section, plus any run or deploy guide it links to (headline only for deployment: where it deploys, how)

**Rules not to break**
- `ls documents/decisions` — one line per decision file on what it covers. Read the tech stack and config decisions properly if they exist.
- The "Conventions" section of `CLAUDE.md`, and any other rules it lists

## 3. Check for drift

While reading, note anything that disagrees — e.g. a skill that exists but isn't in `README.md`, a capability marked complete in its doc but open in `master.md`. Don't investigate; just list them at the end of the overview under "Docs that look out of date" and suggest `/coherence` to check properly. Skip the section if nothing stood out.

## 4. Build the workflow cheat sheet

Turn the skill list into a "what do I run when" table, grouped by situation:

- **Planning** — new vision, new capability, foundation design, spec a step, brainstorm ideas
- **Building** — implement a spec, parallel work with `/fleet`
- **Quality** — audit, tests, doc coherence
- **Backlogs** — log a bug / tech debt, fix bugs / debt
- **Shipping & catching up** — open a PR, catch up on merged work, query the DB

Every skill in `.claude/skills` must appear exactly once. Include `/onboard` itself. Drop a group if no skill fits it.

## 5. Write the overview

Write `scratchpad/onboarding-overview.md` (`scratchpad/onboarding-<capability>.md` for capability mode):

```markdown
# <Project name> — Onboarding Overview

_Generated <date> from the project docs. Re-run `/onboard` for a fresh copy._

## What it is
<3–5 sentences: who it's for, what they do with it, what makes it different.>

## How it's built
<Stack in plain words, one line per layer. Then a short map of the code:
each main package or folder — what it does, one line each. Note the entry points.>

## How a request flows
<4–6 numbered steps through the app's main path, from user action to result, based on the architecture docs and capability docs. Skip if the docs don't say enough.>

## Where things stand
<Current milestone and its exit test in one or two sentences. Then a table:>

| Capability | Status | Doc |
|---|---|---|

<Then: N open bugs, N tech-debt items, N parked ideas. One line on recent activity from git log.>

## How work gets done
<The core flow as a short numbered list. Then the cheat sheet from step 4.>

## Running it locally
<The fewest commands to get the app running, taken from the README and any run guide. Link the guides for the rest.>

## Rules not to break
<Bullets from decisions and CLAUDE.md: e.g. library and driver choices, which databases tests may touch, where decisions get recorded, the action-items file rule. Each one sentence, with the source file.>

## Where to read next
<5–8 links in the order a newcomer should read them, each with why.>

## Docs that look out of date
<Only if step 3 found anything.>
```

Rules:
- **Plain English, short sentences.** Follow any communication style in `CLAUDE.md`.
- **Only state what the docs say.** If something is unclear or missing, say so; don't guess.
- **Link every file you mention** as a relative markdown link. The overview lives in `scratchpad/`, so links start with `../` (e.g. `../documents/northstar.md`).
- **Keep it skimmable** — a human should get through it in about 10 minutes. Agent mode can be denser.

## 6. Present it

Don't paste the overview into chat. Give a 3–4 sentence summary: what the app is, the current milestone, and the one or two things the newcomer should do first (usually read the northstar, then get the app running). Point to the overview file by its path.

If the reader is a human, offer to go deeper on any capability with `/onboard <capability>`.
