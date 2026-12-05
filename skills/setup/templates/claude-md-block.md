<!-- BEGIN ee-pm v{{VERSION}} -->
# EE PM Workflow (`ee-pm`)

This project uses the `ee-pm` plugin for AI-assisted, human-led product management. Skills are
invoked as `/ee-pm:<skill>`. Start from the router for the phase you are in:
`workshop-facilitator`, `discovery`, `story-shaping` or `prototyping`.

## Schema version: check before touching `product/`

The marker above records the schema version this project's artifacts are written in. Before
reading or writing anything under `product/`, every ee-pm skill except `setup`:

1. Reads the version from the marker. No version means `0.5.0`. A `validated` date after it is
   not part of the version.
2. Compares it with `version` in `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json`, which ships
   with the plugin, not in this project.
3. If the project is older, stops: names both versions and tells the PM to run `/ee-pm:setup`.

An updated plugin writing new-convention data into old-convention files corrupts them quietly;
stopping is the point.

## Where artifacts live

- `product/`: durable context: `personas/{slug}.md`, `glossary.md`, `backlog.md`,
  `assumptions/`, `opportunity-solution-tree/`, `assumption-maps/`, `design-principles.md`.
  Create what your practice produces.
- `product/iterations/{YYYY-MM-DD-slug}/`: per-iteration work (interviews, synthesis, stories,
  story maps, prototypes, decisions).
- Check the data with `python3 .ee-pm/validate.py --text`.

## Design system

If this project has one, record its rules path and any linked Claude Design project in this
file, **outside** this block (`setup` rewrites the block on upgrade). The prototyping skills use
it for UI decisions, and ask before improvising anything it does not cover.
<!-- END ee-pm -->
