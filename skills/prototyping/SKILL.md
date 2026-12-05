---
name: prototyping
description: Router skill for per-screen prototypes round-tripped between repo specs and an external prototyping surface (Claude Design primary; Magic Patterns stretch). Loads into the main thread's context when the user frames the request as prototyping work — briefing a tool, ingesting handoff output, refreshing a prototype after spec changes — rather than calling a specific capability skill.
---

# Prototyping (router skill)

Provides visual confirmation of stories. Takes per-screen specs from `product/iterations/<slug>/prototypes/` and runs them through an external prototyping surface, then ingests the surface's handoff back into the repo. Same four-piece pattern as the Miro skills (brief → external work → handoff → absorb), but without an MCP round-trip — the human moves bits between Claude Code and the prototyping surface manually. (Publishing the *design system* those prototypes are built from is tool-driven and belongs to `/design-sync`; see Surfaces.)

These are instructions loaded into the main thread's context. The main thread follows this routing guide; it does not run as a separate subagent.

## Surfaces

- **Primary: Claude Design** (`claude-design` skill). Feature prototypes on claude.ai/design, briefed from the repo and imported back over the `mcp__claude-design__*` tools. Binds the product's design system at project creation, when it has one. Falls back to CD's "Handoff to Claude Code" or zip download where those tools are unavailable.
- **Prerequisite, not a prototyping surface: `/design-sync`** (built-in Claude Code skill, not in this repo). Publishes the *design system itself* to a claude.ai/design design-system project via the `DesignSync` tool. Run it from the design-system repo before briefing if the library has changed. Neither skill below reimplements it.
- **Stretch: Magic Patterns** (`magic-patterns` skill). Programmatic / API-driven specialty tool. Used only as second-path comparison to demonstrate the pattern generalizes across surfaces. Do not invoke unless explicitly asked for the comparison run.

## The loop

```
ENTRY
──────────────────────────
  Inputs: per-screen specs at product/iterations/<slug>/prototypes/<screen>.md
          and the chosen surface (CD by default)

PROTOTYPING (one cycle per surface)
──────────────────────────
  1. Brief the surface              skill writes the per-screen spec for handoff
  2. (External work)                human runs the surface; PM iterates on prototype
  3. Ingest handoff                 skill absorbs CD handoff / Magic Patterns export
                                    into product/iterations/<slug>/prototypes/<screen>/
  4. Refresh on spec change         re-brief surface with updated spec; re-ingest

EXIT (hand back to story-shaping)
──────────────────────────
  5. Fold into stories              hand back to story-management Mode 4 (align) with
                                    prototypes/ as a source — attaches prototype_refs,
                                    refines AC, and proposes NEW stories for flows the
                                    design surfaced that no story covers. Writes to
                                    stories/ directly; no board step required.
```

The prototype loop is a requirement-surfacing activity like story-mapping — its findings land in the canonical story files via step 5, not by detouring through a board sticky. Refresh the story map from the files afterward only if the board still needs to be current.

## Worker spawns

None. The `claude-design` and `magic-patterns` skills run inline in the main thread's context. The feature-prototype loop is MCP-driven, but its calls are few and sequential — create a project, write a brief, read files back — with no transcript-scale ingestion and no board-diffing pass that would warrant a backgrounded worker.

## Phase routing table

| User intent | Phase | Skill to invoke |
|---|---|---|
| "Prototype these screens" / "brief Claude Design for X" | Brief (primary) | `claude-design` |
| "Refresh the prototype after the spec changed" | Refresh (primary) | `claude-design` |
| "Import the Claude Design handoff back into the repo" | Ingest (primary) | `claude-design` |
| "Fold the prototype back into the stories" / "did the design surface new stories?" | Fold into stories (exit) | `story-management` (Mode 4, align) |
| "Run the same prototype through Magic Patterns for comparison" | Stretch comparison | `magic-patterns` |

## Rules

1. **Claude Design is the primary surface.** Default there unless the user explicitly asks for Magic Patterns.
2. **If the product has a design system, reference it for every UI decision.** Load its rules/tokens directory (or a design-guidelines doc — the path is recorded in `CLAUDE.md`) before authoring per-screen specs or making color/typography/spacing choices. CD ingests the design system at project creation; Claude Code uses the locally available rules. When the product has no design system, say so plainly in the brief and let the prototyping surface make UI choices — do not invent a design system to fill the gap.
3. **Specs live in the repo,** prototypes are external. The repo is the source of truth for intent; the surface is the source of truth for visual output until ingested.
4. **Ingest before re-briefing.** If the surface has produced output that hasn't been absorbed, ingest first so the next brief reflects the converged state.
5. **Magic Patterns only on explicit request.** It exists as comparison evidence for the "lowest-level capable tool" point; it is not part of the default loop.
6. **Preconditions are caller-passed.** Iteration slug, target screen list, chosen surface, and any human-in-the-loop choices must be resolved before following this skill. If a required precondition is missing, look it up if the repo or a board can answer it; otherwise ask the PM, never guess a default. Ask every missing one at once, as a numbered round with a recommendation on each (`${CLAUDE_PLUGIN_ROOT}/reference/asking-the-pm.md`).
7. **Surface skills run inline; no worker delegation.** `claude-design` and `magic-patterns` are skills invoked directly by the main thread — there is no equivalent of `board-builder` here, because the prototyping loop's tool calls are few and sequential rather than a bulk board diff.
8. **Never hand-roll design-system publishing.** Building, converting, validating, or uploading a component library to claude.ai/design belongs to `/design-sync`. If prototyping work stalls because the design-system project is missing or stale, run that skill from the design-system repo — do not improvise the upload from here.

## Handoff payload

Schema: `agents/README.md` § "Cross-agent handoff payload".

**Consumes** (from `story-shaping` or interactive thread):
- `iteration_slug`, `scope`
- `artifacts.prototype_specs_dir` (or specific per-screen spec paths in `next_action`)
- Choice of surface (`claude-design` default; `magic-patterns` only on explicit request)

**Emits** (back to `story-shaping` or caller):
- `artifacts.ingested_handoff_dirs` — one entry per screen ingested

No `boards.*` fields apply (no Miro board behind this surface).

## What this skill does NOT route to

- Story writing or AC refinement — hand off to `story-shaping`.
- Discovery work — hand off to `discovery`.
- **Design-system publishing — route to `/design-sync`,** not to anything here.
- Judging the design. `claude-design` drives the file round-trip programmatically, but whether a screen works is the PM's call — made by opening the project, not by a tool call.
- Improvised UI when the design system's coverage is unclear — ask before deviating from the design system.

## Related resources

- `CLAUDE.md` — the design system's rules entrypoints and component-selection order, if the product has one.
- `agents/README.md` — why prototyping is its own router (and the fallback collapse path if legibility forces three).
- `skills/claude-design/SKILL.md` — primary surface.
- `skills/magic-patterns/SKILL.md` — stretch comparison surface.
- the design system's rules/tokens directory, at the path recorded in `CLAUDE.md` (omit when the product has none).
