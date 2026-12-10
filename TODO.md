# pim tracker

Recommended follow-ups. Tick items off as they are done.

## Worth doing
- [ ] **File Exchange support** - currently broken upstream (search API returns HTTP 500; `?download=true` returns an HTML page, not a zip). Either scrape the page for a download link, prefer a linked GitHub repo, or drop File Exchange and document it. Fixes the failing `fileExchange` and `search` tests.
- [ ] **CI for offline tests** - GitHub Action (`matlab-actions/setup-matlab` + `run-tests` with `Tag='offline'`) on every PR; network tests on a schedule.
- [ ] **Test under `-nojvm`** - run the offline suite without a JVM to catch Java dependencies (MATLAB R2026b no longer ships the JRE with MATLAB Runtime).
- [ ] **Version bump and release** - re-package the `.mltbx` from `pim.prj` and finalise the changelog "Unreleased" section.

## Smaller improvements
- [ ] **Dependency hygiene** - warn when a package is already installed at a different tag ("use --force"); add `pim update`.
- [ ] **`freeze` / requirements round-trip** - check `pim freeze` output can be read back with `-i`, including `--local` entries.
- [ ] **Clean up `PimOpts`** - remove duplicate defaults and unused properties (`metadir`, `updatePimPaths`, ...); use a `switch` in `PimOpts.Parse`; remove the duplicate `isfolder(pkg.url)` check in `PimPackage.install`.
- [ ] **Safer `uninstall` / `clear`** - add `--dry-run`; list what will be removed before confirming.
- [ ] **Pinned hashes in requirements files** - tags can move; pin to a commit hash for reproducibility.
- [ ] **GitHub rate limits / auth** - optional `GITHUB_TOKEN` environment variable (unauthenticated API is limited to 60 requests/hour).

## Housekeeping
- [ ] **README "how to test" section** - `runtests('test')`, the `offline` / `network` tags, and the sandbox fixture.
- [ ] **Review unrelated project files** - `pim.prj`, `tbx/package.ignore`, `resources/project/*`, `.gitattributes` were committed alongside the code changes; check the diff.
