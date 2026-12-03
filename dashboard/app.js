'use strict';
const byId=id=>document.getElementById(id);
let secret='', session=0, busy=false;
const labels={AI:'ChatGPT и ИИ',YouTube:'YouTube',AUTO:'Премиум интернет',TORRENT:'Торренты'};
function el(tag, value, cls) {
  const x=document.createElement(tag); if(value!==undefined) x.textContent=String(value); if(cls) x.className=cls; return x;
}
function message(s){byId('message').textContent=s;}
async function api(path,method='GET',body){
  const res=await fetch(path,{method,headers:{Authorization:'Bearer '+secret,...(body?{'Content-Type':'application/json'}:{})},body:body?JSON.stringify(body):undefined,cache:'no-store',credentials:'omit',redirect:'error',signal:AbortSignal.timeout(25000)});
  if(!res.ok) throw new Error('API: HTTP '+res.status);
  return res.status===204?null:res.json();
}
function action(text,fn){
  const b=el('button',text,'secondary'); b.type='button';
  b.addEventListener('click',async()=>{if(busy||!secret)return;const s=session;busy=true;b.disabled=true;
    try{await fn(s);}catch(e){if(s===session)message('Ошибка: '+e.message);}
    finally{if(s===session){busy=false;b.disabled=false;}}});return b;
}
function groupTile(name,g){
  const card=el('article',undefined,'tile');card.append(el('h3',labels[name]||name),el('p','Группа: '+name+' · '+g.type),el('p','Текущий сервер: '+(g.now||'—')));
  const fixed=el('p',g.fixed?'Ручная фиксация: '+g.fixed:'Автоматический выбор не закреплён');if(['Fallback','URLTest','LoadBalance'].includes(g.type))card.append(fixed);
  const controls=el('div',undefined,'actions'),result=el('p','Тест ещё не запускался');
  const nodes=el('ul',undefined,'nodes');
  const automatic=['Fallback','URLTest','LoadBalance'].includes(g.type);
  if(automatic){
    controls.append(action('Снять фиксацию',async s=>{await api('/proxies/'+encodeURIComponent(name),'DELETE');if(s===session){message('Автоматический режим восстановлен: '+name);await refresh(s);}}));
  }
  if(g.type==='Selector'){
    const select=el('select');select.setAttribute('aria-label','Сервер '+name);
    for(const node of g.all||[]){const o=el('option',node);o.value=node;select.append(o);}select.value=g.now||'';
    controls.append(select,action('Выбрать',async s=>{if(!select.value)throw new Error('Нет сервера');await api('/proxies/'+encodeURIComponent(name),'PUT',{name:select.value});if(s===session)await refresh(s);}));
  }
  controls.append(action(automatic?'Проверить и вернуть авто':'Проверить серверы',async s=>{
    const url=g.testUrl||(name==='YouTube'?'https://www.youtube.com/generate_204':'https://www.gstatic.com/generate_204');
    const q=new URLSearchParams({url,timeout:'5000'});if(g.expectedStatus&&g.expectedStatus!=='*')q.set('expected',g.expectedStatus);
    const delays=await api('/group/'+encodeURIComponent(name)+'/delay?'+q);if(s!==session)return;
    nodes.replaceChildren();let ok=0;for(const node of g.all||[]){const ms=Number(delays[node]);if(ms>0)ok++;nodes.append(el('li',node+' — '+(ms>0?ms+' мс':'нет успешного теста')));}
    result.textContent='Ответили: '+ok+' из '+(g.all||[]).length+(ok?'':' · доступных по тесту нет');
    const updated=await api('/proxies/'+encodeURIComponent(name));if(s===session){card.children[2].textContent='Текущий сервер: '+(updated.now||'—');fixed.textContent=updated.fixed?'Ручная фиксация: '+updated.fixed:'Автоматический выбор не закреплён';}
  }));
  card.append(controls,result,nodes);return card;
}
function providerTile(name,p){
  const c=el('article',undefined,'tile');c.append(el('h3',name),el('p','Серверов: '+(p.proxies||[]).length));
  const controls=el('div',undefined,'actions'),base='/providers/proxies/'+encodeURIComponent(name);
  controls.append(action('Проверить',async s=>{await api(base+'/healthcheck');if(s===session)message('Проверка провайдера завершена: '+name);}));
  if(p.vehicleType==='HTTP') controls.append(action('Обновить подписку',async s=>{await api(base,'PUT');if(s===session){message('Провайдер обновлён: '+name);await refresh(s);}}));
  c.append(controls);return c;
}
async function refresh(s=session){
  const [v,ps,providers]=await Promise.all([api('/version'),api('/proxies'),api('/providers/proxies')]);if(s!==session)return;
  byId('version').textContent=v.version||'—';
  const gs=byId('groups');gs.replaceChildren();const all=ps.proxies||{};
  for(const name of Object.keys(all).sort((a,b)=>(a in labels?0:1)-(b in labels?0:1)||a.localeCompare(b)))if(Array.isArray(all[name].all)&&!all[name].hidden)gs.append(groupTile(name,all[name]));
  if(!gs.children.length)gs.append(el('p','Группы не настроены.'));
  const pv=byId('providers');pv.replaceChildren();for(const [name,p] of Object.entries(providers.providers||{}))if(p.vehicleType!=='Compatible')pv.append(providerTile(name,p));
  if(!pv.children.length)pv.append(el('p','Подписки не настроены.'));
  byId('panel').hidden=false;byId('status').textContent='API подключён';byId('status').classList.add('online');
}
function logout(){session++;secret='';busy=false;byId('secret').value='';byId('panel').hidden=true;byId('groups').replaceChildren();byId('providers').replaceChildren();byId('status').textContent='Не подключено';byId('status').classList.remove('online');message('');}
byId('login').addEventListener('submit',async e=>{e.preventDefault();logoutPreserve();secret=byId('secret').value;byId('secret').value='';const s=session;try{await refresh(s);if(s===session)message('Подключение установлено.');}catch(e){if(s===session){logout();message('Не удалось подключиться: '+e.message);}}});
function logoutPreserve(){const v=byId('secret').value;logout();byId('secret').value=v;}
byId('refresh').addEventListener('click',async()=>{if(!secret||busy)return;const s=session;try{await refresh(s);}catch(e){if(s===session)message(e.message);}});
byId('logout').addEventListener('click',logout);
