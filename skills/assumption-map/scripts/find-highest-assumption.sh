#!/bin/bash
# find-highest-assumption.sh - Find the highest assumption number in the project
#
# Usage: find-highest-assumption.sh
#
# Returns: The highest assumption number found as a bare integer (no zero-padding,
#          no ASSUMPTION- prefix), or 0 if none exist. The caller formats the next
#          ID as ASSUMPTION-$(printf '%04d' $((HIGHEST + 1))).
#
# Assumption numbers are globally unique across all solutions and never reset.
#
# TWO skills mint ASSUMPTION-NNNN: `assumption-map` (from synthesis materialization
# and from its own absorb) and `story-map` (when a PM draws a risk while mapping).
# Both must call this script rather than eyeballing the directory, or two sessions
# will hand out the same id. This is the same failure `find-highest-story.sh` was
# written to prevent -- see that script's header for the full story.

set -e

# Resolve the user's project root. As a bundled plugin script this file lives in
# the plugin cache, not the user's repo, so climbing up from the script location
# won't reach product/. Prefer CLAUDE_PROJECT_DIR (set by the harness); fall back
# to the current working directory, which is the project root when a skill invokes
# this script.
PROJECT_ROOT="${CLAUDE_PROJECT_DIR:-$PWD}"

ASSUMPTIONS_DIR="$PROJECT_ROOT/product/assumptions"

# Extract assumption numbers from stdin and return the highest as a BARE INTEGER --
# no zero-padding, no prefix. The padding strip is load-bearing: bash reads a
# leading zero as OCTAL, so $((0045 + 1)) is 38 and $((0008 + 1)) is a hard
# "value too great for base" error.
#
# Widths are mixed on purpose. Pre-0.9.0 files may carry either width, and an
# unmigrated project has both; `sort -n` compares numerically, so 45 and 0045
# order correctly against each other.
highest_from_stdin() {
    grep -oE "ASSUMPTION-[0-9]+" | \
        grep -oE "[0-9]+$" | \
        sed 's/^0*//;s/^$/0/' | \
        sort -n | \
        tail -1
}

# Scan BOTH the frontmatter id and any pre-0.9.0 prose header, then take the max.
#
# Frontmatter `id:` is authoritative from 0.9.0 on. The prose `**ID**:` form is
# scanned too because an unmigrated project is exactly where a collision hurts:
# reading only frontmatter there would return 0 and hand out ASSUMPTION-0001 on
# top of an existing file. Union the sources and let the max win -- no single
# incomplete source can under-report.
#
# The synthesis file is scanned as well. Assumptions live inline there before
# they materialize, and `assumption-map`'s pre-flight materializes them with
# fresh ids; if an inline block already names one, it must not be reissued.
collect_ids() {
    if [[ -d "$ASSUMPTIONS_DIR" ]]; then
        grep -rhE "^id:[[:space:]]*ASSUMPTION-[0-9]+" \
            "$ASSUMPTIONS_DIR"/*.md 2>/dev/null || true
        grep -rhE "^\*\*ID\*\*:[[:space:]]*ASSUMPTION-[0-9]+" \
            "$ASSUMPTIONS_DIR"/*.md 2>/dev/null || true
    fi
    if [[ -d "$PROJECT_ROOT/product/iterations" ]]; then
        grep -rh "ASSUMPTION-" \
            "$PROJECT_ROOT/product/iterations"/*/synthesis.md 2>/dev/null || true
    fi
}

# `|| true` guards the pipeline: grep exits 1 on no-match and `set -e` is active.
HIGHEST=$(collect_ids | highest_from_stdin || true)

# An assumption file carrying neither form is invisible to the scan above and
# could be holding the real maximum. Warn on stderr so the number on stdout stays
# machine-readable for the caller.
if [[ -d "$ASSUMPTIONS_DIR" ]]; then
    for f in "$ASSUMPTIONS_DIR"/*.md; do
        [[ -f "$f" ]] || continue
        if ! grep -qE "^(id:[[:space:]]*|\*\*ID\*\*:[[:space:]]*)ASSUMPTION-[0-9]+" "$f"; then
            echo "WARNING: no 'id: ASSUMPTION-NNNN' in $f -- not counted" >&2
        fi
    done
fi

if [[ -z "$HIGHEST" ]]; then
    echo "0"
else
    echo "$HIGHEST"
fi
