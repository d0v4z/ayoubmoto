(function(){
var A=AY,$=A.$,D=document,main=$('#main'),info=null,E=A.esc,t=A.t;
var f={type:'ride',from:'',to:'',fp:null,tp:null,item:'',to_name:'',to_phone:'',later:false,at:'',name:'',phone:'',note:''};
try{var d=JSON.parse(sessionStorage.getItem('ay.draft'));if(d){f.type=d.type==='delivery'?'delivery':'ride';f.from=d.from||'';f.to=d.to||'';}}catch(e){}
var me=A.store('me');if(me){f.name=me.name||'';f.phone=me.phone||'';}
var UU=/^[0-9a-f]{8}-[0-9a-f-]{27}$/,tok=location.hash.slice(1);if(!UU.test(tok))tok=A.store('order')||'';
A.pub().then(function(i){info=i;A.$$('.callbtn').forEach(function(a){a.href='tel:'+A.tel(i.phones[0]);});if(!tok)form();}).catch(function(){});

/* ---- form ---- */
function fare(){if(!info||info.per_km==null||!f.fp||!f.tp)return null;var km=Math.round(A.dist(f.fp[0],f.fp[1],f.tp[0],f.tp[1])*13.5)/10;return{km:km,p:Math.round(Math.max(+info.min||0,(+info.base||0)+info.per_km*km)*2)/2};}
function keep(){var g=function(i){var e=$('#'+i);return e?e.value:undefined;};['from','to','item','to_name','to_phone','at','name','phone','note'].forEach(function(k){var v=g('f_'+k);if(v!==undefined)f[k]=v;});}
function iso(d){return new Date(d-d.getTimezoneOffset()*60000).toISOString().slice(0,16);}
function form(){keep();var rd=f.type==='ride',n=Date.now(),shut=info&&!info.open;
 function pt(k,l,b){var p=f[k==='from'?'fp':'tp'];return'<div class="pt"><label class="fld '+b+'"><span>'+t(l)+'</span><input class="inp" id="f_'+k+'" maxlength="200" autocomplete="off" value="'+E(f[k])+'"></label><button type="button" class="pinb '+(p?'on':'')+'" data-pin="'+k+'">'+A.icon(p?'check':'pin')+'<span>'+t(p?'pinned':'map_pick')+'</span></button></div>';}
 main.innerHTML='<div class="phead dark"><h1>'+t(rd?'o_h':'o_h2')+'</h1></div><div class="wrap">'+(shut?'<div class="box shut dark"><h2>'+t('closed_t')+'</h2><p>'+t('closed_p')+'</p><a class="btn" href="tel:'+A.tel(info.phones[0])+'">'+A.icon('phone')+'<bdi>'+A.show(info.phones[0])+'</bdi></a></div>':'')+
 '<form id="of" novalidate '+(shut?'hidden':'')+'><div class="box"><div class="seg '+(rd?'':'two')+'" id="kind"><button type="button" data-k="ride" aria-pressed="'+rd+'">'+t('ride')+'</button><button type="button" data-k="delivery" aria-pressed="'+!rd+'">'+t('delivery')+'</button></div>'+
 '<div class="ab">'+pt('from',rd?'q_from':'q_pick','')+pt('to',rd?'q_to':'q_drop','b')+'</div>'+
 '<div class="fold '+(rd?'':'open')+'" id="del"><div><label class="fld"><span>'+t('item')+'</span><input class="inp" id="f_item" maxlength="120" placeholder="'+t('item_ph')+'" value="'+E(f.item)+'"></label><div class="g2"><label class="fld"><span>'+t('rname')+' <small>'+t('opt')+'</small></span><input class="inp" id="f_to_name" maxlength="60" value="'+E(f.to_name)+'"></label><label class="fld"><span>'+t('rphone')+' <small>'+t('opt')+'</small></span><input class="inp" id="f_to_phone" type="tel" dir="ltr" maxlength="20" value="'+E(f.to_phone)+'"></label></div></div></div>'+
 '<div><span class="lb" id="wl">'+t('when_q')+'</span><div class="seg '+(f.later?'two':'')+'" id="when" role="group" aria-labelledby="wl"><button type="button" data-w="0" aria-pressed="'+!f.later+'">'+t('now')+'</button><button type="button" data-w="1" aria-pressed="'+f.later+'">'+t('later')+'</button></div></div>'+
 '<div class="fold '+(f.later?'open':'')+'" id="lat"><div><input class="inp" id="f_at" type="datetime-local" aria-label="'+t('when_q')+'" min="'+iso(new Date(n+6e5))+'" max="'+iso(new Date(n+13.9*864e5))+'" value="'+E(f.at||iso(new Date(Math.ceil((n+36e5)/9e5)*9e5)))+'"></div></div></div>'+
 '<div class="box"><div class="g2"><label class="fld"><span>'+t('name')+'</span><input class="inp" id="f_name" autocomplete="name" maxlength="60" value="'+E(f.name)+'"></label><label class="fld"><span>'+t('phone')+'</span><input class="inp" id="f_phone" type="tel" dir="ltr" autocomplete="tel" maxlength="20" value="'+E(f.phone)+'"></label></div><label class="fld"><span>'+t('note')+' <small>'+t('opt')+'</small></span><input class="inp" id="f_note" maxlength="300" placeholder="'+t('note_ph')+'" value="'+E(f.note)+'"></label><div class="fare" id="fr"></div><p class="msg" id="er" role="alert" hidden></p><button class="btn full shine"><span>'+t('cta')+'</span></button></div></form></div>';
 paintFare();}
function paintFare(){var x=fare(),e=$('#fr');if(!e)return;e.innerHTML=x?'<p>'+t('est',{km:x.km})+'<br><span class="mut">'+t('cash')+'</span></p><b class="num">'+A.money(x.p)+'</b>':'<p>'+t(info&&info.per_km!=null?'est_pins':'est_no')+'</p>';}
function bad(id,code){var e=$('#er');e.textContent=A.err({code:code});e.hidden=false;var x=id&&$('#f_'+id);if(x){x.classList.remove('bad');void x.offsetWidth;x.classList.add('bad');x.setAttribute('aria-invalid','true');x.focus();}else e.scrollIntoView({block:'center',behavior:'smooth'});}
A.on(main,'input','.inp',function(e,i){i.classList.remove('bad');i.removeAttribute('aria-invalid');$('#er').hidden=true;});
A.on(main,'click','#kind button',function(e,b){if(f.type===b.dataset.k)return;f.type=b.dataset.k;var rd=f.type==='ride';$('#kind').classList.toggle('two',!rd);setTimeout(form,260);$('#del').classList.toggle('open',!rd);});
A.on(main,'click','#when button',function(e,b){f.later=b.dataset.w==='1';$('#when').classList.toggle('two',f.later);A.$$('#when button').forEach(function(x){x.setAttribute('aria-pressed',x===b);});$('#lat').classList.toggle('open',f.later);});
A.on(main,'click','[data-pin]',function(e,b){keep();var k=b.dataset.pin,p=k==='from'?'fp':'tp';A.pickSpot(t(k==='from'?'m_from':'m_to'),f[p]||(k==='to'&&f.fp)||null,k==='from'&&!f[p]).then(function(r){if(!r)return;f[p]=r.at;var tx=f[k].trim();if(!tx||tx===f[p+'n'])f[k]=r.name||t('spot');f[p+'n']=f[k]===tx&&tx!==f[p+'n']?null:f[k];$('#f_'+k).value=f[k];b.classList.add('on');b.innerHTML=A.icon('check')+'<span>'+t('pinned')+'</span>';paintFare();});});
A.on(main,'submit','#of',function(e){e.preventDefault();keep();$('#er').hidden=true;
 if(f.from.trim().length<2)return bad('from','from');if(f.to.trim().length<2)return bad('to','to');if(f.name.trim().length<2)return bad('name','name');if(A.digits(f.phone).length<7)return bad('phone','phone');
 var p={type:f.type,name:f.name,phone:f.phone,from:f.from,to:f.to,note:f.note,lang:A.lang};if(f.fp){p.fla=f.fp[0];p.fln=f.fp[1];}if(f.tp){p.tla=f.tp[0];p.tln=f.tp[1];}
 if(f.type==='delivery'){p.item=f.item;p.to_name=f.to_name;p.to_phone=f.to_phone;}if(f.later){var w=new Date(f.at);if(isNaN(w)||w<Date.now()-6e4||w>Date.now()+14*864e5)return bad('at','at');p.at=w.toISOString();}
 A.busy($('#of .btn'),A.rpc('ay_order_create',{p:p}),false).then(function(r){A.store('me',{name:f.name.trim(),phone:f.phone.trim()});try{sessionStorage.removeItem('ay.draft');}catch(e){}tok=r.token;A.store('order',tok);history.replaceState(null,'','/order#'+tok);last='';track();scrollTo(0,0);}).catch(function(x){bad({phone:'phone',to_phone:'to_phone',name:'name',from:'from',to:'to',at:'at'}[x.code],x.code);});});

/* ---- live order ---- */
var o=null,last='',M=null,poll=null,busy=false;
function track(){main.innerHTML='<div class="wrap trk"><div class="sk"></div><div class="sk"></div></div>';if(poll)return poll();poll=A.poll(load,function(){return o&&/done|cancelled/.test(o.status)?60000:o&&o.status==='arrived'?8000:4500;},25000);}
function load(){if(!tok||busy)return;var T=tok;return A.rpc('ay_order_get',{t:T}).then(function(r){if(T!==tok)return;var was=o&&o.status;o=r;if(was&&was!==o.status&&!(was==='new'&&o.status==='offered')&&!(was==='offered'&&o.status==='new'))A.horn(o.status==='arrived');draw();},function(e){if(e.code==='missing'||e.code==='net'&&!o&&!UU.test(T)){reset();}else if(!o){main.innerHTML='<div class="wrap"><div class="box"><p>'+A.err(e)+'</p></div></div>';}});}
function reset(){tok='';o=null;last='';A.store('order',null);history.replaceState(null,'','/order');killMap();form();}
function killMap(){if(M){M.m.remove();M=null;}}
function draw(){var s=o.status,dv=o.driver&&o.driver.name||'',wait=s==='new'||s==='offered',sched=wait&&o.at&&new Date(o.at)-Date.now()>20*6e4,del=o.type==='delivery',fin=s==='done'||s==='cancelled';
 var sig=JSON.stringify([s,dv,o.price,A.lang,sched,A.pushState(),A.store('push.'+tok)]);
 if(sig!==last){last=sig;
  var h=sched?t('s_sched',{t:A.when(o.at)}):wait?t('s_new'):s==='done'?t(del?'s_done_d':'s_done'):s==='cancelled'?t('s_cancelled'):t('s_'+s,{d:dv,p:s==='picked'?o.to:o.from}),
  p=sched?t('s_sched_p'):wait?t('s_new_p'):s==='picked'?t(del?'s_picked_d':'s_picked_p',{d:dv}):s==='cancelled'?t('s_c_'+(o.cancel_by||'admin')):s==='done'?t('s_done_p'):t('s_'+s+'_p',{p:o.from});
  var lv={new:0,offered:0,accepted:1,arrived:2,picked:3,done:4}[s],ps=A.pushState(),pon=A.store('push.'+tok)&&ps==='on';
  killMap();
  main.innerHTML='<div class="wrap trk"><div class="st dark '+(s==='done'?'fin':/accepted|arrived|picked/.test(s)?'go':'')+'"><small>'+t('order_n',{n:o.no})+'</small><h1>'+E(h)+'</h1><p>'+E(p)+'</p>'+(wait&&!sched||s==='accepted'||s==='picked'?'<div class="run" aria-hidden="true"></div>':'')+'</div>'+
  (s==='cancelled'?'':'<div class="box"><ol class="steps">'+['t1','t2','t3',del?'t4d':'t4',del?'t5d':'t5'].map(function(k,i){return'<li class="'+(i<=lv?'y':'')+'"'+(i===lv?' aria-current="step"':'')+'>'+t(k)+'</li>';}).join('')+'</ol></div>')+
  (o.driver&&!fin?'<div class="box"><div class="who"><h2><bdi>'+E(dv)+'</bdi></h2><a class="ib" href="tel:'+A.tel(o.driver.phone)+'" aria-label="'+E(t('call_d',{d:dv}))+'">'+A.icon('phone')+'</a><a class="ib g" target="_blank" rel="noopener" href="'+A.wa(o.driver.phone,t('order_n',{n:o.no}))+'" aria-label="WhatsApp">'+A.icon('wa')+'</a></div></div>':'')+
  (!fin&&(o.fla||o.tla||o.driver)?'<div class="map t" id="tm" hidden></div>':'')+
  (fin?'':pon?'<div class="box"><div class="bell on">'+A.icon('bell')+'<p>'+t('notif_yes')+'</p></div></div>':ps==='none'?'':'<div class="box"><div class="bell">'+(ps==='ask'||ps==='on'?'<p>'+t('notif_p')+'</p><button class="btn ink sm" id="nb"><span>'+t('notif_on')+'</span></button>':A.icon('bell')+'<p>'+t(ps==='install'?'notif_ios':'notif_blocked')+'</p>')+'</div></div>')+
  '<div class="box"><dl class="kv"><div><dt>'+t('price')+'</dt><dd>'+(o.price!=null?'<span class="num">'+A.money(o.price)+'</span><br><span class="mut">'+t('cash')+'</span>':t('price_wait'))+'</dd></div><div><dt>'+t(del?'q_pick':'from_d')+'</dt><dd>'+E(o.from)+'</dd></div><div><dt>'+t(del?'q_drop':'to_d')+'</dt><dd>'+E(o.to)+'</dd></div>'+(o.item?'<div><dt>'+t('item')+'</dt><dd>'+E(o.item)+'</dd></div>':'')+(o.at?'<div><dt>'+t('when_q')+'</dt><dd>'+A.when(o.at)+'</dd></div>':'')+(o.note?'<div><dt>'+t('note')+'</dt><dd>'+E(o.note)+'</dd></div>':'')+'</dl></div>'+
  (fin?'<button class="btn full" id="ag"><span>'+t('again')+'</span></button>'+(s==='cancelled'&&info?'<a class="btn full ink" href="tel:'+A.tel(info.phones[0])+'">'+A.icon('phone')+'<bdi>'+A.show(info.phones[0])+'</bdi></a>':''):'<div class="row2"><button class="txt" id="sh">'+A.icon('share')+t('copy')+'</button>'+(/new|offered|accepted/.test(s)?'<button class="txt" id="ca" style="justify-self:end">'+t('cancel')+'</button>':'')+'</div>')+'</div>';
 }
 mapDraw();}
function mapDraw(){var el=$('#tm');if(!el||/done|cancelled/.test(o.status))return;var pts=[];if(o.fla)pts.push(['f',o.fla,o.fln]);if(o.tla)pts.push(['z',o.tla,o.tln]);if(o.driver&&o.driver.lat)pts.push(['d',o.driver.lat,o.driver.lng]);if(!pts.length){el.hidden=true;return;}el.hidden=false;
 if(!M){if(el._w)return;el._w=1;A.map(el,[pts[0][1],pts[0][2]],14).then(function(r){if(!el.isConnected){r.m.remove();return;}M=r;M.k={};mapDraw();fit();}).catch(function(){el.hidden=true;});return;}
 pts.forEach(function(p){if(M.k[p[0]])A.glide(M.k[p[0]],p[1],p[2]);else{M.k[p[0]]=M.G.marker([p[1],p[2]],{icon:A.dot(M.G,p[0]==='f'?'':p[0],p[0]==='f'?'A':p[0]==='z'?'B':''),interactive:false,zIndexOffset:p[0]==='d'?500:0}).addTo(M.m);if(p[0]==='d')setTimeout(fit,50);}});}
function fit(){if(!M||M.m._gone)return;var c=[];for(var k in M.k)if(!(k==='z'&&M.k.d&&o.status==='accepted'))c.push(M.k[k].getLatLng());if(c.length>1)M.m.fitBounds(c,{padding:[46,46],maxZoom:16,animate:true});}
A.on(main,'click','#nb',function(e,b){A.busy(b,A.push('customer',tok),false).then(function(){A.store('push.'+tok,1);A.toast(t('notif_yes'));draw();}).catch(function(x){A.toast(A.err(x),true);draw();});});
A.on(main,'click','#ca',function(e,b){A.ask(t('cancel_q'),t('cancel_y'),t('keep'),true).then(function(y){if(!y)return;busy=true;A.rpc('ay_order_cancel',{t:tok}).catch(function(x){A.toast(A.err(x),true);}).then(function(){busy=false;load();});});});
A.on(main,'click','#sh',function(){var u=location.origin+'/order#'+tok;if(navigator.share)navigator.share({title:t('order_n',{n:o.no}),url:u}).catch(function(){});else navigator.clipboard.writeText(u).then(function(){A.toast(t('copied'));});});
A.on(main,'click','#ag',function(){f.from=o.from;f.to=o.to;f.type=o.type;f.fp=o.fla?[o.fla,o.fln]:null;f.tp=o.tla?[o.tla,o.tln]:null;f.later=false;f.at='';reset();scrollTo(0,0);});
D.addEventListener('lang',function(){if(tok&&o)draw();else if(!tok)form();});
addEventListener('hashchange',function(){var h=location.hash.slice(1);if(UU.test(h)&&h!==tok){tok=h;o=null;last='';track();}});
if(tok)track();else form();
})();
