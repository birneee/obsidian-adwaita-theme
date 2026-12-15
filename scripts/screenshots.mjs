#!/usr/bin/env node
// Take README screenshots of the theme in a real Obsidian.
//
// Usage: node scripts/screenshots.mjs --obsidian <obsidian binary> [--out generated/screenshots] [--css theme.css]
//
// Besides the scenario screenshots it writes, unless --screenshots-only:
//   compare-*.png           Obsidian default (top) vs. Adwaita (bottom), zoomed
//   ../theme-store-preview.png  512x288 thumbnail for the Obsidian theme store
//   banner.png                   the same in full size, for the README
//   ../videos/*.mp4         short clips of animations (needs ffmpeg)
// With --selectors <file>, it also writes which theme selectors match the
// default layout (used by obsidian-compat.sh).
// With --desktop, it only takes screenshots of whole windows in a real GNOME
// Shell, next to GNOME Text Editor: rounded corners, shadows and the focused
// and unfocused window (run it in scripts/gnome-session.sh: `make
// gnome-screenshots`, which also uses the Obsidian patched for transparency).
// With --demo, it opens the Showcase note for trying the theme by hand and
// reloads the theme when theme.css changes, until Obsidian is closed
// (`make demo`; `make demo-nested`: in a GNOME Shell window). --plugin <dir>
// (repeatable) installs and enables community plugins: `make demo` adds GNOME
// Integration (the desktop's accent color) and Style Settings (the options).
//
// Run it inside an X server (e.g. `xvfb-run`), or use `make screenshots`,
// which provides Obsidian, Xvfb and fonts. It copies tests/vault to a temporary
// directory, installs the current theme.css into it, starts Obsidian with an
// isolated config directory and remote debugging, and drives it with
// playwright-core over the Chrome DevTools Protocol.

import { spawn, spawnSync } from "node:child_process";
import {
  cpSync,
  mkdirSync,
  mkdtempSync,
  readdirSync,
  readFileSync,
  rmSync,
  unwatchFile,
  watchFile,
  writeFileSync,
} from "node:fs";
import { createServer } from "node:net";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { parseArgs } from "node:util";
import { createRequire } from "node:module";

// require() honors NODE_PATH, so `nix develop` (make screenshots) can provide
// playwright-core without a node_modules folder in the repository.
const require = createRequire(import.meta.url);
const { chromium } = require("playwright-core");
const { PNG } = require("pngjs");

const { values: args } = parseArgs({
  options: {
    obsidian: { type: "string", default: "obsidian" },
    out: { type: "string", default: "generated/screenshots" },
    port: { type: "string", default: "9333" },
    css: { type: "string", default: "theme.css" },
    ffmpeg: { type: "string", default: "ffmpeg" },
    "screenshots-only": { type: "boolean", default: false },
    selectors: { type: "string" },
    // GNOME's default wallpaper as JPEG (set by Nix)
    wallpaper: { type: "string", default: process.env.WALLPAPER },
    desktop: { type: "boolean", default: false },
    demo: { type: "boolean", default: false },
    snippet: {
      type: "string",
      default: "snippets/adwaita-rounded-corners.css",
    },
    // --demo only: community plugin folders to install and enable
    plugin: { type: "string", multiple: true, default: [] },
    "text-editor": { type: "string", default: "gnome-text-editor" },
  },
});

const repo = resolve(import.meta.dirname, "..");
const out = resolve(args.out);
const width = 1200;
const height = 720;

// Scenarios: classes and vars on body, like the GNOME Integration plugin's.
const scenarios = [
  { name: "overview" },
  { name: "sidebar-collapsed", collapseLeft: true },
  // like the GNOME Integration plugin with GNOME's "close,minimize,maximize:"
  {
    name: "window-buttons-left",
    classes: ["gnome-window-buttons-left"],
    vars: {
      "--gnome-window-button-close-order": 0,
      "--gnome-window-button-minimize-order": 1,
      "--gnome-window-button-maximize-order": 2,
    },
  },
  {
    name: "window-buttons-left-collapsed",
    classes: ["gnome-window-buttons-left"],
    vars: {
      "--gnome-window-button-close-order": 0,
      "--gnome-window-button-minimize-order": 1,
      "--gnome-window-button-maximize-order": 2,
    },
    collapseLeft: true,
  },
  // tiling: back/forward and tab bars must work in every pane
  { name: "split-side-by-side", layout: "vertical" },
  { name: "split-stacked", layout: "horizontal" },
];
// "no-document" is taken last (see main): closing all notes can't be undone
// cleanly, re-creating views via changeLayout renders callout icons empty.
// Cropped feature shots, taken from the light overview.
const crops = [
  {
    name: "feature-window-buttons",
    clip: { x: width - 360, y: 0, width: 360, height: 46 },
  },
  { name: "feature-header-bar", clip: { x: 0, y: 0, width, height: 92 } },
  { name: "feature-sidebar", clip: { x: 0, y: 0, width: 304, height: 260 } },
];

// Animations as filmstrips: all animations are paused (CDP Animation domain)
// and seeked to fixed times, so the frames don't depend on CPU speed.
const filmstrips = [
  { name: "animation-sidebar-collapse", collapsed: false },
  { name: "animation-sidebar-expand", collapsed: true },
];
const filmstripClip = { x: 0, y: 0, width: 600, height: 300 };
const filmstripStepMs = 35;

// wait until Obsidian has applied a change: fonts loaded, two frames painted
async function settle(page) {
  await page.evaluate(async () => {
    await document.fonts.ready;
    await new Promise((r) =>
      requestAnimationFrame(() => requestAnimationFrame(r)),
    );
  });
}

// put PNG buffers side by side
function joinHorizontally(buffers, gap = 4) {
  const imgs = buffers.map((b) => PNG.sync.read(b));
  const w = imgs.reduce((a, i) => a + i.width, 0) + gap * (imgs.length - 1);
  const h = Math.max(...imgs.map((i) => i.height));
  const outImg = new PNG({ width: w, height: h });
  outImg.data.fill(0);
  let x = 0;
  for (const i of imgs) {
    PNG.bitblt(i, outImg, 0, 0, i.width, i.height, x, 0);
    x += i.width + gap;
  }
  return PNG.sync.write(outImg);
}

async function filmstrip(page, cdp, collapsed) {
  await page.evaluate(
    (c) =>
      c ? app.workspace.leftSplit.collapse() : app.workspace.leftSplit.expand(),
    collapsed,
  );
  await page.waitForTimeout(800); // the sidebar layout settles over several frames
  await page.mouse.move(width / 2, height - 1); // no hover, no tooltip
  await cdp.send("Animation.enable");
  await cdp.send("Animation.setPlaybackRate", { playbackRate: 0 });
  const anims = new Map();
  const onStart = (e) => anims.set(e.animation.id, e.animation);
  cdp.on("Animation.animationStarted", onStart);
  await page.evaluate(() =>
    document
      .querySelector(".sidebar-toggle-button.mod-left .clickable-icon")
      .click(),
  );
  await page.waitForTimeout(400);
  cdp.off("Animation.animationStarted", onStart);
  const ids = [...anims.keys()];
  const end = Math.max(
    0,
    ...[...anims.values()].map(
      (a) => (a.source?.delay || 0) + (a.source?.duration || 0),
    ),
  );
  const frames = [];
  for (let t = 0; t <= end + filmstripStepMs; t += filmstripStepMs) {
    for (const id of [...ids]) {
      try {
        await cdp.send("Animation.seekAnimations", {
          animations: [id],
          currentTime: t,
        });
      } catch {
        ids.splice(ids.indexOf(id), 1); // already gone, e.g. a cancelled transition
      }
    }
    await page.evaluate(
      () =>
        new Promise((r) =>
          requestAnimationFrame(() => requestAnimationFrame(r)),
        ),
    );
    const { data } = await cdp.send("Page.captureScreenshot", {
      format: "png",
      clip: { ...filmstripClip, scale: 0.5 },
    });
    frames.push(Buffer.from(data, "base64"));
  }
  await cdp.send("Animation.setPlaybackRate", { playbackRate: 1 });
  await cdp
    .send("Animation.releaseAnimations", { animations: ids })
    .catch(() => {});
  await cdp.send("Animation.disable");
  await page.evaluate(() => app.workspace.leftSplit.expand());
  await page.waitForTimeout(500);
  return joinHorizontally(frames);
}

// README feature comparisons: Obsidian's default theme above, Adwaita below.
const comparisons = [
  {
    name: "window-buttons",
    clip: { x: width - 200, y: 0, width: 200, height: 46 },
    scale: 2,
  },
  { name: "tabs", clip: { x: 300, y: 0, width: 520, height: 92 }, scale: 2 },
  { name: "icons", clip: { x: 0, y: 0, width: 304, height: 130 }, scale: 2 },
  { name: "font", clip: { x: 330, y: 92, width: 560, height: 170 }, scale: 2 },
  { name: "color", clip: { x: 0, y: 0, width, height }, scale: 0.75 },
];

// Animations recorded as short MP4 clips (light scheme, animations on).
const clips = [
  // collapse and expand each sidebar
  ...["left", "right"].map((side) => ({
    name: `sidebar-${side}`,
    async run(page) {
      const toggle = `.sidebar-toggle-button.mod-${side} .clickable-icon`;
      for (let i = 0; i < 2; i++) {
        await page.click(toggle);
        await page.waitForTimeout(1200);
      }
    },
  })),
  {
    name: "tabs",
    async run(page) {
      const tab = (n) =>
        page.locator(".mod-root .workspace-tab-header", { hasText: n }).first();
      await tab("Reading list").click();
      await page.waitForTimeout(800);
      await tab("GNOME or KDE").click();
      await page.waitForTimeout(800);
      await page.click(
        ".mod-root .workspace-tab-header-new-tab .clickable-icon",
      );
      await page.waitForTimeout(800);
      await page.click(
        ".mod-root .workspace-tab-header.is-active .workspace-tab-header-inner-close-button",
      );
      await page.waitForTimeout(800);
    },
  },
  {
    name: "window-buttons-hover",
    async run(page) {
      for (const b of ["mod-minimize", "mod-maximize", "mod-close"]) {
        await page.hover(`.titlebar-button.${b}`);
        await page.waitForTimeout(600);
      }
      await page.mouse.move(width / 2, height / 2);
      await page.waitForTimeout(600);
    },
  },
];

// stack PNG buffers vertically with a gap
function joinVertically(buffers, gap = 16) {
  const imgs = buffers.map((b) => PNG.sync.read(b));
  const w = Math.max(...imgs.map((i) => i.width));
  const h = imgs.reduce((a, i) => a + i.height, 0) + gap * (imgs.length - 1);
  const outImg = new PNG({ width: w, height: h });
  outImg.data.fill(0); // transparent gap
  let y = 0;
  for (const i of imgs) {
    PNG.bitblt(i, outImg, 0, 0, i.width, i.height, 0, y);
    y += i.height + gap;
  }
  return PNG.sync.write(outImg);
}

// screenshot via CDP, rendered at `scale` (sharp, not upscaled)
async function capture(page, cdp, clip, scale, viewport = { width, height }) {
  await page.setViewportSize(viewport);
  await settle(page);
  try {
    const { data } = await cdp.send("Page.captureScreenshot", {
      format: "png",
      clip: { ...clip, scale },
    });
    return Buffer.from(data, "base64");
  } finally {
    await page.setViewportSize({ width, height });
    await settle(page);
  }
}

// The poster (1280x720) for the theme store thumbnail and the README banner:
// GNOME's default (light) wallpaper, the theme name in Adwaita Sans next to
// the accent colors like GNOME Settings' picker, a subtitle, and windows
// (screenshots, later ones in front). Drawn as an overlay in Obsidian, then
// captured once per scale.
async function poster(page, cdp, windows, scales) {
  const size = { width: 1280, height: 720 };
  const subtitle = "Obsidian theme in the style of GNOME";
  const wallpaper = args.wallpaper
    ? `url(data:image/jpeg;base64,${readFileSync(args.wallpaper).toString("base64")})`
    : "var(--adwaita-blue-2)";
  const metrics = adwaitaMetrics([
    "window-radius",
    "window-shadow",
    "window-backdrop-shadow",
  ]);
  await page.evaluate(
    ({ size, wallpaper, windows, subtitle, windowWidth, metrics }) => {
      const el = document.body.createDiv({ attr: { id: "poster" } });
      el.style.cssText = `position: fixed; inset: 0; z-index: 99999; width: ${size.width}px; height: ${size.height}px;
        background: ${wallpaper} center / cover; font-family: "Adwaita Sans"; overflow: hidden`;
      const title = el.createDiv();
      title.style.cssText = `position: absolute; left: 6%; top: 7%;
        font-size: ${size.height * 0.14}px; font-weight: 800; color: white;
        letter-spacing: -0.02em; text-shadow: 0 2px 12px rgb(0 0 0 / 30%)`;
      const heading = title.createDiv({ text: "Adwaita" });
      heading.style.cssText = "display: flex; align-items: center";
      const accents = heading.createDiv();
      accents.style.cssText = "display: flex; gap: 0.14em; margin-left: 0.4em";
      for (const accent of [
        "blue",
        "teal",
        "green",
        "yellow",
        "orange",
        "red",
        "pink",
        "purple",
        "slate",
      ]) {
        const color = `var(--adwaita-accent-${accent})`;
        const dot = accents.createDiv();
        dot.style.cssText = `width: 0.36em; height: 0.36em; border-radius: 50%; background: ${color};
          box-shadow: 0 2px 8px rgb(0 0 0 / 20%)`;
        // the selected one: a ring, the gap white to stand out on the wallpaper
        if (accent === "blue")
          Object.assign(dot.style, {
            boxShadow: "0 0 0 0.04em white, 0 2px 8px rgb(0 0 0 / 20%)",
            outline: `0.04em solid ${color}`,
            outlineOffset: "0.04em",
          });
      }
      const sub = title.createDiv({ text: subtitle });
      sub.style.cssText =
        "font-size: 0.22em; font-weight: 600; letter-spacing: 0; opacity: 0.9";
      // in their real size, then scaled: radius and shadow stay in proportion
      for (const w of windows) {
        const img = el.createEl("img", {
          attr: { src: `data:image/png;base64,${w.png}` },
        });
        const zoom = ((w.width / 100) * size.width) / windowWidth;
        img.style.cssText = `position: absolute; left: ${w.x}%; top: ${w.y}%; width: ${windowWidth}px;
          transform: scale(${zoom}); transform-origin: 0 0; border-radius: ${metrics["window-radius"]};
          box-shadow: ${metrics[w.focused ? "window-shadow" : "window-backdrop-shadow"]}`;
      }
    },
    { size, wallpaper, windows, subtitle, windowWidth: width, metrics },
  );
  await page.waitForTimeout(500);
  try {
    const shots = [];
    for (const scale of scales)
      shots.push(
        await capture(page, cdp, { x: 0, y: 0, ...size }, scale, size),
      );
    return shots;
  } finally {
    await page.evaluate(() => document.getElementById("poster")?.remove());
  }
}

// libadwaita metrics (generated/_adwaita_metrics.scss) as CSS values, by name
// without the $adw- prefix; evaluated by Sass, as they may be expressions
function adwaitaMetrics(names) {
  const r = spawnSync("sass", ["--stdin", "--load-path=generated"], {
    input: `@use "adwaita_metrics" as *;\nmetrics {${names.map((n) => `${n}: #{$adw-${n}};`).join("\n")}}`,
    encoding: "utf8",
  });
  if (r.status !== 0) throw new Error(`sass failed: ${r.stderr}`);
  return Object.fromEntries(
    [...r.stdout.matchAll(/^\s*([a-z-]+): (.+);$/gm)].map((m) => [m[1], m[2]]),
  );
}

// Both color schemes as stacked windows, the dark one unfocused in the back,
// the light one in front and cut at the bottom: the theme store thumbnail
// (the poster at 0.4 = 512x288) and the README banner.
async function posters(page) {
  const cdp = await page.context().newCDPSession(page);
  const windows = [];
  for (const [scheme, x, y, focused] of [
    ["dark", 8.5, 34.8, false],
    ["light", 18.1, 42.6, true],
  ]) {
    await setScene(page, { scheme, focused });
    const png = await capture(page, cdp, { x: 0, y: 0, width, height }, 1);
    windows.push({ png: png.toString("base64"), x, y, width: 73.5, focused });
  }
  const shots = await poster(page, cdp, windows, [0.4, 1]);
  for (const [i, file] of [
    join(out, "../theme-store-preview.png"),
    join(out, "banner.png"),
  ].entries()) {
    writeFileSync(file, shots[i]);
    console.log("wrote", file);
  }
  await cdp.detach();
}

async function setScene(
  page,
  {
    scheme = "light",
    classes = [],
    vars = {},
    theme = "Adwaita",
    collapseLeft = false,
    focusFirst = true,
    focused = true,
  } = {},
) {
  // a real desktop has a real window focus
  const setFocus = !args.desktop && !args.demo;
  const slow = await page.evaluate(
    ({
      scheme,
      classes,
      vars,
      theme,
      collapseLeft,
      focusFirst,
      focused,
      setFocus,
    }) => {
      // Obsidian follows the window focus, which is random without a window manager
      if (setFocus) document.body.classList.toggle("is-focused", focused);
      const themeChanged = app.customCss.theme !== theme;
      if (themeChanged) app.customCss.setTheme(theme);
      app.changeTheme(scheme === "dark" ? "obsidian" : "moonstone");
      // the theme's options and the GNOME Integration plugin's classes
      for (const c of [...document.body.classList])
        if (/^(adwaita|gnome)-/.test(c)) document.body.classList.remove(c);
      for (const c of classes) document.body.classList.add(c);
      for (const v of [...document.body.style])
        if (v.startsWith("--gnome-")) document.body.style.removeProperty(v);
      for (const [v, value] of Object.entries(vars))
        document.body.style.setProperty(v, value);
      const sidebarChanged = app.workspace.leftSplit.collapsed !== collapseLeft;
      if (collapseLeft) app.workspace.leftSplit.collapse();
      else app.workspace.leftSplit.expand();
      const first = app.workspace.getLeafById("first");
      if (first && focusFirst)
        app.workspace.setActiveLeaf(first, { focus: true });
      return themeChanged || sidebarChanged;
    },
    {
      scheme,
      classes,
      vars,
      theme,
      collapseLeft,
      focusFirst,
      focused,
      setFocus,
    },
  );
  // no hover or tooltip left over from a previous scene
  await page.mouse.move(width / 2, height - 1);
  // a theme loads and the sidebar lays out over several frames
  if (slow) await page.waitForTimeout(800);
  else await settle(page);
}

async function record(page, cdp, file, run) {
  const frames = [];
  const onFrame = async (f) => {
    frames.push({ data: f.data, ts: f.metadata.timestamp });
    await cdp
      .send("Page.screencastFrameAck", { sessionId: f.sessionId })
      .catch(() => {});
  };
  cdp.on("Page.screencastFrame", onFrame);
  await cdp.send("Page.startScreencast", { format: "png", everyNthFrame: 1 });
  await page.waitForTimeout(400);
  await run(page);
  await cdp.send("Page.stopScreencast");
  cdp.off("Page.screencastFrame", onFrame);
  if (frames.length < 2) throw new Error(`no frames recorded for ${file}`);

  // frames only arrive when something changes: turn timestamps into durations
  const dir = mkdtempSync(join(tmpdir(), "frames-"));
  const list = [];
  frames.forEach((f, i) => {
    const name = join(dir, `${String(i).padStart(5, "0")}.png`);
    writeFileSync(name, Buffer.from(f.data, "base64"));
    const next = frames[i + 1]?.ts ?? f.ts + 0.5;
    list.push(
      `file '${name}'`,
      `duration ${Math.max(next - f.ts, 0.001).toFixed(3)}`,
    );
  });
  list.push(
    `file '${join(dir, `${String(frames.length - 1).padStart(5, "0")}.png`)}'`,
  );
  writeFileSync(join(dir, "list.txt"), list.join("\n"));
  const r = spawnSync(
    args.ffmpeg,
    [
      "-y",
      "-loglevel",
      "error",
      "-f",
      "concat",
      "-safe",
      "0",
      "-i",
      join(dir, "list.txt"),
      "-vf",
      "fps=30,scale=trunc(iw/2)*2:trunc(ih/2)*2,format=yuv420p",
      "-c:v",
      "libx264",
      "-preset",
      "veryfast",
      "-crf",
      "23",
      "-movflags",
      "+faststart",
      file,
    ],
    { stdio: "inherit" },
  );
  rmSync(dir, { recursive: true, force: true });
  if (r.status !== 0) throw new Error(`ffmpeg failed for ${file}`);
}

function setupVault() {
  const tmp = mkdtempSync(join(tmpdir(), "obsidian-adwaita-"));
  const vault = join(tmp, "vault");
  cpSync(join(repo, "tests/vault"), vault, { recursive: true });
  const themeDir = join(vault, ".obsidian/themes/Adwaita");
  mkdirSync(themeDir, { recursive: true });
  cpSync(resolve(args.css), join(themeDir, "theme.css"));
  cpSync(join(repo, "manifest.json"), join(themeDir, "manifest.json"));
  const config = join(tmp, "config/obsidian");
  mkdirSync(config, { recursive: true });
  writeFileSync(
    join(config, "obsidian.json"),
    JSON.stringify({
      vaults: { screenshots: { path: vault, ts: 0, open: true } },
      updateDisabled: true,
    }),
  );
  return { tmp, vault };
}

// --desktop: GNOME Shell over D-Bus (see scripts/gnome-session.sh)
function gdbus(dest, path, method, ...params) {
  const r = spawnSync(
    "gdbus",
    [
      "call",
      "--session",
      "--dest",
      dest,
      "--object-path",
      path,
      "--method",
    ].concat(method, params.map(String)),
    { encoding: "utf8" },
  );
  if (r.status !== 0 || !r.stdout.startsWith("(true"))
    throw new Error(`${method} failed: ${r.stderr || r.stdout}`);
  return r.stdout;
}
const shellEval = (js) =>
  gdbus("org.gnome.Shell", "/org/gnome/Shell", "org.gnome.Shell.Eval", js);

// Windows by app id, placed side by side. Each screenshot shows one of them
// focused and the other unfocused, so both states can be compared with GNOME.
const windows = {
  obsidian: { id: "md.obsidian.Obsidian", rect: [60, 100, width, height] },
  "text-editor": { id: "org.gnome.TextEditor", rect: [1320, 100, 540, 420] },
};

async function placeWindow({ id, rect }, focus) {
  for (let i = 0; i < 120; i++) {
    const r = shellEval(`(() => {
      const win = global.get_window_actors().map((a) => a.meta_window)
        .find((m) => m.get_wm_class() === ${JSON.stringify(id)});
      if (!win) return false;
      win.move_resize_frame(false, ${rect.join(", ")});
      if (${focus}) win.activate(global.get_current_time());
      return true;
    })()`);
    if (r.includes("'true'")) return new Promise((r) => setTimeout(r, 1500));
    await new Promise((r) => setTimeout(r, 500));
  }
  throw new Error(`no window ${id}`);
}

async function enableSnippet(page, vault) {
  const snippets = join(vault, ".obsidian/snippets");
  mkdirSync(snippets, { recursive: true });
  cpSync(resolve(args.snippet), join(snippets, "adwaita-rounded-corners.css"));
  await page.evaluate(async () => {
    await app.customCss.readSnippets();
    app.customCss.setCssEnabledStatus("adwaita-rounded-corners", true);
  });
}

async function enablePlugins(page, vault, dirs) {
  const ids = dirs.map((dir) => {
    const { id } = JSON.parse(readFileSync(join(dir, "manifest.json"), "utf8"));
    // copy the contents, not the read-only modes of the Nix store: Obsidian writes data.json
    const target = join(vault, ".obsidian/plugins", id);
    mkdirSync(target, { recursive: true });
    for (const file of readdirSync(dir))
      writeFileSync(join(target, file), readFileSync(join(dir, file)));
    return id;
  });
  await page.evaluate(async (ids) => {
    await app.plugins.setEnable(true);
    await app.plugins.loadManifests();
    for (const id of ids) await app.plugins.enablePluginAndSave(id);
  }, ids);
}

// --demo: the Showcase note, the theme reloaded on every change of theme.css
async function demo(page, vault, obsidian) {
  await enableSnippet(page, vault);
  await enablePlugins(page, vault, args.plugin);
  // right after startup Obsidian may still restore the workspace: retry
  await page.waitForFunction(
    async () => {
      await app.workspace.openLinkText("Showcase", "");
      return app.workspace.getActiveFile()?.path === "Showcase.md";
    },
    null,
    { polling: 1000, timeout: 30000 },
  );
  const theme = join(vault, ".obsidian/themes/Adwaita/theme.css");
  watchFile(resolve(args.css), { interval: 500 }, async () => {
    cpSync(resolve(args.css), theme);
    await page.evaluate(() => app.customCss.reloadTheme());
    console.log("reloaded theme.css");
  });
  console.log("Obsidian is running; close it to end the demo");
  await new Promise((r) => obsidian.on("exit", r));
  unwatchFile(resolve(args.css)); // it would keep node running
}

async function desktopScreenshots(page, tmp, vault) {
  mkdirSync(out, { recursive: true });
  await enableSnippet(page, vault);
  for (const scheme of ["light", "dark"]) {
    await setScene(page, { scheme });
    const editor = spawn(args["text-editor"], ["--standalone"], {
      env: {
        ...process.env,
        HOME: join(tmp, "text-editor"), // no restored documents
        ADW_DEBUG_COLOR_SCHEME: `prefer-${scheme}`,
      },
      stdio: "ignore",
    });
    try {
      await placeWindow(windows["text-editor"], false);
      for (const [name, win] of Object.entries(windows)) {
        await placeWindow(win, true);
        const file = join(out, `gnome-${scheme}-${name}-focused.png`);
        gdbus(
          "org.gnome.Shell.Screenshot",
          "/org/gnome/Shell/Screenshot",
          "org.gnome.Shell.Screenshot.ScreenshotArea",
          ...[20, 60, 1880, height + 100],
          false,
          file,
        );
        console.log("wrote", file);
      }
    } finally {
      editor.kill();
    }
  }
}

async function waitForDevtools(port, timeoutMs = 60000) {
  const end = Date.now() + timeoutMs;
  while (Date.now() < end) {
    try {
      const res = await fetch(`http://127.0.0.1:${port}/json/version`);
      if (res.ok) return;
    } catch {
      // not up yet
    }
    await new Promise((r) => setTimeout(r, 500));
  }
  throw new Error("Obsidian did not start (no DevTools endpoint)");
}

// an Obsidian left over from an aborted run would answer instead of ours
function assertPortFree(port) {
  return new Promise((ok, fail) => {
    const server = createServer()
      .once("error", () =>
        fail(
          new Error(
            `port ${port} is in use: close the Obsidian of an earlier run, or use --port`,
          ),
        ),
      )
      .once("listening", () => server.close(ok))
      .listen(port, "127.0.0.1");
  });
}

async function main() {
  await assertPortFree(args.port);
  const { tmp, vault } = setupVault();
  const env = {
    ...process.env,
    HOME: tmp,
    XDG_CONFIG_HOME: join(tmp, "config"),
  };
  const obsidian = spawn(
    args.obsidian,
    [
      "--no-sandbox",
      "--disable-gpu",
      // no keyring: a locked one (GNOME's, found over D-Bus) would block Obsidian
      "--password-store=basic",
      `--remote-debugging-port=${args.port}`,
      `--window-size=${width},${height}`,
      ...(args.desktop
        ? ["--ozone-platform=wayland"]
        : args.demo
          ? ["--ozone-platform-hint=auto"]
          : // in Xvfb, even if a Wayland session is around, at scale 1: it
            // follows the X server's DPI, 1.047 on GitHub's runners
            ["--ozone-platform=x11", "--force-device-scale-factor=1"]),
    ],
    { env, stdio: "ignore" },
  );
  // Ctrl+C or kill: don't leave Obsidian running
  for (const signal of ["SIGINT", "SIGTERM"])
    process.once(signal, () => {
      obsidian.kill();
      process.exit(1);
    });
  try {
    await waitForDevtools(args.port);
    const browser = await chromium.connectOverCDP(
      `http://127.0.0.1:${args.port}`,
    );
    let page;
    for (let i = 0; i < 60 && !page; i++) {
      page = browser
        .contexts()
        .flatMap((c) => c.pages())
        .find((p) => p.url().startsWith("app://"));
      if (!page) await new Promise((r) => setTimeout(r, 500));
    }
    if (!page) throw new Error("no Obsidian window found");
    // in a real desktop the window has that size and focus, don't emulate them
    if (!args.desktop && !args.demo) {
      await page.setViewportSize({ width, height });
      // without a window manager the focus is random, and Obsidian dims an
      // unfocused window's header bar
      const cdp = await page.context().newCDPSession(page);
      await cdp.send("Emulation.setFocusEmulationEnabled", { enabled: true });
    }
    await page.waitForFunction(
      () =>
        window.app?.workspace?.layoutReady &&
        app.customCss?.theme === "Adwaita",
      null,
      {
        timeout: 60000,
      },
    );
    if (args.demo) {
      await demo(page, vault, obsidian);
      await browser.close();
      return;
    }

    // deterministic rendering: no animations, no blinking caret, no hover
    const noAnimations = await page.addStyleTag({
      content:
        "*, *::before, *::after { transition: none !important; animation: none !important; }",
    });
    // always: the blinking caret is not an animation the Animation domain controls
    await page.addStyleTag({
      content: "* { caret-color: transparent !important; }",
    });
    await page.mouse.move(width / 2, height - 1);

    if (args.desktop) {
      await desktopScreenshots(page, tmp, vault);
      await browser.close();
      return;
    }

    // Which selectors of the theme match the default layout? Comparing this
    // between two Obsidian versions shows rules that stopped matching.
    if (args.selectors) {
      await setScene(page, { scheme: "light" });
      await page.evaluate(() => app.workspace.rightSplit.expand());
      await settle(page);
      const result = await page.evaluate(() => {
        const sheet = [...document.styleSheets].find(
          (s) =>
            s.ownerNode?.id === "css-theme" ||
            [...(s.cssRules || [])].some((r) =>
              r.selectorText?.includes("adwaita"),
            ),
        );
        const selectors = new Set();
        const walk = (rules) => {
          for (const r of rules) {
            if (r.selectorText)
              for (const sel of r.selectorText.split(","))
                selectors.add(sel.trim());
            if (r.cssRules) walk(r.cssRules);
          }
        };
        walk(sheet.cssRules);
        const out = {};
        for (const sel of selectors) {
          // drop states and pseudo-elements, they never match a static query
          const base = sel
            .replace(
              /::?(before|after|placeholder|selection|-webkit-[a-z-]+)/g,
              "",
            )
            .replace(/:(hover|active|focus|focus-visible|focus-within)/g, "")
            .trim();
          try {
            out[sel] = !!document.querySelector(base || "*");
          } catch {
            out[sel] = null; // invalid in this engine
          }
        }
        return out;
      });
      writeFileSync(resolve(args.selectors), JSON.stringify(result, null, 2));
      const matched = Object.values(result).filter(Boolean).length;
      console.log(
        `selectors: ${matched} of ${Object.keys(result).length} match the default layout`,
      );
      await page.evaluate(() => app.workspace.rightSplit.collapse());
    }

    mkdirSync(out, { recursive: true });
    for (const scheme of ["light", "dark"]) {
      for (const s of scenarios) {
        // split views: open a second pane, screenshot, close it again
        if (s.layout) {
          await page.evaluate(async (layout) => {
            const file = app.vault.getAbstractFileByPath("Reading list.md");
            await app.workspace.getLeaf("split", layout).openFile(file);
          }, s.layout);
        }
        // split views keep the focus on their new pane
        await setScene(page, { scheme, ...s, focusFirst: !s.layout });
        const file = join(out, `${s.name}-${scheme}.png`);
        await page.screenshot({ path: file });
        console.log("wrote", file);
        if (s.layout) {
          await page.evaluate(() => {
            const leaves = [];
            app.workspace.iterateAllLeaves((l) => {
              if (
                l.getRoot() === app.workspace.rootSplit &&
                l.getViewState().state?.file === "Reading list.md" &&
                l.id !== "second"
              )
                leaves.push(l);
            });
            for (const l of leaves) l.detach();
          });
          await settle(page);
        }
        if (s.name === "overview") {
          for (const c of crops) {
            const cropFile = join(out, `${c.name}-${scheme}.png`);
            await page.screenshot({ path: cropFile, clip: c.clip });
            console.log("wrote", cropFile);
          }
        }
      }

      // header bar states, to compare with libadwaita apps. :hover/:active
      // are forced via CDP: real mouse hover is lost when taking a screenshot.
      const header = { x: 0, y: 0, width, height: 92 };
      const cdpStates = await page.context().newCDPSession(page);
      await cdpStates.send("DOM.enable");
      await cdpStates.send("CSS.enable");
      const force = async (selector, pseudo) => {
        const { root } = await cdpStates.send("DOM.getDocument", { depth: 0 });
        const { nodeId } = await cdpStates.send("DOM.querySelector", {
          nodeId: root.nodeId,
          selector,
        });
        await cdpStates.send("CSS.forcePseudoState", {
          nodeId,
          forcedPseudoClasses: pseudo,
        });
        return async () =>
          cdpStates.send("CSS.forcePseudoState", {
            nodeId,
            forcedPseudoClasses: [],
          });
      };
      const closeButton = ".titlebar-button.mod-close";
      const inactiveTab = ".mod-root .workspace-tab-header:not(.is-active)";
      const noReset = async () => async () => {};
      const states = [
        ["focused", noReset],
        ["unfocused", noReset, false],
        ["hover-close", () => force(closeButton, ["hover"])],
        ["active-close", () => force(closeButton, ["hover", "active"])],
        ["hover-tab", () => force(inactiveTab, ["hover"])],
        ["active-tab", () => force(inactiveTab, ["hover", "active"])],
      ];
      for (const [state, apply, focused = true] of states) {
        await setScene(page, { scheme, focused });
        const reset = await apply();
        await settle(page);
        const file = join(out, `header-${state}-${scheme}.png`);
        await page.screenshot({ path: file, clip: header });
        console.log("wrote", file);
        await reset();
      }
      await cdpStates.detach();

      // context menu (Obsidian's own menu, not the native one)
      await setScene(page, { scheme });
      await page
        .locator(".nav-file-title", { hasText: "Reading list" })
        .click({ button: "right" });
      await page.locator(".menu .menu-item").nth(1).hover();
      await settle(page);
      const menuFile = join(out, `context-menu-${scheme}.png`);
      await page.screenshot({ path: menuFile });
      console.log("wrote", menuFile);
      await page.keyboard.press("Escape");
      await page.mouse.move(width / 2, height - 1);
    }
    // animation filmstrips (part of the screenshots, so visual-diff covers them)
    {
      const cdp = await page.context().newCDPSession(page);
      await noAnimations.evaluate((e) => (e.disabled = true));
      for (const scheme of ["light", "dark"]) {
        for (const f of filmstrips) {
          await setScene(page, { scheme });
          const file = join(out, `${f.name}-${scheme}.png`);
          writeFileSync(file, await filmstrip(page, cdp, f.collapsed));
          console.log("wrote", file);
        }
      }
      await noAnimations.evaluate((e) => (e.disabled = false));
      await cdp.detach();
    }

    if (!args["screenshots-only"]) {
      const cdp = await page.context().newCDPSession(page);

      // README comparisons (dark, like GNOME's default for screenshots)
      for (const c of comparisons) {
        const shots = [];
        for (const theme of ["", "Adwaita"]) {
          await setScene(page, { scheme: "dark", theme });
          shots.push(await capture(page, cdp, c.clip, c.scale));
        }
        const file = join(out, `compare-${c.name}.png`);
        writeFileSync(file, joinVertically(shots));
        console.log("wrote", file);
      }

      await posters(page);

      // animation clips
      if (spawnSync(args.ffmpeg, ["-version"]).status === 0) {
        await noAnimations.evaluate((e) => (e.disabled = true));
        const videos = join(out, "../videos");
        mkdirSync(videos, { recursive: true });
        for (const c of clips) {
          await setScene(page, { scheme: "light" });
          const file = join(videos, `${c.name}.mp4`);
          await record(page, cdp, file, c.run);
          console.log("wrote", file);
        }
      } else {
        console.warn("ffmpeg not found, skipping videos");
      }
    }
    // last: no open document (closes all notes of the main area)
    await noAnimations.evaluate((e) => (e.disabled = false));
    for (const scheme of ["light", "dark"]) {
      await setScene(page, { scheme });
      await page.evaluate(async () => {
        // all leaves of the main area, including deferred background tabs
        const leaves = [];
        app.workspace.iterateAllLeaves((l) => {
          if (l.getRoot() === app.workspace.rootSplit) leaves.push(l);
        });
        for (const l of leaves.slice(1)) l.detach();
        await leaves[0].setViewState({ type: "empty" });
      });
      await page.waitForTimeout(800); // the empty view renders asynchronously
      await page.mouse.move(width / 2, height - 1);
      const file = join(out, `no-document-${scheme}.png`);
      await page.screenshot({ path: file });
      console.log("wrote", file);
    }
    await browser.close();
  } finally {
    // wait until Obsidian has exited, it still writes its config on shutdown
    if (obsidian.exitCode === null && obsidian.signalCode === null) {
      const exited = new Promise((r) => obsidian.once("exit", r));
      obsidian.kill();
      await Promise.race([exited, new Promise((r) => setTimeout(r, 5000))]);
    }
    rmSync(tmp, {
      recursive: true,
      force: true,
      maxRetries: 10,
      retryDelay: 200,
    });
  }
}

await main();
