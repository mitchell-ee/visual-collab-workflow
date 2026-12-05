# Product Backlog

**Last Updated**: [YYYY-MM-DD]

## Overview

Master index of all stories that have been created but not yet built. Stories are added when
`story-management` creates them and removed once they are built and released.

## Backlog

| ID | Title | Type | Pri | Size | Assignee | Status | Iteration |
|----|-------|------|-----|------|----------|--------|-----------|
| STORY-NNNN | [Story title] | [bug/feature/spike/ops/refactor/doc] | [P0-P3] | [XS-XL] | [ai/human/either] | [Draft/Ready/In Progress/Built/Done] | [iteration-name] |
| STORY-NNNN | [Story title] | [bug/feature/spike/ops/refactor/doc] | [P0-P3] | [XS-XL] | [ai/human/either] | [Draft/Ready/In Progress/Built/Done] | [iteration-name] |

---

## Field definitions

Every column mirrors a field in the story's frontmatter. **The story file is authoritative** — if
a row and a story disagree, the story wins and the row is stale. Do not restate the definitions
here; they live in one place each:

| Column | Defined in |
|---|---|
| `ID` | [`story-management/reference/story-numbering.md`](../../story-management/reference/story-numbering.md) — `STORY-NNNN` for **every** type; no `RESEARCH-`/`SETUP-` prefixes |
| `Type` | [`story-management`](../../story-management/SKILL.md) — `bug` \| `feature` \| `spike` \| `ops` \| `refactor` \| `doc`; what the work *produces*. A risk is **not** a story type — it is an assumption |
| `Pri` | [`story-management/reference/priority-scale.md`](../../story-management/reference/priority-scale.md) — P0–P3, the MoSCoW mapping, and the story-map swim lanes |
| `Size` | [`story-management`](../../story-management/SKILL.md) — XS–XL sizing guidelines |
| `Assignee` | [`story-management`](../../story-management/SKILL.md) — `ai` \| `human` \| `either`; a *constraint* on who can do the work, not a preference |
| `Status` | [`story-management`](../../story-management/SKILL.md) — Draft \| Ready \| In Progress \| Built \| Done. The status word alone: closing notes, dates and PR links go in the story file |

---

## Notes

- Stories enter the backlog when created and leave it when built and released.
- Full story details (acceptance criteria, estimates, etc.) live in the story files.
- Iteration reflects where discovery/specification happened, not when it will be built.
- **Research is not a separate backlog.** An open question needing investigation is `type: spike`
  in this list — it has a priority, an owner, and a definition of done like anything else. A
  project holding a second `research-backlog.md` has two things to keep prioritized against each
  other, and no way to see them in one order.
