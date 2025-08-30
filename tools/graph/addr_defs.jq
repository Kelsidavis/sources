
# Part of the jq graph toolkit
#
# Defines reusable address normalization helpers.
# - norm(s):   Uppercase, no "0x" prefix.
# - to_addr(s): Extracts hex address from common formats like FUN_004EC950.
# - G:         Safely unwraps the top-level graph object if it's in an array.

# Normalize a hex string to uppercase without "0x" prefix.
def norm(s): (s|tostring|ascii_upcase|ltrimstr("0X"));

# Robustly extract and normalize an address from a string.
# Handles names like "FUN_004EC950" or plain hex strings.
def to_addr(s): 
  (s|tostring) as $t | 
  (try ($t|match("([0-9A-F]{6,8})"; "i")|.captures[0].string) catch $t) | 
  norm(.);

# Safely get the main graph object, whether the input is a raw object
# or an array like `[ { "nodes": ..., "edges": ... } ]`.
def G:
  if type == "array" then
    if length > 0 and (.[0]|type) == "object" then .[0] else . end
  else . end;
