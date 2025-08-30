
# Part of the jq graph toolkit
#
# Defines a function `edges` that reads a graph and outputs a normalized list of edges.
# Each edge is represented as a two-element array: [SRC_ADDR, DST_ADDR].
# - Handles edges in both array form (["SRC", "DST"]) and object form ({"src":...}).
# - Normalizes all addresses using the helpers in addr_defs.jq.

def edges:
  G
  | .edges
  | map(
      if type == "array" and length == 2 then [to_addr(.[0]), to_addr(.[1])]
      elif type == "object" and has("src") and has("dst") then [to_addr(.src), to_addr(.dst)]
      else empty
      end
    );
