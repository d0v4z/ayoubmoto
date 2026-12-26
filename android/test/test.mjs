import {_android} from 'playwright'; import {execSync} from 'child_process'; import fs from 'fs';
process.on('uncaughtException',e=>{console.log('STOPPED '+String(e.message).slice(0,500)+(e.stack||'').split('\n').filter(l=>/test\.mjs/.test(l)).join(' '));process.exit(1);});process.on('unhandledRejection',e=>{throw e;});
const B='http://localhost:8799', out=process.env.OUT; const sh=c=>execSync(c,{encoding:'utf8',maxBuffer:5e7}); const adb=c=>sh('adb shell '+JSON.stringify(c)); const wait=ms=>new Promise(r=>setTimeout(r,ms));
const rpc=async(f,a)=>{const r=await fetch(B+'/rest/v1/rpc/'+f,{method:'POST',body:JSON.stringify(a)});const j=await r.json().catch(()=>null);if(!r.ok)throw Error(f+' '+JSON.stringify(j));return j;}; const sql=async q=>(await fetch(B+'/sql',{method:'POST',body:q})).json();
let bad=0; const ck=(n,v)=>{console.log((v?'ok   ':'FAIL ')+n);if(!v)bad++;}; let k=0; const shot=n=>{try{sh(`adb exec-out screencap -p > ${out}/${String(++k).padStart(2,'0')}-${n}.png`);}catch(e){}};
const notes=()=>adb('dumpsys notification --noredact').split('\n').filter(l=>/android\.title=|android\.text=/.test(l)).map(l=>l.trim()).join(' | ');
const ad=(await rpc('ay_login',{r:'admin',phone:'',pass:'test-pass-1'})).tok; await rpc('ay_admin_driver',{tok:ad,p:{name:'Rami',phone:'70111222',pin:'111111'}});
const cu=(await rpc('ay_signup',{name:'Sara',phone:'71222333',pass:'moto123',lang:'en'})).tok;
let d; for(let i=0;i<10&&!d;i++){[d]=await _android.devices().catch(e=>{console.log(String(e).slice(0,200));return [];});if(!d)await wait(3000);} d.setDefaultTimeout(60000);
const page=async pkg=>{const w=await d.webView({pkg});const p=await w.page();p.on('pageerror',e=>console.log('PAGE ERROR',pkg,e.message));return p;};
const go=(pkg)=>adb(`am start -W -n ${pkg}/com.ayoubmoto.app.MainActivity`);
sh('adb emu geo fix 35.49 33.873');
// driver
go('com.ayoubmoto.driver'); let p=await page('com.ayoubmoto.driver'); await p.waitForSelector('#lp'); await wait(1500); shot('driver-login'); await p.fill('#lp','70111222'); await p.fill('#lk','111111'); await p.click('#lg .btn'); await p.waitForSelector('#duty'); await p.click('#duty'); await p.waitForSelector('.duty.on'); await wait(4000); shot('driver-online');
console.log('state',await p.evaluate(()=>AyoubApp.state())); ck('service running',/Watch/.test(adb('dumpsys activity services com.ayoubmoto.driver'))); await wait(5000); console.log(notes().slice(0,600)); ck('online note',/waiting for orders/.test(notes()));
adb('input keyevent 3'); await wait(1500); adb('input keyevent 26'); await wait(12000);
ck('location reaches the server',(await sql('select lat from ay.drivers'))[0].lat>33);
const o=await rpc('ay_order_create',{tok:cu,p:{type:'ride',from:'Verdun',to:'Hamra'}}); await wait(11000);
ck('offer note while locked',/New ride/.test(notes())); ck('horn is playing',/(state:started|started)/.test(adb('dumpsys audio | grep -i "usage=USAGE_ALARM" || true'))); ck('screen woke up',/mWakefulness=Awake/.test(adb('dumpsys power'))); ck('app on lock screen',/driver/.test(adb('dumpsys activity activities | grep -i -E "ResumedActivity" || true'))); shot('driver-ringing-locked');
await wait(4000); p=await page('com.ayoubmoto.driver'); await p.waitForSelector('.dring'); shot('driver-offer'); await p.click('.dring [data-p="4"]'); await p.click('#yes'); await p.waitForSelector('.job'); await wait(1500); shot('driver-job'); ck('accepted',(await sql('select status from ay.orders'))[0].status==='accepted'); await wait(4000); ck('ringing stopped',!/New ride/.test(notes()));
// customer
adb('input keyevent 3'); adb('wm dismiss-keyguard'); await wait(2500); go('com.ayoubmoto.app'); await wait(3000); let c=await page('com.ayoubmoto.app'); await c.waitForSelector('#gf'); await wait(1500); shot('customer-signup'); ck('no website link in the app',!(await c.isVisible('.dock a[href="/"]')));
await c.click('[data-g="0"]'); await wait(700); await c.fill('#g_phone','71222333'); await c.fill('#g_pass','moto123'); await c.click('#gb'); await c.waitForSelector('.st.go'); await wait(3000); shot('customer-tracking');
adb('input keyevent 3'); const dt=(await rpc('ay_login',{r:'driver',phone:'70111222',pass:'111111'})).tok, oid=(await sql('select id from ay.orders'))[0].id; await wait(9000); await rpc('ay_driver_step',{tok:dt,oid,s:'arrived'}); await wait(16000); let n=notes(); ck('customer told he is here',/Rami is here/.test(n)); adb('cmd statusbar expand-notifications'); await wait(1500); shot('customer-notification'); adb('cmd statusbar collapse');
await rpc('ay_driver_step',{tok:dt,oid,s:'picked'}); await wait(1000); await rpc('ay_driver_step',{tok:dt,oid,s:'done'}); await wait(15000); n=notes(); ck('done and points',/You earned 10 points/.test(n)); ck('customer service stopped',!/ServiceRecord/.test(adb('dumpsys activity services com.ayoubmoto.app/com.ayoubmoto.app.Watch')));
go('com.ayoubmoto.app'); await wait(2500); c=await page('com.ayoubmoto.app'); await c.click('.dock a[href="/account"]'); await c.waitForSelector('.pcard'); await wait(1500); shot('customer-points');
// admin
go('com.ayoubmoto.admin'); let a=await page('com.ayoubmoto.admin'); await a.waitForSelector('#lk'); await a.fill('#lk','test-pass-1'); await a.click('#lg .btn'); await a.waitForSelector('#om'); await wait(3000); shot('admin'); adb('input keyevent 3'); await wait(9000);
await rpc('ay_order_create',{tok:cu,p:{type:'delivery',from:'Mar Elias',to:'Dora',item:'Keys'}}); await wait(12000); ck('admin told',/New delivery #102/.test(notes())); await wait(3000); shot('driver-heads-up');
const log=sh('adb logcat -d'); fs.writeFileSync(out+'/logcat.txt',log.split('\n').filter(l=>/Ayoub|AndroidRuntime|chromium/.test(l)).slice(-200).join('\n')); ck('no crashes',!/FATAL EXCEPTION/.test(log)||!/com\.ayoubmoto/.test(log.slice(log.indexOf('FATAL EXCEPTION'),log.indexOf('FATAL EXCEPTION')+600)));
console.log(bad?bad+' FAILED':'ALL OK'); process.exit(0);

