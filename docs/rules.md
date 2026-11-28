# Rules (what broke -> rule)

Each rule ends in `[check: ...]` (a lint in scripts/rules-check.sh, or the script or hook that enforces it) or `[judgment]`.
scripts/rules-check.sh refuses an untagged rule and runs the lints; scripts/pre-push.sh runs it before every push and needs a
scripts/ci-local.sh receipt for each library a push to main changes.

- A pinned fetch of a sibling library became the sibling at HEAD, and json, msgpack and toml lost their prop smoke step because proptest 0.2
  imports `mproptest` -> a library that stops fetching a pinned dependency runs its gate against the sibling before the change is committed. [judgment]
- gguf's gates took `git rev-parse --show-toplevel` for the library root, which is the repository root here -> a script finds its root from its own
  path (`dirname "$0"`), never from git. [check: lint:root-from-git]
- subprocess carried a vendored `src/posix` older than `libs/posix` (no `spawn_pair`, a 107 byte `sun_path` limit) -> a library does not vendor
  a sibling; it includes `../<name>/src`. [check: lint:no-vendored-sibling]
- `uv sync` in a library rewrites its `uv.lock` -> CI runs inside a clone and a local run restores the lock files before committing. [check: scripts/ci-local.sh]
- args and zip went red on ubuntu-26.04: `uv python find 3.14` and `uv sync` took the system CPython 3.14.4, whose argparse and zipfile
  output differ from 3.14.10 -> an oracle Python is pinned to the exact patch (`uv python find 3.14.10`, `.python-version`), never a minor. [check: lint:python-patch-pin]
- A before/after check of a cv fix ran the same binary twice: `tests/supervision/build_all.sh` skips a binary that exists -> delete
  `build/<stem>` (or check its mtime) before calling a rebuild a proof. [judgment]
- cv's yolo split went red on GitHub only: supervision lists images in readdir order, and ext4 orders by a per-fs hash
  -> a port and its oracle list a directory sorted (Mojo `sort`, oracle patched in gen_datasets.py), never readdir order. [judgment]
- A readdir A/B on a 3-image fixture passed by chance -> an order test uses a fixture large enough that a different
  order changes the result (s3: 11 images), and clears driver output dirs (build/ds-out) between runs. [judgment]
- 15 ci.sh ran `uv sync` only when MOJO was unset; on the nightly matrix the oracle died, check.sh counted 0 scenarios
  and printed PASS, every mutant survived -> setup that a gate needs runs on every toolchain path, and a gate that
  counts its cases fails on zero (a skip is never a pass). [judgment]
- A test client wrote 4 MiB before reading against a server that pauses reads at max_out; it passed wherever kernel
  buffers held the backlog -> bound a test peer's in-flight bytes to what the protocol guarantees, and reproduce
  buffer-size flakes in `unshare -rn` with small tcp_rmem/tcp_wmem. [judgment]
- aio timers asserted a 2 ms worst-case lateness on a shared runner -> a timing gate on CI asserts order and a
  median, plus a generous cap; one preemption must not decide it. [judgment]
- Mojo 1.3 nightly -O3 drops digits from an append-`u % 10`-then-reverse loop over UInt64 (log `_int`); -O0 and 1.2
  are correct -> integer-to-text fills a pre-sized buffer from the back; a nightly-only output diff gets an -O0/-O3
  A/B before any oracle theory. [judgment]
- `gpu-wait run` does not pass the caller's environment: a nightly run as `MOJO=... gpu-wait run -- ci.sh` silently
  used the stable pin and "passed" (imkit, vattn) -> pass toolchain overrides with `--env MOJO=...`, and check the log
  names the toolchain under test before counting a result. [judgment]
- Commits from 2026-11-04 carried a tool co-author trailer and put a bot in the GitHub contributor list -> the global git
  gate (~/iTools/git-hooks, core.hooksPath) refuses such commits and pushes, failing closed; a history found with them
  is rewritten (git filter-repo, trees compared) before anything else. [check: ~/iTools/git-hooks/pre-push, ~/iTools/git-hooks/commit-msg]
- I told modular "-O0..-O2 are correct" from x86-64 runs only; on arm64 -O2 miscompiled too -> a compiler-bug claim names
  the platform it was measured on, and a workaround is stated only for platforms that ran it. [judgment]
- The zstd v0.4.0 note scaffolded on `monorepo` listed every v0.3.0 commit again: they were pushed as cherry-picks, so
  the originals are not ancestors of the tag, and after the merge-back no `git log` range or `--cherry-pick` filter
  drops them -> `release-note new` runs on the clean branch off `origin/main` that will be pushed, never on `monorepo`. [judgment]
- Claude stayed in the Contributors sidebar of seven per-library repos after their histories were rewritten: each kept
  `refs/pull/1/head`, a merged PR's head commit with the old trailer, and no push can delete a pull ref; the repos were
  deleted -> a history check runs on a `git clone --mirror` (every ref, `refs/pull/*` included), and a commit that
  could carry a trailer never goes through a pull request before the history check passes. [judgment]
- cv, gpunet and mcvd kept main red for a week: a library that builds GPU code compiled with no accelerator target on the
  GPU-less runner ("target 'unknown'"), one gate needed a local checkout, one library had no scripts/ci.sh -> a build that
  links GPU code names `--target-accelerator` when `--print-effective-target` shows none, and a library a runner cannot
  run carries a CI-LOCAL file (ci-plan.sh skips it and says so); a GPU-hidden bwrap run of scripts/ci.sh is the local check. [check: scripts/ci-plan.sh, scripts/ci-local.sh]
- lib-ship reported published tins as `bump shelf` and searched prefix.dev under the shelf name: `shelf info` lists versions
  newest first, and shelf and conda names differ (mojo-tls-amarbaro, mojo-tls) -> a tool reading another tool's listing
  takes the max by version sort, never the first or last line, and each channel is queried by that channel's own name. [judgment]
- cv's fs3 rows passed in a fresh local worktree and failed on the runner twice: the oracle called the system python3 and
  an Arch font path, both present on this box -> an oracle runs in the venv's interpreter (`sys.executable`) and reads
  inputs from the repo (vendored font, with its licence), and a local runner check hides what the runner lacks (bwrap
  tmpfs over the GPU nodes and system fonts), not only the GPU. [check: lint:oracle-venv-inputs, scripts/ci-local.sh]
- The third try failed on the runner again: cv's screenParse shells out to screen-ocr, an iTools wrapper on this box's
  PATH, and swallows its error -> a local runner check also drops ~/iTools from PATH, and a row that needs a tool the
  repo does not ship reports LOCAL under CI (counted, never a pass) instead of failing on an empty answer. [check: scripts/ci-local.sh, scripts/pre-push.sh]
- A background run of cv's ci.sh reported exit 0 while ci.sh had failed: the wrapper ended in `echo exit=$? >> log`, so
  the job's status was the echo's -> the verdict of a check is the checked script's own exit code and its last line,
  both recorded (ci-local.sh writes a receipt only on exit 0 with a final PASS). [check: scripts/ci-local.sh]
- Rules lived as prose: each held only while someone reread it, and three of today's CI misses broke rules already
  written down -> every rule names the check that enforces it or says `[judgment]`, and rules-check.sh runs the lints
  and refuses an untagged rule before every push. [check: scripts/rules-check.sh, scripts/pre-push.sh]
- The heaptide, corewait and wavewait --gui windows were about to ship without the amarbaro logo because imkit had no
  line or circle primitive -> a library serves the tools that use it: a tool that needs what a library lacks gets it
  added here (own check, own release note), never a cut feature or a workaround in the tool. [judgment]
