import test from "node:test";
import assert from "node:assert/strict";
import { createRequire } from "node:module";
import { mkdir } from "node:fs/promises";
import { fileURLToPath } from "node:url";

const site = new URL("../../../.官网/", import.meta.url);
const { chromium } = createRequire(new URL("package.json", site))("playwright-core");
const home = new URL("index.html", site).href;
const reports = new URL("../../../.项目相关报告/测试/前端/项目官网/", import.meta.url);

test("物业楼宇与维修说明", async t => {
  const browser = await chromium.launch({ channel:"chrome", args:["--enable-unsafe-swiftshader"] });
  t.after(() => browser.close());
  const errors = [];
  async function open(width, height, fallback = false) {
    const page = await browser.newPage({
      viewport:{width,height}, offline:true, locale:"zh-CN", colorScheme:"light",
      reducedMotion:"reduce", hasTouch:width < 768,
    });
    page.setDefaultTimeout(7000);
    page.on("pageerror", e => errors.push(e.message));
    page.on("requestfailed", request => errors.push(request.url()));
    if (fallback) await page.addInitScript(() => {
      const original = HTMLCanvasElement.prototype.getContext;
      HTMLCanvasElement.prototype.getContext = function (kind, ...args) {
        return kind === "webgl2" ? null : original.call(this,kind,...args);
      };
    });
    await page.goto(home);
    assert.equal(await page.evaluate(() => document.documentElement.scrollWidth),width);
    await page.locator(".project-diagram svg").waitFor({state:"attached"});
    return page;
  }

  for (const [label,width,height] of [["桌面",1440,900],["手机",390,844]]) {
    await t.test(label + "旋转、设备、业务入口和图表", async () => {
      const page = await open(width,height);
      try {
        const canvas = page.locator(".live canvas");
        const markers = page.locator(".building .marker");
        await canvas.waitFor();
        await page.waitForFunction(() => document.querySelector(".building .marker").style.transform);
        assert.equal(await markers.count(),3);
        const position = () => markers.nth(1).evaluate(marker => marker.style.transform);
        const initial = await position();
        if (process.env.SAVE_SCREENSHOTS === "1") {
          await mkdir(reports,{recursive:true});
          await page.screenshot({path:fileURLToPath(new URL(label+".png",reports))});
        }
        const box = await canvas.boundingBox();
        const x = box.x + box.width * .2, y = box.y + box.height * .55;
        await page.mouse.move(x,y);
        await page.mouse.down();
        await page.mouse.move(x+box.width*.17,y,{steps:5});
        await page.mouse.up();
        const changed = async old => page.waitForFunction(value =>
          document.querySelectorAll(".building .marker")[1].style.transform !== value,old);
        await changed(initial);
        const rotated = await position();
        await canvas.press("ArrowRight");
        await changed(rotated);
        await canvas.press("Home");
        await page.waitForFunction(value => document.querySelectorAll(".building .marker")[1].style.transform === value,initial);
        for (let i = 0; i < 3; i++) {
          const button = markers.nth(i);
          if (width < 768) await button.tap();
          else await button.click();
          const panel = page.locator("#equipment");
          assert.equal(await panel.locator("strong").textContent(),await button.getAttribute("aria-label"));
          assert.equal(await panel.locator("p").textContent(),await button.getAttribute("data-detail"));
          assert.equal(await button.getAttribute("aria-expanded"),"true");
          if (i === 1) await panel.locator("button").click();
          else await button.press("Escape");
          assert.equal(await panel.isVisible(),false);
          await canvas.press("Home");
        }
        if (width < 768) {
          await page.locator(".menu").tap();
          await page.locator("#sections.open").waitFor();
          await page.keyboard.press("Escape");
          assert.equal(await page.locator("#sections").isVisible(),false);
        }
        for (const selector of [".actions .button",".role-links a[href='/admin/']"]) {
          await page.locator(selector).click();
          await page.locator("#local-info[open]").waitFor();
          await page.locator("#local-info button").click();
        }
        await page.locator(".page-jump a[href='#page-top']").click();
        assert.equal(await page.evaluate(() => window.scrollY), 0);
        const arrows = page.locator(".page-jump a");
        assert.equal(await arrows.first().isVisible(), false);
        const jump = await arrows.last().boundingBox();
        assert.ok(jump.x + jump.width >= width - 24 && jump.y + jump.height >= height - 24);
        await arrows.last().click();
        assert.ok(await page.evaluate(() => Math.abs(scrollY + innerHeight - document.scrollingElement.scrollHeight) <= 1));
        assert.equal(await arrows.last().isVisible(), false);
        await arrows.first().click();
        await canvas.evaluate(el => {
          window.testContext = el.getContext("webgl2").getExtension("WEBGL_lose_context");
          window.testContext.loseContext();
        });
        await page.locator(".hero-photo img").waitFor();
        assert.equal(await markers.first().isVisible(),false);
        await page.evaluate(() => window.testContext.restoreContext());
        await canvas.waitFor();
        await page.locator(".architecture .text-link").click();
        for (const value of ["macos","windows","ubuntu","debian","rocky","alibaba"]) {
          await page.selectOption("#diagram-platform",value);
          await page.waitForFunction(() => document.querySelector("#deployment-diagram").ariaLabel ===
            document.querySelector("#diagram-platform").selectedOptions[0].textContent+" 部署流程图");
          assert.equal(await page.locator("#deployment-diagram svg").count(),1);
        }
      } finally { await page.close(); }
    });
  }
  await t.test("顶栏逐项对应正文，部署图返回项目内部架构",async () => {
    const page = await open(390,844,true);
    try {
      const sections = await page.locator("main > section:not(.hero)").evaluateAll(items =>
        items.map(section => ["#" + section.id, section.querySelector("h2").textContent.trim()]));
      const links = page.locator('#sections a[href^="#"]');
      assert.deepEqual(await links.evaluateAll(items =>
        items.map(link => [link.hash,link.textContent.trim()])),sections);
      const menu = page.locator(".menu");
      const visit = async link => {
        if (await menu.isVisible()) await menu.tap();
        assert.ok(await link.evaluate(a => {
          const style = getComputedStyle(a);
          const height = a.clientHeight - parseFloat(style.paddingTop) - parseFloat(style.paddingBottom);
          return height <= Math.ceil(parseFloat(style.lineHeight));
        }));
        await link.click();
      };
      for (const width of [1440,1101,961,960,390,320]) {
        await page.setViewportSize({width,height:780});
        for (const [index,[hash]] of sections.entries()) {
          await visit(links.nth(index));
          await page.waitForFunction(expected => {
            const title = document.querySelector(expected + " h2").getBoundingClientRect();
            return location.hash === expected && title.top >= document.querySelector("header").getBoundingClientRect().bottom &&
              title.bottom <= innerHeight && !document.querySelector("#sections.open");
          }, hash);
        }
        assert.equal(await page.evaluate(() => document.documentElement.scrollWidth),width);
      }
      await visit(page.locator('#sections [href="diagrams.html"]'));
      const back = page.locator('header a[href="index.html#architecture"]');
      assert.equal(await back.innerText(),sections.find(([hash]) => hash === "#architecture")[1]);
      await back.click();
      await page.waitForURL(home + "#architecture");
    } finally { await page.close(); }
  });
  await t.test("窄屏无 WebGL 回退",async () => {
    const page = await open(320,700,true);
    await page.locator(".hero-photo img").waitFor();
    assert.ok(await page.locator(".hero-photo img").evaluate(img => img.naturalWidth > 0));
    assert.equal(await page.locator(".building .marker:visible,canvas:visible").count(),0);
    await page.close();
  });
  assert.deepEqual(errors,[]);
});
