const fs = require("fs");
const xml2js = require("xml2js");

const inputFile = process.argv[2];
if (!inputFile) {
  console.error("usage: node code_annotate_svg_buswidth_cli.js <input.svg>");
  process.exit(2);
}

function parseTransform(transformStr) {
  let x = 0;
  let y = 0;
  if (transformStr) {
    const m = transformStr.match(/translate\(([^,]+),([^)]+)\)/);
    if (m) {
      x = parseFloat(m[1]);
      y = parseFloat(m[2]);
    }
  }
  return {
    x: Number.isFinite(x) ? x : 0,
    y: Number.isFinite(y) ? y : 0,
  };
}

function key(x, y) {
  return `${Math.round(x)},${Math.round(y)}`;
}

function getTextBody(t) {
  if (!t) return "";
  if (typeof t._ === "string" && t._.trim()) return t._.trim();
  if (Array.isArray(t.tspan)) {
    return t.tspan
      .map((s) => (typeof s === "string" ? s : (typeof s?._ === "string" ? s._ : "")))
      .join(" ")
      .trim();
  }
  return "";
}

function setTextBody(t, value) {
  if (!t) return;
  t._ = value;
  if (Array.isArray(t.tspan)) delete t.tspan;
}

function hasBitRangeLabel(text) {
  return /\[\s*\d+\s*:\s*\d+\s*\]\s*$/.test(String(text || ""));
}

function probeBitWidth(endpointMap, x, y) {
  const px = Math.round(x);
  const py = Math.round(y);
  let maxBw = 1;
  for (let dx = -3; dx <= 3; dx++) {
    for (let dy = -3; dy <= 3; dy++) {
      const k = `${px + dx},${py + dy}`;
      if (endpointMap.has(k)) maxBw = Math.max(maxBw, endpointMap.get(k));
    }
  }
  return maxBw;
}

fs.readFile(inputFile, "utf-8", (readErr, raw) => {
  if (readErr) {
    console.error(`failed to read ${inputFile}:`, readErr.message || readErr);
    process.exit(1);
  }

  const parser = new xml2js.Parser();
  parser.parseString(raw, (parseErr, result) => {
    if (parseErr) {
      console.error(`failed to parse ${inputFile}:`, parseErr.message || parseErr);
      process.exit(1);
    }

    const svg = result?.svg;
    if (!svg) {
      console.error("invalid svg: root <svg> not found");
      process.exit(1);
    }

    const endpointMap = new Map();
    const lines = Array.isArray(svg.line) ? svg.line : [];
    lines.forEach((line) => {
      const a = line.$ || {};
      const cls = String(a.class || "");
      if (!cls.startsWith("net_")) return;

      const bw = cls.includes(",") ? cls.split(",").length : 1;
      const x1 = parseFloat(a.x1);
      const y1 = parseFloat(a.y1);
      const x2 = parseFloat(a.x2);
      const y2 = parseFloat(a.y2);
      if (![x1, y1, x2, y2].every(Number.isFinite)) return;

      const k1 = key(x1, y1);
      const k2 = key(x2, y2);
      endpointMap.set(k1, Math.max(endpointMap.get(k1) || 1, bw));
      endpointMap.set(k2, Math.max(endpointMap.get(k2) || 1, bw));
    });

    let updated = 0;
    const groups = Array.isArray(svg.g) ? svg.g : [];
    groups.forEach((g) => {
      const base = parseTransform(g?.$?.transform || "");
      const children = Array.isArray(g.g) ? g.g : [];
      children.forEach((child) => {
        const cAttr = child.$ || {};
        const sx = parseFloat(cAttr["s:x"]);
        const sy = parseFloat(cAttr["s:y"]);
        if (!Number.isFinite(sx) || !Number.isFinite(sy)) return;

        if (!Array.isArray(child.text) || child.text.length === 0) return;
        const t = child.text[0];
        const original = getTextBody(t);
        if (!original || hasBitRangeLabel(original)) return;

        const bw = probeBitWidth(endpointMap, base.x + sx, base.y + sy);
        if (bw <= 1) return;

        setTextBody(t, `${original} [${bw - 1}:0]`);
        updated += 1;
      });
    });

    const builder = new xml2js.Builder({ renderOpts: { pretty: true } });
    const out = builder.buildObject(result);
    fs.writeFile(inputFile, out, (writeErr) => {
      if (writeErr) {
        console.error(`failed to write ${inputFile}:`, writeErr.message || writeErr);
        process.exit(1);
      }
      console.log(`[OK] annotated bus widths in ${inputFile} (${updated} label(s))`);
    });
  });
});
