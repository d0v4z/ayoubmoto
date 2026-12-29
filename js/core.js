/* Ayoub Moto: shared code (language, database calls, notifications, maps) */
(function(){
'use strict';
var URL_='https://uzlgaitfdvprzfphberr.supabase.co/rest/v1/rpc/', KEY='sb_publishable_BR8Z7UgQWWT9h4SrDeAiIw_vnrzltJC';
var A=window.AY={}, D=document, H=D.documentElement;
/* inside the Android app, the phone does the alerts, ringing and location */
A.app=window.AyoubApp||null;if(A.app)H.classList.add('inapp');
A.ios=/iP(hone|ad|od)/.test(navigator.userAgent)||(navigator.platform==='MacIntel'&&navigator.maxTouchPoints>1);
A.web=!A.app&&!A.ios;A.android=/Android/.test(navigator.userAgent);
A.phone=function(){try{return JSON.parse(A.app.state());}catch(e){return{};}};
A.back=function(){var s=A.$$('.sheet').filter(function(x){return !x.dataset.gone;}).pop();if(!s)return false;D.dispatchEvent(new KeyboardEvent('keydown',{key:'Escape'}));return true;};
A.store=function(k,v){try{if(v===undefined)return JSON.parse(localStorage.getItem('ay.'+k));if(v===null)localStorage.removeItem('ay.'+k);else localStorage.setItem('ay.'+k,JSON.stringify(v));}catch(e){return null;}};
A.lang=A.store('lang')==='ar'?'ar':'en';
A.t=function(k,v){var s=(window.TX[k]||[k,k])[A.lang==='ar'?1:0];if(v)for(var i in v)s=s.split('{'+i+'}').join(v[i]);return s;};
A.esc=function(s){return String(s==null?'':s).replace(/[&<>"']/g,function(c){return{'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c];});};
A.$=function(s,r){return(r||D).querySelector(s);};
A.$$=function(s,r){return[].slice.call((r||D).querySelectorAll(s));};
A.on=function(el,ev,sel,fn){el.addEventListener(ev,function(e){var t=e.target.closest(sel);if(t&&el.contains(t))fn.call(t,e,t);});};

/* language */
A.paint=function(root){
 A.$$('[data-t]',root).forEach(function(e){e.textContent=A.t(e.dataset.t);});
 A.$$('[data-ph]',root).forEach(function(e){e.placeholder=A.t(e.dataset.ph);});
 A.$$('[data-al]',root).forEach(function(e){e.setAttribute('aria-label',A.t(e.dataset.al));});
};
A.setLang=function(l,quiet){A.lang=l;if(!quiet)A.store('lang',l);H.lang=l;H.dir=l==='ar'?'rtl':'ltr';A.paint();A.$$('.lang').forEach(function(b){b.textContent=l==='ar'?'English':'عربي';b.lang=l==='ar'?'en':'ar';});var ti=D.body&&D.body.dataset.title;if(ti)D.title=A.t(ti);D.dispatchEvent(new Event('lang'));};
A.on(D,'click','.lang',function(){H.classList.add('swap');setTimeout(function(){A.setLang(A.lang==='ar'?'en':'ar');H.classList.remove('swap');},160);});

A.on(D,'click','[data-eye]',function(e,b){e.preventDefault();var i=b.parentNode.querySelector('input'),s=i.type==='password';i.type=s?'text':'password';b.setAttribute('aria-pressed',s);b.textContent=A.t(s?'hide':'show');});

/* database */
A.rpc=function(fn,args){
 return fetch(URL_+fn,{method:'POST',headers:{'Content-Type':'application/json',apikey:KEY},body:JSON.stringify(args||{})}).catch(function(){throw{code:'net'};})
 .then(function(r){return r.text().then(function(x){var j=null;try{j=x?JSON.parse(x):null;}catch(e){}if(!r.ok)throw{code:(j&&j.code==='P0001'&&j.message)||'net'};return j;});});};
A.err=function(e){var k='e_'+(e&&e.code||'net');return A.t(window.TX[k]?k:'e_net');};

/* phone, money, time */
A.digits=function(s){return String(s||'').replace(/[٠-٩]/g,function(c){return'٠١٢٣٤٥٦٧٨٩'.indexOf(c);}).replace(/[^0-9]/g,'');};
A.tel=function(p){var d=A.digits(p);if(d.length<=8&&!/^961/.test(d))d='961'+d.replace(/^0/,'');return'+'+d;};
A.show=function(p){var d=A.digits(p);if(/^961/.test(d))d=d.slice(3);else if(d.length>8)return'+'+d;if(d.length===7)d='0'+d;return d.replace(/^(\d\d)(\d{3})(\d+)$/,'$1 $2 $3');};
A.wa=function(p,txt){return'https://wa.me/'+A.tel(p).slice(1)+(txt?'?text='+encodeURIComponent(txt):'');};
A.money=function(n){return n==null?'':(A.lang==='ar'?'\u200e':'')+'$'+(+n%1?(+n).toFixed(2):+n);};
A.time=function(x){return new Date(x).toLocaleTimeString(A.lang==='ar'?'ar-LB-u-nu-latn':'en-GB',{hour:'numeric',minute:'2-digit',hour12:true});};
A.when=function(x){var d=new Date(x),n=new Date();if(d.toDateString()===n.toDateString())return A.t('today')+' '+A.time(x);return d.toLocaleDateString(A.lang==='ar'?'ar-LB-u-nu-latn':'en-GB',{weekday:'short',day:'numeric',month:'short'})+' '+A.time(x);};
A.day=function(x){return new Date(x+'T12:00:00').toLocaleDateString(A.lang==='ar'?'ar-LB-u-nu-latn':'en-GB',{day:'numeric',month:'short'});};
A.ago=function(x){var m=Math.max(0,Math.round((Date.now()-new Date(x))/60000));return m<1?A.t('justnow'):m<60?A.t('minago',{n:m}):m<1440?A.t('hrago',{n:Math.round(m/60)}):A.when(x);};
A.dist=function(a,b,c,d){var r=Math.PI/180,x=Math.sin((c-a)*r/2),y=Math.sin((d-b)*r/2);return 12742*Math.asin(Math.min(1,Math.sqrt(x*x+Math.cos(a*r)*Math.cos(c*r)*y*y)));};

/* profile pictures: fetched once, kept for the visit */
var pics={};function pic(i){if(pics[i])return Promise.resolve(pics[i]);try{var c=sessionStorage.getItem('ay.pic.'+i);if(c)return Promise.resolve(pics[i]=c);}catch(e){}return A.rpc('ay_photo',{i:i}).then(function(d){if(d){pics[i]=d;try{sessionStorage.setItem('ay.pic.'+i,d);}catch(e){}}return d;});}
A.av=function(n,p,c){var u=p&&pics[p];return'<span class="av '+(c||'')+'"'+(p&&!u?' data-pic="'+A.esc(p)+'"':'')+' aria-hidden="true">'+(u?'<img src="'+u+'" alt="">':A.esc(String(n||'').trim().charAt(0).toUpperCase()))+'</span>';};
new MutationObserver(function(){A.$$('[data-pic]').forEach(function(e){var i=e.dataset.pic;e.removeAttribute('data-pic');pic(i).then(function(u){if(u)e.innerHTML='<img class="fade" src="'+u+'" alt="">';}).catch(function(){});});}).observe(H,{childList:true,subtree:true});
A.canPhoto=function(){return!A.app||parseFloat(A.phone().v)>=1.1;};
/* choose a picture, crop it to a small square */
A.photo=function(){return new Promise(function(ok,no){var i=D.createElement('input');i.type='file';i.accept='image/*';i.style.display='none';D.body.appendChild(i);i.onchange=function(){var f=i.files&&i.files[0];i.remove();if(!f)return ok(null);var u=URL.createObjectURL(f),m=new Image();m.onload=function(){var s=Math.min(m.naturalWidth,m.naturalHeight),c=D.createElement('canvas');c.width=c.height=256;c.getContext('2d').drawImage(m,(m.naturalWidth-s)/2,(m.naturalHeight-s)/2,s,s,0,0,256,256);URL.revokeObjectURL(u);var q=.84,d=c.toDataURL('image/jpeg',q);while(d.length>60000&&q>.4)d=c.toDataURL('image/jpeg',q-=.12);ok(d);};m.onerror=function(){URL.revokeObjectURL(u);no({code:'photo'});};m.src=u;};i.click();});};
/* change a tab with a soft fade where the phone supports it */
A.swap=function(f){if(D.startViewTransition&&!matchMedia('(prefers-reduced-motion:reduce)').matches){H.classList.add('vt');D.startViewTransition(f).finished.then(function(){H.classList.remove('vt');},function(){H.classList.remove('vt');});}else f();};
/* stars */
A.stars=function(n){var o='';for(var i=1;i<=5;i++)o+='<i class="'+(n>=i-.25?'y':n>=i-.75?'h':'')+'"></i>';return'<span class="sts" role="img" aria-label="'+A.t('star_n',{n:n})+'">'+o+'</span>';};
A.score=function(s,nw){return s&&s.n?'<span class="score"><i></i><b>'+(+s.avg).toFixed(1)+'</b> <span class="mut">('+s.n+')</span></span>':nw?'<span class="mut">'+A.t(nw)+'</span>':'';};
A.starPick=function(on){return'<div class="spick '+(on?'in':'')+'" role="radiogroup">'+[1,2,3,4,5].map(function(n){return'<button type="button" role="radio" aria-checked="false" data-n="'+n+'" style="--n:'+n+'" aria-label="'+A.t('star_n',{n:n})+'">'+A.icon('star')+'</button>';}).join('')+'</div>';};
A.starSet=function(box,n){A.$$('button',box).forEach(function(b){b.classList.toggle('y',+b.dataset.n<=n);b.setAttribute('aria-checked',+b.dataset.n===n);});};

/* small UI parts */
A.icon=function(n){var p={
 phone:'<path d="M6.6 3h3l1.5 4.6-2 1.6a13 13 0 0 0 5.7 5.7l1.6-2L21 14.4v3A3.6 3.6 0 0 1 17.4 21C9.5 21 3 14.5 3 6.6A3.6 3.6 0 0 1 6.6 3z"/>',
 pin:'<path d="M12 21.5s7-6.3 7-11.7a7 7 0 1 0-14 0c0 5.4 7 11.7 7 11.7z"/><circle cx="12" cy="9.8" r="2.5"/>',
 bell:'<path d="M6 16.5V11a6 6 0 1 1 12 0v5.5l1.5 2h-15z"/><path d="M10 21h4"/>',
 x:'<path d="M5 5l14 14M19 5L5 19"/>',check:'<path d="M4.5 12.5l5 5 10-11"/>',nav:'<path d="M20.5 3.5L3.5 10.7l7 2.8 2.8 7z"/>',
 home:'<path d="M4 11l8-7 8 7v9h-5.5v-6h-5v6H4z"/>',work:'<path d="M4 8h16v11H4zM9 8V5h6v3M4 13h16"/>',star:'<path d="M12 3.5l2.6 5.5 6 .8-4.4 4.2 1.1 6L12 17.1 6.7 20l1.1-6L3.4 9.8l6-.8z"/>',clock:'<circle cx="12" cy="12" r="8.5"/><path d="M12 7.5V12l3 2"/>',tag:'<path d="M4 4h8l8.5 8.5-8 8L4 12z"/><circle cx="8.5" cy="8.5" r="1.2"/>',help:'<circle cx="12" cy="12" r="8.5"/><path d="M9.5 9.5a2.5 2.5 0 1 1 3.7 2.2c-.8.5-1.2 1-1.2 1.8M12 16.7v.1"/>',globe:'<circle cx="12" cy="12" r="8.5"/><path d="M3.5 12h17M12 3.5c5 5 5 12 0 17-5-5-5-12 0-17z"/>',lock:'<path d="M5.5 11h13v9h-13zM8.5 11V8a3.5 3.5 0 0 1 7 0v3"/>',bin:'<path d="M5 7h14M9.5 7V4.5h5V7M7 7l1 13h8l1-13"/>',cam:'<path d="M4 8h4l1.5-2.5h5L16 8h4v11H4z"/><circle cx="12" cy="13" r="3.3"/>',list:'<path d="M8.5 6.5H20M8.5 12H20M8.5 17.5H20M4 6.5h.1M4 12h.1M4 17.5h.1"/>',cash:'<path d="M3.5 6.5h17v11h-17z"/><circle cx="12" cy="12" r="2.6"/>',go:'<path d="M9 5l7 7-7 7"/>',gift:'<path d="M4 11h16v9H4zM3 7.5h18V11H3zM12 7.5V20M12 7.5C9 7.5 7.5 6.5 7.5 5.2 7.5 3 11 3 12 7.5c1-4.5 4.5-4.5 4.5-2.3 0 1.3-1.5 2.3-4.5 2.3z"/>',user:'<circle cx="12" cy="8" r="4"/><path d="M4.5 20.5c.8-4 3.7-6 7.5-6s6.7 2 7.5 6"/>',plus:'<path d="M12 5v14M5 12h14"/>',search:'<circle cx="11" cy="11" r="6.5"/><path d="M16 16l5 5"/>',me:'<circle cx="12" cy="12" r="6"/><path d="M12 2v4M12 18v4M2 12h4M18 12h4"/>',
 edit:'<path d="M4 20l1-4.5L16.5 4l3.5 3.5L8.5 19z"/>',out:'<path d="M14 4h5v16h-5M10 8l-4 4 4 4M6 12h9"/>',share:'<path d="M12 3v12M7.5 7.5L12 3l4.5 4.5M5 13v7h14v-7"/>'}[n];
 if(n==='wa')return'<svg class="i" viewBox="0 0 24 24" aria-hidden="true"><path fill="currentColor" d="M12 2.3A9.6 9.6 0 0 0 3.7 16.8L2.3 21.7l5-1.3A9.6 9.6 0 1 0 12 2.3zm0 17.5a7.9 7.9 0 0 1-4-1.1l-.3-.2-3 .8.8-2.9-.2-.3A7.9 7.9 0 1 1 12 19.8zm4.4-5.9c-.2-.1-1.4-.7-1.6-.8-.2-.1-.4-.1-.5.1l-.7.9c-.1.2-.3.2-.5.1a6.5 6.5 0 0 1-3.2-2.8c-.2-.4.2-.4.7-1.3.1-.2 0-.3 0-.4l-.7-1.8c-.2-.5-.4-.4-.5-.4h-.5a.9.9 0 0 0-.6.3 2.7 2.7 0 0 0-.8 2c0 1.2.9 2.3 1 2.5.1.2 1.7 2.6 4.2 3.7 1.6.7 2.2.7 3 .6.5-.1 1.4-.6 1.6-1.1.2-.6.2-1 .1-1.1z"/></svg>';
 return'<svg class="i" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">'+(p||'')+'</svg>';};
A.toast=function(m,bad){var b=A.$('#toasts');if(!b){b=D.createElement('div');b.id='toasts';b.setAttribute('role','status');D.body.appendChild(b);}A.$$('.toast',b).forEach(function(x){x.remove();});var e=D.createElement('div');e.className='toast'+(bad?' bad':'');e.textContent=m;b.appendChild(e);requestAnimationFrame(function(){requestAnimationFrame(function(){e.classList.add('in');});});setTimeout(function(){e.classList.remove('in');setTimeout(function(){e.remove();},300);},bad?5200:3400);};
/* run a promise while the button shows its loading, then done, state */
A.busy=function(b,p,ok){if(b){b.classList.add('load');b.disabled=true;}return p.then(function(r){if(b){b.classList.remove('load');b.disabled=false;if(ok!==false){b.classList.add('ok');setTimeout(function(){b.classList.remove('ok');},1600);}}return r;},function(e){if(b){b.classList.remove('load');b.disabled=false;}throw e;});};
A.sheet=function(html,cls,onclose){var w=D.createElement('div'),last=D.activeElement;w.className='sheet '+(cls||'');w.innerHTML='<div class="shade" data-close></div><div class="panel" role="dialog" aria-modal="true" tabindex="-1">'+html+'</div>';D.body.appendChild(w);H.classList.add('locked');A.paint(w);requestAnimationFrame(function(){requestAnimationFrame(function(){w.classList.add('in');A.$('.panel',w).focus({preventScroll:true});});});
 var dead=false;function close(v){if(dead)return;dead=true;w.classList.remove('in');w.dataset.gone=1;D.removeEventListener('keydown',key);if(!A.$$('.sheet').some(function(x){return !x.dataset.gone;}))H.classList.remove('locked');setTimeout(function(){w.remove();},280);if(last&&last.focus)last.focus({preventScroll:true});if(onclose)onclose(v);}
 function key(e){var up=A.$$('.sheet').filter(function(x){return !x.dataset.gone;}).pop();if(up!==w)return;if(e.key==='Escape'){e.stopImmediatePropagation();return close();}if(e.key==='Tab'){var f=A.$$('button,a[href],input,select,textarea',w).filter(function(x){return x.offsetParent&&!x.disabled;});if(!f.length)return;if(e.shiftKey&&(D.activeElement===f[0]||D.activeElement===A.$('.panel',w))){e.preventDefault();f[f.length-1].focus();}else if(!e.shiftKey&&D.activeElement===f[f.length-1]){e.preventDefault();f[0].focus();}}}
 D.addEventListener('keydown',key);A.on(w,'click','[data-close]',function(){close();});return{el:w,close:close};};
A.ask=function(title,yes,no,danger){return new Promise(function(res){var s=A.sheet('<h2>'+A.esc(title)+'</h2><div class="row2"><button class="btn line" data-close><span>'+A.esc(no||A.t('no'))+'</span></button><button class="btn '+(danger?'':'ink')+'" id="yes"><span>'+A.esc(yes)+'</span></button></div>','small',function(v){res(!!v);});A.$('#yes',s.el).onclick=function(){s.close(true);};});};

/* alert sound: a short two-note horn, loops while a driver has an offer open */
var ac;A.unlock=function(){try{ac=ac||new(window.AudioContext||window.webkitAudioContext)();if(ac.state==='suspended')ac.resume();}catch(e){}};
D.addEventListener('pointerdown',A.unlock,{passive:true});
A.horn=function(strong){if(A.app&&A.phone().role!=='customer')return;try{if(navigator.vibrate)navigator.vibrate(strong?[250,90,250]:[120]);}catch(e){}if(!ac||ac.state!=='running')return;var t=ac.currentTime+.02;(strong?[[0,.13],[.19,.26]]:[[0,.16]]).forEach(function(n){[415,523].forEach(function(f){var o=ac.createOscillator(),g=ac.createGain(),l=ac.createBiquadFilter();o.type='sawtooth';o.frequency.value=f;l.type='lowpass';l.frequency.value=1900;g.gain.setValueAtTime(0,t+n[0]);g.gain.linearRampToValueAtTime(strong?.16:.08,t+n[0]+.012);g.gain.setValueAtTime(strong?.16:.08,t+n[0]+n[1]-.03);g.gain.linearRampToValueAtTime(0,t+n[0]+n[1]);o.connect(l);l.connect(g);g.connect(ac.destination);o.start(t+n[0]);o.stop(t+n[0]+n[1]+.02);});});};

/* Ayoub says "Oul yarab" when an order goes through. Loaded early, plays once over the page, a tap closes it. */
var yv;A.yarabLoad=function(tap){if(!yv){yv=D.createElement('video');yv.setAttribute('playsinline','');yv.preload='auto';yv.src='/img/yarab.mp4';}
 if(tap){yv.muted=false;var q=yv.play();yv.pause();if(q)q.catch(function(){});}}; /* iPhones only allow the sound later if the tap itself touched the video */
A.yarab=function(){A.yarabLoad();if(A.$('.yarab'))return;var o=D.createElement('div'),dead=false;o.className='yarab';o.setAttribute('role','status');o.innerHTML='<div></div><b>'+A.esc(A.t('yarab'))+'</b>';A.$('div',o).appendChild(yv);D.body.appendChild(o);
 function end(){if(dead)return;dead=true;clearTimeout(tm);yv.pause();o.classList.add('bye');setTimeout(function(){o.remove();},320);}
 var tm=setTimeout(end,3500);yv.onended=end;o.onclick=end;yv.currentTime=0;yv.muted=false;var q=yv.play();if(q)q.catch(function(){if(dead)return;yv.muted=true;var r=yv.play();if(r)r.catch(end);});};

/* phone notifications */
A.pushState=function(){if(A.app)return A.phone().notif?'on':'ask';var ios=A.ios,app=matchMedia('(display-mode: standalone)').matches||navigator.standalone;
 if(!('serviceWorker'in navigator)||!('PushManager'in window)||!('Notification'in window))return ios&&!app?'install':'none';
 return Notification.permission==='denied'?'blocked':Notification.permission==='granted'?'on':'ask';};
function b64(s){s=(s+'==='.slice((s.length+3)%4)).replace(/-/g,'+').replace(/_/g,'/');var r=atob(s),a=new Uint8Array(r.length);for(var i=0;i<r.length;i++)a[i]=r.charCodeAt(i);return a;}
A.push=function(role,tok){if(A.app)return new Promise(function(ok,no){D.addEventListener('appchange',function f(){D.removeEventListener('appchange',f);if(A.phone().notif)ok();else no({code:'blocked'});});A.app.fix('notif');});var ask=Notification.permission==='granted'?Promise.resolve('granted'):Notification.requestPermission();
 return Promise.resolve(ask).then(function(p){if(p!=='granted')throw{code:'blocked'};return Promise.all([navigator.serviceWorker.register('/sw.js').then(function(){return navigator.serviceWorker.ready;}),A.pub()]);})
 .then(function(x){var rg=x[0],k=x[1].vapid;return rg.pushManager.getSubscription().then(function(s){return s||rg.pushManager.subscribe({userVisibleOnly:true,applicationServerKey:b64(k)});});})
 .catch(function(e){throw e&&e.code&&typeof e.code==='string'?e:{code:'push'};})
 .then(function(s){return A.rpc('ay_push_save',{r:role,tok:tok,sub:s.toJSON(),lang:A.lang});});};
if(!A.app&&'serviceWorker'in navigator&&location.protocol!=='file:')addEventListener('load',function(){navigator.serviceWorker.register('/sw.js').catch(function(){});navigator.serviceWorker.addEventListener('message',function(e){if(e.data&&e.data.ay)D.dispatchEvent(new CustomEvent('push',{detail:e.data}));});});
var pubP;A.pub=function(fresh){if(!pubP||fresh)pubP=A.rpc('ay_public').catch(function(e){pubP=null;throw e;});return pubP;};

/* maps */
var mapP;A.leaflet=function(){return mapP=mapP||new Promise(function(ok,no){var c=D.createElement('link');c.rel='stylesheet';c.href='/vendor/leaflet/leaflet.css';D.head.appendChild(c);var s=D.createElement('script');s.src='/vendor/leaflet/leaflet.js';s.onload=function(){ok(window.L);};s.onerror=function(){mapP=null;no({code:'net'});};D.head.appendChild(s);});};
A.map=function(el,at,z){return A.leaflet().then(function(G){var m=G.map(el,{zoomControl:false,attributionControl:true}).setView(at||[33.8886,35.4955],z||13);m.attributionControl.setPrefix('');G.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png',{maxZoom:19,attribution:'&copy; <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noopener">OpenStreetMap</a>'}).addTo(m);var rm=m.remove;m.remove=function(){m._gone=1;m.stop();return rm.call(m);};setTimeout(function(){if(!m._gone)m.invalidateSize({animate:false});},320);return{m:m,G:G};});};
A.dot=function(G,k,label){return G.divIcon({className:'mk '+k,html:'<b>'+(label||'')+'</b>',iconSize:[34,34],iconAnchor:[17,17]});};
A.glide=function(mk,la,ln){var a=mk.getLatLng(),t0=performance.now();if(Math.abs(a.lat-la)+Math.abs(a.lng-ln)<1e-6)return;cancelAnimationFrame(mk._g);(function f(t){var k=Math.min(1,Math.max(0,(t-t0)/1200));k=k*(2-k);if(!mk._map)return;mk.setLatLng([a.lat+(la-a.lat)*k,a.lng+(ln-a.lng)*k]);if(k<1)mk._g=requestAnimationFrame(f);})(t0);};
A.here=function(){return new Promise(function(ok,no){if(!navigator.geolocation)return no({code:'geo'});navigator.geolocation.getCurrentPosition(function(p){ok([p.coords.latitude,p.coords.longitude]);},function(){no({code:'geo'});},{enableHighAccuracy:true,timeout:12000,maximumAge:20000});});};
var NOM='https://nominatim.openstreetmap.org/';
A.place=function(la,ln){return fetch(NOM+'reverse?format=jsonv2&zoom=17&lat='+la.toFixed(5)+'&lon='+ln.toFixed(5)+'&accept-language='+A.lang).then(function(r){return r.json();}).then(function(j){var a=j.address||{},o=[];[j.name,a.road,a.neighbourhood||a.quarter,a.suburb||a.city_district||a.village||a.town,a.city].forEach(function(x){if(x&&o.indexOf(x)<0&&o.length<3)o.push(x);});return o.join(A.lang==='ar'?'، ':', ');}).catch(function(){return'';});};
A.find=function(q){return fetch(NOM+'search?format=jsonv2&countrycodes=lb&limit=5&q='+encodeURIComponent(q)+'&accept-language='+A.lang).then(function(r){return r.json();});};

A.ft=function(o){return'<bdi>'+A.esc(o.from)+'</bdi> '+(A.lang==='ar'?'←':'→')+' <bdi>'+A.esc(o.to)+'</bdi>';};
A.link=function(o){return'https://www.google.com/maps/dir/?api=1&travelmode=driving&destination='+(o[1]!=null?o[1]+','+o[2]:encodeURIComponent(o[0]+', Lebanon'));};
A.poll=function(fn,fast,slow){var t,run=function(){clearTimeout(t);var p;try{p=fn();}catch(e){p=null;}Promise.resolve(p).catch(function(){}).then(function(){clearTimeout(t);t=setTimeout(run,D.hidden?slow||20000:typeof fast==='function'?fast():fast);});};D.addEventListener('visibilitychange',function(){if(!D.hidden)run();});D.addEventListener('push',run);run();return run;};

/* browsers get the app instead of the ordering pages; iPhones cannot run it, so they order here */
A.getApp=function(el,who){var d=who==='driver';el.innerHTML='<div class="phead dark"><h1>'+A.t(d?'ap_hd':'ap_h')+'</h1></div><div class="wrap">'+A.appCard(d)+'</div>';};
A.appCard=function(d){return'<div class="box"><p>'+A.t(d?'ap_pd':'ap_p')+'</p><a class="btn full shine" href="/app/'+(d?'ayoub-driver':'ayoub-moto')+'.apk" download><span>'+A.t('ap_get')+'</span></a><ol class="how"><li>'+A.t('ap_1')+'</li><li>'+A.t('ap_2')+'</li><li>'+A.t(d?'ap_3d':'ap_3')+'</li></ol><p class="mut">'+A.t('ap_w')+'</p></div>';};

/* scroll reveals and the road strip that rides with your scroll */
A.reveal=function(){var els=A.$$('.rv');if(!('IntersectionObserver'in window)||matchMedia('(prefers-reduced-motion:reduce)').matches){els.forEach(function(e){e.classList.add('in');});return;}var io=new IntersectionObserver(function(es){es.forEach(function(e){if(e.isIntersecting){e.target.classList.add('in');io.unobserve(e.target);}});},{rootMargin:'0px 0px -8% 0px'});els.forEach(function(e){io.observe(e);});};
D.addEventListener('DOMContentLoaded',function(){A.setLang(A.lang,true);A.reveal();A.$$('[data-i]').forEach(function(e){e.innerHTML=A.icon(e.dataset.i);});if(A.app){var lg=A.$('.top .logo');if(lg)lg.href=location.pathname;}requestAnimationFrame(function(){H.classList.add('ready');});});
})();
