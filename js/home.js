(function(){
var A=AY,$=A.$,D=document,info=null;
var red=matchMedia('(prefers-reduced-motion:reduce)').matches;
A.on(D,'click','[data-go]',function(e,b){A.draft({type:b.dataset.go});});
/* iPhones can't run the Android app, so there the button goes to ordering in the browser */
if(A.ios)A.$$('.getapp').forEach(function(a){a.href=a.dataset.ios||'/order';var x=$('[data-t]',a);x.dataset.t=a.dataset.it||'cta';x.textContent=A.t(x.dataset.t);});else A.$$('.iosonly').forEach(function(a){a.hidden=true;});
function fill(){if(!info)return;
 var n=$('#nums');n.innerHTML=info.phones.map(function(p){return'<a class="num" href="tel:'+A.tel(p)+'">'+A.show(p)+'</a>';}).join('');
 A.$$('.callbtn').forEach(function(a){a.href='tel:'+A.tel(info.phones[0]);});$('.tel0').textContent=A.show(info.phones[0]);
 $('#wa1').href=$('#wa2').href=A.wa(info.whatsapp,A.lang==='ar'?'مرحبا، بدي موتو. أنا بـ':'Hi, I need a moto. I\'m at ');
 var l=$('#live');l.hidden=!(info.online>0&&info.open);l.textContent=A.t(info.online===1?'online_1':'online_n',{n:info.online});
 $('#fare').textContent=info.per_km!=null?A.t('price_r',{base:A.money(info.base||0),km:A.money(info.per_km),min:A.money(info.min||info.base||0)}):A.t('price_p');pts();}
function pts(){var s=info,b=$('#pts');b.hidden=!(s.pts_order>0&&s.reward_pts>0&&s.reward_usd>0);if(b.hidden)return;$('#ph').textContent=A.t('h_pts',{k:Math.ceil(s.reward_pts/s.pts_order),usd:A.money(s.reward_usd)});$('#pp').textContent=A.t('h_pts_p',{n:s.pts_order,r:s.reward_pts,usd:A.money(s.reward_usd)});$('#pl').innerHTML=A.lane(s.reward_pts,s);var l=$('#pl .lane');if(red||!('IntersectionObserver'in window))return l.classList.add('go');new IntersectionObserver(function(e,o){if(e[0].isIntersecting){l.classList.add('go');o.disconnect();}},{threshold:.6}).observe(l);}
A.pub().then(function(i){info=i;fill();draw();}).catch(function(){});D.addEventListener('lang',function(){fill();draw();});

/* the ride: road strips and the trip follow the scroll */
var roads=A.$$('.road i'),top=$('.top'),bar=$('#bar'),story=$('#story'),book=$('.go'),rb=$('#rb'),rd=$('#rd'),rp=$('#rp'),bk=$('#bk'),nt=A.$$('.ntf'),len=0,tick=false;
function draw(){var b=$('.trip').getBoundingClientRect(),w=b.width,h=b.height,m=26;var d='M'+m+' '+m+' C'+w*1.1+' '+h*.06+' '+w*.95+' '+h*.42+' '+w*.5+' '+h*.5+' S'+(-w*.1)+' '+h*.92+' '+(w-m)+' '+(h-m);[rb,rd,rp].forEach(function(p){p.setAttribute('d',d);});len=rp.getTotalLength();rp.style.strokeDasharray=len;frame();}
function frame(){tick=false;var y=scrollY,vh=innerHeight;
 top.classList.toggle('up',y>30);
 var r=book.getBoundingClientRect();bar.classList.toggle('in',r.bottom<0&&y+vh<D.body.scrollHeight-90);
 if(!red)roads.forEach(function(i){i.style.transform='translateX('+(-(y*1.25)%150)+'px) skewX(-28deg)';});
 var s=story.getBoundingClientRect(),k=red?1:Math.min(1,Math.max(0,(vh*.35-s.top)/(s.height-vh*.75)));
 if(len){rp.style.strokeDashoffset=len*(1-k);var p=rp.getPointAtLength(len*k);bk.style.transform='translate('+p.x+'px,'+p.y+'px)';}
 nt.forEach(function(n,i){n.classList.toggle('on',k>[.1,.47,.86][i]);});}
addEventListener('scroll',function(){if(!tick){tick=true;requestAnimationFrame(frame);}},{passive:true});addEventListener('resize',draw);addEventListener('load',draw);draw();
})();
