// 以各 README 的 Mermaid 图为准，生成官网使用的本地图表。仅开发时运行。
import assert from "node:assert/strict";
import { readFile, writeFile } from "node:fs/promises";
import { createRequire } from "node:module";
import { join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const [mermaidPackage, playwrightPackage, browserPath] = process.argv.slice(2);
assert(mermaidPackage && playwrightPackage && browserPath,
  "需要 Mermaid 包目录、Playwright 包目录和 Chrome 可执行文件。");

const packageRoot = resolve(mermaidPackage);
const renderer = JSON.parse(await readFile(join(packageRoot, "package.json"), "utf8"));
assert.equal(renderer.version, "12.4.1", "请使用锁定的 Mermaid 12.4.1。");

const require = createRequire(import.meta.url);
const { chromium } = require(resolve(playwrightPackage));
const sources = {
  architecture: "README.md",
  macos: "../../部署/MacOS/README.md",
  windows: "../../部署/Windows/README.md",
  ubuntu: "../../部署/Ubuntu/README.md",
  debian: "../../部署/Debian/README.md",
  rocky: "../../部署/RockyLinux/README.md",
  alibaba: "../../部署/AlibabaCloudLinux/README.md",
};
const browser = await chromium.launch({ executablePath: resolve(browserPath) });
const assets = {};

try {
  const page = await browser.newPage();
  await page.setContent("<!doctype html><meta charset=utf-8><div id=diagram></div>");
  await page.addScriptTag({ path: join(packageRoot, "dist", "mermaid.min.js") });
  await page.evaluate(() => window.mermaid.initialize({
    startOnLoad: false,
    securityLevel: "strict",
    deterministicIds: true,
    htmlLabels: false,
    theme: "base",
    themeVariables: {
      fontFamily: '"PingFang SC","Microsoft YaHei",system-ui,sans-serif',
      fontSize: "16px",
      primaryColor: "#f7ece8",
      primaryBorderColor: "#a85b57",
      primaryTextColor: "#211a1b",
      lineColor: "#765352",
      edgeLabelBackground: "#fffdfb",
    },
    flowchart: { useMaxWidth: false, htmlLabels: false, padding: 12 },
  }));
  for (const [key, filename] of Object.entries(sources)) {
    const markdown = await readFile(new URL(filename, import.meta.url), "utf8");
    const blocks = [...markdown.matchAll(/^```mermaid\s*\n([\s\S]*?)^```\s*$/gm)];
    assert.equal(blocks.length, 1, filename + " 必须仅有一幅图。");
    assets[key] = await page.evaluate(async ({ key, source }) => {
      const { svg } = await window.mermaid.render("repair-" + key, source);
      const target = document.querySelector("#diagram");
      target.innerHTML = svg;
      const root = target.querySelector("svg[viewBox]");
      if (!root || root.querySelector("foreignObject, script, image, a")) {
        throw new Error("图表须为纯 SVG。");
      }

      // 固化展示属性，官网无需为生成图放开内联样式。
      const appearance = {
        path: ["fill", "stroke", "stroke-width", "stroke-linecap", "stroke-linejoin", "stroke-dasharray"],
        rect: ["fill", "stroke", "stroke-width"],
        polygon: ["fill", "stroke", "stroke-width"],
        text: ["fill", "font-family", "font-size", "font-weight", "text-anchor", "dominant-baseline"],
      };
      for (const [tag, properties] of Object.entries(appearance)) {
        for (const shape of root.querySelectorAll(tag)) {
          const style = getComputedStyle(shape);
          for (const property of properties) shape.setAttribute(property, style.getPropertyValue(property));
        }
      }
      root.querySelectorAll("style").forEach(style => style.remove());
      root.querySelectorAll("[style]").forEach(node => node.removeAttribute("style"));
      root.removeAttribute("style");
      root.removeAttribute("width");
      root.removeAttribute("height");
      root.removeAttribute("aria-roledescription");
      root.setAttribute("aria-hidden", "true");
      return root.outerHTML;
    }, { key, source: blocks[0][1] });
  }
} finally {
  await browser.close();
}

const { architecture, ...platforms } = assets;
for (const [filename, diagrams] of Object.entries({
  "diagram-architecture.js": { architecture },
  "diagram-assets.js": platforms,
})) {
  await writeFile(fileURLToPath(new URL(filename, import.meta.url)),
    "// 由生成图表.mjs 读取 README 中的 Mermaid 源生成。\nwindow.RepairWorkbenchDiagrams = " +
    JSON.stringify(diagrams, null, 2) + ";\n");
}
