export const meta = {
  name: 'seed-ost',
  description: 'Expand an approved OST seed: one opportunity-writer per node, each file checked, then the board built once the tree is whole',
  whenToUse: 'Called by opportunity-tree seed mode after the PM confirms the tree shape. It cannot ask anything; do not run it directly.',
  phases: [
    { title: 'Write', detail: 'one opportunity-writer per node', model: 'sonnet' },
    { title: 'Check', detail: 'the file on disk matches its stub', model: 'haiku' },
    { title: 'Board', detail: 'board-builder, create mode, only for a whole tree', model: 'sonnet' },
  ],
}

// The skill asks; this cannot. Settling the tree shape with the PM stays in
// opportunity-tree seed mode (step 1). This script does the fan-out, checks
// each file against its stub in code, and builds the board only when every
// node is on disk as planned -- a board for a tree about to be re-planned
// would only need a refresh.

// ── Args ────────────────────────────────────────────────────────────────────
// { stubs: [{ node_type, ref_id, slug, title, parent, persona,
//   evidence_strength, metric, target, timeframe, intent, source_refs }],
//   written?: [ref_id], board?: boolean (default true), notes?: string }
// `written` is for a re-run: the ref_ids an earlier run of this seed already
// wrote and checked. They count as parents; they are not written again.
// out_path is derived here, never passed.
const A = args && typeof args === 'object' ? args : {}
const STUBS = Array.isArray(A.stubs) ? A.stubs : []
const WRITTEN = new Set((Array.isArray(A.written) ? A.written : []).map(String))
const BOARD = A.board !== false
const NOTES = typeof A.notes === 'string' ? A.notes : 'seeded tree, first render'

const EVIDENCE = ['Strong', 'Moderate', 'Weak']
const nonEmpty = (v) => typeof v === 'string' && v.trim() !== ''
const list = (v) => (Array.isArray(v) ? v : nonEmpty(v) ? [v] : []).map(String)
const isOutcome = (s) => s.node_type === 'outcome'
const outPath = (s) => isOutcome(s)
  ? `product/opportunity-solution-tree/outcomes/outcome-${String(s.ref_id).slice(8)}-${s.slug}.md`
  : `product/opportunity-solution-tree/opportunities/opportunity-${String(s.ref_id).slice(4)}-${s.slug}.md`

{
  const problems = []
  if (STUBS.length === 0) problems.push('stubs must be a non-empty array')
  const byId = new Map()
  STUBS.forEach((s, i) => {
    const at = s && s.ref_id ? s.ref_id : `stub ${i + 1}`
    if (!s || typeof s !== 'object') { problems.push(`${at}: not an object`); return }
    if (!['outcome', 'opportunity'].includes(s.node_type)) { problems.push(`${at}: node_type must be outcome or opportunity`); return }
    const shape = isOutcome(s) ? /^OUTCOME-\d{4}$/ : /^OPP-\d{4}$/
    if (!shape.test(String(s.ref_id))) problems.push(`${at}: an ${s.node_type}'s ref_id must be ${isOutcome(s) ? 'OUTCOME-NNNN' : 'OPP-NNNN'}`)
    if (!/^[a-z0-9]+(-[a-z0-9]+)*$/.test(String(s.slug))) problems.push(`${at}: slug must be kebab-case`)
    if (!nonEmpty(s.title)) problems.push(`${at}: title is required`)
    if (!nonEmpty(s.intent)) problems.push(`${at}: intent is required`)
    if (isOutcome(s)) {
      if (s.parent) problems.push(`${at}: an outcome is a root and has no parent`)
      if (!nonEmpty(s.metric)) problems.push(`${at}: metric is required for an outcome`)
      if (!nonEmpty(s.target)) problems.push(`${at}: target is required for an outcome`)
    } else {
      if (!nonEmpty(s.parent)) problems.push(`${at}: parent is required for an opportunity`)
      if (!nonEmpty(s.persona)) problems.push(`${at}: persona is required for an opportunity`)
      if (!EVIDENCE.includes(s.evidence_strength)) problems.push(`${at}: evidence_strength must be one of ${EVIDENCE.join(', ')}`)
    }
    if (byId.has(s.ref_id)) problems.push(`${at}: ref_id repeats stub ${byId.get(s.ref_id).i + 1}`)
    else byId.set(s.ref_id, { s, i })
    if (WRITTEN.has(s.ref_id)) problems.push(`${at}: is also listed in written; a re-run passes a node in one or the other`)
  })
  if (STUBS.length && !STUBS.some(s => s && isOutcome(s)) && WRITTEN.size === 0) problems.push('a seed needs at least one outcome')
  // Seed is a cold start: every parent is in this seed (this run or an earlier
  // one), and every chain ends at an outcome. A written node was checked when
  // its run wrote it, so a chain may end there.
  STUBS.filter(s => s && s.node_type === 'opportunity' && nonEmpty(s.parent)).forEach(s => {
    if (WRITTEN.has(s.parent)) return
    if (!byId.has(s.parent)) { problems.push(`${s.ref_id}: parent ${s.parent} is not in this seed`); return }
    const path = [s.ref_id]
    let cur = byId.get(s.parent).s
    while (cur && !isOutcome(cur) && !WRITTEN.has(cur.parent)) {
      if (path.includes(cur.ref_id)) { problems.push(`${s.ref_id}: parent chain loops (${[...path, cur.ref_id].join(' -> ')})`); return }
      path.push(cur.ref_id)
      cur = byId.has(cur.parent) ? byId.get(cur.parent).s : null
    }
  })
  if (problems.length) return { error: 'the stubs were refused; nothing was written', problems, ok: [], split: [], unresolved: [], failed: [], board: { built: false, reason: 'stubs refused' } }
}

// ── Schemas ─────────────────────────────────────────────────────────────────
const str = { type: 'string' }
const nullable = { type: ['string', 'null'] }
const RECEIPT = {
  type: 'object',
  properties: {
    status: { type: 'string', enum: ['ok', 'failed', 'precondition-unresolved'] },
    node_type: str, ref_id: str, final_title: str, path: str, parent: str, persona: str, evidence: str,
    split_suspected: { type: 'boolean' }, split_reason: str, notes: str,
  },
  required: ['status', 'ref_id', 'path', 'split_suspected', 'notes'],
}
const OBSERVED = {
  type: 'object',
  properties: { exists: { type: 'boolean' }, frontmatter: { type: 'boolean' }, id: nullable, parent: nullable },
  required: ['exists', 'frontmatter', 'id', 'parent'],
}
const BOARD_RECEIPT = {
  type: 'object',
  properties: {
    status: { type: 'string', enum: ['ok', 'failed', 'precondition-unresolved', 'auth-required'] },
    board_id: str, board_url: str, sidecar_path: str,
    shapes_built: { type: 'number' }, connectors_built: { type: 'number' }, notes: str,
  },
  required: ['status', 'notes'],
}

// ── Prompts ─────────────────────────────────────────────────────────────────
function writePrompt(s) {
  const lines = [
    `node_type:   ${s.node_type}`,
    `ref_id:      ${s.ref_id}`,
    `slug:        ${s.slug}`,
    `title:       ${s.title}`,
    `parent:      ${isOutcome(s) ? 'null' : s.parent}`,
    ...(isOutcome(s)
      ? [`metric:      ${s.metric}`, `target:      ${s.target}`, `timeframe:   ${s.timeframe || 'null'}`]
      : [`persona:     ${s.persona}`, `evidence_strength: ${s.evidence_strength}`]),
    `intent:      ${s.intent}`,
    `source_refs: ${list(s.source_refs).join(', ') || 'none'}`,
    `out_path:    ${outPath(s)}`,
  ]
  return `Expand this one approved tree-node stub into one node file, per your instructions.

${lines.join('\n')}

Return your receipt as the structured result. Put a split reason in split_reason only when split_suspected is true.`
}

function checkPrompt(path) {
  return `Read the file ${path}. Read only; change nothing.

Report what is there, exactly as written: whether the file exists, whether it opens with a YAML frontmatter block (--- ... ---), and the values of its frontmatter keys id and parent. Use null for a key that is absent, and null for both when there is no file or no frontmatter. Do not judge whether the values are right.`
}

function boardPrompt() {
  return `Build the opportunity solution tree board, per your instructions.

artifact: opportunity-tree
mode:     create
scope:    product-context
board_id: null
seed:     product/opportunity-solution-tree/
notes:    ${NOTES}

Return your final message as the structured result.`
}

// ── Run ─────────────────────────────────────────────────────────────────────
const outcomes = STUBS.filter(isOutcome).length
log(`${STUBS.length} node(s): ${outcomes} outcome(s), ${STUBS.length - outcomes} opportunit${STUBS.length - outcomes === 1 ? 'y' : 'ies'}`)

const results = await pipeline(
  STUBS,
  (_, s) => agent(writePrompt(s), {
    label: `write:${s.ref_id}`, phase: 'Write',
    agentType: 'ee-pm:opportunity-writer', model: 'sonnet', schema: RECEIPT,
  }),
  async (receipt, s) => {
    if (!receipt || receipt.status !== 'ok') return { receipt, observed: null }
    const observed = await agent(checkPrompt(outPath(s)), {
      label: `check:${s.ref_id}`, phase: 'Check', model: 'haiku', schema: OBSERVED,
    })
    return { receipt, observed }
  },
)

function mismatch(s, r, o) {
  if (r.path !== outPath(s)) return `the receipt names ${r.path}, the stub's path is ${outPath(s)}`
  if (!o) return 'the check returned nothing'
  if (!o.exists) return `no file at ${outPath(s)}`
  if (!o.frontmatter) return 'the file has no frontmatter'
  if (String(o.id) !== String(s.ref_id)) return `id is ${JSON.stringify(o.id)}, the stub says ${s.ref_id}`
  const want = isOutcome(s) ? null : s.parent
  if ((o.parent || null) !== want) return `parent is ${JSON.stringify(o.parent)}, the stub says ${JSON.stringify(want)}`
  return null
}

const out = { ok: [], split: [], unresolved: [], failed: [] }
STUBS.forEach((s, i) => {
  const res = results[i]
  const r = res && res.receipt
  if (!r) { out.failed.push({ ref_id: s.ref_id, reason: 'the worker returned nothing' }); return }
  if (r.status === 'precondition-unresolved') { out.unresolved.push({ ref_id: s.ref_id, reason: r.notes }); return }
  if (r.status === 'failed') { out.failed.push({ ref_id: s.ref_id, reason: r.notes }); return }
  const bad = mismatch(s, r, res.observed)
  if (bad) { out.failed.push({ ref_id: s.ref_id, reason: `written but does not match its stub: ${bad}` }); return }
  out.ok.push(r)
  if (r.split_suspected) out.split.push({ ref_id: s.ref_id, reason: r.split_reason || r.notes })
})
log(`${out.ok.length} ok (${out.split.length} flagged for a split), ${out.unresolved.length} unresolved, ${out.failed.length} failed`)

// The board waits for a settled tree: every node written and checked, none to re-plan.
const whole = out.ok.length === STUBS.length && out.split.length === 0
if (!BOARD) return { ...out, board: { built: false, reason: 'board: false was passed' } }
if (!whole) {
  const reason = `the tree is not settled (${STUBS.length - out.ok.length} not ok, ${out.split.length} flagged for a split)`
  log(`board: skipped -- ${reason}`)
  return { ...out, board: { built: false, reason } }
}

phase('Board')
const b = await agent(boardPrompt(), {
  label: 'board:create', phase: 'Board',
  agentType: 'ee-pm:board-builder', model: 'sonnet', schema: BOARD_RECEIPT,
})
if (!b) return { ...out, board: { built: false, reason: 'board-builder returned nothing' } }
log(`board: ${b.status}${b.board_url ? ` -- ${b.board_url}` : ''}`)
return { ...out, board: { built: b.status === 'ok', ...b } }
