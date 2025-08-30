# Part of the jq graph toolkit
#
# Finds all direct callers for a given address.

edges as $edges
| to_addr($A) as $target
| $edges
| map(select(.[1] == $target) | .[0])
| unique
| .[]