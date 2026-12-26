import {PGlite} from '@electric-sql/pglite'; import {pgcrypto} from '@electric-sql/pglite/contrib/pgcrypto'; import http from 'http'; import fs from 'fs'; import path from 'path';
const db=new PGlite({extensions:{pgcrypto}});
await db.exec(`create role anon; create role authenticated; create role service_role; create schema extensions; create extension pgcrypto with schema extensions; create schema net; create table net.sent(at timestamptz default now(), body jsonb);
create function net.http_post(url text, body jsonb, params jsonb default '{}', headers jsonb default '{}') returns bigint language plpgsql as $$ begin insert into net.sent(body) values(body); return 1; end $$;`);
await db.exec(fs.readFileSync('schema.sql','utf8'));
await db.exec(`update ay.settings set admin_hash=extensions.crypt('test-pass-1',extensions.gen_salt('bf',6)); insert into ay.keys values('vapid_pub','BIi-zAI6k57RFG0IcLiV4rpDOnLid5nAG64FvSPIwOEVrgl1UXpBR1mdAl4XXuKVkT5OMSRKoyAvKMaNQqDdqCc');`);
const R=process.env.SITE||'/home/claude/ayoubmoto',MT={html:'text/html; charset=utf-8',js:'text/javascript',css:'text/css',svg:'image/svg+xml',png:'image/png',webp:'image/webp',jpg:'image/jpeg',woff2:'font/woff2',webmanifest:'application/manifest+json'};
let chain=Promise.resolve();
http.createServer((q,s)=>{const cors={'access-control-allow-origin':'*','access-control-allow-headers':'*'};
 if(q.method==='OPTIONS'){s.writeHead(200,cors);return s.end();}
 if(q.method==='POST'){let b='';q.on('data',d=>b+=d);q.on('end',()=>{chain=chain.then(async()=>{try{
   if(q.url==='/sql'){const r=await db.query(b);s.writeHead(200,cors);return s.end(JSON.stringify(r.rows));}
   const fn=q.url.split('/').pop(),a=JSON.parse(b||'{}'),k=Object.keys(a);if(!/^ay_\w+$/.test(fn))throw 1;
   const r=await db.query(`select public.${fn}(${k.map((x,i)=>`"${x}" := $${i+1}`).join(',')}) as r`,k.map(x=>a[x]!==null&&typeof a[x]==='object'&&!Array.isArray(a[x])?JSON.stringify(a[x]):a[x]));
   s.writeHead(200,{...cors,'content-type':'application/json'});s.end(JSON.stringify(r.rows[0].r));
  }catch(e){s.writeHead(400,{...cors,'content-type':'application/json'});s.end(JSON.stringify({code:e.code,message:e.message}));if(e.code!=='P0001')console.log(q.url,e.code,e.message);}});});return;}
 let p=decodeURIComponent(q.url.split('?')[0]);let f=path.join(R,p);if(fs.existsSync(f)&&fs.statSync(f).isDirectory())f=path.join(f,'index.html');
 if(!fs.existsSync(f)){s.writeHead(404);return s.end('404 '+p);}s.writeHead(200,{'content-type':MT[f.split('.').pop()]||'text/plain'});let d=fs.readFileSync(f);if(f.endsWith('core.js')&&process.env.SITE)d=String(d).replace('https://uzlgaitfdvprzfphberr.supabase.co','http://localhost:8799');s.end(d);
}).listen(8799,()=>console.log('up'));
