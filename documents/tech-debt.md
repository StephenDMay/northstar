# Tech Debt Backlog

Code that works but should be better: smells, slow paths, dead code, risky spots. Add with `/debt-report`, or by hand using the format below. Fix with `/tidy`, which turns a batch of items into a spec for `/imp`. This file holds open items only; closed ones move to `documents/archive/tech-debt.md`.

Not tech debt: broken behavior (bug → `documents/bugs.md`) or new behavior (feature → a roadmap step). Debt big enough to need its own milestone slot goes in master.md Maintenance instead.

**Kind:** `smell` (hard to read or change) · `perf` (slow or wasteful) · `cleanup` (dead code, clutter) · `risk` (works now, likely to break)
**Impact:** `high` (slows every change in the area, or real cost/risk) · `medium` (worth a slot in a cleanup spec) · `low` (fix when you're nearby)
**Status:** `open` · `in spec` (picked up by `/tidy`, being fixed)

Entry format:

```markdown
### T-001 — Short title
- **Found:** YYYY-MM-DD, where/how (e.g. code analysis, PR review)
- **Kind:** smell | perf | cleanup | risk
- **Impact:** high | medium | low
- **Where:** file:line (or package)
- **Status:** open
- **Problem:** what's wrong and why it matters
- **Idea:** suggested fix, if known
```

---

## Open

*(none yet)*
