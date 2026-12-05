export const meta = {
  name: 'seed-stories',
  description: 'Expand an approved story breakdown: one story-writer per stub, each file checked against its stub',
  whenToUse: 'Called by story-management Mode 4 (seed) after the PM approves the breakdown. It cannot ask anything; do not run it directly.',
  phases: [
    { title: 'Write', detail: 'one story-writer per stub', model: 'sonnet' },
    { title: 'Check', detail: 'the file on disk matches its stub', model: 'haiku' },
  ],
}

// The skill asks; this cannot. Plan and approval stay in story-management
// Mode 4 (steps 7-8b). This script does the fan-out and checks what each
// worker claims against the file it wrote: a receipt is the worker's own
// account, so code compares it with what is on disk.

// ── Args ────────────────────────────────────────────────────────────────────
// { iteration, template, granularity, stubs: [{ story_id, slug, title,
//   personas, activity, priority, type, assignee, epic, intent, source_refs }] }
// out_path is derived here, never passed, so it cannot disagree with the id.
const A = args && typeof args === 'object' ? args : {}
const ITERATION = A.iteration
const TEMPLATE = A.template
const GRANULARITY = A.granularity
const STUBS = Array.isArray(A.stubs) ? A.stubs : []

const PRIORITIES = ['P0', 'P1', 'P2', 'P3']
const TYPES = ['bug', 'feature', 'spike', 'ops', 'refactor', 'doc']
const ASSIGNEES = ['ai', 'human', 'either']
const nonEmpty = (v) => typeof v === 'string' && v.trim() !== ''
const list = (v) => (Array.isArray(v) ? v : nonEmpty(v) ? [v] : []).map(String)
const outPath = (s) => `product/iterations/${ITERATION}/stories/story-${String(s.story_id).slice(6)}-${s.slug}.md`

{
  const problems = []
  if (!/^\d{4}-\d{2}-\d{2}-[a-z0-9]+(-[a-z0-9]+)*$/.test(String(ITERATION))) problems.push(`iteration must be YYYY-MM-DD-slug, got ${JSON.stringify(ITERATION)}`)
  if (!['llm-dev', 'human-dev'].includes(TEMPLATE)) problems.push(`template must be llm-dev or human-dev, got ${JSON.stringify(TEMPLATE)}`)
  if (!['fine', 'standard', 'coarse'].includes(GRANULARITY)) problems.push(`granularity must be fine, standard or coarse, got ${JSON.stringify(GRANULARITY)}`)
  if (STUBS.length === 0) problems.push('stubs must be a non-empty array')
  const seen = new Map()
  STUBS.forEach((s, i) => {
    const at = s && s.story_id ? s.story_id : `stub ${i + 1}`
    if (!s || typeof s !== 'object') { problems.push(`${at}: not an object`); return }
    if (!/^STORY-\d{4}$/.test(String(s.story_id))) problems.push(`${at}: story_id must be STORY-NNNN`)
    if (!/^[a-z0-9]+(-[a-z0-9]+)*$/.test(String(s.slug))) problems.push(`${at}: slug must be kebab-case`)
    if (!nonEmpty(s.title)) problems.push(`${at}: title is required`)
    if (!nonEmpty(s.intent)) problems.push(`${at}: intent is required`)
    if (list(s.personas).length === 0) problems.push(`${at}: personas is required`)
    if (!PRIORITIES.includes(s.priority)) problems.push(`${at}: priority must be one of ${PRIORITIES.join(', ')}`)
    if (!TYPES.includes(s.type)) problems.push(`${at}: type must be one of ${TYPES.join(', ')}`)
    if (!ASSIGNEES.includes(s.assignee)) problems.push(`${at}: assignee must be one of ${ASSIGNEES.join(', ')}`)
    // A repeated id would have two workers race on one file, or one id name two stories.
    const id = String(s.story_id).toUpperCase()
    if (seen.has(id)) problems.push(`${at}: story_id repeats stub ${seen.get(id) + 1}`)
    else seen.set(id, i)
  })
  if (problems.length) return { error: 'the stubs were refused; nothing was written', problems, ok: [], split: [], terms: [], unresolved: [], failed: [] }
}

// ── Schemas ─────────────────────────────────────────────────────────────────
const str = { type: 'string' }
const RECEIPT = {
  type: 'object',
  properties: {
    status: { type: 'string', enum: ['ok', 'failed', 'precondition-unresolved'] },
    story_id: str, final_title: str, path: str, personas: str, activity: str,
    priority: str, size: str, type: str, assignee: str,
    ac_count: { type: 'number' },
    split_suspected: { type: 'boolean' }, split_reason: str, notes: str,
    glossary_flags: { type: 'array', items: str },
  },
  required: ['status', 'story_id', 'path', 'split_suspected', 'notes'],
}
const nullable = { type: ['string', 'null'] }
const OBSERVED = {
  type: 'object',
  properties: {
    exists: { type: 'boolean' }, frontmatter: { type: 'boolean' },
    id: nullable, iteration: nullable, priority: nullable, type: nullable, assignee: nullable,
  },
  required: ['exists', 'frontmatter', 'id', 'iteration', 'priority', 'type', 'assignee'],
}

// ── Prompts ─────────────────────────────────────────────────────────────────
function writePrompt(s) {
  return `Expand this one approved stub into one story file, per your instructions.

story_id:    ${s.story_id}
slug:        ${s.slug}
title:       ${s.title}
personas:    ${list(s.personas).join(', ')}
activity:    ${s.activity || 'unassigned'}
priority:    ${s.priority}
type:        ${s.type}
assignee:    ${s.assignee}
epic:        ${s.epic || 'null'}
intent:      ${s.intent}
source_refs: ${list(s.source_refs).join(', ') || 'none'}
template:    ${TEMPLATE}
granularity: ${GRANULARITY}
iteration:   ${ITERATION}
out_path:    ${outPath(s)}

Return your receipt as the structured result. Put a split reason in split_reason only when split_suspected is true. List in glossary_flags each domain term you used that product/glossary.md contradicts, lacks, or leaves vague (one line each, naming the term); leave it empty when there is no glossary or nothing to flag.`
}

function checkPrompt(path) {
  return `Read the file ${path}. Read only; change nothing.

Report what is there, exactly as written: whether the file exists, whether it opens with a YAML frontmatter block (--- ... ---), and the values of its frontmatter keys id, iteration, priority, type and assignee. Use null for a key that is absent, and null for every key when there is no file or no frontmatter. Do not judge whether the values are right.`
}

// ── Run ─────────────────────────────────────────────────────────────────────
log(`${STUBS.length} stub(s) for ${ITERATION}, template ${TEMPLATE}, granularity ${GRANULARITY}`)

const results = await pipeline(
  STUBS,
  (_, s) => agent(writePrompt(s), {
    label: `write:${s.story_id}`, phase: 'Write',
    agentType: 'ee-pm:story-writer', model: 'sonnet', schema: RECEIPT,
  }),
  async (receipt, s) => {
    if (!receipt || receipt.status !== 'ok') return { receipt, observed: null }
    const observed = await agent(checkPrompt(outPath(s)), {
      label: `check:${s.story_id}`, phase: 'Check', model: 'haiku', schema: OBSERVED,
    })
    return { receipt, observed }
  },
)

// Code, not an agent, decides whether the file matches the stub.
function mismatch(s, r, o) {
  if (r.path !== outPath(s)) return `the receipt names ${r.path}, the stub's path is ${outPath(s)}`
  if (!o) return 'the check returned nothing'
  if (!o.exists) return `no file at ${outPath(s)}`
  if (!o.frontmatter) return 'the file has no frontmatter'
  const want = { id: String(s.story_id).toUpperCase(), iteration: ITERATION, priority: s.priority, type: s.type, assignee: s.assignee }
  const off = Object.keys(want).filter(k => String(o[k]) !== String(want[k]))
  return off.length ? off.map(k => `${k} is ${JSON.stringify(o[k])}, the stub says ${JSON.stringify(want[k])}`).join('; ') : null
}

const out = { ok: [], split: [], terms: [], unresolved: [], failed: [] }
STUBS.forEach((s, i) => {
  const res = results[i]
  const r = res && res.receipt
  if (!r) { out.failed.push({ story_id: s.story_id, reason: 'the worker returned nothing' }); return }
  if (r.status === 'precondition-unresolved') { out.unresolved.push({ story_id: s.story_id, reason: r.notes }); return }
  if (r.status === 'failed') { out.failed.push({ story_id: s.story_id, reason: r.notes }); return }
  const bad = mismatch(s, r, res.observed)
  if (bad) { out.failed.push({ story_id: s.story_id, reason: `written but does not match its stub: ${bad}` }); return }
  out.ok.push(r)
  // A split is still a good file; whether to split it is the PM's call.
  if (r.split_suspected) out.split.push({ story_id: s.story_id, reason: r.split_reason || r.notes })
  // Term questions are the PM's; the worker reports them and never edits the glossary.
  const flags = Array.isArray(r.glossary_flags) ? r.glossary_flags.filter(nonEmpty) : []
  if (flags.length) out.terms.push({ story_id: s.story_id, flags })
})

log(`${out.ok.length} ok (${out.split.length} flagged for a split, ${out.terms.length} with term questions), ${out.unresolved.length} unresolved, ${out.failed.length} failed`)
return out
