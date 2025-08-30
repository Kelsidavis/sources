# Part of the jq graph toolkit
#
# Finds all direct callees for a given address.

edges as $edges
| to_addr($A) as $target
| $edges
| map(select(.[0] == $target) | .[1])
| unique
| .[]