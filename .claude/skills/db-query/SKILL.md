---
name: db-query
description: >-
  Run a SQL query against the project database via scripts/db-query.sh.
  Use when the developer says '/db-query <sql>' or asks to check, inspect,
  or fix something directly in the database. Reads run immediately; writes
  are flagged for confirmation before running. On first use, sets up
  scripts/db-query.sh for the project's database.
allowed-tools: Read, Write, Glob, Grep, Bash(scripts/db-query.sh), Bash(chmod +x scripts/db-query.sh)
---

Run one SQL statement against the database using `scripts/db-query.sh`. The script reads the connection string from `.env` (or the shell) and runs the query with the database's command-line client.

## First run: set up the script

If `scripts/db-query.sh` exists, skip to **Input**.

If it doesn't, this project hasn't connected `/db-query` to its database yet. Set it up once, before running any query:

1. **Find the database.** Check the stack in `CLAUDE.md` and `documents/decisions/` (e.g. a tech-stack decision), then `.env.example`, `docker-compose.yml`, or config files for the connection setting. Note the engine (PostgreSQL, MySQL, SQLite, …) and the env var that holds the connection string. Never print secret values from `.env` — read only the variable names.
2. **Confirm with the developer** in one message: the engine, the env var name (default `DATABASE_URL`), and the client the script will call (`psql`, `mysql`, `sqlite3`, …). Wait for an OK.
3. **Write `scripts/db-query.sh`.** For PostgreSQL, copy `.claude/skills/db-query/db-query.postgres.sh` and change only what step 2 changed (e.g. the env var name). For another engine, use that file as the pattern and swap the client call. Whatever the engine, the script must:
   - load the env var from the shell, then `.env` (parsed line by line, not `source`d), falling back to the main checkout's `.env` in a worktree;
   - exit with a clear message if the env var or the client is missing;
   - take exactly one SQL statement as its argument and stop on the first error.
4. `chmod +x scripts/db-query.sh`, then tell the developer it's set up, and that it's worth committing so the team and `/fleet` workers share it. If the database only runs in a container (no client on the host), say so and offer to add a `docker compose exec` fallback — limited to the local dev database, never a shared or production one.

Then carry on with the query.

## Input

`$ARGUMENTS` is the SQL query. If empty, ask the developer for the query before doing anything else.

## Classify before running

Look at the statement's leading keyword (case-insensitive, ignoring leading whitespace/comments):

- **Read** — `SELECT`, `EXPLAIN`, `SHOW`, `WITH ... SELECT`. Run immediately, no confirmation needed.
- **Write** — anything else: `INSERT`, `UPDATE`, `DELETE`, `TRUNCATE`, `DROP`, `ALTER`, `CREATE`, `GRANT`, `REVOKE`, `MERGE`, or a multi-statement string mixing reads and writes.

## Write confirmation

For any write, before running it:

1. Show the developer the exact SQL you're about to run.
2. State in one sentence what it does (which table, what changes, roughly how many rows if that's knowable from a quick read of the query — e.g. an unbounded `UPDATE`/`DELETE` with no `WHERE` clause is worth calling out explicitly as affecting every row).
3. Ask for explicit confirmation (use AskUserQuestion) before invoking the script. Do not run the write until confirmed.

Never chain a confirmed write with additional unconfirmed writes — one query in, one confirmation, one run.

## Running

```bash
scripts/db-query.sh "<the query>"
```

Report the output back to the developer as-is. On error, show the error — don't retry with a modified query without checking back in first.
