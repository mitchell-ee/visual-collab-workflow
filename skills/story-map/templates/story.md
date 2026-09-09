---
id: STORY-{NNNN}
title: {Story Title}
iteration: {iteration-slug}
priority: P0 | P1 | P2 | P3
status: Draft | Ready | In Progress | Built | Done
personas: [{persona-slug}]        # more than one if the story spans actors
labels: [{activity-slug}]
# optional:
# type: bug | feature | spike | ops | refactor | doc   (omit for feature)
# size: XS | S | M | L | XL
# assignee: ai | human | either
# epic: epic-{NNNN}-{slug}
---

# User Story: {Story Title}

## User Story
As a {Persona},
I want to {capability},
So that {outcome}.

## Source
**Synthesis Reference**: `product/iterations/{iteration-slug}/synthesis.md`
**User Need**: {need title}
**Supporting Evidence**:
- {quote or reference}
- {quote or reference}

## Design Reference
**Screenshots**:
- `product/iterations/{iteration-slug}/prototypes/{screen}/{file}.png`

**Design Notes**:
- {brief design notes}

## Acceptance Criteria

### Functional Scenarios

**Scenario 1: {Name}**
- **Given** {precondition}
- **When** {action}
- **Then** {outcome}
- **And** {additional assertion}

### Non-Functional Requirements
- [ ] Performance: {requirement}
- [ ] Security: {requirement}
- [ ] Accessibility: {requirement}
- [ ] Usability: {requirement}

### Quality Checklist
- [ ] {item}
- [ ] {item}

## Technical Notes
- {note}

## Open Questions
- {question}

## Estimate
**Confidence**: High | Medium | Low

*(Size itself is `size:` in frontmatter — not repeated here.)*

**Reasoning**: {one-line reason}

## Dependencies
- {dependency}
