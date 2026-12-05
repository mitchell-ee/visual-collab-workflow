#!/usr/bin/env python3
"""ee-pm data checks — the `setup` §7.3 table, as code.

Usage:
    python3 validate.py [PROJECT_ROOT] [--text] [--list-checks]

Reads `product/` under PROJECT_ROOT (default: the current directory) and
prints one verdict per check as JSON:

    {"root": "...", "ok": false,
     "checks": [{"check": "Personas", "status": "pass" | "fail" | "skip",
                 "needs_pm": false,
                 "problems": [{"file": "product/...", "problem": "..."}]}]}

Exit status: 0 when no check fails, 1 when any check fails, 2 on bad usage.

`skip` means the project has none of that artifact type — skipping is not
failing. `needs_pm` marks checks whose fix is a judgment (which solution owns
an assumption, whether a story is really a risk); the script reports, it
never fixes anything.

Standard library only, so it runs in CI with nothing installed. `setup` copies
it into each project as `.ee-pm/validate.py`; the copy matches the version the
project is stamped at.

Each check's name must equal a row of the §7.3 table in
`skills/setup/SKILL.md`. `tests/check_validate_drift.py` in the ee-pm repo
holds the two together.
"""

import json
import os
import re
import sys

PRIORITY_RE = re.compile(r"^P[0-3]$")
LEGACY_PRIORITIES = {"critical", "high", "medium", "low"}
STORY_TYPES = {"bug", "feature", "spike", "ops", "refactor", "doc"}
ASSUMPTION_TYPES = {"desirability", "viability", "feasibility", "usability", "ethical"}
STORY_ID_RE = re.compile(r"^([a-z0-9][a-z0-9-]*:)?STORY-\d{4}$")
STORY_FILE_RE = re.compile(r"^story-\d{4}-[a-z0-9-]+\.md$")
REF_PREFIXES = "OUTCOME|OPP|SOL|ASSUMPTION|STORY|ACTIVITY|EPIC|TASK"
TWO_DIGIT_REF_RE = re.compile(r"(?<![\w-])(%s)-\d{2}(?!\d)" % REF_PREFIXES)
REF_RE = re.compile(r"(?<![\w-])(%s)-(\d+)(?!\d)" % REF_PREFIXES)
# A metadata field restated as a prose header: **Priority**: P1, **Priority:** P1
PROSE_FIELD_RE = re.compile(
    r"^\s*\*\*(Story ID|ID|Priority|Status|Type|Size|Iteration)(:)?\*\*\s*(?(2)|:)",
    re.IGNORECASE,
)
ANY_PROSE_HEADER_RE = re.compile(r"^\s*\*\*[A-Z][\w /-]*(:\*\*|\*\*\s*:)")


# ── Reading files ────────────────────────────────────────────────────────────

def read(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        return f.read()


def split_frontmatter(text):
    """Return (fields, body). fields is None when the file has no frontmatter.

    Flat `key: value` lines only — every ee-pm frontmatter key the checks read
    is a scalar or an inline list. Nested blocks (prototype_refs) are ignored.
    """
    lines = text.splitlines()
    if not lines or lines[0].strip() != "---":
        return None, text
    for end in range(1, len(lines)):
        if lines[end].strip() == "---":
            break
    else:
        return None, text
    fields = {}
    for line in lines[1:end]:
        if not line or line[0] in " \t#-":
            continue
        m = re.match(r"^([A-Za-z_][\w-]*)\s*:\s*(.*)$", line)
        if not m:
            continue
        value = re.sub(r"\s+#.*$", "", m.group(2)).strip()
        if len(value) >= 2 and value[0] == value[-1] and value[0] in "'\"":
            value = value[1:-1]
        fields[m.group(1)] = value
    return fields, "\n".join(lines[end + 1:])


def tables(text):
    """Yield (header_cells, rows) for each markdown table; rows are cell lists."""
    header, rows = None, []
    for line in text.splitlines() + [""]:
        s = line.strip()
        if s.startswith("|") and s.endswith("|"):
            cells = [c.strip().replace("\\|", "|")
                     for c in re.split(r"(?<!\\)\|", s[1:-1])]
            if header is None:
                header = cells
            elif all(re.fullmatch(r":?-+:?", c) for c in cells if c):
                continue
            else:
                rows.append(cells)
        else:
            if header is not None:
                yield header, rows
            header, rows = None, []


def plain(cell):
    """Strip markdown emphasis, code ticks and link syntax from a table cell."""
    cell = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", cell)
    return re.sub(r"[*`]", "", cell).strip()


def column(header, *names):
    wanted = {n.lower() for n in names}
    for i, h in enumerate(header):
        if plain(h).lower() in wanted:
            return i
    return None


# ── The project ──────────────────────────────────────────────────────────────

class Project:
    def __init__(self, root):
        self.root = os.path.abspath(root)
        self.product = os.path.join(self.root, "product")
        self._cache = {}

    def rel(self, path):
        return os.path.relpath(path, self.root)

    def walk(self, suffix=".md"):
        for dirpath, dirnames, filenames in os.walk(self.product):
            dirnames[:] = sorted(d for d in dirnames if not d.startswith("."))
            for name in sorted(filenames):
                if name.endswith(suffix):
                    yield os.path.join(dirpath, name)

    def glob(self, *parts):
        """Files under product/ matching a path of literal or '*' segments."""
        found = [self.product]
        for part in parts:
            nxt = []
            for base in found:
                if not os.path.isdir(base):
                    continue
                for name in sorted(os.listdir(base)):
                    if part == "*" or re.fullmatch(part, name):
                        nxt.append(os.path.join(base, name))
            found = nxt
        return [f for f in found if os.path.isfile(f)]

    def parsed(self, path):
        if path not in self._cache:
            self._cache[path] = split_frontmatter(read(path))
        return self._cache[path]

    @property
    def stories(self):
        return self.glob("iterations", "*", "stories", r"story-.*\.md")

    @property
    def activities(self):
        return self.glob("iterations", "*", "story-maps", "activities", r"activity-.*\.md")

    @property
    def assumptions(self):
        return self.glob("assumptions", r"assumption-.*\.md")

    def ost(self, folder):
        """folder: outcomes, opportunities or solutions."""
        return self.glob("opportunity-solution-tree", folder, r".*\.md")

    @property
    def backlog(self):
        path = os.path.join(self.product, "backlog.md")
        return path if os.path.isfile(path) else None

    def ids(self, files):
        out = {}
        for f in files:
            fields, _ = self.parsed(f)
            if fields and fields.get("id"):
                out[fields["id"]] = f
        return out


# ── Checks ───────────────────────────────────────────────────────────────────
# Each returns None to skip (no artifacts of that type), or a list of
# (file, problem) pairs — empty means pass.

CHECKS = []


def check(name, needs_pm=False):
    def register(fn):
        CHECKS.append((name, needs_pm, fn))
        return fn
    return register


def frontmatter_shape(p, files, required):
    if not files:
        return None
    problems = []
    for f in files:
        fields, body = p.parsed(f)
        if fields is None:
            problems.append((f, "no frontmatter — metadata is in prose headers or missing"))
            continue
        missing = [k for k in required if not fields.get(k)]
        if missing:
            problems.append((f, "frontmatter lacks " + ", ".join(missing)))
    return problems


@check("Personas")
def personas(p):
    files = p.glob("personas", r".*\.md")
    files = [f for f in files if os.path.basename(f).lower() != "readme.md"]
    return frontmatter_shape(p, files, ["type", "slug", "name"])


@check("Artifact IDs")
def artifact_ids(p):
    if not os.path.isdir(p.product):
        return None
    problems = []
    for dirpath, dirnames, filenames in os.walk(p.product):
        dirnames[:] = [d for d in dirnames if not d.startswith(".")]
        for name in dirnames + filenames:
            if TWO_DIGIT_REF_RE.search(name.upper()):
                problems.append((os.path.join(dirpath, name), "2-digit ref-id in the name"))
    for f in p.walk():
        for n, line in enumerate(read(f).splitlines(), 1):
            m = TWO_DIGIT_REF_RE.search(line)
            if m:
                problems.append((f, "line %d: 2-digit ref-id %s" % (n, m.group(0))))
                break
    return problems


@check("Miro sidecars")
def miro_sidecars(p):
    files = list(p.walk(suffix="miro-metadata.json"))
    if not files:
        return None
    problems = []
    for f in files:
        try:
            data = json.loads(read(f))
        except ValueError as e:
            problems.append((f, "not valid JSON: %s" % e))
            continue
        keys = []
        nodes = data.get("nodes")
        if isinstance(nodes, dict):
            keys += list(nodes)
        elif isinstance(nodes, list):
            keys += [n.get("ref_id", "") for n in nodes if isinstance(n, dict)]
        connectors = data.get("connectors")
        if isinstance(connectors, dict):
            keys += list(connectors)
        bad = sorted({m.group(0) for k in keys for m in REF_RE.finditer(str(k))
                      if len(m.group(2)) != 4})
        if bad:
            problems.append((f, "ref-ids not 4 digits wide: " + ", ".join(bad[:5])))
    return problems


@check("Priority fields")
def priority_fields(p):
    field_re = re.compile(r"^\s*(\*\*)?priority(\*\*)?\s*:\s*(\*\*)?\s*:?\s*([A-Za-z0-9]+)", re.I)
    files = list(p.walk())
    if not files:
        return None
    problems = []
    for f in files:
        for n, line in enumerate(read(f).splitlines(), 1):
            m = field_re.match(line)
            if m and m.group(4).lower() in LEGACY_PRIORITIES:
                problems.append((f, "line %d: priority %s is not on the P0-P3 scale" % (n, m.group(4))))
    return problems


@check("Priority table cells")
def priority_cells(p):
    problems, saw_table = [], False
    for f in p.walk():
        for header, rows in tables(read(f)):
            i = column(header, "priority", "pri")
            if i is None:
                continue
            saw_table = True
            for row in rows:
                if i < len(row) and plain(row[i]).lower() in LEGACY_PRIORITIES:
                    problems.append((f, "Priority cell %r in row %r" % (plain(row[i]), plain(row[0]))))
    return problems if saw_table else None


@check("Story frontmatter")
def story_frontmatter(p):
    return frontmatter_shape(p, p.stories + p.activities, ["id"])


@check("Story ID format")
def story_id_format(p):
    if not p.stories and not p.backlog:
        return None
    problems = []
    for f in p.stories:
        if not STORY_FILE_RE.match(os.path.basename(f)):
            problems.append((f, "filename does not match story-NNNN-slug.md"))
        fields, _ = p.parsed(f)
        if fields and fields.get("id") and not STORY_ID_RE.match(fields["id"]):
            problems.append((f, "id %r does not match STORY-NNNN" % fields["id"]))
    if p.backlog:
        for header, rows in tables(read(p.backlog)):
            i = column(header, "id")
            if i is None:
                continue
            for row in rows:
                if i < len(row) and not STORY_ID_RE.match(plain(row[i])):
                    problems.append((p.backlog, "backlog ID %r does not match STORY-NNNN" % plain(row[i])))
    return problems


@check("Story type vocabulary")
def story_types(p):
    if not p.stories:
        return None
    problems = []
    for f in p.stories:
        fields, _ = p.parsed(f)
        t = (fields or {}).get("type")
        if t is not None and t not in STORY_TYPES:
            problems.append((f, "type %r is not one of %s" % (t, "/".join(sorted(STORY_TYPES)))))
    return problems


@check("Index/frontmatter agreement")
def index_agreement(p):
    if not p.backlog or not p.stories:
        return None
    by_id = p.ids(p.stories)
    pairs = [("type", "type"), ("pri", "priority"), ("priority", "priority"),
             ("size", "size"), ("assignee", "assignee"), ("status", "status")]
    problems = []
    for header, rows in tables(read(p.backlog)):
        i = column(header, "id")
        if i is None:
            continue
        cols = [(column(header, h), key) for h, key in pairs]
        cols = [(c, key) for c, key in cols if c is not None]
        for row in rows:
            if i >= len(row):
                continue
            sid = plain(row[i])
            story = by_id.get(sid)
            if story is None:
                problems.append((p.backlog, "%s has no story file with that id" % sid))
                continue
            fields, _ = p.parsed(story)
            for c, key in cols:
                cell = plain(row[c]) if c < len(row) else ""
                value = (fields or {}).get(key, "")
                if cell.lower() != value.lower():
                    problems.append((p.backlog, "%s %s: backlog says %r, story says %r"
                                     % (sid, key, cell[:60], value)))
    return problems


@check("Field duplication")
def field_duplication(p):
    if not p.stories:
        return None
    problems = []
    for f in p.stories:
        fields, body = p.parsed(f)
        if fields is None:
            continue  # Story frontmatter reports it
        for n, line in enumerate(body.splitlines(), 1):
            m = PROSE_FIELD_RE.match(line)
            if m:
                problems.append((f, "restates %s as a prose header below the frontmatter" % m.group(1)))
                break
    return problems


@check("One backlog")
def one_backlog(p):
    if not os.path.isdir(p.product):
        return None
    canonical = p.backlog
    return [(f, "a second backlog file; research is type: spike in product/backlog.md")
            for f in p.walk() if "backlog" in os.path.basename(f).lower() and f != canonical
            and "/iterations/" not in f.replace(os.sep, "/")]


@check("Backlog holds no detail")
def backlog_no_detail(p):
    if not p.backlog:
        return None
    text = read(p.backlog)
    problems = []
    for n, line in enumerate(text.splitlines(), 1):
        if re.match(r"^\s*[-*]?\s*\*{0,2}(Given|When|Then)\*{0,2}\s", line):
            problems.append((p.backlog, "line %d: acceptance criteria in the index" % n))
            break
    for n, line in enumerate(text.splitlines(), 1):
        if re.match(r"^#{2,6}\s.*\bSTORY-\d{4}\b", line):
            problems.append((p.backlog, "line %d: a prose section about items — detail belongs in the story files" % n))
            break
    for header, rows in tables(text):
        i, s = column(header, "id"), column(header, "status")
        if i is None or s is None:
            continue
        for row in rows:
            if s < len(row) and len(plain(row[s]).split()) > 3:
                problems.append((p.backlog, "%s Status cell holds prose: %r"
                                 % (plain(row[i]), plain(row[s])[:60])))
    return problems


@check("Assumption frontmatter")
def assumption_frontmatter(p):
    return frontmatter_shape(p, p.assumptions, ["id"])


@check("Assumption parent solution", needs_pm=True)
def assumption_parent(p):
    if not p.assumptions:
        return None
    solutions = p.ids(p.ost("solutions"))
    problems = []
    for f in p.assumptions:
        fields, _ = p.parsed(f)
        if fields is None:
            continue
        sol = fields.get("solution", "")
        if not re.fullmatch(r"SOL-\d{4}", sol):
            problems.append((f, "solution: is %r, not a SOL-NNNN" % sol))
        elif sol not in solutions:
            problems.append((f, "solution: %s has no solution file" % sol))
    return problems


@check("Assumption type vocabulary")
def assumption_types(p):
    if not p.assumptions:
        return None
    problems = []
    for f in p.assumptions:
        fields, _ = p.parsed(f)
        t = (fields or {}).get("type")
        if fields is not None and t not in ASSUMPTION_TYPES:
            problems.append((f, "type %r is not one of %s" % (t, "/".join(sorted(ASSUMPTION_TYPES)))))
    return problems


@check("`relates_to` resolves")
def relates_to(p):
    if not p.assumptions:
        return None
    known = set(p.ids(p.stories)) | set(p.ids(p.activities))
    problems = []
    for f in p.assumptions:
        target = (p.parsed(f)[0] or {}).get("relates_to")
        if target and target not in known:
            problems.append((f, "relates_to: %s names no story or activity" % target))
    return problems


@check("Risks are not stories", needs_pm=True)
def risks_not_stories(p):
    if not p.stories:
        return None
    problems = []
    for f in p.stories:
        fields, body = p.parsed(f)
        if fields is None:
            continue
        has_ac = re.search(r"\b(Given|When|Then)\b", body)
        if not fields.get("size") and not has_ac:
            problems.append((f, "no acceptance criteria and no size — is this an assumption?"))
    return problems


@check("OST frontmatter")
def ost_frontmatter(p):
    files = p.ost("outcomes") + p.ost("opportunities") + p.ost("solutions")
    return frontmatter_shape(p, files, ["id"])


@check("One parent key")
def one_parent_key(p):
    files = p.ost("opportunities") + p.ost("solutions")
    if not files:
        return None
    problems = []
    for f in files:
        fields, _ = p.parsed(f)
        for key in ("parent_outcome", "parent_opportunity"):
            if fields and key in fields:
                problems.append((f, "carries %s: — use one parent:" % key))
    return problems


@check("OST parents resolve", needs_pm=True)
def ost_parents(p):
    outcomes, opps, sols = p.ost("outcomes"), p.ost("opportunities"), p.ost("solutions")
    if not (outcomes or opps or sols):
        return None
    known = set(p.ids(outcomes)) | set(p.ids(opps))
    problems = []
    for f in outcomes:
        if (p.parsed(f)[0] or {}).get("parent"):
            problems.append((f, "an outcome has a parent:; outcomes are roots"))
    for f in opps + sols:
        fields, _ = p.parsed(f)
        if fields is None:
            continue
        parent = fields.get("parent")
        if not parent:
            problems.append((f, "no parent:"))
        elif parent not in known:
            problems.append((f, "parent: %s names no outcome or opportunity" % parent))
    return problems


@check("Solutions attach to leaves")
def solutions_on_leaves(p):
    sols = p.ost("solutions")
    if not sols:
        return None
    parents_of_opps = {(p.parsed(f)[0] or {}).get("parent") for f in p.ost("opportunities")}
    problems = []
    for f in sols:
        parent = (p.parsed(f)[0] or {}).get("parent")
        if parent and parent in parents_of_opps:
            problems.append((f, "parent: %s has child opportunities — solutions attach to leaves" % parent))
    return problems


# ── Running ──────────────────────────────────────────────────────────────────

def run(root):
    p = Project(root)
    results = []
    for name, needs_pm, fn in CHECKS:
        found = fn(p)
        if found is None:
            status, problems = "skip", []
        else:
            status = "fail" if found else "pass"
            problems = [{"file": p.rel(f), "problem": msg} for f, msg in found]
        results.append({"check": name, "status": status, "needs_pm": needs_pm,
                        "problems": problems})
    return {"root": p.root, "ok": all(r["status"] != "fail" for r in results),
            "checks": results}


def as_text(report):
    out = []
    for r in report["checks"]:
        mark = {"pass": "PASS", "fail": "FAIL", "skip": "skip"}[r["status"]]
        out.append("%s  %s%s" % (mark, r["check"], "  (needs the PM)" if r["needs_pm"] and r["problems"] else ""))
        for prob in r["problems"]:
            out.append("        %s: %s" % (prob["file"], prob["problem"]))
    out.append("")
    out.append("OK" if report["ok"] else "FAILED")
    return "\n".join(out)


def main(argv):
    args = [a for a in argv if not a.startswith("--")]
    flags = {a for a in argv if a.startswith("--")}
    unknown = flags - {"--text", "--list-checks"}
    if unknown or len(args) > 1:
        sys.stderr.write(__doc__)
        return 2
    if "--list-checks" in flags:
        print("\n".join(name for name, _, _ in CHECKS))
        return 0
    root = args[0] if args else "."
    if not os.path.isdir(os.path.join(root, "product")):
        sys.stderr.write("no product/ directory under %s\n" % os.path.abspath(root))
        return 2
    report = run(root)
    print(as_text(report) if "--text" in flags else json.dumps(report, indent=2))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
