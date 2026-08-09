#!/bin/bash
# find-highest-story.sh - Find the highest story number across all iterations
#
# Usage: find-highest-story.sh
#
# Returns: The highest story number found as a bare integer (no zero-padding, no
#          STORY- prefix), or 0 if none exist. The caller formats the next ID as
#          STORY-$(printf '%04d' $((HIGHEST + 1))).
#
# Story numbers are globally unique across all iterations and never reset.
# This script scans ALL iterations to find the current maximum.

set -e

# Resolve the user's project root. As a bundled plugin script this file lives
# in the plugin cache, not the user's repo, so climbing up from the script
# location won't reach product/. Prefer CLAUDE_PROJECT_DIR (set by the harness);
# fall back to the current working directory, which is the project root when a
# skill invokes this script.
PROJECT_ROOT="${CLAUDE_PROJECT_DIR:-$PWD}"

ITERATIONS_DIR="$PROJECT_ROOT/product/iterations"

# Extract story numbers from stdin and return the highest as a BARE INTEGER --
# no zero-padding, no prefix. The padding strip is the load-bearing part.
#
# The pre-0.6.0 version returned the number as written, so a project of 4-digit
# IDs yielded `0045`. A caller doing $((HIGHEST + 1)) then hits bash arithmetic,
# where a leading zero means OCTAL: $((0045 + 1)) is 38, and $((0008 + 1)) is a
# hard "value too great for base" error. Padding to four digits made this
# reachable for every story below 1000, where three digits had mostly hidden it.
#
# Tolerating a context-mesh domain prefix (`payments:STORY-0001`) is free here:
# `grep -oE "STORY-[0-9]+"` already drops anything left of `STORY-`. Kept
# deliberately -- a later refactor that anchors the pattern would lose it.
#
# Widths are mixed on purpose: 0.5.x wrote STORY-001 and 0.6.0 writes STORY-0001,
# and an unmigrated project has both. `sort -n` compares numerically, so 45 and
# 0045 order correctly against each other.
highest_from_stdin() {
    grep -oE "STORY-[0-9]+" | \
        grep -oE "[0-9]+$" | \
        sed 's/^0*//;s/^$/0/' | \
        sort -n | \
        tail -1
}

BACKLOG="$PROJECT_ROOT/product/backlog.md"

# Scan BOTH sources and take the max, rather than using the backlog only when the
# story scan comes up empty.
#
# The pre-0.7.3 version scanned story files for the PROSE line (`**Story ID**:
# STORY-0001`), which only the build-story template emits. Research and ops
# stories write `**ID**:` or omit the line entirely -- every one of them carries a
# correct `id:` in frontmatter, which was never read. Observed in a project with
# STORY-0001..STORY-0025: the script returned 17, exactly the count of files with
# the prose line, so the next story would have collided with an existing one.
#
# The backlog fallback did not catch it, because that branch fired only on EMPTY
# output and here the scan returned a plausible-but-wrong number. A wrong answer
# is more dangerous than no answer when the contract is "never reuse an ID", so
# both sources are unioned and the max wins -- no single incomplete source can
# under-report.
#
# Frontmatter `id:` is authoritative. The prose line is a duplicate copy, and
# tooling reading the duplicate is precisely the bug being fixed; a story file
# whose frontmatter lacks `id:` is malformed and is reported below.
collect_ids() {
    if [[ -d "$ITERATIONS_DIR" ]]; then
        grep -rhE "^id:[[:space:]]*([a-z0-9][a-z0-9-]*:)?STORY-[0-9]+" \
            "$ITERATIONS_DIR"/*/stories/*.md 2>/dev/null || true
    fi
    if [[ -f "$BACKLOG" ]]; then
        grep -h "STORY-" "$BACKLOG" 2>/dev/null || true
    fi
}

# `|| true` guards the pipeline: grep exits 1 on no-match and `set -e` is active.
HIGHEST=$(collect_ids | highest_from_stdin || true)

# A story file with no frontmatter `id:` is invisible to the scan above and could
# be holding the real maximum. Warn on stderr so the number on stdout stays
# machine-readable for the caller.
if [[ -d "$ITERATIONS_DIR" ]]; then
    for f in "$ITERATIONS_DIR"/*/stories/*.md; do
        [[ -f "$f" ]] || continue
        if ! grep -qE "^id:[[:space:]]*([a-z0-9][a-z0-9-]*:)?STORY-[0-9]+" "$f"; then
            echo "WARNING: no frontmatter 'id: STORY-NNNN' in $f -- not counted" >&2
        fi
    done
fi

if [[ -z "$HIGHEST" ]]; then
    echo "0"
else
    echo "$HIGHEST"
fi
