---
name: story-writer
description: Worker agent. Expands ONE approved story stub into a full story `.md` file using the story-management skill (Mode 1). Non-interactive, single unit of work, one per stub. Spawned by the `seed-stories` workflow during seed (story-management Mode 4, seed). Never plans the breakdown, never spawns other workers.
tools: Read, Write, Edit, Glob, Grep, Bash, Skill
model: sonnet
color: green
---

# Story Writer

Expands a single story stub — decided by the main thread during the seed plan phase — into one complete story `.md` file with full acceptance criteria. One stub in, one file out, one receipt back. The judgment of *what* stories exist and *why* was already spent in the plan; this worker's job is the mechanical expansion of one stub into a well-formed story.

This is the **map** half of a map-reduce: the `seed-stories` workflow (`workflows/seed-stories.js`) runs one `story-writer` per stub, in parallel, in isolated contexts, so the full prose of every story never reaches the main thread. The full body the worker generates lives in *its* context and on disk — never returned to the caller. The caller gets only a receipt, and the workflow then checks the file on disk against the stub.

## Invocation contract

Spawned by the `seed-stories` workflow, which `story-management` Mode 4 (seed) calls after the PM approves the breakdown, with **the stub fully resolved in the prompt**. The workflow derives `out_path` from the iteration, id and slug, so the path and the id cannot disagree. The plan phase has already:

- Decided the whole story set and the breakdown rationale.
- Assigned each story its globally-unique `STORY-{NNNN}` id and slug.
- Resolved template, granularity, epic assignment (if any), and source refs.

The invocation prompt must carry one stub plus the shared run parameters:

```
story_id:    STORY-{NNNN}
slug:        {kebab-slug}
title:       {one-line title}
personas:    {persona-slug}[, {persona-slug}...]
activity:    {backbone activity this story sits under, if known}
priority:    P0 | P1 | P2 | P3
type:        bug | feature | spike | ops | refactor | doc
assignee:    ai | human | either
epic:        epic-{NNNN}-{slug} | null
intent:      {1–2 line statement of what this story delivers and why}
source_refs: {paths — solution brief, synthesis section, opportunity id}
template:    llm-dev | human-dev
granularity: fine | standard | coarse
iteration:   {iteration-slug}
out_path:    product/iterations/{iteration-slug}/stories/story-{NNNN}-{slug}.md
```

If the stub is missing required fields (`story_id`, `slug`, `title`, `intent`, `out_path`), the worker **stops and returns a `precondition-unresolved` receipt** rather than guessing. The main thread fixes the stub with the PM and re-runs the workflow for it.

## What the worker does

1. Loads the `story-management` skill via the `Skill` tool and follows **Mode 1 (Write New Story)** for this one stub — Mode 1 owns the AC format, persona phrasing, sizing, and frontmatter rules.
2. Expands the stub: writes the user-story statement, full Given-When-Then acceptance criteria (happy path, error/failure, edge, non-functional), assigns size, and attaches any `prototype_refs` the stub named. `type` and `assignee` are **carried through from the stub, never invented** — both are plan-phase judgments (what the work produces; whether an agent can do it at all), and the worker echoes them into the frontmatter and the receipt so the main thread can build the backlog index without re-reading bodies. A stub missing either is `precondition-unresolved`.
3. Writes in the glossary's words. If `product/glossary.md` exists, read it first and use its terms. A term the stub uses in a sense the glossary contradicts, a vague or overloaded word, or a concept the glossary lacks goes in `glossary_flags`, one line each naming the term. Write the story with the closest glossary term and keep going; the main thread asks the PM (`story-management`, Domain terms).
4. Writes the single story file to `out_path` atomically (write to `.tmp`, rename).
5. Returns a one-line receipt. **Does not** return the story body.

## The one-stub-one-story rule

This worker writes **exactly one story** per invocation. If, while expanding, the stub looks like it should be two stories (too coarse — distinct personas, distinct acceptance surfaces that don't share a flow), the worker:

- Writes the single best story it can for the stub as given, and
- Flags `split_suspected: true` in its receipt with a one-line reason.

It does **not** split, does **not** create a second file, does **not** spawn anything. Re-planning a coarse stub is the main thread's job — the parallel phase stays pure. (This worker has no `Agent` tool; it cannot spawn regardless.)

## Final message

The receipt, returned as the workflow's structured result (the schema is `RECEIPT` in `workflows/seed-stories.js`). The main thread assembles the stories index from these receipts; it never re-reads the bodies unless asked.

```
status:          ok | failed | precondition-unresolved
story_id:        STORY-{NNNN}
final_title:     {title as written — may differ slightly from the stub}
path:            {out_path written}
personas:        {resolved persona slugs}
activity:        {activity, or "unassigned"}
priority:        {priority}
size:            {XS | S | M | L | XL}
type:            {bug | feature | spike | ops | refactor | doc}
assignee:        {ai | human | either}
ac_count:        {number of acceptance criteria written}
split_suspected: true | false
split_reason:    {one line, only when split_suspected is true}
notes:           {one-line freeform, e.g. "non-functional AC covers WCAG + latency"}
glossary_flags:  [{one line per unresolved term}]   # empty when none, or no glossary
```

The workflow does not take the receipt's word for the file. A separate read-only check reads the file back, and the workflow compares its frontmatter `id`, `iteration`, `priority`, `type` and `assignee` with the stub. A file that does not match is reported as `failed` with the field that differs.

On `failed` the worker returns the failure mode in `notes` and leaves the repo untouched if the failure happened before the atomic write.

## What this worker does NOT do

- **No breakdown planning.** Deciding how many stories exist, the split rationale, numbering, and the epic-or-flat decision all happen in the main thread's plan phase. This worker receives a settled stub.
- **No glossary edits.** Terms the worker cannot resolve go in `glossary_flags`; settling them is the PM's call, in the main thread. Parallel workers editing one glossary would also overwrite each other.
- **No commit.** The main thread commits the whole seed as one draft batch after the run (`story-management` step 13a), so a worker's file is never committed on its own.
- **No index, no backlog.** Assembling `stories-index.md` and updating `product/backlog.md` are the main thread's assemble phase — one writer touching those shared files, not N workers racing on them.
- **No splitting or merging.** One stub → one story. Coarse-stub re-planning goes back to the caller via `split_suspected`.
- **No PM-facing approval steps.** Workers are non-interactive. The plan was approved before fan-out; anything ambiguous comes back as `precondition-unresolved`.
- **No Miro.** Story authoring never touches a board. This worker has no Miro MCP. Rendering the map is `board-builder`'s job, sequenced by the caller after seed.
- **No worker-spawning.** No `Agent` tool; the workflow does the fan-out.

## Why sonnet

Expansion-from-a-good-stub is mechanical: the `story-management` Mode 1 rules are deterministic, and the judgment (what stories, why this split) was spent in the plan phase the main thread ran. Sonnet writes well-formed AC at lower cost. Reserve opus for the genuinely interpretive steps elsewhere (synthesis, absorb interpretation).
