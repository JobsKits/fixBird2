// Created by Jobs.
const escape = value => String(value ?? '').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const services = ['identity','orders','inventory','purchases'];
const dateLabel = time => new Date(time).toLocaleString(document.documentElement.lang);
const localDate = date => new Date(date.getTime()-date.getTimezoneOffset()*60000).toISOString().slice(0,19);
const management = {
  'zh-CN':'客服账号与授权|新建客服账号|登录名|密码（至少 12 字符）|修改时留空可保留原密码|视图标识|视图名称|添加视图|移除|保存授权|移除全部视图并保存将撤销查询权限。保存后该账号须重新登录。|已保存',
  'zh-TW':'客服帳號與授權|新增客服帳號|登入名稱|密碼（至少 12 字元）|修改時留空可保留原密碼|檢視識別碼|檢視名稱|新增檢視|移除|儲存授權|移除所有檢視並儲存將撤銷查詢權限。儲存後該帳號須重新登入。|已儲存',
  en:'Support accounts and access|New support account|Username|Password (12+ characters)|Leave blank to keep the existing password|View ID|View name|Add view|Remove|Save access|Saving with no views revokes access. The account must sign in again after changes.|Saved',
  ja:'サポートアカウントと権限|新規アカウント|ログイン名|パスワード（12文字以上）|変更しない場合は空欄|ビュー ID|ビュー名|ビュー追加|削除|保存|ビューなしで保存すると権限を取り消します。保存後は再ログインが必要です。|保存しました',
  fr:'Comptes et accès du support|Nouveau compte|Identifiant|Mot de passe (12 caractères minimum)|Laisser vide pour conserver le mot de passe|ID de vue|Nom de la vue|Ajouter une vue|Retirer|Enregistrer|Sans vue, l’accès est révoqué. Reconnexion obligatoire après modification.|Enregistré',
  es:'Cuentas y acceso de soporte|Nueva cuenta|Usuario|Contraseña (12 caracteres mínimo)|En blanco para conservar la contraseña|ID de vista|Nombre de vista|Añadir vista|Quitar|Guardar|Sin vistas se revoca el acceso. Tras guardar se debe volver a iniciar sesión.|Guardado',
  de:'Supportkonten und Zugriff|Neues Konto|Anmeldename|Passwort (mind. 12 Zeichen)|Leer lassen, um das Passwort zu behalten|Ansicht-ID|Name der Ansicht|Ansicht hinzufügen|Entfernen|Speichern|Ohne Ansichten wird der Zugriff entzogen. Nach Änderungen erneut anmelden.|Gespeichert',
  ru:'Доступ службы поддержки|Новая учётная запись|Логин|Пароль (от 12 символов)|Оставьте пустым, чтобы сохранить пароль|ID представления|Название представления|Добавить|Удалить|Сохранить|Без представлений доступ будет отозван. После изменений требуется повторный вход.|Сохранено',
  ko:'지원 계정 및 권한|새 계정|로그인 이름|비밀번호 (12자 이상)|비워 두면 기존 암호 유지|보기 ID|보기 이름|보기 추가|제거|저장|보기를 모두 삭제하고 저장하면 권한이 취소됩니다. 저장 후 다시 로그인해야 합니다.|저장됨',
  bo:'ཞབས་ཞུའི་རྩིས་ཐོ་དང་དབང་ཆ།|རྩིས་ཐོ་གསར་པ།|མིང་།|གསང་ཚིག (ཡིག་འབྲུ་ 12 ཡན།)|གསང་ཚིག་རྙིང་པ་འཇོག་ན་སྟོང་པར་ཞོག|མཐོང་རིས་ ID|མཐོང་རིས་མིང་།|མཐོང་རིས་སྣོན།|སུབ།|ཉར།|མཐོང་རིས་མེད་ན་དབང་ཆ་ཕྱིར་བསྡུ། བསྐྱར་འཛུལ་དགོས།|ཉར་ཟིན།'
};

function accessEditor(host, readers, save) {
  const [title,create,username,password,keep,viewID,viewName,add,remove,submit,hint]=
    (management[document.documentElement.lang]||management.en).split('|');
  host.innerHTML=`<summary>${title}</summary>
    <form id="sl-grants" autocomplete="off">
      <label>${title}<select name="reader"><option value="">${create}</option>${readers.map((r,i)=>`<option value="${i}">${escape(r.actor.username)}</option>`).join('')}</select></label>
      <div class="sl-pair">
        <label>${username}<input name="username" minlength="3" maxlength="32" required></label>
        <label>${password}<input name="password" type="password" autocomplete="new-password" minlength="12"></label>
      </div>
      <div class="sl-views"></div>
      <small>${hint}</small>
      <div class="sl-actions"><button type="button" class="sl-add">＋ ${add}</button><button class="primary">${submit}</button></div>
      <span role="status"></span>
    </form>`;
  const form=host.querySelector('form'), fields=form.elements, views=form.querySelector('.sl-views');
  const reader=()=>readers[fields.reader.value];
  function insert(view={}) {
    const row=document.createElement('fieldset');
    row.innerHTML=`<div class="sl-pair">
      <label>${viewID}<input name="id" value="${escape(view.id)}" pattern="[a-z][a-z0-9_\\-]{0,31}" placeholder="repair" required></label>
      <label>${viewName}<input name="viewName" maxlength="48" value="${escape(view.name)}" required></label></div>
      <div class="sl-actions">${services.map(v=>`<label><input type="checkbox" value="${v}" ${view.services?.includes(v)?'checked':''}>${v}</label>`).join('')}
      <button type="button">${remove}</button></div>`;
    row.querySelector('button').onclick=()=>row.remove();
    views.append(row);
  }
  fields.reader.onchange=()=>{
    const item=reader();
    fields.username.value=item?.actor.username||'';
    fields.username.readOnly=!!item;
    fields.password.value='';
    fields.password.required=!item;
    fields.password.placeholder=item?keep:'';
    views.replaceChildren();
    if(item) item.views?.forEach(insert); else insert();
    form.querySelector('[role=status]').textContent='';
  };
  fields.reader.onchange();
  form.querySelector('.sl-add').onclick=()=>{if(views.children.length<16)insert();};
  form.onsubmit=async event=>{
    event.preventDefault();
    const body={
      username:fields.username.value.trim(), password:fields.password.value,
      authVersion:reader()?.actor.authVersion||0,
      views:[...views.children].map(row=>({
        id:row.querySelector('[name=id]').value.trim(),name:row.querySelector('[name=viewName]').value.trim(),
        services:[...row.querySelectorAll(':checked')].map(input=>input.value)
      }))
    };
    const submit=form.querySelector('.primary');
    submit.disabled=true;
    try {await save(body);}
    catch(error){form.querySelector('[role=status]').textContent=error.message;}
    finally{submit.disabled=false;}
  };
}

export function mountSupportLogs(container,store,spec,handleError) {
  const epoch=store.epoch, admin=store.actor.role==='admin';
  const root=document.createElement('div');
  root.className='sl-root';
  root.dataset.noTranslate='';
  container.replaceChildren(root);
  const find=selector=>root.querySelector(selector);
  const active=()=>root.isConnected && store.epoch===epoch;
  const labels=()=>spec.labels[document.documentElement.lang]||spec.labels.en;
  let views=[],readers=[],result,version=0,ready=false,runQuery;
  function failure(error) {
    if(!root.isConnected) return;
    if(!store.actor) {handleError(error);return;}
    if(!active()) return;
    const t=labels();
    root.innerHTML=`<section class="panel"><p role="alert">${error.status===403?t.denied:t.failed}</p><button>${t.retry}</button></section>`;
    find('button').onclick=()=>load();
  }
  async function load(saved=false) {
    purge();
    const v=++version;
    ready=false;
    result=null;
    root.textContent=labels().loading;
    try {
      const access=await store.request('/support/logs/access');
      if(!access.allowed)throw {status:403};
      const accounts=admin?await store.request('/admin/support/readers'):[];
      if(!active()||v!==version)return;
      views=access.views;
      readers=accounts;
      ready=true;
      render(saved);
    } catch(error){if(v===version)failure(error);}
  }
  function render(saved=false) {
    const t=labels();
    root.innerHTML=`<section class="panel sl-console">
      <div class="sl-title"><h2>${t.searchTitle}</h2>${admin?'':'<span class=badge>'+t.readOnly+'</span>'}</div>
      ${saved?`<p role="status">${(management[document.documentElement.lang]||management.en).split('|').at(-1)}</p>`:''}
      ${views.length?`<form id="sl-search" autocomplete="off">
        <div class="sl-pair">
          <label>${t.view}<select name="viewId">${views.map(v=>`<option value="${escape(v.id)}">${escape(v.name)}</option>`).join('')}</select></label>
          <label>${t.range}<select name="minutes">${[5,15,30,60,360,1440,0].map(n=>`<option value="${n}" ${n===15?'selected':''}>${n?t['last'+n]:t.custom}</option>`).join('')}<option value='today'>${t.today}</option></select></label>
        </div>
        <div class="sl-pair sl-time" hidden><label>${t.from}<input name="from" type="datetime-local" step="1"></label><label>${t.to}<input name="to" type="datetime-local" step="1"></label></div>
        <div class="sl-chips" role="group" aria-label="${t.scene}"></div>
        <div class="sl-searchbar">
          <label>${t.find}<input name="query" maxlength="512" type="search" spellcheck="false" placeholder="${t.lookup}"></label>
          <button class="primary">${t.run}</button><button type="button" class="sl-reset">${t.reset}</button>
        </div>
        <details class="sl-help"><summary>${t.moreFilters}</summary>
          <div class="sl-extras">
            <label>${t.service}<select name="service"></select></label>
            <label>${t.level}<select name="level"><option value="">${t.all}</option><option value="warn">4xx · ${t.warn}</option><option value="error">5xx · ${t.error}</option></select></label>
            <label>${t.status}<input name="status" type="number" min="400" max="599" placeholder="404"></label>
            <label>${t.client}<select name="client"><option value="">${t.all}</option><option>Web</option><option>Flutter</option></select></label>
            <label>${t.version}<input name="version" maxlength="19" placeholder="3.8"></label>
            ${admin?`<label>${t.userSearch}<input name="user" maxlength="64" placeholder="${t.ident}"></label>`:''}
          </div>
        </details>
        <div class="sl-actions">
          <div class="sl-chips-tools"><button class="sl-star" type="button"></button>
            <button type="button" class="sl-bookmarks">${t.saved} · ${t.history}</button></div>
          <label>${t.interval}<select class="sl-interval"><option value="0">${t.pause}</option><option value="30">30 s</option><option value="60">60 s</option></select></label>
        </div>
        <section class="sl-memory" hidden></section>
        <div class="sl-actions"><small class="sl-scope"></small><button type="button" class="sl-ops">${t.ops}</button></div>
      </form>`:`<p role="status">${t.unconfigured}</p>`}
    </section>
    ${views.length?`<section class="panel sl-panel"></section><section class="panel sl-output" aria-live="polite"></section>`:''}
    ${admin?'<details class="panel sl-admin"></details>':''}`;
    if(admin) accessEditor(find('.sl-admin'),readers,async body=>{
      try {
        await store.request('/admin/support/readers',body,crypto.randomUUID());
        if(active()) await load(true);
      } catch(error) {
        if(!store.actor)failure(error);
        throw error;
      }
    });
    if(views.length) bindSearch();
  }

  const history=[], saved=[];
  let timer, applyFilter, scene='';
  function stop(){
    clearTimeout(timer);
    const select=find('.sl-interval');
    if(select)select.value='0';
  }
  function purge(){
    stop();
    scene='';
    history.length=saved.length=0;
  }
  function bindSearch() {
    const form=find('#sl-search'),fields=form.elements,output=find('.sl-output');
    const selected=()=>views.find(view=>view.id===fields.viewId.value);
    const t=labels(), memory=find('.sl-memory'), interval=find('.sl-interval');
    const snapshot=()=>{
      const draft=Object.fromEntries(new FormData(form));
      if(draft.minutes!=='0'){delete draft.from;delete draft.to;}
      return {...draft,scene};
    };
    const match=(list,draft)=>list.findIndex(item=>JSON.stringify(item)===JSON.stringify(draft));
    function remember(list,draft){
      const i=match(list,draft);
      if(i>=0)list.splice(i,1);
      list.unshift(draft);
      list.splice(8);
    }
    function bookmarks(){
      find('.sl-star').textContent=match(saved,snapshot())<0?'☆ '+t.star:'★ '+t.unstar;
      if(memory.hidden)return;
      memory.innerHTML=`<small>${t.session}</small>`;
      for(const [title,list] of [[t.saved,saved],[t.history,history]]){
        const heading=document.createElement('h3');
        heading.textContent=title;
        memory.append(heading);
        if(!list.length)memory.append(t.none);
        list.forEach((draft,i)=>{
          const row=document.createElement('div');
          row.className='sl-actions';
          const restore=document.createElement('button'),remove=document.createElement('button');
          restore.type=remove.type='button';
          restore.textContent=[views.find(v=>v.id===draft.viewId)?.name,
            draft.minutes==='0'?draft.from+' – '+draft.to:t['last'+draft.minutes],
            t[draft.scene],t[draft.service],t[draft.level],draft.status,draft.query,draft.user,draft.client,draft.version].filter(Boolean).join(' · ');
          restore.onclick=()=>{memory.hidden=true;applyFilter(draft);};
          remove.textContent=t.remove;
          remove.onclick=()=>{list.splice(i,1);bookmarks();};
          row.append(restore,remove);
          memory.append(row);
        });
      }
    }
    find('.sl-bookmarks').onclick=()=>{memory.hidden=!memory.hidden;bookmarks();};
    find('.sl-star').onclick=()=>{
      const draft=snapshot(),i=match(saved,draft);
      if(i>=0)saved.splice(i,1);else remember(saved,draft);
      bookmarks();
    };
    function servicesForView(){
      fields.service.innerHTML=`<option value="">${t.all}</option>`+
        selected().services.map(s=>`<option value="${escape(s)}">${escape(t[s])} · ${escape(s)}</option>`).join('');
      find('.sl-scope').textContent=t.available+' · '+selected().services.map(s=>t[s]).join(' / ');
    }
    const chips=()=>{
      const available=selected().services;
      const keys=['',...available.map(s=>s==='identity'?'login':s),'account','rate','server','report'];
      find('.sl-chips').innerHTML=keys.map(key=>{
        const checked=key?services.includes(key)?fields.service.value===key:scene===key:!scene&&!fields.service.value;
        return `<button type="button" aria-pressed="${checked}" data-scene="${escape(key)}">${escape(t[key||'all'])}</button>`;
      }).join('');
    };
    let preset=15;
    function clear(){
      stop();
      version++;
      result=null;
      form.querySelector('.primary').disabled=false;
      const custom=fields.minutes.value==='0';
      find('.sl-time').hidden=!custom;
      if(!custom&&fields.minutes.value!=='today')preset=Number(fields.minutes.value);
      fields.from.required=fields.to.required=custom;
      interval.disabled=custom;
      output.textContent=t.idle;
      find('.sl-panel').replaceChildren();
      chips();
      bookmarks();
    }
    applyFilter=(values,runNow=true)=>{
      form.reset();
      fields.viewId.value=values.viewId;
      servicesForView();
      scene=values.scene||'';
      for(const [key,value] of Object.entries(values))if(fields[key])fields[key].value=value;
      find('.sl-help').open=['level','client','version','status','user'].some(k=>!!values[k]);
      clear();
      if(runNow)form.requestSubmit();
    };
    find('.sl-chips').onclick=event=>{
      const key=event.target.closest('[data-scene]')?.dataset.scene;
      if(key==null)return;
      applyFilter({...timeRange(),service:services.includes(key)?key:'',scene:services.includes(key)?'':key});
    };
    function timeRange(){
      const {viewId,minutes,from,to}=snapshot();
      return {viewId,minutes,from,to};
    }
    fields.minutes.onchange=()=>{
      if(fields.minutes.value==='today'){
        const now=new Date();
        fields.minutes.value='0';
        fields.from.value=localDate(new Date(now.getFullYear(),now.getMonth(),now.getDate()));
        fields.to.value=localDate(now);
      }else if(fields.minutes.value==='0'){
        fields.from.value=localDate(new Date(Date.now()-Math.min(1439,preset)*60000));
        fields.to.value=localDate(new Date());
      }
      clear();
    };
    form.oninput=event=>{
      if(event.target===interval)return;
      if(event.target===fields.viewId){scene='';servicesForView();}
      if(event.target===fields.service)scene='';
      clear();
    };
    interval.onchange=()=>{
      clearTimeout(timer);
      if(+interval.value)form.requestSubmit();
    };
    find('.sl-reset').onclick=()=>{applyFilter({viewId:selected().id,minutes:15},false);fields.query.focus();};
    find('.sl-ops').onclick=()=>ops('list');
    form.onsubmit=event=>{event.preventDefault();run();};
    async function run(more=false,auto=false){
      clearTimeout(timer);
      const previous=more?result:null;
      if(more)stop();
      const v=++version, draft=snapshot();
      result=null;
      output.textContent=t.loading;
      form.querySelector('.primary').disabled=true;
      const body={...draft,minutes:Number(draft.minutes),status:Number(draft.status),before:previous?.nextBefore||0};
      try {
        if(previous){body.from=previous.from;body.to=previous.to;}
        else if(!body.minutes){
          const from=new Date(fields.from.value),to=new Date(fields.to.value);
          if(!(from<to)||from<Date.now()-86400000||to>Date.now())throw {status:400};
          body.from=from.toISOString();
          body.to=new Date(Math.min(Date.now(),to.getTime()+999)).toISOString();
        }
        body.query=body.query.trim();
        const key=[...selected().services,'login','account','rate','server','report'].find(k=>t[k]===body.query);
        if(key){
          if(services.includes(key))body.service=key;
          else body.scene=key;
          body.query='';
        }
        const page=await store.request('/support/logs/query',body);
        if(!active()||v!==version)return;
        if(!Array.isArray(page.items)||page.items.some(e=>!selected().services.includes(e.service))||
          page.buckets?.length!==12||!page.buckets.every(Number.isSafeInteger))throw Error();
        if(previous)page.items=[...previous.items,...page.items];
        result=page;
        if(!more&&!auto)remember(history,draft);
        bookmarks();
        display(output,page,run);
        if(+interval.value)timer=setTimeout(()=>{if(active()&&!document.hidden&&v===version)run(false,true);},1000*Number(interval.value));
      }catch(error){
        if(!store.actor){failure(error);return;}
        if(!active()||v!==version)return;
        stop();
        result=null;
        output.textContent=({400:t.invalid,403:t.denied,429:t.busy})[error.status]||t.failed;
      }finally{if(v===version)form.querySelector('.primary').disabled=false;}
    }
    servicesForView();
    clear();
    runQuery=run;
  }

  function advice(item){
    const status=item.status;
    return status>=500?['serverHint','replyServer']:status===429?['rateHint','replyRate']:
      status===403?['authHint','replyForbidden']:status===401?['authHint','replyAuth']:
      [status===404?'http404':'clientHint','replyClient'];
  }

  function drill(extra){
    const {viewId,minutes,from,to}=Object.fromEntries(new FormData(find('#sl-search')));
    applyFilter({viewId,minutes,from,to,...extra});
  }

  async function ops(action, params={}, item, destination) {
    stop();
    const t=labels(),panel=destination||find('.sl-panel'),v=version;
    const viewId=find('[name=viewId]').value;
    panel.textContent=t.loading;
    try {
      const data=await store.request('/support/logs/ops',{viewId,action,language:document.documentElement.lang,...params});
      if(!active()||v!==version||!panel.isConnected)return;
      if(action==='analyze'){
        panel.textContent=(data.source==='ai'?t.analysis+' · '+data.text:t.fallback+' · '+t[advice(item)[0]])+' '+t.note;
        return;
      }
      const list=(entries,kind)=>entries.map((row,index)=>{
        const done=kind==='ack'?row.ack:row.resolved;
        return `<div class="sl-actions"><span>${escape(t[row.service])} · ${escape(dateLabel(row.at))} · ${kind==='ack'?'5xx × '+Number(row.count):escape(row.code)+' · '+Number(row.status)}</span>
          ${done?`<small>${t[kind==='ack'?'acked':'resolved']}</small>`:admin?`<button data-${kind}="${index}">${t[kind]}</button>`:''}</div>`;
      }).join('')||`<small>${t.none}</small>`;
      panel.innerHTML=`<div class="sl-title"><h3>${t.ops}</h3><button class="sl-close" aria-label="${t.remove}">×</button></div>
        ${action!=='list'?`<p role="status">${t.updated}</p>`:''}
        <h4>${t.tickets}</h4>${list(data.tickets,'resolve')}
        <h4>${t.alerts}</h4>${list(data.alerts,'ack')}
        <h4>${t.health}</h4><small>${t.threshold}</small>
        ${data.monitor.map(m=>`<form class="sl-actions sl-rule">
          <button type="button" data-health="${escape(m.service)}">${escape(t[m.service])} · ${Number(m.count)}${m.limited?' · '+t.partial:''}</button>
          <input aria-label="${escape(t[m.service])} · ${t.threshold}" type="number" min="0" max="4096" name="limit" required value="${Number(m.threshold)}" ${admin?'':'readonly'}>
          ${admin?`<button>${t.save}</button>`:''}</form>`).join('')}`;
      panel.querySelector('.sl-close').onclick=()=>panel.replaceChildren();
      panel.querySelectorAll('[data-resolve]').forEach(el=>el.onclick=()=>ops('resolve',{id:data.tickets[el.dataset.resolve].id}));
      panel.querySelectorAll('[data-ack]').forEach(el=>el.onclick=()=>ops('ack',{id:data.alerts[el.dataset.ack].id}));
      panel.querySelectorAll('.sl-rule').forEach((form,i)=>{
        const service=data.monitor[i].service;
        form.onsubmit=event=>{event.preventDefault();if(admin)ops('configure',{service,threshold:Number(form.elements.limit.value)});};
        form.querySelector('button').onclick=()=>drill({service,minutes:5,scene:'server'});
      });
      panel.scrollIntoView({block:'nearest'});
    } catch(error){
      if(!store.actor){failure(error);return;}
      if(active()&&v===version){
        if(error.status===403){purge();load();return;}
        panel.textContent=({429:t.busy,404:t.missing})[error.status]||t.failed;
      }
    }
  }
  function display(output,page,run) {
    const t=labels(),max=Math.max(1,...page.buckets);
    const start=Date.parse(page.from),end=Date.parse(page.to);
    const edge=i=>dateLabel(start+i*(end-start)/12);
    const stats=[[t.total,page.total],['HTTP 5xx',page.errors],[t.users,page.users],[t.services,page.rank.length],[t.comparison,page.previous??'—']];
    const chips=(rows,field)=>rows.map((g,i)=>`<button data-${field}="${i}">${escape(t[g.service])} ${escape(g.code)} · ${Number(g.count)}${g.limited?' · '+t.partial:''}</button>`).join('');
    output.innerHTML=`<div class="sl-title"><h2>${t.results}</h2><button class="sl-refresh">${t.refresh}</button></div>
      <div class="sl-stats">${stats.map(([title,n])=>`<div><small>${title}</small><strong>${n==='—'?n:Number(n)}</strong></div>`).join('')}</div>
      <div class="sl-chart">${page.buckets.map((n,i)=>`<div title="${edge(i)} – ${edge(i+1)} · ${n}"><small>${n}</small><i style="height:${Math.round(62*n/max)}px"></i></div>`).join('')}</div>
      <div class="sl-actions"><small>${edge(0)}</small><small>${edge(12)}</small></div>
      <div class="sl-actions"><button data-move="-1" ${start-(end-start)<Date.now()-86400000?'disabled':''}>‹ ${t.previous}</button>
      <button data-move="1" ${end>=Date.now()-1000?'disabled':''}>${t.next} ›</button></div>
      <p class="sl-limit">${page.limited?t.limited+' ':''}${t.oldest} · ${dateLabel(page.oldestAt)}</p>
      <details><summary>${t.monitor} · ${t.health}</summary><div class="sl-chips">${chips(page.monitor,'monitor')}</div></details>
      ${page.rank.length?`<h3>${t.rank}</h3><div class="sl-chips">${chips(page.rank,'rank')}</div>
        <details><summary>${t.groups} · ${page.groups.length}</summary><div class="sl-chips">${chips(page.groups,'group')}</div></details>`:''}
      ${page.items.length?`<div class="sl-row sl-columns"><span>${t.at}</span><span>${t.service}</span><span>${t.level}</span><span>${t.status}</span><span>${t.code}</span><span>${t.duration}</span></div>`:`<p>${t.empty}</p>`}
      ${page.items.map((item,i)=>{
        const [hint,reply]=advice(item),error=item.level==='error';
        return `<details class="sl-item" data-item="${i}"><summary class="sl-row">
          <time>${dateLabel(item.at)}</time><code>${escape(item.service)}</code>
          <span class="${error?'sl-error':'sl-warn'}">${error?t.error:t.warn}</span><strong>HTTP ${Number(item.status)}</strong>
          <code>${escape(item.code)}</code><span>${Number(item.durationMs)} ms</span>
        </summary><div><b>${t.traceId}</b> <code>${escape(item.traceId)}</code>
          <p><b>${t.advice}</b> · ${t[hint]}</p><p><b>${t.reply}</b> · ${t[reply]}</p>
          <b>${t.timeline}</b><ol>
            <li>${t.received} · ${escape(item.receivedAt)}</li>
            ${item.authorizedAt?`<li>${t.authorize} · ${escape(item.authorizedAt)}</li>`:''}
            <li>${t.responded} · ${escape(item.at)} · HTTP ${Number(item.status)}</li>
            ${item.client?`<li>${t.report} · ${escape(item.client.platform)} ${escape(item.client.version)} · ${Number(item.client.elapsedMs)} ms</li>`:''}
          </ol>
          <div class="sl-chips">${['service','status','code','copyTrace','copyReply','analysis',...(admin?['create']:[]),...(admin&&item.userId?['nearby']:[])].map(k=>`<button data-action-log="${k}">${t[k]}${k==='nearby'?' · '+escape(item.userId):''}</button>`).join('')}</div>
          <p role="status"></p>
        </div></details>`;
      }).join('')}
      ${page.nextBefore?`<button class="sl-more">${t.more}</button>`:''}`;
    find('.sl-refresh').onclick=()=>run();
    if(page.nextBefore)find('.sl-more').onclick=()=>run(true);
    output.onclick=async event=>{
      const button=event.target.closest('button');
      if(!button)return;
      const {rank,group,monitor,move,actionLog}=button.dataset;
      if(rank!=null)return drill({service:page.rank[rank].service});
      if(monitor!=null)return drill({service:page.monitor[monitor].service,scene:'server',minutes:5});
      if(group!=null){
        const {service,status,code}=page.groups[group];
        return drill({service,status,query:code});
      }
      if(move){
        const next=Math.min(Date.now(),end+Number(move)*(end-start));
        return applyFilter({...Object.fromEntries(new FormData(find('#sl-search'))),scene,minutes:0,
          from:localDate(new Date(next-(end-start))),to:localDate(new Date(next-1))});
      }
      if(!actionLog)return;
      const details=button.closest('.sl-item'),item=page.items[details.dataset.item],message=details.querySelector('[role=status]');
      if(actionLog==='analysis')return ops('analyze',{traceId:item.traceId},item,message);
      if(actionLog==='create')return ops('create',{traceId:item.traceId});
      if(actionLog==='nearby'){
        const at=Date.parse(item.at);
        return drill({minutes:0,user:item.userId,from:localDate(new Date(Math.max(Date.now()-86399000,at-300000))),to:localDate(new Date(Math.min(Date.now(),at+300000)))});
      }
      if(actionLog==='copyTrace'||actionLog==='copyReply'){
        try{await navigator.clipboard.writeText(actionLog==='copyTrace'?item.traceId:t[advice(item)[1]]);message.textContent=t.copied;}
        catch{message.textContent=t.copyFail;}
        return;
      }
      drill({[actionLog==='code'?'query':actionLog]:item[actionLog]});
    };
  }
  function localize() {
    if(!active()||!ready)return;
    const form=find('#sl-search'),draft=form?new FormData(form):null,previous=result;
    version++;
    render();
    if(!draft)return;
    applyFilter({...Object.fromEntries(draft),scene},false);
    if(previous){
      result=previous;
      display(find('.sl-output'),previous,runQuery);
    }
  }
  // Clear sensitive results before a page can be restored from the browser cache.
  let suspended=false;
  function suspend() {
    if(suspended||!root.isConnected)return;
    suspended=true;
    purge();
    version++;
    ready=false;
    result=null;
    views=[];
    readers=[];
    runQuery=null;
    root.replaceChildren();
  }
  function resume() {
    if(!suspended||!root.isConnected)return;
    suspended=false;
    if(!store.actor) handleError(new Error(labels().denied));
    else if(active()) load();
  }
  function visibility() {
    if(document.hidden) {
      if(!admin || !find('.sl-admin')?.open || result || history.length || saved.length || find('.sl-panel')?.hasChildNodes() || find('#sl-search .primary')?.disabled) suspend();
    } else resume();
  }
  document.addEventListener('repair-locale-change',localize);
  document.addEventListener('visibilitychange',visibility);
  window.addEventListener('pagehide',suspend);
  window.addEventListener('pageshow',resume);
  load();
  return ()=>{
    version++;
    result=null;
    purge();
    root.remove();
    document.removeEventListener('repair-locale-change',localize);
    document.removeEventListener('visibilitychange',visibility);
    window.removeEventListener('pagehide',suspend);
    window.removeEventListener('pageshow',resume);
  };
}
