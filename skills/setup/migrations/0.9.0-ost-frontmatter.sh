#!/bin/bash

# 0.9.0-ost-frontmatter.sh
# Converts OST objects -- outcomes, opportunities, solutions -- from prose header
# metadata to YAML frontmatter, and collapses the two parent keys into one.
#
# Three file types, all under <product-dir>/opportunity-solution-tree/:
#
#   outcomes/outcome-*.md
#     **ID**: OUTCOME-0001      ->  id: OUTCOME-0001
#     **Metric**: ...           ->  metric: ...
#     **Target**: ...           ->  target: ...
#     **Timeframe**: ...        ->  timeframe: ...
#
#   opportunities/opportunity-*.md
#     **ID**: OPP-0003          ->  id: OPP-0003
#     **Parent Outcome**: X     ->  parent: X        <- collapsed
#     **Parent Opportunity**: Y ->  parent: Y        <- collapsed
#     **Evidence Strength**: S  ->  evidence_strength: S
#     **Persona**: p            ->  persona: p
#     **Status**: Open          ->  status: Open
#
#   solutions/solution-*.md
#     **ID**: SOL-0007            ->  id: SOL-0007
#     **Parent Opportunity**: X   ->  parent: X      <- collapsed
#     **Status**: Proposed        ->  status: Proposed
#     **Shaped by iteration**: it ->  shaped_by_iteration: it
#
#   The `# Outcome: <title>` / `# Opportunity: ...` / `# Solution: ...` H1 seeds
#   `title:` and stays in the body.
#
# WHY: OST objects render to a Miro board and are written back by absorb, so more
# than one reader parses them -- the same test that moved stories (0.8.0) and
# assumptions (0.9.0). Board objects are frontmatter; prose stays prose.
#
# WHY ONE PARENT KEY: the ref-id prefix already says what the parent is
# (OUTCOME- / OPP-), so two mutually exclusive keys made every reader branch
# before it could walk up the tree. The sidecar has always recorded a single
# `parent_ref`; the file now agrees with it.
#
# Usage:
#   ./0.9.0-ost-frontmatter.sh --dry-run [<product-dir>]
#   ./0.9.0-ost-frontmatter.sh --apply   [<product-dir>]
#
# <product-dir> defaults to ./product
#
# GUARD (what makes this idempotent):
#   A file that ALREADY STARTS WITH `---` on line 1 is skipped entirely. That is
#   the fixed point: once converted there is nothing to convert, so a second run
#   matches nothing and reports a no-op.
#
#   BOTH parent keys present on one opportunity is REPORTED, NEVER RESOLVED.
#   SKILL.md has always said exactly one is set; a file with both is already
#   inconsistent, and picking one would silently re-parent a node -- moving it
#   in the tree and on the board. The file is converted with NO parent key and
#   listed for the PM. Guards fail open, never closed.
#
#   A missing parent on an opportunity or solution is likewise reported, not
#   invented. An outcome legitimately has none (outcomes are roots).

set -euo pipefail

MODE="${1:-}"
PRODUCT_DIR="${2:-./product}"

if [[ "$MODE" != "--dry-run" && "$MODE" != "--apply" ]]; then
    echo "Usage: $0 --dry-run|--apply [<product-dir>]" >&2
    exit 2
fi

OST_DIR="$PRODUCT_DIR/opportunity-solution-tree"

if [[ ! -d "$PRODUCT_DIR" ]]; then
    echo "ERROR: no product directory at $PRODUCT_DIR" >&2
    echo "Pass the path explicitly: $0 $MODE /path/to/product" >&2
    exit 1
fi

if [[ ! -d "$OST_DIR" ]]; then
    echo "No $OST_DIR -- nothing to migrate."
    exit 0
fi

CONVERTED=0
SKIPPED=0
BOTH_PARENTS=()
NO_PARENT=()

# Pull a prose header's value: `**Key**: value` -> `value`, first match only.
# A trailing `# comment` is stripped: the shipped templates carry explanatory
# comments on these lines and they are not part of the value.
header_value() {
    local file="$1" key="$2"
    grep -m1 -E "^\*\*${key}\*\*:" "$file" 2>/dev/null \
        | sed -E "s/^\*\*${key}\*\*:[[:space:]]*//" \
        | sed -E 's/[[:space:]]+#.*$//' \
        | sed -E 's/[[:space:]]+$//' || true
}

# Emit a frontmatter line only when the value is non-empty. An absent key is
# honest; a key with an empty value is a parse hazard for the next reader.
emit() {
    [[ -n "$2" ]] && echo "$1: $2"
    return 0
}

process_file() {
    local f="$1" kind="$2" h1="$3"

    if [[ "$(head -1 "$f")" == "---" ]]; then
        SKIPPED=$((SKIPPED + 1))
        return 0
    fi

    local title id status parent parent_out parent_opp
    title=$(grep -m1 -E "^# ${h1}:" "$f" | sed -E "s/^# ${h1}:[[:space:]]*//" || true)
    [[ -n "$title" ]] || title=$(basename "$f" .md)

    id=$(header_value "$f" "ID")
    status=$(header_value "$f" "Status")

    parent_out=$(header_value "$f" "Parent Outcome")
    parent_opp=$(header_value "$f" "Parent Opportunity")

    # Report, never resolve. Choosing between two declared parents would move
    # the node in the tree and on the board without anyone asking for it.
    if [[ -n "$parent_out" && -n "$parent_opp" ]]; then
        BOTH_PARENTS+=("$f (Parent Outcome: $parent_out / Parent Opportunity: $parent_opp)")
        parent=""
    else
        parent="${parent_out}${parent_opp}"
    fi

    if [[ "$kind" != "outcome" && -z "$parent" ]]; then
        if [[ -z "$parent_out" && -z "$parent_opp" ]]; then
            NO_PARENT+=("$f")
        fi
    fi

    if [[ "$MODE" == "--dry-run" ]]; then
        echo "WOULD CONVERT: $f"
        echo "    id: ${id:-<MISSING>}"
        echo "    title: $title"
        [[ "$kind" != "outcome" ]] && echo "    parent: ${parent:-<MISSING - will be reported>}"
        CONVERTED=$((CONVERTED + 1))
        return 0
    fi

    local tmp="${f}.migrating"
    {
        echo "---"
        emit "id" "$id"
        emit "title" "$title"
        emit "parent" "$parent"
        case "$kind" in
            outcome)
                emit "metric"    "$(header_value "$f" "Metric")"
                emit "target"    "$(header_value "$f" "Target")"
                emit "timeframe" "$(header_value "$f" "Timeframe")"
                ;;
            opportunity)
                emit "evidence_strength" "$(header_value "$f" "Evidence Strength")"
                emit "persona"           "$(header_value "$f" "Persona")"
                emit "status"            "$status"
                ;;
            solution)
                emit "status"               "$status"
                emit "shaped_by_iteration" "$(header_value "$f" "Shaped by iteration")"
                ;;
        esac
        echo "---"
        echo ""

        # Body: drop the header block that became frontmatter, keep everything
        # else verbatim. A node's Description, Supporting Evidence, Framing,
        # Tests and "Iterations that enriched this" are the substance of the
        # file and none of it is this migration's business.
        awk '
            /^\*\*(ID|Parent Outcome|Parent Opportunity|Metric|Target|Timeframe|Evidence Strength|Persona|Status|Shaped by iteration)\*\*:/ { next }
            { print }
        ' "$f" | awk 'NF {blank=0} !NF {blank++} blank<2'
    } > "$tmp"

    mv "$tmp" "$f"
    echo "CONVERTED: $f"
    CONVERTED=$((CONVERTED + 1))
}

for f in "$OST_DIR"/outcomes/outcome-*.md; do
    [[ -f "$f" ]] && process_file "$f" "outcome" "Outcome"
done
for f in "$OST_DIR"/opportunities/opportunity-*.md; do
    [[ -f "$f" ]] && process_file "$f" "opportunity" "Opportunity"
done
for f in "$OST_DIR"/solutions/solution-*.md; do
    [[ -f "$f" ]] && process_file "$f" "solution" "Solution"
done

echo ""
if [[ "$MODE" == "--dry-run" ]]; then
    echo "DRY RUN: $CONVERTED file(s) would be converted, $SKIPPED already migrated."
else
    echo "DONE: $CONVERTED file(s) converted, $SKIPPED already migrated."
fi

if [[ ${#BOTH_PARENTS[@]} -gt 0 ]]; then
    echo ""
    echo 'NEEDS ATTENTION -- both parent keys were set, parent: left absent:'
    for entry in "${BOTH_PARENTS[@]}"; do
        echo "  $entry"
    done
    echo ""
    echo 'SKILL.md has always said exactly one parent is set. Picking one here'
    echo 'would silently re-parent the node on the tree and the board. Set'
    echo 'parent: by hand to whichever is correct.'
fi

if [[ ${#NO_PARENT[@]} -gt 0 ]]; then
    echo ""
    echo 'NEEDS ATTENTION -- no parent found (outcomes are exempt; these are not):'
    for f in "${NO_PARENT[@]}"; do
        echo "  $f"
    done
    echo ""
    echo 'An opportunity or solution with no parent: is detached from the tree'
    echo 'and will not render. Set it by hand.'
fi
