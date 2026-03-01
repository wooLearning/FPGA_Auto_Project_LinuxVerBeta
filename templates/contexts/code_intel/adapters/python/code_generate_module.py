#!/usr/bin/env python3
import sys
from pathlib import Path


def main():
    if len(sys.argv) < 3:
        print("usage: code_generate_module.py <project_dir> <ext[v|sv]>", file=sys.stderr)
        return 2
    proj = Path(sys.argv[1]).resolve()
    ext = sys.argv[2].lower()
    if ext not in {"v", "sv"}:
        ext = "v"
    name = input("Enter Module Name (e.g. MyCounter): ").strip()
    if not name:
        print("[ERROR] Name cannot be empty")
        return 2
    ports_raw = input("Enter Ports (comma separated, e.g. iClk, iRstn, oData [7:0]): ").strip()
    ports = [x.strip() for x in ports_raw.split(",") if x.strip()]
    src_dir = proj / "src"
    src_dir.mkdir(parents=True, exist_ok=True)
    out = src_dir / f"{name}.{ext}"
    if out.exists():
        print(f"[ERROR] File already exists: {out}")
        return 5

    parsed = []
    for p in ports:
        width = ""
        pname = p
        if "[" in p and "]" in p:
            i = p.find("[")
            width = p[i:].strip()
            pname = p[:i].strip()
        low = pname.lower()
        direction = "input"
        if low.startswith("o") or low.endswith("_out"):
            direction = "output"
        elif low.startswith("io"):
            direction = "inout"
        parsed.append((direction, width, pname))

    lines = ["`timescale 1ns / 1ps", "", f"module {name} ("]
    for i, (d, w, n) in enumerate(parsed):
        comma = "," if i < len(parsed)-1 else ""
        dtype = "logic" if ext == "sv" else ("reg" if d == "output" else "")
        lines.append(f"    {d} {dtype} {(w + ' ') if w else ''}{n}{comma}".replace("  ", " ").rstrip())
    lines += [");", "", "    // TODO: implement logic", "", "endmodule", ""]
    out.write_text("\n".join(lines), encoding="utf-8")
    print(str(out))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
