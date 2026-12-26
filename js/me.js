/* customer account: sign up, sign in, points progress. Used by the order page and the points page */
(function(){var A=AY,$=A.$,E=A.esc,t=A.t;
A.cus=A.store('cus');
A.mine=function(){return A.rpc('ay_me',{tok:A.cus}).catch(function(e){if(e.code==='auth'){A.cus=null;A.store('cus',null);}throw e;});};
A.signout=function(){var k=A.cus;A.cus=null;A.store('cus',null);A.store('order',null);return A.rpc('ay_logout',{tok:k}).catch(function(){});};
/* the sign up / sign in screen; done() runs once he is in */
A.gate=function(el,done){var up=!A.store('had'),v={};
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
A.draft=function(d){try{sessionStorage.setItem('ay.draft',JSON.stringify(d));}catch(e){}};
})();
