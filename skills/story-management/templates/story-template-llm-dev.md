---
name: LLM Developer
description: Streamlined stories with high-level acceptance criteria. Best for LLM-assisted development where the AI infers implementation details from context.
---

> **The frontmatter above describes this template, not your story.** Do not copy it. A story
> file begins with the block below, and carries no other frontmatter.

---

```yaml
---
id: STORY-NNNN            # STORY-NNNN for every type — no RESEARCH-/SETUP- prefixes
title: [Story title]
iteration: [iteration-name]
priority: P0 | P1 | P2 | P3
size: XS | S | M | L | XL
status: Draft | Ready | In Progress | Built | Done
type: bug | feature | spike | ops | refactor | doc
assignee: ai | human | either
labels: [[persona-name], [feature-area], llm-dev]
# optional:
# epic: epic-NNNN-slug
# solution: SOL-NNNN
# opportunity: OPP-NNNN
# prototype_refs:
#   - prototypes/[file].png
---
```

Field definitions live in [`story-management/SKILL.md`](../SKILL.md) and
[`reference/story-numbering.md`](../reference/story-numbering.md) — one definition each, never
restated in a story.

**These fields appear in frontmatter only.** Do not also write them as prose headers under the
title: a second copy is a third thing to keep in sync (frontmatter, backlog row, prose) and the
prose is the copy that rots, because a field update naturally touches frontmatter and forgets it.

---

# User Story: [Story Title]

## User Story
As a [general persona - e.g., "Conference Attendee", "Conference Organizer"],
I want to [action],
So that [benefit/outcome].

## Context
[Why this matters - business driver, user need, or pain point being addressed. 1-2 sentences.]

## Source
**Discovery Cycle**: [e.g., 2025-11-12-mvp]
**Synthesis Reference**: [Path to synthesis document(s)]
**User Need**: [The JTBD this addresses]
**Supporting Evidence**: [Role descriptions from synthesis, not specific names]

## Design Reference
*(Include this section if design artifacts exist)*

**Screenshots**:
- [Path to relevant screenshot, e.g., `product/iterations/2025-11-12-mvp/prototypes/welcome/01-welcome-screen.png`]
- [Additional screenshots as needed]

**Design Notes**:
[High-level description of key UI elements, user flow, or interaction patterns visible in screenshots. Focus on what the user experiences, not implementation details.]

## Acceptance Criteria

### Functional Scenarios

**Scenario 1: [Primary Happy Path]**
- **Given** [initial context/precondition]
- **When** [user action occurs]
- **Then** [expected outcome from user perspective]
- **And** [additional outcome if needed]

**Scenario 2: [Alternative Path or Key Variation]**
- **Given** [initial context]
- **When** [different action or condition]
- **Then** [expected behavior]

**Scenario 3: [Error or Edge Case - if relevant]**
- **Given** [edge condition]
- **When** [action occurs]
- **Then** [expected error handling or graceful degradation]
- **And** [user feedback provided]

### Non-Functional Requirements
- [ ] Performance: [High-level requirement, e.g., "Responds quickly to user input"]
- [ ] Accessibility: [High-level requirement, e.g., "Keyboard navigable, screen reader friendly"]
- [ ] Mobile: [If applicable, e.g., "Works well on phone screens"]
- [ ] Usability: [User experience requirement, e.g., "Clear feedback when actions complete"]

### Quality Checklist
- [ ] User experience matches design intent
- [ ] All acceptance criteria scenarios work as described
- [ ] Accessible to users with disabilities
- [ ] Works across common browsers and devices
- [ ] [Additional quality criteria specific to this story]

## Open Questions
[Any uncertainties that need resolution during implementation. These are decision points for the LLM or developer to resolve based on context and best practices.]

## Dependencies
[Other stories or capabilities that must exist for this story to be built]

## Estimate
**Confidence**: [High/Medium/Low]

**Reasoning**: [Brief explanation of size estimate and any factors affecting confidence]

*(Size itself is `size:` in frontmatter — not repeated here.)*

## Metadata
**Created**: [YYYY-MM-DD]
**Last Updated**: [YYYY-MM-DD]
**Build Date**: [YYYY-MM-DD - populated when status changes to Built]
