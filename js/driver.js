(function(){
var A=AY,$=A.$,D=document,main=$('#main'),out=$('#out'),E=A.esc,t=A.t,tok=A.store('drv'),S=null,sig='',pos=null,geo=null,geoBad=false,poll=null,lock=null,ring=null,ringId=null,hornT=null,tickT=null,busy=0;
function call(fn,a){a=a||{};a.tok=tok;return A.rpc(fn,a).catch(function(e){if(e.code==='auth')leave();throw e;});}
function leave(){if(A.app)A.app.session('',false,A.lang);tok=null;S=null;sig='';A.store('drv',null);A.store('drvpush',null);stopRing();geoOff();login();}
function login(){out.hidden=true;if(A.web)return A.getApp(main,'driver');main.innerHTML='<div class="login dark"><form id="lg" novalidate><h1>'+t('d_h')+'</h1><p>'+t('d_p')+'</p><label class="fld"><span>'+t('d_phone')+'</span><input class="inp" id="lp" type="tel" dir="ltr" autocomplete="username" required></label><label class="fld"><span>'+t('pin')+'</span><span class="eye"><input class="inp" id="lk" type="password" inputmode="numeric" dir="ltr" maxlength="6" autocomplete="current-password" required><button type="button" class="ib" data-eye aria-pressed="false">'+t('show')+'</button></span></label><p class="msg" id="er" role="alert" hidden></p><button class="btn ink full"><span>'+t('signin')+'</span></button></form></div>';}
A.on(main,'submit','#lg',function(e){e.preventDefault();var er=$('#er');er.hidden=true;A.busy($('#lg .btn'),A.rpc('ay_login',{r:'driver',phone:$('#lp').value,pass:A.digits($('#lk').value)}),false).then(function(r){if(r.error)throw{code:r.error};tok=r.tok;A.store('drv',tok);start();}).catch(function(x){er.textContent=A.err(x);er.hidden=false;});});
out.onclick=function(){A.ask(t('signout')+'?',t('signout'),t('no')).then(function(y){if(y)call('ay_logout').catch(function(){}).then(leave);});};
function start(){out.hidden=false;main.innerHTML='<div class="wrap"><div class="sk"></div></div>';if(poll)poll();else poll=A.poll(load,function(){return S&&S.offer?2500:4000;},20000);}
function load(){if(!tok||busy)return;var q=pos&&Date.now()-pos.t<90000?{la:pos.la,ln:pos.ln}:{};return call('ay_driver_state',q).then(function(r){if(!tok)return;S=r;if(A.app)A.app.session(tok,r.me.online,A.lang);draw();},function(e){if(e.code!=='auth'&&!S)main.innerHTML='<div class="wrap"><div class="box"><p>'+A.err(e)+'</p></div></div>';});}
/* location and screen stay on while he works */
function geoOn(){if(geo!=null||!navigator.geolocation)return;geo=navigator.geolocation.watchPosition(function(p){var first=!pos;pos={la:p.coords.latitude,ln:p.coords.longitude,t:Date.now()};if(geoBad){geoBad=false;sig='';}if(first)load();},function(e){if(e.code===1){geoBad=true;geoOff();sig='';if(S)draw();}},{enableHighAccuracy:true,maximumAge:8000,timeout:30000});}
function geoOff(){if(geo!=null)navigator.geolocation.clearWatch(geo);geo=null;pos=null;}
function wake(on){if(A.app)return A.app.awake(on);if(!('wakeLock'in navigator))return;if(on&&!lock&&!D.hidden)navigator.wakeLock.request('screen').then(function(l){lock=l;l.addEventListener('release',function(){lock=null;});}).catch(function(){});if(!on&&lock){lock.release();lock=null;}}
D.addEventListener('visibilitychange',function(){if(!D.hidden&&S&&S.me.online)wake(true);});

/* what the phone still blocks, with one button each */
function setup(){var p=A.phone(),l=['notif','loc','battery','full'].filter(function(k){return p[k]===false;});return l.length?'<div class="box" style="margin-top:14px"><h2 style="font-size:25px">'+t('su_h')+'</h2>'+l.map(function(k){return'<div class="bell"><p>'+t('su_'+k)+'</p><button class="btn sm ink" data-fix="'+k+'"><span>'+t('allow')+'</span></button></div>';}).join('')+'</div>':'';}
A.on(main,'click','[data-fix]',function(e,b){A.app.fix(b.dataset.fix);});
D.addEventListener('appchange',function(){if(S&&tok)draw();});
function away(o){return pos&&o.fla?t('away',{n:Math.round(A.dist(pos.la,pos.ln,o.fla,o.fln)*13)/10}):'';}
function route(o,s){return'<div class="route '+(s||'')+'"><div><bdi>'+E(o.from)+'</bdi></div><div><bdi>'+E(o.to)+'</bdi></div></div>';}
function pts(o){return o.off?'<p class="ptn">'+(o.price!=null?t('with_pts',{off:A.money(o.price-o.pay),pay:A.money(o.pay)}):t('with_pts0',{off:A.money(o.off)}))+'</p>':'';}
function facts(o){var b=[o.km!=null?t('est',{km:o.km}):'',away(o),o.item?E(o.item):'',o.at?A.when(o.at):''].filter(Boolean);return b.length?'<div class="facts">'+b.map(function(x){return'<span>'+x+'</span>';}).join('')+'</div>':'';}
function chips(){return'<div><span class="lb">'+t('set_price')+'</span><div class="chips">'+[2,3,4,5,6,8,10].map(function(n){return'<button type="button" data-p="'+n+'" aria-pressed="false">$'+n+'</button>';}).join('')+'<input type="text" inputmode="decimal" dir="ltr" placeholder="'+t('other')+'" aria-label="'+t('other')+'"></div></div>';}
function price(box){var i=$('.chips input',box),b=$('.chips [aria-pressed=true]',box);if(i&&i.value.trim()){var n=parseFloat(i.value.replace(',','.').replace(/[^\d.]/g,''));return n>0?n:null;}return b?+b.dataset.p:null;}
A.on(D,'click','.chips button',function(e,b){var c=b.closest('.chips');A.$$('button',c).forEach(function(x){x.setAttribute('aria-pressed',x===b);});$('input',c).value='';c.dispatchEvent(new Event('pick',{bubbles:true}));});
A.on(D,'input','.chips input',function(e,b){var c=b.closest('.chips');A.$$('button',c).forEach(function(x){x.setAttribute('aria-pressed','false');});c.dispatchEvent(new Event('pick',{bubbles:true}));});

function draw(){
 if(S.me.online){geoOn();wake(true);}else{geoOff();wake(false);}
 offer();
 var ps=A.pushState(),on=S.me.online,pushed=A.app||A.store('drvpush')&&ps==='on',su=A.app?setup():'',n=JSON.stringify([S.me,S.jobs,S.pool,S.today,A.lang,ps,!!pushed,su,geoBad,pos&&S.pool.length?Math.round(pos.la*300)+','+Math.round(pos.ln*300):0]);
 if(n===sig)return;sig=n;var cash=S.today.reduce(function(a,o){return a+(+o.pay||0);},0);
 main.innerHTML='<div class="wrap"><div class="duty dark '+(on?'on':'')+'"><div><h1>'+t(on?'d_on':'d_off')+'</h1><p><b><bdi>'+E(S.me.name)+'</bdi></b></p><p>'+(on?(S.jobs.length?'':t(A.app?'d_wait_a':'d_wait_p')):t('d_off_p'))+'</p></div><button class="btn '+(on?'line':'')+' full" id="duty"><span>'+t(on?'go_off':'go_on')+'</span></button></div>'+
 su+(geoBad&&on&&!A.app?'<div class="warn">'+A.icon('pin')+'<p>'+t('d_geo')+'</p></div>':'')+
 (pushed||ps==='none'?'':'<div class="warn">'+A.icon('bell')+'<p>'+t(ps==='install'?'d_ios':ps==='blocked'?'notif_blocked':'d_bell')+'</p>'+(ps==='ask'||ps==='on'?'<button class="btn sm ink" id="nb"><span>'+t('turn_on')+'</span></button>':'')+'</div>')+
 S.jobs.map(job).join('')+
 (S.pool.length?'<h2 class="hl">'+t('waiting_h')+'</h2><div class="list">'+S.pool.map(function(o){return'<div class="li" data-o="'+o.id+'"><div class="t"><span>'+t(o.type==='ride'?'ride':'delivery')+' #'+o.no+'</span>'+(o.price!=null?'<b class="num" style="font-size:26px">'+A.money(o.price)+'</b>':'')+'</div>'+route(o,'s')+facts(o)+pts(o)+(o.note?'<p class="mut">'+E(o.note)+'</p>':'')+'<button class="btn full" data-take><span>'+t('take')+'</span></button></div>';}).join('')+'</div>':'')+
 '<h2 class="hl">'+t('today_h')+'</h2>'+(S.today.length?'<p style="margin-bottom:12px;font-weight:600">'+t('today_n',{n:S.today.length,c:A.money(cash)})+'</p><div class="list">'+S.today.map(function(o){return'<div class="li"><div class="t"><span>#'+o.no+' '+A.time(o.done)+'</span><b>'+A.money(o.pay)+'</b></div><span class="mut">'+A.ft(o)+'</span></div>';}).join('')+'</div>':'<p class="mut">'+t('today_0')+'</p>')+
 (S.office&&S.office[0]?'<p style="margin-top:26px"><a class="txt" href="tel:'+A.tel(S.office[0])+'">'+A.icon('phone')+t('office')+'</a></p>':'')+'</div>';}
function job(o){var d=o.type==='delivery',go=o.status==='picked'?[o.to,o.tla,o.tln]:[o.from,o.fla,o.fln],nx={accepted:['arrived','st_arrived'],arrived:['picked',d?'st_picked_d':'st_picked'],picked:['done',d?'st_done_d':'st_done']}[o.status];
 return'<div class="box job" style="margin-top:14px" data-o="'+o.id+'"><div class="who"><h2><bdi>'+E(o.name)+'</bdi></h2><a class="ib" href="tel:'+A.tel(o.phone)+'" aria-label="'+E(t('call_d',{d:o.name}))+'">'+A.icon('phone')+'</a><a class="ib g" target="_blank" rel="noopener" href="'+A.wa(o.phone)+'" aria-label="WhatsApp">'+A.icon('wa')+'</a></div>'+route(o,'s')+
 '<div class="facts" style="align-items:center"><b class="num">'+A.money(o.pay)+'</b><span>'+t('cash_in')+'</span><span>'+t(d?'delivery':'ride')+' #'+o.no+'</span>'+(o.km!=null?'<span>'+t('est',{km:o.km})+'</span>':'')+'</div>'+pts(o)+(o.item?'<p><b>'+E(o.item)+'</b></p>':'')+(o.note?'<p>'+E(o.note)+'</p>':'')+
 (o.to_name||o.to_phone?'<p>'+t('receiver')+': <b>'+E(o.to_name||'')+'</b> '+(o.to_phone?'<a class="txt" href="tel:'+A.tel(o.to_phone)+'"><bdi>'+A.show(o.to_phone)+'</bdi></a>':'')+'</p>':'')+
 '<a class="btn line full" target="_blank" rel="noopener" href="'+E(A.link(go))+'">'+A.icon('nav')+'<span>'+t(o.status==='picked'?'go_drop':'go_pick')+'</span></a><button class="btn full" data-step="'+nx[0]+'"><span>'+t(nx[1])+'</span></button>'+(o.status!=='picked'?'<button class="txt" data-drop style="justify-self:center">'+t('drop')+'</button>':'')+'</div>';}

/* the incoming order fills the screen and rings */
function offer(){var o=S.offer;if(!o){stopRing();return;}if(ringId===o.id+A.lang){ring._end=o.left!=null?Date.now()+o.left*1000:null;return;}stopRing();ringId=o.id+A.lang;
 ring=D.createElement('div');ring.className='dring dark';ring.setAttribute('role','alertdialog');ring.setAttribute('aria-label',t(o.type==='ride'?'new_ride':'new_del'));ring._end=o.left!=null?Date.now()+o.left*1000:null;ring._all=S.secs||45;
 ring.innerHTML=(o.left!=null?'<div class="tbar"><i></i></div><p id="sl" style="font-weight:700"></p>':'<p style="font-weight:700">'+t('from_admin')+'</p>')+'<h1>'+t(o.type==='ride'?'new_ride':'new_del')+'</h1>'+route(o)+(o.price!=null?'<div class="facts"><b class="num" style="font-size:58px">'+A.money(o.price)+'</b></div>':'')+pts(o)+facts(o)+(o.note?'<p>'+E(o.note)+'</p>':'')+(o.price==null?chips():'')+'<div class="grow"></div><button class="btn ink full" id="yes" style="min-height:72px;font-size:25px"><span>'+(o.price!=null?t('accept_p',{p:A.money(o.price)}):t('accept'))+'</span></button><button class="btn line full" id="nope"><span>'+t('decline')+'</span></button>';
 D.body.appendChild(ring);D.documentElement.classList.add('locked');var y=$('#yes',ring);
 function pk(){var p=price(ring);y.disabled=o.price==null&&!p;if(o.price==null)$('span',y).textContent=p?t('accept_p',{p:A.money(p)}):t('accept');}pk();ring.addEventListener('pick',pk);
 y.onclick=function(){answer(true,o,o.price==null?price(ring):null,y);};$('#nope',ring).onclick=function(){answer(false,o,null,this);};
 A.horn(true);hornT=setInterval(function(){A.horn(true);},2300);
 function tk(){if(!ring||!ring._end)return;var l=Math.max(0,Math.round((ring._end-Date.now())/1000));$('.tbar i',ring).style.transform='scaleX('+Math.min(1,l/ring._all)+')';$('#sl',ring).textContent=t('sec_left',{n:l});}tk();tickT=setInterval(tk,1000);y.focus({preventScroll:true});}
function stopRing(){clearInterval(hornT);clearInterval(tickT);if(ring){ring.remove();ring=null;D.documentElement.classList.remove('locked');}ringId=null;}
function answer(yes,o,p,b){if(A.app)A.app.quiet();clearInterval(hornT);act(b,'ay_driver_respond',{oid:o.id,yes:yes,price:p});}
function act(b,fn,a){busy++;return A.busy(b,call(fn,a),false).catch(function(x){A.toast(A.err(x),true);}).then(function(){busy--;sig='';return load();});}

A.on(main,'click','#duty',function(e,b){A.unlock();var on=!S.me.online;if(on)geoOn();act(b,'ay_driver_online',{v:on});});
A.on(main,'click','#nb',function(e,b){A.busy(b,A.push('driver',tok),false).then(function(){A.store('drvpush',1);sig='';draw();return call('ay_push_test',{r:'driver'});}).catch(function(x){A.toast(A.err(x),true);sig='';if(S)draw();});});
A.on(main,'click','[data-step]',function(e,b){act(b,'ay_driver_step',{oid:b.closest('[data-o]').dataset.o,s:b.dataset.step});});
A.on(main,'click','[data-drop]',function(e,b){var id=b.closest('[data-o]').dataset.o;A.ask(t('drop_q'),t('drop_y'),t('keep'),true).then(function(y){if(y)act(b,'ay_driver_step',{oid:id,s:'drop'});});});
A.on(main,'click','[data-take]',function(e,b){var id=b.closest('[data-o]').dataset.o,o=S.pool.filter(function(x){return x.id===id;})[0];if(!o)return;if(o.price!=null)return act(b,'ay_driver_take',{oid:id});
 var s=A.sheet('<h2>'+t('set_price')+'</h2><div class="lt">'+chips()+'</div><button class="btn full" id="tk" style="margin-top:20px" disabled><span>'+t('take')+'</span></button>','small');s.el.addEventListener('pick',function(){$('#tk',s.el).disabled=!price(s.el);});$('#tk',s.el).onclick=function(){var p=price(s.el);s.close();act(b,'ay_driver_take',{oid:id,price:p});};});
D.addEventListener('lang',function(){if(!tok)login();else if(S){sig='';draw();}});
if(tok)start();else login();
})();
