---
name: story-map
description: Create a Jeff Patton story map in Miro from repo story files, read human changes back, and interpret their meaning. Use when a PM asks to build, refresh, or absorb a story map.
tags: [product-management, visualization, miro, workshop]
---

# Story Mapping Skill

Round-trip workflow between repo-resident user stories and a Miro story map. Backbone activities run across the top in temporal order; NOW / NEXT / LATER release slices run vertically; stories sit at the intersections.

The map is **Patton-narrative-scoped**: one map per iteration, representing the iteration's full end-to-end narrative — even when multiple actors are involved. Per Patton, the backbone reads as the system's flow through time (e.g. *Restaurant prepares → Courier picks up → Courier delivers → Order completes*), and actor handoffs sit on the same map so they're visible. Persona is an emoji-prefix attribute on stories and on backbone activity headers — one emoji per persona, so handoffs read along the spine — not a separate map or a swim-lane axis.

## When to use this skill

- **Create** a story map from existing stories (`create` mode).
- **Refresh** an existing story map after stories changed in the repo (`refresh` mode).
- **Read** a Miro board back and update the repo to match human changes from a workshop (`absorb` mode).

If unsure which mode, ask: "Are we pushing repo → board, pulling board → repo, or interpreting what changed on the board?"

## Required tools

- Official Miro MCP at `mcp.miro.com`: `mcp__miro-official__layout_get_dsl` (load the DSL grammar **once** per run, then reuse — a prerequisite of `layout_create`), `mcp__miro-official__layout_create` (build the board + items), `mcp__miro-official__layout_read` (round-trip read for absorb), `mcp__miro-official__layout_update` (refresh-mode mutations), `mcp__miro-official__context_get` (board metadata). Story maps carry no connectors, so none is needed (release horizons are thin rectangles, not edges) — though the DSL does have a first-class `CONNECTOR` type available if a future map variant wants one.
- Filesystem access to the iteration's `stories/` and `story-maps/activities/` directories, the product-level persona files at `product/personas/*.md`, and the iteration's sidecar at `product/iterations/{iteration-slug}/story-maps/miro-metadata.json`.

**Where this skill's own files live.** Paths below written as `<skill>/…` mean
`${CLAUDE_PLUGIN_ROOT}/skills/story-map/…` — the plugin's versioned install directory, **not** the
user's project. Reference docs and templates ship with the plugin; only `product/` paths refer to
the project. Resolve `<skill>` before reading, and never conclude a bundled file is missing from a
search of the project.

**Execution context:** this skill runs *inside* a board worker agent (`board-builder` for create / refresh, `absorb-interpreter` + `board-writer` for absorb), which is where the official Miro MCP is registered. The main thread never calls `mcp__miro-official__*` directly — the router (`story-shaping`) spawns the worker, the worker loads this skill. The official MCP renders stickies, shapes (including rounded rectangles), and text — the primitives this spec uses. See the canonical write forms in `<skill>/reference/create-story-map.md` and `<skill>/reference/read-board-state.md` (explicit defaults, matching-color borders) so create output is diff-stable against `layout_read`.

## Board naming and location

**Board name:** `{project} — Story Map — {iteration-slug}`

`{project}` is derived from `basename "$(git rev-parse --show-toplevel)"`. Override by placing a single-line file at `.claude/project-name.txt` in the host repo. `{iteration-slug}` is the iteration folder name (e.g. `YYYY-MM-DD-{iteration-slug}`).

**Cardinality:** exactly one story-map board per iteration. If the iteration has genuinely independent narratives that don't share a backbone, create a second iteration — don't split the map.

**Location:** if the host's Miro account uses team folders, place the board in `{project}` (or a sub-folder if the host has one per iteration). The skill does not create folders.

**Lifecycle:** when an iteration moves to `_archive/`, rename the board to `{project} — Archived — Story Map — {iteration-slug}`. Do not delete.

**Referencing the board in chat:** whenever this skill — or any response Claude writes about the board — refers to it, include the full URL from the sidecar's `board_url` field (e.g., `https://miro.com/app/board/{board_id}=`). Don't reference a board by name or ID alone; the URL is what makes it one click from Claude Code to the live board. This rule applies anywhere a Miro board is mentioned.

## Objects on the map (visual vocabulary)

Two layers, distinguishable by shape:

- **Stickies = delivery layer.** Things the team commits to build.
- **Rounded rectangles = discovery layer.** Things being investigated. Same fill colors as OST and assumption-map so the visual language is one vocabulary across all three boards.

| Object | Miro form | Fill color | Notes |
|---|---|---|---|
| Activity header (backbone) | Sticky | Miro `dark_blue` | Top row, temporal order. One per backbone step; each header maps to an `activities/activity-{NNNN}-{slug}.md` file (see "Activity files"). The owning persona(s) from the activity file's `personas` field render as an emoji prefix on the header (`🛵 Courier picks up`), so the backbone reads as a sequence of actors and handoffs are visible along the spine. Sub-activity rows (Patton "tasks") are not rendered — add activity files if finer granularity is needed. |
| Story | Sticky | type-color (see below) | Body cards. Persona indicated via emoji prefix on content (one emoji per persona for multi-actor stories). |
| Release horizon | Thin rectangle (`total_width × 12`, `#222222`) | n/a | Horizontal line separating NOW / NEXT / LATER, spanning the full map width. Three per map (NOW/NEXT, NEXT/LATER, LATER end). |
| Swim-lane label | Text, bold, `font_size 72` | n/a | One per slice (NOW, NEXT, LATER), placed to the left of the map and vertically centered in the lane. NOW label is the left-edge bounds landmark. |
| **Opportunity** (Torres-unified: problem / pain / need / desire) | Rounded rectangle | n/a | **Dormant** by design. An opportunity relates to an *outcome* (the OST's job), not an *activity* — nothing renders, classifies, or forwards opportunities on the story map today. Kept as a spec placeholder for the future cross-board linkage release. |
| **Assumption** | Rounded rectangle | Miro `light_green` | Things we're treating as true but haven't verified. Placed **beside the story or activity it questions** (`relates_to:`), not in a band. Absorb proposes new ones as canonical `ASSUMPTION-{NNNN}` files in `product/assumptions/`. Disambiguated from a `light_green` `refactor` sticky by **shape**. A risk is one of these, never a story — see "Assumptions on the story map". |
| Persona legend | Rectangle shape with HTML content | `#f5f5f5` | One shape (not a frame, not stacked text items) right of the map, text at `size 24`. HTML `<p>` per persona, `<strong>`-wrapped emoji + slug. Right-edge bounds landmark. |
| Shape legend | Heading text + 3 copyable sample shapes | sample fills | Below the persona legend. Real copyable samples — a `light_yellow` story sticky, a `dark_blue` activity sticky, a `light_green` assumption rounded rectangle — each labelled in its own content. Off-map chrome; recorded in the sidecar so absorb doesn't misread the samples as orphans. |
| Iteration title | Text, bold, `font_size 96` | n/a | Top of the board, above the activity headers. Content is `{iteration title} — Story Map`. Top-edge bounds landmark. |

**Story type colors** (sticky fill):

- **light_yellow** — regular user stories
- **cyan** — infrastructure / technical
- **violet** — spike / research
- **light_blue** — quality / testing / compliance
- **light_orange** — risk / defect-prone
- **red** — bug / defect
- **light_green** — refactor / tech debt
- **gray** — documentation or removed

Activity headers always **dark_blue**. Persona legend is a `#f5f5f5` rectangle shape (HTML content), not a frame.

**Persona indication:** stories and activity headers carry an emoji prefix drawn from the persona files' `emoji` key (`product/personas/{slug}.md`). Example: `🍳 Restaurant confirms item count at pack-ready`. The legend on the board maps emoji → persona name.

A story or activity may name **more than one persona** (`personas` is a list). Render one emoji per persona, space-separated, in the order written — primary actor first. This is how Patton's handoffs show up: a multi-persona story is a moment two actors act together (e.g. `🛵 🍽️ STORY-0008 / Eater enters handoff PIN`, the courier-to-eater PIN exchange), and a multi-persona activity header marks a co-owned backbone step. Where adjacent activity headers carry different emoji, the reader sees the baton pass along the spine. Keep the visual to ~3 emoji; an activity that genuinely needs more is usually a hidden handoff that wants splitting into separate activity files — surface that to the PM rather than rendering a crowded header.

**Map bounds (for absorb mode):** the canonical map area is defined by four landmark items — title (top), LATER end horizon line (bottom), NOW swim-lane label (left), persona legend (right). Absorb mode reads this rectangle and treats anything outside as off-map. The mechanism is landmark-relative, so if a PM drags a landmark, the bounds shift with it.

## Modes

### 1. Create mode

Push repo → Miro. Follow `<skill>/reference/create-story-map.md` end-to-end.

**Inputs:** iteration slug. All stories under `product/iterations/{iteration-slug}/stories/`, the backbone from `story-maps/activities/*.md` (one file per activity, ordered by `Order`), the persona legend derived from `product/personas/*.md`, plus the canonical assumption files at `product/assumptions/assumption-*.md`, of which only those carrying a `relates_to:` naming a story or activity on this map are rendered. An `opportunities.md` file, if present, is ignored — opportunities on the story map are dormant.

**Outputs:**
- A new Miro board named per the convention above with the iteration title (top-edge landmark), activity headers, story stickies (persona-prefixed), assumption rounded rectangles placed beside the story or activity they question, NOW/NEXT/LATER release horizons + swim-lane labels, and a persona legend rectangle (right-edge landmark).
- `story-maps/activities/activity-{NNNN}-{slug}.md` files, if the iteration has none yet — activity files are a prerequisite the same way stories are. Create mode derives the backbone **from the flow** and writes the files (with PM approval) before rendering; see "Deriving a backbone".
- `product/iterations/{iteration-slug}/story-maps/miro-metadata.json` sidecar recording every Miro item ID.
- A summary to the user with the board URL.

### 2. Refresh mode

Push repo → Miro, preserving the existing board.

**Inputs:** iteration slug.

1. Read `product/iterations/{iteration-slug}/story-maps/miro-metadata.json`.
2. Diff repo state against sidecar.
3. For each diff:
   - **Added** story → create a new sticky and append its ID to the sidecar.
   - **Removed** story → update the sticky color to gray and prepend "(Removed)" to the content. Do NOT delete from Miro.
   - **Changed** priority → reposition to the new swim lane.
   - **Changed** title / type / persona → update content or color.
   - **Added** assumption → create a `light_green` rounded rectangle beside the story or activity its `relates_to:` names. (Opportunities are dormant — not rendered.)
   - **Added / renamed** activity (a new `activities/*.md` file, or a title change in an existing one) → create or re-content the dark_blue header sticky, recompute spans, and update the sidecar entry keyed by `activity_ref`.
4. Save `last_synced_at` in the sidecar.

Refresh also **re-canonicalizes** any sticky a human has touched on the board: the Miro inline editor collapses two-line sticky content to a single `<p>` line on first click-into-edit (see `<skill>/reference/read-board-state.md` "Sticky-content parser"). Re-rendering the sticky content from the story file restores the canonical `{emoji} STORY-NNNN\n{short title}` form. Run refresh after an absorb if the board has visually drifted.

### 3. Absorb mode (two-pass: structural diff, then semantic interpretation)

Pull Miro → repo. This is the green-field capability at the center of the round-trip. Two passes, run in order.

**Inputs:** iteration slug. Operates against the sidecar at `story-maps/miro-metadata.json`. New stories surfaced by absorb get added to the iteration's `stories/` directory after PM approval. New assumptions surfaced by absorb are **proposed as real `ASSUMPTION-{NNNN}` files** at `product/assumptions/`, the canonical store owned by `assumption-map` — accept/edit/reject like any other proposal. See "Assumptions on the story map".

- **Structural diff pass** — see `<skill>/reference/read-board-state.md`. Classifies every board item against the sidecar; produces a structured list of moves, adds, removes, content changes. No interpretation.
- **Semantic interpretation pass** — see `<skill>/reference/interpret-changes.md`. Takes the structural diff and reasons about what the human edits *mean* (new story, rescope, backbone promotion, deprecation), and proposes assumptions surfaced during mapping as canonical assumption files. Always proposes; the PM decides.

This two-pass split maps to established practice in tree-diff theory — see graphtage and Diff/TS for prior art on the structural-vs-semantic distinction.

**High-level flow:**

1. **Fetch** board state via `mcp__miro-official__layout_read` (see `<skill>/reference/read-board-state.md`).
2. **Structural diff pass:** using the sidecar as a map, classify every observed board item as:
   - Known item, unchanged
   - Known item, moved (new swim lane / new activity column) → repo update
   - Known item, content changed → flag for review (repo keeps source-of-truth, but note the change)
   - Known item, recolored (new fill color) → story `Type` reclassification, deterministic structural proposal
   - New sticky with no sidecar record → candidate new story
   - New rounded rectangle with Miro `light_green` fill → orphan assumption (classified by shape + color, anywhere on the map) → proposed as an `ASSUMPTION-{NNNN}` file
   - Missing item (in sidecar, not on board) → warn, keep repo unchanged
3. **Semantic interpretation pass:** for each candidate, run the interpretation prompt in `<skill>/reference/interpret-changes.md` to decide:
   - New story? Suggest ID, activity, priority, draft title, persona prefix.
   - New activity column? Propose a new `activities/activity-{NNNN}-{slug}.md` (backbone extension — parallel to a new story).
   - Re-slicing of releases? Propose the new slice boundaries.
   - New assumption? Propose `product/assumptions/assumption-{NNNN}-{slug}.md`, resolving its parent `solution:` first and asking the PM when it is ambiguous.
4. **Propose, don't apply.** Present every proposed repo change to the user for approval. On approval, write new story markdown files, update existing ones, and update the sidecar.

**Important:** absorb mode NEVER deletes repo files without explicit approval. A sticky removed from the board is a warning, not a cascade.

## Story file format

Each story lives at `product/iterations/{iteration-slug}/stories/story-{NNNN}-{slug}.md`.

**Metadata is YAML frontmatter**, and the story file is the authoritative copy. This skill parses
it; it does not parse prose headers. Fields are defined once in
[`story-management/SKILL.md`](../story-management/SKILL.md) — never restate a vocabulary here.

```yaml
---
id: STORY-{NNNN}
title: {story title}
iteration: {iteration-slug}
priority: P0 | P1 | P2 | P3
size: XS | S | M | L | XL
status: Draft | Ready | In Progress | Built | Done
type: bug | feature | spike | ops | refactor | doc
assignee: ai | human | either
personas: [{persona-slug}]        # a list; more than one for a story spanning actors
labels: [{area}]
epic: epic-{NNNN}-{slug}          # optional
---
```

`type` drives the sticky fill color (see `<skill>/reference/create-story-map.md` Step 1's color
table). It is optional — absent renders as `feature`. Absorb mode's `recolored` state proposes
adding or updating this **field** when a human changes a sticky's color on the board.

**Pre-0.8.0 stories used prose headers** (`**Story ID**: 0012`) and a different `Type` vocabulary.
Those are migrated by `0.8.0-story-frontmatter.md`; this skill reads frontmatter only. A story
still in the old shape is a §7.3 validation failure, not something to parse as a fallback — see
`setup` §7.3.

Note `id:` carries the full `STORY-{NNNN}`, not a bare `{NNNN}` as the old prose line did.

The skill renders persona as an emoji prefix — one emoji per persona named in the `personas:` list, in the order written. Persona-emoji mapping comes from each persona file's `emoji` frontmatter key (`product/personas/{slug}.md`) and is reproduced on the board's persona legend rectangle.

Body follows with user story, acceptance criteria, design references, etc. See `<skill>/templates/story.md`.

## Activity files

The backbone is stored as first-class activity files — one `.md` per backbone activity, mirroring the OST's one-object-one-file rule. The iteration README holds no map structure; like the OST and assumption-map READMEs, it is orientation prose only.

**Location:** `product/iterations/{iteration-slug}/story-maps/activities/activity-{NNNN}-{slug}.md`

Co-located under `story-maps/` (not the iteration root) because the backbone is a property of the map, not the whole iteration — the sidecar lives there for the same reason.

**Frontmatter** (parsed by this skill; mirrors the persona and story file style):

```yaml
---
id: ACTIVITY-{NNNN}
title: Restaurant prepares order
order: 1
personas: [restaurant]
description: Optional prose about this lifecycle step.
---
```

`id` and `order` are required; `personas` (which persona(s) own this lifecycle step) and
`description` are optional. `order` drives left-to-right column placement. `personas` resolves to
an emoji prefix on the header (one emoji per persona, in list order), so a co-owned step shows
both actors and the backbone reads as a sequence of owners — this is how Patton's handoffs become
visible on the spine. The activity's display text — what renders on the dark_blue header sticky —
is that emoji prefix followed by `title` (the prefix is omitted if the file has no `personas`).
The skill enumerates `activities/*.md` sorted by `order` to lay out the columns.

**`ACTIVITY-{NNNN}` is four digits**, like every other ref-id in the framework. Pre-0.8.0 activity
files used prose headers and a two-digit `ACTIVITY-01`, which the §7.3 "Artifact IDs" check
correctly rejects; both are fixed by `0.8.0-story-frontmatter.md`.

On what to do when no activity files exist, see "Deriving a backbone" below — **do not** infer one
from the stories as a first resort.

### Deriving a backbone

**A story map is built top-down: activities first, then stories underneath them.** That is the
point of the technique. The backbone is the narrative of what the user is trying to accomplish,
and the stories are what fills it in. The finding you are looking for is an activity with **thin
or no story coverage** — and that finding is only possible if the backbone was derived
*independently* of the stories you happen to have.

**Order of preference when an iteration has no `activities/` files:**

1. **Ask the PM to describe the end-to-end flow.** What does the user do, first to last, to get
   the outcome this iteration is about? Write the activity files from that, then place the
   existing stories into the columns. This is the sequence that makes the map worth building.
2. **Derive it from the synthesis or the solution brief** — the same source the stories came from,
   read for the *flow* rather than for the work items.
3. **Infer it from the stories — last resort, and say what it costs.** A backbone inferred from
   stories has **full coverage by construction**: every activity has a story, because every
   activity came from a story. The map is then a rearrangement of the backlog, and *it cannot show
   a gap.* That is the failure mode, not an edge case. If you do this, tell the PM plainly that
   the resulting map cannot reveal a missing story, and offer route 1 again afterwards.

**An empty activity column is a legitimate result, not a defect to fill.** An activity may happen
entirely outside the product — a lead mentor requesting an account by email, a contract being
signed — and still belong on the backbone, because it is where a future story will attach. Render
it with no stories under it and leave it alone. Do not invent a story to fill a column, and do not
drop the column because it is empty.

**A story spanning several activities is a size smell.** The normal shape is *many stories per
activity*; one story covering three consecutive backbone steps usually means the story is too big.
Surface it as a question — "STORY-NNNN covers N activities; is it too big to build as one thing?"
— rather than silently solving it as a rendering problem. Render it at its first activity with a
note naming the others it covers.

A story can legitimately span activities, so this is a **prompt, not a rule**. If the PM confirms
the size is right, leave it. (A dedicated spanning shape is undecided; the prompt matters more.)

## Assumptions on the story map

An assumption is a **shared object** between the story map and the assumption map — not a story
type. It has no acceptance criteria, no size and nothing to build; it has a hypothesis, a test
method and a result. Never create a story to hold a risk, and never give a story a `Risk` type
(0.8.0 removed that value from the `type` vocabulary — see `story-management`).

The canonical object is `ASSUMPTION-{NNNN}` at `product/assumptions/assumption-{NNNN}-{slug}.md`,
owned by `assumption-map` and product-scope, so it is already addressable from any iteration's
artifacts without moving anything. The seam is the ref-id, exactly as with `epic:` and
`prototype_refs:`.

**The solution is the scope-holder.** Every assumption carries `solution: SOL-{NNNN}`, and the
assumption map for that solution shows the complete set. The story map shows a **partial view**:

| | Assumption map | Story map |
|---|---|---|
| Shows | Every assumption with `solution: SOL-{NNNN}` | Only those whose `relates_to:` names an object on this map |
| Scope | One solution | One iteration, which may span solutions |
| Layout | Importance × evidence 2×2 | Beside the story or activity questioned |
| Role | The instrument for deciding what to test first | Where assumptions surface while walking the backbone |

`relates_to:` is a **render instruction, not ownership**. Its absence is the normal case and means
"tracked on the assumption map, not shown here" — not an error. Ownership is `solution:`, and it
does not change because a sticky moved.

**Both directions work:**

- **Render.** An assumption with `relates_to: STORY-{NNNN}` draws beside that story's sticky; with
  `relates_to: ACTIVITY-{NNNN}` it draws under that activity header. Backbone-level risks are
  common — "we're assuming the operator already has an account" is about the step, not any one
  story — and forcing those onto a nearby story misattributes them.
- **Create.** A new green rounded rectangle drawn during a review becomes a proposed
  `ASSUMPTION-{NNNN}` file, with its parent solution resolved first. This is the more valuable
  direction: story mapping is one of the moments risks actually surface, and before this the
  observation had nowhere to go except a story pretending to be buildable work.

Absorb's write to `product/assumptions/` is this skill's **one deliberate exception** to writing
only inside `product/iterations/{iteration-slug}/`. It is PM-approved, it creates rather than
edits, and it puts a shared object in the store both artifacts read — the alternative, an
iteration-local copy, is invisible to the assumption map, which defeats the point.

**Allocate ids with `${CLAUDE_PLUGIN_ROOT}/skills/assumption-map/scripts/find-highest-assumption.sh`.**
Two skills mint `ASSUMPTION-{NNNN}`; a hand-counted id collides.

## Persona legend

The persona legend (slug · emoji · display name) is product-level, not per-iteration, and is
**derived** — there is no legend file. Read `product/personas/*.md` and take `slug`, `emoji`, and
`name` from each one's frontmatter:

```yaml
---
type: Persona
slug: courier
name: Delivery courier
emoji: 🛵          # optional; board rendering only
---
```

Sort by `slug` so the rendered legend is stable across runs. A persona file with no `emoji` gets
no prefix — render its stories without one rather than substituting a placeholder.

**Changed in 0.6.0: one file per persona, and the `## Legend` table is gone.** It used to live in
`product/personas.md`, and this skill was the only thing that read it. That table was a **second
source of truth**: it had to be kept in step with personas by hand, and detecting staleness needed
machinery that existed *only because the table existed*. With `emoji` on the persona file, the
failure mode becomes "persona file missing" — real, actionable, and checkable — instead of "legend
is out of date." A derived view is fine; a stored second copy is not.

Persona is still a **story attribute** (the `personas` field on each story `.md`) — a story names
personas by slug, and the slug resolves to `product/personas/{slug}.md`. The skill reads those
files at create/refresh time to build the persona legend rectangle and resolve emoji prefixes. If
a story names a persona with no matching file, warn and offer to create
`product/personas/{slug}.md` — new personas surfacing mid-story-mapping are possible but rare.

## Sidecar format

One sidecar per iteration at `product/iterations/{iteration-slug}/story-maps/miro-metadata.json`. The sidecar is a **pure index** — board identity, layout constants, bounds, and per-object entries that reference `.md` files by ref-id, same shape as the OST and assumption-map sidecars. It stores Miro item IDs for every board element: title, activity headers (each with its `activity_ref` → `activities/*.md`, plus rendered `span_left` / `span_width`), release horizons, swim-lane labels, persona legend, shape legend, each story sticky (`story_id` → `stories/*.md`, plus rendered position / lane / color and the `sticky_short_title`, a render-time choice that is not reverse-derivable), and each assumption (with its `assumption_ref` → `product/assumptions/*.md`, its `relates_to`, and the geometric `nearest_story`). The `opportunities` array stays empty — opportunities are dormant. Also captures the layout band table, the `subcolumn_pitch` / `rows_per_lane` grid constants, and the landmark-relative `bounds` block so absorb mode can read the canonical map area without hard-coded coordinates.

No authoritative *content* is duplicated into the sidecar: backbone order and activity names live in the activity files; the persona legend is derived from `product/personas/*.md`. (Earlier sidecars carried standalone `backbone` / `personas` blocks — those are gone; anything position- or render-shaped in the sidecar is derived state, re-derivable from board geometry on absorb.)

## Activity × release layout (canonical)

See `<skill>/reference/create-story-map.md` for the full coordinate specification. Summary:

- Iteration title (bold, font_size 96) at the top (y=-1230), content `{iteration title} — Story Map`. Top-edge bounds landmark.
- Activity headers (dark_blue stickies) at y=-600. Each activity owns a horizontal **span**, not a fixed column — the span runs from its header's left edge to the next header's left edge (last activity owns everything to its right). Header is left-aligned to its span. Span width = sub-columns needed × 600 px; the whole map is centered around x=0. Stories under an activity fill a grid within the span (down a sub-column to the lane's row limit — NOW 5, NEXT/LATER 3 — then wrap right).
- NOW / NEXT / LATER stories below, separated by three release horizons (thin `total_width × 12 #222222` rectangles at y=675, 1653, 2631).
- Swim-lane label per slice (bold text, font_size 72) at `x = map_left - 350`, vertically centered in each lane. NOW label is the left-edge bounds landmark.
- Persona legend (`#f5f5f5` rectangle, HTML content, text `size 24`) right of the map. Right-edge bounds landmark. Shape legend (copyable sample shapes) stacked below it.
- Assumptions (`light_green` rounded rectangles) are placed beside the story each one questions — no separate band. Classified on absorb by shape + color, anywhere on the map.

## Error handling

- No Miro MCP available → tell the user which MCP to install and stop cleanly.
- Story file with no Story ID header → skip with warning, list skipped files at end.
- Story with no `personas` field → warn and ask the PM to assign at least one persona before render.
- No `story-maps/activities/` files → warn and work through "Deriving a backbone" — ask the PM for the end-to-end flow first; inferring from stories is the last resort and must be flagged as unable to reveal gaps.
- No `product/personas/` directory, or it is empty → warn and stop; offer to draft one file per persona from the stories' `personas` fields.
- Story names a persona slug with no `product/personas/{slug}.md` → warn and offer to create that file.
- Persona file with no `emoji` → render its stories with no prefix; do not substitute a placeholder.
- Sidecar missing but board referenced → offer to rebuild the sidecar by matching sticky content to story IDs.
- Two stories with the same ID → refuse to sync, ask the user to resolve.
- Assumption `relates_to:` names an id not on this map → skip that assumption, and list the skipped refs at the end. A dangling ref usually means the story or activity was deleted; do not guess a replacement.
- Assumption file with prose headers instead of frontmatter → do not attempt to parse it. Point the PM at `0.9.0-assumption-frontmatter.sh`; a half-parsed assumption renders in the wrong quadrant on its assumption map.
- New assumption drawn on the map whose parent solution cannot be resolved → ask the PM which solution owns it. Never write the file without `solution:` — it would render on no assumption map at all.

## Related skills

- `opportunity-tree` — same round-trip pattern, tree topology. Story-map ↔ OST linkage is **deferred** — opportunities on the story map are dormant; the OST owns opportunities.
- `assumption-map` — Torres assumption-mapping, and the owner of the `ASSUMPTION-{NNNN}` object. Assumptions are **shared objects** between the two artifacts: the assumption map holds the complete set for a solution, the story map renders the subset carrying `relates_to:` and proposes new ones surfaced during mapping. See "Assumptions on the story map".
