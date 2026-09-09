#!/bin/bash

# 0.9.0-assumption-frontmatter.sh
# Converts assumption files from prose header metadata to YAML frontmatter.
#
# One transform, on files under <product-dir>/assumptions/assumption-*.md:
#
#     **ID**: ASSUMPTION-0007      ->  id: ASSUMPTION-0007
#     **Parent Solution**: SOL-1   ->  solution: SOL-0001     (widened)
#     **Type**: Desirability       ->  type: desirability     (lowercased)
#     **Importance**: High         ->  importance: High
#     **Evidence**: Weak           ->  evidence: Weak
#     **Result**: Pending          ->  result: Pending
#   The `# Assumption Test: <title>` H1 seeds `title:` and stays in the body.
#
#   **Hypothesis**, **Method** and **Success Criterion** become `##` body
#   sections rather than frontmatter keys. They hold prose, sometimes several
#   sentences, and a multi-line value is exactly what YAML frontmatter is worst
#   at. The file format keeps them as sections for that reason.
#
# WHY: `story-map` renders and creates assumptions from 0.9.0 on, so two skills
# machine-read these files. Prose headers cannot be parsed reliably by two
# readers at once -- that is the same defect 0.8.0 fixed for stories, where
# `story-management` and `story-map` had been writing one path in two shapes.
#
# Usage:
#   ./0.9.0-assumption-frontmatter.sh --dry-run [<product-dir>]
#   ./0.9.0-assumption-frontmatter.sh --apply   [<product-dir>]
#
# <product-dir> defaults to ./product
#
# GUARD (what makes this idempotent):
#   A file that ALREADY STARTS WITH `---` on line 1 is skipped entirely. That
#   is the fixed point: once converted there is nothing to convert, so a second
#   run matches nothing and reports a no-op.
#
#   `relates_to` is NEVER invented. It says where an assumption renders on a
#   story map, and no pre-0.9.0 file carries that information -- inferring one
#   would put a sticky on a map nobody asked to see it on. Absent is correct
#   and means "assumption map only", which is the normal case.
#
#   A missing `**Parent Solution**` is REPORTED, NEVER GUESSED. An assumption
#   with no parent solution renders on no assumption map at all, so a wrong
#   guess hides the file rather than surfacing it. Guards fail open, never
#   closed.

set -euo pipefail

MODE="${1:-}"
PRODUCT_DIR="${2:-./product}"

if [[ "$MODE" != "--dry-run" && "$MODE" != "--apply" ]]; then
    echo "Usage: $0 --dry-run|--apply [<product-dir>]" >&2
    exit 2
fi

ASSUMPTIONS_DIR="$PRODUCT_DIR/assumptions"

if [[ ! -d "$PRODUCT_DIR" ]]; then
    echo "ERROR: no product directory at $PRODUCT_DIR" >&2
    echo "Pass the path explicitly: $0 $MODE /path/to/product" >&2
    exit 1
fi

if [[ ! -d "$ASSUMPTIONS_DIR" ]]; then
    echo "No $ASSUMPTIONS_DIR -- nothing to migrate."
    exit 0
fi

CONVERTED=0
SKIPPED=0
NO_SOLUTION=()

# Pull a prose header's value: `**Key**: value` -> `value`, first match only.
header_value() {
    local file="$1" key="$2"
    grep -m1 -E "^\*\*${key}\*\*:" "$file" 2>/dev/null \
        | sed -E "s/^\*\*${key}\*\*:[[:space:]]*//" \
        | sed -E 's/[[:space:]]+$//' || true
}

# Widen a bare or short ref to four digits: SOL-1 -> SOL-0001. A ref already at
# four digits is returned unchanged. Anything unparseable is passed through
# untouched rather than mangled.
widen_ref() {
    local ref="$1" prefix num
    if [[ "$ref" =~ ^([A-Z]+)-0*([0-9]+) ]]; then
        prefix="${BASH_REMATCH[1]}"
        num="${BASH_REMATCH[2]}"
        printf '%s-%04d' "$prefix" "$((10#$num))"
    else
        printf '%s' "$ref"
    fi
}

for f in "$ASSUMPTIONS_DIR"/assumption-*.md; do
    [[ -f "$f" ]] || continue

    # THE GUARD: already-frontmattered files are the fixed point.
    if [[ "$(head -1 "$f")" == "---" ]]; then
        SKIPPED=$((SKIPPED + 1))
        continue
    fi

    title=$(grep -m1 -E '^# Assumption Test:' "$f" \
        | sed -E 's/^# Assumption Test:[[:space:]]*//' || true)
    [[ -n "$title" ]] || title=$(basename "$f" .md)

    id=$(header_value "$f" "ID")
    solution=$(header_value "$f" "Parent Solution")
    atype=$(header_value "$f" "Type")
    importance=$(header_value "$f" "Importance")
    evidence=$(header_value "$f" "Evidence")
    result=$(header_value "$f" "Result")

    # Derive the id from the filename when the prose header is missing --
    # assumption-0007-slug.md is unambiguous, so this is reading the id rather
    # than inventing one.
    if [[ -z "$id" ]]; then
        base=$(basename "$f" .md)
        if [[ "$base" =~ ^assumption-0*([0-9]+) ]]; then
            id=$(printf 'ASSUMPTION-%04d' "$((10#${BASH_REMATCH[1]}))")
        fi
    fi

    [[ -n "$id" ]] && id=$(widen_ref "$id")
    [[ -n "$solution" ]] && solution=$(widen_ref "$solution")

    # Report, never guess. An assumption with no parent solution is invisible
    # to every assumption map; a guessed one is invisible AND wrong.
    if [[ -z "$solution" ]]; then
        NO_SOLUTION+=("$f")
    fi

    # The five Torres categories lowercase cleanly; anything else passes
    # through as written so a non-standard value stays visible.
    atype=$(printf '%s' "$atype" | tr '[:upper:]' '[:lower:]')

    if [[ "$MODE" == "--dry-run" ]]; then
        echo "WOULD CONVERT: $f"
        echo "    id: ${id:-<MISSING>}"
        echo "    title: $title"
        echo "    solution: ${solution:-<MISSING - will be reported>}"
        [[ -n "$atype" ]] && echo "    type: $atype"
        [[ -n "$importance" ]] && echo "    importance: $importance"
        [[ -n "$evidence" ]] && echo "    evidence: $evidence"
        echo "    result: ${result:-Pending}"
        CONVERTED=$((CONVERTED + 1))
        continue
    fi

    tmp="${f}.migrating"

    {
        echo "---"
        echo "id: ${id}"
        echo "title: ${title}"
        [[ -n "$solution" ]] && echo "solution: ${solution}"
        [[ -n "$atype" ]] && echo "type: ${atype}"
        [[ -n "$importance" ]] && echo "importance: ${importance}"
        [[ -n "$evidence" ]] && echo "evidence: ${evidence}"
        echo "result: ${result:-Pending}"
        echo "---"
        echo ""
        echo "# Assumption Test: ${title}"
        echo ""

        # Body: the prose headers that became frontmatter are dropped; the
        # three prose-valued ones are promoted to `##` sections. Everything
        # else in the file is preserved verbatim -- a file may carry notes,
        # evidence links or a findings write-up below the headers, and none of
        # that is this migration's business.
        hyp=$(header_value "$f" "Hypothesis")
        method=$(header_value "$f" "Method")
        crit=$(header_value "$f" "Success Criterion")

        # An empty value prints the heading with no body line, rather than a
        # blank line under it -- `assumption-map` scaffolds Method and Success
        # criterion later, and an empty section is the honest placeholder.
        emit_section() {
            echo "## $1"
            [[ -n "$2" ]] && echo "$2"
            echo ""
        }

        emit_section "Hypothesis" "$hyp"
        emit_section "Method" "$method"
        emit_section "Success criterion" "$crit"

        # Preserve any content that was not one of the recognised headers and
        # not the H1 -- from the first `##` section onward, or any stray prose.
        awk '
            /^# Assumption Test:/ { next }
            /^\*\*(ID|Parent Solution|Type|Importance|Evidence|Result|Hypothesis|Method|Success Criterion)\*\*:/ { next }
            { print }
        ' "$f" | sed -E '/^[[:space:]]*$/d' | {
            extra=$(cat)
            if [[ -n "$extra" ]]; then
                echo "$extra"
                echo ""
            fi
        }
    } > "$tmp"

    mv "$tmp" "$f"
    echo "CONVERTED: $f"
    CONVERTED=$((CONVERTED + 1))
done

echo ""
if [[ "$MODE" == "--dry-run" ]]; then
    echo "DRY RUN: $CONVERTED file(s) would be converted, $SKIPPED already migrated."
else
    echo "DONE: $CONVERTED file(s) converted, $SKIPPED already migrated."
fi

if [[ ${#NO_SOLUTION[@]} -gt 0 ]]; then
    echo ""
    echo 'NEEDS ATTENTION -- no **Parent Solution** found, solution: left absent:'
    for f in "${NO_SOLUTION[@]}"; do
        echo "  $f"
    done
    echo ""
    echo 'An assumption with no solution: field renders on NO assumption map.'
    echo 'Set it by hand -- the parent solution is a judgment this script will not guess.'
fi
