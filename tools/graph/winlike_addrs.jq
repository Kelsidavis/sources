# Part of the jq graph toolkit
#
# Scans JSONL files for functions that appear to be GUI-related based on keywords.

# Regex for common Win32 GUI/message loop function names/types.
def win_regex: "Register(Class(Ex)?)|Create(Window(Ex)?|Dialog(Param)?(A|W)?)|(Show|Update)Window|(Peek|Get|Dispatch|Translate)(Message|Accelerator)|Def(Window|Dlg)Proc(A|W)?|Post(Quit)?Message|DialogBox(Param)?|EndDialog|MsgWaitForMultipleObjects(Ex)?|GetQueueStatus|WM_[A-Z_]+";

[
  inputs |
  try (
    (
      .addr // 
      (try (.name | match("(?i)(?:FUN|SUB|LOC)_([0-9a-f]{6,8})") | .captures[0].string) catch null)
    ) as $addr_str
    | if $addr_str then
        ((.llm_output // "") + "\n" + (.pseudocode // "")) as $text
        | if ($text | test(win_regex; "i")) then
            to_addr($addr_str)
          else
            empty
          end
      else
        empty
      end
  ) catch empty
] | unique | sort | .[]