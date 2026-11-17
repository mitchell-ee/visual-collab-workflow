---
name: opportunity-tree
description: Create, refresh, or absorb a Teresa Torres Opportunity Solution Tree (OST) on Miro. Use when a PM asks to visualize outcomes, opportunities, solutions, and assumption tests from Continuous Discovery Habits.
tags: [product-management, visualization, miro, discovery, torres]
---

# Opportunity Tree Skill

Round-trip workflow between a **product-level** repo-resident OST and a Miro board. The OST is not iteration-bound — it's the product's persistent map of outcomes, opportunities, candidate solutions, and assumption tests, seeded with strategic/known problems and enriched over time as evidence arrives from strategic discovery and per-iteration discovery.

Structure (left-to-right). Opportunities nest — a single outcome can decompose through multiple tiers of opportunities before a solution attaches:

```
                       ┌── Opportunity ── Opportunity ── Solution ── Assumption Test
                       │                └─ Opportunity ── Solution
              Outcome ─┤
                       └── Opportunity ── Solution
  Root ─┐
        ├── Outcome ── Opportunity ── Solution
        │
        └── Outcome ── ...
```

Six modes: **seed**, **create**, **refresh**, **absorb**, **analyze**, **promote-from-inbox** (`seed` authors the source MD files for a cold-start tree from scratch; `create` renders existing files to a board; `absorb` is the structural round-trip from Miro; `promote-from-inbox` is the file-side flow that moves candidates staged by iteration synthesis into the canonical tree).

## Required tools

- Official Miro MCP at `mcp.miro.com`: `mcp__miro-official__layout_get_dsl` (load the DSL grammar **once** per run, then reuse — a prerequisite of `layout_create`), `mcp__miro-official__layout_create` (build the board + nodes + tree edges), `mcp__miro-official__layout_read` (round-trip read for absorb — returns shapes **and** `CONNECTOR` lines), `mcp__miro-official__layout_update` (refresh-mode node moves / content / fill, and connector rewiring), `mcp__miro-official__context_get` (board metadata).
- Tree edges are native DSL `CONNECTOR` items — the layout DSL has a first-class `CONNECTOR` type, so connectors are created, read, and rewired through the same MCP as the nodes. One credential (the MCP's OAuth-at-connect), no separate connector token.
- Filesystem access to `product/opportunity-solution-tree/` and its sidecar `miro-metadata.json`.

**Where this skill's own files live.** Paths below written as `<skill>/…` mean
`${CLAUDE_PLUGIN_ROOT}/skills/opportunity-tree/…` — the plugin's versioned install directory,
**not** the user's project. Reference docs ship with the plugin; only `product/` paths refer to the
project. Resolve `<skill>` before reading, and never conclude a bundled file is missing from a
search of the project.

**Execution context:** this skill runs *inside* a board worker agent (`board-builder` for create / refresh, `absorb-interpreter` + `board-writer` for absorb), which is where the official Miro MCP is registered. The main thread never calls `mcp__miro-official__*` directly — the router (`discovery`) spawns the worker, the worker loads this skill. The `seed`, `analyze`, and `promote-from-inbox` modes are file-side only (no board mutation) and run without a board worker — `seed` hands its fan-out to the `seed-ost` workflow (which also runs `board-builder` for the first render); the others run in the main thread. See the canonical write forms in `<skill>/reference/create-ost.md` and `<skill>/reference/interpret-changes.md` so create output is diff-stable against `layout_read`.

## When to use this skill

Invoke when the user asks to:

- **Build** the product's OST from outcomes and a starting set of known opportunities.
- **Refresh** the board after opportunities, solutions, or tests changed in the repo (including after iteration synthesis contributed to the tree).
- **Absorb** a workshop-modified OST board back into repo files — new opportunities discovered, solutions repositioned under different opportunities, assumption tests added.
- **Analyze** the current tree and recommend which opportunity to pursue next (selection mode; powers the iteration-entry moment).
- **Promote from inbox** — interactively move candidate opportunities staged by `discovery-synthesis` (in `inbox/`) into the canonical tree under an outcome.

## Repo conventions

OST data lives at **product-level**, under `product/opportunity-solution-tree/`:

```
product/opportunity-solution-tree/
  README.md                   # orientation — what this tree is, how it grows
  outcomes/
    outcome-{NNNN}-{slug}.md
  opportunities/
    opportunity-{NNNN}-{slug}.md
  solutions/
    solution-{NNNN}-{slug}.md
  inbox/                      # staging for per-iteration synthesis output
    {iteration-slug}-candidates.md
  miro-metadata.json          # sidecar, same pattern as story-map

product/assumptions/          # NOT under the tree — see below
  assumption-{NNNN}-{slug}.md
```

**Assumptions are a sibling of the tree, not part of it** (moved in 0.6.0). They hang off a
`Solution` via `solution:`, but they are testable objects in their own right and may be
referenced from a story map as readily as from the OST. A team may also de-risk a solution
without having built a tree at all — see `assumption-map`, "A solution is required; an OST is
not."

The tree is **not** per-iteration. Iteration discovery contributes evidence and candidates (written to `inbox/`) and the `promote-from-inbox` mode absorbs them into the canonical tree.

### File formats

OST objects use **YAML frontmatter**, like every other object rendered to a Miro board (stories
and activities since 0.8.0, assumptions since 0.9.0). Board objects are machine-read by more than
one skill and written back by absorb; prose headers cannot carry that reliably. Pre-0.9.0 files
used `**Field**:` headers — the `0.9.0-ost-frontmatter.sh` migration converts them.

**outcome-{NNNN}-{slug}.md**
```
---
id: OUTCOME-{NNNN}
title: {title}
metric: {specific metric being moved}
target: {delta}
timeframe: {by when}
---

# Outcome: {title}

## Framing
{short paragraph describing why this outcome was chosen and which side of the
product/platform it serves}
```

**opportunity-{NNNN}-{slug}.md**
```
---
id: OPP-{NNNN}
title: {title}
parent: OUTCOME-{NNNN}     # or OPP-{NNNN} for a deeper opportunity — see "One parent key"
evidence_strength: Strong | Moderate | Weak
persona: {persona}
status: Open | Exploring | Descoped
---

# Opportunity: {title}

## Description
{2–4 sentences describing the customer need, pain, or desire}

## Supporting Evidence
- {quote from interview, research, signal, or usage data; link to source}
- {quote}

## Iterations that enriched this
- {iteration-slug}: {one-line note}
```

**solution-{NNNN}-{slug}.md**
```
---
id: SOL-{NNNN}
title: {title}
parent: OPP-{NNNN}
status: Proposed | Testing | Committed | Shipped | Rejected
shaped_by_iteration: {iteration-slug}   # set when the solution was promoted from a synthesis
---

# Solution: {title}

## Description
{1–3 sentences}

## Tests
- ASSUMPTION-{NNNN}: {one-line description}   # populated after the status: Committed flip materializes assumption files
```

**Status lifecycle and the commitment trigger.** A solution lands on the OST at `status: Proposed` (created when the PM promotes a candidate from synthesis or branches via OST absorb). Flipping to `status: Committed` is the team's commitment to pursue. **That flip is also the materialization trigger for assumption files**: read the inline assumptions for this solution in the `shaped_by_iteration` iteration's `synthesis.md` (`### SOL-candidate-*` block) and write each one as `product/assumptions/assumption-{NNNN}-{slug}.md`, then list them under `## Tests` here. After materialization, the next `/assumption-map create from SOL-{NNNN}` renders the 2×2 cleanly. Other transitions (`Testing` → `Shipped` / `Rejected`) do not materialize new files; see `assumption-map` SKILL for downstream behavior.

### One parent key

**`parent:` holds the ref-id of the node above, whatever its type.** The prefix already says what
that type is — `OUTCOME-0001`, `OPP-0003`, `SOL-0007` — so a second key naming the type would be
redundant, and two mutually exclusive keys (`parent_outcome:` / `parent_opportunity:`) would make
every reader branch before it can walk up the tree.

| Object | `parent:` holds |
|---|---|
| Outcome | *(absent — outcomes are roots)* |
| Opportunity, depth 1 | `OUTCOME-{NNNN}` |
| Opportunity, deeper | `OPP-{NNNN}` (its parent opportunity) |
| Solution | `OPP-{NNNN}` (always a **leaf** opportunity) |

This matches the sidecar, which has always recorded a single `parent_ref` — the file and its
sidecar now agree instead of the file splitting one relationship across two possible keys.

**An assumption's parent is not this key.** Assumptions live in `product/assumptions/` and carry
`solution: SOL-{NNNN}`; they are not OST nodes and never appear in an OST file's `parent:`. See
`assumption-map`.

**Depth is not a file field.** An opportunity's depth is computed by walking `parent:` up to the
outcome. Putting it in the `.md` would give two sources for one fact, and re-parenting would have
to rewrite every descendant. (The sidecar's `opportunity_depth` is a different thing — rendered
layout state, derived at render time to compute the x column, the same way the story-map sidecar
records position.)

**assumption-{NNNN}-{slug}.md** (in `product/assumptions/`, alongside the tree — not inside it)

**`assumption-map` owns this format; do not restate it here.** See `assumption-map` SKILL.md
"File format" for the authoritative shape. In outline it is YAML frontmatter — `id`, `title`,
`solution`, `type`, `importance`, `evidence`, `result`, and an optional `relates_to` — followed by
Hypothesis / Method / Success criterion / Result sections.

Two copies of one file format is what let stories drift into two incompatible shapes before
0.8.0; this file is read by `assumption-map`, `story-map` and this skill, so it gets one
definition. Materialization from synthesis writes files in that shape, and ids come from
`${CLAUDE_PLUGIN_ROOT}/skills/assumption-map/scripts/find-highest-assumption.sh`.

Pre-0.9.0 files used prose headers (`**ID**:`, `**Parent Solution**:`); the
`0.9.0-assumption-frontmatter.sh` migration converts them.

**inbox/{iteration-slug}-candidates.md** (written by `discovery-synthesis`)
```
# Candidate opportunities surfaced by {iteration-slug}

Each entry below is an adjacent opportunity that emerged from interviews but
did not belong to the iteration's chosen opportunity. Promote into the tree
via `opportunity-tree promote-from-inbox`.

## Candidate 1 — {proposed title}
**Suggested parent outcome:** OUTCOME-{NNNN}
**Persona:** {persona}
**Evidence strength:** Strong | Moderate | Weak
**Evidence:**
- {quote, source}
- {quote, source}
**Notes:** {why this doesn't belong to the chosen opportunity}

## Candidate 2 — ...
```

## Board naming and location

Every project gets exactly one OST board — the OST is product-level, not iteration-bound.

**Board name:** `{project} — Product OST`

`{project}` is derived from `basename "$(git rev-parse --show-toplevel)"`. Override by placing a single-line file at `.claude/project-name.txt` in the host repo if a different display name is wanted.

**Cardinality:** singleton. Refresh in place; never duplicate. The board ID is recorded in the sidecar `miro-metadata.json` at `product/opportunity-solution-tree/`.

**Location:** if the host's Miro account uses team folders, place the board in the folder matching `{project}`. Otherwise leave at account root. The skill does not create folders — it expects the PM to set folder structure once per project.

**Referencing the board in chat:** whenever this skill — or any response Claude writes about the board — refers to it, include the full URL from `miro-metadata.json:board_url` (e.g., `https://miro.com/app/board/{board_id}=`). Don't reference a board by name or ID alone; the URL is what makes it one click from Claude Code to the live board. This rule applies anywhere a Miro board is mentioned, not just in OST contexts.

## Miro layout

> **Every render must follow `<skill>/reference/create-ost.md` exactly.** That file is the canonical spec for orientation, columns, node content format, the per-column pitch rule, centering, and the sidecar contract. This section summarizes the rules; the reference is authoritative when in conflict.

An OST renders as a **left-to-right horizontal tree** in Miro. The board is not constrained to a viewport — PMs scroll around during discussion, so the layout expands vertically as needed rather than wrapping or shrinking. Horizontal node shapes (wider than tall) pack the title text on fewer lines and use the canvas more efficiently than a top-down tree.

**Node shape:** rounded-corner rectangles (Miro `shape: round_rectangle`), not sticky notes. Connectors are **curved** (`shape: curved`), not straight or elbowed.

**Node content format (mandatory):** every node carries a bold ref_id line above the title, using inline HTML in the shape's `content` field:

```
<strong>{REF-ID}</strong><br>{title}
```

For example: `<strong>OPP-0001</strong><br>ETA trust — the promise time drifts`. This convention applies to every node type (root, outcome, opportunity, solution, assumption test) and every mode (create, refresh, absorb, promote-from-inbox). Miro's shape `content` field accepts inline HTML; `<strong>` and `<br>` are the only tags needed.

**Board title:** every board carries a bold `text` item — `<strong>{tree name} — Opportunity Solution Tree</strong>`, `font_size: 96` — at the root column (x=0), placed above the topmost node. It is board chrome: recorded in the sidecar as `items.title`, classified only `unchanged` / `missing` by absorb, never treated as a tree node. See `<skill>/reference/create-ost.md` §2a.

**Levels (left → right):**

- **Root** — single project-level node anchoring the tree at column 0. Its `ref_id` is `PRODUCT-{SLUG}`, where `{SLUG}` names the product (uppercase, e.g. `PRODUCT-ACME`); it is the one ref-id that is not numbered, since there is only ever one. Absorb identifies it by `type: root`, not by name. Larger (~360×160), peach fill (`#ffd6cc`) so it reads as a parent layer over the white background. Vertically centered on the leaf-range midpoint. Optional — skip when the tree has only one outcome.
- **Outcomes** — one column to the right of root (~320×140). Each outcome is vertically centered on the span of its child opportunities. Multiple outcomes stack vertically, separated by an outcome gutter so subtrees don't crowd.
- **Opportunities** — one or more nested tiers between outcome and solution (~260×110, blue `#cce5ff` at every tier). Tier 1 (direct child of an outcome) sits at the canonical opportunity column (x=960 with defaults: `outcome.x + outcome_to_opportunity_gap`, where the gap is 480 px). Each additional tier cascades right by `opportunity_pitch` (default 320 px) — depth-2 at x=1280, depth-3 at x=1600. Horizontal position is the only depth cue — color, shape, and size are uniform across tiers. Vertically positioned so each is centered on its own subtree.
- **Solutions** — next column (~220×90). Solutions attach **only to leaf opportunities** (an opportunity is a leaf when no other opportunity names it in its `parent:`). All solutions in a tree align in a single column — the column position is derived from the deepest opportunity branch, not from each solution's own parent depth. Solutions sit at their own leaf-slot y (one solution per slot at the within-group pitch). The parent opportunity is centered on its solutions' y-range.
- **Assumption tests** — rightmost column (~200×80). Aligned vertically with their parent solution.

**Coordinate rule (see `<skill>/reference/create-ost.md`):** the within/between rule applies **at every column** (opportunity, solution, assumption), not just at outcome boundaries:

- **Within-group pitch (same direct parent):** default **140 px** — about 30 px gap between adjacent opportunity nodes. Tight enough to stay compact, loose enough to read.
- **Cross-group pitch (different direct parent):** default **280 px** — exactly **2× the within-group pitch**. This is the cap, not a multiplier: enough to read group boundaries, not so much that the diagram sprawls. Same value at every column boundary, regardless of which level (cross-OPP at the SOL column = cross-OUTCOME at the OPP column).

**Centering and propagation:** each parent is positioned at the y-center of its children. When a parent's children are spread (e.g., a 2-solution opportunity), the parent occupies more vertical space than 140 px and the cross-pitch may be subtree-driven rather than rule-driven at higher columns — that's expected. Solve column-by-column from the rightmost leaves leftward, taking the maximum of (rule-required pitch) and (subtree-spread pitch) at each column.

Default x positions: root=0, outcome=480. Opportunity x is `480 + 480 + 320 × (opportunity_depth - 1)` — depth-1 at 960, depth-2 at 1280, depth-3 at 1600. Solution x is `480 + 480 + 320 × (max_opportunity_depth - 1) + 480`; assumption_test x is `solution.x + 480`. For a single-tier tree (every opportunity at depth 1): solution=1440, assumption_test=1920 (canonical columns preserved). The solution column shifts right as opportunity branches deepen — depth-2 → solution=1760. The board auto-expands vertically. No wrapping, no shrinking. Full algorithm and sidecar schema in `<skill>/reference/create-ost.md`.

**Color convention (fill):** root peach (`#ffd6cc`), outcomes white, opportunities blue (`#cce5ff`), solutions yellow (`#fff3cd`), assumption tests light green (`#d4edda`), rejected/descoped gray. Text color kept default.

**Connectors:** curved, thin, no arrowheads (tree edges are structural, not directional) — native DSL `CONNECTOR` items (`shape=curved start_cap=none end_cap=none stroke_color=#888888`) in the same `layout_create` batch as the nodes. The intent is parent-right → child-left. Leaving snap endpoints off (default `auto`) lets Miro route each edge to the closest side of each shape — which reads correctly in a horizontal tree, because the closest sides are usually right-of-parent and left-of-child. One connector per parent-child edge, no skip-level edges.

## Modes

### 1. Seed mode

Authors the **source MD files** for a tree from scratch — the cold-start that every other mode presumes already exists — and then renders them with create mode. When the PM asks to "build the OST from scratch" or "create the initial opportunity tree," run seed; it ends with the board.

Seed is Torres-canonical: a fresh tree is **outcomes + an initial opportunity set**. Solutions and assumption tests are *not* authored in seed — they arrive later through iteration discovery (`promote-from-inbox`, `assumption-map`). Seeding solutions up front pre-commits to answers before the discovery that should produce them.

Seed follows a **plan → fan-out → render** shape (the OST analogue of `story-management`'s seed). The plan phase is interactive and stays in the main thread, because a workflow cannot ask the PM anything; the rest is the `seed-ost` workflow:

1. **Plan (main thread, interactive).** Settle the tree shape *with the PM*: which outcomes (with metric, target and timeframe), which opportunities under each, how they nest, persona and evidence strength per opportunity. Assign canonical `OUTCOME-{NNNN}` / `OPP-{NNNN}` ref_ids and slugs. This is the judgment; it is not delegated. Confirm the set before fan-out. Answer the three "Open questions for the PM before building" below as part of this phase.
2. **Fan-out and render (the `seed-ost` workflow).** Call it once with every settled node:

   ```
   Workflow({ name: "ee-pm:seed-ost", args: {
     stubs: [ { node_type, ref_id, slug, title, parent, metric, target, timeframe,
                persona, evidence_strength, intent, source_refs }, ... ],
     written: [],      // re-runs only: ref_ids an earlier run already wrote
     board: true,      // false to write the files without rendering
     notes: "{one-line PM intent for the board}"
   } })
   ```

   If the Workflow tool does not know the name, pass `scriptPath: "${CLAUDE_PLUGIN_ROOT}/workflows/seed-ost.js"` in place of `name`. The Workflow tool is required; there is no in-thread fallback. If this session has no Workflow tool, stop and tell the PM that seed needs a Claude Code version with workflows.

   The workflow checks the stubs before it starts anything: required fields per node type, ref_id prefixes that match the type, no ref_id used twice, at least one outcome, and every opportunity's `parent` in this seed with a chain that ends at an outcome (seed is a cold start, so a parent outside the set is an error). A refusal comes back as `error` plus a `problems` list, with nothing written. It derives each `out_path` itself, then runs one `opportunity-writer` per node in parallel (see that agent's invocation contract). For each `ok` receipt, a read-only check reads the file back, and the workflow compares its frontmatter `id` and `parent` with the stub. The node prose never reaches the main thread.

   **The board is built only for a whole tree:** every node written and checked, none flagged for a split. Then the workflow runs `board-builder` in create mode. Seed itself writes no sidecar — the sidecar is born when create renders the board.
3. **Handle the result (main thread).** The workflow returns `ok`, `split`, `unresolved` and `failed` lists (as `story-management` Mode 4 describes) plus `board`: `built: true` with the board URL, or `built: false` with the reason. `board.status: auth-required` means the Miro MCP needs its one-time interactive authorization (see `agents/board-builder.md`). Re-plan `split`, `unresolved` and `failed` stubs with the PM, then call the workflow again with only the stubs that need another run, plus `written`: the ref_ids already on disk from earlier runs, which count as parents and are not written again. The run that completes the tree builds the board. A re-planned node whose slug changed leaves its old file behind; delete it before the re-run.

### 2. Create mode

Read all outcome / opportunity / solution / test files — **they must already exist** (if starting from scratch, run seed mode first to author them). Build topology in memory. Create the Miro board; add outcomes, then opportunities with connectors, then solutions, then tests. Save the sidecar `miro-metadata.json` and emit the board URL in chat.

**Follow `<skill>/reference/create-ost.md` for the full layout algorithm** — orientation, columns, node content format (mandatory bold ref_id), the per-column within/cross pitch rule, centering and propagation, sidecar contract. Every render must conform; the rules in that file are non-negotiable defaults.

### 3. Refresh mode

Diff repo against sidecar. Add new nodes, update moved/edited ones, gray-out removed ones. Do NOT delete from Miro without approval.

When recomputing positions for any new or moved node, re-run the full layout algorithm in `<skill>/reference/create-ost.md` — same per-column pitch rule, same centering, same content format. Don't patch positions ad-hoc; the rule must hold globally after every refresh.

### 4. Absorb mode (two-pass: structural diff, then semantic interpretation)

**Structural diff pass** — read board; classify nodes against sidecar; detect:

- **Re-parenting** — a solution moved under a different opportunity. Signature OST move during discovery.
- **New branches** — orphan stickies that look like new opportunities or solutions.
- **Color changes** — may indicate status shifts.
- **New connectors** — dependency or alternative-framing signals.

**Semantic interpretation pass:**

- **Re-parented solution** → propose updating `parent:`; ask whether the old opportunity should list this solution as "Alternative framing considered."
- **Orphan opportunity-shaped sticky** → propose new opportunity file with draft content; ask for persona and evidence strength.
- **Connector between two opportunities** → ask if the human is merging them or marking a relationship.

See `<skill>/reference/interpret-changes.md` (to be written).

### 5. Analyze mode

Powers the iteration-entry **selection moment**. Reads:

- all outcomes and opportunities
- evidence strength and freshness per opportunity
- persona coverage across opportunities
- any notes in `inbox/` that haven't been promoted yet
- recent iteration synthesis files (`product/iterations/*/synthesis.md`) for signal about which areas have fresh evidence

Returns **2–3 ranked candidate opportunities** for "what to pursue next." For each candidate, surface:

- **Why this one:** evidence strength, freshness, persona coverage, outcome fit
- **Estimated risk/effort:** high-level, derived from candidate-solution count and assumption-test status
- **Adjacent opportunities:** other opportunities it might cluster with

The PM decides. The skill's output is advisory — it does not commit a choice or open an iteration.

Output format: a markdown summary shown in chat, plus optionally written to `product/opportunity-solution-tree/analyze-{YYYY-MM-DD}.md` when the PM asks for a durable record.

### 6. Promote-from-inbox mode

Reads `product/opportunity-solution-tree/inbox/*-candidates.md` and walks the PM through each candidate interactively. For each candidate, offer three resolutions; default is **new opportunity**:

**(a) New opportunity** — the candidate becomes its own node in the tree:

- Propose filename (`opportunity-{NNNN}-{slug}.md`), parent outcome, persona, evidence strength
- Confirm or edit with the PM
- Write the opportunity file
- Mark the candidate as promoted in the inbox file (strikethrough + date)

**(b) Enrichment to an existing opportunity** — the candidate is evidence for an opportunity the tree already carries, not a new node. The PM picks the existing OPP-NNNN. Then:

- Append the candidate's evidence bullets to that opportunity's MD file under an `## Evidence` section (create the section if absent). Each appended bullet is prefixed with the iteration slug for provenance (e.g., `- [YYYY-MM-DD-{iteration-slug}] E02: "$10 off..."`).
- Append a line to that opportunity's `## Iterations that enriched this` section (create if absent) recording the iteration slug and date.
- Mark the candidate in the inbox file as `~~enrichment~~ → OPP-NNNN ({YYYY-MM-DD})` — visually distinct from `~~promoted~~` so the inbox is auditable.
- **No Miro mutation.** The OST board is unchanged; the tree's structure didn't grow, only an existing node's evidence did.

**(c) Reject or defer** — the candidate doesn't belong in the tree (yet). Mark in the inbox as `~~deferred~~ ({YYYY-MM-DD}): {reason}`. The candidate stays in the inbox file as historical context; no other side effects.

Once all candidates are handled, offer to run `refresh` mode to push any **new** opportunities (resolution (a)) to the Miro board. Skip the refresh if no resolution (a) was chosen — enrichments and deferrals don't change the board.

## Open questions for the PM before building

Before creating the OST Miro artifact for the first time:

1. How many outcomes to render? (Torres recommends one tree per outcome; this skill renders all outcomes side-by-side on one board so the PM can traverse the whole product's thinking in one place.)
2. Include assumption tests in the first render, or add later?
3. Include greyed-out rejected/descoped nodes, or hide them?

## Related skills

- `story-map` — shares the sidecar pattern and the two-pass absorb approach (structural diff + semantic interpretation).
- `discovery-synthesis` — writes to `inbox/` as part of its secondary output contract; `promote-from-inbox` mode absorbs that into the canonical tree.
- `iteration-setup` — accepts `--opportunity <slug>` so an iteration opens bound to an OST opportunity.
