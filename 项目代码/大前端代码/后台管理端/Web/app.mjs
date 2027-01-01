import { AdminStore, allowsDeploymentAdminPrefill, deploymentAdminPrefillHash, fieldValue, money } from './core.mjs';
import { icon, mountWorkbench } from './workbench.mjs';
import { mountSupportLogs } from './support-logs.mjs';
import { localizeWorkbench } from './workbench-i18n.mjs';
document.addEventListener('repair-locale-change',()=>{
  localizeSupportEntry();
  if(document.querySelector('.wb-grid')) localizeWorkbench(document.querySelector('.wb-grid'));
  if(document.querySelector('.sidebar')) localizeWorkbench(document.querySelector('.sidebar'));
  if(document.querySelector('#businessForm input[type=date]')) localizeWorkbench(document.querySelector('#businessForm'));
});
const $ = selector => document.querySelector(selector);
const escape = value => String(value ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const button = (text, action, primary = false) => `<button type="button" class="${primary?'primary':''}" data-action="${escape(action)}">${escape(text)}</button>`;
let metricObserver;
const metricWidths = new WeakMap();
function fitMetricNumbers(force=false){for(const el of document.querySelectorAll('.metric-number')){const width=el.clientWidth,base=el.closest(".wb-metrics")?23:innerWidth<900?25:29,key=`${width}:${base}`;if(!force&&metricWidths.get(el)===key)continue;metricWidths.set(el,key);el.style.fontSize=`${base}px`;el.title=el.textContent;const measured=el.scrollWidth;if(measured>width&&width>0)el.style.fontSize=`${base*width/measured}px`;}}
let spec, store, view = 'overview', page = 1, search = '', status = '', noticeTimer;
let unmount, collapsed = false;
function notify(text) { $('#notice').textContent = text; clearTimeout(noticeTimer); noticeTimer = setTimeout(() => $('#notice').textContent = '', 6000); }
const hasRole = (...roles) => roles.includes(store.actor?.role);
function labelStatus(value) { return spec.states.find(s => s.value === value)?.label || value; }
function empty() { return `<div class="empty"><h3>${spec.labels.emptyTitle}</h3><p class="muted">${spec.labels.emptyBody}</p>${button(spec.labels.reload,'reload')}</div>`; }
function handleError(error){if(!store.actor){$('#detail').close();$('#form').close();render();}notify(error.message);}
function bind(root = $('#app')) {
  root.querySelectorAll('[data-action]').forEach(b => b.onclick = () => perform(b.dataset.action).catch(handleError));
  root.querySelectorAll('[data-order]').forEach(b => b.onclick = () => detail(b.dataset.order).catch(handleError));
}
function localizeSupportEntry() {
  const entry=$('[data-action="nav:support-logs"]');
  if(!entry) return;
  const label=spec.supportLogs.labels[document.documentElement.lang]?.title || spec.supportLogs.label;
  entry.title=label;
  entry.setAttribute("aria-label",label);
  entry.querySelector("span").textContent=label;
  if(view==='support-logs') $('.workspace h1').textContent=label;
}
function render() {
  unmount?.();
  unmount = null;
  if (!store.actor) {
    view = 'overview'; page = 1; search = ''; status = '';
    loginScreen();
    return;
  }
  const data = store.snapshot;
  const menu = hasRole('support') ? [] : spec.navigation.map(n=>n.id==='overview'?{...n,label:'工作台'}:n);
  if (store.token && !store.demo && store.actor.companyId==='internal' && hasRole('admin','support')) menu.push(spec.supportLogs);
  if (hasRole('support')) view='support-logs';
  if (!menu.some(n=>n.id===view)) view='overview';
  const home = view==='overview';
  $('#app').innerHTML = `<aside class="sidebar">
    <div class="brand"><img src="./assets/RepairLogo.png" width="38" height="38" alt=""><div>${spec.brand}<small>${spec.adminTitle}</small></div></div>
    <nav aria-label="工作空间导航">${menu.map(n=>`<button class="nav ${view===n.id?'active':''}" aria-current="${view===n.id?'page':'false'}" aria-label="${n.label}" title="${n.label}" data-action="nav:${n.id}">${icon(n.id)}<span>${n.label}</span></button>`).join('')}</nav>
    <button id="menu-toggle" class="nav">${icon('collapse')}<span>收起菜单</span></button>
  </aside>
  <a class="skip-link" href="#content">跳到主要内容</a>
  <main class="workspace">
    <header class="toolbar">
      <div><h1>${menu.find(n=>n.id===view).label}</h1><small data-no-translate>${escape(store.actor.name || store.actor.id)}</small></div>
      ${home?`<form class="wb-search" role="search">${icon('search')}<input type="search" name="q" aria-label="搜索工单" placeholder="${spec.labels.search}" maxlength="250"><button>搜索</button></form>`:''}
      <div class="actions">
        ${hasRole('admin','dispatcher','customer')?button(spec.labels.create,'create',true):''}
        <button data-action="reload" class="wb-tool" aria-label="重新加载" title="重新加载">${icon('reload')}</button>
        <button data-action="theme" class="wb-tool" aria-label="显示主题" title="显示主题">${icon('theme')}</button>
        ${button(spec.labels.logout,'logout')}
      </div>
    </header>
    <div id="content" tabindex="-1"></div>
  </main>`;
  function syncSidebar() {
    $('#app').classList.toggle('wb-collapsed',collapsed);
    $('#menu-toggle').setAttribute('aria-expanded',String(!collapsed));
    $('#menu-toggle').setAttribute('aria-label',collapsed?'展开菜单':'收起菜单');
    $('#menu-toggle').title = collapsed?'展开菜单':'收起菜单';
    localizeWorkbench($('.sidebar'));
  }
  $('#menu-toggle').onclick=()=>{collapsed=!collapsed;syncSidebar();};
  syncSidebar();
  localizeSupportEntry();
  if (home) $('.wb-search').onsubmit = event=>{
    event.preventDefault();
    search=event.currentTarget.elements.q.value.trim();
    status=''; page=1; view='orders';
    reload().catch(handleError);
  };
  const content = $('#content');
  if (view==='support-logs') {
    unmount=mountSupportLogs(content,store,spec.supportLogs,handleError);
  } else if (home && hasRole('admin')) {
    unmount = mountWorkbench(content,store,spec,labelStatus,bind,handleError,planCompletion);
  } else if (home) {
    content.innerHTML = `<div class="metrics">${spec.metrics.map(m => `<div class="card"><span class="muted">${m.label}</span><div class="metric-number">${m.money?money(data.metrics?.[m.key]):data.metrics?.[m.key] || 0}</div></div>`).join('')}</div><section class="panel"><div class="section-heading"><div><h2>待办工单</h2><p class="muted">按工单阶段查看当前可办理事项。</p></div>${button("查看全部工单","nav:orders")}</div>${orderCards(data.orders.slice(0,5))}</section>`;
  } else if (view === 'orders') {
    let orders = data.orders;
    if(store.demo) orders = orders.filter(o=>(!status||o.status===status)&&JSON.stringify(o).toLowerCase().includes(search.toLowerCase()));
    const total = store.demo ? orders.length : data.orderPage?.total || orders.length;
    if(store.demo) orders=orders.slice((page-1)*30,page*30);
    content.innerHTML = `<form class="search" id="search"><input name="q" aria-label="搜索工单" placeholder="${spec.labels.search}" value="${escape(search)}"><select name="status" aria-label="工单状态"><option value="">全部状态</option>${spec.states.map(s=>`<option value="${s.value}" ${status===s.value?'selected':''}>${s.label}</option>`).join('')}</select><button class="primary">搜索</button></form><div class="grid">${orderCards(orders)}</div><div class="row"><p class="muted">共 ${total} 条 · 第 ${page} 页</p><div class="actions">${button('上一页','prev')}${button('下一页','next')}</div></div>`;
    $('#search').onsubmit = e => {e.preventDefault();search=e.target.q.value;status=e.target.status.value;page=1;reload();};
  } else if(view === 'inventory') {
    content.innerHTML = `<div class="row"><h2>库存配件</h2>${hasRole('admin','warehouse')?button('登记借用','loan',true):''}</div><div class="grid">${data.parts.length?data.parts.map(p=>`<div class="card"><h3><span data-no-translate>${escape(p.name)}</span></h3><p class="muted"><span data-no-translate>${escape(p.id)}</span> · <span data-no-translate>${escape(p.sku)}</span></p><p>可用 ${p.available} · 待检 ${p.quarantine}</p></div>`).join(''):empty()}</div><h2 style="margin-top:24px">借还记录</h2>${data.loans.length?data.loans.map(l=>`<div class="card"><h3><span data-no-translate>${escape(l.partId)}</span> · ${l.quantity} 件</h3><p class="muted">编号 <span data-no-translate>${escape(l.id)}</span> · 借用人 <span data-no-translate>${escape(l.borrowerId)}</span> · 已归还 ${(l.returnedGood||0)+(l.returnedQuarantine||0)}</p><div class="actions">${spec.loanActions.filter(a=>hasRole('admin')||a.type==='return'&&hasRole('warehouse')).map(a=>button(a.label,`loanAction:${l.id}:${a.type}`)).join('')}</div></div>`).join(''):empty()}`;
  } else if(view === 'purchases') {
    content.innerHTML = `<div class="row"><h2>采购记录</h2>${hasRole('admin','warehouse','dispatcher')?button('登记采购','purchase',true):''}</div>${data.purchases.length?data.purchases.map(p=>`<div class="card"><h3><span data-no-translate>${escape(p.partId)}</span> · ${p.quantity} 件</h3><p>供应商 <span data-no-translate>${escape(p.supplier)}</span> · 已收 ${p.received} · 单价 ${money(p.unitCents)}</p><p class="muted"><span data-no-translate>${escape(p.id)}</span> · <span data-no-translate>${escape(p.note)}</span></p>${hasRole('admin','warehouse')?button('分批收货',`receive:${p.id}`):''}</div>`).join(''):empty()}`;
  } else {
    content.innerHTML = `<section class="panel"><h2>服务环境</h2><p class="muted">测试地址与线上地址分别保存；切换后清除会话并重新登录。</p>${button('切换服务地址','environment')}${button('显示主题','theme')}<p>当前：${escape(store.base || location.origin)}</p></section><section class="panel"><h2>公司寄送信息</h2><dl>${Object.entries(data.settings || {}).map(([k,v])=>`<dt>${escape({companyAddress:'公司地址',companyReceiver:'接收人',companyPhone:'联系电话',reminderHours:'提醒小时',remarkLimit:'备注字数',demo:'演示环境'}[k] || k)}</dt><dd data-no-translate>${escape(v)}</dd>`).join('')}</dl>${hasRole('admin')?button('修改设置','settings'):''}</section><section class="panel"><h2>账号与审计</h2><div class="actions">${hasRole('admin')?button('账号管理','accounts')+button('审计记录','audit'):''}${hasRole('admin','dispatcher','finance','customer')?button('导出授权数据','export'):''}</div></section>`;
  }
  bind();
  metricObserver?.disconnect();
  metricObserver=new ResizeObserver(()=>fitMetricNumbers());
  document.querySelectorAll('.metric-number').forEach(el=>metricObserver.observe(el));
  fitMetricNumbers(true);
  document.fonts.ready.then(()=>fitMetricNumbers(true));
}
function orderCards(orders) {
  return orders.length ? orders.map(o=>`<button class="card order" data-order="${escape(o.id)}"><div class="row"><small data-no-translate>${escape(o.number)}</small><span class="badge">${escape(labelStatus(o.status))}</span></div><strong>${escape(o.device)}</strong><p>${escape(o.customer)} · ${escape(o.project)}</p><div class="row"><small data-no-translate>${escape(o.description)}</small><b>${money(o.quote?.amountCents)}</b></div></button>`).join('') : empty();
}
const deploymentPage = new URL(location.href);
let prefillRequested = deploymentPage.hash === deploymentAdminPrefillHash;
if (prefillRequested) history.replaceState(history.state, '', deploymentPage.pathname + deploymentPage.search);

function loginScreen() {
  const prefill = prefillRequested && store.demoAllowed && allowsDeploymentAdminPrefill(deploymentPage, store.base);
  prefillRequested = false;
  $('#app').innerHTML = `<main class="login card"><div class="brand">${spec.brand}<small>${spec.adminTitle}</small></div><h1>登录工作台</h1><p class="muted">${prefill?'已为本次本机调试填写演示账号，请确认后登录。':'请使用已授权账号登录。'}</p><form id="login">${store.demoAllowed&&!prefill?`<label>服务地址<input name="base" type="url" placeholder="留空使用当前服务" value="${escape(store.base)}"></label>`:''}<label>账号<input name="username" autocomplete="username" value="${prefill?'admin':''}" required></label><label>密码<input name="password" type="password" value="${prefill?'1234':''}" autocomplete="current-password" required></label><p id="loginError" class="error" role="alert"></p><button class="primary" style="width:100%">进入工作台</button></form><p class="hint">${store.demoAllowed?'Demo 仅使用合成资料；服务恢复后自动读取服务端。':'后台须先登录；服务不可用时请稍后重试。'}</p><a href="/">进入维修协同工作台</a></main>`;
  $('#login').onsubmit=async e=>{e.preventDefault();const b=e.target.querySelector('button');b.disabled=true;try{if(e.target.base){store.base=normalizeBase(e.target.base.value);await store.checkEnvironment();}await store.login(e.target.username.value,e.target.password.value);render();}catch(error){$('#loginError').textContent=error.message;}finally{b.disabled=false;}};
}
function normalizeBase(value) { if(!value.trim())return '';const u=new URL(value);if(!['http:','https:'].includes(u.protocol)||u.username||u.password||u.search||u.hash)throw Error('请填写不含账号、参数的 HTTP(S) 服务根地址');return u.href.replace(/\/$/,''); }
async function reload(){await store.refresh(`page=${page}&q=${encodeURIComponent(search)}&status=${encodeURIComponent(status)}`);render();}
async function detail(id){
  const o=await store.detail(id);if(!o)throw Error('工单不存在');
  const d=$('#detail');d.innerHTML=`<header class="toolbar"><div><h2>${escape(o.number)}</h2><span class="badge">${escape(labelStatus(o.status))}</span></div>${button('关闭','closeDetail')}</header><h2 data-no-translate>${escape(o.device)}</h2><dl>${[['客户',o.customer],['项目',o.project],['需求',o.description],['版本',o.version],['报价',money(o.quote?.amountCents)],['对客说明',o.customerNote],['内部备注',o.remark]].map(([k,v])=>`<dt>${k}</dt><dd data-no-translate>${escape(v)}</dd>`).join('')}</dl><h3>当前可办理</h3><div class="actions" id="orderActions"></div>${[['quote','当前报价'],['documents','付款资料'],['cash','收退款'],['invoices','发票'],['evidence','附件原件'],['issues','异议'],['obligations','余项'],['costs','成本'],['commissions','提成'],['acceptanceRecords','验收历史'],['events','办理记录']].map(([k,label])=>`<section><h3>${label}</h3>${Array.isArray(o[k])?(o[k].length?o[k].map(x=>`<pre class="record">${escape(JSON.stringify(x,null,2))}</pre>`).join(''):'<p class="muted">暂无记录</p>'):`<pre>${escape(JSON.stringify(o[k]||{},null,2))}</pre>`}</section>`).join('')}`;
  const actions=o.allowedActions || [];
  spec.actions.filter(a=>actions.includes(a.type)).forEach(a=>{const b=document.createElement('button');b.textContent=a.label;b.onclick=()=>openForm(a.label,a.fields,p=>store.act(o,a.type,p),a.type==='sign_quote'?{quoteVersion:o.quote?.version}:a.type==='remark'?{remark:o.remark,customerNote:o.customerNote}:{});$('#orderActions').append(b);});
  bind(d);if(!d.open)d.showModal();
}
async function readFile(file){if(file.size>8*1024*1024)throw Error('文件不能超过8MB');return new Promise((resolve,reject)=>{const r=new FileReader();r.onload=()=>resolve(String(r.result).split(',')[1]);r.onerror=()=>reject(Error('文件读取失败'));r.readAsDataURL(file);});}
function openForm(title,fields,submit,values={}) {
  const d=$('#form'), formEpoch=store.epoch;let signatures={};
  d.innerHTML=`<header class="toolbar"><h2>${escape(title)}</h2>${button('取消','closeForm')}</header><form id="businessForm">${fields.map(f=>{const value=values[f.key]??f.value;const name=escape(f.key),text=escape(value);if(f.type==='bool')return `<label class="check"><input name="${name}" type="checkbox" ${value?'checked':''}>${f.label}</label>`;if(f.type==='signature')return `<label>${f.label}<canvas class="signature" width="640" height="256" data-key="${name}"></canvas></label><button type="button" data-clear="${name}">清除签名</button>`;return `<label>${f.label}${f.required?' *':''}${f.type==='select'?`<select name="${name}">${f.options.map(x=>`<option value="${x.value}" ${value===x.value?'selected':''}>${x.label}</option>`).join('')}</select>`:f.type==='textarea'?`<textarea name="${name}" ${f.required?'required':''}>${text}</textarea>`:`<input name="${name}" type="${f.type==='file'?'file':f.type==='date'?'date':f.type==='datetime'?'datetime-local':['int','money'].includes(f.type)?'number':'text'}" ${['int','money'].includes(f.type)?`min="0" step="${f.type==='money'?'0.01':'1'}"`:''} value="${f.type==='money'?Number(value||0)/100:f.type==='file'?'':text}" ${f.required?'required':''}>`}</label>`;}).join('')}<p id="formError" class="error" role="alert"></p><div class="actions"><button class="primary">${spec.labels.submit}</button>${button(spec.labels.cancel,'closeForm')}</div></form>`;
  d.querySelectorAll('canvas').forEach(c=>{const ctx=c.getContext('2d');ctx.lineWidth=3;ctx.lineCap='round';ctx.strokeStyle='#142c35';let down=false;const point=e=>{const r=c.getBoundingClientRect();return [(e.clientX-r.left)*c.width/r.width,(e.clientY-r.top)*c.height/r.height];};c.onpointerdown=e=>{down=true;c.setPointerCapture(e.pointerId);ctx.beginPath();ctx.moveTo(...point(e));};c.onpointermove=e=>{if(down){ctx.lineTo(...point(e));ctx.stroke();signatures[c.dataset.key]=c.toDataURL('image/png');}};c.onpointerup=c.onpointercancel=()=>down=false;d.querySelector(`[data-clear="${c.dataset.key}"]`).onclick=()=>{ctx.clearRect(0,0,c.width,c.height);delete signatures[c.dataset.key];};});
  bind(d);$('#businessForm').onsubmit=async e=>{e.preventDefault();const b=e.target.querySelector('button.primary');b.disabled=true;try{const payload={};for(const f of fields){const el=e.target.elements.namedItem(f.key);const raw=f.type==='signature'?signatures[f.key]||'':f.type==='bool'?el.checked:f.type==='file'?(el.files[0]?await readFile(el.files[0]):''):el.value;payload[f.key]=fieldValue(f,raw);if(f.type==='file'&&el.files[0]){payload.name=el.files[0].name;payload.mime=el.files[0].type;}}
    if(formEpoch!==store.epoch)throw Error('身份已改变，请重新办理');await submit(payload);if(formEpoch!==store.epoch){d.close();render();return;}d.close();$('#detail').close();render();notify(store.demo?'已保存到独立合成演示':'服务端已确认保存');
  }catch(error){if(!store.actor){handleError(error);}else if(formEpoch===store.epoch){$('#formError').textContent=error.message;}}finally{b.disabled=false;}};
  if(!d.open)d.showModal();
}
const field=(key,label,value='',type='text')=>({key,label,value,type,required:true});
function planCompletion(project) {
  const date = project.plannedCompletion || '';
  openForm(project.number,[{key:'date',label:'计划完成日期',type:'date',value:date}],p=>store.setProjectDate(project,p.date));
  const form = $('#businessForm');
  const input = form.elements.namedItem('date');
  input.min='0001-01-01';
  input.max='9999-12-31';
  if (date) {
    const clear = document.createElement('button');
    clear.type='button';
    clear.textContent='清空日期';
    clear.onclick=()=>{input.value='';input.focus();};
    form.querySelector('.actions').append(clear);
  }
  localizeWorkbench(form);
}
async function perform(action){
  const [type,id,arg]=action.split(':');
  if(type==='nav'){view=id;render();}else if(type==='reload') {
    if(view==='support-logs') render();
    else await reload();
  }
  else if(type==='prev'){page=Math.max(1,page-1);await reload();}else if(type==='next'){const total=store.snapshot.orderPage?.total||store.snapshot.orders.length;if(page*30<total){page++;await reload();}}
  else if(type==='logout'){if(store.token)store.request('/logout',{}).catch(()=>{});store.logout();$('#detail').close();$('#detail').replaceChildren();$('#form').close();$('#form').replaceChildren();$('#notice').textContent='';render();}
  else if(type==='closeDetail')$('#detail').close();else if(type==='closeForm')$('#form').close();
  else if(type==='create')openForm(spec.labels.create,spec.createOrder,p=>store.create(p),store.actor.role==='customer'?{customerId:store.actor.id,companyId:store.actor.companyId,customer:store.actor.name}:{});
  else if(type==='loan')openForm('登记借用',spec.loan,p=>store.write('/loans',p,()=>{const part=store.local.parts.find(x=>x.id===p.partId);if(!part||p.quantity<1||p.quantity>part.available||p.borrowerId!=='engineer')throw Error('请检查库存、数量与工程师账号');const o=store.local.orders.find(x=>x.id===p.orderId);if(o?.status==='completed')throw Error('完结单须先重开');part.available-=p.quantity;const loan={...p,id:crypto.randomUUID(),version:1,returnedGood:0,returnedQuarantine:0,consumed:0,disposed:0,outstanding:p.quantity,transfers:[]};store.local.loans.push(loan);return loan;}));
  else if(type==='purchase')openForm('登记采购',spec.purchase,p=>store.write('/purchases',p,()=>{if(p.quantity<1)throw Error('数量须大于0');const purchase={...p,id:crypto.randomUUID(),version:1,received:0};store.local.purchases.push(purchase);return purchase;}));
  else if(type==='receive'){const item=store.snapshot.purchases.find(x=>x.id===id);openForm('分批收货',spec.receivePurchase,p=>store.write(`/purchases/${id}/receive`,{...p,version:item.version},()=>{const x=store.local.purchases.find(x=>x.id===id);if(p.quantity<1||x.received+p.quantity>x.quantity)throw Error('收货数量超出剩余数量');x.received+=p.quantity;x.version++;store.local.parts.find(a=>a.id===x.partId).available+=p.quantity;return x;}));}
  else if(type==='loanAction'){const item=store.snapshot.loans.find(x=>x.id===id),a=spec.loanActions.find(x=>x.type===arg);openForm(a.label,a.fields,p=>store.write(`/loans/${id}/actions`,{type:arg,version:item.version,payload:p},()=>{const x=store.local.loans.find(x=>x.id===id),remain=x.outstanding;if(p.quantity<1||p.quantity>remain)throw Error('数量超出未归还数量');if(arg!=='return'&&store.actor.role!=='admin')throw Error('须管理员批准');if(arg==='consume'&&!x.orderId)throw Error('耗用须关联工单');if(arg==='transfer'){x.transfers.push({...p,at:new Date().toISOString()});}else{const key=arg==='return'?(p.condition==='good'?'returnedGood':'returnedQuarantine'):arg==='consume'?'consumed':'disposed';x[key]+=p.quantity;x.outstanding-=p.quantity;}x.version++;if(arg==='return'){const part=store.local.parts.find(a=>a.id===x.partId);part[p.condition==='good'?'available':'quarantine']+=p.quantity;}return x;}));}
  else if(type==='settings')openForm('公司寄送信息',[field('companyAddress','公司地址',store.snapshot.settings.companyAddress),field('companyReceiver','接收人',store.snapshot.settings.companyReceiver),field('companyPhone','电话',store.snapshot.settings.companyPhone),field('reminderHours','提醒小时',24,'int'),field('remarkLimit','备注字数',2000,'int')],p=>store.write('/settings',p,()=>store.local.settings=p));
  else if(type==='environment'){let mode='test';try{mode=localStorage.getItem('repair-admin-mode')||'test';}catch{}openForm('切换服务地址',[{...field('mode','环境',mode,'select'),options:[{value:'test',label:'测试环境'},{value:'production',label:'线上环境'}]},field('base','服务根地址',store.base||location.origin)],async p=>{const base=normalizeBase(p.base);try{localStorage.setItem(`repair-admin-${p.mode}`,base);localStorage.setItem('repair-admin-mode',p.mode);}catch{}store.logout();store.base=base;});$('#businessForm').elements.mode.onchange=e=>{try{$('#businessForm').elements.base.value=localStorage.getItem(`repair-admin-${e.target.value}`)||'';}catch{}};}
  else if(type==='theme')openForm('显示主题',[{...field('theme','主题','system','select'),options:[{value:'system',label:'跟随系统'},{value:'light',label:'浅色'},{value:'dark',label:'深色'}]}],async p=>{try{localStorage.setItem('repair-admin-theme',p.theme);}catch{}applyTheme(p.theme);});
  else if(type==='accounts'||type==='audit'){const readEpoch=store.epoch;const result=await store.request(type==='accounts'?'/accounts':'/audit');if(readEpoch!==store.epoch)return;const d=$('#detail');d.innerHTML=`<div class="toolbar"><h2>${type==='accounts'?'账号管理':'审计记录'}</h2>${button('关闭','closeDetail')}</div>${(type==='accounts'?result:result.items||[]).length?`<pre>${escape(JSON.stringify(result,null,2))}</pre>`:empty()}`;if(type==='accounts'&&store.actor.role==='admin')for(const a of result){if(a.id===store.actor.id)continue;const b=document.createElement('button');b.innerHTML=`<span data-no-translate>${escape(a.name)}</span>：${a.status==='active'?'停用':'启用'}`;b.onclick=()=>openForm('变更账号状态',[field('reason','原因')],p=>store.write(`/accounts/${encodeURIComponent(a.id)}/status`,{...p,status:a.status==='active'?'disabled':'active'},()=>{throw Error('账号管理必须连接服务端');}));d.append(b);}bind(d);if(!d.open)d.showModal();}
  else if(type==='export'){const epoch=store.epoch,result=await store.request('/export');if(epoch!==store.epoch||!result.actor||!['id','role','companyId','authVersion'].every(k=>result.actor[k]===store.actor[k]))throw Error('导出身份已改变');const a=document.createElement('a');a.href=URL.createObjectURL(new Blob([JSON.stringify(result,null,2)],{type:'application/json'}));a.download='维修授权数据.json';a.click();setTimeout(()=>URL.revokeObjectURL(a.href),1000);}
}
function applyTheme(mode){document.documentElement.dataset.theme=mode;document.documentElement.style.colorScheme=mode==='system'?'light dark':mode;}
async function main(){try{const response=await fetch('/admin-contract/admin-ui.json');if(!response.ok)throw Error('共享界面规范未加载');spec=await response.json();store=new AdminStore(spec);try{const mode=localStorage.getItem('repair-admin-mode')||'test';store.base=localStorage.getItem(`repair-admin-${mode}`)||'';applyTheme(localStorage.getItem('repair-admin-theme')||'system');}catch{}try{await store.openAdmin();}catch(error){notify(error.message);}render();}catch(e){$('#app').innerHTML=`<main class="login card"><h1>工作台暂未准备好</h1><p>${escape(e.message)}</p><button onclick="location.reload()">重新加载</button></main>`;}}
main();
