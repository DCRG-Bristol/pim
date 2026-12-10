# pim tracker

Recommended follow-ups. Tick items off as they are done.

## Still to do
- [ ] **README "how to test" section** - `runtests('test')`, the `offline` / `network` tags, the sandbox fixture, and `matlab -nojvm -batch` (see "Checking a change" below).
- [ ] **Review unrelated project files** - `pim.prj`, `tbx/package.ignore`, `resources/project/*`, `.gitattributes` were committed alongside the code changes; check the diff.
- [ ] **Publish the `.mltbx`** - 3.0.0 is built (`matlab.addons.toolbox.packageToolbox('pim.prj')` writes `pim.mltbx`, which is git-ignored, and it records version 3.0.0). After merging, attach it to a GitHub release, as the docs' quickstart sends people there.

## Done
- [x] **File Exchange: made unsupported** - search, urls and tests removed; File Exchange urls give an error pointing at the linked GitHub repo.
- [x] **Test under `-nojvm`** - offline suite passes on R2026b with `-nojvm`, and on R2025a / R2025b.
- [x] **Version bump** - 3.0.0 (breaking: File Exchange and `--github-first` removed, `pim freeze` output is now a requirements file).
- [x] **Dependency hygiene** - installing an installed package says so, and warns if the tag differs; `pim update [name]` added. A failed `--force` / update puts the previous copy back.
- [x] **`freeze` / requirements round-trip** - `pim freeze` prints a requirements file (`-o file` to save it); tested with copied, in-place (`-e`) and git packages, including a path with spaces.
- [x] **Clean up `PimOpts`** - duplicate defaults and unused options removed, `switch`-based parser, duplicate `isfolder(pkg.url)` check removed.
- [x] **`pim set` removed** - it hadn't worked since 2.2.0. Packages used in place (`-e`) now re-read `pathlist.txt` every time pim runs, so editing it is picked up by `pim init`; copied packages pick changes up with `pim update`. `pim init` also drops folders of a package that are no longer wanted from the path.
- [x] **Names from `version.txt`** - line 1 version, optional line 2 name; `pim install -u <folder or url>` can leave the name out (for a url it is read after download, via a staging folder; falls back to the folder / repo name); mismatches and duplicate names warn.
- [x] **Safer `uninstall` / `clear`** - list what will be removed (and whether the folder is kept), `--dry-run` on install, uninstall, update, clear and init.

## Ideas
- [ ] **Package dependencies** - design so far: a `requirements.txt` shipped in the package (same format as `pim install -i`, so `baff -u <url> -t <tag>`); a dependency is satisfied by any installed package whose name *or* version.txt name matches, whatever its source; a local `-e` copy always wins over fetching a remote one; no version solver (first installed wins, with the existing tag warning); never auto-remove on uninstall but warn "required by ..."; `pim init` only warns about missing ones; do not pass `--force` on to dependencies (their `install.m` still asks); reject `--local` lines in a package's requirements. Needs pim 3.0+ (older pim silently ignores the file).

## Decided against
- **CI** - changes are rare (about once a year), so check locally instead.
- **Pinned commit hashes in requirements files** - not needed: `-t <hash>` already installs a GitHub commit if you want to pin one by hand. (`pim freeze` already pins packages installed by name to the release that was found.)
- **`GITHUB_TOKEN` support** - sharing a token with the group is flaky, and most people won't know how to get one. A rate-limited search now gives a clear message suggesting `-u <repo url>`.

## Noticed along the way
- [ ] **Update for packages installed by older pim versions** - an entry saved before 3.0.0 doesn't record whether it was found by searching, so `pim update` re-downloads the same release for it. Reinstall such a package once (`pim install name --force`) and update works from then on.

## Checking a change
Offline tests, without a JVM (what the tracker's `-nojvm` item meant):

    matlab -nojvm -batch "addpath('tbx'); r = runtests('test','Tag','offline'); disp(table(r)); exit(any([r.Failed]))"

Network tests hit GitHub's unauthenticated API (60 requests an hour), so run them sparingly: `runtests('test','Tag','network')`.
