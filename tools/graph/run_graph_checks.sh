#!/bin/bash
#
# Driver script for the jq graph toolkit.
#
# This script automates the process of analyzing the call graph (`reachable.json`)
# and related data (`*.jsonl`). It generates several artifacts in `tmp/` and
# runs a series of checks to validate the toolkit's output.
#
# It runs a primary check for a default or user-specified SRC, and then runs
# checks for a hardcoded list of other interesting functions.
#
# Environment Variables:
#   SRC      - The source address for the primary analysis (default: 004EC950).
#   DEPTH    - The maximum search depth for BFS (default: 20).
#   GRAPH_DB - The path to the call graph JSON (default: reachable.json).
#

set -euo pipefail

# --- Configuration ---
readonly JQ_PATH="tools/graph"
readonly GRAPH_DB=${GRAPH_DB:-reachable.json}
readonly DEFAULT_DEPTH=${DEPTH:-20}

# --- Main Analysis Function ---
run_analysis() {
    local SRC=$1
    local DEPTH=$2

    echo "--- Running Analysis ---"
    echo "SRC      : ${SRC}"
    echo "DEPTH    : ${DEPTH}"
    echo "------------------------"

    if [[ ! -f "$GRAPH_DB" ]]; then
        echo "Error: Graph database '$GRAPH_DB' not found." >&2
        return 1
    fi

    # --- Analysis & Output ---
    echo "[1/3] Running analysis for SRC=${SRC}..."

    # Calculate and display degree information.
    echo "  -> Calculating degrees..."
    local IN_DEGREE=$(jq -f <(cat "${JQ_PATH}/addr_defs.jq" "${JQ_PATH}/graph_edges.jq" "${JQ_PATH}/callers_by_addr.jq") --arg A "${SRC}" "${GRAPH_DB}" | wc -l)
    local OUT_DEGREE=$(jq -f <(cat "${JQ_PATH}/addr_defs.jq" "${JQ_PATH}/graph_edges.jq" "${JQ_PATH}/callees_by_addr.jq") --arg A "${SRC}" "${GRAPH_DB}" | wc -l)
    echo "     In-degree : ${IN_DEGREE}"
    echo "     Out-degree: ${OUT_DEGREE}"

    # Generate analysis files.
    echo "  -> Writing tmp/callees.${SRC}.txt"
    jq -f <(cat "${JQ_PATH}/addr_defs.jq" "${JQ_PATH}/graph_edges.jq" "${JQ_PATH}/callees_by_addr.jq") --arg A "${SRC}" "${GRAPH_DB}" > "tmp/callees.${SRC}.txt"

    echo "  -> Writing tmp/callers.${SRC}.txt"
    jq -f <(cat "${JQ_PATH}/addr_defs.jq" "${JQ_PATH}/graph_edges.jq" "${JQ_PATH}/callers_by_addr.jq") --arg A "${SRC}" "${GRAPH_DB}" > "tmp/callers.${SRC}.txt"

    echo "  -> Writing tmp/layers.${SRC}.txt"
    jq -f <(cat "${JQ_PATH}/addr_defs.jq" "${JQ_PATH}/graph_edges.jq" "${JQ_PATH}/addrs_layers_from.jq") --arg S "${SRC}" --argjson D "${DEPTH}" "${GRAPH_DB}" > "tmp/layers.${SRC}.txt"

    echo "  -> Writing tmp/paths.${SRC}.to_gui.txt"
    if [[ -s "tmp/winlike.in_graph.txt" ]]; then
        jq -f <(cat "${JQ_PATH}/addr_defs.jq" "${JQ_PATH}/graph_edges.jq" "${JQ_PATH}/addrs_bfs_paths.jq") --arg S "${SRC}" --rawfile T "tmp/winlike.in_graph.txt" --argjson D "${DEPTH}" "${GRAPH_DB}" > "tmp/paths.${SRC}.to_gui.txt"
    else
        echo "     (Skipped: no GUI-like targets found in graph)"
        touch "tmp/paths.${SRC}.to_gui.txt"
    fi
    echo "  -> Analysis complete."
    echo

    # --- Validation & Summary ---
    echo "[2/3] Validation and Summary for SRC=${SRC}:"
    echo "---"
    echo "Callees (first 5):"
    head -n 5 "tmp/callees.${SRC}.txt" | sed 's/^/    /' || echo "    (none)"
    echo "---"
    echo "Callers (first 5):"
    head -n 5 "tmp/callers.${SRC}.txt" | sed 's/^/    /' || echo "    (none)"
    echo "---"
    echo "BFS Layers (first 5):"
    head -n 5 "tmp/layers.${SRC}.txt" | sed 's/^/    /' || echo "    (none)"
    echo "---"
    echo "Shortest path(s) to GUI functions (first 5):"
    head -n 5 "tmp/paths.${SRC}.to_gui.txt" | sed 's/^/    /' || echo "    (none)"
    echo "---"
    echo "[3/3] Finished SRC=${SRC}."
}


# --- Script Entry Point ---

# Create tmp directory for artifacts
mkdir -p tmp

# Generate common artifacts that don't depend on SRC
echo "--- Generating Common Artifacts ---"
echo "  -> Generating tmp/winlike.addrs.raw.txt"
jq -f <(cat "${JQ_PATH}/addr_defs.jq" "${JQ_PATH}/winlike_addrs.jq") out.ref.v2.enriched.jsonl functions.with_pseudo.enriched.norm.jsonl > tmp/winlike.addrs.raw.txt

echo "  -> Generating tmp/all_nodes.txt"
jq -f <(cat "${JQ_PATH}/addr_defs.jq" "${JQ_PATH}/graph_edges.jq" <(echo 'edges | .[] | .[0], .[1]')) "${GRAPH_DB}" | sort -u > tmp/all_nodes.txt

echo "  -> Generating tmp/winlike.in_graph.txt"
comm -12 <(sort tmp/winlike.addrs.raw.txt) tmp/all_nodes.txt > tmp/winlike.in_graph.txt
echo "--- Common Artifacts Generated ---"
echo

# Run for the primary target (from env var or default)
run_analysis "${SRC:-004EC950}" "${DEFAULT_DEPTH}"

# Run for the additional hardcoded test cases
echo
echo "--- Running Additional Test Cases for Thread Procs ---"
for s_addr in 0064BC20 00650C50 0066CA60 007A69A0; do
    echo "========================================================"
    run_analysis "$s_addr" "${DEFAULT_DEPTH}"
done
echo "========================================================"

echo
echo "--- All checks complete. ---"