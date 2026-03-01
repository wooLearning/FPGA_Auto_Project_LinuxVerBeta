#!/usr/bin/env python3
import re
import sys
from pathlib import Path

pat = re.compile(r"(?im)^\s*(?:module|program)\s+(?:(?:automatic|static)\s+)?([A-Za-z_][A-Za-z0-9_$]*)\b")

def extract_top(path: Path) -> str:
    txt = path.read_text(encoding="utf-8", errors="ignore")
    txt = re.sub(r"/\*.*?\*/", " ", txt, flags=re.S)
    txt = re.sub(r"//.*$", " ", txt, flags=re.M)
    m = pat.search(txt)
    return m.group(1) if m else path.stem

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("usage: sim_pick_tb_top.py <tb_file>", file=sys.stderr)
        sys.exit(2)
    p = Path(sys.argv[1]).resolve()
    if not p.exists():
        print("", end="")
        sys.exit(1)
    print(extract_top(p))
