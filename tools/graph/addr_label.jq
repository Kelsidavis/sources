# tools/graph/addr_label.jq  
# Usage: echo "addr1 -> addr2" | jq -r --argjson graph "$(cat reachable.json)" -f tools/graph/addr_label.jq
def norm(s): (s|tostring|ascii_upcase|ltrimstr("0X"));
def lookup(addr): $graph.node_names[addr] // addr;

# Process path like "A -> B -> C"
split(" -> ") | map(norm(.)) | map(lookup(.)) | join(" -> ")