(function(){
var A=AY,$=A.$,D=document,kind='ride',info=null;
var red=matchMedia('(prefers-reduced-motion:reduce)').matches;
function setKind(k){kind=k;A.$$('#kind button').forEach(function(b){b.setAttribute('aria-pressed',b.dataset.k===k);});$('#kind').classList.toggle('two',k==='delivery');$('#lf').dataset.t=k==='ride'?'q_from':'q_pick';$('#lt').dataset.t=k==='ride'?'q_to':'q_drop';A.paint($('#book'));}
A.on($('#kind'),'click','button',function(e,b){setKind(b.dataset.k);});
function draft(k){try{sessionStorage.setItem('ay.draft',JSON.stringify({type:k,from:k===kind?$('#bf').value.trim():'',to:k===kind?$('#bt').value.trim():''}));}catch(e){}}
$('#book').addEventListener('submit',function(e){e.preventDefault();draft(kind);$('#book .btn').classList.add('load');location.href='/order';});
A.on(D,'click','[data-go]',function(e,b){draft(b.dataset.go);});
function fill(){if(!info)return;
 var n=$('#nums');n.innerHTML=info.phones.map(function(p){return'<a class="num" href="tel:'+A.tel(p)+'">'+A.show(p)+'</a>';}).join('');
 A.$$('.callbtn').forEach(function(a){a.href='tel:'+A.tel(info.phones[0]);});$('.tel0').textContent=A.show(info.phones[0]);
 $('#wa1').href=$('#wa2').href=A.wa(info.whatsapp,A.lang==='ar'?'مرحبا، بدي موتو. أنا بـ':'Hi, I need a moto. I\'m at ');
 var l=$('#live');l.hidden=!(info.online>0&&info.open);l.textContent=A.t(info.online===1?'online_1':'online_n',{n:info.online});
 $('#fare').textContent=info.per_km!=null?A.t('price_r',{base:A.money(info.base||0),km:A.money(info.per_km),min:A.money(info.min||info.base||0)}):A.t('price_p');}
A.pub().then(function(i){info=i;fill();}).catch(function(){});D.addEventListener('lang',function(){fill();draw();});

/* the ride: road strips and the trip follow the scroll */
var roads=A.$$('.road i'),top=$('.top'),bar=$('#bar'),story=$('#story'),book=$('#book'),rb=$('#rb'),rd=$('#rd'),rp=$('#rp'),bk=$('#bk'),nt=A.$$('.ntf'),len=0,tick=false;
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
