# Asking the PM: numbered rounds

Every ee-pm interview with the PM follows this method: `iteration-setup`'s planning interview,
`story-management`'s questions about a story, `assumption-map`'s questions before a first build,
`framework-setup`'s context interview, and any precondition `workshop-facilitator` has to ask for.

It does not apply to approval gates (approve / edit / reject a breakdown) or to walking flagged
board changes one at a time in an accept mode. Those are decisions on single items, and stay one
at a time.

## Facts are looked up; decisions are asked

A question the repo, a board, the docs or a tool can answer is looked up, never asked: the
iteration's README, the OST, existing stories, the glossary, the personas. Use a subagent when the
lookup is large. Only the questions that depend on a running lookup wait for it.

The PM is asked only what needs their judgment: scope, priority, trade-offs, anything with a
product or customer dimension.

## Ask the frontier, one numbered round at a time

Map the open questions as a design tree: each decision branches into the decisions that hang off
it. The **frontier** is every decision whose prerequisites are already settled. Ask the whole
frontier as one numbered round. A question that depends on another question still open waits for
a later round.

Each question carries a recommendation, worded so "yes" accepts it:

```
**Q1 -- <title>**: <the question, with the options>
Recommendation: <the answer, and the deciding factor>
```

When the artifact uses domain terms (a story, an iteration goal), questions about those terms go
in round 1, so every later question is asked in the settled words. `story-management`'s Domain
terms section says how to check them against `product/glossary.md`.

The PM answers the round by number ("1 yes, 2 no -- X"). Each answer moves the frontier; recompute
it and ask the next round. Ask in plain text, not with a multiple-choice tool: a round can hold
more questions than such a tool allows, and each one needs its recommendation beside it.

## Done means an empty frontier and a confirmed summary

The interview is done when the frontier is empty (every branch visited, nothing silently assumed)
**and** the PM confirms a short summary of the decisions. Write the artifact only after that.
