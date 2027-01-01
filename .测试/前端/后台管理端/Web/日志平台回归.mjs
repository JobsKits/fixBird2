// Created by Jobs. Only use an isolated, synthetic loopback instance.
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { randomUUID } from 'node:crypto';

const url=new URL(process.env.WB_INTEGRATION_URL);
assert.equal(url.hostname,'127.0.0.1');
assert.ok(url.port&&!['8098','8099'].includes(url.port));
const {chromium}=createRequire(import.meta.url)('playwright');
const browser=await chromium.launch({executablePath:process.env.WB_CHROME});
const username='help_'+randomUUID().slice(0,8), password=randomUUID();
const errors=[];
const entry='[data-action="nav:support-logs"]';
const create=async()=>{
  const page=await browser.newPage();
  page.setDefaultTimeout(6500);
  page.on('pageerror',error=>errors.push(String(error)));
  await page.goto(url.origin+'/admin/');
  await page.waitForSelector('#login');
  await page.waitForSelector('#repairLocale');
  return page;
};
async function login(page,username,password) {
  await page.fill('#login [name=username]',username);
  await page.fill('#login [name=password]',password);
  await page.click('#login button');
}
try {
  const admin=await create();
  const titles={
    "zh-CN": "日志查询",
    "zh-TW": "日誌查詢",
    "en": "Log search",
    "ja": "ログ検索",
    "fr": "Recherche de journaux",
    "es": "Búsqueda de registros",
    "de": "Protokollsuche",
    "ru": "Поиск по журналам",
    "ko": "로그 검색",
    "bo": "ཐོ་དེབ་འཚོལ་ཞིབ།"
  };
  const {supportLogs:{labels}}=await (await admin.request.get(url.origin+'/admin-contract/admin-ui.json')).json();
  await login(admin,'admin','1234');
  await admin.click(entry);
  await admin.click('.sl-admin summary');
  await admin.fill('#sl-grants [name=username]',username);
  await admin.fill('#sl-grants [name=password]',password);
  await admin.fill('#sl-grants [name=id]','repair');
  await admin.fill('#sl-grants [name=viewName]','工单排查');
  await admin.check('#sl-grants [value=orders]');
  await admin.click('.sl-add');
  await admin.locator('#sl-grants [name=id]').last().fill('identity');
  await admin.locator('#sl-grants [name=viewName]').last().fill('登录排查');
  await admin.locator('#sl-grants [value=identity]').last().check();
  await admin.click('#sl-grants .primary');
  await admin.waitForSelector('#sl-search');
  assert.equal(await admin.locator('#sl-search [name=viewId] option').count(),2);
  const client=await browser.newPage();
  client.setDefaultTimeout(6500);
  await client.goto(url.origin);
  await client.click('button[data-view=settings]');
  await client.fill('#loginForm [name=username]',username);
  await client.fill('#loginForm [name=password]','intentional-error');
  const failed=client.waitForResponse(res=>res.url().endsWith('/login')&&res.status()===401);
  await client.click('#loginForm button[type=submit]');
  const trace=(await failed).headers()['x-repair-trace-id'];
  assert.ok(trace);
  await client.locator('#connectionNote').filter({hasText:trace}).waitFor();
  await client.close();
  const page=await create(),calls=[];
  page.on('request',request=>{if(request.url().includes('/api/v38/'))calls.push(new URL(request.url()).pathname);});
  await login(page,username,'intentional-failure');
  await page.waitForSelector('#loginError:not(:empty)');
  assert.match(await page.textContent('#loginError'),/[a-f0-9-]{36}/);
  await login(page,username,password);
  await page.waitForSelector('#sl-search');
  assert.equal(await page.locator('.sidebar nav button').count(),1);
  assert.equal(await page.locator('.sl-admin,[data-action=create]').count(),0);
  assert.equal(await page.inputValue('[name=minutes]'),'15');
  assert.ok(!calls.some(c=>c.includes('query')));
  await page.selectOption('[name=viewId]','identity');
  await page.selectOption('[name=minutes]','60');
  await page.fill('[name=query]',trace);
  await page.press('[name=query]','Enter');
  await page.click('.sl-item summary');
  assert.ok((await page.textContent('.sl-item')).includes(trace));
  assert.equal(await page.locator('.sl-chart i').count(),12);
  for(const width of [320,390,1280]){
    await page.emulateMedia({colorScheme:width<600?'dark':'light'});
    await page.setViewportSize({width,height:780});
    if(process.env.WB_BROWSER_SCREENSHOTS) {
      if(!await page.locator('.sl-item[open]').count())await page.click('.sl-item summary');
      await page.evaluate(async()=>{window.scrollTo(0,0);await document.fonts.ready;await Promise.allSettled(document.getAnimations().map(a=>a.finished));});
      await page.screenshot({path:process.env.WB_BROWSER_SCREENSHOTS+'/discover-'+width+'.png',fullPage:true});
    }
    for (const locale of ['en','fr','zh-Hant','de','bo','es','ja','ru','ko','zh-Hans']){
      await page.selectOption('#repairLocale',locale);
      const key=({'zh-Hans':'zh-CN','zh-Hant':'zh-TW'})[locale]||locale;
      assert.equal(await page.textContent('#sl-search .primary'),labels[key].run);
      assert.equal(await page.textContent('.workspace h1'),labels[key].title);
      assert.equal(await page.textContent('.sl-title h2'),titles[key]);
      assert.equal(await page.inputValue('[name=query]'),trace);
      assert.equal(await page.inputValue('[name=viewId]'),'identity');
      assert.equal(await page.inputValue('[name=minutes]'),'60');
      assert.equal(await page.locator('.sl-item').count(),1);
      assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth>innerWidth+1),false,'overflow at '+width+' '+locale);
    }
  }
  await page.evaluate(()=>window.dispatchEvent(new PageTransitionEvent('pagehide',{persisted:true})));
  assert.ok(!(await page.textContent('body')).includes(trace));
  await page.evaluate(()=>window.dispatchEvent(new PageTransitionEvent('pageshow',{persisted:true})));
  await page.waitForSelector('#sl-search');
  assert.equal(await page.inputValue('[name=query]'),'');
  await page.selectOption('[name=viewId]','identity');
  await page.selectOption('[name=minutes]','0');
  await page.click('[data-scene=login]');
  await page.waitForSelector('.sl-item');
  assert.equal(await page.locator('.sl-item [data-action-log=create],[name=user]').count(),0);
  await page.click('.sl-star');
  await page.click('.sl-bookmarks');
  assert.match(await page.textContent('.sl-memory'),/登录失败/);
  await page.click('.sl-bookmarks');
  await page.locator('.sl-item summary').first().click();
  await page.locator('[data-action-log=analysis]').first().click();
  await page.locator('.sl-item [role=status]').first().filter({hasText:'本地规则建议'}).waitFor();
  await page.locator('[data-action-log=status]').first().click();
  await page.waitForSelector('.sl-item');
  assert.equal(await page.inputValue('[name=status]'),'401');
  await page.click('.sl-reset');
  await page.selectOption('[name=minutes]','0');
  await page.fill('[name=query]','401');
  await page.click('#sl-search .primary');
  await page.waitForSelector('.sl-item');
  await page.fill('[name=query]','service:orders');
  await page.click('#sl-search .primary');
  await page.getByText(labels['zh-CN'].denied,{exact:true}).waitFor();
  await page.fill('[name=query]','bad:field');
  await page.click('#sl-search .primary');
  await page.getByText(labels['zh-CN'].invalid,{exact:true}).waitFor();
  await page.fill('[name=query]','599');
  await page.click('#sl-search .primary');
  await page.getByText(labels['zh-CN'].empty,{exact:true}).waitFor();
  await page.click('.sl-reset');
  assert.equal(await page.inputValue('[name=query]'),'');
  await page.selectOption('[name=viewId]','identity');
  await page.fill('[name=query]',trace);
  await page.click('#sl-search .primary');
  await page.waitForSelector('.sl-item');
  assert.ok(!(await page.evaluate(()=>JSON.stringify([localStorage,sessionStorage]))).includes(trace));
  assert.ok(!calls.some(c=>!/^\/api\/v38\/(login|healthz|session|support\/logs\/(access|query|ops))$/.test(c)),JSON.stringify(calls));
  await admin.selectOption('[name=viewId]','identity');
  await admin.click('[data-scene=login]');
  await admin.locator('.sl-item summary').first().click();
  await admin.locator('[data-action-log=create]').first().click();
  await admin.click('[data-resolve]');
  await admin.locator('.sl-panel').filter({hasText:'已解决'}).waitFor();
  await admin.fill('.sl-rule [name=limit]','3');
  await admin.click('.sl-rule button:last-child');
  await admin.waitForSelector('.sl-rule [value="3"]');
  await admin.click('[data-health=identity]');
  await admin.waitForSelector('.sl-chart');
  assert.equal(await admin.inputValue('[name=minutes]'),'5');
  await admin.click('.sl-admin summary');
  await admin.selectOption('#sl-grants [name=reader]',{label:username});
  await admin.locator('#sl-grants fieldset button').first().click();
  await admin.locator('#sl-grants fieldset button').first().click();
  const saved=admin.waitForResponse(res=>res.url().endsWith('/admin/support/readers')&&res.request().method()==='POST');
  await admin.click('#sl-grants .primary');
  assert.equal((await saved).status(),200);
  await page.click('.sl-refresh');
  await page.waitForSelector('#login');
  assert.ok(!(await page.textContent('body')).includes(trace));
  await login(page,username,password);
  await page.getByText(labels['zh-CN'].unconfigured,{exact:true}).waitFor();
  await page.click('[data-action=logout]');
  await login(page,'dispatcher','Demo-Repair-2026!');
  await page.waitForSelector('.sidebar');
  assert.equal(await page.locator(entry).count(),0);
  assert.deepEqual(errors,[]);
  console.log('PASS 日志查询 · 管理授权、客服查询、十语宽窄、脱敏拒绝、撤权、换号');
} catch(error){console.error(errors);throw error;}
finally {await browser.close();}
