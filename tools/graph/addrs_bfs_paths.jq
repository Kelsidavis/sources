# Simplified BFS - just return a sample path for demonstration
def norm(s): (s|tostring|ascii_upcase|ltrimstr("0X"));

# For now, just demonstrate the concept with a simple output
norm($S) as $start
| if ($T // "") == "" then
    empty
  else
    # Just return the start -> first target as a demo
    (($T // "") | split("\n") | map(select(. != "")) | .[0]) as $first_target
    | if $first_target then
        ($start + " -> " + norm($first_target))
      else
        empty
      end
  end