/* customer account: sign up, sign in, points progress. Used by the order page and the points page */
(function(){var A=AY,$=A.$,E=A.esc,t=A.t;
A.cus=A.store('cus');
/* the last known profile paints at once, then the fresh one replaces it */
A.me0=function(){return A.cus?A.store('me0'):null;};
A.mine=function(){return A.rpc('ay_me',{tok:A.cus}).then(function(m){A.store('me0',m);return m;}).catch(function(e){if(e.code==='auth'){A.cus=null;A.store('cus',null);A.store('me0',null);}throw e;});};
A.signout=function(){var k=A.cus;A.cus=null;A.store('cus',null);A.store('order',null);A.store('me0',null);return A.rpc('ay_logout',{tok:k}).catch(function(){});};
/* the sign up / sign in screen; done() runs once he is in */
A.gate=function(el,done){if(A.web){A.getApp(el);return function(){A.getApp(el);};}var up=!A.store('had'),v={};
 function draw(){el.innerHTML='<div class="phead dark"><h1>'+t(up?'g_h':'g_h2')+'</h1></div><div class="wrap"><form class="box" id="gf" novalidate><div class="seg '+(up?'':'two')+'" id="gs"><button type="button" data-g="1" aria-pressed="'+up+'">'+t('g_new')+'</button><button type="button" data-g="0" aria-pressed="'+!up+'">'+t('g_have')+'</button></div><p id="gp">'+t(up?'g_p':'g_p2')+'</p>'+
  (up?'<label class="fld"><span>'+t('name')+'</span><input class="inp" id="g_name" autocomplete="name" maxlength="60" value="'+E(v.name)+'"></label>':'')+
  '<label class="fld"><span>'+t('phone')+'</span><input class="inp" id="g_phone" type="tel" dir="ltr" autocomplete="'+(up?'tel':'username')+'" maxlength="20" placeholder="70 123 456" value="'+E(v.phone)+'"></label>'+
  '<label class="fld"><span>'+t('pass')+(up?' <small>'+t('g_six')+'</small>':'')+'</span><span class="eye"><input class="inp" id="g_pass" type="password" dir="ltr" autocomplete="'+(up?'new':'current')+'-password" maxlength="72"><button type="button" class="ib" id="ge" aria-pressed="false">'+t('show')+'</button></span></label>'+
  '<p class="msg" id="ger" role="alert" hidden></p><button class="btn full" id="gb"><span>'+t(up?'g_make':'signin')+'</span></button>'+(up?'':'<p style="text-align:center"><a class="txt" id="gw" target="_blank" rel="noopener" href="#">'+t('g_forgot')+'</a></p>')+'</form></div>';
  if(!up)A.pub().then(function(i){var w=$('#gw');if(w)w.href=A.wa(i.whatsapp,t('g_forgot_m'));}).catch(function(){$('#gw').href='https://wa.me/96176915789';});
  $('#gs').onclick=function(e){var b=e.target.closest('[data-g]');if(!b||(b.dataset.g==='1')===up)return;keep();up=!up;$('#gs').classList.toggle('two',!up);setTimeout(draw,240);};
  $('#ge').onclick=function(){var i=$('#g_pass'),s=i.type==='password';i.type=s?'text':'password';this.setAttribute('aria-pressed',s);this.textContent=t(s?'hide':'show');};
  $('#gf').onsubmit=function(e){e.preventDefault();keep();var er=$('#ger'),p=$('#g_pass').value;er.hidden=true;
   if(up&&(v.name||'').trim().length<2)return bad('name','name');if(A.digits(v.phone).length<7)return bad('phone','phone');if(up?p.length<6:!p)return bad(up?'pass':'wrong','pass');
   A.busy($('#gb'),up?A.rpc('ay_signup',{name:v.name,phone:v.phone,pass:p,lang:A.lang}):A.rpc('ay_login',{r:'customer',phone:v.phone,pass:p}),false).then(function(r){if(r.error)throw{code:r.error};A.cus=r.tok;A.store('cus',r.tok);A.store('had',1);done(up);}).catch(function(x){bad(x.code,{phone:'phone',name:'name',pass:'pass',exists:'phone',wrong:'pass'}[x.code]);});};}
 function keep(){if($('#g_name'))v.name=$('#g_name').value;v.phone=$('#g_phone').value;}
 function bad(c,id){var e=$('#ger');e.textContent=A.err({code:c});e.hidden=false;var i=id&&$('#g_'+id);if(i){i.classList.remove('bad');void i.offsetWidth;i.classList.add('bad');i.focus();}}
 draw();return draw;};
/* lane marks: one per order until the next reward */
A.lane=function(p,s){if(!s||!(s.pts_order>0)||!(s.reward_pts>0))return'';var n=Math.ceil(s.reward_pts/s.pts_order),got=Math.min(n,Math.floor(p%s.reward_pts/s.pts_order));if(p>=s.reward_pts)got=n;if(n>15){var k=got/n;return'<div class="lane one" aria-hidden="true"><i style="--k:'+k+'"></i></div>';}var o='';for(var i=0;i<n;i++)o+='<i class="'+(i<got?'y':'')+'" style="--n:'+i+'"></i>';return'<div class="lane" aria-hidden="true">'+o+'</div>';};
A.again=function(o){A.draft({type:o.type,from:o.from,to:o.to,fp:o.fla?[o.fla,o.fln]:null,tp:o.tla?[o.tla,o.tln]:null,item:o.item||''});location.href='/order#new';};
/* tell the office about a problem, with or without an order */
A.help=function(o){var tp=null,s=A.sheet('<h2>'+t('h_q')+'</h2>'+(o?'<p class="mut" style="margin:-8px 0 14px">'+t('order_n',{n:o.no})+'</p>':'')+'<div class="tags">'+(o?['lost','price','driver','late','other']:['app','lost','price','other']).map(function(k){return'<button type="button" data-tp="'+k+'" aria-pressed="false">'+t('h_'+k)+'</button>';}).join('')+'</div><label class="fld" style="margin-top:16px"><span>'+t('h_txt')+'</span><textarea class="inp" maxlength="600"></textarea></label><p class="msg" role="alert" hidden></p><button class="btn full" id="hs" style="margin-top:16px"><span>'+t('r_send_h')+'</span></button>');
 A.on(s.el,'click','[data-tp]',function(e,b){tp=b.dataset.tp;A.$$('[data-tp]',s.el).forEach(function(x){x.setAttribute('aria-pressed',x===b);});});
 $('#hs',s.el).onclick=function(){var m=$('.msg',s.el),x=$('textarea',s.el).value;m.hidden=true;if(!tp||x.trim().length<3){m.textContent=A.err({code:tp?'txt':'topic'});m.hidden=false;return;}A.busy(this,A.rpc('ay_report',{tok:A.cus,t:o?o.token:null,topic:tp,txt:x}),false).then(function(){s.close();A.toast(t('h_ty'));}).catch(function(e){m.textContent=A.err(e);m.hidden=false;});};};
A.draft=function(d){try{sessionStorage.setItem('ay.draft',JSON.stringify(d));}catch(e){}};
})();
