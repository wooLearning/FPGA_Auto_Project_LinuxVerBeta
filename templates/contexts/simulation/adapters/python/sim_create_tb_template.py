#!/usr/bin/env python3
import re
import sys
from pathlib import Path

MOD_RE = re.compile(r"module\s+(?:automatic\s+|static\s+)?([A-Za-z_][A-Za-z0-9_$]*)\s*(#\s*\(.*?\))?\s*\((.*?)\);", re.S)
PORT_RE = re.compile(r"\b(input|output|inout)\b\s*(?:wire|reg|logic)?\s*(\[[^\]]+\])?\s*([A-Za-z_][A-Za-z0-9_$]*)")

def parse_module(src: Path):
    txt = src.read_text(encoding="utf-8", errors="ignore")
    txt = re.sub(r"/\*.*?\*/", " ", txt, flags=re.S)
    txt = re.sub(r"//.*$", " ", txt, flags=re.M)
    m = MOD_RE.search(txt)
    if not m:
        return src.stem, []
    name, ports_blob = m.group(1), m.group(3)
    ports = []
    for part in ports_blob.split(","):
        mm = PORT_RE.search(part)
        if mm:
            ports.append((mm.group(1), mm.group(2) or "", mm.group(3)))
    return name, ports

def main():
    if len(sys.argv) < 4:
        print("usage: sim_create_tb_template.py <project_dir> <src_file> <ext[v|sv]>", file=sys.stderr)
        return 2
    proj = Path(sys.argv[1]).resolve()
    src = Path(sys.argv[2]).resolve()
    ext = sys.argv[3].lower()
    if ext not in {"v", "sv"}:
        ext = "v"
    mod, ports = parse_module(src)
    tb_dir = proj / "tb"
    tb_dir.mkdir(parents=True, exist_ok=True)
    out = tb_dir / f"tb_{mod}.{ext}"
    if out.exists():
      print(f"[ERROR] Already exists: {out}")
      return 5
    clk = next((p[2] for p in ports if p[2].lower() in {"clk","iclk","iclk100m"}), "iClk")
    rst = next((p[2] for p in ports if "rst" in p[2].lower()), "iRstn")
    lines = ["`timescale 1ns/1ps", "", f"module tb_{mod};", ""]
    for d, w, n in ports:
        t = "logic" if ext == "sv" else ("reg" if d == "input" else "wire")
        lines.append(f"  {t} {w+' ' if w else ''}{n};")
    lines += ["", f"  {mod} dut (" ]
    for i, (_, _, n) in enumerate(ports):
        comma = "," if i < len(ports)-1 else ""
        lines.append(f"    .{n}({n}){comma}")
    lines += ["  );", "", f"  initial {clk} = 0;", f"  always #5 {clk} = ~{clk};", "", "  initial begin"]
    lines += [f"    {rst} = 0;", "    #20;", f"    {rst} = 1;", "    #1000;", "    $finish;", "  end", "", "endmodule", ""]
    out.write_text("\n".join(lines), encoding="utf-8")
    print(str(out))
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
