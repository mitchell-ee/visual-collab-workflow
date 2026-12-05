---
name: setup
description: Scaffold a project to use the EE PM Workflow (ee-pm) — create the product/ artifact tree and add the workflow conventions to CLAUDE.md. Non-destructive and idempotent; safe to run in an existing repo. Use once after installing the plugin.
category: product-management
---

# Setup Skill

Prepares the current project to use the EE PM Workflow. It creates the `product/` artifact scaffold and adds the workflow conventions to the project's `CLAUDE.md`.

This skill is **non-destructive and idempotent**. It never overwrites existing files or `CLAUDE.md` content outside its own block. Two things the plugin owns are refreshed: `.ee-pm/validate.py`, and the text between the `<!-- BEGIN ee-pm` and `<!-- END ee-pm -->` markers (§4), and it is safe to run more than once or in a repo that already has its own `CLAUDE.md` and directories. It always reports what it will do and asks for confirmation before writing anything.

The conventions and scaffold templates ship with the plugin (see `<plugin>` in "Procedure" below):
- `<plugin>/skills/setup/templates/claude-md-block.md` — the delimited workflow-conventions block to add to `CLAUDE.md`.
- `<plugin>/skills/setup/templates/product-README.md` — the `product/` scaffold README.
- `<plugin>/skills/setup/scripts/validate.py` — the §7.3 data checks, copied into the project as
  `.ee-pm/validate.py` so the project can run them in CI.

## When to use

- Right after installing the `ee-pm` plugin into a project, to lay down the artifact structure and conventions.
- The PM runs it explicitly (`/ee-pm:setup`). Nothing scaffolds automatically.

## Procedure

Two directories matter here, and confusing them is the classic failure. Refer to them as:

- **`<root>`** — the **user's project root**: `${CLAUDE_PROJECT_DIR}` if set, otherwise the current
  working directory. Everything this skill *writes* goes here.
- **`<plugin>`** — the **installed plugin directory**: `${CLAUDE_PLUGIN_ROOT}`. Everything this
  skill *reads from itself* — templates, migrations, docs — lives here, **not** in the user's
  project. `<plugin>` is a versioned install path such as
  `~/.claude/plugins/cache/{marketplace}/ee-pm/{version}`; never assume it is `<root>`.

**A bare relative path like `migrations/` is ambiguous and has caused a real misdiagnosis** — an
agent resolved it against `<root>`, found nothing, and reported the migrations as missing from the
plugin when they were installed correctly all along. Always write the anchor explicitly.

### 1. Detect current state

Check, without modifying anything:

- Does `<root>/CLAUDE.md` exist?
  - If it exists, does it contain a `<!-- BEGIN ee-pm` marker? If so, the conventions block is already installed.
  - **Read the schema version off the marker** — `<!-- BEGIN ee-pm v0.7.0 -->`. A bare
    `<!-- BEGIN ee-pm -->` with no version predates this convention; treat it as **0.5.0**.
    Compare against `<plugin>/.claude-plugin/plugin.json`'s `version`. A gap means migrations are pending
    (§7). Report it; don't act on it yet.
- Does `<root>/product/` exist? If so, what's already in it — is it the empty scaffold, or does it hold real content (files/subdirs other than `iterations/` and `README.md`)?
- Does `<root>/product/iterations/` exist?
- **Legacy layout (pre-0.6.0):** does `<root>/product/context/` exist? That was the old home for
  durable context; 0.6.0 collapsed it into `product/` itself. **Don't move anything** — report it
  and offer the migration in §7.
- **Miro MCP wiring (for the board workers):** the board workers (`board-builder`, `absorb-interpreter`, `board-writer`) build and round-trip Miro boards through the official Miro MCP. They reach it by registering `miro-official` as a **project-level MCP server** (see §5). Detect, without modifying anything:
  - Is `miro-official` already a configured MCP server? (`claude mcp get miro-official` succeeds, or a `<root>/.mcp.json` declares it.)
  - If not, Miro MCP is **not wired** — the board workers will lack `mcp__miro-official__*` and can't build or read boards. Plan to offer wiring in §5.

### 2. Plan and report (dry run)

Build a plan from the detection results and **print it to the PM before writing anything**. For each item state the action: **create**, **append**, **skip (already present)**, or **ask first**.

- **`product/` tree:**
  - Missing → plan to create `product/`, `product/iterations/`, and `product/README.md` (from `<plugin>/skills/setup/templates/product-README.md`).
  - Exists but missing some subdirs → plan to create only the missing subdirs / README; skip what exists.
  - Exists and holds unrelated content (not just the scaffold) → **ask first**: tell the PM what's already there and confirm it's the right place to add `iterations/` before touching it. Never overwrite existing files.
- **Legacy `product/context/`** (if detected in §1) → **ask first**, never automatic. See §7.
- **`CLAUDE.md`:**
  - Missing → plan to create it with the conventions block (`<plugin>/skills/setup/templates/claude-md-block.md`).
  - Exists, already contains the block, and the text between the markers matches the current template (ignoring the marker line itself) → **skip** the block. Mention it's already installed, and — if §1 found a version gap — that migrations are pending in §7.
  - Exists, already contains the block, and its text differs from the current template → plan to **replace the block**. Show the PM the diff between the installed block and the template. If the installed block holds text the template never had (a project added notes inside the markers), list that text and say it will be lost; offer to move it below the block first. Never touch anything outside the markers.
  - Exists, no block → plan to **append** the conventions block. Show the PM the exact block that will be appended (it's delimited by `<!-- BEGIN ee-pm v{version} -->` / `<!-- END ee-pm -->`, so it can be found and removed later). Never modify their existing content.
- **`.ee-pm/validate.py`:** missing → **create**; present but different from `<plugin>/skills/setup/scripts/validate.py` → **refresh**. The plugin owns this file, so refreshing it overwrites any local edits; say so if the two differ.
- **Pending migrations** (if §1 found a version gap) → list them and note they'll be dry-run first in §7. Never automatic.

If everything is already in place, say so and stop — there's nothing to do.

### 3. Confirm

Ask the PM to confirm the plan. Do not write until they approve. If they decline a specific item, honor that and proceed with the rest.

### 4. Apply

On approval, perform exactly the planned actions:

- Create missing `product/` directories with `mkdir -p`.
- Write `product/README.md` from the template **only if it doesn't already exist**.
- For `CLAUDE.md`:
  - Create from the template block if missing.
  - Append the template block (with a blank line before it) if the file exists without the block.
  - Block present and planned for replacement → replace everything from the `<!-- BEGIN ee-pm` line through `<!-- END ee-pm -->` with the template. Keep the installed marker's version for now: §7.3 restamps after the checks pass, so a replaced block never claims a version its data has not reached.
  - Block present and matching → leave it; only §7.3 touches its marker.

  **Stamp the version when writing a new block.** (A replaced block keeps its installed marker line, as above.) `<plugin>/skills/setup/templates/claude-md-block.md` opens with
  `<!-- BEGIN ee-pm v{{VERSION}} -->`; replace `{{VERSION}}` with the `version` from
  `<plugin>/.claude-plugin/plugin.json` (e.g. `<!-- BEGIN ee-pm v0.7.0 -->`). A block written without a
  version is indistinguishable from a pre-0.6.0 project and will re-run every migration on the
  next setup.

- Copy `<plugin>/skills/setup/scripts/validate.py` to `<root>/.ee-pm/validate.py` (`mkdir -p <root>/.ee-pm` first). The plugin owns this file, so `setup` overwrites it: the copy must match the version the project is stamped at.

Never use a destructive write on an existing file. Appending to `CLAUDE.md` means adding to the end, preserving everything above.

### 5. Register the Miro MCP (project-level)

The three board workers (`board-builder`, `absorb-interpreter`, `board-writer`) build and round-trip Miro boards through the **official Miro MCP** (`mcp__miro-official__*` at `https://mcp.miro.com/`). They reach it by registering `miro-official` as a **project-level MCP server**. The agents stay fully plugin-managed — nothing is copied into the project, and they auto-update with the plugin.

Skip this step if §1 detected `miro-official` is already configured.

**Apply** (only after confirmation, non-destructively): create `<root>/.mcp.json` if absent; if it exists, **merge** the `miro-official` key into its `mcpServers` object without disturbing other servers. Never overwrite an existing `miro-official` entry without asking.

```json
{ "mcpServers": { "miro-official": { "type": "http", "url": "https://mcp.miro.com/" } } }
```

Auth is **OAuth-at-connect**: the first time the MCP connects, Miro runs its consent flow in the browser (the PM's own Miro account; nothing stored in the repo). The grant is resolved at `claude` process startup and reused by later background/agent sessions. §7 walks the PM through authorizing it.

> **Optional advanced optimization (not enabled by default).** Registering the MCP at project level loads its tool schemas onto the **main interactive thread** every turn, which costs context tokens. There's a way to keep the MCP *only* inside the board workers (off the main thread): copy the three board-worker agents into `<root>/.claude/agents/` and uncomment the inline `mcpServers:` block in each. This is **not** done by setup, because Claude Code strips inline `mcpServers` from *plugin-provided* agents for security — the block only takes effect on *project-local* copies — and the resulting local copies stop auto-updating with the plugin, plus the auth/runtime workflow gets more fiddly (you must spawn the bare-named local agents, restart after copying, etc.). The commented block and a fuller explanation live in each agent file (`<plugin>/agents/board-builder.md`) and in `<plugin>/docs/miro-setup.md`. Only reach for it if main-thread token cost is a real concern for you.

There is a single auth path (`<plugin>/docs/miro-setup.md`): the hosted MCP's OAuth-at-connect. It covers boards and connectors alike — no second credential to wire. The next step verifies it.

### 6. Verify Miro MCP auth

After wiring, confirm the setup actually works rather than leaving the PM to discover a gap mid-board-build. There is one path to verify — the hosted MCP's OAuth (boards and connectors both ride on it):

- With `miro-official` registered in `<root>/.mcp.json` (§5), Claude Code surfaces it in the main thread's `/mcp` for authentication. The grant is **resolved at `claude` process startup**, so a session that was already running when §5 wrote `.mcp.json` will not see the server until restart. The OAuth handoff is harness-owned and **cannot be triggered by spawning a subagent or from a shell** — it must be done interactively via `/mcp`. Walk the PM through this exact order:
  1. **Run `/mcp`** in the main session. `miro-official` appears because `.mcp.json` declares it. Choose **Authenticate** and complete the Miro browser consent.
  2. **Exit and restart `claude` once** if `.mcp.json` was written this session — the server is picked up at startup.
  3. **Verify** by spawning `board-builder` on a trivial read (`mcp__miro-official__context_get` against any board). It should resolve the tools and return board context.

  Tell the PM plainly: *"Register `miro-official`, authenticate it via `/mcp`, then (if it was just added) exit and restart Claude once. Background runs reuse the grant."* If the current session is non-interactive (a background run), `/mcp` isn't available — report: *"Finish Miro auth in an interactive session: run `/mcp` → Authenticate `miro-official`, then restart Claude once."*

### 6.5. Restart the session if the MCP was just registered

A `miro-official` server added to `.mcp.json` this session is only picked up at the next `claude` startup. So: **if this run wrote `.mcp.json`, tell the PM to restart the session before building a board** (exit and relaunch Claude Code in this project), then authorize via `/mcp` per §6. If `miro-official` was already registered (nothing newly wired this run), no restart is needed; say so.

### 7. Run migrations

The plugin cannot execute anything when it is updated — there is no install hook. So migration is
**lazy**: the version marker in `CLAUDE.md` (§4) makes the gap visible the next time any skill
runs, and this step applies the fix.

**Skip this section entirely** if §1 found no `product/` — a project being scaffolded for the
first time has nothing to migrate.

#### 7.1 Read the project's version

From the `CLAUDE.md` block marker: `<!-- BEGIN ee-pm v{X.Y.Z} -->`, or from 0.11.0 on
`<!-- BEGIN ee-pm v{X.Y.Z} validated {YYYY-MM-DD} -->`. The `validated` date is not part of the
version.

- **Marker carries a version** → that's the project's version.
- **Marker has no version** (`<!-- BEGIN ee-pm -->`, written before this convention) → treat the
  project as **0.5.0**, the last release before the marker existed. Every migration applies; each
  one's guard decides what actually runs.
- **No block at all** but `product/` exists → same as above; the project predates the block.

Compare against the plugin's version in `<plugin>/.claude-plugin/plugin.json`. This tells you whether to
*expect* work — but it does **not** decide what runs. See §7.2.

#### 7.2 Select and run

**Run every migration in `<plugin>/skills/setup/migrations/`, in version order — including ones at or below the
project's recorded version.** Do not filter by version, and do not reason about which ones
"already ran": that is what the guards are for. Each migration inspects the data, acts only if
the old shape is present, and is a no-op otherwise, so re-running an already-applied migration is
safe and expected. See `<plugin>/skills/setup/migrations/README.md` for the contract every migration honors.

**The migrations ship with the plugin.** They are never in the user's project. If
`<plugin>/skills/setup/migrations/` appears to be empty or missing, that is a path-resolution
problem, not a packaging one — re-resolve `${CLAUDE_PLUGIN_ROOT}` and list it again before
concluding anything. Do not report migrations as unshipped on the strength of a search that
looked in the project.

Running the full set — rather than only what's newer — is deliberate. It is what makes two
otherwise-broken cases work:

- **A migration added retroactively.** If `0.6.0-sidecar-rekey.sh` is written *after* projects
  already reached 0.6.0, a newer-than filter would never select it for them — and their sidecars
  would stay broken. Data-shape guards catch it; version arithmetic does not.
- **A project migrated by hand.** Someone who already fixed their personas or sidecars manually
  is at the fixed point, so every guard finds nothing and reports a clean no-op.

The version marker is a **prompt trigger** — it tells skills to stop and tell the PM to run
setup. It is not the thing that selects migrations.

| Migration | Kind | Applies when | Requires |
|---|---|---|---|
| `0.6.0-context-collapse.md` | prose | `product/context/` exists | — |
| `0.6.0-sidecar-rekey.sh` | script | any 2-digit ref-id (`OPP-01`) in `product/` files or dir names | — |
| `0.7.0-persona-frontmatter.md` | prose | a `product/personas/*.md` lacks `type`/`slug`/`name` | `0.6.0-context-collapse.md` |
| `0.7.0-priority-p0p3.sh` | script | any `Priority:`/`priority:` field, or any table cell under a `Priority`/`Pri` header, uses Critical/High/Medium/Low | — |
| `0.8.0-story-frontmatter.sh` | script | any `stories/story-*.md` or `story-maps/activities/activity-*.md` has no frontmatter (metadata in `**Field**:` prose headers) | — |
| `0.8.0-story-frontmatter.md` | prose | a story lacks `type`/`assignee`/`size`, a story is typed `Risk`, `backlog.md` uses the pre-0.8.0 columns, or a second backlog file exists | `0.8.0-story-frontmatter.sh` |
| `0.9.0-assumption-frontmatter.sh` | script | any `product/assumptions/assumption-*.md` has no frontmatter (metadata in `**Field**:` prose headers) | — |
| `0.9.0-assumption-frontmatter.md` | prose | an assumption lacks `solution:`, or a risk is still filed as a story | `0.9.0-assumption-frontmatter.sh` |
| `0.9.0-ost-frontmatter.sh` | script | any `product/opportunity-solution-tree/{outcomes,opportunities,solutions}/*.md` has no frontmatter (metadata in `**Field**:` prose headers) | — |
| `0.9.0-ost-frontmatter.md` | prose | an OST file set both parent keys, or an opportunity/solution has no parent | `0.9.0-ost-frontmatter.sh` |

*(Filenames in the first column are relative to `<plugin>/skills/setup/migrations/`; the paths in
"Applies when" are project data, relative to `<root>`. This table grows as migrations are added. A
migration's version is when the **convention** changed, not when the migration was written — one
added late for an already-released version still applies, because selection is by data shape, not
version arithmetic.)*

**Order by dependency first, then by version.** A migration may declare `Requires:` in its header
naming migrations that must run before it. Version order alone is not sufficient: a migration can
*produce* data that a later-versioned one fixes up (the context collapse splits `personas.md` into
files that `0.7.0-persona-frontmatter.md` then annotates), and nothing guarantees the version
numbers happen to encode that. Honor `Requires:` explicitly rather than trusting the sort.

If a `Requires:` names a migration that doesn't exist, **stop and say so** — a broken dependency
means the migration set is inconsistent, and guessing at the order risks writing data the missing
migration was meant to fix.

For each selected migration:

1. **Dry run first.** Scripts: `--dry-run`. Prose: work out the change set without writing.
2. **Show the PM** what it would change — file-by-file, and the count.
3. **Ask before applying.** Never migrate without approval. If they decline one, honor that,
   skip it, and **do not stamp the version** (§7.3) — the project is still mid-migration.
4. **Apply** — scripts: `--apply`; prose: follow its steps. Use `git mv` for moves.
5. **Report the result, including no-ops.** "Nothing to do" is a real outcome and must be said
   out loud — a silent no-op is indistinguishable from a silent failure.

#### 7.3 Validate, then stamp

**Do not stamp because the migrations ran. Stamp because the data is correct.**

The version marker is an **assertion about the project's data**, and every skill's entry check
trusts it. A marker stamped over invalid data is worse than no marker: the entry check passes,
nothing prompts, and the corruption is invisible. A migration set that is incomplete — or a
migration the PM declined — must not be able to certify a project as current.

**Run the checks before stamping**, with the script, from `<root>`:

```
python3 .ee-pm/validate.py --text
```

It prints one line per check — `PASS`, `FAIL` or `skip` — with each failing file and its problem,
and exits non-zero if any check fails. Without `--text` it prints the same verdicts as JSON. Run
the script rather than checking by eye: it inspects the data the same way every time, and every
check runs. The table below says what each check means; the script is what decides.

If `python3` is not available, say so and stop without stamping. Do not fall back to checking by
hand: a stamp claims the checks ran.

| Check | Passes when |
|---|---|
| Personas | every `product/personas/*.md` has frontmatter with `type`, `slug`, `name` |
| Artifact IDs | no 2-digit ref-ids (`OPP-01`, `STORY-07`) remain in `product/` files or filenames |
| Miro sidecars | every `miro-metadata.json` keys `nodes`/`connectors` with the same width as the repo's ref-ids |
| Priority fields | every `Priority:` / `priority:` field uses the current scale |
| Priority table cells | no table column headed `Priority`/`Pri` holds `Critical`/`High`/`Medium`/`Low`. Check the column by **header name**, not position, so `Importance`/`Confidence`/`Impact` columns carrying the same words are not false positives |
| Story frontmatter | every `stories/story-*.md` and `story-maps/activities/activity-*.md` starts with `---` and carries its metadata as frontmatter, not `**Field**:` prose headers |
| Story ID format | every `id:` in story frontmatter, every ID in `backlog.md`, and every story filename matches the convention — `^([a-z0-9][a-z0-9-]*:)?STORY-\d{4}$` for IDs, `story-\d{4}-[a-z0-9-]+\.md` for files. A `RESEARCH-`/`SETUP-` prefix or a 2/3-digit number fails |
| Story type vocabulary | every `type:` is one of `bug`/`feature`/`spike`/`ops`/`refactor`/`doc`. A retired value (`Regular`, `Infrastructure`, `Quality`, `Risk`) fails — `Risk` especially, since it is an assumption, not a story |
| Index/frontmatter agreement | for every `backlog.md` row, `Type`/`Pri`/`Size`/`Assignee`/`Status` match the story file's frontmatter. **The story file is authoritative**; a divergence means the row is stale |
| Field duplication | no story restates `id`/`priority`/`status`/`type`/`size`/`iteration` as a `**Field**:` prose header *below* its frontmatter. A second copy is the one that rots |
| One backlog | no second backlog file (`product/research-backlog.md` or similar). Research is `type: spike` in the single backlog |
| Backlog holds no detail | no `backlog.md` row carries acceptance criteria or a prose description block, and no Status cell holds more than the status word. The template says *"full story details live in the story files"*; a self-contained item in the index is a story that was never written |
| Assumption frontmatter | every `product/assumptions/assumption-*.md` starts with `---` and carries its metadata as frontmatter, not `**Field**:` prose headers. Two skills machine-read these files from 0.9.0 on |
| Assumption parent solution | every assumption has a non-empty `solution:` naming a real `SOL-{NNNN}`. An assumption with no parent renders on **no** assumption map and is silently lost — this is the check that catches it |
| Assumption type vocabulary | every assumption `type:` is one of `desirability`/`viability`/`feasibility`/`usability`/`ethical`, lowercase. `type:` drives sticky colour, so an unrecognised value renders wrong rather than failing loudly |
| `relates_to` resolves | every assumption `relates_to:` names a `STORY-{NNNN}` or `ACTIVITY-{NNNN}` that exists. A **missing** `relates_to:` is correct and must not fail — it means "assumption map only", the normal case. A dangling one means the story or activity was deleted |
| Risks are not stories | no story file's body reads as a bare hypothesis with no acceptance criteria and no size. Combined with the retired-`Risk`-type check above, this catches a risk that was filed as a story before 0.9.0 |
| OST frontmatter | every `product/opportunity-solution-tree/{outcomes,opportunities,solutions}/*.md` starts with `---` and carries its metadata as frontmatter, not `**Field**:` prose headers |
| One parent key | no OST file carries `parent_outcome:` or `parent_opportunity:`. There is one `parent:`, and the ref-id prefix says what the parent is |
| OST parents resolve | every opportunity and solution has a `parent:` naming a file that exists; no outcome has one. A dangling or absent parent means the node will not render |
| Solutions attach to leaves | no solution's `parent:` names an opportunity that other opportunities also name as their `parent:`. Solutions attach only to leaf opportunities — a solution on a non-leaf is a structural error, not a layout quirk |

**Three storage patterns at once is the shape to watch for.** A drifting backlog holds reference
rows, self-contained prose items, *and* a separate file — each added by someone solving a real
problem locally. The checks above catch each one; report them together so the PM sees the pattern
rather than three unrelated nags.

**Some of these need the PM, not a script.** Index/frontmatter divergence has a mechanical fix
(the story wins), but deciding a `type` for a retired `Infrastructure` value, whether a `Risk`
story is really an assumption, or which solution owns a parentless assumption, is judgment — that
is why `0.8.0-story-frontmatter.md` and `0.9.0-assumption-frontmatter.md` exist. A check that
fails for a judgment reason is a **stop**, not a defect to work around.

The script reports `skip` when the project has none of that artifact type — a project with no
boards has no sidecars to validate. Skipping is not failing. Checks the script marks
`(needs the PM)` fail for a judgment reason: walk those with the PM rather than fixing them
yourself.

**No check fails** → update the marker to the plugin's current version and today's date:

```
<!-- BEGIN ee-pm v{plugin version} validated {YYYY-MM-DD} -->
```

The date records that this stamp was made on a passing run of the checks. A marker with no
`validated` date was stamped before 0.11.0, when the checks were done by eye.

**Any check fails, or the PM declined a migration that had real work to do** → **leave the marker
untouched.** Tell them exactly what is still wrong, file by file, and that the project remains on
its old version so the next skill invocation will prompt again. Say plainly which part needs a
hand: a persona slug only the PM can confirm is a *stop*, not a defect to work around.

This is the step that makes the framework honest about its own gaps. If a convention changed and
no migration exists for it yet, the matching check fails, the project stays unstamped, and the
gap is visible — instead of being stamped away.

**A failed check does not diagnose its own cause.** "The data is still in the old shape" is the
finding; *why* is a separate question with three very different answers:

1. **The migration ran and the guard found nothing** — it reported a no-op (§7.2 step 5 requires
   saying so out loud). Trust that report.
2. **The PM declined it** — expected; say so and leave the marker.
3. **The migration never ran** — before concluding it doesn't exist, list
   `<plugin>/skills/setup/migrations/` by its resolved absolute path. If §7.2's dry run for it is
   missing from this session's output, the migration was skipped, not absent.

Never report a migration as missing or unshipped on the strength of a failed §7.3 check plus a
search that looked in the user's project. That inverts a lookup error into a false packaging bug,
and it has happened. Say what the data shows and what you actually ran.

### 8. Report and next steps

Summarize what was created, appended, or skipped. Then tell the PM the next steps:

1. **Restart if the MCP was newly registered** — if §5 wrote `.mcp.json` this run, restart the session first (see §6.5) before any board work.
2. **Connect Miro** — see `<plugin>/docs/miro-setup.md`. The board workers reach the official hosted Miro MCP via the `miro-official` server registered in §5 (`<root>/.mcp.json`). Authorize Miro via `/mcp` → Authenticate `miro-official` in the main session, then (if just added) **exit and restart `claude` once** so the grant loads (see §6); background runs reuse the grant. This single OAuth grant covers boards **and** connectors — there is no second credential to configure. If §5 was skipped, the workers can't reach Miro until you re-run `/ee-pm:setup` and register the MCP.
3. **Point at a design system if the project has one** — record its rules path in `CLAUDE.md`, **outside** the ee-pm block (setup rewrites the block on upgrade), so the prototyping skills reference it instead of improvising UI. Optional; skip if there isn't one.
4. **Run the checks in CI (recommended)** — add a step that runs `python3 .ee-pm/validate.py --text` on every pull request. The checks otherwise run only when `setup` does, and data drifts between upgrades. The script needs nothing but Python 3, and exits non-zero when a check fails.
5. **Establish product context** — run `/ee-pm:framework-setup` once.
6. **Start an iteration** — run `/ee-pm:iteration-setup` per iteration.

## Notes

- This skill writes only into the user's project — `product/`, `CLAUDE.md`, `.ee-pm/validate.py`, and (per §5, only with consent) `.mcp.json`. It never writes into the plugin's own directory.
- Re-running is safe: a second run detects the installed block, the existing scaffold, and the §5 `miro-official` registration, and skips rather than overwriting.
- To uninstall: delete the block between the `<!-- BEGIN ee-pm` marker (it carries a version, e.g. `<!-- BEGIN ee-pm v0.7.0 -->`) and `<!-- END ee-pm -->` in `CLAUDE.md`, remove the `miro-official` key from `.mcp.json`, and delete `.ee-pm/`.
