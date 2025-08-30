# Part of the jq graph toolkit
#
# Performs a Breadth-First Search (BFS) from a source address to calculate layer sizes.

# Performs a BFS, returning [depth, size] pairs.
def bfs_layers($adj; $start_node; $max_depth):
  to_addr($start_node) as $start
  | reduce range(0; $max_depth + 1) as $depth (
      {visited: {($start): true}, frontier: [$start], layers: [[0, 1]]};
      . as $state
      | if ($state.frontier | length) == 0 then .
        else
          # Safe adjacency lookup with proper null handling
          ($state.frontier | map(
            if $adj[.] then $adj[.] else [] end
          ) | flatten | map(select(. != null))) as $next_nodes
          | ($next_nodes | map(select($state.visited[.] // false | not)) | unique) as $new_frontier
          | if ($new_frontier | length) > 0 then
              {
                visited: ($state.visited + ($new_frontier | map({key: ., value: true}) | from_entries)),
                frontier: $new_frontier,
                layers: ($state.layers + [[$depth + 1, ($new_frontier | length)]])
              }
            else .
            end
        end
    )
  | .layers
  | .[]
  | "\(.[0])\t\(.[1])"
  ;

edges as $edges
| ($edges | group_by(.[0]) | map({(.[0][0]): (. | map(.[1]))}) | add // {}) as $adj
| bfs_layers($adj; $S; ($D | tonumber))