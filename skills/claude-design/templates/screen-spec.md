---
screen: {screen-slug}
persona: {persona-slug}          # resolves to product/personas/{persona-slug}.md
surface: web app | mobile web | native | marketing page
solution: SOL-{NNNN}
stories: [STORY-{NNNN}, STORY-{NNNN}]
# exactly one of the following two, decided in brief mode Step 0:
baseline_screen: product/screens/{file}.md            # this prototype EXTENDS that screen
# adjacent_existing_screen: product/screens/{file}.md # this is a NEW screen; that one is context
---

# {Screen name}

> The imported output is authoritative. Once this screen has been through a
> round-trip, the design spec engineering reads is the output README under
> `prototypes/{screen}/`, not this file. This spec is the *input* artifact —
> what was asked for, not what was built.

## What it does

{1-2 sentence description.}

## Baseline — what exists today

{What the `baseline_screen` / `adjacent_existing_screen` already does, and what
stays unchanged. This is what keeps the design rendering new work in context
instead of redesigning the whole screen. Delete this section only if the feature
genuinely has no existing neighbour.}

## Key elements

- {element 1, with brand/UX intent}
- {element 2}

## States

- {empty — name and describe}
- {loading}
- {error}
- {success}

## Constraints

- {accessibility}
- {brand}
- {technical}

## Variations

{Decided in brief mode Step 1, before briefing — never left silent.}

{Either: the dimensions that admit real alternatives (what leads the screen, how
state is surfaced, whether a thing is one step or two), and what to vary across
them. Or: `none — {reason}`, when the screen is specified tightly enough that no
two designs of it would differ meaningfully.}

## Acceptance criteria

{Pulled from the stories listed in frontmatter. These are what the AC checklist
back-reference checks off, one line each.}

- {criterion}
- {criterion}
