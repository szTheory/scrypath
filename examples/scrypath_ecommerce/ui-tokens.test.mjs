// Token parity and retired-identity guard (Phase 186, TOK-01 and TOK-02).
//
// Part 1, token parity for the ScrypathOps theme blocks. What it proves, in plain terms:
//   - every property in the two daisyUI theme blocks has exactly one row in
//     scrypath_ops/assets/css/token-map.json, and every row names a live property
//   - a row marked applied resolves to the pinned brand hex; a pending row does not
//     (a stale claim in either direction fails), and the pending count only shrinks
//   - the three theme emissions in the tracked built CSS hold the same token values
//     as the source blocks (token level, not byte level: a fresh Tailwind build is
//     not byte-identical to the tracked file today)
//   - theme-block hex values outside the brand tokens and the declared derive or
//     local targets only shrink
//
// It verifies, it never generates: the map is hand-maintained data.
//
// Part 2, the retired-identity deny-list. One scan of `git ls-files` (tracked plus
// untracked-but-not-ignored, so an uncommitted reintroduction is caught too) for
// hex values (hash, percent-encoded, 0x and quoted bare forms), rgb or rgba
// triplets (integer, decimal or percent channels), color(srgb ...) and the retired
// brand directory string of the old identity. UTF-16 files are decoded, never
// skipped; a text file with an unreadable encoding fails the scan. A shrink-only
// allowlist with phase tags covers the files that still hold old values. It is
// path-level, but each entry also carries max_hits, the number of retired-value
// occurrences in the files it covers: more than that fails (a listed file cannot
// gain a retired value), fewer fails until the ceiling is lowered, and a test-owned
// HITS_CEILING must equal the sum, so any change to the counts is a two-file edit.
// Prefix entries (whole directories) must be retire-last. A stale or missing entry
// fails. Planted failures and the accept cases run through the same scan on a temp
// git tree. The guard never contains a retired value: the deny set is stored
// without its leading hash and the directory string is joined at runtime.
//
// Gate budget (v1.46): this is gate 2 (token parity plus the retired-identity
// deny-list, one mechanism). Deletion trigger and expected churn: see the gate ledger
// row for this file in CONTRIBUTING.md, which is the one place they are kept so this
// header cannot drift from it.
// It runs through the ExUnit wrapper in test/mix/tasks/ui_contrast_contract_test.exs,
// so it rides the existing core and repository-contracts jobs with no new CI step.
//
// Raising a ceiling below, or an entry's max_hits together with HITS_CEILING, is a visible
// source edit; that is the second key.

import { test, after } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import crypto from "node:crypto";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { readThemeProperties } from "./contrast-checker.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(HERE, "../..");
const APP_CSS = path.join(ROOT, "scrypath_ops/assets/css/app.css");
const BUILT_CSS = path.join(ROOT, "scrypath_ops/priv/static/assets/css/app.css");
const TOKEN_MAP = path.join(ROOT, "scrypath_ops/assets/css/token-map.json");
const BRAND_TOKENS = path.join(ROOT, "brand/tokens.json");

// Exact ceilings. Each one fails when the live count is above it (growth) and when the live
// count is below it (the ceiling must be lowered, with the printed number), so none can keep
// unused room. Phase 187 lowers them as rows flip to applied and the retired properties are
// deleted.
const PENDING_CEILING = 0;
const HEX_OUTSIDE_CEILING = 0;
// Allowlist entries (paths and prefixes). A new entry means a new retired value landed in a
// new file, which is the thing this guard exists to stop.
// Growth inside a listed file is stopped by each entry's max_hits (see HITS_CEILING).
const ALLOWLIST_CEILING = 0;
// The sum of every entry's max_hits in the allowlist file. Each entry's max_hits must equal
// the live count, so a retired value added to a listed file needs a max_hits edit there and
// this edit here: the second key. A drop in hits needs both edits too.
const HITS_CEILING = 0;
// The checks take these as a parameter so the planted and accept cases can use
// their own limits and never depend on how far the live ceilings have shrunk.
const LIMITS = { pending: PENDING_CEILING, hexOutside: HEX_OUTSIDE_CEILING, allowlist: ALLOWLIST_CEILING, hits: HITS_CEILING };
const NO_LIMITS = { pending: Infinity, hexOutside: Infinity, allowlist: Infinity, hits: Infinity };

const MODES = ["light", "dark"];
const DISPOSITIONS = new Set(["adopt", "derive", "keep-platform", "retire", "local"]);
const NEEDS_REASON = new Set(["derive", "keep-platform", "retire", "local"]);
const HEX = /^#[0-9a-f]{6}$/i;
const TOKEN_KEY = /^(color|ops)-/;

// ---------------------------------------------------------------------------
// Data readers and small helpers
// ---------------------------------------------------------------------------

function readJson(file) {
  return JSON.parse(fs.readFileSync(file, "utf8"));
}

function lower(value) {
  return String(value).trim().toLowerCase();
}

function normalizeValue(value) {
  return String(value).trim().replace(/\s+/g, " ").toLowerCase();
}

/** Resolve a dotted brand token path such as color.light.panel to its $value.hex. */
function resolveBrandHex(brandTokens, tokenPath) {
  if (typeof tokenPath !== "string" || tokenPath === "") {
    throw new Error(`Unknown brand token path: ${String(tokenPath)}`);
  }
  let node = brandTokens;
  for (const segment of tokenPath.split(".")) {
    if (node === null || typeof node !== "object" || !Object.hasOwn(node, segment)) {
      throw new Error(`Unknown brand token path: ${tokenPath}`);
    }
    node = node[segment];
  }
  const hex = node?.$value?.hex;
  if (typeof hex !== "string" || !HEX.test(hex)) {
    throw new Error(`Brand token ${tokenPath} has no $value.hex`);
  }
  return hex;
}

/** Every $value.hex in the brand tokens, lowercased. */
function brandHexes(brandTokens) {
  const found = new Set();
  const walk = (node) => {
    if (node === null || typeof node !== "object") return;
    const hex = node.$value?.hex;
    if (typeof hex === "string" && HEX.test(hex)) found.add(lower(hex));
    for (const [key, child] of Object.entries(node)) {
      if (!key.startsWith("$")) walk(child);
    }
  };
  walk(brandTokens);
  return found;
}

function mapCells(map) {
  const cells = [];
  for (const row of map.rows ?? []) {
    for (const mode of MODES) {
      if (row[mode]) cells.push({ row, mode, cell: row[mode] });
    }
  }
  return cells;
}

/** Derive and local targets: values the brand tokens do not carry but the map declares. */
function declaredTargets(map) {
  const targets = new Set();
  for (const { cell } of mapCells(map)) {
    if ((cell.disposition === "derive" || cell.disposition === "local") && HEX.test(cell.target ?? "")) {
      targets.add(lower(cell.target));
    }
  }
  return targets;
}

/** The new-identity set: brand token hexes plus declared derive and local targets. */
function allowedHexSet(map, brandTokens) {
  return new Set([...brandHexes(brandTokens), ...declaredTargets(map)]);
}

function countPending(map) {
  return mapCells(map).filter(({ cell }) => cell.applied === false).length;
}

function loadLive() {
  const css = fs.readFileSync(APP_CSS, "utf8");
  return {
    themes: readThemeProperties(css),
    map: readJson(TOKEN_MAP),
    brandTokens: readJson(BRAND_TOKENS),
    builtCss: fs.readFileSync(BUILT_CSS, "utf8"),
  };
}

// ---------------------------------------------------------------------------
// Built CSS emission reader (token level)
// ---------------------------------------------------------------------------

/**
 * A small brace-aware CSS block tree. Comments are dropped, strings are kept
 * whole, and braces or semicolons inside parentheses (url(data:...)) are data.
 */
function parseCssBlocks(css) {
  const root = { head: "", decls: [], children: [], parent: null, bodyStart: 0, bodyEnd: css.length };
  let node = root;
  let buffer = "";
  let parens = 0;
  let i = 0;
  const flush = () => {
    const text = buffer.trim();
    if (text) node.decls.push(text);
    buffer = "";
  };
  while (i < css.length) {
    const c = css[i];
    if (c === "/" && css[i + 1] === "*") {
      const end = css.indexOf("*/", i + 2);
      i = end === -1 ? css.length : end + 2;
      continue;
    }
    if (c === '"' || c === "'") {
      let j = i + 1;
      while (j < css.length && css[j] !== c) {
        if (css[j] === "\\") j += 1;
        j += 1;
      }
      buffer += css.slice(i, j + 1);
      i = j + 1;
      continue;
    }
    if (c === "(") {
      parens += 1;
    } else if (c === ")") {
      parens = Math.max(0, parens - 1);
    } else if (parens === 0 && c === "{") {
      const child = { head: buffer.trim(), decls: [], children: [], parent: node, bodyStart: i + 1, bodyEnd: -1 };
      node.children.push(child);
      node = child;
      buffer = "";
      i += 1;
      continue;
    } else if (parens === 0 && c === ";") {
      flush();
      i += 1;
      continue;
    } else if (parens === 0 && c === "}") {
      flush();
      node.bodyEnd = i;
      node = node.parent ?? node;
      i += 1;
      continue;
    }
    buffer += c;
    i += 1;
  }
  return root;
}

function declarationMap(decls) {
  const props = {};
  for (const text of decls) {
    const entry = /^(--[\w-]+)\s*:\s*([\s\S]+)$/.exec(text);
    if (entry) props[entry[1].slice(2)] = entry[2].trim();
  }
  return props;
}

function collectEmissions(node, ancestors, out) {
  const props = declarationMap(node.decls);
  if (Object.hasOwn(props, "color-base-100")) {
    const supports = {};
    for (const child of node.children) {
      if (/^@supports\b/.test(child.head)) Object.assign(supports, declarationMap(child.decls));
    }
    out.push({ head: node.head, ancestors, props, supports, bodyStart: node.bodyStart, bodyEnd: node.bodyEnd });
  }
  for (const child of node.children) collectEmissions(child, [...ancestors, node.head], out);
}

const EMISSIONS = [
  { label: "system-dark", mode: "dark" },
  { label: "explicit dark", mode: "dark" },
  { label: "light", mode: "light" },
];

function selectsEmission(label, emission) {
  const selectors = emission.head.split(",").map((s) => s.trim());
  if (label === "system-dark") {
    return emission.head === ":root" && emission.ancestors.some((h) => /^@media \(prefers-color-scheme: dark\)$/.test(h));
  }
  if (label === "explicit dark") return selectors.includes('[data-theme="dark"]');
  return selectors.includes('[data-theme="light"]');
}

/**
 * Read the three theme emissions out of the built CSS: the system-dark :root
 * inside the dark media query, the explicit dark selector, and the light selector.
 * The nested @supports re-declaration is kept apart in `supports`.
 */
function readBuiltEmissions(builtCss) {
  const found = [];
  collectEmissions(parseCssBlocks(builtCss), [], found);
  const byLabel = {};
  for (const { label } of EMISSIONS) {
    const matches = found.filter((emission) => selectsEmission(label, emission));
    if (matches.length !== 1) {
      throw new Error(`built CSS has ${matches.length} ${label} theme emissions, expected 1`);
    }
    byLabel[label] = matches[0];
  }
  return byLabel;
}

// ---------------------------------------------------------------------------
// Pure checks: each takes parsed inputs and returns a list of failure strings
// ---------------------------------------------------------------------------

function checkParity(themes, map) {
  const failures = [];
  if (map.schema !== "scrypath.token-map.v1") failures.push(`token map schema is ${String(map.schema)}`);
  if (!Array.isArray(map.rows)) return [...failures, "token map has no rows list"];

  const lightKeys = new Set(Object.keys(themes.light).map((key) => `--${key}`));
  const darkKeys = new Set(Object.keys(themes.dark).map((key) => `--${key}`));
  const live = new Set([...lightKeys, ...darkKeys]);

  for (const property of live) {
    if (!lightKeys.has(property)) failures.push(`${property} is declared in the dark theme only`);
    if (!darkKeys.has(property)) failures.push(`${property} is declared in the light theme only`);
  }

  const seen = new Set();
  for (const row of map.rows) {
    if (seen.has(row.property)) failures.push(`duplicate token row for ${row.property}`);
    seen.add(row.property);
    if (!live.has(row.property)) failures.push(`orphan token row ${row.property} names no live property`);
  }
  for (const property of live) {
    if (!seen.has(property)) failures.push(`missing token row for ${property}`);
  }
  return failures;
}

function checkApplied(themes, map, brandTokens, limits = LIMITS) {
  const failures = [];
  for (const row of map.rows ?? []) {
    const key = String(row.property).replace(/^--/, "");
    for (const mode of MODES) {
      const where = `${row.property} (${mode})`;
      const cell = row[mode];
      if (!cell || typeof cell !== "object") {
        failures.push(`${where}: row has no ${mode} cell`);
        continue;
      }
      if (!DISPOSITIONS.has(cell.disposition)) {
        failures.push(`${where}: unknown disposition ${String(cell.disposition)}`);
        continue;
      }
      if (typeof cell.applied !== "boolean") failures.push(`${where}: applied must be true or false`);
      if (NEEDS_REASON.has(cell.disposition) && !(typeof cell.reason === "string" && cell.reason.trim())) {
        failures.push(`${where}: ${cell.disposition} rows need a reason`);
      }
      const liveValue = themes[mode]?.[key];
      if (liveValue === undefined) continue; // parity reports the missing property

      if (cell.disposition === "retire") {
        if (cell.applied !== false) failures.push(`${where}: retire row marked applied while the property is still declared`);
        continue;
      }
      if (cell.disposition === "keep-platform") {
        if (typeof cell.value !== "string") {
          failures.push(`${where}: keep-platform rows need a value`);
        } else if (liveValue !== cell.value) {
          failures.push(`${where}: keep-platform value ${cell.value} differs from CSS ${liveValue}`);
        }
        if (cell.applied !== true) failures.push(`${where}: keep-platform rows are always applied`);
        continue;
      }

      let expected;
      if (cell.disposition === "adopt") {
        try {
          expected = resolveBrandHex(brandTokens, cell.source);
        } catch (error) {
          failures.push(`${where}: ${error.message}`);
          continue;
        }
      } else if (HEX.test(cell.target ?? "") && lower(cell.target) === cell.target) {
        expected = cell.target;
      } else {
        failures.push(`${where}: ${cell.disposition} rows need a lowercase #rrggbb target`);
        continue;
      }
      const equal = lower(liveValue) === lower(expected);
      if (cell.applied === true && !equal) {
        failures.push(`resolved-hex mismatch: ${where} is marked applied but CSS has ${liveValue}, expected ${expected}`);
      }
      if (cell.applied === false && equal) {
        failures.push(`stale pending claim: ${where} already equals ${expected} but is marked pending`);
      }
    }
  }
  const pending = countPending(map);
  if (pending > limits.pending) {
    failures.push(`pending count ${pending} exceeds PENDING_CEILING ${limits.pending} (shrink-only)`);
  } else if (Number.isFinite(limits.pending) && pending < limits.pending) {
    failures.push(`PENDING_CEILING is ${limits.pending} but only ${pending} cells are pending: lower it to ${pending}`);
  }
  return failures;
}

function mutedFallbackOk(expected, emission) {
  // The source declares an alpha mix; the build emits a plain fallback plus a
  // nested @supports re-declaration of the same mix.
  return (
    normalizeValue(emission.props["ops-text-muted"] ?? "") === "var(--color-base-content)" &&
    normalizeValue(emission.supports["ops-text-muted"] ?? "") === normalizeValue(expected)
  );
}

function checkBuiltEmissions(themes, builtCss) {
  let emissions;
  try {
    emissions = readBuiltEmissions(builtCss);
  } catch (error) {
    return [error.message];
  }
  const failures = [];
  for (const { label, mode } of EMISSIONS) {
    const emission = emissions[label];
    const source = themes[mode];
    const sourceKeys = Object.keys(source).filter((key) => TOKEN_KEY.test(key));
    for (const key of sourceKeys) {
      const expected = source[key];
      const built = emission.props[key];
      const muteMix = key === "ops-text-muted" && /^color-mix\(/i.test(expected);
      const ok = muteMix ? mutedFallbackOk(expected, emission) : built !== undefined && normalizeValue(built) === normalizeValue(expected);
      if (!ok) {
        failures.push(`stale built CSS: ${label} emission --${key} is ${String(built)}, source ${mode} block has ${expected}`);
      }
    }
    for (const key of Object.keys(emission.props)) {
      if (TOKEN_KEY.test(key) && !sourceKeys.includes(key)) {
        failures.push(`stale built CSS: ${label} emission declares --${key}, the source ${mode} block does not`);
      }
    }
  }
  return failures;
}

/** Theme-block hex values that are neither a brand token nor a declared derive or local target. */
function countHexOutside(themes, map, brandTokens) {
  const allowed = allowedHexSet(map, brandTokens);
  let outside = 0;
  for (const mode of MODES) {
    for (const value of Object.values(themes[mode])) {
      if (HEX.test(value) && !allowed.has(lower(value))) outside += 1;
    }
  }
  return outside;
}

function checkHexAllowlist(themes, map, brandTokens, limits = LIMITS) {
  const failures = [];
  const allowed = allowedHexSet(map, brandTokens);
  for (const { row, mode, cell } of mapCells(map)) {
    if (cell.applied !== true || cell.disposition === "keep-platform") continue;
    const value = themes[mode]?.[String(row.property).replace(/^--/, "")];
    if (typeof value === "string" && HEX.test(value) && !allowed.has(lower(value))) {
      failures.push(`applied ${row.property} (${mode}) holds ${value}, which is not a brand token or declared target`);
    }
  }
  const outside = countHexOutside(themes, map, brandTokens);
  if (outside > limits.hexOutside) {
    failures.push(`theme-block hex values outside the brand set: ${outside} exceeds HEX_OUTSIDE_CEILING ${limits.hexOutside} (shrink-only)`);
  } else if (Number.isFinite(limits.hexOutside) && outside < limits.hexOutside) {
    failures.push(`HEX_OUTSIDE_CEILING is ${limits.hexOutside} but only ${outside} theme-block hex values sit outside the brand set: lower it to ${outside}`);
  }
  return failures;
}

// ---------------------------------------------------------------------------
// Live tests
// ---------------------------------------------------------------------------

test("live token map parity both directions", () => {
  const { themes, map } = loadLive();
  assert.deepEqual(checkParity(themes, map), []);
  assert.equal(map.rows.length, Object.keys(themes.light).length);
});

test("live applied rows equal pinned brand hex and pending rows differ", () => {
  const { themes, map, brandTokens } = loadLive();
  assert.deepEqual(checkApplied(themes, map, brandTokens), []);
  console.log(`token map pending cells: ${countPending(map)} of ${mapCells(map).length}`);
});

test("live built CSS emissions equal source theme blocks", () => {
  const { themes, builtCss } = loadLive();
  assert.deepEqual(checkBuiltEmissions(themes, builtCss), []);
});

test("live hex allowlist holds", () => {
  const { themes, map, brandTokens } = loadLive();
  assert.deepEqual(checkHexAllowlist(themes, map, brandTokens), []);
});

test("brand token paths resolve and unknown paths throw", () => {
  const { brandTokens } = loadLive();
  assert.match(resolveBrandHex(brandTokens, "color.light.panel"), HEX);
  assert.throws(() => resolveBrandHex(brandTokens, "color.light.no-such-token"), /Unknown brand token path/);
  assert.throws(() => resolveBrandHex(brandTokens, "color.light"), /no \$value\.hex/);
});

// ---------------------------------------------------------------------------
// Planted failures and the accept case (in-memory, nothing on disk)
//
// The fixtures are small synthetic ones, not copies of the live files: a planted or
// accept case must keep meaning the same thing whatever state the live theme blocks,
// the token map and the built CSS are in. Phase 187 flips rows, recolors the blocks
// and rebuilds the CSS; none of that may fail a planted case for a wrong reason.
// ---------------------------------------------------------------------------

const MUTED_MIX = "color-mix(in oklch, var(--color-base-content) 64%, transparent)";
const brandToken = (hex) => ({ $type: "color", $value: { colorSpace: "srgb", hex } });

function syntheticTheme(base100, base200, primary, selection) {
  return {
    "color-base-100": base100,
    "color-base-200": base200,
    "color-primary": primary,
    "color-primary-strong": primary,
    "color-info": "#334455",
    "ops-selection": selection,
    "ops-text-muted": MUTED_MIX,
    "radius-box": "0.5rem",
  };
}

function syntheticBuiltCss(themes) {
  const declare = (mode, indent) =>
    Object.entries(themes[mode])
      .map(([key, value]) =>
        key === "ops-text-muted"
          ? [
              `${indent}--ops-text-muted: var(--color-base-content);`,
              `${indent}@supports (color: color-mix(in lab, red, red)) {`,
              `${indent}  --ops-text-muted: ${value};`,
              `${indent}}`,
            ].join("\n")
          : `${indent}--${key}: ${value};`,
      )
      .join("\n");
  return [
    "@layer base {",
    "  @media (prefers-color-scheme: dark) {",
    "    :root {",
    "      color-scheme: dark;",
    declare("dark", "      "),
    "    }",
    '    html:not([data-theme="light"]) .unrelated-rule { color: red; }',
    "  }",
    "}",
    "@layer base {",
    '  :root:has(input.theme-controller[value=dark]:checked),[data-theme="dark"] {',
    "    color-scheme: dark;",
    declare("dark", "    "),
    "  }",
    "}",
    "@layer base {",
    '  :where(:root),:root:has(input.theme-controller[value=light]:checked),[data-theme="light"] {',
    "    color-scheme: light;",
    declare("light", "    "),
    "  }",
    "}",
    "",
  ].join("\n");
}

function fixtures() {
  const themes = {
    light: syntheticTheme("#ffffff", "#fafafa", "#222222", "#eeeeee"),
    dark: syntheticTheme("#101010", "#080808", "#dddddd", "#202020"),
  };
  const brandTokens = {
    color: {
      light: { panel: brandToken("#FFFFFF"), page: brandToken("#FAFAFA"), plum: brandToken("#333333"), selected: brandToken("#EEEEEE"), muted: brandToken("#444444") },
      dark: { panel: brandToken("#101010"), night: brandToken("#080808"), orchid: brandToken("#EEEEEE"), muted: brandToken("#CCCCCC") },
    },
  };
  const adopt = (source, applied) => ({ disposition: "adopt", source, applied });
  const kept = (disposition, extra) => ({ disposition, reason: "fixture", ...extra });
  const row = (property, light, dark) => ({ property, light, dark });
  const map = {
    schema: "scrypath.token-map.v1",
    brand_tokens: "brand/tokens.json",
    rows: [
      row("--color-base-100", adopt("color.light.panel", true), adopt("color.dark.panel", true)),
      row("--color-base-200", adopt("color.light.page", true), adopt("color.dark.night", true)),
      // Pending: the live value differs from the brand token.
      row("--color-primary", adopt("color.light.plum", false), adopt("color.dark.orchid", false)),
      row("--color-primary-strong", kept("retire", { applied: false }), kept("retire", { applied: false })),
      row("--color-info", kept("local", { target: "#334455", applied: true }), kept("local", { target: "#334455", applied: true })),
      row("--ops-selection", adopt("color.light.selected", true), kept("derive", { target: "#202020", applied: true })),
      row("--ops-text-muted", adopt("color.light.muted", false), adopt("color.dark.muted", false)),
      row("--radius-box", kept("keep-platform", { value: "0.5rem", applied: true }), kept("keep-platform", { value: "0.5rem", applied: true })),
    ],
  };
  return { themes, map, brandTokens, builtCss: syntheticBuiltCss(themes) };
}

function rowFor(map, property) {
  const row = map.rows.find((candidate) => candidate.property === property);
  assert.ok(row, `fixture row ${property} exists`);
  return row;
}

function anyFailure(failures, pattern) {
  return failures.some((failure) => pattern.test(failure));
}

/** Replace one declaration inside one emission's own body (not its nested @supports). */
function plantEmissionValue(builtCss, label, key, value) {
  const emission = readBuiltEmissions(builtCss)[label];
  const body = builtCss.slice(emission.bodyStart, emission.bodyEnd);
  const pattern = new RegExp(`(--${key}:\\s*)[^;]+;`);
  assert.match(body, pattern, `${label} emission declares --${key}`);
  const changed = body.replace(pattern, `$1${value};`);
  assert.notEqual(changed, body);
  return builtCss.slice(0, emission.bodyStart) + changed + builtCss.slice(emission.bodyEnd);
}

test("planted missing token row fails", () => {
  const { themes, map } = fixtures();
  map.rows = map.rows.filter((row) => row.property !== "--color-base-100");
  assert.ok(anyFailure(checkParity(themes, map), /missing token row for --color-base-100/));
});

test("planted orphan row fails", () => {
  const { themes, map } = fixtures();
  const template = rowFor(map, "--color-base-100");
  map.rows.push({ ...structuredClone(template), property: "--color-not-a-live-property" });
  assert.ok(anyFailure(checkParity(themes, map), /orphan token row --color-not-a-live-property/));
});

test("planted resolved-hex mismatch fails", () => {
  // A pending row claimed as applied.
  const claimed = fixtures();
  rowFor(claimed.map, "--color-primary").light.applied = true;
  assert.ok(anyFailure(checkApplied(claimed.themes, claimed.map, claimed.brandTokens), /resolved-hex mismatch: --color-primary \(light\)/));

  // A brand token hex changed under an applied row.
  const drifted = fixtures();
  assert.equal(rowFor(drifted.map, "--color-base-100").light.applied, true, "fixture row starts applied");
  drifted.brandTokens.color.light.panel.$value.hex = "#FFFFFE";
  assert.ok(anyFailure(checkApplied(drifted.themes, drifted.map, drifted.brandTokens), /resolved-hex mismatch: --color-base-100 \(light\)/));
});

test("planted stale pending claim fails", () => {
  // The CSS already equals the pinned brand hex but the row still says pending.
  const { themes, map, brandTokens } = fixtures();
  const cell = rowFor(map, "--color-base-100").light;
  assert.equal(cell.applied, true, "fixture row starts applied");
  cell.applied = false;
  assert.ok(anyFailure(checkApplied(themes, map, brandTokens), /stale pending claim: --color-base-100 \(light\)/));
});

test("planted stale built CSS fails", () => {
  const { themes, builtCss } = fixtures();
  for (const { label } of EMISSIONS) {
    const stale = plantEmissionValue(builtCss, label, "color-primary", "#010203");
    assert.ok(
      anyFailure(checkBuiltEmissions(themes, stale), new RegExp(`stale built CSS: ${label} emission --color-primary`)),
      `${label} emission change is caught`,
    );
  }
  // The nested @supports re-declaration of the muted mix is part of the emission.
  const emission = readBuiltEmissions(builtCss)["system-dark"];
  assert.ok(emission.supports["ops-text-muted"], "fixture emission has a @supports muted re-declaration");
  const body = builtCss.slice(emission.bodyStart, emission.bodyEnd);
  const changed = body.replace(emission.supports["ops-text-muted"], "#010203");
  assert.notEqual(changed, body);
  const drifted = builtCss.slice(0, emission.bodyStart) + changed + builtCss.slice(emission.bodyEnd);
  assert.ok(anyFailure(checkBuiltEmissions(themes, drifted), /stale built CSS: system-dark emission --ops-text-muted/));
});

test("planted ceiling breaches fail", () => {
  // The shrink-only counters fail when the measured count exceeds the limit.
  const { themes, map, brandTokens } = fixtures();
  const pending = countPending(map);
  assert.ok(pending > 0, "fixture has pending cells");
  assert.deepEqual(checkApplied(themes, map, brandTokens, { ...NO_LIMITS, pending }), []);
  assert.ok(
    anyFailure(checkApplied(themes, map, brandTokens, { ...NO_LIMITS, pending: pending - 1 }), /pending count .* exceeds PENDING_CEILING/),
  );
  assert.ok(anyFailure(checkHexAllowlist(themes, map, brandTokens, { ...NO_LIMITS, hexOutside: 0 }), /exceeds HEX_OUTSIDE_CEILING 0/));
});

// 186 verification IN-06: only HITS_CEILING used to fail when the live count dropped below it. Every
// ceiling is exact now: a ceiling above the live count fails and prints the number to use.
test("planted ceiling above live count fails: pending cells", () => {
  const { themes, map, brandTokens } = fixtures();
  const pending = countPending(map);
  assert.deepEqual(checkApplied(themes, map, brandTokens, { ...NO_LIMITS, pending }), []);
  assert.ok(
    anyFailure(
      checkApplied(themes, map, brandTokens, { ...NO_LIMITS, pending: pending + 1 }),
      new RegExp(`PENDING_CEILING is ${pending + 1} but only ${pending} cells are pending: lower it to ${pending}`),
    ),
  );
});

test("planted ceiling above live count fails: hex values outside the brand set", () => {
  const { themes, map, brandTokens } = fixtures();
  const outside = countHexOutside(themes, map, brandTokens);
  assert.deepEqual(checkHexAllowlist(themes, map, brandTokens, { ...NO_LIMITS, hexOutside: outside }), []);
  assert.ok(
    anyFailure(
      checkHexAllowlist(themes, map, brandTokens, { ...NO_LIMITS, hexOutside: outside + 1 }),
      new RegExp(`HEX_OUTSIDE_CEILING is ${outside + 1} but only ${outside} theme-block hex values .*: lower it to ${outside}`),
    ),
  );
});

test("valid fixtures pass", () => {
  const { themes, map, brandTokens, builtCss } = fixtures();
  assert.deepEqual(checkParity(themes, map), []);
  assert.deepEqual(checkApplied(themes, map, brandTokens, NO_LIMITS), []);
  assert.deepEqual(checkBuiltEmissions(themes, builtCss), []);
  assert.deepEqual(checkHexAllowlist(themes, map, brandTokens, NO_LIMITS), []);
});

// ---------------------------------------------------------------------------
// Font URLs (Phase 187, SKIN-02; the font half of N-10)
//
// The built stylesheet declares four @font-face blocks, two of which load a file. Each file URL
// must be CSS-relative (`../fonts/<file>?v=<sha256>`, so it resolves against
// `<mount>/assets/css/app.css` at any mount prefix) and its `?v=` must equal the sha256 of the
// named file under scrypath_ops/priv/static/assets/fonts. AssetPlug sends the immutable cache
// header only when the two match, so a stale hash silently loses caching and a root-absolute
// URL breaks every host that is not mounted at the root.
// ---------------------------------------------------------------------------

const FONT_DIR = path.join(ROOT, "scrypath_ops/priv/static/assets/fonts");
const FONT_FACE_BLOCK = /@font-face\s*\{[^}]*\}/g;
const FONT_URL = /url\(\s*(["']?)([^"')]+)\1\s*\)/g;
const RELATIVE_FONT_URL = /^\.\.\/fonts\/([A-Za-z0-9._-]+)\?v=([0-9a-f]{64})$/;

function fontSha256(fileName) {
  return crypto.createHash("sha256").update(fs.readFileSync(path.join(FONT_DIR, fileName))).digest("hex");
}

/** Failures for the font URLs of a stylesheet. `sha256Of(fileName)` returns the file's hex sha256. */
function checkFontUrls(css, sha256Of) {
  const failures = [];
  const faces = css.match(FONT_FACE_BLOCK) ?? [];
  if (faces.length !== 4) {
    failures.push(`expected 4 @font-face blocks (two files and two local fallbacks), found ${faces.length}`);
  }
  const urls = faces.flatMap((face) => [...face.matchAll(FONT_URL)].map((match) => match[2]));
  if (urls.length !== 2) {
    failures.push(`expected 2 font file URLs (one per brand family), found ${urls.length}`);
  }
  for (const url of urls) {
    const parsed = RELATIVE_FONT_URL.exec(url);
    if (!parsed) {
      failures.push(`font URL ${url} must look like ../fonts/<file>?v=<64 hex>: relative to the stylesheet, never root-absolute`);
      continue;
    }
    const [, fileName, pinned] = parsed;
    const actual = sha256Of(fileName);
    if (actual !== pinned) {
      failures.push(`font URL for ${fileName} pins ?v=${pinned} but the file's sha256 is ${actual}`);
    }
  }
  return failures;
}

test("live font URLs are relative and hash-pinned", () => {
  const builtCss = fs.readFileSync(BUILT_CSS, "utf8");
  assert.deepEqual(checkFontUrls(builtCss, fontSha256), []);
  // The source stylesheet is the authored copy; the built one must not drift from it.
  assert.deepEqual(checkFontUrls(fs.readFileSync(APP_CSS, "utf8"), fontSha256), []);
});

const PLANTED_HASH = "a".repeat(64);
const plantedFontCss = (uiUrl) =>
  [
    `@font-face { font-family: "Hanken Grotesk"; src: url("${uiUrl}") format("woff2"); }`,
    `@font-face { font-family: "Sometype Mono"; src: url("../fonts/mono.woff2?v=${PLANTED_HASH}") format("woff2"); }`,
    `@font-face { font-family: "Hanken Grotesk Fallback"; src: local("Arial"); }`,
    `@font-face { font-family: "Sometype Mono Fallback"; src: local("Courier New"); }`,
  ].join("\n");
const plantedSha256 = () => PLANTED_HASH;

test("planted font hash mismatch fails", () => {
  assert.deepEqual(checkFontUrls(plantedFontCss(`../fonts/ui.woff2?v=${PLANTED_HASH}`), plantedSha256), []);
  const failures = checkFontUrls(plantedFontCss(`../fonts/ui.woff2?v=${"b".repeat(64)}`), plantedSha256);
  assert.ok(failures.some((failure) => /ui\.woff2 .*pins \?v=b{64} but the file's sha256 is a{64}/.test(failure)), failures.join("\n"));
});

test("planted root-absolute font URL fails", () => {
  const failures = checkFontUrls(plantedFontCss(`/assets/fonts/ui.woff2?v=${PLANTED_HASH}`), plantedSha256);
  assert.ok(failures.some((failure) => /\/assets\/fonts\/ui\.woff2.*never root-absolute/.test(failure)), failures.join("\n"));
});

// ---------------------------------------------------------------------------
// Retired-identity deny-list (TOK-02)
// ---------------------------------------------------------------------------

const ALLOWLIST_RELATIVE = "examples/scrypath_ecommerce/retired-identity-allowlist.json";
const ALLOWLIST_PATH = path.join(ROOT, ALLOWLIST_RELATIVE);
const ALLOWLIST_SCHEMA = "scrypath.retired-identity-allowlist.v1";
const ALLOWLIST_TAGS = new Set(["p186", "p187", "p188", "p189", "retire-last"]);

// Bare six-digit hex values of the retired identity, without the leading hash and in one
// unquoted list (a quoted bare token such as the JSON form is itself scanned), so this file
// never contains one. Sources: the CONTEXT list (13), the live values the
// CONTEXT list missed (5), and the warm-paper and old-ramp tier from the research (12).
// The tier-4 semantic fills stay off this list until Phase 187 decides their fate.
// Phase 189 adds the retired website palette (18): the violet, copper, cyan and green accents and
// the dark navy and warm-white ramp of the old website/src stylesheet and its brand files. Phase 191
// appends the last three website values (positions 48 to 50) in the commit that deleted the old brand
// directory, which still held them until then. The website static contract
// (website/scripts/lib/contract.mjs, CARVED_OUT_HEX) keeps asserting them absent; it builds them
// from two pieces at runtime.
const DENY_HEX = `
  191e25 353d48 f1f2f4 dce2e9 f3f5f8 edf1f5 202124
  2a3446 302b4c eeebff a85d2e 111419 222831
  5b4ad1 aaa0ff 6c5ce7 c17a3e 141923
  fffdf8 faf7f2 f4f1ea ded8ce 1b2230 475066
  6b7388 7f8aa3 b3bdcf d7d0c4 e0b487 f2eee7
  9f8cff 7b61ff e0a06d f0bc93 0b0f15 0b1018 0d121a 111723 131b27
  f5f1e8 83d6ee 8ad9b6 aeb8c8 7d889a 090d13 f5efe4 eedfff eedfd0
  d08e54 0c0f14 9aa4b6
`.trim().split(/\s+/);
// The retired brand directory, joined at runtime for the same reason.
const RETIRED_DIR = ["brand", "book/"].join("");

const EXEMPT_PREFIXES = [".planning/"];
// Hash-pinned brand prose that prints two retired values, and the allowlist itself.
const EXEMPT_PATHS = new Set(["brand/BRAND.md", "brand/brand.json", ALLOWLIST_RELATIVE]);
const MAX_SCAN_BYTES = 8 * 1024 * 1024;
const NUL_SNIFF_BYTES = 8192;

// Linear patterns: no nested quantifiers, separators are alternatives not overlaps.
// A hex value is written with a hash, percent-encoded (%23, the form inside url("data:image/svg+xml,...")),
// as a JS literal (0x), or as a quoted bare token ("abc123" in JSON or YAML).
const HEX_PATTERN = /(?:#|%23|0x)([0-9a-f]{6})(?:[0-9a-f]{2})?(?![0-9a-f])/gi;
const QUOTED_HEX_PATTERN = /["']([0-9a-f]{6})(?:[0-9a-f]{2})?["']/gi;
// rgb() and rgba() with integer, decimal or percent channels.
const RGB_PATTERN = /rgba?\(\s*(\d{1,3}(?:\.\d{1,6})?%?)(?:\s*,\s*|\s+)(\d{1,3}(?:\.\d{1,6})?%?)(?:\s*,\s*|\s+)(\d{1,3}(?:\.\d{1,6})?%?)/gi;
// color(srgb r g b): channels from 0 to 1, or percent.
const SRGB_PATTERN = /color\(\s*srgb\s+(\d*\.?\d+%?)\s+(\d*\.?\d+%?)\s+(\d*\.?\d+%?)/gi;
// Extensions that are binary by nature (skipped without reading) and text extensions where a NUL byte
// means the file cannot be scanned (an encoding the scan does not understand), not that it is binary.
const BINARY_EXTENSIONS = new Set([
  ".png", ".jpg", ".jpeg", ".gif", ".webp", ".avif", ".bmp", ".ico", ".woff", ".woff2", ".ttf", ".otf",
  ".eot", ".pdf", ".zip", ".gz", ".tgz", ".tar", ".wasm", ".mp3", ".mp4", ".wav", ".ogg", ".mov", ".webm",
  ".beam", ".ez", ".sqlite", ".db",
]);
const TEXT_EXTENSIONS = new Set([
  ".css", ".scss", ".less", ".svg", ".html", ".htm", ".xml", ".js", ".mjs", ".cjs", ".ts", ".tsx", ".jsx",
  ".json", ".md", ".markdown", ".txt", ".csv", ".yml", ".yaml", ".toml", ".sh", ".ex", ".exs", ".eex", ".heex",
]);

function hexTriplet(hex) {
  const value = Number.parseInt(hex, 16);
  return [(value >> 16) & 255, (value >> 8) & 255, value & 255].join(",");
}

function buildDeny(hexes = DENY_HEX) {
  return {
    hexes: new Set(hexes.map(lower)),
    triplets: new Set(hexes.map(hexTriplet)),
    directory: RETIRED_DIR,
  };
}

function isExempt(relativePath) {
  return EXEMPT_PATHS.has(relativePath) || EXEMPT_PREFIXES.some((prefix) => relativePath.startsWith(prefix));
}

/** Tracked plus untracked-but-not-ignored files, NUL-separated, no shell. */
function listRepoFiles(root) {
  const output = execFileSync("git", ["ls-files", "-z", "--cached", "--others", "--exclude-standard"], {
    cwd: root,
    maxBuffer: 256 * 1024 * 1024,
  });
  return [...new Set(output.toString("utf8").split("\0").filter(Boolean))].sort();
}

/** A color channel from an rgb() token: a number 0 to 255, or a percent of 255. */
function rgbChannel(token) {
  return token.endsWith("%") ? Math.round(Number.parseFloat(token) * 2.55) : Math.round(Number.parseFloat(token));
}

/** A color channel from a color(srgb ...) token: a number 0 to 1, or a percent. */
function srgbChannel(token) {
  return token.endsWith("%") ? Math.round(Number.parseFloat(token) * 2.55) : Math.round(Number.parseFloat(token) * 255);
}

/** The distinct denied values in a text and how many times any of them occurs. */
function scanText(text, deny) {
  const values = new Set();
  let count = 0;
  const note = (value) => {
    values.add(value);
    count += 1;
  };
  for (const pattern of [HEX_PATTERN, QUOTED_HEX_PATTERN]) {
    for (const match of text.matchAll(pattern)) {
      const hex = match[1].toLowerCase();
      if (deny.hexes.has(hex)) note(`#${hex}`);
    }
  }
  for (const [pattern, channel] of [[RGB_PATTERN, rgbChannel], [SRGB_PATTERN, srgbChannel]]) {
    for (const match of text.matchAll(pattern)) {
      const triplet = [match[1], match[2], match[3]].map(channel).join(",");
      if (deny.triplets.has(triplet)) note(`rgb(${triplet})`);
    }
  }
  const lowered = text.toLowerCase();
  for (let at = lowered.indexOf(deny.directory); at !== -1; at = lowered.indexOf(deny.directory, at + deny.directory.length)) {
    note(deny.directory);
  }
  return { values, count };
}

/** The first bytes of a file, for the encoding check. */
function readHead(absolute, size) {
  const head = Buffer.alloc(Math.min(NUL_SNIFF_BYTES, size));
  const fd = fs.openSync(absolute, "r");
  try {
    fs.readSync(fd, head, 0, head.length, 0);
  } finally {
    fs.closeSync(fd);
  }
  return head;
}

/**
 * UTF-16 without a byte-order mark: a quarter or more of the bytes are NUL and nearly all of them sit at
 * the same parity. Returns "utf16le", "utf16be" or null. A lone planted NUL or a binary does not qualify.
 */
function wideEncoding(head) {
  let even = 0;
  let odd = 0;
  for (let index = 0; index < head.length; index += 1) {
    if (head[index] === 0) {
      if (index % 2 === 0) even += 1;
      else odd += 1;
    }
  }
  const total = even + odd;
  if (total < head.length * 0.25 || total === 0) return null;
  if (odd >= total * 0.9) return "utf16le";
  if (even >= total * 0.9) return "utf16be";
  return null;
}

/**
 * How to read a file: "skip" (a binary), "utf8", "utf16le" or "utf16be" (a byte-order mark or the wide-encoding
 * heuristic). A NUL byte in a file with a text extension that is not recognizably UTF-16 throws: the scan
 * cannot read it, and silently skipping it would hide a retired value.
 */
function classifyFile(head, relativePath) {
  const extension = path.extname(relativePath).toLowerCase();
  if (BINARY_EXTENSIONS.has(extension)) return "skip";
  if (head[0] === 0xff && head[1] === 0xfe) return "utf16le";
  if (head[0] === 0xfe && head[1] === 0xff) return "utf16be";
  if (!head.includes(0)) return "utf8";
  const wide = wideEncoding(head);
  if (wide !== null) return wide;
  if (TEXT_EXTENSIONS.has(extension)) {
    throw new Error(`${relativePath} is a text file with a NUL byte in an unknown encoding and cannot be scanned`);
  }
  return "skip";
}

function decodeFile(bytes, encoding) {
  if (encoding === "utf8") return bytes.toString("utf8");
  const body = bytes[0] === 0xff && bytes[1] === 0xfe || bytes[0] === 0xfe && bytes[1] === 0xff ? bytes.subarray(2) : bytes;
  const even = body.subarray(0, body.length - (body.length % 2));
  return (encoding === "utf16be" ? Buffer.from(even).swap16() : even).toString("utf16le");
}

/**
 * Scan files for denied values. Skips exempt paths, files missing from the working
 * tree, anything that is not a regular file (symlinks are never followed) and
 * binaries (known binary extensions, or a NUL byte in a file that is not text).
 * UTF-16 text is decoded first. A text file over 8 MiB, or a text file with an
 * unreadable encoding, throws.
 */
function scanFiles(root, files, deny) {
  const hits = new Map();
  for (const relativePath of files) {
    if (isExempt(relativePath)) continue;
    const absolute = path.join(root, relativePath);
    let stat;
    try {
      stat = fs.lstatSync(absolute);
    } catch (error) {
      if (error.code === "ENOENT") continue;
      throw error;
    }
    if (!stat.isFile()) continue;
    const encoding = classifyFile(readHead(absolute, stat.size), relativePath);
    if (encoding === "skip") continue;
    if (stat.size > MAX_SCAN_BYTES) {
      throw new Error(`${relativePath} is ${stat.size} bytes, over the ${MAX_SCAN_BYTES} byte scan limit`);
    }
    const found = scanText(decodeFile(fs.readFileSync(absolute), encoding), deny);
    if (found.count > 0) hits.set(relativePath, found);
  }
  return hits;
}

function entryMatches(entry, relativePath) {
  return entry.path === undefined ? relativePath.startsWith(entry.prefix) : relativePath === entry.path;
}

function entryTarget(entry) {
  return entry.path ?? entry.prefix;
}

/**
 * Failures for the allowlist against a scan. Messages start with a category:
 * "unlisted" (a retired value nobody listed, in a new file or in more places than an
 * entry allows) or "allowlist" (the list itself is wrong or out of date).
 *
 * Each entry carries `max_hits`, the number of retired-value occurrences in the files it
 * covers. More than that is unlisted growth; fewer means the ceiling must be lowered, so a
 * file already on the list can neither gain a retired value nor keep unused room for one.
 */
function checkAllowlist(hits, allowlist, files, limits = LIMITS) {
  const failures = [];
  if (allowlist.schema !== ALLOWLIST_SCHEMA) failures.push(`allowlist schema is ${String(allowlist.schema)}`);
  if (!Array.isArray(allowlist.entries)) return [...failures, "allowlist has no entries list"];
  const entries = allowlist.entries;
  if (entries.length > limits.allowlist) {
    failures.push(`allowlist has ${entries.length} entries, over ALLOWLIST_CEILING ${limits.allowlist} (shrink-only)`);
  } else if (Number.isFinite(limits.allowlist) && entries.length < limits.allowlist) {
    failures.push(`ALLOWLIST_CEILING is ${limits.allowlist} but the allowlist has only ${entries.length} entries: lower it to ${entries.length}`);
  }

  const seen = new Set();
  const usable = [];
  for (const entry of entries) {
    const hasPath = typeof entry.path === "string" && entry.path !== "";
    const hasPrefix = typeof entry.prefix === "string" && entry.prefix.endsWith("/");
    if (hasPath === hasPrefix) {
      failures.push(`allowlist entry needs exactly one of path or a prefix ending in a slash: ${JSON.stringify(entry)}`);
      continue;
    }
    const target = entryTarget(entry);
    if (seen.has(target)) failures.push(`allowlist entry ${target} is listed twice`);
    seen.add(target);
    if (!ALLOWLIST_TAGS.has(entry.tag)) failures.push(`allowlist entry ${target} has unknown tag ${String(entry.tag)}`);
    if (hasPrefix && entry.tag !== "retire-last") {
      failures.push(`allowlist prefix entry ${target} covers a whole directory and must be tagged retire-last`);
    }
    if (typeof entry.reason !== "string" || entry.reason.trim() === "") {
      failures.push(`allowlist entry ${target} needs a reason`);
    } else if (entry.tag === "retire-last" && !entry.reason.includes("owner: ")) {
      failures.push(`allowlist entry ${target} is retire-last and its reason must name an owner ("owner: ...")`);
    }
    if (EXEMPT_PATHS.has(target) || EXEMPT_PREFIXES.some((prefix) => target.startsWith(prefix))) {
      failures.push(`allowlist entry ${target} sits under an exempt path and must be removed`);
    }
    usable.push(entry);
  }

  for (const [relativePath, found] of hits) {
    if (!usable.some((entry) => entryMatches(entry, relativePath))) {
      failures.push(`unlisted retired identity value in ${relativePath}: ${[...found.values].sort().join(" ")}`);
    }
  }
  for (const entry of usable) {
    const target = entryTarget(entry);
    const covered = files.filter((file) => entryMatches(entry, file));
    const total = covered.reduce((sum, file) => sum + (hits.get(file)?.count ?? 0), 0);
    if (covered.length === 0) {
      failures.push(`allowlist entry ${target} names a missing path`);
    } else if (total === 0) {
      failures.push(`stale allowlist entry ${target}: no file it covers holds a retired value any more`);
    } else if (!Number.isInteger(entry.max_hits) || entry.max_hits < 1) {
      failures.push(`allowlist entry ${target} needs max_hits, a positive integer (the files it covers hold ${total})`);
    } else if (total > entry.max_hits) {
      failures.push(`unlisted retired identity values in allowlisted entry ${target}: ${total} found, max_hits is ${entry.max_hits} (remove the new values; do not raise the ceiling)`);
    } else if (total < entry.max_hits) {
      failures.push(`allowlist entry ${target} holds ${total} retired values, under its max_hits ${entry.max_hits}: lower max_hits to ${total}`);
    }
  }

  const ceiling = usable.reduce((sum, entry) => sum + (Number.isInteger(entry.max_hits) ? entry.max_hits : 0), 0);
  if (Number.isFinite(limits.hits)) {
    if (ceiling > limits.hits) {
      failures.push(`allowlist max_hits add up to ${ceiling}, over HITS_CEILING ${limits.hits} (shrink-only)`);
    } else if (ceiling < limits.hits) {
      failures.push(`allowlist max_hits add up to ${ceiling}, under HITS_CEILING ${limits.hits}: lower HITS_CEILING to ${ceiling}`);
    }
  }
  return failures;
}

/** The allowlist file may hold paths and prose, never a color. */
function allowlistTextFailures(text) {
  const failures = [];
  if (/#[0-9a-f]{3,8}(?![0-9a-f])/i.test(text)) failures.push("allowlist file holds a hex color pattern");
  if (/rgba?\(/i.test(text)) failures.push("allowlist file holds an rgb( pattern");
  return failures;
}

function liveScan() {
  const files = listRepoFiles(ROOT);
  const hits = scanFiles(ROOT, files, buildDeny());
  return { files, hits, allowlist: readJson(ALLOWLIST_PATH) };
}

test("live deny-list scan finds no unlisted retired value", () => {
  const { files, hits, allowlist } = liveScan();
  const unlisted = checkAllowlist(hits, allowlist, files).filter((failure) => failure.startsWith("unlisted"));
  assert.deepEqual(unlisted, []);
});

test("live allowlist entries are current and tagged", () => {
  const { files, hits, allowlist } = liveScan();
  const listProblems = checkAllowlist(hits, allowlist, files).filter((failure) => !failure.startsWith("unlisted"));
  assert.deepEqual(listProblems, []);
  assert.deepEqual(allowlistTextFailures(fs.readFileSync(ALLOWLIST_PATH, "utf8")), []);
  console.log(`retired-identity allowlist entries: ${allowlist.entries.length} of ${ALLOWLIST_CEILING}`);
});

test("deny set and new set are disjoint", () => {
  const { map, brandTokens } = loadLive();
  const deny = buildDeny();
  assert.equal(new Set(DENY_HEX).size, DENY_HEX.length, "deny hexes are unique");
  assert.ok(DENY_HEX.every((hex) => /^[0-9a-f]{6}$/.test(hex)), "deny hexes are bare six-digit values");
  const fresh = allowedHexSet(map, brandTokens);
  assert.deepEqual([...fresh].filter((hex) => deny.hexes.has(hex)), [], "a new value is also denied");
  assert.deepEqual(
    [...fresh].map(hexTriplet).filter((triplet) => deny.triplets.has(triplet)),
    [],
    "a new value shares an rgb triplet with a denied one",
  );
});

// Planted failures and accept cases run through the same listRepoFiles, scanFiles
// and checkAllowlist on a throwaway git tree. Retired values are assembled here.

const treeRoots = [];
after(() => {
  for (const dir of treeRoots) fs.rmSync(dir, { recursive: true, force: true });
});

function makeTree(fileContents) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "scrypath-ui-tokens-"));
  treeRoots.push(dir);
  execFileSync("git", ["init", "-q"], { cwd: dir });
  for (const [relativePath, content] of Object.entries(fileContents)) {
    const absolute = path.join(dir, relativePath);
    fs.mkdirSync(path.dirname(absolute), { recursive: true });
    fs.writeFileSync(absolute, content);
  }
  execFileSync("git", ["add", "-A"], { cwd: dir });
  return dir;
}

function scanTree(dir, entries = []) {
  const files = listRepoFiles(dir);
  const hits = scanFiles(dir, files, buildDeny());
  return checkAllowlist(hits, { schema: ALLOWLIST_SCHEMA, entries }, files, NO_LIMITS);
}

const retired = `#${DENY_HEX[0]}`;
const retiredTriplet = hexTriplet(DENY_HEX[5]).split(",");
const brandPanel = () => resolveBrandHex(readJson(BRAND_TOKENS), "color.light.panel");
const entry = (target, tag = "p187", maxHits = 1) => ({ path: target, tag, reason: "planted fixture entry", max_hits: maxHits });

test("planted retired hex fails", () => {
  const dir = makeTree({ "src/theme.css": `a { color: ${retired}; }\n` });
  assert.ok(anyFailure(scanTree(dir), /unlisted retired identity value in src\/theme\.css/));
});

test("planted retired rgb triplet fails", () => {
  const dir = makeTree({ "src/glow.css": `a { box-shadow: 0 0 4px rgba(${retiredTriplet.join(", ")}, 0.3); }\n` });
  assert.ok(anyFailure(scanTree(dir), /unlisted retired identity value in src\/glow\.css/));
  const spaced = makeTree({ "src/modern.css": `a { color: rgb(${retiredTriplet.join(" ")} / 50%); }\n` });
  assert.ok(anyFailure(scanTree(spaced), /unlisted retired identity value in src\/modern\.css/));
});

test("planted uppercase retired hex fails", () => {
  const dir = makeTree({ "src/Theme.css": `a { color: #${DENY_HEX[3].toUpperCase()}; }\n` });
  assert.ok(anyFailure(scanTree(dir), /unlisted retired identity value in src\/Theme\.css/));
  const alpha = makeTree({ "src/alpha.css": `a { color: ${retired}cc; }\n` });
  assert.ok(anyFailure(scanTree(alpha), /unlisted retired identity value in src\/alpha\.css/));
});

// Phase 189: the retired website palette is the last 18 values of DENY_HEX (positions 30 to 47).
const websiteRetired = DENY_HEX.slice(30, 48);

test("planted old website palette hex fails the deny scan", () => {
  assert.equal(websiteRetired.length, 18, "the retired website palette is 18 values");
  // One value assembled from two pieces, as the guard sources never spell a retired value whole.
  const assembled = ["9f8c", "ff"].join("");
  assert.ok(websiteRetired.includes(assembled), "the assembled value is part of the website palette");
  const dir = makeTree({ "website/src/assets/styles.css": `a { color: #${assembled}; }\n` });
  assert.ok(anyFailure(scanTree(dir), /unlisted retired identity value in website\/src\/assets\/styles\.css/));
  // Every value of the palette is caught, in the stylesheet form the old website used.
  const files = Object.fromEntries(websiteRetired.map((hex, index) => [`website/src/old-${index}.css`, `a { color: #${hex}; }\n`]));
  const failures = scanTree(makeTree(files));
  for (const index of websiteRetired.keys()) {
    assert.ok(anyFailure(failures, new RegExp(`unlisted retired identity value in website/src/old-${index}\\.css`)), `old-${index}.css is reported`);
  }
});

// Phase 191: the last three website values (positions 48 to 50) joined the deny set with the commit
// that deleted the old brand directory, the only other file tree that held them.
const sharedWebsiteRetired = DENY_HEX.slice(48, 51);

test("planted shared website hex fails the deny scan", () => {
  assert.equal(sharedWebsiteRetired.length, 3, "three shared website values joined the deny set");
  const files = Object.fromEntries(sharedWebsiteRetired.map((hex, index) => [`website/src/shared-${index}.css`, `a { color: #${hex}; }\n`]));
  const failures = scanTree(makeTree(files));
  for (const index of sharedWebsiteRetired.keys()) {
    assert.ok(anyFailure(failures, new RegExp(`unlisted retired identity value in website/src/shared-${index}\\.css`)), `shared-${index}.css is reported`);
  }
});

test("accept the re-skinned website source carries no retired value", () => {
  const files = listRepoFiles(ROOT).filter((file) => file.startsWith("website/src/") || file.startsWith("website/scripts/"));
  assert.ok(files.length > 0, "the website source is part of the scan");
  assert.ok(files.includes("website/src/assets/styles.css"), "the stylesheet is scanned");
  const hits = scanFiles(ROOT, files, buildDeny());
  assert.deepEqual(checkAllowlist(hits, { schema: ALLOWLIST_SCHEMA, entries: [] }, files, NO_LIMITS), []);
});

// Forms the first scan missed (phase 186 review WR-07): percent-encoded in a data URI, decimal and percent rgb
// channels, color(srgb), a quoted bare token, a JS literal, and UTF-16 files.
const percentChannels = retiredTriplet.map((channel) => `${((Number(channel) / 255) * 100).toFixed(2)}%`);
const unitChannels = retiredTriplet.map((channel) => (Number(channel) / 255).toFixed(4));

const plantedForms = [
  ["a percent-encoded hash in a data URI", "src/icon.css", `a { background: url("data:image/svg+xml,%3Csvg fill='%23${DENY_HEX[0]}'/%3E"); }\n`],
  ["decimal rgb channels", "src/decimal.css", `a { color: rgb(${retiredTriplet.map((channel) => `${channel}.0`).join(" ")}); }\n`],
  ["percent rgb channels", "src/percent.css", `a { color: rgb(${percentChannels.join(" ")}); }\n`],
  ["color(srgb) channels", "src/srgb.css", `a { color: color(srgb ${unitChannels.join(" ")}); }\n`],
  ["a quoted bare token in JSON", "src/tokens.json", `{"fill": "${DENY_HEX[0].toUpperCase()}"}\n`],
  ["a hex literal in JS", "src/colors.js", `export const old = 0x${DENY_HEX[0]};\n`],
];
for (const [label, file, content] of plantedForms) {
  test(`planted retired value as ${label} fails`, () => {
    const dir = makeTree({ [file]: content });
    assert.ok(anyFailure(scanTree(dir), new RegExp(`unlisted retired identity value in ${file.replace(".", "\\.")}`)));
  });
}

test("planted retired value in UTF-16 files fails instead of being skipped", () => {
  const css = `a { color: ${retired}; }\n`;
  const little = Buffer.from(css, "utf16le");
  const files = {
    "src/le-bom.css": Buffer.concat([Buffer.from([0xff, 0xfe]), little]),
    "src/be-bom.css": Buffer.concat([Buffer.from([0xfe, 0xff]), Buffer.from(little).swap16()]),
    "src/le-no-bom.css": little,
    "src/be-no-bom.css": Buffer.from(little).swap16(),
  };
  const failures = scanTree(makeTree(files));
  for (const file of Object.keys(files)) {
    assert.ok(anyFailure(failures, new RegExp(`unlisted retired identity value in ${file.replace(".", "\\.")}`)), file);
  }
});

test("a NUL byte in a text file that is not UTF-16 is a failure to scan, not a skip", () => {
  const dir = makeTree({ "src/planted.css": Buffer.from(`a { color: ${retired}; }\n/* \0 */\n`) });
  assert.throws(() => scanTree(dir), /src\/planted\.css is a text file with a NUL byte .* cannot be scanned/);
});

test("accept binaries by extension and unknown binaries with a NUL byte", () => {
  const dir = makeTree({
    "src/pic.png": Buffer.concat([Buffer.from([0x89, 0x50, 0, 0]), Buffer.from(retired)]),
    "src/font.woff2": Buffer.concat([Buffer.from([0, 1, 0, 0]), Buffer.from(retired)]),
    "src/blob.dat": Buffer.concat([Buffer.from([0, 1, 2, 3, 0, 5]), Buffer.from(retired)]),
  });
  assert.deepEqual(scanTree(dir), []);
});

test("accept new-identity values in every scanned encoding", () => {
  const brand = brandPanel();
  const channels = [1, 3, 5].map((offset) => Number.parseInt(brand.slice(offset, offset + 2), 16));
  const dir = makeTree({
    "src/new.css": [
      `a { color: ${brand}; background: url("data:image/svg+xml,%3Csvg fill='%23${brand.slice(1)}'/%3E"); }`,
      `b { color: rgb(${channels.map((channel) => `${channel}.0`).join(" ")}); }`,
      `c { color: color(srgb ${channels.map((channel) => (channel / 255).toFixed(4)).join(" ")}); }`,
    ].join("\n"),
    "src/new.json": `{"fill": "${brand.slice(1)}"}\n`,
    "src/new.js": `export const fresh = 0x${brand.slice(1)};\n`,
    "src/new-utf16.css": Buffer.concat([Buffer.from([0xff, 0xfe]), Buffer.from(`a { color: ${brand}; }\n`, "utf16le")]),
  });
  assert.deepEqual(scanTree(dir), []);
});

test("planted retired directory string fails", () => {
  const dir = makeTree({ "docs/guide.md": `See ${RETIRED_DIR}tokens/tokens.css for the old values.\n` });
  assert.ok(anyFailure(scanTree(dir), /unlisted retired identity value in docs\/guide\.md/));
});

test("planted stale allowlist entry fails", () => {
  const dir = makeTree({ "src/clean.css": `a { color: ${brandPanel()}; }\n` });
  assert.ok(anyFailure(scanTree(dir, [entry("src/clean.css")]), /stale allowlist entry src\/clean\.css/));
});

test("planted missing allowlist path fails", () => {
  const dir = makeTree({ "src/clean.css": `a { color: ${brandPanel()}; }\n` });
  assert.ok(anyFailure(scanTree(dir, [entry("src/gone.css")]), /allowlist entry src\/gone\.css names a missing path/));
});

test("planted allowlist ceiling breach fails", () => {
  const dir = makeTree({ "src/a.css": `a { color: ${retired}; }\n`, "src/b.css": `b { color: ${retired}; }\n` });
  const files = listRepoFiles(dir);
  const hits = scanFiles(dir, files, buildDeny());
  const allowlist = { schema: ALLOWLIST_SCHEMA, entries: [entry("src/a.css"), entry("src/b.css")] };
  assert.deepEqual(checkAllowlist(hits, allowlist, files, { ...NO_LIMITS, allowlist: 2 }), []);
  assert.ok(anyFailure(checkAllowlist(hits, allowlist, files, { ...NO_LIMITS, allowlist: 1 }), /over ALLOWLIST_CEILING 1/));
});

test("planted ceiling above live count fails: allowlist entries", () => {
  const dir = makeTree({ "src/a.css": `a { color: ${retired}; }\n`, "src/b.css": `b { color: ${retired}; }\n` });
  const files = listRepoFiles(dir);
  const hits = scanFiles(dir, files, buildDeny());
  const allowlist = { schema: ALLOWLIST_SCHEMA, entries: [entry("src/a.css"), entry("src/b.css")] };
  assert.ok(
    anyFailure(
      checkAllowlist(hits, allowlist, files, { ...NO_LIMITS, allowlist: 3 }),
      /ALLOWLIST_CEILING is 3 but the allowlist has only 2 entries: lower it to 2/,
    ),
  );
});

test("accept brand-only tree", () => {
  const dir = makeTree({
    "src/theme.css": `a { color: ${brandPanel()}; background: rgb(17 17 17); }\n`,
    "src/notes.md": "No retired identity values here.\n",
    "src/blob.bin": Buffer.from([0, 1, 2, 3]),
  });
  assert.deepEqual(scanTree(dir), []);
});

test("accept exempt planning file", () => {
  const dir = makeTree({
    ".planning/notes.md": `Old values ${retired} and ${RETIRED_DIR} live here as a record.\n`,
    "brand/BRAND.md": `The retired lead color was ${retired}.\n`,
    "brand/brand.json": `{"legacy": "${retired}"}\n`,
  });
  assert.deepEqual(scanTree(dir), []);
});

test("accept allowlisted file with hits", () => {
  const dir = makeTree({
    "src/legacy.css": `a { color: ${retired}; }\n`,
    [`${RETIRED_DIR}tokens/x.css`]: `a { color: ${retired}; }\n`,
  });
  const entries = [entry("src/legacy.css"), { prefix: RETIRED_DIR, tag: "retire-last", reason: "owner: a later phase deletes it", max_hits: 1 }];
  assert.deepEqual(scanTree(dir, entries), []);
});

// WR-08 (phase 186 review): the allowlist is path-level, so a retired value added to a file that is already
// listed used to pass. Each entry now carries max_hits, the count of occurrences in the files it covers.
test("planted growth in an already-allowlisted file fails", () => {
  const dir = makeTree({ "src/legacy.css": `a { color: ${retired}; }\nb { color: ${retired}; }\n` });
  assert.deepEqual(scanTree(dir, [entry("src/legacy.css", "p187", 2)]), []);
  assert.ok(
    anyFailure(scanTree(dir, [entry("src/legacy.css", "p187", 1)]), /unlisted retired identity values in allowlisted entry src\/legacy\.css: 2 found, max_hits is 1/),
  );
});

test("planted growth through a different form in a listed file fails", () => {
  const dir = makeTree({ "src/legacy.css": `a { color: ${retired}; background: rgb(${retiredTriplet.join(", ")}); }\n` });
  assert.ok(anyFailure(scanTree(dir, [entry("src/legacy.css", "p187", 1)]), /2 found, max_hits is 1/));
});

test("planted growth inside a prefix entry fails", () => {
  const prefix = { prefix: RETIRED_DIR, tag: "retire-last", reason: "owner: a later phase deletes it", max_hits: 1 };
  const dir = makeTree({
    [`${RETIRED_DIR}a.css`]: `a { color: ${retired}; }\n`,
    [`${RETIRED_DIR}b.css`]: `b { color: ${retired}; }\n`,
  });
  assert.ok(anyFailure(scanTree(dir, [prefix]), /allowlisted entry .* 2 found, max_hits is 1/));
  assert.deepEqual(scanTree(dir, [{ ...prefix, max_hits: 2 }]), []);
});

test("planted hit drop below the ceiling fails until the ceiling is lowered", () => {
  const dir = makeTree({ "src/legacy.css": `a { color: ${retired}; }\nb { color: ${retired}; }\n` });
  assert.ok(
    anyFailure(scanTree(dir, [entry("src/legacy.css", "p187", 3)]), /src\/legacy\.css holds 2 retired values, under its max_hits 3: lower max_hits to 2/),
  );
});

test("planted missing or invalid max_hits fails", () => {
  const dir = makeTree({ "src/legacy.css": `a { color: ${retired}; }\n` });
  const { max_hits: _omitted, ...withoutCeiling } = entry("src/legacy.css");
  assert.ok(anyFailure(scanTree(dir, [withoutCeiling]), /src\/legacy\.css needs max_hits, a positive integer/));
  for (const bad of [0, -1, 1.5, "1", null]) {
    assert.ok(anyFailure(scanTree(dir, [{ ...withoutCeiling, max_hits: bad }]), /needs max_hits/), String(bad));
  }
});

test("planted prefix entry that is not retire-last fails", () => {
  const dir = makeTree({ "src/legacy.css": `a { color: ${retired}; }\n` });
  const failures = scanTree(dir, [{ prefix: "src/", tag: "p187", reason: "planted fixture entry", max_hits: 1 }]);
  assert.ok(anyFailure(failures, /allowlist prefix entry src\/ covers a whole directory and must be tagged retire-last/));
});

test("planted hits ceiling must equal the sum of max_hits", () => {
  const dir = makeTree({ "src/a.css": `a { color: ${retired}; }\n`, "src/b.css": `b { color: ${retired}; }\n` });
  const files = listRepoFiles(dir);
  const hits = scanFiles(dir, files, buildDeny());
  const allowlist = { schema: ALLOWLIST_SCHEMA, entries: [entry("src/a.css"), entry("src/b.css")] };
  assert.deepEqual(checkAllowlist(hits, allowlist, files, { ...NO_LIMITS, hits: 2 }), []);
  assert.ok(anyFailure(checkAllowlist(hits, allowlist, files, { ...NO_LIMITS, hits: 1 }), /add up to 2, over HITS_CEILING 1/));
  assert.ok(anyFailure(checkAllowlist(hits, allowlist, files, { ...NO_LIMITS, hits: 3 }), /under HITS_CEILING 3: lower HITS_CEILING to 2/));
});

// Part 3, N-09 (A11Y-02): focused elements scroll to a position below the sticky header.
//
// What this proves, in plain terms: the stylesheet gives the page a scroll padding that is the
// sticky header's height plus 1rem, and the header height is one variable (4rem, 7rem at 640px
// and below, where the header wraps to two rows), so a keyboard user's focused control is never
// hidden behind the header. The Help page's two old scroll-margin rules are gone, because they
// duplicated that job with hard-coded numbers. The browser measurement of the real header (P-10)
// is a separate check; this one stops the rule from being deleted or hard-coded again.
function stripCssComments(css) {
  return css.replace(/\/\*[\s\S]*?\*\//g, "");
}

// The text inside the braces of every `@media (<query>) {` block, with nested braces matched.
function mediaBlocks(css, query) {
  const blocks = [];
  const opener = new RegExp(`@media\\s*\\(${query}\\)\\s*\\{`, "g");
  let match;
  while ((match = opener.exec(css))) {
    let depth = 1;
    let index = opener.lastIndex;
    while (index < css.length && depth > 0) {
      if (css[index] === "{") depth += 1;
      else if (css[index] === "}") depth -= 1;
      index += 1;
    }
    blocks.push(css.slice(opener.lastIndex, index - 1));
  }
  return blocks;
}

// Flat rules (declaration blocks with no nested braces) whose selector satisfies `selectorTest`.
function flatRules(css, selectorTest) {
  const rules = [];
  for (const match of css.matchAll(/([^{}]+)\{([^{}]*)\}/g)) {
    const selector = match[1].trim().split("\n").map((line) => line.trim()).join(" ");
    if (selectorTest(selector)) rules.push({ selector, body: match[2] });
  }
  return rules;
}

function scrollPaddingFailures(source) {
  const css = stripCssComments(source);
  const failures = [];
  const htmlRules = flatRules(css, (selector) => /^html\b/.test(selector));

  if (!htmlRules.some((rule) => /scroll-padding-top:\s*calc\(\s*var\(--ops-header-h\)\s*\+\s*1rem\s*\)/.test(rule.body))) {
    failures.push("no html rule sets scroll-padding-top to calc(var(--ops-header-h) + 1rem)");
  }
  if (!htmlRules.some((rule) => /--ops-header-h:\s*4rem\b/.test(rule.body))) {
    failures.push("no html rule declares --ops-header-h as 4rem");
  }
  // A wide screen has no top bar: the sidebar carries the brand, the command hint and the
  // preferences, so the plain 1rem is enough.
  const wide = mediaBlocks(css, "min-width:\\s*1024px");
  const wideHtml = wide.flatMap((block) => flatRules(block, (selector) => /^html\b/.test(selector)));
  if (!wideHtml.some((rule) => /scroll-padding-top:\s*1rem\b/.test(rule.body))) {
    failures.push("no html rule inside @media (min-width: 1024px) sets the plain 1rem");
  }
  if (!flatRules(css, (selector) => selector === ".ops-header").some((rule) => /min-height:\s*var\(--ops-header-h\b/.test(rule.body))) {
    failures.push(".ops-header does not take its min-height from --ops-header-h");
  }
  for (const rule of flatRules(css, (selector) => /\.ops-help/.test(selector))) {
    if (/scroll-margin-top\s*:/.test(rule.body)) failures.push(`${rule.selector} still declares a scroll margin`);
  }
  return failures;
}

const SCROLL_PADDING_FIXTURE = `
html:has(.ops-shell) { --ops-header-h: 4rem; scroll-padding-top: calc(var(--ops-header-h) + 1rem); }
@media (min-width: 1024px) { html:has(.ops-shell) { scroll-padding-top: 1rem; } }
.ops-header { min-height: var(--ops-header-h, 4rem); }
`;

test("live scroll padding clears the sticky header", () => {
  const failures = scrollPaddingFailures(fs.readFileSync(APP_CSS, "utf8"));
  assert.deepEqual(failures, []);
});

test("planted missing scroll padding fails", () => {
  assert.deepEqual(scrollPaddingFailures(SCROLL_PADDING_FIXTURE), []);

  const noPadding = SCROLL_PADDING_FIXTURE.replace(/scroll-padding-top:[^;]*;/, "");
  assert.ok(scrollPaddingFailures(noPadding).some((message) => /no html rule sets scroll-padding-top/.test(message)));

  const hardCoded = SCROLL_PADDING_FIXTURE.replace("calc(var(--ops-header-h) + 1rem)", "5rem");
  assert.ok(scrollPaddingFailures(hardCoded).some((message) => /no html rule sets scroll-padding-top/.test(message)));

  const noWide = SCROLL_PADDING_FIXTURE.replace(
    "@media (min-width: 1024px) { html:has(.ops-shell) { scroll-padding-top: 1rem; } }",
    ""
  );
  assert.ok(scrollPaddingFailures(noWide).some((message) => /plain 1rem/.test(message)));

  const detached = SCROLL_PADDING_FIXTURE.replace("var(--ops-header-h, 4rem)", "4rem");
  assert.ok(scrollPaddingFailures(detached).some((message) => /min-height from --ops-header-h/.test(message)));

  const helpMargin = `${SCROLL_PADDING_FIXTURE}\n.ops-help-content [id] { scroll-margin-top: 4rem; }\n`;
  assert.ok(scrollPaddingFailures(helpMargin).some((message) => /still declares a scroll margin/.test(message)));

  assert.ok(scrollPaddingFailures("/* html { scroll-padding-top: calc(var(--ops-header-h) + 1rem); } */").length > 0);
});

// ---------------------------------------------------------------------------
// N-08: every hex literal in app.css is a brand value, black, white or a declared target
// (Phase 187, SKIN-01)
//
// The theme-block checks above only look at the values of the two theme plugin blocks. This one
// reads the whole stylesheet: every `#rrggbb`, `#rgb` or percent-encoded `%23rrggbb` literal
// anywhere, in a rule or a data URI, must be a hex from brand/tokens.json, a derive or local
// target declared in the token map, or `#000` or `#fff` (and their six-digit forms). Eight-digit
// alpha hexes and any other short hex fail, so an old color cannot come back inside a rule the
// theme checks never read. Comments are not literals.
// ---------------------------------------------------------------------------

const BLACK_WHITE_HEX = new Set(["#000", "#fff", "#000000", "#ffffff"]);
const CSS_HEX_LITERAL = /(?:#|%23)(?:[0-9a-f]{8}|[0-9a-f]{6}|[0-9a-f]{3,4})(?![0-9a-z_-])/gi;

function cssHexLiteralFailures(css, allowed) {
  const failures = [];
  const seen = new Set();
  for (const match of stripCssComments(css).matchAll(CSS_HEX_LITERAL)) {
    const literal = lower(match[0].replace(/^%23/i, "#"));
    if (BLACK_WHITE_HEX.has(literal) || allowed.has(literal) || seen.has(literal)) continue;
    seen.add(literal);
    failures.push(`app.css holds ${match[0]}, which is not a brand token, #000, #fff or a declared token-map target`);
  }
  return failures;
}

test("live app.css hex literals are brand or declared", () => {
  const { map, brandTokens } = loadLive();
  assert.deepEqual(cssHexLiteralFailures(fs.readFileSync(APP_CSS, "utf8"), allowedHexSet(map, brandTokens)), []);
});

test("planted retired hex in app.css fails", () => {
  const { map, brandTokens } = fixtures();
  const allowed = allowedHexSet(map, brandTokens);
  const fails = (css) => cssHexLiteralFailures(css, allowed).length;

  // Accepted: a brand hex in either case, a declared target, black and white in both forms, and a
  // retired value that only appears in a comment.
  const accepted = [
    ".a { color: #FFFFFF; background: #101010; border-color: #334455; }",
    ".b { color: #000; background: #fff; outline-color: #000000; box-shadow: 0 0 0 1px #ffffff; }",
    `/* history: the old identity used ${retired} */ .c { color: red; }`,
  ];
  for (const css of accepted) assert.equal(fails(css), 0, css);

  // Rejected: the retired hex in a rule, percent-encoded inside a data URI, in upper case, an
  // eight-digit alpha form of an allowed hex, and an arbitrary short hex.
  const rejected = [
    `.d { color: ${retired}; }`,
    `.e { background-image: url("data:image/svg+xml,%3Csvg fill='%23${DENY_HEX[0]}'/%3E"); }`,
    `.f { color: ${retired.toUpperCase()}; }`,
    ".g { color: #101010cc; }",
    ".h { color: #abc; }",
  ];
  for (const css of rejected) assert.ok(fails(css) > 0, css);
});

// ---------------------------------------------------------------------------
// N-13: spacing stays on the 4 px grid (Phase 187, SKIN-06)
//
// Two checks, both read from scrypath_ops/assets/css/app.css with comments removed.
//
// 1. Every spacing custom property (`--spacing-*`, `--control-h-*`, `--control-pad-*` and
//    `--ops-sidebar-width`) is a plain px or rem length that is a multiple of 4 px. Two named
//    exceptions exist and are pinned to their value: `--spacing-ops-field` is 6 px and
//    `--control-pad-x-sm` is 10 px. A new token off the grid, an exception that moved, or an
//    exception that no longer exists all fail.
// 2. The number of padding, margin and gap literals that are not a multiple of 4 px can only
//    fall. SPACING_OFFGRID_CEILING is the count printed on the first run; it is exact in both
//    directions (a lower live count fails until the ceiling is lowered), like the ceilings
//    above. The one value exempted by name is 14 px (`.875rem`) as the block padding of
//    `.ops-failed-row` and `.ops-saved-search-row`; 14 px anywhere else counts toward the
//    ceiling. Percentages, `var()` references, zero and `auto` are not literals, and 2 px
//    border and outline widths are not spacing.
// ---------------------------------------------------------------------------

const GRID_PX = 4;
const SPACING_EXCEPTIONS = new Map([
  ["--spacing-ops-field", 6],
  ["--control-pad-x-sm", 10],
]);
const SPACING_TOKEN = /^--(?:spacing-[a-z0-9-]+|control-h-[a-z0-9-]+|control-pad-[a-z0-9-]+|ops-sidebar-width)$/;
const SPACING_PROPERTY =
  /^(?:padding|margin)(?:-(?:top|right|bottom|left|inline|block)(?:-(?:start|end))?)?$|^(?:gap|row-gap|column-gap)$/;
const SPACING_LENGTH = /(?<![\w.#-])(-?\d*\.?\d+)(px|rem|em)\b/g;
const FOURTEEN_PX_RULES = new Set([".ops-failed-row", ".ops-saved-search-row"]);
const FOURTEEN_PX_PROPERTIES = new Set(["padding", "padding-block", "padding-top", "padding-bottom"]);

// Baseline recorded on the first run of N-13 (Plan 09): 37 literals. Lower it when one moves onto the grid.
const SPACING_OFFGRID_CEILING = 36;

function lengthPx(number, unit) {
  const px = unit === "px" ? number : number * 16;
  return Math.round(px * 1000) / 1000;
}

function spacingTokenFailures(css) {
  const failures = [];
  const declared = new Set();
  for (const match of stripCssComments(css).matchAll(/(?<![\w-])(--[a-z0-9-]+)\s*:\s*([^;}]+)/gi)) {
    const [, name, raw] = match;
    if (!SPACING_TOKEN.test(name)) continue;
    declared.add(name);
    const value = raw.trim();
    const length = value.match(/^(-?\d*\.?\d+)(px|rem)$/);
    if (!length) {
      failures.push(`${name} is ${value}, not a plain px or rem length`);
      continue;
    }
    const px = lengthPx(Number(length[1]), length[2]);
    const exception = SPACING_EXCEPTIONS.get(name);
    if (exception !== undefined) {
      if (px !== exception) failures.push(`${name} is ${px}px but its named exception is ${exception}px`);
    } else if (px % GRID_PX !== 0) {
      failures.push(`${name} is ${px}px, not a multiple of ${GRID_PX}px`);
    }
  }
  for (const name of SPACING_EXCEPTIONS.keys()) {
    if (!declared.has(name)) failures.push(`${name} is not declared: remove its named exception`);
  }
  return failures;
}

// Each padding, margin or gap length literal that is off the grid, as `selector { property: literal }`.
function offGridSpacingLiterals(css) {
  const hits = [];
  for (const rule of stripCssComments(css).matchAll(/([^{};]+)\{([^{}]*)\}/g)) {
    const selectors = rule[1].split(",").map((selector) => selector.replace(/\s+/g, " ").trim());
    for (const declaration of rule[2].split(";")) {
      const colon = declaration.indexOf(":");
      if (colon < 0) continue;
      const property = declaration.slice(0, colon).trim().toLowerCase();
      if (!SPACING_PROPERTY.test(property)) continue;
      const value = declaration.slice(colon + 1).replace(/!important/i, "");
      for (const length of value.matchAll(SPACING_LENGTH)) {
        const px = Math.abs(lengthPx(Number(length[1]), length[2]));
        if (px === 0 || px % GRID_PX === 0) continue;
        const named = px === 14 && FOURTEEN_PX_PROPERTIES.has(property) && selectors.every((selector) => FOURTEEN_PX_RULES.has(selector));
        if (named) continue;
        hits.push(`${selectors.join(", ")} { ${property}: ${length[0]} }`);
      }
    }
  }
  return hits;
}

test("live spacing tokens stay on the 4 px grid", () => {
  assert.deepEqual(spacingTokenFailures(fs.readFileSync(APP_CSS, "utf8")), []);
});

test("live off-grid spacing literals stay at the ceiling", () => {
  const hits = offGridSpacingLiterals(fs.readFileSync(APP_CSS, "utf8"));
  assert.ok(
    hits.length <= SPACING_OFFGRID_CEILING,
    `${hits.length} off-grid padding, margin and gap literals exceed SPACING_OFFGRID_CEILING ${SPACING_OFFGRID_CEILING} (shrink-only):\n${hits.join("\n")}`,
  );
  assert.equal(
    hits.length,
    SPACING_OFFGRID_CEILING,
    `SPACING_OFFGRID_CEILING is ${SPACING_OFFGRID_CEILING} but only ${hits.length} literals are off the grid: lower it to ${hits.length}`,
  );
});

test("planted off-grid spacing token fails", () => {
  const onGrid = `@theme {
  --spacing-ops-1: 0.25rem; --spacing-ops-field: 0.375rem; --control-h-md: 2.5rem;
  --control-pad-x-sm: 0.625rem; --ops-sidebar-width: 17rem; --control-h-xs: 28px;
}
.ops-failed-row { padding-block: .875rem; gap: .5rem; }
.ops-saved-search-row { padding: .875rem .75rem; margin: 0 -.5rem; }
.ops-a { padding: var(--spacing-ops-2) 12px; margin-inline: auto; width: 33px; border-width: 2px; }
/* .ops-comment { padding: .3rem; } */`;

  // Accepted: on-grid tokens, both named exceptions at their value, 14px as the named block padding,
  // negative and var() values, and an off-grid literal that only appears in a comment or a width.
  assert.deepEqual(spacingTokenFailures(onGrid), []);
  assert.deepEqual(offGridSpacingLiterals(onGrid), []);

  // Planted tokens.
  const token = (from, to) => spacingTokenFailures(onGrid.replace(from, to));
  assert.ok(token("--spacing-ops-1: 0.25rem", "--spacing-ops-7: 0.4375rem").some((m) => /--spacing-ops-7 is 7px, not a multiple of 4px/.test(m)));
  assert.ok(token("--control-h-md: 2.5rem", "--control-h-md: 41px").some((m) => /--control-h-md is 41px/.test(m)));
  assert.ok(token("--ops-sidebar-width: 17rem", "--ops-sidebar-width: 17.1rem").some((m) => /--ops-sidebar-width is 273.6px/.test(m)));
  assert.ok(token("--spacing-ops-field: 0.375rem", "--spacing-ops-field: 0.5rem").some((m) => /named exception is 6px/.test(m)));
  assert.ok(token("--control-pad-x-sm: 0.625rem;", "").some((m) => /--control-pad-x-sm is not declared/.test(m)));
  assert.ok(token("--control-h-md: 2.5rem", "--control-h-md: calc(2rem + 7px)").some((m) => /not a plain px or rem length/.test(m)));

  // Planted literals: each of these adds exactly one off-grid literal.
  const literal = (rule) => offGridSpacingLiterals(`${onGrid}\n${rule}`);
  assert.equal(literal(".ops-b { padding: .3rem; }").length, 1);
  assert.equal(literal(".ops-c { gap: 5px .5rem; }").length, 1);
  assert.equal(literal(".ops-d { column-gap: .875rem; }").length, 1, "14px is exempt only as block padding");
  assert.equal(literal(".ops-e { margin-block: .875rem; }").length, 1, "14px margin is not the named exception");
  assert.equal(literal(".ops-failed-row__facts { padding-block: .875rem; }").length, 1, "14px padding in another rule counts");
  assert.equal(literal(".ops-failed-row, .ops-other { padding-block: .875rem; }").length, 1, "a shared rule is not the named rule");
  assert.equal(literal(".ops-f { padding-inline-start: -.1875rem 7px; }").length, 2);
});

// ---------------------------------------------------------------------------
// N-11: the compiled CSS can only lose unscoped selectors and dual dark rules (Phase 187, A11Y-04)
//
// The ops stylesheet is linked into a host application's page on `/admin/search*`, so any rule
// that is not tied to an `.ops-` class can restyle host elements on those pages (the host
// contract spec proves the host's own routes load no ops sheet at all). Two counts are read from
// the compiled CSS (`scrypath_ops/priv/static/assets/css/app.css`) and can only fall:
//
// 1. Unscoped selector parts. A selector part (one entry of a comma list, in a rule at any
//    depth) is unscoped when its subject, the last compound selector, is `*`, a pseudo-element
//    (`::x`, or `:before`, `:after`, `:first-line`, `:first-letter`), `:root`, `:host`, `html`,
//    `body` or `[data-theme...]`, and no `.ops-` class appears anywhere in the same selector part
//    (`.ops-shell *` is scoped; `*` is not). Rules inside `@keyframes`, `@font-face` and `@property`
//    are not selectors and are skipped. Nested `&` rules take their parent's scope and are skipped.
// 2. Dual dark rules. A rule whose parts all start with `[data-theme="dark"]` that has a twin
//    inside `@media (prefers-color-scheme: dark)` written with `html:not([data-theme="light"])` in
//    place of the prefix: the same declarations maintained twice. The theme plugin block (it also
//    lists `:root:has(...)`) is not one of these.
//
// UNSCOPED_SELECTOR_CEILING and DUAL_DARK_RULE_CEILING are the counts printed on the first run. Like
// the ceilings above, each is exact in both directions: growth fails, and a lower live count fails
// until the ceiling is lowered to the printed number. They may only fall.
// ---------------------------------------------------------------------------

// First-run counts (Plan 11): 54 selector parts, among them the Tailwind preflight, the vendored
// daisyUI theme plugin blocks and `:root` or `html` rules the ops theme needs; 12 dual dark rules
// (the earlier research count of 23 predates the Plan 5 to 8 retirements). They may only fall.
const UNSCOPED_SELECTOR_CEILING = 54;
const DUAL_DARK_RULE_CEILING = 12;

const SKIPPED_AT_RULES = /^@(?:keyframes|-webkit-keyframes|font-face|property|font-palette-values|counter-style)\b/;
const DARK_PREFIX = '[data-theme="dark"]';
const DARK_MEDIA_PREFIX = 'html:not([data-theme="light"])';

/** Splits on a separator that sits outside parentheses, brackets and quotes. */
function splitTopLevel(text, separator) {
  const parts = [];
  let depth = 0;
  let quote = null;
  let buffer = "";
  for (let i = 0; i < text.length; i += 1) {
    const c = text[i];
    if (quote) {
      buffer += c;
      if (c === "\\") {
        buffer += text[i + 1] ?? "";
        i += 1;
      } else if (c === quote) {
        quote = null;
      }
      continue;
    }
    if (c === '"' || c === "'") quote = c;
    else if (c === "(" || c === "[") depth += 1;
    else if (c === ")" || c === "]") depth = Math.max(0, depth - 1);
    if (depth === 0 && c === separator) {
      parts.push(buffer);
      buffer = "";
    } else {
      buffer += c;
    }
  }
  parts.push(buffer);
  return parts.map((part) => part.trim()).filter(Boolean);
}

/** The last compound selector of a complex selector: what follows the last combinator. */
function subjectCompound(part) {
  let depth = 0;
  let cut = 0;
  for (let i = 0; i < part.length; i += 1) {
    const c = part[i];
    if (c === "(" || c === "[") depth += 1;
    else if (c === ")" || c === "]") depth = Math.max(0, depth - 1);
    else if (depth === 0 && (c === " " || c === ">" || c === "+" || c === "~")) cut = i + 1;
  }
  return part.slice(cut).trim();
}

function isUnscopedSelectorPart(part) {
  if (/\.ops-/.test(part)) return false;
  const subject = subjectCompound(part);
  if (subject.startsWith("&")) return false;
  const universalOrTag = /^(\*|[a-z][a-z0-9-]*)?/i.exec(subject)[0].toLowerCase();
  if (universalOrTag === "*" || universalOrTag === "html" || universalOrTag === "body") return true;
  if (/^:(?:root|host)\b/.test(subject) || /^:where\(\s*:root\s*\)/.test(subject)) return true;
  if (subject.startsWith("[data-theme")) return true;
  return /::[a-z-]+/i.test(subject) || /:(?:before|after|first-line|first-letter)\b/i.test(subject);
}

/**
 * Every top-level style rule with declarations, with its @-rule ancestors. Keyframe-like at-rule
 * bodies are skipped, and so is every rule nested inside another style rule (`&:hover`,
 * `> .child`, `+ .step:before`): a nested rule takes its parent's scope, and the parent is counted.
 */
function styleRules(css) {
  const rules = [];
  const walk = (node, ancestors) => {
    const isAtRule = node.head.startsWith("@");
    if (isAtRule && SKIPPED_AT_RULES.test(node.head)) return;
    if (node.head && !isAtRule) {
      if (node.decls.length > 0) rules.push({ head: node.head, parts: splitTopLevel(node.head, ","), ancestors });
      return;
    }
    for (const child of node.children) walk(child, node.head ? [...ancestors, node.head] : ancestors);
  };
  walk(parseCssBlocks(css), []);
  return rules;
}

function unscopedSelectorParts(css) {
  const found = [];
  for (const rule of styleRules(css)) {
    for (const part of rule.parts) if (isUnscopedSelectorPart(part)) found.push(part);
  }
  return found;
}

const inDarkMedia = (rule) => rule.ancestors.some((head) => /^@media\s*\(\s*prefers-color-scheme\s*:\s*dark\s*\)/.test(head));

function dualDarkRules(css) {
  const rules = styleRules(css);
  const twinNormalized = (head) => splitTopLevel(head, ",").join(",\n");
  const twins = new Set(rules.filter(inDarkMedia).map((rule) => twinNormalized(rule.head)));
  const dual = [];
  for (const rule of rules) {
    if (inDarkMedia(rule) || !rule.parts.every((part) => part === DARK_PREFIX || part.startsWith(`${DARK_PREFIX} `))) continue;
    const twin = rule.parts.map((part) => `${DARK_MEDIA_PREFIX}${part.slice(DARK_PREFIX.length)}`).join(",\n");
    if (twins.has(twin)) dual.push(rule.head);
  }
  return dual;
}

function ratchetFailures(label, ceilingName, count, ceiling, items) {
  const failures = [];
  if (count > ceiling) {
    failures.push(`${count} ${label} exceed ${ceilingName} ${ceiling} (shrink-only):\n${items.join("\n")}`);
  } else if (count < ceiling) {
    failures.push(`${ceilingName} is ${ceiling} but only ${count} ${label} remain: lower it to ${count}`);
  }
  return failures;
}

const unscopedFailures = (css) => {
  const found = unscopedSelectorParts(css);
  return ratchetFailures("unscoped selector parts", "UNSCOPED_SELECTOR_CEILING", found.length, UNSCOPED_SELECTOR_CEILING, found);
};
const dualDarkFailures = (css) => {
  const found = dualDarkRules(css);
  return ratchetFailures("dual dark rules", "DUAL_DARK_RULE_CEILING", found.length, DUAL_DARK_RULE_CEILING, found);
};

test("live unscoped selectors stay at the ceiling", () => {
  assert.deepEqual(unscopedFailures(fs.readFileSync(BUILT_CSS, "utf8")), []);
});

test("live dual dark rules stay at the ceiling", () => {
  assert.deepEqual(dualDarkFailures(fs.readFileSync(BUILT_CSS, "utf8")), []);
});

test("planted unscoped selector fails and scoped selectors do not count", () => {
  const live = fs.readFileSync(BUILT_CSS, "utf8");
  const scoped = `
.ops-shell *, .ops-shell ::after { box-sizing: border-box; }
.ops-card::before { content: ""; }
@keyframes spin { from { transform: none; } to { transform: none; } }
.ops-a { &:hover { color: red; } }
@media (min-width: 40rem) { .ops-b > * { margin: 0; } }`;
  assert.deepEqual(unscopedSelectorParts(scoped), [], "a part with an .ops- class, a keyframe step and a nested rule are not unscoped");

  const before = unscopedSelectorParts(live).length;
  const unscoped = ["* { margin: 0; }", "html { color: red; }", "body, .host-card { margin: 0; }", ":root { --x: 1; }", ":host { --x: 1; }",
    "[data-theme=\"dark\"] { --x: 1; }", ".btn::after { content: \"\"; }", "a::selection { color: red; }", "@media (min-width: 40rem) { * { margin: 0; } }"];
  for (const rule of unscoped) {
    const planted = `${live}\n${rule}`;
    assert.ok(unscopedSelectorParts(planted).length > before, `planted rule is counted: ${rule}`);
    assert.ok(
      unscopedFailures(planted).some((message) => /exceed UNSCOPED_SELECTOR_CEILING \d+ \(shrink-only\)/.test(message)),
      `planted rule fails the ratchet: ${rule}`,
    );
  }
});

test("planted dual dark rule fails and a lone dark rule does not count", () => {
  const live = fs.readFileSync(BUILT_CSS, "utf8");
  const before = dualDarkRules(live).length;
  const lone = `${live}\n[data-theme="dark"] .ops-lone { color: red; }`;
  assert.equal(dualDarkRules(lone).length, before, "a dark rule with no media twin is not dual");

  const planted = `${live}
[data-theme="dark"] .ops-planted { color: red; }
@media (prefers-color-scheme: dark) {
  html:not([data-theme="light"]) .ops-planted { color: red; }
}`;
  assert.equal(dualDarkRules(planted).length, before + 1);
  assert.ok(dualDarkFailures(planted).some((message) => /exceed DUAL_DARK_RULE_CEILING \d+ \(shrink-only\)/.test(message)));
});

// ---------------------------------------------------------------------------
// Phase 191: source invariants for ops-authored source (CLEAN-04)
// ---------------------------------------------------------------------------
//
// What this proves, in plain terms: the source ScrypathOps authors (the Elixir and HEEx under
// scrypath_ops/lib, the JavaScript under scrypath_ops/assets/js without vendored files, and
// scrypath_ops/assets/css/app.css) declares no font size under 12 px, no arbitrary text-[ length,
// no uppercase, no infinite iteration and no caller that asks for size :xs. Every font-size is
// resolved through the --text-* custom properties of the tree's app.css; a percent, em, calc( or
// clamp( value cannot be resolved here, so it fails closed. Every --text-* token declared in app.css
// is held to the same floor whether or not a var() names it, because in Tailwind v4 the token is also
// a utility class. app.css @apply lists are read like class attributes, the animate-spin, animate-ping,
// animate-pulse and animate-bounce utilities count as infinite iteration, and CSS property names and
// keywords match without regard to case.
//
// What it does not prove: rendered size. These checks read source declarations. A caller-supplied
// variant that emits the daisyUI btn-xs class (11 px) is caught only by the size :xs caller check
// and by the browser spec on the advisory lane; computed size stays browser-only. The tracked built
// CSS, vendored files and the demo host CSS are outside the scope on purpose (they carry daisyUI
// defaults such as infinite spinners and percent sizes). Also not read: camelCase style.fontSize
// assignments in JavaScript, a font shorthand inside a JavaScript string, and prose in strings or
// docstrings (only comments are stripped). A comment marker inside a string is treated as a comment
// start, which can only hide a real violation on the same line; the live tests and the accept cases
// bound that risk.

const OPS_APP_CSS = "scrypath_ops/assets/css/app.css";
const FONT_FLOOR_PX = 12;
const REM_PX = 16;
const FONT_CHAIN_DEPTH = 8;
const OPS_INVARIANT = {
  floor: "12 px font-size floor",
  arbitrary: "no arbitrary text size",
  uppercase: "no uppercase",
  infinite: "no infinite iteration",
  xs: "no size xs caller",
};

// Linear patterns: no nested quantifiers. CSS property names and keywords and HTML attribute names
// are case-insensitive, so the font-size, font, style and text-transform patterns carry the i flag;
// class names (uppercase, text-[, animate-*) and custom properties are case-sensitive and do not.
const CSS_FONT_SIZE = /(?<![\w-])font-size\s*:\s*([^;}]*)/gi;
const TEXT_FONT_SIZE = /(?<![\w-])font-size\s*:\s*([^;"'`}\n]*)/gi;
const CSS_FONT_SHORTHAND = /(?<![\w-])font\s*:\s*([^;}]*)/gi;
const STYLE_ATTRIBUTE = /(?<![\w-])style\s*=\s*(?:"([^"]*)"|'([^']*)')/gi;
const STYLE_FONT_SHORTHAND = /(?<![\w-])font\s*:\s*([^;"']*)/gi;
const CUSTOM_PROPERTY = /(?<![\w-])(--[\w-]+)\s*:\s*([^;}]+)/g;
const ARBITRARY_TEXT_SIZE = /text-\[(?:\d|calc|clamp|length:|min|max)/g;
const UPPERCASE_TOKEN = /(?<![\w-])uppercase(?![\w-])/g;
const UPPERCASE_DECLARATION = /text-transform\s*:\s*uppercase/gi;
const INFINITE_WORD = /\binfinite\b/g;
// Tailwind's built-in utilities that iterate forever without the word infinite in the source.
const ANIMATION_UTILITY = /(?<![\w-])animate-(?:spin|ping|pulse|bounce)(?![\w-])/g;
const SIZE_XS_KEYWORD = /size:\s*:xs\b/g;
const SIZE_XS_ATTRIBUTE = /size=\{\s*:xs\s*\}/g;

/**
 * The ops-authored source among a repo file list (D-08): .ex and .heex under scrypath_ops/lib, .js under
 * scrypath_ops/assets/js outside any vendor directory, and exactly the source app.css. Never the tracked
 * built CSS, scrypath_ops/assets/vendor or anything under examples/ (demo host CSS).
 */
function opsSourceFiles(files) {
  return files.filter((file) => {
    if (file === OPS_APP_CSS) return true;
    if (file.startsWith("scrypath_ops/lib/")) return file.endsWith(".ex") || file.endsWith(".heex");
    if (file.startsWith("scrypath_ops/assets/js/")) return file.endsWith(".js") && !file.split("/").includes("vendor");
    return false;
  });
}

// Replace every comment character with a space and keep each newline, so line numbers stay true.
const blank = (match) => match.replace(/[^\n]/g, " ");
const BLOCK_COMMENT = /\/\*[\s\S]*?\*\//g;
const JS_LINE_COMMENT = /(^|\s)\/\/[^\n]*/gm;
const ELIXIR_COMMENT = /(^|\s)#(?!\{)[^\n]*/gm;
const HEEX_COMMENT = /<%!--[\s\S]*?--%>/g;
const HTML_COMMENT = /<!--[\s\S]*?-->/g;

/** Source text with its comments blanked, per file kind (CSS, JS, Elixir, HEEx). */
function blankComments(text, extension) {
  switch (extension) {
    case ".css":
      return text.replace(BLOCK_COMMENT, blank);
    case ".js":
      return text.replace(BLOCK_COMMENT, blank).replace(JS_LINE_COMMENT, blank);
    case ".ex":
      // An Elixir file may hold a ~H template, so the template comment forms are blanked too.
      return text.replace(HEEX_COMMENT, blank).replace(HTML_COMMENT, blank).replace(ELIXIR_COMMENT, blank);
    case ".heex":
      return text.replace(HEEX_COMMENT, blank).replace(HTML_COMMENT, blank);
    default:
      return text;
  }
}

function lineAt(text, index) {
  return text.slice(0, index).split("\n").length;
}

/** Every custom property declared in the tree's app.css: name to the list of values declared for it. */
function opsCustomProperties(root) {
  const props = new Map();
  let css;
  try {
    css = fs.readFileSync(path.join(root, OPS_APP_CSS), "utf8");
  } catch (error) {
    if (error.code === "ENOENT") return props;
    throw error;
  }
  for (const match of blankComments(css, ".css").matchAll(CUSTOM_PROPERTY)) {
    props.set(match[1], [...(props.get(match[1]) ?? []), match[2].trim()]);
  }
  return props;
}

/**
 * Resolve a font-size value to pixels: { px } or { error }. inherit passes. A percent, em, calc( or
 * clamp( value, a keyword, a missing or cyclic custom property and any other unit are unresolvable and
 * fail closed. var(--name) resolves through the custom properties; a property declared more than once
 * resolves to its smallest value.
 */
function resolveFontSize(raw, props, depth = 0) {
  const value = raw.replace(/\s*!important\s*$/i, "").trim().replace(/\s+/g, " ");
  if (value === "inherit") return { px: Infinity };
  if (value === "") return { error: "unresolvable (empty value)" };
  if (/%|calc\(|clamp\(/i.test(value) || /(?:^|[^a-z])\d*\.?\d+em\b/i.test(value)) {
    return { error: "unresolvable (percent, em, calc( and clamp( values are never resolved here)" };
  }
  const reference = value.match(/^var\(\s*(--[\w-]+)\s*\)$/);
  if (reference) {
    if (depth >= FONT_CHAIN_DEPTH) return { error: `unresolvable (the ${reference[1]} chain is cyclic or deeper than ${FONT_CHAIN_DEPTH})` };
    const declared = props.get(reference[1]);
    if (declared === undefined) return { error: `unresolvable (app.css declares no ${reference[1]})` };
    let smallest = Infinity;
    for (const candidate of declared) {
      const outcome = resolveFontSize(candidate, props, depth + 1);
      if (outcome.error !== undefined) return outcome;
      smallest = Math.min(smallest, outcome.px);
    }
    return { px: smallest };
  }
  const literal = value.match(/^(\d*\.?\d+)(px|rem)$/i);
  if (literal) return { px: Number(literal[1]) * (literal[2].toLowerCase() === "rem" ? REM_PX : 1) };
  return { error: "unresolvable (not a px or rem literal, inherit or var() chain)" };
}

const shorthandCarriesSize = (value) => value.replace(/\s*!important\s*$/i, "").trim() !== "inherit";

/** Violations in the ops-authored source of a tree, as "[invariant] path:line message" strings. */
function opsSourceFailures(root, files) {
  const failures = [];
  const props = opsCustomProperties(root);
  for (const relativePath of opsSourceFiles(files)) {
    const absolute = path.join(root, relativePath);
    let stat;
    try {
      stat = fs.lstatSync(absolute);
    } catch (error) {
      if (error.code === "ENOENT") continue;
      throw error;
    }
    if (!stat.isFile()) continue;
    if (stat.size > MAX_SCAN_BYTES) {
      throw new Error(`${relativePath} is ${stat.size} bytes, over the ${MAX_SCAN_BYTES} byte scan limit`);
    }
    const extension = path.extname(relativePath);
    const text = blankComments(fs.readFileSync(absolute, "utf8"), extension);
    const report = (invariant, index, message) => failures.push(`[${invariant}] ${relativePath}:${lineAt(text, index)} ${message}`);

    for (const match of text.matchAll(extension === ".css" ? CSS_FONT_SIZE : TEXT_FONT_SIZE)) {
      const outcome = resolveFontSize(match[1], props);
      const shown = match[1].trim();
      if (outcome.error !== undefined) report(OPS_INVARIANT.floor, match.index, `font-size ${shown} is ${outcome.error}`);
      else if (outcome.px < FONT_FLOOR_PX) report(OPS_INVARIANT.floor, match.index, `font-size ${shown} resolves to ${outcome.px} px, below ${FONT_FLOOR_PX} px`);
    }
    // In Tailwind v4 a --text-* token is itself the utility class (--text-ops-tiny makes text-ops-tiny), so a
    // token only a class consumes never reaches a font-size declaration. Every declared size token is held to
    // the floor, used or not. A companion property such as --text-ops-sm--line-height carries a line height or
    // letter spacing, not a size, and is skipped. The namespace is reserved for sizes: a --text-* property
    // that is not a px or rem size fails closed.
    if (extension === ".css") {
      for (const match of text.matchAll(CUSTOM_PROPERTY)) {
        const name = match[1];
        if (!name.startsWith("--text-") || name.slice(2).includes("--")) continue;
        const value = match[2].trim();
        const outcome = resolveFontSize(value, props);
        if (outcome.error !== undefined) report(OPS_INVARIANT.floor, match.index, `size token ${name}: ${value} is ${outcome.error}`);
        else if (outcome.px < FONT_FLOOR_PX) report(OPS_INVARIANT.floor, match.index, `size token ${name}: ${value} resolves to ${outcome.px} px, below ${FONT_FLOOR_PX} px`);
      }
    }
    // A font shorthand carries a size that a font-size scan does not see: CSS, and style attributes.
    if (extension === ".css") {
      for (const match of text.matchAll(CSS_FONT_SHORTHAND)) {
        if (shorthandCarriesSize(match[1])) report(OPS_INVARIANT.floor, match.index, `font shorthand ${match[1].trim()} carries a size, only font: inherit is allowed`);
      }
    } else if (extension === ".ex" || extension === ".heex") {
      for (const attribute of text.matchAll(STYLE_ATTRIBUTE)) {
        const body = attribute[1] ?? attribute[2];
        const bodyStart = attribute.index + attribute[0].length - body.length - 1;
        for (const match of body.matchAll(STYLE_FONT_SHORTHAND)) {
          if (shorthandCarriesSize(match[1])) report(OPS_INVARIANT.floor, bodyStart + match.index, `font shorthand ${match[1].trim()} carries a size, only font: inherit is allowed`);
        }
      }
    }

    // The class-string checks run on every file kind, app.css included, so an @apply list is read like a
    // class attribute. The declaration is the one form whose keyword and property name are case-insensitive;
    // the word pass skips a word the declaration pass already reported.
    for (const match of text.matchAll(ARBITRARY_TEXT_SIZE)) report(OPS_INVARIANT.arbitrary, match.index, `arbitrary text size ${match[0]}`);
    const declarations = [];
    for (const match of text.matchAll(UPPERCASE_DECLARATION)) {
      declarations.push([match.index, match.index + match[0].length]);
      report(OPS_INVARIANT.uppercase, match.index, "text-transform: uppercase");
    }
    for (const match of text.matchAll(UPPERCASE_TOKEN)) {
      if (declarations.some(([start, end]) => match.index >= start && match.index < end)) continue;
      report(OPS_INVARIANT.uppercase, match.index, "the uppercase class or word");
    }
    for (const match of text.matchAll(INFINITE_WORD)) report(OPS_INVARIANT.infinite, match.index, "the word infinite");
    for (const match of text.matchAll(ANIMATION_UTILITY)) report(OPS_INVARIANT.infinite, match.index, `the ${match[0]} utility iterates forever`);
    if (extension === ".ex" || extension === ".heex") {
      for (const match of text.matchAll(SIZE_XS_KEYWORD)) report(OPS_INVARIANT.xs, match.index, "a size: :xs caller");
      for (const match of text.matchAll(SIZE_XS_ATTRIBUTE)) report(OPS_INVARIANT.xs, match.index, "a size={:xs} caller");
    }
  }
  return failures;
}

const OPS_CSS = OPS_APP_CSS;
const forInvariant = (failures, invariant) => failures.filter((failure) => failure.startsWith(`[${invariant}] `));

// The live scan runs once for the five live tests. A selection that lost app.css or a file kind
// would make every live invariant pass vacuously, so the first live test checks the selection.
let liveOpsSource;
function liveOpsSourceFailures() {
  if (liveOpsSource === undefined) {
    const files = listRepoFiles(ROOT);
    const selected = opsSourceFiles(files);
    assert.ok(selected.includes(OPS_CSS), "app.css is part of the ops source scan");
    for (const extension of [".ex", ".heex", ".js"]) {
      assert.ok(selected.some((file) => file.endsWith(extension)), `a ${extension} file is part of the ops source scan`);
    }
    liveOpsSource = opsSourceFailures(ROOT, files);
  }
  return liveOpsSource;
}

function plantedOpsSource(file, content) {
  const dir = makeTree({ [file]: content });
  return opsSourceFailures(dir, listRepoFiles(dir));
}

// Each sub-case is its own tree with its own file, and the assertion names the invariant and that
// exact file, so a detector removed or narrowed for one form fails that form and nothing else.
function assertPlantedCases(invariant, cases) {
  const missed = [];
  for (const [label, file, content] of cases) {
    const failures = plantedOpsSource(file, content);
    if (!failures.some((failure) => failure.startsWith(`[${invariant}] ${file}:`))) {
      missed.push(`${label}: [${invariant}] ${file} is not reported, got ${JSON.stringify(failures)}`);
    }
  }
  assert.deepEqual(missed, []);
}

test("live ops source holds the 12 px font-size floor", () => {
  // The resolver reads the live custom properties: the smallest text size ops declares is the 12 px floor.
  assert.equal(resolveFontSize("var(--text-ops-sm)", opsCustomProperties(ROOT)).px, FONT_FLOOR_PX);
  assert.deepEqual(forInvariant(liveOpsSourceFailures(), OPS_INVARIANT.floor), []);
});

test("live ops source has no arbitrary text size", () => {
  assert.deepEqual(forInvariant(liveOpsSourceFailures(), OPS_INVARIANT.arbitrary), []);
});

test("live ops source has no uppercase", () => {
  assert.deepEqual(forInvariant(liveOpsSourceFailures(), OPS_INVARIANT.uppercase), []);
});

test("live ops source has no infinite iteration", () => {
  assert.deepEqual(forInvariant(liveOpsSourceFailures(), OPS_INVARIANT.infinite), []);
});

test("live ops source has no size xs caller", () => {
  assert.deepEqual(forInvariant(liveOpsSourceFailures(), OPS_INVARIANT.xs), []);
});

test("planted font-size below the floor fails", () => {
  assertPlantedCases(OPS_INVARIANT.floor, [
    ["a px literal", OPS_CSS, ".x { font-size: 11px; }\n"],
    ["an rem literal", OPS_CSS, ".x { font-size: 0.5rem; }\n"],
    ["a var chain that resolves low", OPS_CSS, ":root { --text-low: 0.5rem; --text-chain: var(--text-low); }\n.x { font-size: var(--text-chain); }\n"],
    ["a var that no custom property declares", OPS_CSS, ".x { font-size: var(--text-missing); }\n"],
    ["a percent value", OPS_CSS, ".x { font-size: 80%; }\n"],
    ["an em value", OPS_CSS, ".x { font-size: 1.5em; }\n"],
    ["a calc value", OPS_CSS, ".x { font-size: calc(1rem + 2px); }\n"],
    ["a clamp value", OPS_CSS, ".x { font-size: clamp(1rem, 2vw, 2rem); }\n"],
    ["a keyword value", OPS_CSS, ".x { font-size: small; }\n"],
    ["a viewport unit value", OPS_CSS, ".x { font-size: 2vw; }\n"],
    ["a low font shorthand", OPS_CSS, ".x { font: 11px/1.2 sans-serif; }\n"],
    ["an inline style in a heex file", "scrypath_ops/lib/planted/inline.heex", "<p style=\"font-size: 10px\">x</p>\n"],
    ["an inline style in an ex string", "scrypath_ops/lib/planted/inline.ex", "defmodule P do\n  def a, do: ~s(<p style=\"font-size: 0.5rem\">x</p>)\nend\n"],
    ["a font-size string in js", "scrypath_ops/assets/js/planted.js", "el.setAttribute(\"style\", \"font-size: 9px\");\n"],
    ["a font shorthand in a style attribute", "scrypath_ops/lib/planted/shorthand.heex", "<p style=\"font: 10px sans-serif\">x</p>\n"],
  ]);
  // A comment above the violation keeps the reported line number true.
  const lines = plantedOpsSource("scrypath_ops/lib/planted/line.heex", "<%!-- a\n  comment --%>\n<p style=\"font-size: 10px\">x</p>\n");
  assert.ok(lines.some((failure) => failure.startsWith(`[${OPS_INVARIANT.floor}] scrypath_ops/lib/planted/line.heex:3 `)), JSON.stringify(lines));
});

test("planted arbitrary text size fails", () => {
  assertPlantedCases(OPS_INVARIANT.arbitrary, [
    ["a digit length", "scrypath_ops/lib/planted/digit.heex", "<p class=\"text-[10px]\">x</p>\n"],
    ["a calc length", "scrypath_ops/lib/planted/calc.heex", "<p class=\"text-[calc(1rem+2px)]\">x</p>\n"],
    ["a clamp length", "scrypath_ops/lib/planted/clamp.heex", "<p class=\"text-[clamp(1rem,2vw,2rem)]\">x</p>\n"],
    ["a length: hint", "scrypath_ops/lib/planted/length.heex", "<p class=\"text-[length:var(--x)]\">x</p>\n"],
    ["a min length", "scrypath_ops/lib/planted/min.heex", "<p class=\"text-[min(2rem,4vw)]\">x</p>\n"],
    ["a max length", "scrypath_ops/lib/planted/max.heex", "<p class=\"text-[max(1rem,2vw)]\">x</p>\n"],
    ["a length in an ex string", "scrypath_ops/lib/planted/string.ex", "defmodule P do\n  def a, do: \"text-[11px] block\"\nend\n"],
    ["a length in a js string", "scrypath_ops/assets/js/planted.js", "el.className = \"text-[9px]\";\n"],
  ]);
});

test("planted uppercase fails", () => {
  assertPlantedCases(OPS_INVARIANT.uppercase, [
    ["the class in a heex file", "scrypath_ops/lib/planted/class.heex", "<p class=\"text-xs uppercase\">x</p>\n"],
    ["the class in an ex string", "scrypath_ops/lib/planted/class.ex", "defmodule P do\n  def a, do: ~s(<p class=\"uppercase\">x</p>)\nend\n"],
    ["the class in a js string", "scrypath_ops/assets/js/planted.js", "el.className = \"tracking-wide uppercase\";\n"],
    ["an inline style in a heex file", "scrypath_ops/lib/planted/style.heex", "<p style=\"text-transform: uppercase\">x</p>\n"],
    ["the CSS declaration", OPS_CSS, ".x { text-transform: uppercase; }\n"],
    ["the CSS declaration without a space", OPS_CSS, ".x{text-transform:uppercase}\n"],
  ]);
});

test("planted infinite iteration fails", () => {
  assertPlantedCases(OPS_INVARIANT.infinite, [
    ["a CSS animation", OPS_CSS, ".x { animation: spin 1s linear infinite; }\n"],
    ["a js string", "scrypath_ops/assets/js/planted.js", "el.style.animation = \"spin 1s linear infinite\";\n"],
    ["a heex inline style", "scrypath_ops/lib/planted/spin.heex", "<p style=\"animation: spin 1s infinite\">x</p>\n"],
  ]);
});

test("planted size xs caller fails", () => {
  assertPlantedCases(OPS_INVARIANT.xs, [
    ["the keyword form in an ex file", "scrypath_ops/lib/planted/caller.ex", "defmodule P do\n  def a, do: render(label: \"x\", size: :xs)\nend\n"],
    ["the attribute form in a heex file", "scrypath_ops/lib/planted/caller.heex", "<.ops_button size={:xs}>x</.ops_button>\n"],
    ["the attribute form with spaces", "scrypath_ops/lib/planted/spaced.heex", "<.ops_button size={ :xs }>x</.ops_button>\n"],
  ]);
});

test("planted case variants of font-size and font fail", () => {
  // CSS property names and keywords are case-insensitive, so the invariants must be too.
  assertPlantedCases(OPS_INVARIANT.floor, [
    ["an upper-case font-size property in CSS", OPS_CSS, ".x { FONT-SIZE: 10px; }\n"],
    ["a mixed-case font-size property in CSS", OPS_CSS, ".x { Font-Size: 0.5rem; }\n"],
    ["an upper-case font shorthand in CSS", OPS_CSS, ".x { FONT: 10px sans-serif; }\n"],
    ["an upper-case font-size in a heex style attribute", "scrypath_ops/lib/planted/upper-size.heex", "<p style=\"FONT-SIZE: 9px\">x</p>\n"],
    ["an upper-case font shorthand in a heex style attribute", "scrypath_ops/lib/planted/upper-font.heex", "<p style=\"FONT: 9px sans-serif\">x</p>\n"],
    ["an upper-case style attribute name in a heex file", "scrypath_ops/lib/planted/upper-attribute.heex", "<p STYLE=\"font: 9px sans-serif\">x</p>\n"],
    ["an upper-case font-size string in js", "scrypath_ops/assets/js/planted.js", "el.setAttribute(\"style\", \"FONT-SIZE: 9px\");\n"],
  ]);
});

test("planted case variants of text-transform fail", () => {
  assertPlantedCases(OPS_INVARIANT.uppercase, [
    ["an upper-case keyword in CSS", OPS_CSS, ".x { text-transform: UPPERCASE; }\n"],
    ["a mixed-case keyword in CSS", OPS_CSS, ".x { text-transform: Uppercase; }\n"],
    ["an upper-case property name in CSS", OPS_CSS, ".x { TEXT-TRANSFORM: uppercase; }\n"],
    ["an upper-case keyword in a heex style attribute", "scrypath_ops/lib/planted/upper-transform.heex", "<p style=\"text-transform: UPPERCASE\">x</p>\n"],
    ["an upper-case keyword in a js string", "scrypath_ops/assets/js/planted.js", "el.style.cssText = \"text-transform: UPPERCASE\";\n"],
  ]);
});

test("planted @apply of uppercase fails in CSS", () => {
  // app.css is in scope, so its @apply lists are read like class attributes.
  assertPlantedCases(OPS_INVARIANT.uppercase, [
    ["@apply uppercase", OPS_CSS, ".x { @apply uppercase tracking-wide; }\n"],
    ["@apply uppercase behind a variant", OPS_CSS, ".x { @apply hover:uppercase; }\n"],
    ["@apply uppercase on a later line of the list", OPS_CSS, ".x {\n  @apply font-semibold\n    uppercase;\n}\n"],
  ]);
});

test("planted @apply of an arbitrary text size fails in CSS", () => {
  assertPlantedCases(OPS_INVARIANT.arbitrary, [
    ["@apply a px length below the floor", OPS_CSS, ".x { @apply text-[10px]; }\n"],
    ["@apply an rem length below the floor", OPS_CSS, ".x { @apply text-[0.5rem] font-medium; }\n"],
    ["@apply a calc length that cannot be resolved", OPS_CSS, ".x { @apply text-[calc(1rem-4px)]; }\n"],
    ["@apply a length: hint that cannot be resolved", OPS_CSS, ".x { @apply text-[length:var(--x)]; }\n"],
    ["@apply a length above the floor is still an arbitrary size", OPS_CSS, ".x { @apply text-[13px]; }\n"],
  ]);
});

test("planted infinite animation utilities fail", () => {
  // animate-spin, animate-ping, animate-pulse and animate-bounce each iterate forever without the word.
  assertPlantedCases(OPS_INVARIANT.infinite, [
    ["@apply animate-spin", OPS_CSS, ".x { @apply animate-spin; }\n"],
    ["@apply animate-pulse behind a variant", OPS_CSS, ".x { @apply motion-safe:animate-pulse; }\n"],
    ["animate-ping in a heex class", "scrypath_ops/lib/planted/ping.heex", "<span class=\"animate-ping\">x</span>\n"],
    ["animate-bounce in an ex string", "scrypath_ops/lib/planted/bounce.ex", "defmodule P do\n  def a, do: \"size-4 animate-bounce\"\nend\n"],
    ["animate-spin in a js string", "scrypath_ops/assets/js/planted.js", "el.className = \"size-4 animate-spin\";\n"],
  ]);
});

test("planted utility-only --text-* tokens below the floor fail", () => {
  // In Tailwind v4 the token is the class: --text-ops-tiny makes text-ops-tiny, and no font-size
  // declaration or var() ever names it. Every declared --text-* token is held to the floor.
  assertPlantedCases(OPS_INVARIANT.floor, [
    ["--text-xs lowered in @theme", OPS_CSS, "@theme {\n  --text-xs: 0.5rem;\n}\n"],
    ["a new px token in @theme", OPS_CSS, "@theme {\n  --text-ops-tiny: 11px;\n}\n"],
    ["a token that chains to a low token", OPS_CSS, "@theme {\n  --text-ops-low: 0.5rem;\n  --text-ops-chain: var(--text-ops-low);\n}\n"],
    ["a token whose var() names nothing", OPS_CSS, "@theme {\n  --text-ops-ghost: var(--text-missing);\n}\n"],
    ["a token in a viewport unit", OPS_CSS, "@theme {\n  --text-ops-vw: 2vw;\n}\n"],
    ["a token with a percent value", OPS_CSS, "@theme {\n  --text-ops-pct: 80%;\n}\n"],
  ]);
  // The token is consumed only as a utility class, the way the live text-ops-* classes consume theirs.
  const dir = makeTree({
    [OPS_CSS]: "@theme {\n  --text-ops-tiny: 0.5rem;\n}\n",
    "scrypath_ops/lib/planted/tiny.heex": "<p class=\"text-ops-tiny\">x</p>\n",
  });
  const failures = opsSourceFailures(dir, listRepoFiles(dir));
  assert.ok(
    failures.some((failure) => failure.startsWith(`[${OPS_INVARIANT.floor}] ${OPS_CSS}:2 `) && failure.includes("--text-ops-tiny")),
    JSON.stringify(failures),
  );
});

test("accept font-size values at or above the floor and inherit", () => {
  const css = [
    ":root {",
    "  --text-ops-xs: 0.75rem;",
    "  --text-ops-sm: 0.75rem;",
    "  --text-ops-body: 0.875rem;",
    "  --text-ops-two-step: var(--text-ops-body);",
    "}",
    ".a { font-size: 12px; }",
    ".b { font-size: 0.875rem; }",
    ".c { font-size: var(--text-ops-sm); }",
    ".d { font-size: var(--text-ops-two-step); }",
    ".e { font-size: inherit; font: inherit; }",
    ".f { font-size: 1.125rem !important; }",
    "",
  ].join("\n");
  const dir = makeTree({
    [OPS_CSS]: css,
    "scrypath_ops/lib/accept/inline.heex": "<p style=\"font-size: var(--text-ops-body)\">a</p>\n<p style=\"font: inherit\">b</p>\n",
    "scrypath_ops/lib/accept/inline.ex": "defmodule A do\n  def a, do: ~s(<p style=\"font-size: 0.875rem; color: #123456\">x</p>)\nend\n",
    "scrypath_ops/assets/js/accept.js": "el.setAttribute(\"style\", \"font-size: 12px\");\n",
  });
  assert.deepEqual(opsSourceFailures(dir, listRepoFiles(dir)), []);
});

test("accept colour and variable text values in class strings", () => {
  const dir = makeTree({
    "scrypath_ops/lib/accept/colors.heex": "<p class=\"text-[var(--ops-text-muted)] text-[#123456] text-[color:var(--c)] text-sm\">x</p>\n",
    "scrypath_ops/lib/accept/colors.ex": "defmodule A do\n  def a, do: \"text-[var(--x)] text-ops-body\"\nend\n",
    "scrypath_ops/assets/js/colors.js": "el.className = \"text-[var(--x)]\";\n",
  });
  assert.deepEqual(opsSourceFailures(dir, listRepoFiles(dir)), []);
});

test("accept upcase_first, String.upcase and prose in comments", () => {
  const dir = makeTree({
    [OPS_CSS]: "/* uppercase infinite text-transform: uppercase font-size: 10px */\n:root { --text-ops-body: 0.875rem; }\n",
    "scrypath_ops/lib/accept/words.ex": [
      "defmodule A do",
      "  # no uppercase, no infinite loop, size: :xs, text-[10px], font-size: 10px",
      "  def a(s), do: String.upcase(s) <> upcase_first(s) # trailing uppercase infinite",
      "  def upcase_first(s), do: s",
      "end",
      "",
    ].join("\n"),
    "scrypath_ops/lib/accept/words.heex": "<%!-- uppercase infinite size={:xs} --%>\n<!-- uppercase infinite font-size: 10px -->\n<p>ok</p>\n",
    "scrypath_ops/assets/js/words.js": "// uppercase infinite font-size: 10px\n/* uppercase\n   infinite */\nconst x = 1; // trailing uppercase\n",
  });
  assert.deepEqual(opsSourceFailures(dir, listRepoFiles(dir)), []);
});

test("accept the infinity atom and the word infinity", () => {
  const dir = makeTree({
    "scrypath_ops/lib/accept/limits.ex": "defmodule A do\n  def a, do: [limit: :infinity, printable_limit: :infinity]\nend\n",
    "scrypath_ops/lib/accept/limits.heex": "<p>Infinity is not iteration.</p>\n",
    "scrypath_ops/assets/js/limits.js": "const limit = Number.POSITIVE_INFINITY; // infinity\n",
  });
  assert.deepEqual(opsSourceFailures(dir, listRepoFiles(dir)), []);
});

test("accept attr declarations, the btn-xs branch and other sizes", () => {
  const dir = makeTree({
    "scrypath_ops/lib/accept/button.ex": [
      "defmodule A do",
      "  attr(:size, :atom, default: :sm, values: [:xs, :sm, :md])",
      "  def classes(size), do: [size == :xs && \"btn-xs\", size == :sm && \"btn-sm\"]",
      "  def a, do: render(label: \"x\", size: :sm)",
      "end",
      "",
    ].join("\n"),
    "scrypath_ops/lib/accept/button.heex": "<.ops_button size={:md}>x</.ops_button>\n<.ops_button size={:sm}>y</.ops_button>\n",
  });
  assert.deepEqual(opsSourceFailures(dir, listRepoFiles(dir)), []);
});

test("accept case variants that are allowed", () => {
  const dir = makeTree({
    [OPS_CSS]: ":root { --text-ops-body: 0.875rem; }\n.a { FONT-SIZE: 12PX; }\n.b { Font-Size: var(--text-ops-body); }\n.c { text-transform: NONE; TEXT-TRANSFORM: Capitalize; }\n",
    "scrypath_ops/lib/accept/case.heex": "<p style=\"FONT-SIZE: 0.875rem; TEXT-TRANSFORM: none\">a</p>\n<p STYLE=\"font: inherit\">b</p>\n",
    "scrypath_ops/assets/js/case.js": "el.setAttribute(\"style\", \"FONT-SIZE: 12px; text-transform: NONE\");\n",
  });
  assert.deepEqual(opsSourceFailures(dir, listRepoFiles(dir)), []);
});

test("accept --text-* tokens at the floor, their companion properties and unrelated @apply utilities", () => {
  const css = [
    "@theme {",
    "  --text-ops-tiny: 0.75rem;",
    "  --text-ops-tiny--line-height: 1.5;",
    "  --text-ops-tiny--letter-spacing: 0.01em;",
    "  --text-ops-big: 1.125rem;",
    "  --text-ops-ref: var(--text-ops-big);",
    "}",
    ":root { --ops-text-gap: 4px; }",
    ".x { @apply text-ops-body font-semibold tracking-wide animate-none; }",
    ".y { @apply text-sm text-[var(--x)] text-[color:var(--c)] motion-safe:animate-none; }",
    "",
  ].join("\n");
  const dir = makeTree({
    [OPS_CSS]: css,
    "scrypath_ops/lib/accept/tiny.heex": "<p class=\"text-ops-tiny text-ops-ref animate-none\">x</p>\n",
    "scrypath_ops/lib/accept/spinner.ex": "defmodule A do\n  def a, do: \"ops-animate-spin-label animate-spinner\"\nend\n",
    "scrypath_ops/assets/js/spinner.js": "el.className = \"animate-none\";\n",
  });
  assert.deepEqual(opsSourceFailures(dir, listRepoFiles(dir)), []);
});

test("accept built CSS, vendor files and demo CSS stay outside the ops source scope", () => {
  const live = opsSourceFiles(listRepoFiles(ROOT));
  assert.ok(live.includes(OPS_CSS), "the selection includes app.css");
  for (const extension of [".ex", ".heex", ".js"]) {
    assert.ok(live.some((file) => file.endsWith(extension)), `the selection includes a ${extension} file`);
  }
  const outside = live.filter(
    (file) => file.startsWith("scrypath_ops/priv/static/") || file.startsWith("scrypath_ops/assets/vendor/") || file.startsWith("examples/") || file.split("/").includes("vendor"),
  );
  assert.deepEqual(outside, [], "no built CSS, vendored file or demo file is selected");

  const dir = makeTree({
    "scrypath_ops/priv/static/assets/css/app.css": ".x { font-size: 80%; animation: a 1s infinite; text-transform: uppercase; }\n",
    "scrypath_ops/assets/vendor/daisyui.js": "const x = \"infinite uppercase text-[10px] font-size: 9px\";\n",
    "scrypath_ops/assets/js/vendor/lib.js": "const x = \"infinite uppercase font-size: 9px\";\n",
    "examples/scrypath_ecommerce/assets/css/app.css": ".x { font-size: 10px; text-transform: uppercase; animation: a 1s infinite; }\n",
  });
  const files = listRepoFiles(dir);
  assert.equal(files.length, 4, "the planted violations are all present in the tree");
  assert.deepEqual(opsSourceFiles(files), [], "none of them is selected");
  assert.deepEqual(opsSourceFailures(dir, files), []);
});

// ---------------------------------------------------------------------------
// Phase 191: the unthemed favicon has no consumer outside brand/ (CLEAN-05)
// ---------------------------------------------------------------------------
//
// What this proves, in plain terms: no tracked or untracked-but-not-ignored file outside brand/,
// .planning/ and the brand updater names the pinned unthemed favicon by path or holds its bytes. That
// file draws two paths with no fill, so it renders black in every theme. Ops, the demo, the Hex docs
// and the website all serve the light favicon under the name favicon.svg instead, which is why the
// check compares bytes and not names. What it does not prove: what the built website serves (the website
// static contract owns that output) or that upstream fixed the file; the tripwire in
// test/mix/tasks/brand_pin_contract_test.exs fires when the pinned file changes. The path is joined
// at runtime here and there, so neither guard spells what it forbids and no self-exemption is needed.

const FAVICON_NEEDLE = ["icon/", "favicon.svg"].join("");
const PINNED_UNTHEMED_FAVICON = `brand/assets/${FAVICON_NEEDLE}`;
const LIGHT_FAVICON = "brand/assets/icon/favicon-light.svg";
// Exactly these and no more. Not the deny-list's exempt set.
const FAVICON_EXEMPT_PREFIXES = ["brand/", ".planning/"];
const FAVICON_EXEMPT_PATHS = new Set(["dev/mix/tasks/brand/update.ex"]);

/**
 * Files outside the exempt paths that hold the pinned unthemed favicon's bytes (any name, any extension) or
 * name its path in text. Compares size before reading bytes, skips binaries and files missing from the
 * working tree, and reads no text file over MAX_SCAN_BYTES.
 */
function faviconConsumerFailures(root, files, pinnedBytes) {
  const failures = [];
  for (const relativePath of files) {
    if (FAVICON_EXEMPT_PREFIXES.some((prefix) => relativePath.startsWith(prefix)) || FAVICON_EXEMPT_PATHS.has(relativePath)) continue;
    const absolute = path.join(root, relativePath);
    let stat;
    try {
      stat = fs.lstatSync(absolute);
    } catch (error) {
      if (error.code === "ENOENT") continue;
      throw error;
    }
    if (!stat.isFile()) continue;
    if (stat.size === pinnedBytes.length && fs.readFileSync(absolute).equals(pinnedBytes)) {
      failures.push(`${relativePath} holds the same bytes as the pinned unthemed favicon`);
      continue;
    }
    if (stat.size > MAX_SCAN_BYTES) continue;
    const encoding = classifyFile(readHead(absolute, stat.size), relativePath);
    if (encoding === "skip") continue;
    if (decodeFile(fs.readFileSync(absolute), encoding).includes(FAVICON_NEEDLE)) {
      failures.push(`${relativePath} names the pinned unthemed favicon path`);
    }
  }
  return failures;
}

const pinnedUnthemedFavicon = () => fs.readFileSync(path.join(ROOT, PINNED_UNTHEMED_FAVICON));

test("live favicon consumer scan finds nothing outside the exempt paths", () => {
  const pinned = pinnedUnthemedFavicon();
  assert.ok(pinned.length > 0, "the pinned unthemed favicon is not empty (an empty file would equal every empty file)");
  assert.deepEqual(faviconConsumerFailures(ROOT, listRepoFiles(ROOT), pinned), []);
});

test("planted text reference to the unthemed favicon fails", () => {
  const pinned = pinnedUnthemedFavicon();
  // Each sub-case is its own file. The last three prove the exempt set is exactly brand/, .planning/
  // and the one updater path: a lookalike prefix, a sibling of the updater and a nested planning name.
  const planted = {
    "docs/notes.md": `Use brand/assets/${FAVICON_NEEDLE} for the tab icon.\n`,
    "lib/thing.ex": `defmodule Thing do\n  def icon, do: "${FAVICON_NEEDLE}"\nend\n`,
    "brandish/notes.md": `${FAVICON_NEEDLE}\n`,
    "dev/mix/tasks/brand/other.ex": `# ${FAVICON_NEEDLE}\n`,
    "docs/.planning/notes.md": `${FAVICON_NEEDLE}\n`,
  };
  const dir = makeTree(planted);
  const failures = faviconConsumerFailures(dir, listRepoFiles(dir), pinned);
  for (const file of Object.keys(planted)) {
    assert.ok(failures.includes(`${file} names the pinned unthemed favicon path`), `${file} is reported, got ${JSON.stringify(failures)}`);
  }
});

test("planted renamed byte copy of the unthemed favicon fails", () => {
  const pinned = pinnedUnthemedFavicon();
  const planted = {
    "priv/static/renamed.svg": pinned,
    "assets/images/logo.png": pinned,
    "other/dir/copy.dat": pinned,
  };
  const dir = makeTree(planted);
  const failures = faviconConsumerFailures(dir, listRepoFiles(dir), pinned);
  for (const file of Object.keys(planted)) {
    assert.ok(failures.includes(`${file} holds the same bytes as the pinned unthemed favicon`), `${file} is reported, got ${JSON.stringify(failures)}`);
  }
  // One changed byte is a different file: a near copy is not a byte copy.
  const changed = Buffer.from(pinned);
  changed[changed.length - 1] ^= 1;
  const near = makeTree({ "priv/static/near.svg": changed });
  assert.deepEqual(faviconConsumerFailures(near, listRepoFiles(near), pinned), []);
});

test("accept the light favicon served under the name favicon.svg", () => {
  const pinned = pinnedUnthemedFavicon();
  const light = fs.readFileSync(path.join(ROOT, LIGHT_FAVICON));
  assert.ok(!light.equals(pinned), "the light favicon is not the unthemed one");
  const dir = makeTree({
    "examples/scrypath_ecommerce/priv/static/favicon.svg": light,
    "scrypath_ops/priv/static/favicon.svg": light,
    "website/dist/favicon.svg": light,
    "docs/notes.md": `The tab icon is ${LIGHT_FAVICON}.\n`,
    // Exempt paths may hold the needle and the unthemed bytes.
    "brand/BRAND.md": `${FAVICON_NEEDLE}\n`,
    [PINNED_UNTHEMED_FAVICON]: pinned,
    ".planning/phases/note.md": `${FAVICON_NEEDLE}\n`,
    "dev/mix/tasks/brand/update.ex": `{"assets/${FAVICON_NEEDLE}", "icon"}\n`,
  });
  assert.deepEqual(faviconConsumerFailures(dir, listRepoFiles(dir), pinned), []);
});
