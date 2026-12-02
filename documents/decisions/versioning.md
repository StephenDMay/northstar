# Decision: Versioning

This comes with Northstar. Releases are off until `/repo-setup` installs `.github/workflows/release.yml`; without that file, `/pr-create` skips labels and nothing gets tagged. Change the rules here if your project releases differently, and update `/draft-spec`, `/imp`, and `/pr-create` to match.

## SemVer from git tags; the PR's `release:*` label picks the bump

Git tags are the version. Nothing keeps a version number by hand. The first release is `v0.1.0`.

**Bump rules (while on 0.x):**

- **minor** — a new user-visible feature.
- **patch** — a user-visible bug fix, or a small user-visible change.
- **none** — docs, tests, refactors, CI, dev tooling, skills. Anything users can't see.

No major bumps. `v1.0.0` is tagged by hand at public launch.

**How it flows:**

- `/draft-spec` writes a `Version bump:` line in the spec. `/imp` re-checks it against what was built. `/pr-create` sets the label.
- Each PR gets exactly one label: `release:minor`, `release:patch`, or `release:none`. `/repo-setup` creates the three labels, and `/pr-create` creates any that are missing.
- When the spec's line and the diff disagree, the diff wins.
- Merging a `release:minor` or `release:patch` PR runs `.github/workflows/release.yml`, which bumps the highest `v*` tag and creates the tag plus a GitHub Release with generated notes. `v0.*` releases are marked pre-release.

**Why:** Bug reports need to say which build the user ran. Deciding the bump on the PR makes merging the whole release flow, and one rules doc keeps the three skills from drifting.

**Constraint:** The release workflow is the only thing that creates tags. Don't tag by hand, except `v1.0.0` and cleaning up a bad release (delete the release and its tag; the next merge bumps from the highest remaining tag). Skills point here for the rules instead of copying them.

**Deploy builds need tags:** If the app reads its version from `git describe` at build time, note that CI runners and hosts often do a shallow clone with no tags, so `git describe` falls back to a bare hash even on a release commit. The deploy step must fetch tags (`fetch-depth: 0`, or `git fetch --tags`) or pass the version in some other way.
