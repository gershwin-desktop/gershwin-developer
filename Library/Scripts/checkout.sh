#!/bin/sh
set -e

# The upstream (non-Gershwin) libraries are pinned by default, so the tree we
# build is the tree Library/Patches/ was written against. Track their moving
# HEADs instead — e.g. to check whether a pin can be advanced — with:
#   PINNED=0 ./Library/Scripts/checkout.sh
# Gershwin's own repositories are never pinned; they always track their branch.
#
# Build against a feature branch where it exists (e.g. a "dev" channel) with:
#   BRANCH=dev ./Library/Scripts/checkout.sh
# For each repo that HAS the branch on its remote it is cloned/checked out;
# repos without it fall back to their default branch. Unset (the default)
# leaves behaviour identical to before.

PINNED="${PINNED:-1}"

# Repositories to skip cloning/updating, given as a space- or comma-separated
# list of repo names (e.g. SKIP_REPOS="gershwin-filer"). Useful when the
# source tree for a repo is provided by other means, such as a CI checkout of
# the repo under test.
SKIP_REPOS="${SKIP_REPOS:-}"
SKIP_REPOS=$(printf '%s' "$SKIP_REPOS" | tr ',' ' ')

# Optional branch to prefer for every repo that has it (e.g. BRANCH=dev). A repo
# without the branch silently falls back to its default branch, so a partial
# rollout works. Independent of PINNED: the pinned upstream libs don't carry
# such a branch, so their pins are unaffected.
BRANCH="${BRANCH:-}"

# On GitHub Actions, prefer the dev branch automatically when the run is for
# dev: the workflow's PR head branch, PR base branch, or the branch the run
# was dispatched from is 'dev'.  This is what makes a "Dev" run test the dev
# snapshots of the gershwin repos (which carry the uitests) without touching
# the workflow.  An explicit BRANCH= still wins.
if [ -z "$BRANCH" ]; then
  for _ref in "${GITHUB_HEAD_REF:-}" "${GITHUB_BASE_REF:-}" "${GITHUB_REF#refs/heads/}"
  do
    if [ "$_ref" = "dev" ]; then
      BRANCH=dev
      echo "Detected a dev run; preferring the dev branch for Gershwin repos."
      break
    fi
  done
fi

# A local run from a gershwin-developer checkout on dev builds dev too: the
# build system's own branch is the channel the user chose, and building the
# default branches from a dev checkout installed an old Eau main next to a dev
# WindowManager (title bars with both button sets). A detached checkout counts
# as dev when its commit is on origin/dev but not yet on origin/main, which is
# what a worktree made from a dev commit looks like. An explicit BRANCH= wins.
if [ -z "$BRANCH" ]; then
  _self_dir="$(cd "$(dirname "$0")/../.." && pwd)"
  _self_branch=$(git -C "$_self_dir" rev-parse --abbrev-ref HEAD 2>/dev/null || true)
  if [ "$_self_branch" = "dev" ]; then
    BRANCH=dev
  elif [ "$_self_branch" = "HEAD" ] \
       && git -C "$_self_dir" merge-base --is-ancestor HEAD origin/dev 2>/dev/null \
       && ! git -C "$_self_dir" merge-base --is-ancestor HEAD origin/main 2>/dev/null; then
    BRANCH=dev
  fi
  if [ "$BRANCH" = "dev" ]; then
    echo "gershwin-developer is on dev; preferring the dev branch for Gershwin repos."
  fi
fi

# SHALLOW=1 clones every repository with its newest commit only and without
# the other branches. The live images set it: the history of ~19 repositories
# is several hundred MB that nobody on a live system reads, and git packs do
# not compress any further in the image. Software Update and this script keep
# working on such a tree; they fetch a branch or a pinned commit they do not
# have yet with --depth 1 instead of pulling in the whole history. Unset (the
# default) clones the full history, as a development machine wants it.
# Unset in a gershwin-developer that is itself a shallow clone, which is how
# every image clones it, means SHALLOW=1 as well: an image that forgets to
# set it still ships no history. SHALLOW=0 asks for the full history anyway.
if [ -z "${SHALLOW:-}" ]; then
    SHALLOW=0
    if [ "$(git -C "$(dirname "$0")/../.." rev-parse --is-shallow-repository 2>/dev/null)" = true ]; then
        SHALLOW=1
        echo "gershwin-developer is a shallow clone; cloning every repository with its newest commit only."
    fi
fi

ON_BRANCH=""     # repos actually placed on $BRANCH (for the end-of-run summary)

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPOS_DIR="$SCRIPT_DIR/../Sources"

# The repository list, clone order, upstream pins and per-repo restart flag
# all live in Library/Repositories.csv - the same file Software Update reads
# - so there is exactly one place to change them. CSV rather than a plist so
# plain awk/cut can read it before GNUstep exists on a fresh machine; no
# field here (name, URL, sha) ever contains a comma, so no quoting is needed.
REPOS_CSV="$SCRIPT_DIR/../Repositories.csv"

# The platform this checkout is for, in the words of the Platforms column of
# Repositories.csv: "windows" inside MSYS2/MinGW, "unix" everywhere else.
case "$(uname -s)" in
    MINGW*|MSYS*|CYGWIN*) HOST_PLATFORM=windows ;;
    *)                    HOST_PLATFORM=unix ;;
esac

# Names of every repository for this platform, in the order Repositories.csv
# lists them. A repository with a Platforms column that does not name this
# platform (the Windows theme, outside Windows) is not cloned, and Software
# Update does not list it either.
list_repo_names() {
    awk -F, -v host="$HOST_PLATFORM" '
        /^#/ { next }
        $1 == "" || $1 == "Name" { next }
        $5 != "" {
            n = split($5, p, " "); ok = 0
            for (i = 1; i <= n; i++) if (p[i] == host) ok = 1
            if (!ok) next
        }
        { print $1 }' "$REPOS_CSV"
}

# The clone URL for repo $1.
url_for() {
    awk -F, -v name="$1" '/^#/ { next } $1 == name { print $2; exit }' "$REPOS_CSV"
}

# The pinned commit for repo $1, or nothing if it is not pinned.
pin_for() {
    awk -F, -v name="$1" '/^#/ { next } $1 == name { print $3; exit }' "$REPOS_CSV"
}

# Whether the repository in the current directory is a shallow clone. Asked
# of each repository rather than taken from $SHALLOW, so that updating a tree
# a live image left behind never deepens it by accident.
is_shallow() {
    [ "$(git rev-parse --is-shallow-repository)" = true ]
}

# Makes origin/$1 exist in the current repository. A shallow clone, like any
# --single-branch clone, fetches only the branch it was cloned from, so
# checking out another one (BRANCH=dev on a tree cloned from main, or back)
# needs that branch added to the fetch refspec and fetched first.
ensure_branch() {
    git rev-parse -q --verify "refs/remotes/origin/$1" >/dev/null && return 0
    echo "  fetching branch '$1', which this clone does not track yet"
    git remote set-branches --add origin "$1"
    if is_shallow; then
        git fetch --depth 1 origin "$1"
    else
        git fetch origin "$1"
    fi
}

# Makes commit $1 present in the current repository. A shallow clone holds
# the branch tip only, and a pin is usually older than that; git can fetch a
# single commit by its full id but not by an abbreviation, so an abbreviated
# pin that is missing is an error in Repositories.csv rather than something
# to work around here.
ensure_commit() {
    git cat-file -e "$1^{commit}" 2>/dev/null && return 0
    case "$1" in
        *[!0-9a-f]*) ;;
        *) if [ "${#1}" -eq 40 ]; then
               if is_shallow; then
                   git fetch --depth 1 origin "$1"
               else
                   git fetch origin "$1"
               fi
               return 0
           fi ;;
    esac
    echo "error: pinned commit '$1' is not in $(basename "$PWD") and is not a full 40-character sha that could be fetched" >&2
    exit 1
}

mkdir -p "$REPOS_DIR"
cd "$REPOS_DIR"

for NAME in $(list_repo_names); do
    REPO=$(url_for "$NAME")

    # Repositories.csv names gershwin-developer so that Software Update lists
    # it, but this checkout is gershwin-developer (self-update.sh refreshes
    # it). A second clone in Library/Sources was updated by Software Update
    # while the scripts and package lists kept being read from here.
    if [ "$NAME" = "gershwin-developer" ]; then
        continue
    fi

    case " $SKIP_REPOS " in
        *" $NAME "*)
            echo "Skipping $NAME (in SKIP_REPOS)..."
            continue
            ;;
    esac

    # Resolve which branch to use for this repo. $BRANCH is generic — any branch
    # name works (e.g. BRANCH=dev, or a feature branch you want to test). Probed
    # in the parent shell (not a subshell) so we can print a summary at the end.
    # A repo that doesn't have the branch falls back to its default branch.
    USE_BRANCH=""
    if [ -n "$BRANCH" ]; then
        if git ls-remote --exit-code --heads "$REPO" "$BRANCH" >/dev/null 2>&1; then
            USE_BRANCH="$BRANCH"
            ON_BRANCH="$ON_BRANCH $NAME"
        else
            echo "  $NAME: no '$BRANCH' branch — using default branch"
        fi
    fi

    # Only a repo that is about to be moved onto a pin skips the pull; everything
    # else (all of Gershwin's own repos) still fast-forwards as it always did.
    PIN=""
    if [ "$PINNED" -eq 1 ]; then
        PIN=$(pin_for "$NAME")
    fi

    if [ -d "$NAME/.git" ]; then
        echo "Updating $NAME..."
        (
            cd "$NAME"
            # --tags would fetch every tag together with all the history
            # behind it, which turns a shallow clone back into a full one.
            if is_shallow; then
                git fetch --all
            else
                git fetch --all --tags
            fi
            if [ -n "$USE_BRANCH" ]; then
                echo "  $NAME: checking out branch '$USE_BRANCH'"
                ensure_branch "$USE_BRANCH"
                git checkout "$USE_BRANCH"
            fi
            if [ -z "$PIN" ]; then
                # An earlier pinned run leaves the repo on a detached HEAD, and
                # --ff-only then has no branch to advance. Put it back on its
                # default branch first, so PINNED=0 un-pins an existing tree
                # rather than silently leaving it at the old pin.
                if [ -z "$USE_BRANCH" ] && ! git symbolic-ref -q HEAD >/dev/null; then
                    DEFAULT_BRANCH=$(git symbolic-ref -q --short refs/remotes/origin/HEAD || true)
                    if [ -z "$DEFAULT_BRANCH" ]; then
                        git remote set-head origin -a >/dev/null 2>&1 || true
                        DEFAULT_BRANCH=$(git symbolic-ref -q --short refs/remotes/origin/HEAD || true)
                    fi
                    DEFAULT_BRANCH="${DEFAULT_BRANCH#origin/}"
                    if [ -n "$DEFAULT_BRANCH" ]; then
                        echo "  $NAME: detached — returning to '$DEFAULT_BRANCH'"
                        ensure_branch "$DEFAULT_BRANCH"
                        git checkout "$DEFAULT_BRANCH"
                    fi
                fi
                git pull --ff-only
            fi
        )
    else
        echo "Cloning $NAME..."
        if [ -n "$USE_BRANCH" ]; then
            echo "  $NAME: cloning branch '$USE_BRANCH'"
        fi
        if [ "$SHALLOW" -eq 1 ]; then
            git clone --depth 1 ${USE_BRANCH:+--branch "$USE_BRANCH"} "$REPO"
        else
            git clone ${USE_BRANCH:+--branch "$USE_BRANCH"} "$REPO"
        fi
    fi
done

# Summary of which repos were placed on $BRANCH (only when BRANCH is in play).
if [ -n "$BRANCH" ]; then
    if [ -n "$ON_BRANCH" ]; then
        echo "Branch '$BRANCH' used for:$ON_BRANCH"
    else
        echo "No repository has a '$BRANCH' branch — all on their default branch."
    fi
fi

# Apply the pinned commits (the default; PINNED=0 opts out). A repo listed in
# SKIP_REPOS was never cloned here, so it has nothing to pin.
if [ "$PINNED" -eq 1 ]; then
    echo "Checking out pinned commits..."

    for NAME in $(list_repo_names); do
        [ -d "$NAME/.git" ] || continue
        COMMIT=$(pin_for "$NAME")
        [ -n "$COMMIT" ] || continue
        echo "  $NAME -> $COMMIT"
        (
            cd "$NAME"
            ensure_commit "$COMMIT"
            git checkout "$COMMIT"
        )
    done
fi

# Gershwin's own repositories are intentionally not pinned in Repositories.plist:
# pinning them would mean the build no longer picks up our own work. These
# commits are kept only as a record of a known-good set. Do not add a Pin key
# for them.
# gershwin-windowmanager       1f3cc1c
# gershwin-components          3395d99
# gershwin-eau-theme           4babcb0
# gershwin-assets              4deb482
# gershwin-system              cdeafb6
# gershwin-systempreferences   8d49f50
# gershwin-terminal            71124e3
# gershwin-textedit            3df6db8

# Lower CMake version requirements
# Use a temp-file approach for in-place sed to avoid -i portability issues
# across GNU/Linux, FreeBSD and OpenBSD.  All three support -E for ERE.
sed_inplace_ere() {
    _pat="$1"; _file="$2"
    _tmp="$(mktemp)"
    sed -E "$_pat" "$_file" > "$_tmp" && mv "$_tmp" "$_file"
}
# libdispatch is not cloned at all when it is in SKIP_REPOS (Windows builds
# without it), so only touch the file when it is there.
if [ -f swift-corelibs-libdispatch/CMakeLists.txt ]; then
    sed_inplace_ere \
        's/cmake_minimum_required\(VERSION 3\.[0-9]+(\.\.\.3\.[0-9]+)?\)/cmake_minimum_required(VERSION 3.20...3.99)/g' \
        swift-corelibs-libdispatch/CMakeLists.txt
fi

echo "Done."
