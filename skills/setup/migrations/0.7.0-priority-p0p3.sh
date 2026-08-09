#!/bin/bash

# 0.7.0-priority-p0p3.sh
# Migrates story priority fields from the legacy Critical/High/Medium/Low scale
# to P0/P1/P2/P3.
#
#   Critical -> P0    High -> P1    Medium -> P2    Low -> P3
#
# Usage:
#   ./0.7.0-priority-p0p3.sh --dry-run [<product-dir>]
#   ./0.7.0-priority-p0p3.sh --apply   [<product-dir>]
#
# <product-dir> defaults to ./product
#
# GUARD (what makes this idempotent):
#   Only lines that ARE a priority field are touched:
#       **Priority**: Critical        markdown body form
#       priority: Critical            YAML frontmatter form
#       | ... | Critical | ...        table cell, in the column whose HEADER
#                                     names priority -- never by position
#   The value must be one of the four legacy words, on its own. After a run the
#   fields read P0..P3, which is not in the input alphabet, so a second run
#   matches nothing.
#
#   This is why the match is ANCHORED ON THE FIELD and never on the bare word.
#   A blanket substitution would rewrite prose ("High-volume imports") and other
#   scales that are NOT story priority:
#       **Importance**: High     Torres assumption-map quadrant vocabulary
#       **Confidence**: High     story confidence
#       **Impact**: High         synthesis / interview pain impact
#   Those must survive untouched. The fixture tests exactly this.

set -e

MODE=""
PRODUCT_DIR="product"

while [ "$#" -gt 0 ]; do
    case "$1" in
        --dry-run) MODE="dry"; shift ;;
        --apply)   MODE="apply"; shift ;;
        -*)
            echo "Unknown option: $1" >&2
            exit 2
            ;;
        *) PRODUCT_DIR="$1"; shift ;;
    esac
done

if [ -z "$MODE" ]; then
    echo "Usage: $0 --dry-run|--apply [<product-dir>]" >&2
    exit 2
fi

if [ ! -d "$PRODUCT_DIR" ]; then
    echo "nothing to do — no $PRODUCT_DIR/ directory"
    exit 0
fi

# Field-anchored patterns. Each captures the field prefix so it is preserved.
#   1. **Priority**: <word>
#   2. priority: <word>            (frontmatter, any indent)
#   3. | <word> |                  (backlog table cell)
SED_SCRIPT='
s/^\([[:space:]]*\*\*Priority\*\*:[[:space:]]*\)Critical[[:space:]]*$/\1P0/
s/^\([[:space:]]*\*\*Priority\*\*:[[:space:]]*\)High[[:space:]]*$/\1P1/
s/^\([[:space:]]*\*\*Priority\*\*:[[:space:]]*\)Medium[[:space:]]*$/\1P2/
s/^\([[:space:]]*\*\*Priority\*\*:[[:space:]]*\)Low[[:space:]]*$/\1P3/
s/^\([[:space:]]*priority:[[:space:]]*\)Critical[[:space:]]*$/\1P0/
s/^\([[:space:]]*priority:[[:space:]]*\)High[[:space:]]*$/\1P1/
s/^\([[:space:]]*priority:[[:space:]]*\)Medium[[:space:]]*$/\1P2/
s/^\([[:space:]]*priority:[[:space:]]*\)Low[[:space:]]*$/\1P3/
'

# Rewrites legacy words in the table column whose HEADER names priority.
#
# Resolving the column by header is what makes this safe. An earlier version
# skipped tables entirely, calling column position "ambiguous across backlog
# layouts" -- true, but the position never had to be guessed: every valid
# markdown table has a header row, so the column can be found by name. Skipping
# left projects half-migrated, and the closing note pointed at setup §7.3, whose
# priority check is ALSO field-anchored and equally blind to table cells.
#
# Only cells in that one column are touched, so a `| High |` under an
# `Importance` or `Confidence` header -- Torres quadrant vocabulary, story
# confidence -- is left alone, same as the field-anchored rules above.
#
# Column tracking resets at every blank line so a file with several tables gets
# each header resolved independently, and a table without a priority header is
# passed through untouched.
AWK_TABLE='
BEGIN { pcol = 0 }
/^[[:space:]]*$/ { pcol = 0; print; next }
{
    # Header row: find the column whose name is priority (case-insensitive,
    # tolerating the "Pri" abbreviation projects shorten it to).
    if (pcol == 0 && $0 ~ /^[[:space:]]*\|/) {
        n = split($0, cells, "|")
        for (i = 2; i < n; i++) {
            h = cells[i]
            gsub(/^[[:space:]]+|[[:space:]]+$/, "", h)
            gsub(/\*/, "", h)
            if (tolower(h) == "priority" || tolower(h) == "pri") { pcol = i - 1; break }
        }
        print; next
    }
    # Body row: rewrite only the resolved column.
    if (pcol > 0 && $0 ~ /^[[:space:]]*\|/) {
        n = split($0, cells, "|")
        i = pcol + 1
        if (i < n) {
            v = cells[i]
            gsub(/^[[:space:]]+|[[:space:]]+$/, "", v)
            new = ""
            if (v == "Critical") new = "P0"
            else if (v == "High") new = "P1"
            else if (v == "Medium") new = "P2"
            else if (v == "Low") new = "P3"
            if (new != "") {
                # Preserve the original padding around the value.
                match(cells[i], /^[[:space:]]*/); lead = substr(cells[i], 1, RLENGTH)
                match(cells[i], /[[:space:]]*$/); trail = substr(cells[i], RSTART)
                cells[i] = lead new trail
                out = ""
                for (j = 1; j <= n; j++) out = out cells[j] (j < n ? "|" : "")
                print out; next
            }
        }
    }
    print
}
'

# True when the rewrite would change this file -- i.e. its priority-named column
# still holds a legacy word. The transform is its own detector, so detection and
# rewriting can never drift apart.
has_legacy_table_cell() {
    [ "$(awk "$AWK_TABLE" "$1")" != "$(cat "$1")" ]
}

# Files holding at least one legacy priority FIELD (not merely the word).
FIELD_MATCHES=$(grep -rlE '^[[:space:]]*(\*\*Priority\*\*:|priority:)[[:space:]]*(Critical|High|Medium|Low)[[:space:]]*$' \
    "$PRODUCT_DIR" 2>/dev/null || true)

# Files whose priority-named table column holds at least one legacy word. Found
# by running the rewrite and seeing whether it would change anything -- the
# transform is its own detector, so the two can never disagree.
TABLE_CANDIDATES=$(grep -rlE '\|[[:space:]]*(Critical|High|Medium|Low)[[:space:]]*\|' \
    "$PRODUCT_DIR" 2>/dev/null || true)

TABLE_MATCHES=""
if [ -n "$TABLE_CANDIDATES" ]; then
    TABLE_MATCHES=$(echo "$TABLE_CANDIDATES" | while IFS= read -r f; do
        [ -z "$f" ] && continue
        if has_legacy_table_cell "$f"; then echo "$f"; fi
    done)
fi

MATCHES=$(printf '%s\n%s\n' "$FIELD_MATCHES" "$TABLE_MATCHES" | grep -v '^$' | sort -u || true)

if [ -z "$MATCHES" ]; then
    echo "nothing to do — no legacy priority fields found under $PRODUCT_DIR/"
    exit 0
fi

COUNT=$(echo "$MATCHES" | wc -l | tr -d ' ')

if [ "$MODE" = "dry" ]; then
    echo "Would update $COUNT file(s):"
    echo "$MATCHES" | while IFS= read -r f; do
        [ -z "$f" ] && continue
        echo "  $f"
        grep -nE '^[[:space:]]*(\*\*Priority\*\*:|priority:)[[:space:]]*(Critical|High|Medium|Low)[[:space:]]*$' "$f" \
            | sed 's/^/      /' || true
        # Table cells: show the before/after lines the awk pass would rewrite.
        diff <(cat "$f") <(awk "$AWK_TABLE" "$f") 2>/dev/null \
            | grep '^[<>]' | sed 's/^/      table: /' || true
    done
    echo
    echo "(dry run — nothing written)"
    exit 0
fi

echo "$MATCHES" | while IFS= read -r f; do
    [ -z "$f" ] && continue
    sed -i '' "$SED_SCRIPT" "$f" 2>/dev/null || sed -i "$SED_SCRIPT" "$f"
    # Table pass runs after the field pass; awk cannot edit in place.
    TMP="$f.p0p3.tmp"
    awk "$AWK_TABLE" "$f" > "$TMP" && mv "$TMP" "$f"
    echo "  updated $f"
done

echo "Updated $COUNT file(s)."
