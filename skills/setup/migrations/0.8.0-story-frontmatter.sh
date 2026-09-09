#!/bin/bash

# 0.8.0-story-frontmatter.sh
# Converts story and activity files from prose header metadata to YAML
# frontmatter, and remaps the story `type` vocabulary.
#
# Three transforms, all on files under <product-dir>/iterations/*/:
#
#   1. STORY FILES  stories/story-*.md
#      Prose headers become frontmatter keys:
#        **Story ID**: 0012        ->  id: STORY-0012      (widened, prefixed)
#        **Priority**: P1          ->  priority: P1
#        **Status**: Draft         ->  status: Draft
#        **Type**: Infrastructure  ->  type: ops           (see remap below)
#        **Personas**: a, b        ->  personas: [a, b]
#        **Labels**: x, y          ->  labels: [x, y]
#        **Epic**: EPIC-0002 - T   ->  epic: epic-0002
#      The `# User Story: <title>` H1 seeds `title:` and is left in the body.
#      `**Iteration**:` under `## Source`/`## Metadata` seeds `iteration:`
#      and is removed from the body (it was a duplicate).
#      `**Size**:` under `## Estimate` becomes `size:` and is removed there.
#
#   2. TYPE VOCABULARY  (only inside a resolved type field)
#        Regular        -> feature
#        Spike          -> spike
#        Bug            -> bug
#        Refactor       -> refactor
#        Doc            -> doc
#        Infrastructure -> NOT REMAPPED - needs judgment, reported instead
#        Quality        -> NOT REMAPPED - needs judgment, reported instead
#        Risk           -> NOT REMAPPED - it is not a story type at all
#
#   3. ACTIVITY FILES  story-maps/activities/activity-*.md
#        **ID**: ACTIVITY-01  ->  id: ACTIVITY-0001    (widened to 4 digits)
#        **Order**: 1         ->  order: 1
#        **Personas**: a      ->  personas: [a]
#        **Description**: ... ->  description: ...
#      The `# Activity: <name>` H1 seeds `title:`.
#      Filenames are widened too: activity-06-slug.md -> activity-0006-slug.md
#
# Usage:
#   ./0.8.0-story-frontmatter.sh --dry-run [<product-dir>]
#   ./0.8.0-story-frontmatter.sh --apply   [<product-dir>]
#
# <product-dir> defaults to ./product
#
# GUARD (what makes this idempotent):
#   A file that ALREADY STARTS WITH `---` on line 1 is skipped entirely. That
#   is the fixed point: once converted, there is nothing to convert. Prose
#   headers are only read from files with no frontmatter, so a second run
#   matches nothing and reports a no-op.
#
#   The three judgment cases (Infrastructure / Quality / Risk) are REPORTED,
#   NEVER GUESSED, and the file is still converted with its type field left
#   out. Leaving the key absent is correct: absent means `feature`, and the
#   companion .md walks the PM through setting the real value. Writing a wrong
#   type would be certified as correct by the 7.3 check; an absent one is a
#   visible gap. Guards fail open, never closed.
#
#   `assignee` and `size` are NEVER invented. Both are PM judgments; the
#   companion .md collects them.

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

CONVERTED=0
SKIPPED=0
JUDGMENT=""

# Extract a prose header value: **Field**: value  -> value
prose_field() {
    # $1 = file, $2 = field name (regex-safe)
    sed -n "s/^\*\*$2\*\*:[[:space:]]*\(.*\)[[:space:]]*$/\1/p" "$1" | head -1
}

# "a, b" -> "[a, b]"; empty -> ""
to_list() {
    local v="$1"
    [ -z "$v" ] && return 0
    # strip a trailing parenthetical hint from template text
    v=$(printf '%s' "$v" | sed 's/[[:space:]]*(.*)$//')
    [ -z "$v" ] && return 0
    printf '[%s]' "$v"
}

# Widen a ref-id to 4 digits: ACTIVITY-01 -> ACTIVITY-0001
widen() {
    printf '%s' "$1" | awk -F- '{ printf "%s-%04d", $1, $2 }'
}

remap_type() {
    case "$1" in
        Regular|regular)   printf 'feature' ;;
        Spike|spike)       printf 'spike' ;;
        Bug|bug)           printf 'bug' ;;
        Refactor|refactor) printf 'refactor' ;;
        Doc|doc)           printf 'doc' ;;
        *)                 printf '' ;;   # judgment cases -> caller reports
    esac
}

convert_story() {
    local f="$1"

    if head -1 "$f" | grep -q '^---$'; then
        SKIPPED=$((SKIPPED + 1))
        return 0
    fi

    local id pri status type personas labels epic iter size title
    id=$(prose_field "$f" "Story ID")
    pri=$(prose_field "$f" "Priority")
    status=$(prose_field "$f" "Status")
    type=$(prose_field "$f" "Type")
    personas=$(prose_field "$f" "Personas")
    labels=$(prose_field "$f" "Labels")
    epic=$(prose_field "$f" "Epic")
    iter=$(prose_field "$f" "Iteration")
    size=$(prose_field "$f" "Size")
    title=$(sed -n 's/^# User Story:[[:space:]]*\(.*\)$/\1/p' "$f" | head -1)

    # No prose ID and no H1 -> not a story file we understand. Fail open.
    if [ -z "$id" ] && [ -z "$title" ]; then
        echo "  SKIP (unrecognized shape): $f"
        SKIPPED=$((SKIPPED + 1))
        return 0
    fi

    # Widen a bare number or short id into STORY-NNNN
    case "$id" in
        STORY-*) id=$(widen "$id") ;;
        "")      id="" ;;
        *)       id=$(printf 'STORY-%04d' "$(printf '%s' "$id" | sed 's/^0*//; s/^$/0/')") ;;
    esac

    local mapped_type=""
    if [ -n "$type" ]; then
        mapped_type=$(remap_type "$type")
        if [ -z "$mapped_type" ]; then
            JUDGMENT="${JUDGMENT}  $f — **Type**: $type (needs a decision; see the companion .md)
"
        fi
    fi

    # Build the frontmatter block
    local fm="---
"
    [ -n "$id" ]     && fm="${fm}id: $id
"
    [ -n "$title" ]  && fm="${fm}title: $title
"
    [ -n "$iter" ]   && fm="${fm}iteration: $iter
"
    [ -n "$pri" ]    && fm="${fm}priority: $pri
"
    [ -n "$size" ]   && fm="${fm}size: $size
"
    [ -n "$status" ] && fm="${fm}status: $status
"
    [ -n "$mapped_type" ] && fm="${fm}type: $mapped_type
"
    local plist llist
    plist=$(to_list "$personas")
    llist=$(to_list "$labels")
    [ -n "$plist" ] && fm="${fm}personas: $plist
"
    [ -n "$llist" ] && fm="${fm}labels: $llist
"
    if [ -n "$epic" ]; then
        # **Epic**: EPIC-0002 - Courier handoff  ->  epic-0002
        local eslug
        eslug=$(printf '%s' "$epic" | sed 's/^EPIC-\([0-9]*\).*$/epic-\1/')
        [ -n "$eslug" ] && fm="${fm}epic: $eslug
"
    fi
    fm="${fm}---
"

    if [ "$MODE" = "dry" ]; then
        echo "  CONVERT: $f"
        printf '%s' "$fm" | sed 's/^/    | /'
    else
        # Strip the prose header lines and the duplicated Iteration/Size lines,
        # then prepend the frontmatter.
        local body
        body=$(sed \
            -e '/^\*\*Story ID\*\*:/d' \
            -e '/^\*\*Epic\*\*:/d' \
            -e '/^\*\*Priority\*\*:/d' \
            -e '/^\*\*Type\*\*:/d' \
            -e '/^\*\*Status\*\*:/d' \
            -e '/^\*\*Personas\*\*:/d' \
            -e '/^\*\*Labels\*\*:/d' \
            -e '/^\*\*Iteration\*\*:/d' \
            -e '/^\*\*Size\*\*:/d' \
            "$f" | awk '
                BEGIN { blanks = 0 }
                /^$/ { blanks++; next }
                {
                    if (blanks > 0) {
                        n = blanks
                        if (!squeezed && seen_h1 && n > 1) { n = 1; squeezed = 1 }
                        for (i = 0; i < n; i++) print ""
                        blanks = 0
                    }
                    if (/^# /) seen_h1 = 1
                    print
                }
                END { for (i = 0; i < blanks; i++) print "" }
            ')
        printf '%s%s\n' "$fm" "$body" > "$f.tmp" && mv "$f.tmp" "$f"
        echo "  CONVERTED: $f"
    fi
    CONVERTED=$((CONVERTED + 1))
}

convert_activity() {
    local f="$1"

    if head -1 "$f" | grep -q '^---$'; then
        SKIPPED=$((SKIPPED + 1))
        return 0
    fi

    local id order personas desc title
    id=$(prose_field "$f" "ID")
    order=$(prose_field "$f" "Order")
    personas=$(prose_field "$f" "Personas")
    desc=$(prose_field "$f" "Description")
    title=$(sed -n 's/^# Activity:[[:space:]]*\(.*\)$/\1/p' "$f" | head -1)

    if [ -z "$id" ] && [ -z "$title" ]; then
        echo "  SKIP (unrecognized shape): $f"
        SKIPPED=$((SKIPPED + 1))
        return 0
    fi

    [ -n "$id" ] && id=$(widen "$id")

    local fm="---
"
    [ -n "$id" ]       && fm="${fm}id: $id
"
    [ -n "$title" ]    && fm="${fm}title: $title
"
    [ -n "$order" ]    && fm="${fm}order: $order
"
    local plist
    plist=$(to_list "$personas")
    [ -n "$plist" ]    && fm="${fm}personas: $plist
"
    [ -n "$desc" ]     && fm="${fm}description: $desc
"
    fm="${fm}---
"

    # Widen the filename too: activity-06-slug.md -> activity-0006-slug.md
    local dir base newbase
    dir=$(dirname "$f")
    base=$(basename "$f")
    newbase=$(printf '%s' "$base" | sed 's/^activity-\([0-9]\{1,3\}\)-/activity-000\1-/; s/^activity-0*\([0-9]\{4\}\)-/activity-\1-/')

    if [ "$MODE" = "dry" ]; then
        echo "  CONVERT: $f"
        [ "$base" != "$newbase" ] && echo "    rename -> $dir/$newbase"
        printf '%s' "$fm" | sed 's/^/    | /'
    else
        local body
        body=$(sed \
            -e '/^\*\*ID\*\*:/d' \
            -e '/^\*\*Order\*\*:/d' \
            -e '/^\*\*Personas\*\*:/d' \
            -e '/^\*\*Description\*\*:/d' \
            "$f")
        printf '%s%s\n' "$fm" "$body" > "$f.tmp" && mv "$f.tmp" "$f"
        if [ "$base" != "$newbase" ]; then
            if git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
                git mv "$f" "$dir/$newbase" 2>/dev/null || mv "$f" "$dir/$newbase"
            else
                mv "$f" "$dir/$newbase"
            fi
        fi
        echo "  CONVERTED: $dir/$newbase"
    fi
    CONVERTED=$((CONVERTED + 1))
}

echo "Story and activity frontmatter migration (0.8.0) — mode: $MODE"
echo

echo "Story files:"
found_any=0
for f in "$PRODUCT_DIR"/iterations/*/stories/story-*.md; do
    [ -e "$f" ] || continue
    found_any=1
    convert_story "$f"
done
[ "$found_any" -eq 0 ] && echo "  (none found)"

echo
echo "Activity files:"
found_any=0
for f in "$PRODUCT_DIR"/iterations/*/story-maps/activities/activity-*.md; do
    [ -e "$f" ] || continue
    found_any=1
    convert_activity "$f"
done
[ "$found_any" -eq 0 ] && echo "  (none found)"

echo
if [ -n "$JUDGMENT" ]; then
    echo "NEEDS A DECISION — type values that were not remapped:"
    printf '%s' "$JUDGMENT"
    echo "  These files were converted with NO type: key (which reads as 'feature')."
    echo "  Work through 0.8.0-story-frontmatter.md to set the real value."
    echo
fi

if [ "$CONVERTED" -eq 0 ]; then
    echo "nothing to do — every story and activity file already has frontmatter"
    exit 0
fi

echo "Summary: $CONVERTED converted, $SKIPPED already-migrated or unrecognized."
if [ "$MODE" = "dry" ]; then
    echo "Dry run — nothing written. Re-run with --apply to perform it."
else
    echo "Applied. Still to do by hand (see the companion .md):"
    echo "  - assignee: on every story (ai | human | either)"
    echo "  - size: on any story that had none"
    echo "  - the type decisions listed above, if any"
    echo "  - backlog.md index columns"
fi
