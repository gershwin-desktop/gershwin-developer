#!/bin/sh

# patch.sh - Apply patches for one or more projects.
#
# Usage: patch.sh [<project> ...]
#
# With no arguments, patches all projects that have a patch
# subdirectory under Library/Patches/.  With arguments, patches
# only the named projects.  Each project's source tree is expected
# at ../Sources/<project> relative to Library/Patches/.
#
# Exits 0 if all patches succeeded, non-zero otherwise.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PATCH_DIR="$(cd "$SCRIPT_DIR/../Patches" && pwd)"

# A checksum of a file's content, or "-" when there is no such file.
_file_sum() {
    if [ -f "$1" ]; then
        cksum < "$1" | awk '{ print $1 "." $2 }'
    else
        echo "-"
    fi
}

# The files a patch changes, as paths in the source tree (-p1).
_patch_files() {
    awk '/^(\+\+\+|---) / {
             path = $2
             sub(/\t.*/, "", path)
             if (path == "/dev/null") next
             sub(/^[^\/]*\//, "", path)
             print path
         }' "$1" | sort -u
}

# Whether the record of an earlier run still describes the tree: every file
# the recorded patches touched has the content it had when the run ended.
# A tree put back on its commit (or edited) no longer matches, and its
# patches are then checked one by one again.
_record_matches() {
    [ -f "$1" ] || return 1
    while read -r kind name sum; do
        [ "$kind" = "file" ] || continue
        [ "$(_file_sum "$name")" = "$sum" ] || return 1
    done < "$1"
    return 0
}

_apply_one() {
    project="$1"
    repo_dir="$(cd "$SCRIPT_DIR/../Sources/$project" && pwd)"
    patch_dir="$PATCH_DIR/$project"

    [ -d "$repo_dir" ] || return 0
    [ -d "$patch_dir" ] || return 0

    cd "$repo_dir" || return 0

    # Which patches a run applied, kept inside .git where neither the build
    # nor git status sees it.
    if [ -d .git ]; then
        record=".git/gershwin-patches"
    else
        record=".gershwin-patches"
    fi
    recorded=""
    if _record_matches "$record"; then
        recorded="$record"
    fi

    applied=0
    already=0
    failed=0
    done_list=""

    for f in "$patch_dir"/*.patch; do
        [ -f "$f" ] || continue

        name="$(basename "$f")"
        sum="$(_file_sum "$f")"
        echo "  $name..."
        # A patch the last run applied, unchanged since, in a tree that
        # still holds what that run left. The reverse dry run below cannot
        # tell this for a patch whose lines a later patch changed again,
        # and the second run on a tree then failed.
        if [ -n "$recorded" ] && grep -qx "patch $name $sum" "$recorded"; then
            already=$((already + 1))
            done_list="$done_list $name"
            continue
        fi
        # Ask "is it already applied?" BEFORE applying. patch -N alone is not
        # enough: FreeBSD's patch only recognises a previously applied hunk
        # when the hunk removes lines, so a hunk that purely adds lines
        # between unchanged context (a new method, say) is applied again,
        # further down, on every run. That is how a second "make install"
        # on the same tree produced two workAreaForScreen: methods in
        # libs-gui. A clean reverse dry run means every hunk is present.
        if patch -p1 -R -f --dry-run -t -i "$f" >/dev/null 2>&1; then
            already=$((already + 1))
            done_list="$done_list $name"
        else
            err=$(patch -p1 -N -t -i "$f" 2>&1 >/dev/null)
            if [ $? -eq 0 ]; then
                applied=$((applied + 1))
                done_list="$done_list $name"
            else
                echo "$err"
                failed=$((failed + 1))
            fi
        fi

        find "$repo_dir" -name '*.rej' -delete 2>/dev/null
        find "$repo_dir" -name '*.orig' -delete 2>/dev/null
    done

    if [ "$failed" -gt 0 ]; then
        rm -f "$record"
        echo "$project: failed"
        echo "  A tree patched by an older set of patches has to be put back"
        echo "  on its commit first (this drops local changes and the files"
        echo "  patches added): cd \"$repo_dir\" && git checkout -f HEAD && git clean -fd"
        return 1
    fi

    # Record the patches and the content of every file they touch.
    : > "$record.new"
    for name in $done_list; do
        echo "patch $name $(_file_sum "$patch_dir/$name")" >> "$record.new"
    done
    for name in $done_list; do
        _patch_files "$patch_dir/$name"
    done | sort -u | while read -r path; do
        echo "file $path $(_file_sum "$path")"
    done >> "$record.new"
    mv "$record.new" "$record"

    if [ "$applied" -gt 0 ]; then
        echo "$project: applied"
    else
        echo "$project: already applied"
    fi

    return 0
}

exit_status=0

if [ $# -eq 0 ]; then
    for d in "$PATCH_DIR"/*/; do
        [ -d "$d" ] || continue
        project="${d%/}"
        project="${project##*/}"
        _apply_one "$project" || exit_status=1
    done
else
    for project in "$@"; do
        _apply_one "$project" || exit_status=1
    done
fi

exit "$exit_status"
