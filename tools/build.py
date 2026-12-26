#!/usr/bin/env python3
"""Builds the four pages. Run: python3 tools/build.py  (bump V after changing css or js)"""
import json,os
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); V=5
SITE='https://ayoubmoto.vercel.app'
w=json.load(open(R+'/tools/word.json'))
def logo(b='#fff',m='#0d0c0d',s=None): return f'<svg viewBox="10 20 1100 278" role="img" aria-label="Ayoub Moto"><path fill="{b}" d="{"".join(w["w"])}"/><path fill="{m}" d="{"".join(w["r"])}"/><path fill="{s or m}" d="{"".join(w["s"])}"/></svg>'
def page(path,key,title,desc,body,scripts,man='m',cls='',index=True,extra=''):
    icon={'m':'icon','driver':'driver','admin':'admin'}[man]; mf={'m':'site','driver':'driver','admin':'admin'}[man]
    h=f'''<!doctype html>
<html lang="en" dir="ltr"><head><meta charset="utf-8">
<script>try{{if(JSON.parse(localStorage.getItem('ay.lang'))==='ar'){{document.documentElement.lang='ar';document.documentElement.dir='rtl'}}}}catch(e){{}}</script>
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<title>{title}</title><meta name="description" content="{desc}">
{'' if index else '<meta name="robots" content="noindex">'}
<meta name="theme-color" content="{'#dc1a1f' if man=='m' else '#0d0c0d'}">
<link rel="icon" href="/img/icon.svg" type="image/svg+xml"><link rel="apple-touch-icon" href="/img/{icon}-180.png"><link rel="manifest" href="/m/{mf}.webmanifest">
<meta name="mobile-web-app-capable" content="yes"><meta name="apple-mobile-web-app-capable" content="yes"><meta name="apple-mobile-web-app-title" content="{'Ayoub Moto' if man=='m' else 'Ayoub '+man.title()}"><meta name="apple-mobile-web-app-status-bar-style" content="black">
<meta property="og:title" content="{title}"><meta property="og:description" content="{desc}"><meta property="og:image" content="{SITE}/img/og.jpg"><meta property="og:type" content="website"><meta name="twitter:card" content="summary_large_image">
<link rel="preload" href="/fonts/kanit-latin-900-italic.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="/css/site.css?v={V}">{extra}{'<link rel="expect" href="#rdy" blocking="render">' if 'class="dock' in body else ''}
</head><body class="{cls}" data-title="title_{key}">
<a class="skip" href="#main" data-t="skip">Skip to content</a>
{body}
<script src="/js/words.js?v={V}"></script><script src="/js/core.js?v={V}"></script>{''.join(f'<script src="/js/{s}.js?v={V}"></script>' for s in scripts)}
<i id="rdy" hidden></i>{'<script defer src="/_vercel/insights/script.js"></script>' if index else ''}
</body></html>'''
    d=os.path.join(R,path); os.makedirs(d,exist_ok=True); open(os.path.join(d,'index.html'),'w').write('\n'.join(l for l in h.split('\n') if l.strip())+'\n')
def T(k,tag='span',c=''): return f'<{tag}{f" class={chr(34)}{c}{chr(34)}" if c else ""} data-t="{k}">{EN[k]}</{tag}>'
# English text comes from words.js so the page reads right before scripts run
import re
src=open(R+'/js/words.js').read(); EN={}
for m in re.finditer(r"(\w+):\['((?:[^'\\]|\\.)*)'",src): EN[m[1]]=m[2].replace("\\'","'")
def top(cls='',home='/'): return f'<header class="top dark {cls}"><a class="logo" href="{home}">{logo(m="#dc1a1f" if "k" in cls.split() else "#0d0c0d")}</a><button class="lang" lang="ar">عربي</button>'
ICO=dict(re.findall(r"(\w+):'(<[^']+>)'",open(R+'/js/core.js').read()))
def svg(k): return f'<svg class="i" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">{ICO[k]}</svg>'
def dock(on): return '<nav class="dock dark">'+''.join(f'<a href="{h}"{" aria-current=page" if k==on else ""}>{"<b></b>" if k==on else ""}{svg(i)}{T(k)}</a>' for k,h,i in (('nav_order','/order','home'),('nav_orders','/orders','list'),('nav_points','/account','gift'),('nav_me','/profile','user')))+'</nav>'
def btn(k,href=None,c='',i='',at=''):
    ic=f'<span data-i="{i}"></span>' if i else ''
    return (f'<a class="btn {c}" href="{href}" {at}>' if href else f'<button class="btn {c}" {at}>')+ic+T(k)+('</a>' if href else '</button>')

home=top()+f'''<a class="ib iosonly" href="/profile" data-al="nav_me" data-i="user" aria-label="Profile"></a><a class="ib callbtn" href="tel:+96176915789" data-al="call" data-i="phone" aria-label="Call"></a></header>
<main id="main">
<section class="hero dark">
 <div class="streaks" aria-hidden="true"><i></i><i></i><i></i></div>
 <h1>{T('h1a')}{T('h1b','span','b')}</h1>
 {T('sub','p','sub')}
 <div class="go">{btn('install','/app','white shine getapp')}<a class="txt callbtn" href="tel:+96176915789"><span data-i="phone"></span><bdi class="tel0">76 915 789</bdi></a></div>
 <p class="live" id="live" hidden></p>
 <img class="man" src="/img/ayoub.webp" srcset="/img/ayoub-900.webp 900w,/img/ayoub.webp 1440w" sizes="(min-width:960px) 820px, 116vw" width="1440" height="951" alt="Ayoub, from the Ayoub Moto logo" fetchpriority="high">
</section>
<div class="road" aria-hidden="true"><i></i></div>
<section class="sec"><h2 class="rv" data-t="two_h">{EN['two_h']}</h2>
 <div class="duo">
  <article class="way red dark rv">{T('ride','h3')}{T('ride_p','p')}<ul><li><span data-i="check"></span>{T('ride_1')}</li><li><span data-i="check"></span>{T('ride_2')}</li></ul>{btn('install','/app','white getapp',at='data-go="ride"')}</article>
  <article class="way dark rv" style="--n:1">{T('delivery','h3')}{T('del_p','p')}<ul><li><span data-i="check"></span>{T('del_1')}</li><li><span data-i="check"></span>{T('del_2')}</li></ul>{btn('install','/app','getapp',at='data-go="delivery" data-it="send_it"')}</article>
 </div></section>
<section class="story" id="story"><div class="stick"><div>{T('story_h','h2')}{T('story_p','p','l')}</div>
 <div class="trip"><svg aria-hidden="true"><path id="rb" fill="none" stroke="#2c292c" stroke-width="26" stroke-linecap="round"/><path id="rd" fill="none" stroke="#fff" stroke-width="3" stroke-dasharray="14 14" opacity=".5"/><path id="rp" fill="none" stroke="#dc1a1f" stroke-width="26" stroke-linecap="round"/></svg><div class="bk" id="bk" aria-hidden="true"></div>
 {''.join(f'<div class="ntf n{i}"><img src="/img/icon-192.png" alt="" width="42" height="42" loading="lazy"><b data-t="n{i}t">{EN[f"n{i}t"]}</b><span data-t="n{i}b">{EN[f"n{i}b"]}</span></div>' for i in (1,2,3))}</div></div></section>
<section class="sec ptsec" id="pts" hidden><div><h2 id="ph"></h2><p id="pp"></p></div><div id="pl"></div><p>{btn('install','/app','getapp',at='data-ios="/account" data-it="h_pts_b"')}</p></section>
<section class="sec cost"><h2 class="rv" data-t="price_h">{EN['price_h']}</h2><p class="rv" id="fare">{EN['price_p']}</p>{T('price_c','p','c rv')}</section>
<section class="ring dark">{T('call_h','h2','rv')}{T('call_p','p','rv')}<div class="nums" id="nums"><a class="num rv" href="tel:+96176915789">76 915 789</a><a class="num rv" style="--n:1" href="tel:+96176190906">76 190 906</a></div>{btn('whatsapp','https://wa.me/96176915789','ink rv','wa','id="wa1" target="_blank" rel="noopener"')}</section>
<div class="road" aria-hidden="true"><i></i></div>
<section class="sec faq">{T('faq_h','h2','rv')}<div class="q rv">{''.join(f'<details><summary>{T(f"f{i}q")}<span data-i="plus"></span></summary>{T(f"f{i}a","p")}</details>' for i in range(1,6))}<p style="margin-top:28px">{btn('install','/app','getapp')}</p></div></section>
</main>
<footer class="foot dark"><div class="logo">{logo(m="#dc1a1f")}</div><nav><a class="txt" href="/app" data-t="install">Install the app</a><a class="txt iosonly" href="/profile" data-t="nav_me">Profile</a><a class="txt" href="/driver" data-t="foot_d">Drivers sign in here</a></nav><small><a href="https://yalawebsite.com" target="_blank" rel="noopener" data-t="foot_by">Website by Yalla Website</a></small></footer>
<div class="bar dark" id="bar">{btn('install','/app','getapp')}<a class="ib" id="wa2" href="https://wa.me/96176915789" target="_blank" rel="noopener" aria-label="WhatsApp" data-i="wa"></a></div>'''
ld=json.dumps({"@context":"https://schema.org","@type":"TaxiService","name":"Ayoub Moto","description":"Moto taxi and delivery in Lebanon","telephone":["+96176915789","+96176190906"],"url":SITE,"image":SITE+"/img/og.jpg","areaServed":"Lebanon"})
page('','home','Ayoub Moto | Moto taxi and delivery','Order a moto taxi or send a delivery in Lebanon, then follow the driver on the map. Call 76 915 789.',home,['me','home'],extra=f'<script type="application/ld+json">{ld}</script>')

page('order','order','Order a moto | Ayoub Moto','Tell us where you are and where you are going. Follow the driver on the map until he reaches you.',top('k')+'<a class="ib callbtn" href="tel:+96176915789" data-al="call" data-i="phone" aria-label="Call"></a></header>'+dock('nav_order')+'<main id="main"></main>',['me','pick','order'])
page('account','account','My points | Ayoub Moto','Your Ayoub Moto points and orders.',top('k')+'<a class="ib callbtn" href="tel:+96176915789" data-al="call" data-i="phone" aria-label="Call"></a></header>'+dock('nav_points')+'<main id="main"></main>',['me','account'],index=False)
CALL='<a class="ib callbtn" href="tel:+96176915789" data-al="call" data-i="phone" aria-label="Call"></a></header>'
page('orders','orders','My orders | Ayoub Moto','Your Ayoub Moto rides and deliveries.',top('k')+CALL+dock('nav_orders')+'<main id="main"></main>',['me','orders'],index=False)
page('profile','profile','Profile | Ayoub Moto','Your Ayoub Moto profile, places and settings.',top('k')+CALL+dock('nav_me')+'<main id="main"></main>',['me','pick','profile'],index=False)
import segno
qr=segno.make(SITE+'/app',error='m').svg_inline(scale=1,border=2,dark='#0d0c0d',light='#fff',omitsize=True)
page('app','app','Install the app | Ayoub Moto','Install the Ayoub Moto app on your Android phone to order a moto taxi or a delivery.',top()+'<a class="ib callbtn" href="tel:+96176915789" data-al="call" data-i="phone" aria-label="Call"></a></header><main id="main"></main><template id="qr">'+qr+'</template>',['app'])
page('driver','driver','Driver | Ayoub Moto','Ayoub Moto drivers',top('k','/driver')+'</header><nav class="dock dark" id="dk" hidden></nav><main id="main"></main>',['driver'],'driver','app',False)
page('admin','admin','Admin | Ayoub Moto','Ayoub Moto admin',top('k','/admin')+f'<button class="ib" id="out" data-al="signout" aria-label="Sign out" data-i="out" hidden></button></header><main id="main"></main>',['admin'],'admin','app',False)

os.makedirs(R+'/m',exist_ok=True)
for f,n,s,u,i,c in (('site','Ayoub Moto','Ayoub Moto','/order','icon','#dc1a1f'),('driver','Ayoub Moto Driver','Ayoub Driver','/driver','driver','#0d0c0d'),('admin','Ayoub Moto Admin','Ayoub Admin','/admin','admin','#0d0c0d')):
    json.dump({"id":u,"name":n,"short_name":s,"start_url":u,"scope":"/","display":"standalone","background_color":c,"theme_color":c,"icons":[{"src":f"/img/{i}-{z}.png","sizes":f"{z}x{z}","type":"image/png","purpose":p} for z in (192,512) for p in ("any","maskable")]},open(f'{R}/m/{f}.webmanifest','w'),indent=1)
print('built v',V)
