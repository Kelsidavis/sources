# tools/graph — Call-graph & decomp toolkit (README)

This folder contains a small, composable toolkit for exploring your recovered binary’s call graph, cross-referencing it with decompiled pseudocode, and zeroing in on GUI/driver/thread flows. Everything is built out of `jq` so it’s fast, scriptable, and easy to extend.

---

## Prereqs

* **jq ≥ 1.7** (tested with 1.7.1)
* bash, coreutils (`sort`, `uniq`, `awk`, `head`, `column`)
* Your graph & function dumps in repo root:

  * `reachable.json` — the **call graph** (see “Data contracts” below)
  * `out.ref.v2.enriched.jsonl` — per-function **names + pseudocode**
  * `functions.with_pseudo.enriched.norm.jsonl` — optional second corpus

> Tip: if your `reachable.json` is wrapped (e.g., `[{edges:...}]`), the scripts auto-unwrap.

---

## What’s in here

### Data contracts (inputs)

* **reachable.json**

  * `edges`: either `["SRC","DST"]` pairs **or** `{src:"…",dst:"…"}`
  * `node_names`: **array** (index→label) or **object** (id→label)
  * All addresses may be `0x`-prefixed or plain; case varies — we normalize.

* \***.jsonl** (function corpora)

  * one JSON object per line, typically with:

    * `addr` (hex) and/or `name` (e.g., `FUN_004ec950`)
    * `pseudocode` and/or `llm_output` (decompiled text)

### Scripts & jq modules (this folder)

* `addr_defs.jq`
  Helpers: `norm()` (uppercase, strip `0x`), `to_addr()` (robust hex extraction from strings).

* `graph_edges.jq`
  Turns `reachable.json.edges` into a uniform stream of normalized pairs.

* `callers_by_addr.jq`
  `--arg A <ADDR>` → unique, sorted list of **callers** of A.

* `callees_by_addr.jq`
  `--arg A <ADDR>` → unique, sorted list of **callees** A calls.

* `addrs_layers_from.jq`
  BFS frontier sizes from a source.
  `--arg S <ADDR> --arg D <DEPTH>` → lines `depth<TAB>size`.

* `addrs_bfs_paths.jq`
  Shortest paths from a source to **any** address in a target set.
  `--arg S <ADDR> --rawfile T <targets.txt> --arg D <DEPTH>`
  Emits `ADDR -> ADDR -> …` (one path per line).

* `winlike_addrs.jq`
  Scans your function JSONL(s) and emits addresses that look Win32/GUI-ish
  (RegisterClass/CreateWindow/Message loop/etc.). Use as BFS targets.

* `addr_label.jq`
  Pretty-labels an `ADDR -> ADDR -> …` path using `node_names`/function names.

* `run_graph_checks.sh`
  Glue: builds GUI target list, runs degree/layer checks, finds shortest paths, and writes artifacts to `out/`.

---

## Quickstart

```bash
# 0) From repo root, make an output dir
mkdir -p out tmp

# 1) Build GUI-ish target list from your function JSONL
jq -r -f tools/graph/winlike_addrs.jq out.ref.v2.enriched.jsonl \
  | sort -u > tmp/winlike.in_graph.txt

# 2) Inspect a known function (example: main_loop 004EC950)
jq -r --arg A 004EC950 -f tools/graph/callees_by_addr.jq reachable.json | sort -u
jq -r --arg A 004EC950 -f tools/graph/callers_by_addr.jq reachable.json | sort -u

# 3) BFS layers (frontier sizes) from 004EC950 out to depth 12
jq -r --arg S 004EC950 --arg D 12 -f tools/graph/addrs_layers_from.jq reachable.json \
  | column -t > out/layers.004EC950.tsv

# 4) Shortest paths from 004EC950 to any GUI target (depth cap 12)
jq -r --arg S 004EC950 --rawfile T tmp/winlike.in_graph.txt --arg D 12 \
  -f tools/graph/addrs_bfs_paths.jq reachable.json \
  > out/paths.004EC950.to_gui.txt

# 5) Pretty-label the first path
head -n1 out/paths.004EC950.to_gui.txt \
  | jq -R -r -f tools/graph/addr_label.jq reachable.json
```

Or just:

```bash
# Full integrated run (respects SRC & DEPTH if set)
SRC=004EC950 DEPTH=12 tools/graph/run_graph_checks.sh
```

Artifacts land in `out/`:

* `callers.<ADDR>.txt`, `callees.<ADDR>.txt`
* `layers.<ADDR>.tsv`
* `paths.<ADDR>.to_gui.txt` (+ `paths.<ADDR>.labeled.txt` if labeling step is enabled)
* `tmp/winlike.in_graph.txt` (GUI targets)

---

## Common tasks (copy/paste)

* **All functions that reference GUI/Win32 APIs** (raw scan):

```bash
jq -r -f tools/graph/winlike_addrs.jq out.ref.v2.enriched.jsonl | sort -u
```

* **Callees & callers**:

```bash
jq -r --arg A 00650C50 -f tools/graph/callees_by_addr.jq reachable.json | sort -u
jq -r --arg A 00650C50 -f tools/graph/callers_by_addr.jq reachable.json | sort -u
```

* **Find shortest path(s) from a thread proc to GUI**:

```bash
for S in 0064BC20 00650C50 0066CA60 007A69A0; do
  echo "== $S =="
  jq -r --arg S "$S" --rawfile T tmp/winlike.in_graph.txt --arg D 16 \
    -f tools/graph/addrs_bfs_paths.jq reachable.json | head
done
```

* **Label any address** from `node_names`:

```bash
jq -r '.node_names["004EC950"] // .node_names[ "004EC950" ]' reachable.json
# (Handles object form; if array, adapt to index your id.)
```

---

## Using with recovered source (`recovered_proj/`) & Wine

Once you’ve identified a fix target (e.g., a thread proc that reaches a bad GUI call), you can iterate under Wine:

```bash
# Build (example with MinGW cross)
cd recovered_proj
make clean && make        # or your build system

# Run under Wine with logs
WINEDEBUG=+loaddll,+seh,+relay,-all wine ./YourApp.exe 2> logs/wine-relay.txt

# Attach debugger when it crashes/hangs
winedbg --gdb ./YourApp.exe
# then from gdb:  break *0x004EC950   (or your function start)
```

Tip: use `paths.*.to_gui.txt` to pick stable hook points for instrumentation/logging.

---

## Troubleshooting

* **“Cannot index array with string …”**
  Your `reachable.json` could be wrapped (e.g., `[ { edges:…, node_names:… } ]`).
  All jq scripts try to unwrap automatically, but if you run ad-hoc jq, add:

```jq
def G: if type=="array" then .[0] else . end;  G.edges …
```

* **No callers/callees returned**
  Ensure addresses are **uppercase hex without `0x`**. All helpers normalize, but if you do one-off jq filters, apply `ascii_upcase|ltrimstr("0X")`.

* **Empty GUI target list**
  The `winlike_addrs.jq` regex might be too strict for your dump. Open it and add patterns (e.g., Direct3D/OpenGL exports, custom UI).

* **Paths not found**
  Increase `--arg D <DEPTH>` (it’s a cap). Also confirm your targets exist **in the graph**, not just in JSONL files.

* **Quoting issues** (bash vs jq regex)
  Keep the jq scripts in files (as we do) rather than one-liners; shell escaping is the usual culprit.

---

## Extending the toolkit

* Add new detectors (e.g., networking, file I/O) by cloning `winlike_addrs.jq` and changing the regex.
* Add a **filter stage** that intersects discovered targets with the actual graph (`graph_edges.jq`).
* Add “**sinks**” (e.g., `CreateFileA`, `DeviceIoControl`) and run path finding from suspected entrypoints.

---

## Appendix: File inventory (quick reference)

**JSON/JSONL inputs**

* `reachable.json` — call graph (`edges`, `node_names`)
* `out.ref.v2.enriched.jsonl` — main decompiled corpus
* `functions.with_pseudo.enriched.norm.jsonl` — secondary corpus

**Graph tools (this folder)**

* `addr_defs.jq`, `graph_edges.jq`
* `callers_by_addr.jq`, `callees_by_addr.jq`
* `addrs_layers_from.jq`, `addrs_bfs_paths.jq`
* `winlike_addrs.jq`, `addr_label.jq`
* `run_graph_checks.sh`

**Artifacts (generated)**

* `out/callees.<ADDR>.txt`, `out/callers.<ADDR>.txt`
* `out/layers.<ADDR>.tsv`
* `out/paths.<ADDR>.to_gui.txt` (+ labeled variants)
* `tmp/winlike.in_graph.txt`


