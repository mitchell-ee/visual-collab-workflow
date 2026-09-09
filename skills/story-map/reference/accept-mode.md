# Accept-mode runbook — applying an absorb diff to repo + board

This is the canonical spec for `story-map` **accept mode**.
Propose-only (`read-board-state.md` Step 6 + `interpret-changes.md`)
reads the board and emits a diff of structural-only proposals, semantic
proposals, warnings, and informational notices. Accept mode walks any
flags with the PM, writes the resolved diff into repo files and the
sidecar, then runs a closing **board label-normalization pass** that
writes the canonical identity label (`STORY-NNNN` token + persona emoji)
onto any sticky whose board content doesn't already carry it.

The label pass is **content-only**: it never moves, recolors, or
resizes a sticky. A workshop arranges the board for human collaboration
— that arrangement is left exactly as the PM left it. Accept only makes
sure each sticky *displays* the identity the sidecar now assigns it
(critically, a brand-new story's freshly minted `STORY-NNNN`).

Accept always runs inside the same invocation as propose-only. There is
no standalone accept-from-prior-diff entrypoint; the diff lives in
conversation context (and optionally `actual-diff.md` for audit), not as
a load-bearing artifact.

For the detection rules and diff format, see `read-board-state.md`
(structural pass) and `interpret-changes.md` (semantic pass). For Miro
layout, see `create-story-map.md`. This file covers only the
propose→accept transition.

---

## 1. Procedural shape

One skill invocation, three phases:

```
read board → propose-only diff → flag-walk loop → PM "accept" → repo + sidecar writes → board label normalization
                                       ↑                              ↑                          ↑
                                 no mutations              file writes here          identity labels written
```

- **Phase 1 — propose-only.** Read the board via `layout_read`, compute
  the structural diff (`read-board-state.md`) and semantic proposals
  (`interpret-changes.md`), write `actual-diff.md`. No mutations of any
  kind.
- **Phase 2 — flag-walk loop.** For each flagged proposal, ask the PM
  the resolution prompt for its type (§5), record the answer. Story-mapping's flags
  are **value-supply** prompts (confirm a defaulted Priority, supply a
  Labels value) — not board-fix prompts. No board or repo write happens
  in the loop. Loop until the flag set is empty or the PM defers a flag
  with "leave it for now."
- **Phase 3 — write.** Once flags are clear (or explicitly deferred),
  confirm with the PM ("apply the rest of the diff to repo files?"),
  then write MD files and update the sidecar (§3.1–3.5), and finally run
  the board label-normalization pass (§3.6). The **only** board writes
  accept ever makes are in §3.6, and they are content-only — never
  position, fill, or size. The sidecar is finalized (§3.5) **before**
  the label pass runs, because the sidecar is the source of truth for
  the identity labels the pass writes.

The PM may abort between any phase. Phase 1 produced no side effects;
phase 3's writes are not transactional across stories (see §4).

**Key contrast with `opportunity-tree` accept mode.** Story maps carry
**no connectors** — release horizons are rectangles, parenthood is
positional. So accept mode has no connector reads, no connector writes,
and no detachment/reattachment handling. The flag-walk loop is also
lighter: there is no stale-prefix board-fix step, because a story map's
delivery items are stickies whose identity is the `STORY-NNNN` token in
their content, assigned by accept itself — not a prefix a human
copy-pastes.

## 2. Phase 2 — flag-walk loop

Walk flags in the order they appear in `actual-diff.md`. For each:

1. Surface the flag's one-line reason to the PM with the relevant prompt
   from §5's per-type rules.
2. Record the PM's answer in memory (and in `actual-diff.md` for audit).
   No board or repo write happens here.
3. Mark the flag resolved. Move to the next.

If the PM says "leave it for now" for a flag, record it as **deferred**
in the diff. A deferred flag does not block phase 3 — the relevant
proposal simply isn't applied this round, and the same flag resurfaces
on the next absorb. For a deferred NEW_STORY Priority flag, the safe
default still applies (the proposal carries **P1** per
`read-board-state.md` Step 6); "leave it for now" means the PM accepts
that default rather than that the story is skipped.

**No phase-3 writes happen during the loop.** The loop only collects PM
answers.

## 3. Phase 3 — repo and sidecar writes

After the loop, confirm with the PM, then walk the diff sections.
Ordering within phase 3 is **structural-only proposals → semantic
proposals → informational notices → sidecar finalize → board label
normalization**. A story that
appears in more than one section (e.g. a `moved_and_changed` sticky with
a Priority proposal, a Type proposal, and a CONTENT_UPDATE) is touched
once per field on the same file — order within that file doesn't affect
correctness because the fields are disjoint header lines.
Sidecar finalize runs once at the end; only the on-disk sidecar write is
atomic.

A story file lives at
`product/iterations/{iteration-slug}/stories/story-{NNNN}-{slug}.md`. The
sidecar lives at
`product/iterations/{iteration-slug}/story-maps/miro-metadata.json`.
Activity files live at
`product/iterations/{iteration-slug}/story-maps/activities/activity-{NNNN}-{slug}.md`;
the persona legend is derived from
`product/personas/*.md` (the iteration README holds no map
structure).

### 3.1 Structural-only proposals — priority and type frontmatter edits

These come from `read-board-state.md` Step 6 — a swim-lane move maps to
`priority`, a recolor maps to `type`. Both are deterministic; neither
needs the semantic pass; neither touches the board (the PM already moved
or recolored the sticky — the board is already canonical).

**`PROPOSED PRIORITY UPDATE` — `{story_id}: Priority {old} → {new}`:**
- Read the story file. Replace the `priority: {old}` frontmatter value
  with `priority: {new}`. Edit the frontmatter only — a pre-0.8.0 story
  carrying a `**Priority**:` prose line is unmigrated: stop and tell the
  PM to run `/ee-pm:setup`, rather than editing the prose copy.
- Update the sidecar story entry's `swim_lane` to the new lane and
  `priority` to `{new}`.
- A NOW landing whose new priority is ambiguous (moved in from NEXT or
  LATER) arrives here already flagged and resolved — the value written
  is whatever the PM confirmed in the §2 loop (default **P1**).

**`PROPOSED TYPE UPDATE` — `{story_id}: fill {old} → {new}`:**
- Read the story file. Add or replace the `type: {type}` frontmatter
  value, where `{type}` is the deterministic mapping of the new fill
  color (`read-board-state.md` Step 6 color table). Insert it after
  `priority:` if no `type:` key exists.
- Update the sidecar story entry's `fill_color` to the new color.

### 3.2 Semantic proposals — content updates and new stories

**`CONTENT_UPDATE` — `{story_id}: title "..." → "..."` (Task D):**
- Update the sidecar story entry's `sticky_short_title` to the new
  parsed short title. (The short title is the content key for the
  structural pass — it is not reverse-derivable from the file, so the
  sidecar must carry it; see `read-board-state.md` Step 1.) **This is
  the only write CONTENT_UPDATE makes.**
- **The story file is not touched.** The board sticky carries the
  *short* title; the story file's `# Story: {title}` H1 is the *full*
  title (e.g. sticky "Handoff PIN displays at arrival" vs file H1
  "Handoff PIN displays on courier app at arrival"). The two are
  distinct fields — the full H1 is **not** mechanically derivable from
  an abbreviated board edit, and absorb must never silently overwrite a
  PM-authored full H1 with a board short string. CONTENT_UPDATE accept
  updates the sidecar only.
- The §3.6 pass writes the new short title onto the board sticky in its
  canonical two-`<p>` form.

> Deferred: a `STORY FILE REVIEW` flag that, when the
> board short title changes, asks the PM whether the story file H1 /
> body needs a corresponding edit — and applies the PM-supplied full
> title. Accept performs only the mechanical sidecar write.

**`NEW_STORY` — Task A, one per accepted `orphan_sticky`:**
- **Re-derive the Story ID at write time.** Scan the live sidecar for
  the highest existing `STORY-NNNN`, increment. Do not trust the
  `Suggested ID` from the diff text — it was advisory. Apply in stable
  order (sorted by the orphan's Miro item id if multiple new stories).
- Slugify the draft title into a filename: lowercase, hyphenated,
  ASCII-only, truncate to ~40 chars at a word boundary.
- Write `story-{NNNN}-{slug}.md` from `${CLAUDE_PLUGIN_ROOT}/skills/story-map/templates/story.md`. Fill in the frontmatter:
  - `id: STORY-{NNNN}` — the full ref-id, not a bare number.
  - `title: {draft title}`
  - `iteration: {iteration-slug}`
  - `priority: {value}` — the value the PM confirmed in the §2 loop
    (default **P1** for a NOW landing, per `read-board-state.md`
    Step 6).
  - `type: {type}` — the deterministic mapping of the orphan's fill
    color. **Omit the key entirely when the mapping is `feature`** (the
    default); write it only for a non-`feature` type.
  - `personas: [{persona-slug}]` — resolved from the emoji prefix by
    reverse-mapping `emoji → slug` over `product/personas/*.md`. If two
    persona files share an `emoji`, the prefix is ambiguous: ask the PM
    which persona rather than guessing.
  - `status: Draft`
  - `assignee:` — **omit.** Who can do the work is a PM judgment, not
    something a sticky's position encodes; leave it for the PM.
  - `size:` — **omit**, for the same reason.
  - `labels: []` — area labels are theme-based and not mechanically
    derivable; leave them for the PM.
  - The `# {draft title}` H1 in the body.
  - Acceptance criteria and body left as TODO placeholders for the PM.
- **Assign the canonical content** for the board sticky: the two-`<p>`
  form `<p>{emoji} STORY-{NNNN}</p><p>{short title}</p>`. The orphan was
  created by the PM with no `STORY-` id; this is where accept mints its
  identity. The actual board write happens in the §3.6 label-normalization
  pass — §3.2 only records the canonical content the pass will write.
  The pass writes content only; the orphan stays at the position, fill,
  and size the PM gave it. Track this sticky's Miro id in an in-memory
  self-edit set so a post-write re-read doesn't re-flag it as a content
  change.
- Add a sidecar `stories[]` entry: `{id, story_id, activity, swim_lane,
  x, y, fill_color, personas, priority, sticky_short_title}` where `x` /
  `y` come from the **phase-1 board read** (accept makes no positional
  moves).
- Append a row to `stories/stories-index.md` for the new story.

### 3.3 Warnings — the no-cascade guarantee

A `missing` change record (a story in the sidecar with no sticky on the
board) produces a **warning only**. Accept mode does **not**:
- delete or archive the story file,
- drop the sidecar entry,
- mutate the board.

This is the no-cascade guarantee from `read-board-state.md` Step 4 state
12 and `SKILL.md` ("absorb mode NEVER deletes repo files without
explicit approval. A sticky removed from the board is a warning, not a
cascade"). The missing story stays in the repo and the sidecar; the same
warning resurfaces on the next absorb. A PM who genuinely wants the
story removed does that through a separate, explicit deletion — never as
an absorb side effect. This holds in accept mode exactly as in
propose-only mode.

> Deferred: a `## Removed` diff section that, on explicit
> PM approval, grays out the sticky and prepends "(Removed)" per
> `SKILL.md` refresh-mode rules. Even then it never deletes the file.
> `missing` is inert in accept mode.

### 3.4 New assumption — write the canonical file

A `NEW ASSUMPTION` proposal (a `light_green` rounded rectangle with no
sidecar record) is a normal accept/edit/reject proposal — see
`interpret-changes.md` Task F for how it is composed and how the parent
solution is resolved.

On accept:

1. **Allocate the id** by running
   `${CLAUDE_PLUGIN_ROOT}/skills/assumption-map/scripts/find-highest-assumption.sh`
   **at write time**, not from the number shown in the proposal. Both this
   skill and `assumption-map` mint `ASSUMPTION-{NNNN}`, so an id captured
   when the proposal was drafted may already be taken.
2. **Write** `product/assumptions/assumption-{NNNN}-{slug}.md` in the
   format `assumption-map` SKILL.md defines — frontmatter with `id`,
   `title`, `solution`, `type`, `importance`, `evidence`, `result:
   Pending`, plus `relates_to` naming the story or activity the sticky
   sits against. `Hypothesis`, `Method` and `Success criterion` are
   written as empty sections; `assumption-map` scaffolds the latter two
   when the assumption reaches the "test first" quadrant.
3. **Record** the sticky in the sidecar under `items.assumptions` with
   its `assumption_ref`, `relates_to` and `nearest_story`.

**This is the one write outside `product/iterations/{iteration-slug}/`.**
It is deliberate and PM-approved: the assumption is a shared object, and
the canonical store is the only place the assumption map can see it. It
**creates** a file and never edits an existing one — an assumption whose
content changed on the board is Task G, a separate proposal against the
existing file.

On reject, record the Miro id in the sidecar as seen-and-declined so the
next absorb does not re-surface it. No file is written.

### 3.5 Sidecar finalization

- `last_synced_at`: set to **`now()` at end of phase 3**, after all repo
  writes succeed, as a UTC `Z`-form timestamp. Future absorb runs diff
  the board against this timestamp's sidecar state.
- Write the sidecar back to
  `product/iterations/{iteration-slug}/story-maps/miro-metadata.json`
  atomically: write to a sibling `.tmp` file, then `rename`. This single
  write is the only atomic boundary in phase 3.

### 3.6 Board label-normalization pass

After the sidecar is finalized (§3.5), accept mode runs a closing pass
that writes the canonical **identity label** onto any sticky whose board
content doesn't already carry it. This is the **only** place accept
writes to the board, and it is **content-only**.

**Why the pass exists.** When the PM creates an orphan sticky, it has no
`STORY-NNNN` token — accept mints the id in §3.2, and the board sticky
must then *display* that id so the next absorb run can identify the
story by its content key. The pass is what puts the minted label on the
board.

**What the pass writes**, driven by the just-finalized sidecar — for
every `stories[]` entry, compare the board sticky's content to the
canonical two-`<p>` form `<p>{emoji} STORY-NNNN</p><p>{short title}</p>`
(emoji from the persona, `STORY-NNNN` and short title from the sidecar
entry). If they differ, write the canonical content. If they already
match, write nothing. In practice the only sticky that needs a write
each run is the §3.2 new story — every other sticky already carries its
canonical label.

**What the pass must not do — it never moves, recolors, or resizes
anything.** A workshop arranges the board for human collaboration: a
sticky parked off-grid, a deliberate cluster, extra whitespace — those
are signal, not drift, and accept leaves them untouched. Position, fill,
and size are the PM's; absorb has already read their *meaning* into the
sidecar (lane → Priority, color → Type) and that is the whole of what
accept does with them. The pass also never touches an item with no
sidecar entry (a `missing` story, an un-accepted orphan or assumption).

The pass is **idempotent** — on an already-labelled board it writes
nothing. An accept with zero accepted proposals runs the pass and is a
no-op.

**Failure is self-healing.** The pass is not transactional, but the only
write it makes is the new-story content write — if it fails, the new
story file and sidecar entry are already on disk but the board sticky
still lacks its `STORY-NNNN` token. Surface to the PM ("repo and sidecar
updated; board label write failed — re-run accept to finish"). The next
absorb re-detects the still-unlabelled sticky as a `candidate_story` /
`orphan_sticky`, the same `STORY-NNNN` is re-derived (it is the highest
on disk), and the pass retries. No repo damage, converges on re-run.

## 3a. Underspecified-state rule — ask, don't invent

If the skill encounters a state during phase 1, 2, or 3 that **no rule
in this file, `read-board-state.md`, or `interpret-changes.md` covers**,
the skill must stop and ask the PM how to proceed. Examples:

- A story MD file exists on disk for a `STORY-NNNN` that has no sidecar
  entry (drift between repo and sidecar).
- Two sidecar story entries share a `miro_id` or a `story_id` (data
  corruption — `SKILL.md` error handling: "refuse to sync").
- An orphan sticky's emoji prefix matches no persona file's `emoji` in
  `product/personas/*.md` — or matches more than one.
- A `recolored` sticky's fill color is not in the `create-story-map.md`
  type-color table.

The skill **never** silently picks a default in these cases. The cost of
a wrong silent choice (overwriting prior work; assigning a `STORY-NNNN`
already in use on disk) is high enough that interrupting the PM is
always cheaper. Frame the prompt as a flag the PM sees alongside any
other flagged ambiguities.

Distinction from §5's documented flags: documented flags are *predictable*
ambiguities the spec already anticipated (the NOW-priority flag). This
rule covers *unanticipated* states — bugs, drift, or scenarios the spec
hasn't yet handled. Unanticipated flags should be recorded post-test as
either new documented flags or new rules.

## 4. Error handling and abort semantics

**Mid-loop PM abort (phase 2):** no board or repo writes occurred —
phase 2 only collects answers. Surface to PM: "No changes applied.
Re-running absorb produces a fresh diff." Fully self-healing.

**Mid-phase-3 abort or process failure:** writes are not transactional
across stories. Some MD files may be written, some not; the sidecar is
only written at the very end (§3.5 atomic rename). On abort:
- Sidecar still reflects pre-run state (it wasn't written yet) — safe.
- MD files may have partial updates.
- Next absorb re-detects the actual board state vs the still-old sidecar
  and surfaces the remaining work. Stories that did get processed will
  be in sync with the board; the unwritten ones reappear in the next
  diff.

**MD file already exists at new-story write path** (slug collision):
append `-2`, `-3`, etc. to the slug until unique. The `STORY-NNNN` id is
the citation key; the filename is incidental.

**Board label-normalization pass fails during phase 3** (`layout_update`
/ REST PATCH error): the repo files and sidecar are already written and
finalized — only the new story's `STORY-NNNN` label didn't make it onto
the board sticky. Surface to PM: "Repo and sidecar updated; board label
write failed — re-run accept to finish." Self-healing: the next absorb
re-detects the unlabelled sticky as an orphan, the same `STORY-NNNN` is
re-derived (it is now the highest on disk), and the pass retries. Do
**not** roll back the sidecar — its state is correct and is what the
re-run converges against.

**Sidecar write fails** (disk error, race): MD files from phase 3 are
already on disk. Surface clearly: "Repo updated, sidecar write failed.
Re-run accept after resolving {error}." The next absorb run diffs the
board against the *old* sidecar — phase 3's MD writes appear briefly out
of sync (e.g. a new story file with a `STORY-NNNN` the sidecar doesn't
know), but the next absorb treats the corresponding sticky as a
candidate, proposes the same id (or next available), and converges.

## 5. Supported diff entry types

Accept mode writes each diff entry type differently. These are the
supported types and the write each one performs:

1. **CONTENT_UPDATE (no flag)** — Task D. Update the sidecar
   `sticky_short_title` only; the story file is not touched (§3.2). The
   §3.6 pass is a no-op here — the PM already typed the new short title
   on the board and the sticky still carries its `STORY-NNNN` label, so
   the board content is already canonical.
2. **Structural Priority update (no flag)** — a swim-lane move into NEXT
   or LATER, where the reverse mapping is unambiguous. Update the
   `priority:` frontmatter + sidecar `swim_lane` / `priority`.
3. **Structural type update (no flag)** — a recolor. Update / insert the
   `type:` frontmatter + sidecar `fill_color`.
4. **NEW_STORY (Priority flag)** — Task A. Flag-walk the NOW-ambiguity
   Priority (PM confirms P1 or raises to P0), re-derive the
   `STORY-NNNN`, write the story file, rewrite the board sticky to
   canonical form, add the sidecar entry, append to `stories-index.md`.
5. **Missing item (warning, no write)** — confirm the no-cascade
   guarantee holds in accept mode: a `missing` story produces a warning
   and zero repo / sidecar / board writes.

Not yet supported — each needs a richer prompt or a multi-file
write:
- **RESCOPE** (Task B, cross-column move) — needs the PM-supplied Labels
  value and a `## Sync History` note; the Labels rewrite is not
  mechanically computable (`interpret-changes.md` Task B).
- **BACKBONE_EXTENSION** (Task C, cluster) — writes multiple story
  files *and* a new `story-maps/activities/activity-{NNNN}-{slug}.md`
  *and* a sidecar `activity_header` entry (with its `activity_ref`) in
  one accept.
- **`moved_and_changed` compound accept** — applying a Priority, a Type,
  and a CONTENT_UPDATE proposal to one story file in a single accept.
- **`NEW ASSUMPTION`** (Task F) — writes
  `product/assumptions/assumption-{NNNN}-{slug}.md` *and* an
  `items.assumptions` sidecar entry in one accept (§3.4). The only
  supported type that writes outside the iteration directory.
- **`ASSUMPTION_UPDATED`** (Task G) — rewrites `relates_to:` or `title:`
  on an existing assumption file after the PM moved or edited its sticky.
- **`## Removed` gray-out** — the explicit-approval deprecation path
  (§3.3 deferred note).

**Board-write invariant.** Across every supported type, the §3.6
label-normalization pass is the *only* board write accept makes, and it is
content-only. After an accept:

- Sticky positions, fills, and sizes are **byte-identical to the PM's
  edit** — accept moved nothing.
- Only a sticky lacking its canonical label is rewritten, to
  `<p>{emoji} STORY-NNNN</p><p>{short title}</p>`. In practice that is
  the new-story case; a sticky that already carries a canonical label
  takes **zero** board writes.

A post-accept `layout_read` that shows any position, fill, or size change
means accept overstepped — the arrangement is the PM's, and accept
preserves it.
