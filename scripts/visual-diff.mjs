#!/usr/bin/env node
// Compare two folders of screenshots and write a report with before / after / diff.
//
// Usage: node scripts/visual-diff.mjs <before-dir> <after-dir> <report-dir> [--check]
//
// Every changed pixel counts, except anti-aliasing and tiny color differences
// (pixelmatch), which vary between machines. A review aid: only with --check
// it fails (exit code 1) on visual changes.
// Writes <report-dir>/index.html, <report-dir>/summary.md and diff images.

import { createRequire } from "node:module";
import {
  copyFileSync,
  existsSync,
  mkdirSync,
  readdirSync,
  readFileSync,
  writeFileSync,
} from "node:fs";
import { join } from "node:path";

// require() honors NODE_PATH (see screenshots.mjs)
const require = createRequire(import.meta.url);
const pixelmatch = require("pixelmatch").default;
const { PNG } = require("pngjs");

const [beforeDir, afterDir, reportDir, check] = process.argv.slice(2);
if (!reportDir || (check && check !== "--check")) {
  console.error(
    "usage: visual-diff.mjs <before-dir> <after-dir> <report-dir> [--check]",
  );
  process.exit(2);
}

mkdirSync(reportDir, { recursive: true });
const names = [
  ...new Set([...readdirSync(beforeDir), ...readdirSync(afterDir)]),
]
  .filter((n) => n.endsWith(".png"))
  .sort();

// the before and after images of a screenshot into the report, if they exist
function copyToReport(base, b, a) {
  if (existsSync(b)) copyFileSync(b, join(reportDir, `${base}.before.png`));
  if (existsSync(a)) copyFileSync(a, join(reportDir, `${base}.after.png`));
}

const results = [];
for (const name of names) {
  const b = join(beforeDir, name);
  const a = join(afterDir, name);
  const base = name.replace(/\.png$/, "");
  if (!existsSync(b) || !existsSync(a)) {
    results.push({
      name: base,
      status: existsSync(a) ? "new" : "removed",
      ratio: 1,
    });
    copyToReport(base, b, a);
    continue;
  }
  const before = PNG.sync.read(readFileSync(b));
  const after = PNG.sync.read(readFileSync(a));
  if (before.width !== after.width || before.height !== after.height) {
    results.push({ name: base, status: "size changed", ratio: 1 });
    copyToReport(base, b, a);
    continue;
  }
  const { width, height } = before;
  const diff = new PNG({ width, height });
  const changed = pixelmatch(
    before.data,
    after.data,
    diff.data,
    width,
    height,
    { threshold: 0.1 },
  );
  const ratio = changed / (width * height);
  const status = changed > 0 ? "changed" : "same";
  if (status === "changed") {
    copyToReport(base, b, a);
    writeFileSync(join(reportDir, `${base}.diff.png`), PNG.sync.write(diff));
  }
  results.push({ name: base, status, ratio });
}

const changed = results.filter((r) => r.status !== "same");
const percentChanged = (r) => `${(r.ratio * 100).toFixed(2)} %`;

const md = [
  `## Visual diff: ${changed.length} of ${results.length} screenshots changed`,
  "",
  ...(changed.length
    ? [
        "| Screenshot | Status | Pixels changed |",
        "| --- | --- | --- |",
        ...changed.map(
          (r) => `| ${r.name} | ${r.status} | ${percentChanged(r)} |`,
        ),
      ]
    : ["No visual changes."]),
  "",
].join("\n");
writeFileSync(join(reportDir, "summary.md"), md);

const imageTag = (f) =>
  existsSync(join(reportDir, f))
    ? `<img src="${f}" loading="lazy">`
    : "<p>–</p>";
const html = `<!doctype html>
<meta charset="utf-8">
<title>Visual diff</title>
<style>
  body { font: 14px system-ui, sans-serif; margin: 24px; background: #fafafb; color: #222; }
  h2 { margin-top: 40px; }
  .row { display: grid; grid-template-columns: repeat(3, 1fr); gap: 12px; }
  .row figure { margin: 0; }
  img { width: 100%; border: 1px solid #ddd; background: #fff; }
  figcaption { color: #666; margin-bottom: 4px; }
</style>
<h1>Visual diff: ${changed.length} of ${results.length} screenshots changed</h1>
${changed.length ? "" : "<p>No visual changes.</p>"}
${changed
  .map(
    (
      r,
    ) => `<h2>${r.name} <small>(${r.status}, ${percentChanged(r)})</small></h2>
<div class="row">
  <figure><figcaption>before</figcaption>${imageTag(`${r.name}.before.png`)}</figure>
  <figure><figcaption>after</figcaption>${imageTag(`${r.name}.after.png`)}</figure>
  <figure><figcaption>diff</figcaption>${imageTag(`${r.name}.diff.png`)}</figure>
</div>`,
  )
  .join("\n")}
`;
writeFileSync(join(reportDir, "index.html"), html);

console.log(md);
console.log(`report: ${join(reportDir, "index.html")}`);
if (check && changed.length) process.exit(1);
