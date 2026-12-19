'use strict';
(()=>{
let token='',profile=null,busy=false,epoch=0;
const $=id=>document.getElementById(id), auth=$('local-auth');
const orders=new Map(); // Unconfirmed orders belong to the character, not the short-lived token.
const money=n=>Number.isSafeInteger(n)?(n/100).toLocaleString('pt-BR',{minimumFractionDigits:2,maximumFractionDigits:2}):'desconhecido';
const planNames={premium_1d:'Premium 1 dia',premium_7d:'Premium 7 dias',premium_30d:'Premium 30 dias'};
const regionNames={CN:'China',RU:'Rússia',EN:'Internacional',US:'Estados Unidos',PT:'Portugal',BR:'Brasil'};
function pendingOrder(){
  const uid=profile?.userId;
  if(!orders.has(uid))try{orders.set(uid,JSON.parse(sessionStorage.getItem('portal.order.'+uid)));}catch{}
  return orders.get(uid);
}
function setOrder(order){
  const uid=profile.userId,key='portal.order.'+uid;
  orders.set(uid,order);
  try{if(order)sessionStorage.setItem(key,JSON.stringify(order));else sessionStorage.removeItem(key);}catch{}
}
function clearSession(message){token='';epoch++;busy=false;render(null);$('local-message').textContent=message;}
async function api(path,method='GET',data){
  const own=epoch,headers={};if(token)headers.Authorization='Bearer '+token;
  if(data!==undefined)headers['Content-Type']='application/json';
  const response=await fetch('/portal'+path,{method,headers,body:data===undefined?undefined:JSON.stringify(data),cache:'no-store'});
  if(response.status===401&&own===epoch&&token){
    const message='A sessão expirou. Entre de novo na área da conta.';clearSession(message);throw Error(message);
  }
  if(!response.ok){const value=await response.json().catch(()=>({}));const e=Error(value.error||'A solicitação falhou');e.status=response.status;throw e;}
  return response.json();
}
function render(p){profile=p;$('local-member-login').hidden=!!p;$('account_name').textContent=p?p.nickname:'Entre na área da conta';$('login_button').textContent=p?'Sair':'Entrar na área da conta';const rows=document.querySelectorAll('.user_info .info tbody tr');const values=p?[p.username+' / ID '+p.userId,String(p.level)+(p.stars?' · ★ '+p.stars:''),'Não definido',regionNames[p.region]||p.region||'China',p.premium?(p.premiumUntil?'até '+new Date(p.premiumUntil).toLocaleString('pt-BR',{hour12:false}):'Premium permanente'):'Não ativo',money(p.goldMinor),money(p.silverMinor)]:['Não conectado','—','Não definido','China','—','—','—'];rows.forEach((row,i)=>{const b=row.querySelector('b');if(b)b.textContent=values[i];});$('local-refresh').disabled=!p||busy;if(!p)$('local-plans').replaceChildren();$('local-member-message').textContent=!p?'Entre na área da conta para ver o ouro e os planos de premium.':pendingOrder()?'A compra anterior ainda não foi confirmada. Consulte o recibo do pedido original.':'';}
function plans(state){
  const pending=pendingOrder();$('local-plans').replaceChildren();
  for(const plan of state.plans){
    const card=document.createElement('article');card.className='local-plan';const title=document.createElement('h3');title.textContent=planNames[plan.id]||plan.name;const price=document.createElement('p');price.textContent=money(plan.priceGold)+' de ouro · experiência +100%';
    const button=document.createElement('button');button.className='button small salat';
    const retry=pending?.planID===plan.id,short=state.balance.gold<plan.priceGold;
    button.textContent=retry?'Confirmar recibo original':state.membership.permanent?'Já existe premium permanente':short?'Ouro insuficiente':state.membership.active?'Comprar e renovar':'Comprar premium';
    button.disabled=busy||(!retry&&(!!pending||state.membership.permanent||short));
    button.onclick=()=>buy(plan.id,state);card.append(title,price,button);$('local-plans').append(card);
  }
}
async function refresh(){if(!token)return;const own=epoch;const [p,m]=await Promise.all([api('/api/profile'),api('/api/membership')]);if(own!==epoch)return;render(p);plans(m);return m;}
async function buy(planID,state){
  if(!token){requestLogin();return;}if(busy)return;
  const own=epoch,order=pendingOrder()||{planID,requestID:crypto.randomUUID()};if(order.planID!==planID)return;
  setOrder(order);busy=true;$('local-refresh').disabled=true;plans(state);$('local-member-message').textContent='Confirmando a compra…';
  try{
    const result=await api('/api/membership/purchase','POST',order);if(own!==epoch)return;
    setOrder(null);state=result;
    render({...profile,premium:result.membership.active,premiumUntil:result.membership.expiresAt?result.membership.expiresAt*1000:null,goldMinor:result.balance.gold,silverMinor:result.balance.silver});
    try{state=await refresh()||result;if(own===epoch)$('local-member-message').textContent=result.purchase?.replayed?'A compra já tinha sido processada; o ouro não foi cobrado de novo.':'Compra concluída. O premium no jogo será atualizado sozinho.';}
    catch{if(own===epoch)$('local-member-message').textContent='A compra foi salva, mas a conta não pôde ser atualizada agora. Toque em “Atualizar conta” e não compre de novo.';}
  }catch(e){
    if(own!==epoch)return;
    if(e.status===400)setOrder(null);
    $('local-member-message').textContent=e.message+(pendingOrder()?' Confirme o recibo do pedido original.':'');
    try{state=await api('/api/membership');}catch{}
  }finally{if(own===epoch){busy=false;$('local-refresh').disabled=false;plans(state);}}
}
function requestLogin(){if(token)return;$('local-auth-message').textContent='Entre na área da conta do personagem deste dispositivo.';$('local-member-message').textContent='Entre primeiro: depois do login aparecem os planos de premium.';if(!auth.open)auth.showModal();}
$('local-member-login').onclick=requestLogin;
document.querySelector('#main_menu a[href="#local-member"]').addEventListener('click',e=>{if(!token){e.preventDefault();requestLogin();}});
$('local-login').onsubmit=async e=>{e.preventDefault();const button=e.target.querySelector('[type=submit]');if(button.disabled)return;button.disabled=true;try{if(!token){const d=await api('/api/session','POST',{});token=d.token;epoch++;}await refresh();if(token){auth.close();$('local-message').textContent='Você entrou no personagem deste dispositivo.';}}catch(e){$('local-auth-message').textContent=e.message;if(token&&!profile)clearSession(e.message);}finally{button.disabled=false;}};
$('login_button').onclick=async()=>{if(!token){requestLogin();return;}const own=epoch;try{await api('/api/session','DELETE');if(own===epoch)clearSession('Você saiu da área da conta.');}catch(e){if(own===epoch)$('local-message').textContent=e.message;}};
$('local-auth-close').onclick=()=>auth.close();$('local-refresh').onclick=()=>refresh().catch(e=>$('local-message').textContent=e.message);
$('close-banner').onclick=()=>document.getElementById('head_banner').hidden=true;
render(null);
})();
