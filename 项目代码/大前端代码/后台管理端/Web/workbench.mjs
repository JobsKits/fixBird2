// Created by Jobs.
import { money } from './core.mjs';
import { localizeWorkbench } from './workbench-i18n.mjs';

const esc = value => String(value ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const paths = {
  overview:'M3 3h7v7H3z M14 3h7v7h-7z M3 14h7v7H3z M14 14h7v7h-7z',
  orders:'M7 4H4v17h16V4h-3 M8 2h8v5H8z M8 12h8 M8 16h5',
  inventory:'M3 7l9-5 9 5v10l-9 5-9-5z M3 7l9 5 9-5 M12 12v10 M8 5l9 5',
  purchases:'M2 4h3l3 12h11l3-9H6 M10 20a1 1 0 1 1-2 0 1 1 0 1 1 2 0 M20 20a1 1 0 1 1-2 0 1 1 0 1 1 2 0',
  settings:'M3 6h7m4 0h7 M3 12h2m4 0h12 M3 18h10m4 0h4 M10 4h4v4h-4z M5 10h4v4H5z M13 16h4v4h-4z',
  theme:'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0 M12 3v18 M15 5v14 M18 7v10',
  collapse:'M3 5h18 M3 12h9 M3 19h18 M20 9l-3 3 3 3',
  search:'M17 10a7 7 0 1 1-14 0 7 7 0 1 1 14 0 M15 15l6 6',
  accounts:'M15 8a4 4 0 1 1-8 0 4 4 0 1 1 8 0 M3 20v-1a8 5 0 0 1 16 0v1 M18 4a4 4 0 0 1 0 8 M20 15l2 3',
  audit:'M20 12a8 8 0 1 1-2-5 M20 3v5h-5 M12 7v6l3 2',
  next:'M9 5l7 7-7 7',
  prev:'M15 5l-7 7 7 7',
  reload:'M20 10a8.5 8.5 0 1 0-1 7 M20 4v6h-6',
  tasks:'M4 5h16v16H4z M8 12l3 3 6-6 M8 3v4 M16 3v4',
  'support-logs':'M5 3h14v8 M5 3v18h6 M8 7h8 M8 11h4 M19 16a3 3 0 1 1-6 0 3 3 0 0 1 6 0 M18 18l3 3',
  pulse:'M2 13h5l3-9 4 16 3-7h5'
};

export function icon(key) {
  return `<svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${paths[key] || paths.orders}"/></svg>`;
}

const periods = [['year','1年'],['half','半年'],['quarter','一个季度'],['month','一个月'],['fortnight','半个月'],['week','一周']];
const day = 86400000, offset = 8 * 3600000;
const dayIndex = time => Math.floor((time + offset) / day);
const dateText = time => new Date(time + offset).toISOString().slice(0,16).replace('T',' ');

// 上海自然日口径。整月回推时把缺少的日期截到月末，避免 3 月 31 日回推到 3 月。
export function periodStart(period, now) {
  const today = dayIndex(now);
  if (period === 'week' || period === 'fortnight') return (today - (period === 'week' ? 6 : 14)) * day - offset;
  const d = new Date(today * day);
  const months = {month:1, quarter:3, half:6, year:12}[period];
  const month = d.getUTCMonth() - months, year = d.getUTCFullYear();
  const end = new Date(Date.UTC(year,month+1,0)).getUTCDate();
  return Date.UTC(year,month,Math.min(end,d.getUTCDate()) + 1) - offset;
}

const groups = ['待处理','处理中','待完结','已完结'];
const steps = [
  ['pending_intake','pending_arrangement'],
  ['diagnosis_quotation','pending_customer_confirmation'],
  ['pending_execution','repairing','pending_quality_check'],
  ['pending_delivery','pending_acceptance'],
  ['settling','pending_completion'],
  ['completed']
];

export function stage(status) {
  const step = steps.findIndex(values => values.includes(status));
  return { step:step + 1, group:[0,1,1,1,2,3][step] };
}

export function deadline(time, status, now) {
  if (!Number.isFinite(time) || status === 'completed') return '';
  if (time < now) return 'late';
  if (dayIndex(time) === dayIndex(now)) return 'today';
  return dayIndex(time) - dayIndex(now) === 1 ? 'soon' : '';
}

function dateBadge(time,status,now) {
  if (!Number.isFinite(time)) return '<span class="muted">未设置</span>';
  const kind = deadline(time,status,now);
  return `<span class="wb-date ${kind}"><time>${dateText(time)}</time>${kind ? `<strong>${({late:'已逾期',today:'今日到期',soon:'明日到期'})[kind]}</strong>` : ''}</span>`;
}

export function projectRows(projects) {
  return projects.map(p=>{
    const tasks = p.status === 'completed' ? [] : p.tasks;
    const due = p.plannedCompletion ? Date.parse(p.plannedCompletion+'T23:59:59.999+08:00') : Infinity;
    return {...p,...stage(p.status),tasks,due,created:Date.parse(p.createdAt)};
  }).sort((a,b)=>a.due-b.due || Number(a.status==='completed')-Number(b.status==='completed') || b.created-a.created || a.number.localeCompare(b.number));
}

function localRows(orders) {
  return orders.map(o=>({
    ...o, owner:o.ownerId || o.assigneeId,
    tasks:[{title:o.summary?.nextTask}, ...(o.issues || []).filter(i=>!i.resolved), ...(o.obligations || []).filter(t=>!t.resolved)]
  }));
}

export function distribution(rows,period,now) {
  const start = periodStart(period,now);
  const items = rows.filter(o=>o.created>=start && o.created<=now && o.group!=null);
  return {items,counts:groups.map((_,i)=>items.filter(o=>o.group===i).length)};
}

function ring(counts,selected) {
  const total = counts.reduce((a,b)=>a+b,0);
  let angle = 0;
  const segments = counts.map((count,i)=>{
    if (!count) return '';
    const start = angle;
    const portion = count*100/total;
    angle += portion;
    return `<circle class="segment group-${i}" data-part="${i}" cx="64" cy="64" r="53" stroke-width="17" pathLength="100" stroke-dasharray="${portion} ${100-portion}" stroke-dashoffset="${-start}" transform="rotate(-90 64 64)"><title>${groups[i]} · ${count}</title></circle>`;
  }).join('');
  const legend = counts.map((count,i)=>`<button class="wb-key group-${i}" data-part="${i}" aria-pressed="${selected===i}" ${count?'':'disabled'}><i></i><span>${groups[i]}</span><b>${count}</b><span>${total?(count*100/total).toFixed(1):'0'}%</span></button>`).join('');
  return `<div class="wb-donut"><svg viewBox="0 0 128 128" fill="none" aria-hidden="true"><circle cx="64" cy="64" r="53" stroke="var(--surface-alt)" stroke-width="17"/>${segments}</svg><div><small>${total?'工单总数':'暂无工单'}</small><b>${total}</b></div></div><div class="wb-legend">${legend}</div>`;
}

function pagination(index,total,type) {
  if (total<=1) return '';
  return `<div class="wb-pages"><button aria-label="上一页" data-${type}="-1" ${index===0?'disabled':''}>${icon('prev')}</button><span>${index+1} / ${total}</span><button aria-label="下一页" data-${type}="1" ${index===total-1?'disabled':''}>${icon('next')}</button></div>`;
}

function taskList(items,index,now) {
  const controls = pagination(index,Math.ceil(items.length/4),'todos');
  const list = items.slice(index*4,index*4+4).map(t=>`<button class="wb-task" data-order="${esc(t.id)}">
    <span class="wb-symbol">${icon(t.visitAt?'audit':'tasks')}</span>
    <span class="wb-task-main"><b data-no-translate>${esc(t.title)}</b><small data-no-translate>${esc(t.number)} · ${esc(t.project)}</small></span>
    <span class="wb-task-meta">${t.visitAt && Number.isFinite(t.time)?`<small>上门行程</small> <time>${dateText(t.time)}</time>`:Number.isFinite(t.time)?dateBadge(t.time,t.status,now):`<small data-no-translate>${esc(t.owner)}</small>`}</span>
    ${icon('next')}</button>`).join('');
  return `<div class="wb-head"><h2>待办事项 <span class="wb-count">${items.length}</span></h2>${controls}</div>${list||'<div class="wb-empty">暂无待办</div>'}`;
}

function planDate(p,now) {
  if (p.status==='completed') return esc(p.plannedCompletion) || '—';
  const kind=deadline(p.due,p.status,now);
  const message={late:'已逾期',today:'今日到期',soon:'明日到期'}[kind];
  return `<button class="wb-plan wb-date ${kind}" data-plan="${esc(p.id)}" title="计划完成日期"><span>${esc(p.plannedCompletion)||'未设置'}</span>${message?`<strong>${message}</strong>`:''}</button>`;
}

function projectTable(items,index,group,now,label) {
  const heads = ['项目编号','项目名称','经办人','状态','阶段进度','计划完成日期'];
  const body = items.slice(index*6,index*6+6).map(p=>`<tr>
    <td><button class="wb-number" data-no-translate data-order="${esc(p.id)}">${esc(p.number)}</button></td>
    <td data-no-translate><b>${esc(p.project || p.device)}</b>${p.project?`<small>${esc(p.device)}</small>`:''}</td>
    <td>${p.owner?`<span data-no-translate>${esc(p.owner)}</span>`:'未指派'}</td>
    <td><span class="wb-state group-${p.group}">${esc(label(p.status))}</span></td>
    <td>${p.step ? `<span class="wb-progress"><span aria-hidden="true">${steps.map((_,i)=>`<i class="${i<p.step?'reached':''}"></i>`).join('')}</span>${p.step}/6</span>`:'—'}</td>
    <td>${planDate(p,now)}</td>
  </tr>`).join('');
  return `<div class="wb-head"><h2>项目列表 <span class="wb-count">${items.length}</span></h2>
    ${group!=null?`<button class="wb-reset" data-reset><span>${groups[group]}</span> · <span>全部项目</span> ×</button>`:''}${pagination(index,Math.ceil(items.length/6),'projects')}</div>
    <div class="wb-overflow" tabindex="0" role="region" aria-label="项目列表"><table><thead><tr>${heads.map(h=>`<th>${h}</th>`).join('')}</tr></thead><tbody>${body}</tbody></table></div>
    ${body?'':'<div class="wb-empty">暂无工单</div>'}
    <small class="wb-note">阶段按受理、报价、执行、交付、结算、完结展示。点击计划日期可调整或清空。</small>`;
}

const roleNames = {gateway:'网关',identity:'身份认证',directory:'通讯录',conversation:'会话',message:'消息',media:'媒体',control:'配置管理',journal:'恢复日志',governance:'治理',sync:'设备同步'};
const serviceStatus = {healthy:'正常',overloaded:'超载',failed:'故障'};
const stageNames = {http:'HTTP',timeout:'超时',database:'数据库',pool:'连接池',jetstream:'JetStream',latency:'延迟'};
const monitorState = {unconfigured:'未配置监控',configuration:'监控配置异常',denied:'监控授权失败',unavailable:'监控不可用',stale:'监测已过期',demo:'离线演示',loading:'正在检测'};

export function monitorView(data,now) {
  const age = now-Date.parse(data.checkedAt);
  const header = '<h2>JobsIM <span>服务监控</span></h2>';
  if (!Object.hasOwn(serviceStatus,data.status) || !Array.isArray(data.services) || !Number.isFinite(age) || age>15000 || age < -5000) {
    const message = Object.hasOwn(monitorState,data.status) ? monitorState[data.status] : '监测已过期';
    return `<div class="wb-head">${header}<strong class="wb-signal ${['demo','loading','unconfigured'].includes(data.status)?'':'failed'}">${message}</strong></div>`;
  }
  const cards = data.services.map(row=>`<div class="wb-service ${esc(row.status)}"><b>${esc(roleNames[row.role])}</b><strong>${esc(serviceStatus[row.status])}</strong><small>${row.stage==='ok'?'':'<span>'+esc(stageNames[row.stage])+'</span> · '}${esc(row.latencyMs)} ms</small></div>`).join('');
  return `<div class="wb-head">${header}<strong class="wb-signal ${esc(data.status)}">${esc(serviceStatus[data.status])}</strong><small>${dateText(Date.parse(data.checkedAt))}:${data.checkedAt.slice(17,19)}</small></div><div class="wb-services">${cards}</div>`;
}

export function mountWorkbench(root,store,spec,label,bind,handleError,onPlan) {
  const data = store.snapshot;
  const shortcuts = [['orders','工单'],['inventory','库存借还'],['purchases','采购'],['accounts','账号管理'],['audit','审计记录']];
  const buttons = shortcuts.map(([key,text])=>`<button data-action="${['accounts','audit'].includes(key)?key:'nav:'+key}"><span class="wb-symbol">${icon(key)}</span>${text}</button>`).join('');
  const rows = projectRows(store.demo ? localRows(data.orders) : data.projects || []);
  const tasks = rows.flatMap(p=>p.tasks.map(t=>({...t,id:p.id,number:p.number,project:p.project,status:p.status,title:t.title || label(p.status),owner:t.owner || p.owner,time:Date.parse(t.dueAt || t.visitAt)})))
    .sort((a,b)=>(a.time||Infinity)-(b.time||Infinity));
  root.innerHTML = `<div class="wb-grid" data-ui-l10n>
    <div class="wb-card wb-summary"><div class="wb-head"><h2>业务概况</h2><a class="wb-summary-status" href="#wb-monitor" role="status"></a></div>
      <div class="wb-metrics">${spec.metrics.map(m=>`<div><small>${m.label}</small><div class="metric-number">${m.money?money(data.metrics?.[m.key]):data.metrics?.[m.key]||0}</div></div>`).join('')}</div></div>
    <div class="wb-card wb-shortcuts"><h2>快捷入口</h2><div>${buttons}</div></div>
    <section class="wb-card wb-chart"><div class="wb-head"><h2>工单分布</h2><div class="wb-periods">${periods.map(([key,title])=>`<button data-period="${key}">${title}</button>`).join('')}</div></div>
      <div class="wb-ring"></div><small class="wb-note">按创建日期统计当前状态</small></section>
    <section class="wb-card wb-tasks"></section>
    <section class="wb-card wb-table"></section>
    <section class="wb-card wb-monitor" id="wb-monitor" tabindex="-1"></section>
  </div>`;
  const $ = key=>root.querySelector(key);
  const chart = $('.wb-chart'), table = $('.wb-table'), todo = $('.wb-tasks'), monitor = $('.wb-monitor');
  let period='month', group=null, projectPage=0, taskPage=0;
  function update() {
    const now = Date.now();
    const {items,counts} = distribution(rows,period,now);
    const selected = group==null ? rows : items.filter(o=>o.group===group);
    projectPage = Math.min(projectPage,Math.max(0,Math.ceil(selected.length/6)-1));
    chart.querySelectorAll('[data-period]').forEach(el=>el.setAttribute('aria-pressed',String(el.dataset.period===period)));
    $('.wb-ring').innerHTML = ring(counts,group);
    todo.innerHTML = taskList(tasks,taskPage,now);
    table.innerHTML = projectTable(selected,projectPage,group,now,label);
    if (!store.demo && !Array.isArray(data.projects)) {
      for (const panel of [$('.wb-ring'),todo,table]) panel.innerHTML='<div class="wb-empty">项目数据未加载</div>';
    }
    bind(todo);
    bind(table);
    localizeWorkbench(root);
  }
  $('.wb-grid').onclick = event=>{
    const plan = event.target.closest('[data-plan]');
    if (plan) return onPlan(rows.find(p=>p.id===plan.dataset.plan));
    const node = event.target.closest('[data-period],[data-part],[data-reset],[data-projects],[data-todos]');
    if (!node) return;
    let {period:choice,part,projects,todos} = node.dataset;
    if (choice) { period=choice; group=null; projectPage=0; }
    else if (projects) projectPage+=Number(projects);
    else if (todos) taskPage+=Number(todos);
    else { group=part==null || group===Number(part) ? null : Number(part); projectPage=0; }
    update();
    if (part!=null) chart.querySelector('button[data-part="'+part+'"]')?.focus({preventScroll:true});
  };
  let disposed = false, busy = false, lastCheck = 0;
  function show(data) {
    monitor.innerHTML=monitorView(data,Date.now());
    const signal=monitor.querySelector('.wb-signal');
    const link=$('.wb-summary-status');
    if (link.dataset.state!==signal.textContent) {
      link.dataset.state=signal.textContent;
      link.replaceChildren('JobsIM ', signal.cloneNode(true));
      link.insertAdjacentHTML('beforeend',icon('next'));
      localizeWorkbench(link);
    }
    localizeWorkbench(monitor);
  }
  async function probe() {
    if (busy || document.hidden || disposed || store.demo) return;
    busy=true;
    const epoch = store.epoch;
    try {
      const result = await store.request('/admin/jobsim');
      if (!disposed && epoch===store.epoch && !document.hidden) {
        lastCheck=Date.parse(result.checkedAt)||0;
        show(result);
      }
    } catch(error) {
      if (!disposed && !store.actor) handleError(error);
      else if (!disposed && epoch===store.epoch) show({status:'unavailable'});
    } finally {
      busy=false;
    }
  }
  function resume() {
    if (document.hidden || disposed) return;
    update();
    if (!store.demo) {show({status:'loading'});probe();}
  }
  update();
  show({status:store.demo?'demo':'loading'});
  probe();
  const timer=setInterval(()=>{
    if (document.hidden) return;
    if (lastCheck && Date.now()-lastCheck>15000) show({status:'stale'});
    probe();
  },5000);
  const dates=setInterval(()=>{if (!document.hidden) update();},60000);
  document.addEventListener('visibilitychange',resume);
  return ()=>{
    disposed=true;
    clearInterval(timer);
    clearInterval(dates);
    document.removeEventListener('visibilitychange',resume);
  };
}
