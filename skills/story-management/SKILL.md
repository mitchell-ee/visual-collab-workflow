---
name: story-management
description: Author and maintain user stories — write a single new story, refine an existing one, enhance acceptance criteria, or batch-create/align a whole story set from sources (solution brief + synthesis early, or a converged story map + prototypes late). Use when asked to "write a story", "create a story", "refine story", "improve AC", "add acceptance criteria", "create stories from the brief/synthesis", "extract stories", or "finalize/align stories to the map".
---

# Story Management

Create, refine, and enhance user stories with comprehensive acceptance criteria — one at a time or as a batch aligned to whatever sources the iteration provides.

## When to Use

- User asks to write or create a new story
- User wants to refine or improve an existing story
- User asks to enhance or add acceptance criteria
- User asks to create/extract/align a batch of stories from a solution brief, synthesis, a converged story map, or prototypes
- User mentions "story", "user story", "AC", or "acceptance criteria"

## Modes

**Questions to the PM follow `${CLAUDE_PLUGIN_ROOT}/reference/asking-the-pm.md`** in every mode:
look up what the repo answers, ask the rest in numbered rounds with a recommendation on each, and
write only after the PM confirms a summary. Mode 4's breakdown approval (step 8b) is a gate, not
an interview, and stays a single approve / edit / reject.

### Mode 1: Write New Story

Create a new user story from scratch or from a feature description.

**Workflow:**

1. **Determine Story Number**
   Run: `./scripts/find-highest-story.sh`
   New story = highest + 1 (see [reference/story-numbering.md](reference/story-numbering.md))

Steps 2–4 are one interview. Look up first: the most recent iteration in `product/iterations/`,
its README and chosen solution, the personas, any epics and prototypes, and `product/glossary.md`.
Then ask what is left in numbered rounds, recommending an answer from what you found. Term
questions (see Domain terms below) go in round 1.

2. **Identify Iteration**
   - Recommend the most recent iteration in `product/iterations/`

3. **Select Template**
   - **LLM Developer**: Streamlined, high-level AC
   - **Human Developer**: Detailed, explicit requirements
   - Recommend whichever the iteration's existing stories use

4. **Gather Story Details**
   - Who is the user? (Use general personas from `product/personas/*.md`)
   - What do they want to do?
   - Why? (business value, user benefit)
   - Which iteration and chosen solution does it trace to?
   - Does the iteration have an epic layer? If so, which epic does this story belong to?
   - Any prototype artifacts in `product/iterations/{slug}/prototypes/` this story should reference?

5. **Write Story**
   Use the selected template from `${CLAUDE_PLUGIN_ROOT}/skills/story-management/templates/`
   (ships with the plugin, not in the user's project)
   - Follow "As a [persona], I want [action], so that [benefit]"
   - Include context and source (traceability to synthesis + story-map activity)
   - Populate optional frontmatter when applicable:
     - `epic:` (string slug, e.g., `epic-0002-courier-handoff`) — only when the iteration has an epic layer (>8 stories)
     - `prototype_refs:` (array of paths or URLs) — point to mockups in `prototypes/` that visualize this story
   - Add design references inline in AC when helpful: "See `prototypes/{filename}.png`."

6. **Generate Acceptance Criteria**
   Use Given-When-Then format (see [reference/acceptance-criteria-format.md](reference/acceptance-criteria-format.md)):
   - Happy path scenarios
   - Error/failure scenarios
   - Edge cases
   - Non-functional requirements (performance, accessibility, security)

7. **Assign Priority**
   Use [reference/priority-scale.md](reference/priority-scale.md):
   - P0, P1, P2, or P3

8. **Save Story**
   Save to: `product/iterations/{iteration}/stories/story-{number}-{slug}.md`

9. **Update Backlog**
   Add story to `product/backlog.md`

10. **Commit the draft, then hand it to the PM**
    Commit the story file and the backlog change as `docs(story): draft STORY-{NNNN}` (see
    Committing the draft), before the PM reads or edits it.

### Mode 2: Refine Existing Story

Improve an existing story's clarity, scope, or structure.

**Workflow:**

1. **Locate Story**
   - User provides story ID or path
   - Or search: `product/iterations/*/stories/story-*.md`

2. **Read Current Story**
   Understand the current state

3. **Identify Issues**
   - Unclear user benefit?
   - Vague acceptance criteria?
   - Missing scenarios?
   - Scope too large (should split)?

4. **Propose Changes**
   Present the improvements as a numbered round before making changes: one question per change,
   each recommending the new wording, so the PM can accept or reject each by number

5. **Apply Refinements**
   - Clarify language
   - Improve acceptance criteria specificity
   - Add missing scenarios
   - Update estimates if scope changed

6. **Update Metadata**
   - Set "Last Updated" date
   - Keep "Created" date unchanged

### Mode 3: Enhance Acceptance Criteria

Add or improve acceptance criteria for an existing story.

**Workflow:**

1. **Read Story**
   Understand the user story and current AC

2. **Analyze Gaps**
   Check for missing:
   - Happy path scenarios
   - Error conditions
   - Edge cases
   - Validation requirements
   - Non-functional requirements

3. **Generate Additional AC**
   Where a gap's expected behaviour is a product decision the story and its sources do not settle
   (what an error says, whether an edge case is allowed at all), ask it in a numbered round rather
   than inventing an answer. Use Given-When-Then format:
   ```
   **Scenario: [Name]**
   - **Given** [precondition]
   - **When** [action]
   - **Then** [expected outcome]
   - **And** [additional outcome]
   ```

4. **Add Non-Functional Requirements**
   - Performance (response time, load handling)
   - Accessibility (WCAG compliance, keyboard navigation)
   - Security (input validation, authorization)
   - Usability (error messages, feedback)

5. **Update Story File**
   Append new AC to existing criteria

### Mode 4: Align Stories to Sources (batch create + update)

Create or update a whole story set so it stays aligned to whatever sources the iteration currently provides. This is the batch counterpart to Mode 1 and the one mode the `story-shaping` loop calls twice:

- **Early (seed):** create the initial story set from the **solution brief + synthesis** *before* a story map exists. This is the v1 set the story map will render.
- **Late (finalize):** re-run after the story-map↔prototype loop converges, aligning the set to the **converged story map + prototypes** — re-deriving AC, priorities, traceability, attaching `prototype_refs`, tripping the epic-or-flat decision, **and creating any new stories the prototype surfaced** (see below). Prototype output is a *story-creating* source here, not only a refine-and-ref source.

The same mode handles both; the only difference is which sources it's pointed at. Story authoring off synthesis is explicitly allowed here (a previous extraction-only skill refused it) — early seeding is the whole point.

**Two valid on-ramps, one canonical destination.** New stories can be born two ways, and both write to the same `stories/` files: (1) `story-map absorb`, when the Miro board is the live surface and a human added a sticky during a workshop; (2) this mode, directly from synthesis or prototype output, when the board is *not* the working surface. The board-first reverse-sync that the OST and assumption-map skills use is correct for *their* case (human edits on the board) — it is not the only path to a story. The story files are the canonical requirement set; the map is a view that `story-map refresh` (push repo→board) brings current from the files afterward, if the PM still wants the board updated. Prototyping does **not** have to detour through a board sticky to create a story.

**Seed fans out; finalize stays in-thread.** The two on-ramps differ in volume and context needs, so they run differently:

- **Seed (cold bulk authoring)** splits into three phases — **plan** (in-thread), **fan-out expansion** (the `seed-stories` workflow, one `story-writer` per stub), **assemble** (in-thread). The plan decides *what* stories exist and *why*; the workflow expands each stub into a full file in an isolated context, so the main thread never ingests the full prose of every story, and checks each file against its stub; the assemble phase builds the index from the receipts. The plan stays in the main thread because a workflow cannot ask the PM anything. This keeps the breakdown rationale queryable in the main thread (`_seed-plan.md` + the stub list) while shedding the AC prose that would otherwise blow the context window. The phase tags on the steps below say which phase each step belongs to.
- **Finalize / align (late re-run)** runs the whole workflow **in-thread, no fan-out.** It is a reconcile-and-refine pass over existing files — lower volume, and it needs cross-story context to keep the set consistent, attach `prototype_refs`, and trip the epic decision against the full set. Fanning it out would lose exactly the cross-story view it depends on. Run steps 1–15 inline.

The phase tags below (**[plan]** / **[fan-out]** / **[assemble]**) apply to the **seed** path. For finalize, ignore the tags and run every step in-thread.

**Workflow:**

1. **Record start time**
   ```bash
   START_TIME=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
   ```

2. **Identify the iteration**
   Use the user-specified slug or the most recent iteration in `product/iterations/`.

3. **Determine sources**
   - If the invocation names sources ("create stories from the solution brief and synthesis", "finalize stories against the converged map"), use them.
   - Otherwise recommend the candidates that exist for the iteration, in the step 3–5 round below:
     - Chosen solution: `product/opportunity-solution-tree/solutions/solution-{NNNN}-{slug}.md`
     - `product/iterations/{slug}/synthesis.md`
     - Linked OST opportunity (for traceability)
     - Converged story map under `product/iterations/{slug}/story-maps/`
     - Prototype artifacts under `product/iterations/{slug}/prototypes/`
     - Any ambient docs the user points at
   - **Do not require a converged map or prototypes.** When they're absent (early seed), proceed from the brief + synthesis. When present (late finalize), use them to refine, to attach `prototype_refs`, **and to create new stories for flows the prototype surfaced that no story covers** (see step 7a). A prototype's handoff README / CD-notes are a first-class story source — like synthesis, they can mint new stories, not just refine existing ones.

4. **Select story template** (same round as step 3)

   | Template | Description |
   |----------|-------------|
   | LLM Developer | Streamlined stories with high-level acceptance criteria. Best for LLM-assisted development. |
   | Human Developer | Detailed stories with explicit UI components, data requirements, and implementation guidance. |

5. **Select granularity** (same round as step 3)

   | Granularity | Description |
   |-------------|-------------|
   | Fine | More, smaller stories. Each screen element, interaction, or discrete capability becomes a separate story. |
   | Standard | Balanced approach. Logical user-facing capabilities become stories. |
   | Coarse | Fewer, larger stories. Related functionality grouped together. |

   Steps 3–5 do not depend on each other, so ask whichever are still open as **one numbered
   round**, each with a recommendation: the sources that exist, the template the iteration's
   stories already use, `standard` granularity unless the sources argue otherwise.

6. **Determine story numbering**
   ```bash
   ./scripts/find-highest-story.sh
   ```
   Story numbers are **globally unique across all iterations** and never reset. New stories start at the next sequential number.

7. **[plan] Draft the story set as stubs, then reconcile create-vs-update**
   For each capability implied by the sources, decide the story — but in **seed**, stop at a *stub*, not a full file. The full body is written later by the fan-out workers; deciding the set is the judgment this phase keeps.
   - **No matching story exists** → create a stub for it.
   - **A matching story exists** → (finalize path only) update it to align (re-derive AC, priority, traceability) rather than duplicating. **Never silently overwrite** — propose the diff before applying (consistent with Mode 2's "propose changes before making them"). In seed there are no existing stories to reconcile against — every capability is a new stub.
   - Apply the granularity setting **to the stub list** — granularity decides how many stubs, not how verbose each one is.
   - Use "As a [persona], I want [action], so that [benefit]" framing for the stub's `intent` — general personas matching `product/personas/*.md`.
   - Maintain traceability: every stub records its solution + opportunity + source theme (and a story-map activity once a map exists) in `source_refs`.

   Each stub carries exactly the fields the `story-writer` invocation contract names (`agents/story-writer.md`): `story_id`, `slug`, `title`, `personas`, `activity`, `priority`, `type`, `assignee`, `epic`, `intent`, `source_refs`. A stub is cheap — one to two lines of intent plus metadata — which is why the whole stub list fits in the main thread without bloat.

   **`type` and `assignee` are decided here, in the plan phase, not by the workers.** Both are
   judgments about the work as a whole, and the plan phase is the only place with the whole set in
   view:
   - `type` — what this stub *produces*. Most stubs off a solution brief are `feature`; an open
     question that must be answered before others can proceed is `spike`; account/domain/legal
     setup is `ops`.
   - `assignee` — whether an agent *can* do it. Default `either`; mark `human` when the work needs
     a credit card, a legal decision, physical access, or a judgment only the product owner can
     make. This is the field that makes "what can an agent pick up right now?" answerable, so it
     is worth a moment per stub rather than a blanket default.

7a. **[plan] Detect flows the prototype surfaced that no story covers** (only when `prototypes/` is among the sources)
   A prototype almost always builds or gestures at flows beyond what the seed stories named — and its handoff often *flags* them explicitly as out of scope. Read the prototype's handoff README and `cd-metadata.json` (and CD-notes if present), then:
   - Identify each screen / state / flow the design surfaced — including ones the design **declined to build but called out** (e.g. "the dispute / problem-report exit is shown only as an exit; it needs its own design pass").
   - For each, check whether an existing story covers it. A flow the prototype treats as a first-class screen, or explicitly defers, that has **no matching story and no acceptance criteria** is a candidate **new** story.
   - **Propose, don't auto-create.** This is a semantic judgment (like absorb's board read), not a mechanical diff — surface each candidate to the PM with its source quote and the assumption/AC it relates to, and create only on approval. Assign the next sequential `STORY-{NNNN}` (step 6) once approved.
   - Flows the prototype built that *are* within an existing story's scope → refine that story's AC and attach `prototype_refs` (steps 9 and 11), not a new story.

8. **[plan] Epic-or-flat decision**
   After drafting the stub set, count the stubs.
   - **≤8 stories**: emit as flat stories. Do **not** create an epic.
   - **>8 stories**: introduce an epic layer.

   **Rationale to carry into the iteration's decision record:** epics are a **reporting/visibility layer for leadership outside the delivery team**, used when the iteration is large enough that progress needs mid-grain narration. With AI-assisted delivery, small iterations don't need them; large ones do.

   When the threshold trips:
   - Group stories into 2–4 cohesive epics (each epic is a user-facing capability cluster, not an engineering sub-system).
   - Write epic files to `product/iterations/{slug}/epics/epic-{NNNN}-{slug}.md`:

   ```markdown
   # Epic: {title}

   **ID**: EPIC-{NNNN}
   **Iteration**: {iteration-slug}
   **Chosen solution**: SOL-{NNNN}

   ## Summary
   {2–3 sentences — what this cluster delivers for which persona}

   ## Stories
   - STORY-{NNNN}: {title}
   - STORY-{NNNN}: {title}

   ## Success criterion
   {how leadership will know this epic delivered value — user-visible, not implementation}
   ```

   - Reference the epic from each stub via `epic: epic-{NNNN}-{slug}`.

8a. **[plan] Check the stubs' terms against the glossary**
    Read every stub's `title` and `intent` against `product/glossary.md` (see Domain terms). Ask any
    term questions as a numbered round **before** presenting the breakdown, record each settled
    term in the glossary, and reword the stubs to match. The PM then approves a breakdown already
    written in the glossary's words, and the workers inherit those words.

8b. **[plan] Write the plan note, then get PM approval before fan-out** (seed path)
    The plan phase ends by making its judgment durable and gated:
    - Write `product/iterations/{iteration}/stories/_seed-plan.md` — the breakdown rationale: why this many stories, why these splits, which capabilities map to which stub, the epic-or-flat call and why. This is the queryable "why" the main thread keeps after the prose is shed; it is committed alongside the stories, not scratch.
    - Present the stub list + rationale to the PM and **get approval (AskUserQuestion: approve / edit / reject the breakdown)**. This is the one approval gate for seed — it sits on the breakdown, where the judgment is. Once approved, the workflow runs unattended; there is no per-story gate.
    - On "edit", revise stubs/`_seed-plan.md` and re-present. On "reject", stop.

9–12. **[fan-out] Run the `seed-stories` workflow on the approved stubs**
    This is the per-story expansion (acceptance criteria, priority/size, prototype refs, save) that used to run inline and bloat the context. In **seed**, the main thread (following the `story-shaping` router) calls the plugin's `seed-stories` workflow once with the whole approved stub list:

    ```
    Workflow({ name: "ee-pm:seed-stories", args: {
      iteration:   "{iteration-slug}",
      template:    "llm-dev" | "human-dev",
      granularity: "fine" | "standard" | "coarse",
      stubs: [ { story_id, slug, title, personas, activity, priority, type,
                 assignee, epic, intent, source_refs }, ... ]
    } })
    ```

    If the Workflow tool does not know the name, pass `scriptPath: "${CLAUDE_PLUGIN_ROOT}/workflows/seed-stories.js"` in place of `name`. The Workflow tool is required; there is no in-thread fallback. If this session has no Workflow tool, stop and tell the PM that seed needs a Claude Code version with workflows.

    The workflow checks the stubs before it starts anything: every required field present and well-formed, and no `story_id` used twice. A refusal comes back as `error` plus a `problems` list, with nothing written. Fix the stubs and call again. It derives each `out_path` itself. Then it runs one `story-writer` per stub in parallel; the workflow's own concurrency cap does the pacing. Each worker receives one fully-resolved stub (the invocation contract in `agents/story-writer.md`), loads `story-management` **Mode 1**, and:
    - generates Given-When-Then acceptance criteria — happy path, error/failure, edge, non-functional (performance, accessibility, security); referencing prototype screens inline when `prototype_refs` are present (see [reference/acceptance-criteria-format.md](reference/acceptance-criteria-format.md));
    - assigns priority (from the stub) and size (via the sizing guidelines below);
    - writes the story file atomically to `product/iterations/{iteration}/stories/story-{NNNN}-{slug}.md` with the frontmatter below;
    - returns a **receipt** (status, id, final title, path, persona/activity/priority/size, `ac_count`, `split_suspected`, notes) — never the story body.

    For every `ok` receipt, a read-only check reads the file back, and the workflow compares its frontmatter `id`, `iteration`, `priority`, `type` and `assignee` with the stub. A receipt is the worker's own account; the check is what makes it evidence.

    Frontmatter each worker writes (minimum):
    ```yaml
    ---
    id: STORY-{NNNN}
    title: {title}
    iteration: {iteration-slug}
    solution: SOL-{NNNN}
    opportunity: OPP-{NNNN}
    epic: epic-{NNNN}-{slug}      # optional — only when >8 stories
    prototype_refs:              # optional — only when prototypes exist
      - prototypes/{file}.png
    priority: P0 | P1 | P2 | P3
    size: XS | S | M | L | XL
    status: Draft | Ready | In Progress | Built | Done
    type: bug | feature | spike | ops | refactor | doc
    assignee: ai | human | either
    ---
    ```

    The workflow returns five lists:

    | List | Holds | What the main thread does |
    |---|---|---|
    | `ok` | receipts for files written and checked | assemble from these (step 13) |
    | `split` | ids from `ok` whose worker suspected the stub is too coarse | surface to the PM as re-planning candidates — the file is good; splitting it is a plan decision |
    | `terms` | ids from `ok` with the domain terms their worker could not resolve against the glossary | ask as one numbered round; record settled terms in the glossary and fix the wording in the affected stories |
    | `unresolved` | stubs a worker could not expand, with the reason | fix the stub with the PM |
    | `failed` | stubs whose worker failed, or whose file does not match the stub, with the field that differs | read the reason; fix the stub or the file |

    After fixing, call the workflow again with **only the stubs that need another run** — the files already written stay as they are. A re-planned stub whose slug changed leaves its old file behind; delete it before the re-run.

    **(finalize path:** run steps 9–12 in-thread per story, reconciling against existing files — no fan-out.)

13. **[assemble] Maintain the stories index and backlog** (in-thread, from the receipts)
    - Create/update `product/iterations/{iteration}/stories/stories-index.md` from the workflow's `ok` receipts (id, title, priority, epic, size, `ac_count`) plus a priority-distribution summary — one writer building the index, not N workers racing on it. Do not re-read the story bodies; the receipts carry what the index needs.
    - Update `product/backlog.md` — one row per story in the column order the backlog template
      defines (ID, Title, Type, Pri, Size, Assignee, Status, Iteration), plus epic (if any).
      Every value comes from the story's frontmatter; the story file is authoritative if they
      ever disagree.

13a. **[assemble] Commit the draft batch**
    One commit for the whole seed, before the PM reviews any story: every `ok` story file,
    `_seed-plan.md`, `stories-index.md`, the backlog rows, and any glossary entries step 8a
    recorded. Message `docs(story): draft STORY-{first}..STORY-{last}` (see Committing the draft).
    A re-run for fixed stubs commits its own batch the same way.

14. **[assemble] Report results**
    - Stories created vs updated, epic count (0 if flat), priority distribution, total effort estimate, duration.
    - For seed, build the report from the workflow's result (not by re-reading the bodies): the `split` list the PM should revisit, the `terms` questions to ask as a round (see Domain terms), and anything still `unresolved` or `failed`.
    - Which stories carry prototype references.
    - Next steps: render/refresh the story map (`story-map`), review with engineering, load to tracker.

## Domain terms

**A story is written in the glossary's words.** The story is where a domain term is first chosen,
so this is the place to catch drift; a later phase (a spec, a build) finds it one step too late.

Before writing any story text (Mode 1, Mode 2, Mode 3, or the Mode 4 plan), compare the story's
domain terms with `product/glossary.md`:

- **A word used in a sense the glossary contradicts** → ask which is meant, quoting the glossary.
- **A vague or overloaded word** ("account", "user", "team") → propose the precise glossary term.
- **A concept the glossary lacks** → propose a definition.

Where a boundary is unclear, test it with a concrete edge case ("does a mentor with no team count
as a member?"). These questions go in **round 1**: every later question is asked in their words.

**Record a term the moment it is settled.** Edit `product/glossary.md` then, not at the end, in the
table and voice of its section. A glossary entry gives the domain meaning only, never the table,
column, function or cookie that implements it.

No `product/glossary.md` → skip the check and say so once in the report. Creating a glossary is
`framework-setup`'s job.

In seed, the `story-writer` workers cannot ask. They report the terms they could not resolve in
`glossary_flags`, the workflow collects them in its `terms` list, and the main thread asks them as
a round after the run. Workers never edit the glossary: one file, many parallel writers.

## Committing the draft

**A story written by the AI is committed as written, before the PM revises it.** The PM's edits
to a draft are the most direct evidence of where the writer falls short, and they are what an
eval of story quality learns from. When the draft and the revisions land in one commit, that
evidence is gone. So the draft gets its own commit, and the PM's revisions land in later ones.

- **Commit only the files the skill wrote**, by path: `git commit -m "<message>" -- <paths>`
  (after `git add` for new files). Never `git add -A` or `git commit -a`: the PM's unrelated
  changes stay out of the draft commit.
- **Check those paths first.** If one already had uncommitted changes before this run (most likely
  `product/backlog.md`), those changes would ride along in the draft commit. Say which file, and
  ask whether to commit it anyway or leave that file out of the commit.
- **Messages:** `docs(story): draft STORY-{NNNN}` for one story,
  `docs(story): draft STORY-{first}..STORY-{last}` for a seed batch. Follow the project's own
  commit conventions where they add to this (a trailer, a ticket reference).
- **Commit, never push.** Pushing and opening a pull request are the PM's calls.
- **Not a git repository** → skip the commit and say so in the report. Nothing else changes.

Mode 2 and Mode 3 revise an existing story, so they do not commit a draft; their edits are the
revision.

## Acceptance Criteria Format

See [reference/acceptance-criteria-format.md](reference/acceptance-criteria-format.md) for detailed guidelines.

**Key principles:**
- All scenarios use Given-When-Then format
- Criteria are specific, measurable, testable
- No ambiguous terms ("should", "usually", "properly")
- Include both functional and non-functional requirements
- When prototype artifacts are attached (via `prototype_refs:`), reference the specific screens inline in the AC, e.g., "Then the user sees the confirmation state (see `prototypes/{iteration-slug}-screen-NN-handoff.png`)"

## Optional frontmatter fields

These sit alongside the required ones. All are optional; stories without them remain valid.

- **`epic:`** — a string slug identifying the epic grouping (e.g., `epic-0002-courier-handoff`). Set only when the iteration has an epic layer (Mode 4 introduces one when a chosen solution decomposes into >8 stories). Epic files live at `product/iterations/{slug}/epics/epic-{NNNN}-{slug}.md`.
- **`prototype_refs:`** — an array of relative paths or URLs to prototype artifacts that visualize the story. Typical paths are under `product/iterations/{slug}/prototypes/`. Populated by Mode 4 when prototypes exist; may be edited via Mode 2 (refine).
- **`type:`** — what kind of *work* the story takes. See below.
- **`assignee:`** — who *can* do the work. See below.

### `type:` — what the work produces

`bug` | `feature` | `spike` | `ops` | `refactor` | `doc`. One axis: **what the work produces.**

| Type | Produces |
|---|---|
| `feature` | new user-visible capability |
| `bug` | a defect removed — behaviour that was already promised |
| `spike` | an answer — time-boxed investigation that unblocks a decision |
| `ops` | a change to the world outside the codebase (a domain, an account, a legal entity) |
| `refactor` | the same behaviour on better foundations |
| `doc` | documentation — neither software nor an answer nor a world-change |

**A spike is research.** An open question needing investigation before a decision can be made is a
*type of work*, not a different kind of list: it has a priority, an owner, and a definition of
done, exactly like any other story. A project that has grown a second `research-backlog.md` should
fold it in as `type: spike` — two lists mean two places to look and two things to keep prioritized
against each other.

**Everything stays a story.** Same template, same frontmatter, same acceptance criteria — `type`
says what kind of work an item takes, not what kind of *thing* it is. Two consequences:

- **`story` is not a type value.** It would mean "a story of type story".
- **`type` never implies a second artifact shape**, a second directory, or a second index.

Keep the vocabulary on this one axis. Values describing *why* work is done (`quality`) or *who
benefits* (`enabler`) mix axes and produce items that could plausibly be more than one type; they
belong in labels, which answer a different question. Retired values map in: `Regular` → `feature`,
`Infrastructure` → `feature` or `ops` by what it produces, `Quality` → `refactor` or `feature`.

**A risk is not a story type.** `Risk` was a value in the pre-0.8.0 `story-map` list and is
deliberately absent here: a risk has a hypothesis, a test method, and a result — not acceptance
criteria and a size. It is an `ASSUMPTION-NNNN` object in `product/assumptions/`, owned by
`assumption-map`. Do not record one as a story.

**Type belongs in this field and nowhere else** — never in the ID. See
[reference/story-numbering.md](reference/story-numbering.md): IDs are `STORY-NNNN` for every type.
A `RESEARCH-0002` or `SETUP-0001` is drift, not a convention.

`type` also drives sticky colour on the story map; see
[`story-map/reference/create-story-map.md`](../story-map/reference/create-story-map.md).

### `assignee:` — who *can* do the work

`ai` | `human` | `either`.

**A constraint, not a preference.** Some work genuinely cannot be done by an agent: it needs a
credit card, a legal decision, physical access, or a judgment only the product owner can make.
Recording that in prose ("the boundary is drawn at what needs a credit card versus what needs a
`gcloud` session") is true, useful, and invisible to any filter.

As a field it makes "what can I pick up right now?" answerable — and that query matters more as
agents do more of the work. The interesting form is *everything assigned `ai` that is unblocked*.

`either` means no constraint applies, not that nobody has decided yet.

### `status:` — one vocabulary

`Draft` | `Ready` | `In Progress` | `Built` | `Done`, as used by `story-map`. This is the full
lifecycle; the backlog filters on the subset it cares about. Do not introduce a parallel
vocabulary — a story is in exactly one of these states, wherever it is being read from.

## Story sizing guidelines

| Size | Duration | Complexity |
|------|----------|------------|
| XS | < 1 day | Minimal, clear implementation |
| S | 1-2 days | Some complexity, mostly clear |
| M | 3-5 days | Moderate, may need design discussion |
| L | 1-2 weeks | High complexity, architecture decisions |
| XL | > 2 weeks | Very high - should be split |

## Quality Checklist

Before finalizing any story:
- [ ] Story follows "As a... I want... So that..." format
- [ ] Persona is general (not specific stakeholder name)
- [ ] Domain terms match `product/glossary.md`; any settled during the interview are recorded there
- [ ] Benefit is clear and measurable
- [ ] All AC use Given-When-Then format
- [ ] Happy path covered
- [ ] Error conditions covered
- [ ] Edge cases identified
- [ ] Non-functional requirements specified
- [ ] Priority assigned with justification
- [ ] Size estimate provided
- [ ] Backlog updated (for new stories)
- [ ] New stories committed as a draft before the PM revised them (or the report says why not)
- [ ] Traceability to solution + opportunity + source theme (+ story-map activity once a map exists)

For batch runs (Mode 4), additionally:
- [ ] Story numbers verified globally unique
- [ ] Epic-or-flat rule applied correctly (threshold 8); when epics created, each story has `epic:` frontmatter and epic files exist
- [ ] When prototypes exist, stories carry `prototype_refs:` pointing to files that actually exist
- [ ] Updates proposed as a diff before applying (no silent overwrites)
- [ ] Stories index maintained

## Success Criteria

- Story is clear enough for development to begin
- Acceptance criteria are testable
- No implementation details prescribed (unless business constraint)
- Story traces to user need or synthesis
