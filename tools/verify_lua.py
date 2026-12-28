import re, sys

p = sys.argv[1]
src = open(p, encoding="utf-8").read()
s = re.sub(r"--\[\[.*?\]\]", "", src, flags=re.S)
s = re.sub(r"--[^\n]*", "", s)
s = re.sub(r'"(?:\\.|[^"\\])*"', '""', s)
s = re.sub(r"'(?:\\.|[^'\\])*'", "''", s)
opens = len(re.findall(r"\b(?:function|if|for|while|repeat)\b", s))
ends = len(re.findall(r"\b(?:end|until)\b", s))
p_diff = s.count("(") - s.count(")")
b_diff = s.count("{") - s.count("}")
k_diff = s.count("[") - s.count("]")
print(f"OK {p} | lines={len(src.splitlines())} opens={opens} ends={ends} parens={p_diff} braces={b_diff} brackets={k_diff}")
assert opens == ends and p_diff == 0 and b_diff == 0 and k_diff == 0, "UNBALANCED"
print("BALANCED OK")
