#!/usr/bin/env node
const path = require("path");

const { buildIndex } = require("./code_index_hdl_cli");

function parseArgs(argv) {
  const opts = {
    projectRoot: null,
    includeTb: false,
    tbOnly: false,
    once: false,
  };

  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === "--include-tb") {
      opts.includeTb = true;
      continue;
    }
    if (a === "--tb-only") {
      opts.includeTb = true;
      opts.tbOnly = true;
      continue;
    }
    if (a === "--once") {
      opts.once = true;
      continue;
    }
    if (!a.startsWith("--") && !opts.projectRoot) {
      opts.projectRoot = a;
      continue;
    }
    throw new Error(`Unknown argument: ${a}`);
  }

  opts.projectRoot = path.resolve(opts.projectRoot || process.cwd());
  return opts;
}

function normalizeSlashes(p) {
  return String(p || "").replace(/\\/g, "/");
}

function buildFileRoleMap(index) {
  const fileRole = new Map();
  for (const f of index.files || []) {
    fileRole.set(normalizeSlashes(f.path), f.role || "unknown");
  }
  return fileRole;
}

function getModuleRoleMap(index) {
  const fileRole = buildFileRoleMap(index);

  const roleSet = new Map();
  for (const d of (index.declarations && index.declarations.all) || []) {
    if (d.type !== "module") continue;
    const r = fileRole.get(normalizeSlashes(d.file)) || "unknown";
    if (!roleSet.has(d.name)) roleSet.set(d.name, new Set());
    roleSet.get(d.name).add(r);
  }

  const effective = new Map();
  for (const [name, set] of roleSet.entries()) {
    if (set.has("rtl")) {
      effective.set(name, "rtl");
    } else if (set.has("tb")) {
      effective.set(name, "tb");
    } else if (set.size > 0) {
      effective.set(name, [...set][0]);
    } else {
      effective.set(name, "unknown");
    }
  }
  return effective;
}

function pickScope(opts, moduleRoleMap) {
  const byScope = (name) => {
    const role = moduleRoleMap.get(name) || "unknown";
    if (opts.tbOnly) return role === "tb";
    if (opts.includeTb) return role === "rtl" || role === "tb";
    return role === "rtl";
  };
  return byScope;
}

function buildScopedGraph(index, inScope) {
  const modules = (index.declarations && index.declarations.modules) || [];
  const scopedModules = modules.filter((m) => inScope(m));
  const scopedSet = new Set(scopedModules);

  const srcGraph = (index.graph && index.graph.moduleInstances) || {};
  const graph = {};
  for (const m of scopedModules) {
    const children = (srcGraph[m] || []).filter((c) => scopedSet.has(c));
    graph[m] = [...new Set(children)].sort((a, b) => a.localeCompare(b));
  }

  const indeg = new Map();
  for (const m of scopedModules) indeg.set(m, 0);
  for (const m of scopedModules) {
    for (const c of graph[m] || []) {
      indeg.set(c, (indeg.get(c) || 0) + 1);
    }
  }
  const roots = scopedModules.filter((m) => (indeg.get(m) || 0) === 0).sort((a, b) => a.localeCompare(b));
  return { graph, scopedModules: scopedModules.sort((a, b) => a.localeCompare(b)), roots };
}

function printHeader(index, opts) {
  const scopeText = opts.tbOnly ? "tb only" : (opts.includeTb ? "src + tb" : "src only");
  console.log("");
  console.log("[HDL Hierarchy]");
  console.log(`  Project: ${normalizeSlashes(index.projectRoot)}`);
  console.log(`  Scope  : ${scopeText}`);
  console.log(`  Modules: ${(index.summary && index.summary.modules) || 0}`);
  if (index.parser && index.parser.astAvailable === false) {
    console.log("  Note   : AST parser unavailable (regex fallback in use)");
  }
  console.log("");
}

function printChildren(children, graph, prefix, lineage) {
  for (let i = 0; i < children.length; i++) {
    const child = children[i];
    const isLast = i === children.length - 1;
    const branch = isLast ? "└─ " : "├─ ";
    const line = `${prefix}${branch}${child}`;

    if (lineage.has(child)) {
      console.log(`${line} (cycle)`);
      continue;
    }

    console.log(line);
    const next = new Set(lineage);
    next.add(child);
    const grand = graph[child] || [];
    if (grand.length > 0) {
      const nextPrefix = prefix + (isLast ? "   " : "│  ");
      printChildren(grand, graph, nextPrefix, next);
    }
  }
}

function printForest(roots, graph) {
  for (let i = 0; i < roots.length; i++) {
    if (i > 0) console.log("");
    const root = roots[i];
    console.log(root);
    const lineage = new Set([root]);
    printChildren(graph[root] || [], graph, "", lineage);
  }
}

function pickRoleFilter(opts) {
  return (role) => {
    if (opts.tbOnly) return role === "tb" || role === "header";
    if (opts.includeTb) return role === "rtl" || role === "tb" || role === "header";
    return role === "rtl" || role === "header";
  };
}

function collectScopedDeclarations(index, opts) {
  const fileRole = buildFileRoleMap(index);
  const inRole = pickRoleFilter(opts);
  const out = [];

  const seen = new Set();
  for (const d of (index.declarations && index.declarations.all) || []) {
    if (d.type === "module") continue;
    if (!["package", "interface", "program", "class", "checker"].includes(d.type)) continue;
    const role = fileRole.get(normalizeSlashes(d.file)) || "unknown";
    if (!inRole(role)) continue;
    const key = `${d.type}::${d.name}::${d.file}`;
    if (seen.has(key)) continue;
    seen.add(key);
    const fileNorm = normalizeSlashes(d.file);
    const folder = path.posix.dirname(fileNorm);
    const base = path.posix.basename(fileNorm);
    out.push({ type: d.type, name: d.name, file: fileNorm, folder, base, role });
  }

  out.sort((a, b) =>
    a.folder.localeCompare(b.folder) ||
    a.type.localeCompare(b.type) ||
    a.name.localeCompare(b.name) ||
    a.file.localeCompare(b.file)
  );
  return out;
}

function printDeclarations(decls) {
  if (!decls || decls.length === 0) return;

  const byFolder = new Map();
  for (const d of decls) {
    const folder = d.folder || ".";
    if (!byFolder.has(folder)) byFolder.set(folder, []);
    byFolder.get(folder).push(d);
  }

  const folders = Array.from(byFolder.keys()).sort((a, b) => a.localeCompare(b));

  console.log("");
  console.log("[Declarations by Folder]");
  for (const folder of folders) {
    const items = byFolder.get(folder) || [];
    console.log(`${folder} (${items.length})`);
    for (const item of items) {
      console.log(`  - ${item.type} ${item.name}  [${item.base}]`);
    }
    console.log("");
  }
}

function main() {
  try {
    const opts = parseArgs(process.argv.slice(2));

    const index = buildIndex(opts.projectRoot, { strict: false });
    const moduleRoleMap = getModuleRoleMap(index);
    const inScope = pickScope(opts, moduleRoleMap);
    const { graph, scopedModules, roots } = buildScopedGraph(index, inScope);

    printHeader(index, opts);

    if (scopedModules.length === 0) {
      console.log("[WARN] No modules found in selected scope.");
      return;
    }

    const chosenRoots = roots.length > 0 ? roots : scopedModules;
    printForest(chosenRoots, graph);
    const decls = collectScopedDeclarations(index, opts);
    printDeclarations(decls);
  } catch (e) {
    console.error(`[ERROR] ${e.message}`);
    process.exit(1);
  }
}

if (require.main === module) {
  main();
}
