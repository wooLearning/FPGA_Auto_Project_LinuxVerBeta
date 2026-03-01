#!/usr/bin/env python3
import re
import sys
from pathlib import Path

PORT_CHAR_WIDTH = 7
MODULE_CHAR_WIDTH = 11
SHAPE_SCALE = 1.0


def text_w(text: str, cw: int) -> int:
    return int(len(text or "") * cw)


def dynamic_box_width(module: str, inputs, outputs) -> int:
    all_ports = inputs + outputs
    max_port = max([text_w(p, PORT_CHAR_WIDTH) for p in all_ports], default=0)
    module_w = text_w(module, MODULE_CHAR_WIDTH)
    req = max(max_port + 32, module_w + 24)
    return max(260, min(700, req))


def strip_comments(txt: str) -> str:
    txt = re.sub(r"/\*.*?\*/", "", txt, flags=re.S)
    txt = re.sub(r"//.*$", "", txt, flags=re.M)
    return txt


def parse_module_ports(vfile: Path):
    raw = vfile.read_text(encoding="utf-8", errors="ignore")
    c = strip_comments(raw)
    mm = re.search(r"module\s+(\w+)\s*[\(#]", c)
    if not mm:
      raise RuntimeError(f"Could not find module declaration in {vfile}")
    module = mm.group(1)
    ins, outs = [], []
    for line in c.splitlines():
      s = line.strip()
      mi = re.search(r"^\s*input\s+(?:wire\s+)?(?:reg\s+)?(?:\[[\d:]+\]\s+)?(\w+)", s)
      if mi:
        n = mi.group(1)
        mw = re.search(r"\[(\d+):(\d+)\]", s)
        if mw:
          n += f" [{mw.group(1)}:{mw.group(2)}]"
        ins.append(n)
      mo = re.search(r"^\s*output\s+(?:wire\s+)?(?:reg\s+)?(?:\[[\d:]+\]\s+)?(\w+)", s)
      if mo:
        n = mo.group(1)
        mw = re.search(r"\[(\d+):(\d+)\]", s)
        if mw:
          n += f" [{mw.group(1)}:{mw.group(2)}]"
        outs.append(n)
    return module, ins, outs


def generate(module, ins, outs, out_svg: Path):
    port_spacing = 25
    max_ports = max(len(ins), len(outs))
    box_h = int(max(150, max_ports * port_spacing + 80) * SHAPE_SCALE)
    arrow_len = max(24, round(80 * 0.4))
    ah_len = max(4, round(arrow_len * 0.22))
    ah_half = max(2, round(ah_len * 0.5))

    box_x, box_y = 150, 50
    box_w = int(dynamic_box_width(module, ins, outs) * SHAPE_SCALE)
    svg_w = max(560, box_x + box_w + arrow_len + 80)
    module_y = box_y + box_h - 30

    s = []
    s.append(f'<svg xmlns="http://www.w3.org/2000/svg" width="{svg_w}" height="{box_h + 100}">')
    s.append("<style>text{font-family:Arial,sans-serif;font-size:14px;fill:black}.module-name{font-size:18px;font-weight:bold;text-anchor:middle}.port-label{font-size:12px}.box{fill:white;stroke:black;stroke-width:2}.wire{stroke:black;stroke-width:2;fill:none}.arrow{fill:black}</style>")
    s.append(f'<rect class="box" x="{box_x}" y="{box_y}" width="{box_w}" height="{box_h}"/>')
    s.append(f'<text class="module-name" x="{box_x + box_w/2}" y="{module_y}">{module}</text>')

    y = box_y + 40
    for p in ins:
      s.append(f'<line class="wire" x1="{box_x-arrow_len}" y1="{y}" x2="{box_x}" y2="{y}"/>')
      s.append(f'<polygon class="arrow" points="{box_x-ah_len},{y-ah_half} {box_x},{y} {box_x-ah_len},{y+ah_half}"/>')
      s.append(f'<text class="port-label" x="{box_x+10}" y="{y+4}">{p}</text>')
      y += port_spacing

    y = box_y + 40
    for p in outs:
      xs, xe = box_x + box_w, box_x + box_w + arrow_len
      s.append(f'<line class="wire" x1="{xs}" y1="{y}" x2="{xe}" y2="{y}"/>')
      s.append(f'<polygon class="arrow" points="{xe-ah_len},{y-ah_half} {xe},{y} {xe-ah_len},{y+ah_half}"/>')
      s.append(f'<text class="port-label" text-anchor="end" x="{box_x + box_w - 10}" y="{y+4}">{p}</text>')
      y += port_spacing

    s.append("</svg>")
    out_svg.parent.mkdir(parents=True, exist_ok=True)
    out_svg.write_text("\n".join(s), encoding="utf-8")


def main():
    if len(sys.argv) != 3:
      print("usage: code_generate_simple_svg.py <verilog_file> <output_svg>", file=sys.stderr)
      return 2
    vf = Path(sys.argv[1]).resolve()
    out = Path(sys.argv[2]).resolve()
    module, ins, outs = parse_module_ports(vf)
    generate(module, ins, outs, out)
    print(f"[SUCCESS] Generated simple module diagram: {out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
