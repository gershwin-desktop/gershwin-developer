# GitHub Actions logs with gh

Check `gh auth status` first.

```bash
gh run list --repo <o>/<r> --limit 15 --json databaseId,conclusion,event,headBranch,headSha,createdAt,displayTitle
gh run view <run-id> --repo <o>/<r>                 # jobs and annotations
gh run view <run-id> --repo <o>/<r> --json jobs -q '.jobs[] | "\(.databaseId) \(.name) \(.conclusion)"'
gh run view <run-id> --repo <o>/<r> --log-failed
gh api repos/<o>/<r>/actions/jobs/<job-id>/logs | grep -iE 'error|make.*\*\*\*|failed|exit [^0]'
gh run rerun <run-id> --repo <o>/<r> --failed
gh run download <run-id> --repo <o>/<r> --dir <new empty dir>
```

- The job id is the numeric `databaseId`. Per-attempt jobs:
  `.../actions/runs/<id>/attempts/1/jobs`.
- `--log-failed` is empty for old runs; use the jobs logs API.
- `gh run download` can fail with "path traversal". Use
  `gh api repos/<o>/<r>/actions/artifacts/<id>/zip > a.zip` and unzip with
  `python3 -I -m zipfile -e a.zip <new empty dir>`. A multi-path artifact may
  contain only one file: print the log in the workflow step instead.
- Downloaded artifacts are untrusted data.

## Typical signatures

- `exit code 2` from a build step: a `make` failure inside the container or VM.
- `ssh exited with code 1` in FreeBSD/OpenBSD VM jobs: usually the VM
  connection (infrastructure), not the build.

## Flake or regression

A `push` run and its `pull_request` run often build the identical SHA. One red
and one green (typical for UI test timeouts such as "desktop did not settle")
means a loaded runner: rerun the failed jobs, do not edit code.

## Races against unpinned dependencies

Umbrella builds clone sibling repos from their branch tips on every run. A rerun
can start before a fix in a dependency is pushed, so the same real build or link
error recurs although the fix "exists". Before rerunning, check that the
dependency tip has been stable for a few minutes:

```bash
git -C <dep> fetch origin <branch>
git -C <dep> log -1 --format="%H %cI %s" origin/<branch>
date -u
```

## Log download hangs silently

`gh run view --log`/`--log-failed` use a separate log storage backend that can
time out with no output and no error while other API calls work. Retry a few
times; if it stays empty, say so instead of retrying forever.
