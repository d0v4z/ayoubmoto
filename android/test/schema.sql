create schema if not exists ay;
revoke all on schema ay from public, anon, authenticated;

create table ay.settings(id int primary key default 1 check(id=1), v jsonb not null, admin_hash text not null);
create table ay.keys(k text primary key, v text not null);
create table ay.drivers(
  id uuid primary key default gen_random_uuid(), name text not null, phone text not null unique, pin_hash text not null,
  active boolean not null default true, online boolean not null default false,
  last_seen timestamptz, lat double precision, lng double precision, loc_at timestamptz,
  last_job timestamptz, created_at timestamptz not null default now());
create sequence ay.order_no start 101;
create table ay.orders(
  id uuid primary key default gen_random_uuid(), no int not null default nextval('ay.order_no'), token uuid not null unique default gen_random_uuid(),
  type text not null check(type in('ride','delivery')), name text not null, phone text not null, lang text not null default 'en',
  from_text text not null, from_lat double precision, from_lng double precision,
  to_text text not null, to_lat double precision, to_lng double precision,
  item text, to_name text, to_phone text, note text, at timestamptz, km numeric,
  price numeric, price_by text, status text not null default 'new' check(status in('new','offered','accepted','arrived','picked','done','cancelled')),
  driver_id uuid references ay.drivers(id), offer_to uuid references ay.drivers(id), offer_until timestamptz, manual boolean not null default false,
  alerted boolean not null default false, source text not null default 'web',
  created_at timestamptz not null default now(), accepted_at timestamptz, arrived_at timestamptz, picked_at timestamptz, done_at timestamptz,
  cancelled_at timestamptz, cancel_by text);
create index on ay.orders(status); create index on ay.orders(created_at); create index on ay.orders(driver_id); create index on ay.orders(offer_to);
create table ay.offers(id bigserial primary key, order_id uuid not null references ay.orders(id) on delete cascade, driver_id uuid not null references ay.drivers(id) on delete cascade, at timestamptz not null default now(), result text);
create index on ay.offers(order_id, driver_id); create index on ay.offers(driver_id);
create table ay.sessions(hash text primary key, role text not null, driver_id uuid references ay.drivers(id) on delete cascade, expires timestamptz not null);
create index on ay.sessions(driver_id);
create table ay.subs(id bigserial primary key, endpoint text not null, p256dh text not null, auth text not null, role text not null, driver_id uuid references ay.drivers(id) on delete cascade, order_id uuid references ay.orders(id) on delete cascade, lang text not null default 'en', at timestamptz not null default now(), unique(endpoint, role));
create index on ay.subs(role); create index on ay.subs(driver_id); create index on ay.subs(order_id);
create table ay.hits(who text not null, at timestamptz not null default now());
create index on ay.hits(who, at);
create table ay.fails(who text primary key, n int not null default 0, until timestamptz);
do $$ declare t text; begin foreach t in array array['settings','keys','drivers','orders','offers','sessions','subs','hits','fails'] loop execute format('alter table ay.%I enable row level security', t); end loop; end $$;

insert into ay.keys values('hook', encode(extensions.gen_random_bytes(24),'hex'));
insert into ay.settings(v, admin_hash) values(
 '{"mode":"auto","pool":true,"open":true,"offer_secs":45,"lead_min":20,"base":null,"per_km":null,"min":null,"phones":["76915789","76190906"],"whatsapp":"76915789"}'::jsonb,
 extensions.crypt(encode(extensions.gen_random_bytes(24),'hex'), extensions.gen_salt('bf',10)));;
create or replace function ay.dist(a double precision,b double precision,c double precision,d double precision) returns double precision language sql immutable set search_path = pg_catalog as $$
 select 6371*2*asin(least(1,sqrt(power(sin(radians(c-a)/2),2)+cos(radians(a))*cos(radians(c))*power(sin(radians(d-b)/2),2)))) $$;

create or replace function ay.today() returns timestamptz language sql stable set search_path = pg_catalog as $$
 select date_trunc('day', now() at time zone 'Asia/Beirut') at time zone 'Asia/Beirut' $$;

create or replace function ay.ip() returns text language plpgsql stable set search_path = pg_catalog as $$
declare h json; begin
 h := nullif(current_setting('request.headers', true),'')::json;
 return coalesce(h->>'cf-connecting-ip', split_part(h->>'x-forwarded-for',',',1), 'none');
exception when others then return 'none'; end $$;

create or replace function ay.tel(p text) returns text language plpgsql immutable set search_path = pg_catalog as $$
declare d text := regexp_replace(translate(coalesce(p,''),'٠١٢٣٤٥٦٧٨٩','0123456789'),'[^0-9+]','','g'); begin
 if d ~ '^\+' and d !~ '^\+961' then d := substr(d,2); return case when d ~ '^[1-9][0-9]{7,14}$' then d end; end if;
 d := replace(d,'+',''); d := regexp_replace(d,'^(00961|961)',''); d := regexp_replace(d,'^0','');
 return case when d ~ '^(3[0-9]{6}|[14-9][0-9]{6,7})$' then '961'||d end; end $$;

create or replace function ay.who(tok text, r text) returns uuid language plpgsql security definer set search_path = ay, extensions, pg_catalog as $$
declare s ay.sessions; begin
 select x.* into s from ay.sessions x left join ay.drivers d on d.id=x.driver_id
  where x.hash = encode(digest(coalesce(tok,''),'sha256'),'hex') and x.role=r and x.expires>now() and (x.role='admin' or d.active);
 if not found then raise exception 'auth'; end if;
 return s.driver_id; end $$;

create or replace function ay.notify(p_role text, p_driver uuid, p_order uuid, ten text, tar text, ben text, bar text, p_url text, p_tag text) returns void language plpgsql security definer set search_path = ay, pg_catalog as $$
begin
 if not exists(select 1 from ay.subs where role=p_role and (p_driver is null or driver_id=p_driver) and (p_order is null or role<>'customer' or order_id=p_order)) then return; end if;
 perform net.http_post(url := 'https://uzlgaitfdvprzfphberr.supabase.co/functions/v1/ayoub-push',
  body := jsonb_build_object('role',p_role,'driver',p_driver,'order',case when p_role='customer' then p_order end,'en',jsonb_build_object('t',ten,'b',ben),'ar',jsonb_build_object('t',tar,'b',bar),'url',p_url,'tag',p_tag),
  headers := jsonb_build_object('Content-Type','application/json','x-hook',(select v from ay.keys where k='hook')));
exception when others then raise warning 'notify %', sqlerrm; end $$;

create or replace function ay.offer(p_order uuid, p_driver uuid, p_secs int) returns void language plpgsql security definer set search_path = ay, pg_catalog as $$
declare o ay.orders; begin
 update ay.orders set status='offered', offer_to=p_driver, driver_id=null, manual=(p_secs is null),
  offer_until=case when p_secs is null then null else now()+make_interval(secs=>p_secs) end where id=p_order returning * into o;
 insert into ay.offers(order_id,driver_id) values(p_order,p_driver);
 perform ay.notify('driver',p_driver,p_order,
  case when o.type='ride' then 'New ride' else 'New delivery' end, case when o.type='ride' then 'طلب توصيلة جديد' else 'طلب ديليفري جديد' end,
  o.from_text||' → '||o.to_text, 'من '||o.from_text||' إلى '||o.to_text, '/driver','offer'); end $$;

create or replace function ay.pick(p_order uuid) returns uuid language sql stable security definer set search_path = ay, pg_catalog as $$
 select d.id from ay.drivers d, ay.orders o where o.id=p_order and d.active and d.online
  and (d.last_seen > now()-interval '10 minutes' or exists(select 1 from ay.subs s where s.driver_id=d.id))
  and not exists(select 1 from ay.orders b where (b.driver_id=d.id and b.status in('accepted','arrived','picked')) or (b.offer_to=d.id and b.status='offered'))
  and not exists(select 1 from ay.offers f where f.order_id=o.id and f.driver_id=d.id and (f.result='declined' or f.at>now()-interval '5 minutes'))
 order by case when o.from_lat is not null and d.lat is not null and d.loc_at>now()-interval '30 minutes' then ay.dist(o.from_lat,o.from_lng,d.lat,d.lng) else 999 end,
  d.last_job nulls first, d.last_seen desc limit 1 $$;

create or replace function ay.tick() returns void language plpgsql security definer set search_path = ay, pg_catalog as $$
declare c jsonb; r record; d uuid; begin
 if not pg_try_advisory_xact_lock(917601) then return; end if;
 select v into c from ay.settings;
 for r in update ay.orders set status='new', offer_to=null, offer_until=null where status='offered' and offer_until < now()-interval '2 seconds' returning id loop
  update ay.offers set result='expired' where order_id=r.id and result is null; end loop;
 update ay.drivers set online=false where online and last_seen < now()-interval '6 hours';
 for r in update ay.orders set status='cancelled', cancelled_at=now(), cancel_by='timeout' where status='new' and coalesce(at,created_at) < now()-interval '2 hours' returning * loop
  perform ay.notify('customer',null,r.id,'Order #'||r.no||' was closed','تسكّر الطلب #'||r.no,'No driver was free. Call us and we will sort it out.','ما كان في سائق فاضي. اتصل فينا ومنحلها.','/order','o'||r.no); end loop;
 for r in select * from ay.orders where status='new' and (at is null or at <= now()+make_interval(mins=>(c->>'lead_min')::int)) order by coalesce(at,created_at) for update skip locked loop
  if c->>'mode'='auto' then
   d := ay.pick(r.id);
   if d is not null then perform ay.offer(r.id,d,(c->>'offer_secs')::int); continue; end if;
  end if;
  if not r.alerted then
   update ay.orders set alerted=true where id=r.id;
   perform ay.notify('admin',null,r.id,'Order #'||r.no||' needs a driver','الطلب #'||r.no||' بدو سائق',r.from_text||' → '||r.to_text,'من '||r.from_text||' إلى '||r.to_text,'/admin','o'||r.no);
   if (c->>'pool')::boolean then
    for d in select x.id from ay.drivers x where x.active and x.online and not exists(select 1 from ay.offers f where f.order_id=r.id and f.driver_id=x.id) loop
     perform ay.notify('driver',d,r.id,'An order is waiting','في طلب ناطر',r.from_text||' → '||r.to_text,'من '||r.from_text||' إلى '||r.to_text,'/driver','pool'); end loop;
   end if;
  end if;
 end loop; end $$;

create or replace function ay.pub() returns jsonb language sql stable security definer set search_path = ay, pg_catalog as $$
 select (v - 'offer_secs' - 'lead_min' - 'pool' - 'mode') || jsonb_build_object('vapid',(select v from ay.keys where k='vapid_pub'),
  'online',(select count(*) from ay.drivers where active and online and last_seen>now()-interval '10 minutes')) from ay.settings $$;

create or replace function ay.card(o ay.orders, full_info boolean) returns jsonb language sql stable set search_path = ay, pg_catalog as $$
 select jsonb_strip_nulls(jsonb_build_object('id',o.id,'no',o.no,'type',o.type,'status',o.status,'from',o.from_text,'fla',o.from_lat,'fln',o.from_lng,'to',o.to_text,'tla',o.to_lat,'tln',o.to_lng,
  'item',o.item,'note',o.note,'at',o.at,'km',o.km,'price',o.price,'price_by',o.price_by,'created',o.created_at,'until',o.offer_until,'done',o.done_at,'manual',o.manual,
  'name',case when full_info then o.name else split_part(o.name,' ',1) end,'phone',case when full_info then o.phone end,'to_name',case when full_info then o.to_name end,'to_phone',case when full_info then o.to_phone end)) $$;

create or replace function ay.make(p jsonb, p_source text) returns ay.orders language plpgsql security definer set search_path = ay, pg_catalog as $$
declare c jsonb; o ay.orders; ph text; tph text; fa float8; fo float8; ta float8; tn float8; k numeric; pr numeric; w timestamptz; begin
 select v into c from ay.settings;
 ph := ay.tel(p->>'phone'); if ph is null then raise exception 'phone'; end if;
 if coalesce(p->>'type','') not in('ride','delivery') then raise exception 'type'; end if;
 if length(trim(coalesce(p->>'name','')))<2 then raise exception 'name'; end if;
 if length(trim(coalesce(p->>'from','')))<2 then raise exception 'from'; end if;
 if length(trim(coalesce(p->>'to','')))<2 then raise exception 'to'; end if;
 if nullif(trim(p->>'to_phone'),'') is not null then tph := ay.tel(p->>'to_phone'); if tph is null then raise exception 'to_phone'; end if; end if;
 fa := (p->>'fla')::float8; fo := (p->>'fln')::float8; ta := (p->>'tla')::float8; tn := (p->>'tln')::float8;
 if fa is null or fo is null or fa not between 33 and 34.8 or fo not between 35 and 36.7 then fa:=null; fo:=null; end if;
 if ta is null or tn is null or ta not between 33 and 34.8 or tn not between 35 and 36.7 then ta:=null; tn:=null; end if;
 if fa is not null and ta is not null then
  k := round((ay.dist(fa,fo,ta,tn)*1.35)::numeric,1);
  if (c->>'per_km') is not null then pr := round(greatest(coalesce((c->>'min')::numeric,0), coalesce((c->>'base')::numeric,0)+(c->>'per_km')::numeric*k)*2)/2; end if;
 end if;
 w := (p->>'at')::timestamptz; if w is not null and (w < now()-interval '5 minutes' or w > now()+interval '14 days') then raise exception 'at'; end if;
 if w < now()+interval '5 minutes' then w := null; end if;
 insert into ay.orders(type,name,phone,lang,from_text,from_lat,from_lng,to_text,to_lat,to_lng,item,to_name,to_phone,note,at,km,price,price_by,source)
 values(p->>'type',left(trim(p->>'name'),60),ph,case when p->>'lang'='ar' then 'ar' else 'en' end,left(trim(p->>'from'),200),fa,fo,left(trim(p->>'to'),200),ta,tn,
  nullif(left(trim(p->>'item'),120),''),nullif(left(trim(p->>'to_name'),60),''),tph,nullif(left(trim(p->>'note'),300),''),w,k,pr,case when pr is not null then 'auto' end,p_source) returning * into o;
 if p_source='web' then perform ay.notify('admin',null,o.id,case when o.type='ride' then 'New ride #' else 'New delivery #' end||o.no,case when o.type='ride' then 'توصيلة جديدة #' else 'ديليفري جديد #' end||o.no,
  o.name||': '||o.from_text||' → '||o.to_text,o.name||': من '||o.from_text||' إلى '||o.to_text,'/admin','o'||o.no); end if;
 if c->>'mode'='manual' and o.at is null and not (c->>'pool')::boolean then update ay.orders set alerted=true where id=o.id; end if;
 perform ay.tick();
 return o; end $$;;
create or replace function public.ay_public() returns jsonb language sql stable security definer set search_path = ay, pg_catalog as $$ select ay.pub() $$;

create or replace function public.ay_order_create(p jsonb) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare o ay.orders; i text := 'o:'||ay.ip(); ph text := ay.tel(p->>'phone'); begin
 if not (select (v->>'open')::boolean from ay.settings) then raise exception 'closed'; end if;
 if (select count(*) from ay.hits where who=i and at>now()-interval '1 hour')>=20 or (select count(*) from ay.orders where created_at>now()-interval '1 hour' and source='web')>=150 then raise exception 'busy'; end if;
 if (select count(*) from ay.orders where phone=ph and status not in('done','cancelled'))>=2 then raise exception 'active'; end if;
 if (select count(*) from ay.orders where phone=ph and created_at>now()-interval '1 hour')>=5 then raise exception 'busy'; end if;
 o := ay.make(p,'web'); insert into ay.hits(who) values(i);
 return jsonb_build_object('token',o.token,'no',o.no); end $$;

create or replace function public.ay_order_get(t uuid) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare o ay.orders; d ay.drivers; j jsonb; begin
 perform ay.tick();
 select * into o from ay.orders where token=t; if not found then raise exception 'missing'; end if;
 j := ay.card(o,true) - 'until' - 'manual' || jsonb_build_object('cancel_by',o.cancel_by);
 if o.driver_id is not null and o.status in('accepted','arrived','picked','done') then
  select * into d from ay.drivers where id=o.driver_id;
  j := j || jsonb_build_object('driver', jsonb_build_object('name',d.name) || case when o.status<>'done' then jsonb_strip_nulls(jsonb_build_object('phone',d.phone,
    'lat',case when d.loc_at>now()-interval '5 minutes' then d.lat end,'lng',case when d.loc_at>now()-interval '5 minutes' then d.lng end)) else '{}'::jsonb end);
 end if; return j; end $$;

create or replace function public.ay_order_cancel(t uuid) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare o ay.orders; w uuid; begin
 select * into o from ay.orders where token=t for update; if not found then raise exception 'missing'; end if;
 if o.status not in('new','offered','accepted') then raise exception 'late'; end if;
 w := coalesce(o.driver_id,o.offer_to);
 update ay.orders set status='cancelled',cancelled_at=now(),cancel_by='customer',offer_to=null,offer_until=null where id=o.id;
 update ay.offers set result='cancelled' where order_id=o.id and result is null;
 if w is not null then perform ay.notify('driver',w,o.id,'Order #'||o.no||' cancelled','انلغى الطلب #'||o.no,'The customer cancelled.','الزبون لغى الطلب.','/driver','offer'); end if;
 perform ay.notify('admin',null,o.id,'Order #'||o.no||' cancelled','انلغى الطلب #'||o.no,o.name||' cancelled.',o.name||' لغى الطلب.','/admin','o'||o.no);
 return '{"ok":true}'; end $$;

create or replace function public.ay_login(r text, phone text, pass text) returns jsonb language plpgsql security definer set search_path = ay, extensions, pg_catalog as $$
declare k text; f ay.fails; h text; did uuid; tok text; ph text; begin
 if r not in('driver','admin') then raise exception 'role'; end if;
 if r='driver' then ph := ay.tel(phone); k := 'd:'||coalesce(ph,'?'); select id,pin_hash into did,h from ay.drivers where drivers.phone=ph and active;
 else k := 'admin:'||ay.ip(); select admin_hash into h from ay.settings; end if;
 select * into f from ay.fails where who=k; if f.until>now() then return '{"error":"locked"}'; end if;
 if r='admin' and (select coalesce(sum(n),0) from ay.fails where who like 'admin:%')>=200 then return '{"error":"locked"}'; end if;
 if h is null or crypt(coalesce(pass,''),h)<>h then
  insert into ay.fails(who,n) values(k,1) on conflict(who) do update set n=ay.fails.n+1, until=case when (ay.fails.n+1)%6=0 then now()+interval '15 minutes' end;
  return '{"error":"wrong"}'; end if;
 delete from ay.fails where who=k; tok := encode(gen_random_bytes(32),'hex');
 insert into ay.sessions values(encode(digest(tok,'sha256'),'hex'),r,did,now()+case when r='admin' then interval '30 days' else interval '60 days' end);
 return jsonb_build_object('tok',tok); end $$;

create or replace function public.ay_logout(tok text) returns void language plpgsql security definer set search_path = ay, extensions, pg_catalog as $$
declare d uuid; begin delete from ay.sessions where hash=encode(digest(coalesce(tok,''),'sha256'),'hex') returning driver_id into d;
 if d is not null then update ay.drivers set online=false where id=d; end if; end $$;

create or replace function public.ay_push_save(r text, tok text, sub jsonb, lang text) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare d uuid; o uuid; e text := sub->>'endpoint'; begin
 if r='driver' then d := ay.who(tok,'driver'); elsif r='admin' then perform ay.who(tok,'admin');
 elsif r='customer' then select id into o from ay.orders where token=tok::uuid; if o is null then raise exception 'missing'; end if; else raise exception 'role'; end if;
 if e !~ '^https://[a-z0-9.-]+\.(googleapis\.com|mozilla\.com|apple\.com|windows\.com)/' or length(e)>1000 or length(sub->'keys'->>'p256dh')>200 or length(sub->'keys'->>'auth')>100 then raise exception 'sub'; end if;
 insert into ay.subs(endpoint,p256dh,auth,role,driver_id,order_id,lang) values(e,sub->'keys'->>'p256dh',sub->'keys'->>'auth',r,d,o,case when lang='ar' then 'ar' else 'en' end)
 on conflict(endpoint,role) do update set p256dh=excluded.p256dh,auth=excluded.auth,driver_id=excluded.driver_id,order_id=excluded.order_id,lang=excluded.lang,at=now();
 return '{"ok":true}'; end $$;

create or replace function public.ay_push_off(r text, endpoint text) returns void language sql security definer set search_path = ay, pg_catalog as $$ delete from ay.subs s where s.role=r and s.endpoint=ay_push_off.endpoint $$;

create or replace function public.ay_push_test(r text, tok text) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare d uuid := ay.who(tok,r); begin
 perform ay.notify(r,d,null,'Notifications are on','الإشعارات شغّالة','You will hear from us here.','هون بتوصلك الإشعارات.','/'||r,'test'); return '{"ok":true}'; end $$;

create or replace function public.ay_driver_state(tok text, la float8 default null, ln float8 default null) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare d uuid := ay.who(tok,'driver'); me ay.drivers; c jsonb; begin
 update ay.drivers set last_seen=now(), lat=coalesce(la,lat), lng=case when la is null then lng else ln end, loc_at=case when la is null then loc_at else now() end where id=d returning * into me;
 perform ay.tick(); select v into c from ay.settings;
 return jsonb_build_object('me',jsonb_build_object('name',me.name,'phone',me.phone,'online',me.online),'secs',c->'offer_secs','mode',c->'mode','office',c->'phones',
  'offer',(select ay.card(o,false) from ay.orders o where o.offer_to=d and o.status='offered' order by o.created_at limit 1),
  'jobs',coalesce((select jsonb_agg(ay.card(o,true) order by o.accepted_at) from ay.orders o where o.driver_id=d and o.status in('accepted','arrived','picked')),'[]'),
  'pool',case when me.online and (c->>'pool')::boolean then coalesce((select jsonb_agg(ay.card(o,false) order by coalesce(o.at,o.created_at)) from ay.orders o where o.status='new' and (o.at is null or o.at<=now()+make_interval(mins=>(c->>'lead_min')::int))),'[]') else '[]'::jsonb end,
  'today',coalesce((select jsonb_agg(ay.card(o,false) order by o.done_at desc) from ay.orders o where o.driver_id=d and o.status='done' and o.done_at>=ay.today()),'[]')); end $$;

create or replace function public.ay_driver_online(tok text, v boolean) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare d uuid := ay.who(tok,'driver'); begin
 update ay.drivers set online=v,last_seen=now() where id=d;
 if not v then update ay.offers set result='declined' where driver_id=d and result is null;
  update ay.orders set status='new',offer_to=null,offer_until=null,alerted=false where offer_to=d and status='offered'; end if;
 perform ay.tick(); return '{"ok":true}'; end $$;

create or replace function ay.accept(o ay.orders, d uuid, p numeric) returns void language plpgsql security definer set search_path = ay, pg_catalog as $$
declare n text; begin
 if o.price is null and (p is null or p<=0 or p>300) then raise exception 'price'; end if;
 if (select count(*) from ay.orders where driver_id=d and status in('accepted','arrived','picked'))>=3 then raise exception 'full'; end if;
 update ay.orders set status='accepted',driver_id=d,offer_to=null,offer_until=null,accepted_at=now(),price=coalesce(price,round(p,2)),price_by=coalesce(price_by,'driver') where id=o.id returning * into o;
 update ay.drivers set last_job=now() where id=d returning name into n;
 perform ay.notify('customer',null,o.id,n||' is on the way',n||' بالطريق لعندك','Price: $'||trim_scale(o.price)||'. Tap to follow him on the map.','السعر: '||chr(8206)||'$'||trim_scale(o.price)||'. كبوس لتلحقو عالخريطة.','/order','o'||o.no); end $$;

create or replace function public.ay_driver_respond(tok text, oid uuid, yes boolean, price numeric default null) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare d uuid := ay.who(tok,'driver'); o ay.orders; begin
 select * into o from ay.orders where id=oid and offer_to=d and status='offered' for update; if not found then raise exception 'gone'; end if;
 if yes then perform ay.accept(o,d,price); update ay.offers set result='accepted' where order_id=oid and driver_id=d and result is null;
 else update ay.offers set result='declined' where order_id=oid and driver_id=d and result is null;
  update ay.orders set status='new',offer_to=null,offer_until=null,alerted=false where id=oid; perform ay.tick(); end if;
 return '{"ok":true}'; end $$;

create or replace function public.ay_driver_take(tok text, oid uuid, price numeric default null) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare d uuid := ay.who(tok,'driver'); o ay.orders; begin
 if not (select (v->>'pool')::boolean from ay.settings) or not (select online from ay.drivers where id=d) then raise exception 'gone'; end if;
 select * into o from ay.orders where id=oid and status='new' for update; if not found then raise exception 'gone'; end if;
 perform ay.accept(o,d,price); insert into ay.offers(order_id,driver_id,result) values(oid,d,'accepted'); return '{"ok":true}'; end $$;

create or replace function ay.step(o ay.orders, s text, who_by text) returns void language plpgsql security definer set search_path = ay, pg_catalog as $$
declare n text; begin
 select name into n from ay.drivers where id=o.driver_id;
 if s='arrived' and o.status='accepted' then update ay.orders set status=s,arrived_at=now() where id=o.id;
  perform ay.notify('customer',null,o.id,n||' is here',n||' وصل','He is waiting at '||o.from_text||'.','ناطرك عند '||o.from_text||'.','/order','o'||o.no);
 elsif s='picked' and o.status='arrived' then update ay.orders set status=s,picked_at=now() where id=o.id;
  if o.type='delivery' then perform ay.notify('customer',null,o.id,'Picked up','استلم الغرض',n||' has it and is on the way to '||o.to_text||'.',n||' استلمو ورايح على '||o.to_text||'.','/order','o'||o.no); end if;
 elsif s='done' and o.status in('picked','arrived','accepted') and (o.status='picked' or who_by='admin') then update ay.orders set status=s,done_at=now() where id=o.id;
  perform ay.notify('customer',null,o.id,case when o.type='delivery' then 'Delivered' else 'You have arrived' end,case when o.type='delivery' then 'وصل الغرض' else 'وصلت' end,'Thanks for ordering with Ayoub Moto.','شكراً لأنك طلبت من أيوب موتو.','/order','o'||o.no);
 elsif s='drop' and o.status in('accepted','arrived') then
  update ay.orders set status='new',driver_id=null,accepted_at=null,arrived_at=null,alerted=false,price=case when price_by='driver' then null else price end,price_by=case when price_by='driver' then null else price_by end where id=o.id;
  update ay.offers set result='declined' where order_id=o.id and driver_id=o.driver_id;
  perform ay.notify('admin',null,o.id,n||' dropped order #'||o.no,n||' ترك الطلب #'||o.no,o.from_text||' → '||o.to_text,'من '||o.from_text||' إلى '||o.to_text,'/admin','o'||o.no);
  perform ay.notify('customer',null,o.id,'Finding you another driver','عم نلاقيلك سائق تاني',n||' could not make it.',n||' ما قدر يكمّل.','/order','o'||o.no);
  perform ay.tick();
 else raise exception 'gone'; end if; end $$;

create or replace function public.ay_driver_step(tok text, oid uuid, s text) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare d uuid := ay.who(tok,'driver'); o ay.orders; begin
 select * into o from ay.orders where id=oid and driver_id=d for update; if not found then raise exception 'gone'; end if;
 perform ay.step(o,s,'driver'); return '{"ok":true}'; end $$;

create or replace function public.ay_admin_state(tok text) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
begin perform ay.who(tok,'admin'); perform ay.tick();
 return jsonb_build_object('settings',(select v from ay.settings),
  'orders',coalesce((select jsonb_agg(ay.card(o,true)||jsonb_build_object('driver_id',o.driver_id,'offer_to',o.offer_to,'source',o.source,'cancel_by',o.cancel_by,'accepted',o.accepted_at,
     'tried',(select count(*) from ay.offers f where f.order_id=o.id and f.result in('declined','expired'))) order by o.created_at desc) from ay.orders o where o.status not in('done','cancelled') or o.created_at>=ay.today()),'[]'),
  'drivers',coalesce((select jsonb_agg(jsonb_build_object('id',d.id,'name',d.name,'phone',d.phone,'active',d.active,'online',d.online,'seen',d.last_seen,'lat',case when d.loc_at>now()-interval '15 minutes' then d.lat end,'lng',case when d.loc_at>now()-interval '15 minutes' then d.lng end,
     'push',exists(select 1 from ay.subs s where s.driver_id=d.id),'busy',exists(select 1 from ay.orders b where b.driver_id=d.id and b.status in('accepted','arrived','picked')),
     'jobs',(select count(*) from ay.orders b where b.driver_id=d.id and b.status='done' and b.done_at>=ay.today()),'cash',(select coalesce(sum(price),0) from ay.orders b where b.driver_id=d.id and b.status='done' and b.done_at>=ay.today())) order by d.active desc,d.online desc,d.name) from ay.drivers d),'[]')); end $$;

create or replace function public.ay_admin_history(tok text, d1 date, d2 date) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
begin perform ay.who(tok,'admin');
 return coalesce((select jsonb_agg(x.j) from (select ay.card(o,true)||jsonb_build_object('driver',d.name,'cancel_by',o.cancel_by) j from ay.orders o left join ay.drivers d on d.id=o.driver_id
  where (o.created_at at time zone 'Asia/Beirut')::date between d1 and d2 order by o.created_at desc limit 1000) x),'[]'); end $$;

create or replace function public.ay_admin_order_create(tok text, p jsonb) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare o ay.orders; pr numeric := (p->>'price')::numeric; begin perform ay.who(tok,'admin');
 if pr is not null and (pr<=0 or pr>300) then raise exception 'price'; end if;
 o := ay.make(p,'phone'); if pr is not null then update ay.orders set price=pr,price_by='admin' where id=o.id; end if;
 return jsonb_build_object('no',o.no,'token',o.token); end $$;

create or replace function public.ay_admin_assign(tok text, oid uuid, did uuid) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare o ay.orders; begin perform ay.who(tok,'admin');
 select * into o from ay.orders where id=oid and status in('new','offered','accepted') for update; if not found then raise exception 'gone'; end if;
 if not exists(select 1 from ay.drivers where id=did and active) then raise exception 'driver'; end if;
 if o.driver_id=did or (o.offer_to=did and o.manual) then return '{"ok":true}'; end if;
 update ay.offers set result='moved' where order_id=oid and result is null;
 if coalesce(o.driver_id,o.offer_to) is not null then perform ay.notify('driver',coalesce(o.driver_id,o.offer_to),oid,'Order #'||o.no||' was given to someone else','الطلب #'||o.no||' راح لسائق تاني',o.from_text,o.from_text,'/driver','offer'); end if;
 perform ay.offer(oid,did,null); return '{"ok":true}'; end $$;

create or replace function public.ay_admin_order(tok text, oid uuid, act text, price numeric default null) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare o ay.orders; w uuid; begin perform ay.who(tok,'admin');
 select * into o from ay.orders where id=oid for update; if not found or o.status in('done','cancelled') then raise exception 'gone'; end if;
 w := coalesce(o.driver_id,o.offer_to);
 if act='price' then if price is null or price<=0 or price>300 then raise exception 'price'; end if;
  update ay.orders set price=round(ay_admin_order.price,2),price_by='admin' where id=oid;
  perform ay.notify('customer',null,oid,'Price for order #'||o.no,'سعر الطلب #'||o.no,'$'||trim_scale(ay_admin_order.price),'$'||trim_scale(ay_admin_order.price),'/order','o'||o.no);
 elsif act='cancel' then update ay.orders set status='cancelled',cancelled_at=now(),cancel_by='admin',offer_to=null,offer_until=null where id=oid;
  update ay.offers set result='cancelled' where order_id=oid and result is null;
  perform ay.notify('customer',null,oid,'Order #'||o.no||' was cancelled','انلغى الطلب #'||o.no,'Call us if you still need a moto.','اتصل فينا إذا بعدك بحاجة لموتو.','/order','o'||o.no);
  if w is not null then perform ay.notify('driver',w,oid,'Order #'||o.no||' cancelled','انلغى الطلب #'||o.no,o.from_text,o.from_text,'/driver','offer'); end if;
 elsif act='done' then if o.driver_id is null then raise exception 'driver'; end if; perform ay.step(o,'done','admin');
 elsif act='free' then if o.driver_id is not null then perform ay.step(o,'drop','admin'); else
   update ay.offers set result='declined' where order_id=oid and result is null; update ay.orders set status='new',offer_to=null,offer_until=null,alerted=false where id=oid; perform ay.tick(); end if;
 else raise exception 'act'; end if; return '{"ok":true}'; end $$;

create or replace function public.ay_admin_driver(tok text, p jsonb) returns jsonb language plpgsql security definer set search_path = ay, extensions, pg_catalog as $$
declare i uuid := nullif(p->>'id','')::uuid; ph text := ay.tel(p->>'phone'); n text := left(trim(p->>'name'),60); pin text := p->>'pin'; begin perform ay.who(tok,'admin');
 if ph is null then raise exception 'phone'; end if; if length(coalesce(n,''))<2 then raise exception 'name'; end if;
 if (i is null or nullif(pin,'') is not null) and coalesce(pin,'') !~ '^[0-9]{6}$' then raise exception 'pin'; end if;
 if exists(select 1 from ay.drivers where phone=ph and id is distinct from i) then raise exception 'taken'; end if;
 if i is null then insert into ay.drivers(name,phone,pin_hash) values(n,ph,crypt(pin,gen_salt('bf',8))) returning id into i;
 else update ay.drivers set name=n,phone=ph,active=coalesce((p->>'active')::boolean,active),online=online and coalesce((p->>'active')::boolean,active),pin_hash=case when nullif(pin,'') is null then pin_hash else crypt(pin,gen_salt('bf',8)) end where id=i;
  if nullif(pin,'') is not null or (p->>'active')::boolean is false then delete from ay.sessions where driver_id=i; delete from ay.subs where driver_id=i; end if; end if;
 delete from ay.fails where who='d:'||ph; return jsonb_build_object('id',i); end $$;

create or replace function public.ay_admin_settings(tok text, p jsonb) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare c jsonb; k text; n numeric; a jsonb; t text; begin perform ay.who(tok,'admin'); select v into c from ay.settings for update;
 if p ? 'mode' then if p->>'mode' not in('auto','manual') then raise exception 'mode'; end if; c := c||jsonb_build_object('mode',p->>'mode'); end if;
 foreach k in array array['pool','open'] loop if p ? k then c := c||jsonb_build_object(k,(p->>k)::boolean); end if; end loop;
 foreach k in array array['base','per_km','min'] loop if p ? k then n := nullif(p->>k,'')::numeric; if n<0 or n>200 then raise exception 'price'; end if; c := c||jsonb_build_object(k,n); end if; end loop;
 if p ? 'offer_secs' then c := c||jsonb_build_object('offer_secs',least(180,greatest(20,(p->>'offer_secs')::int))); end if;
 if p ? 'lead_min' then c := c||jsonb_build_object('lead_min',least(120,greatest(5,(p->>'lead_min')::int))); end if;
 if p ? 'phones' then a := '[]'; for t in select jsonb_array_elements_text(p->'phones') loop if trim(t)<>'' then if ay.tel(t) is null then raise exception 'phone'; end if; a := a||to_jsonb(regexp_replace(ay.tel(t),'^961','')); end if; end loop;
  if jsonb_array_length(a)<1 then raise exception 'phone'; end if; c := c||jsonb_build_object('phones',a); end if;
 if p ? 'whatsapp' then if ay.tel(p->>'whatsapp') is null then raise exception 'phone'; end if; c := c||jsonb_build_object('whatsapp',regexp_replace(ay.tel(p->>'whatsapp'),'^961','')); end if;
 update ay.settings set v=c; if p ? 'mode' or p ? 'pool' then update ay.orders set alerted=false where status='new'; end if; perform ay.tick(); return c; end $$;

create or replace function public.ay_admin_pass(tok text, old text, new text) returns jsonb language plpgsql security definer set search_path = ay, extensions, pg_catalog as $$
begin perform ay.who(tok,'admin'); if (select crypt(old,admin_hash)<>admin_hash from ay.settings) then raise exception 'wrong'; end if; if length(new)<8 then raise exception 'short'; end if;
 update ay.settings set admin_hash=crypt(new,gen_salt('bf',10)); delete from ay.sessions where role='admin' and hash<>encode(digest(tok,'sha256'),'hex'); return '{"ok":true}'; end $$;

create or replace function public.ay_push_load(hook text, r text, d uuid, o uuid) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
begin if hook is distinct from (select v from ay.keys where k='hook') then return null; end if;
 return jsonb_build_object('pub',(select v from ay.keys where k='vapid_pub'),'prv',(select v from ay.keys where k='vapid_prv'),
  'subs',coalesce((select jsonb_agg(jsonb_build_object('id',id,'endpoint',endpoint,'p',p256dh,'a',auth,'lang',lang)) from ay.subs where role=r and (d is null or driver_id=d) and (r<>'customer' or order_id=o)),'[]')); end $$;
create or replace function public.ay_push_drop(ids bigint[]) returns void language sql security definer set search_path = ay, pg_catalog as $$ delete from ay.subs where id=any(ids) $$;
create or replace function public.ay_push_keys(pub text, prv text) returns void language sql security definer set search_path = ay, pg_catalog as $$ insert into ay.keys values('vapid_pub',pub),('vapid_prv',prv) on conflict do nothing $$;

revoke all on function public.ay_push_load(text,text,uuid,uuid), public.ay_push_drop(bigint[]), public.ay_push_keys(text,text) from public, anon, authenticated;
grant execute on function public.ay_push_load(text,text,uuid,uuid), public.ay_push_drop(bigint[]), public.ay_push_keys(text,text) to service_role;
revoke all on all functions in schema ay from public, anon, authenticated;


;
create or replace function ay.card(o ay.orders, full_info boolean) returns jsonb language sql stable set search_path = ay, pg_catalog as $$
 select jsonb_strip_nulls(jsonb_build_object('id',o.id,'no',o.no,'type',o.type,'status',o.status,'from',o.from_text,'fla',o.from_lat,'fln',o.from_lng,'to',o.to_text,'tla',o.to_lat,'tln',o.to_lng,
  'item',o.item,'note',o.note,'at',o.at,'km',o.km,'price',trim_scale(o.price),'price_by',o.price_by,'created',o.created_at,'left',case when o.offer_until is not null then greatest(0,round(extract(epoch from o.offer_until-now()))) end,'done',o.done_at,'manual',o.manual,
  'name',case when full_info then o.name else split_part(o.name,' ',1) end,'phone',case when full_info then o.phone end,'to_name',case when full_info then o.to_name end,'to_phone',case when full_info then o.to_phone end)) $$;
create or replace function public.ay_order_get(t uuid) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare o ay.orders; d ay.drivers; j jsonb; begin
 perform ay.tick();
 select * into o from ay.orders where token=t; if not found then raise exception 'missing'; end if;
 j := ay.card(o,true) - 'left' - 'manual' - 'id' || jsonb_build_object('cancel_by',o.cancel_by);
 if o.driver_id is not null and o.status in('accepted','arrived','picked','done') then
  select * into d from ay.drivers where id=o.driver_id;
  j := j || jsonb_build_object('driver', jsonb_build_object('name',d.name) || case when o.status<>'done' then jsonb_strip_nulls(jsonb_build_object('phone',d.phone,
    'lat',case when d.loc_at>now()-interval '5 minutes' then d.lat end,'lng',case when d.loc_at>now()-interval '5 minutes' then d.lng end)) else '{}'::jsonb end);
 end if; return j; end $$;
create or replace function public.ay_admin_state(tok text) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
begin perform ay.who(tok,'admin'); perform ay.tick();
 return jsonb_build_object('settings',(select v from ay.settings),
  'orders',coalesce((select jsonb_agg(ay.card(o,true)||jsonb_build_object('token',o.token,'lang',o.lang,'driver_id',o.driver_id,'offer_to',o.offer_to,'source',o.source,'cancel_by',o.cancel_by,'accepted',o.accepted_at,
     'tried',(select count(*) from ay.offers f where f.order_id=o.id and f.result in('declined','expired'))) order by o.created_at desc) from ay.orders o where o.status not in('done','cancelled') or o.created_at>=ay.today()),'[]'),
  'drivers',coalesce((select jsonb_agg(jsonb_build_object('id',d.id,'name',d.name,'phone',d.phone,'active',d.active,'online',d.online,'seen',d.last_seen,'lat',case when d.loc_at>now()-interval '15 minutes' then d.lat end,'lng',case when d.loc_at>now()-interval '15 minutes' then d.lng end,
     'push',exists(select 1 from ay.subs s where s.driver_id=d.id),'busy',exists(select 1 from ay.orders b where b.driver_id=d.id and b.status in('accepted','arrived','picked')),
     'jobs',(select count(*) from ay.orders b where b.driver_id=d.id and b.status='done' and b.done_at>=ay.today()),'cash',(select trim_scale(coalesce(sum(price),0)) from ay.orders b where b.driver_id=d.id and b.status='done' and b.done_at>=ay.today())) order by d.active desc,d.online desc,d.name) from ay.drivers d),'[]')); end $$;;
create table ay.customers(id uuid primary key default gen_random_uuid(), name text not null, phone text not null unique, pass_hash text not null, active boolean not null default true, lang text not null default 'en', created_at timestamptz not null default now());
create table ay.points(id bigserial primary key, customer_id uuid not null references ay.customers(id) on delete cascade, order_id uuid references ay.orders(id) on delete set null, n int not null, why text not null check(why in('order','reward','refund','admin')), at timestamptz not null default now(), unique(order_id,why));
create index on ay.points(customer_id);
alter table ay.customers enable row level security; alter table ay.points enable row level security;
alter table ay.orders add column customer_id uuid references ay.customers(id) on delete set null, add column discount numeric not null default 0, add column pts_used int not null default 0;
create index on ay.orders(customer_id);
alter table ay.sessions add column customer_id uuid references ay.customers(id) on delete cascade;
create index on ay.sessions(customer_id);
update ay.settings set v = v || '{"pts_order":10,"reward_pts":100,"reward_usd":3}';

create or replace function ay.pay(o ay.orders) returns numeric language sql immutable set search_path = pg_catalog as $$ select trim_scale(greatest(0, o.price - o.discount)) $$;
create or replace function ay.bal(c uuid) returns int language sql stable set search_path = ay, pg_catalog as $$ select coalesce(sum(n),0)::int from ay.points where customer_id=c $$;

create or replace function ay.card(o ay.orders, full_info boolean) returns jsonb language sql stable set search_path = ay, pg_catalog as $$
 select jsonb_strip_nulls(jsonb_build_object('id',o.id,'no',o.no,'type',o.type,'status',o.status,'from',o.from_text,'fla',o.from_lat,'fln',o.from_lng,'to',o.to_text,'tla',o.to_lat,'tln',o.to_lng,
  'item',o.item,'note',o.note,'at',o.at,'km',o.km,'price',trim_scale(o.price),'price_by',o.price_by,'pay',ay.pay(o),'off',case when o.discount>0 then trim_scale(o.discount) end,'pts_used',nullif(o.pts_used,0),'created',o.created_at,'left',case when o.offer_until is not null then greatest(0,round(extract(epoch from o.offer_until-now()))) end,'done',o.done_at,'manual',o.manual,
  'name',case when full_info then o.name else split_part(o.name,' ',1) end,'phone',case when full_info then o.phone end,'to_name',case when full_info then o.to_name end,'to_phone',case when full_info then o.to_phone end)) $$;

create or replace function ay.points_trg() returns trigger language plpgsql security definer set search_path = ay, pg_catalog as $$
declare k int; begin
 if new.customer_id is null or new.status=old.status then return new; end if;
 if new.status='done' then select (v->>'pts_order')::int into k from ay.settings;
  if k>0 then insert into ay.points(customer_id,order_id,n,why) values(new.customer_id,new.id,k,'order') on conflict do nothing; end if;
 elsif new.status='cancelled' and new.pts_used>0 then insert into ay.points(customer_id,order_id,n,why) values(new.customer_id,new.id,new.pts_used,'refund') on conflict do nothing; end if;
 return new; end $$;
create trigger points_after after update of status on ay.orders for each row execute function ay.points_trg();

create or replace function ay.cust(tok text) returns uuid language plpgsql security definer set search_path = ay, extensions, pg_catalog as $$
declare c uuid; begin
 select x.customer_id into c from ay.sessions x join ay.customers u on u.id=x.customer_id where x.hash=encode(digest(coalesce(tok,''),'sha256'),'hex') and x.role='customer' and x.expires>now() and u.active;
 if c is null then raise exception 'auth'; end if; return c; end $$;

create or replace function public.ay_signup(name text, phone text, pass text, lang text) returns jsonb language plpgsql security definer set search_path = ay, extensions, pg_catalog as $$
declare ph text := ay.tel(phone); n text := left(trim(coalesce(ay_signup.name,'')),60); i text := 's:'||ay.ip(); c uuid; tok text; begin
 if length(n)<2 then raise exception 'name'; end if; if ph is null then raise exception 'phone'; end if; if length(coalesce(pass,''))<6 or length(pass)>72 then raise exception 'pass'; end if;
 if (select count(*) from ay.hits where who=i and at>now()-interval '1 hour')>=20 then raise exception 'busy'; end if;
 insert into ay.hits(who) values(i);
 insert into ay.customers(name,phone,pass_hash,lang) values(n,ph,crypt(pass,gen_salt('bf',8)),case when ay_signup.lang='ar' then 'ar' else 'en' end) on conflict do nothing returning id into c;
 if c is null then raise exception 'exists'; end if;
 tok := encode(gen_random_bytes(32),'hex'); insert into ay.sessions(hash,role,customer_id,expires) values(encode(digest(tok,'sha256'),'hex'),'customer',c,now()+interval '180 days');
 return jsonb_build_object('tok',tok); end $$;

create or replace function public.ay_login(r text, phone text, pass text) returns jsonb language plpgsql security definer set search_path = ay, extensions, pg_catalog as $$
declare k text; f ay.fails; h text; did uuid; cid uuid; tok text; ph text; begin
 if r not in('driver','admin','customer') then raise exception 'role'; end if;
 if r='driver' then ph := ay.tel(phone); k := 'd:'||coalesce(ph,'?'); select id,pin_hash into did,h from ay.drivers where drivers.phone=ph and active;
 elsif r='customer' then ph := ay.tel(phone); k := 'c:'||coalesce(ph,'?'); select id,pass_hash into cid,h from ay.customers where customers.phone=ph and active;
 else k := 'admin:'||ay.ip(); select admin_hash into h from ay.settings; end if;
 select * into f from ay.fails where who=k; if f.until>now() then return '{"error":"locked"}'; end if;
 if r='admin' and (select coalesce(sum(n),0) from ay.fails where who like 'admin:%')>=200 then return '{"error":"locked"}'; end if;
 if h is null or crypt(coalesce(pass,''),h)<>h then
  insert into ay.fails(who,n) values(k,1) on conflict(who) do update set n=ay.fails.n+1, until=case when (ay.fails.n+1)%6=0 then now()+interval '15 minutes' end;
  return '{"error":"wrong"}'; end if;
 delete from ay.fails where who=k; tok := encode(gen_random_bytes(32),'hex');
 insert into ay.sessions(hash,role,driver_id,customer_id,expires) values(encode(digest(tok,'sha256'),'hex'),r,did,cid,now()+case r when 'admin' then interval '30 days' when 'driver' then interval '60 days' else interval '180 days' end);
 return jsonb_build_object('tok',tok); end $$;

create or replace function public.ay_me(tok text) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare c uuid := ay.cust(tok); begin perform ay.tick();
 return (select jsonb_build_object('name',u.name,'phone',u.phone,'points',ay.bal(c),'done',(select count(*) from ay.orders where customer_id=c and status='done'),
  'orders',coalesce((select jsonb_agg(x.j) from (select (ay.card(o,true)-'id'-'manual'-'left')||jsonb_build_object('token',o.token,'earned',(select n from ay.points p where p.order_id=o.id and p.why='order')) j from ay.orders o where o.customer_id=c order by o.created_at desc limit 40) x),'[]'),
  'log',coalesce((select jsonb_agg(x.j) from (select jsonb_build_object('n',p.n,'why',p.why,'at',p.at,'no',(select no from ay.orders where id=p.order_id)) j from ay.points p where p.customer_id=c order by p.id desc limit 40) x),'[]')) from ay.customers u where u.id=c); end $$;

create or replace function public.ay_me_save(tok text, name text) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare c uuid := ay.cust(tok); begin if length(trim(coalesce(ay_me_save.name,'')))<2 then raise exception 'name'; end if; update ay.customers set name=left(trim(ay_me_save.name),60) where id=c; return '{"ok":true}'; end $$;

create or replace function public.ay_me_pass(tok text, old text, new text) returns jsonb language plpgsql security definer set search_path = ay, extensions, pg_catalog as $$
declare c uuid := ay.cust(tok); begin if (select crypt(coalesce(old,''),pass_hash)<>pass_hash from ay.customers where id=c) then raise exception 'wrong'; end if; if length(coalesce(new,''))<6 or length(new)>72 then raise exception 'pass'; end if;
 update ay.customers set pass_hash=crypt(new,gen_salt('bf',8)) where id=c; delete from ay.sessions where customer_id=c and hash<>encode(digest(tok,'sha256'),'hex'); return '{"ok":true}'; end $$;

drop function public.ay_order_create(jsonb);
create function public.ay_order_create(tok text, p jsonb) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare c uuid := ay.cust(tok); u ay.customers; o ay.orders; s jsonb; i text := 'o:'||ay.ip(); begin
 select v into s from ay.settings; if not (s->>'open')::boolean then raise exception 'closed'; end if;
 select * into u from ay.customers where id=c for update;
 if (select count(*) from ay.hits where who=i and at>now()-interval '1 hour')>=20 or (select count(*) from ay.orders where created_at>now()-interval '1 hour' and source='web')>=150 then raise exception 'busy'; end if;
 if (select count(*) from ay.orders where (customer_id=c or phone=u.phone) and status not in('done','cancelled'))>=2 then raise exception 'active'; end if;
 if (select count(*) from ay.orders where (customer_id=c or phone=u.phone) and created_at>now()-interval '1 hour')>=5 then raise exception 'busy'; end if;
 if (p->>'points')::boolean and ((s->>'reward_pts')::int<=0 or (s->>'reward_usd')::numeric<=0 or ay.bal(c)<(s->>'reward_pts')::int) then raise exception 'points'; end if;
 o := ay.make(p||jsonb_build_object('name',u.name,'phone','+'||u.phone),'web'); insert into ay.hits(who) values(i);
 update ay.orders set customer_id=c where id=o.id;
 if (p->>'points')::boolean then
  update ay.orders set discount=(s->>'reward_usd')::numeric, pts_used=(s->>'reward_pts')::int where id=o.id;
  insert into ay.points(customer_id,order_id,n,why) values(c,o.id,-(s->>'reward_pts')::int,'reward'); end if;
 return jsonb_build_object('token',o.token,'no',o.no); end $$;

create or replace function public.ay_order_get(t uuid) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare o ay.orders; d ay.drivers; j jsonb; begin
 perform ay.tick();
 select * into o from ay.orders where token=t; if not found then raise exception 'missing'; end if;
 j := ay.card(o,true) - 'left' - 'manual' - 'id' || jsonb_build_object('cancel_by',o.cancel_by,'earned',(select n from ay.points where order_id=o.id and why='order'));
 if o.driver_id is not null and o.status in('accepted','arrived','picked','done') then
  select * into d from ay.drivers where id=o.driver_id;
  j := j || jsonb_build_object('driver', jsonb_build_object('name',d.name) || case when o.status<>'done' then jsonb_strip_nulls(jsonb_build_object('phone',d.phone,
    'lat',case when d.loc_at>now()-interval '5 minutes' then d.lat end,'lng',case when d.loc_at>now()-interval '5 minutes' then d.lng end)) else '{}'::jsonb end);
 end if; return j; end $$;

create or replace function public.ay_admin_order_create(tok text, p jsonb) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare o ay.orders; pr numeric := (p->>'price')::numeric; begin perform ay.who(tok,'admin');
 if pr is not null and (pr<=0 or pr>300) then raise exception 'price'; end if;
 o := ay.make(p,'phone'); if pr is not null then update ay.orders set price=pr,price_by='admin' where id=o.id; end if;
 update ay.orders set customer_id=(select id from ay.customers where phone=o.phone) where id=o.id;
 return jsonb_build_object('no',o.no,'token',o.token); end $$;

create or replace function public.ay_admin_customers(tok text, q text default '') returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare s text := '%'||replace(replace(trim(coalesce(q,'')),'%',''),'_','')||'%'; d text := nullif(regexp_replace(coalesce(q,''),'[^0-9]','','g'),''); begin perform ay.who(tok,'admin');
 return jsonb_build_object('total',(select count(*) from ay.customers),'list',coalesce((select jsonb_agg(x.j) from (select jsonb_build_object('id',u.id,'name',u.name,'phone',u.phone,'active',u.active,'points',ay.bal(u.id),'joined',u.created_at,'done',(select count(*) from ay.orders where customer_id=u.id and status='done'),'last',(select max(created_at) from ay.orders where customer_id=u.id)) j
  from ay.customers u where u.name ilike s or (d is not null and u.phone like '%'||regexp_replace(d,'^0','')||'%') order by u.created_at desc limit 100) x),'[]')); end $$;

create or replace function public.ay_admin_customer(tok text, cid uuid, act text, n int default null, pass text default null) returns jsonb language plpgsql security definer set search_path = ay, extensions, pg_catalog as $$
begin perform ay.who(tok,'admin'); if not exists(select 1 from ay.customers where id=cid) then raise exception 'gone'; end if;
 if act='points' then if n is null or n=0 or abs(n)>10000 or ay.bal(cid)+n<0 then raise exception 'points'; end if; insert into ay.points(customer_id,n,why) values(cid,n,'admin');
 elsif act='pass' then if length(coalesce(pass,''))<6 then raise exception 'pass'; end if; update ay.customers set pass_hash=crypt(pass,gen_salt('bf',8)) where id=cid; delete from ay.sessions where customer_id=cid; delete from ay.fails where who='c:'||(select phone from ay.customers where id=cid);
 elsif act='block' then update ay.customers set active=false where id=cid; delete from ay.sessions where customer_id=cid;
 elsif act='unblock' then update ay.customers set active=true where id=cid;
 else raise exception 'act'; end if; return '{"ok":true}'; end $$;

do $m$ declare d text; a text; begin
 -- settings: points
 d := pg_get_functiondef('public.ay_admin_settings'::regproc); a := ' if p ? ''offer_secs'' then'; if position(a in d)=0 then raise 'x1'; end if;
 d := replace(d,a,' foreach k in array array[''pts_order'',''reward_pts''] loop if p ? k then n := coalesce(nullif(p->>k,''''),''0'')::numeric; if n<0 or n>10000 or n<>trunc(n) then raise exception ''points''; end if; c := c||jsonb_build_object(k,n::int); end if; end loop;
 if p ? ''reward_usd'' then n := coalesce(nullif(p->>''reward_usd'',''''),''0'')::numeric; if n<0 or n>50 then raise exception ''price''; end if; c := c||jsonb_build_object(''reward_usd'',n); end if;
'||a); execute d;
 -- drivers' cash is what they really collect
 d := pg_get_functiondef('public.ay_admin_state'::regproc); a := 'sum(price)'; if position(a in d)=0 then raise 'x2'; end if; d := replace(d,a,'sum(ay.pay(b))'); execute d;
 -- "done" message tells the points
 d := pg_get_functiondef('ay.step'::regproc); a := '''Thanks for ordering with Ayoub Moto.'',''شكراً لأنك طلبت من أيوب موتو.'''; if position(a in d)=0 then raise 'x3'; end if;
 d := replace(d,a,'''Thanks for ordering with Ayoub Moto.''||case when o.customer_id is not null and (select (v->>''pts_order'')::int from ay.settings)>0 then '' You earned ''||(select v->>''pts_order'' from ay.settings)||'' points.'' else '''' end,''شكراً لأنك طلبت من أيوب موتو.''||case when o.customer_id is not null and (select (v->>''pts_order'')::int from ay.settings)>0 then '' ربحت ''||(select v->>''pts_order'' from ay.settings)||'' نقاط.'' else '''' end'); execute d;
 -- price shown to the customer after his discount
 d := pg_get_functiondef('ay.accept'::regproc); a := 'trim_scale(o.price)'; if position(a in d)=0 then raise 'x4'; end if; d := replace(d,a,'ay.pay(o)'); execute d;
end $m$;
revoke all on all functions in schema ay from public, anon, authenticated;;

create or replace function public.ay_driver_ping(tok text, la float8 default null, ln float8 default null) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare d uuid := ay.who(tok,'driver'); me ay.drivers; c jsonb; begin
 update ay.drivers set last_seen=now(), lat=coalesce(la,lat), lng=case when la is null then lng else ln end, loc_at=case when la is null then loc_at else now() end where id=d returning * into me;
 perform ay.tick(); select v into c from ay.settings;
 return jsonb_build_object('on',me.online,
  'offer',(select jsonb_strip_nulls(jsonb_build_object('id',o.id,'no',o.no,'type',o.type,'from',o.from_text,'to',o.to_text,'price',trim_scale(o.price),'left',case when o.offer_until is not null then greatest(0,round(extract(epoch from o.offer_until-now()))) end)) from ay.orders o where o.offer_to=d and o.status='offered' order by o.created_at limit 1),
  'jobs',coalesce((select jsonb_agg(o.no) from ay.orders o where o.driver_id=d and o.status in('accepted','arrived','picked')),'[]'),
  'pool',case when me.online and (c->>'pool')::boolean then coalesce((select jsonb_agg(jsonb_build_object('no',o.no,'from',o.from_text,'to',o.to_text)) from (select * from ay.orders o where o.status='new' and (o.at is null or o.at<=now()+make_interval(mins=>(c->>'lead_min')::int)) order by o.no desc limit 5) o),'[]') else '[]'::jsonb end); end $$;
create or replace function public.ay_admin_watch(tok text) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
begin perform ay.who(tok,'admin'); perform ay.tick();
 return coalesce((select jsonb_agg(jsonb_build_object('no',x.no,'type',x.type,'s',x.status,'from',x.from_text,'to',x.to_text,'name',x.name,'src',x.source,'need',x.alerted and x.status='new','by',x.cancel_by)) from (select * from ay.orders where created_at>now()-interval '3 hours' or (status='new' and alerted) order by no desc limit 15) x),'[]'); end $$;;
create table ay.photos(id uuid primary key default gen_random_uuid(), data text not null, at timestamptz not null default now());
create table ay.places(id uuid primary key default gen_random_uuid(), customer_id uuid not null references ay.customers(id) on delete cascade, kind text not null check(kind in('home','work','other')), label text not null, txt text not null, lat float8, lng float8, at timestamptz not null default now());
create index on ay.places(customer_id);
create table ay.promos(code text primary key, usd numeric not null, max_uses int, per_user int not null default 1, first_only boolean not null default false, until date, active boolean not null default true, created_at timestamptz not null default now());
create table ay.reports(id bigserial primary key, customer_id uuid references ay.customers(id) on delete cascade, order_id uuid references ay.orders(id) on delete set null, topic text not null, txt text, open boolean not null default true, at timestamptz not null default now(), closed_at timestamptz);
create index on ay.reports(customer_id); create index on ay.reports(order_id);
do $$ declare t text; begin foreach t in array array['photos','places','promos','reports'] loop execute format('alter table ay.%I enable row level security', t); end loop; end $$;
alter table ay.customers add column photo uuid references ay.photos(id) on delete set null;
alter table ay.drivers add column photo uuid references ay.photos(id) on delete set null, add column moto text, add column plate text;
alter table ay.orders add column rate int check(rate between 1 and 5), add column rate_tags text[], add column rate_text text, add column rated_at timestamptz, add column c_rate int check(c_rate between 1 and 5), add column promo text;
create index on ay.customers(photo); create index on ay.drivers(photo); create index on ay.orders(promo);

create or replace function ay.stars_d(d uuid) returns jsonb language sql stable set search_path = ay, pg_catalog as $$ select jsonb_strip_nulls(jsonb_build_object('avg',round(avg(rate),1),'n',count(rate),'trips',count(*))) from ay.orders where driver_id=d and status='done' $$;
create or replace function ay.stars_c(c uuid) returns jsonb language sql stable set search_path = ay, pg_catalog as $$ select jsonb_strip_nulls(jsonb_build_object('avg',round(avg(c_rate),1),'n',count(c_rate),'trips',count(*))) from ay.orders where customer_id=c and status='done' $$;

create or replace function ay.card(o ay.orders, full_info boolean) returns jsonb language sql stable set search_path = ay, pg_catalog as $$
 select jsonb_strip_nulls(jsonb_build_object('id',o.id,'no',o.no,'type',o.type,'status',o.status,'from',o.from_text,'fla',o.from_lat,'fln',o.from_lng,'to',o.to_text,'tla',o.to_lat,'tln',o.to_lng,
  'item',o.item,'note',o.note,'at',o.at,'km',o.km,'price',trim_scale(o.price),'price_by',o.price_by,'pay',ay.pay(o),'off',case when o.discount>0 then trim_scale(o.discount) end,'pts_used',nullif(o.pts_used,0),'promo',o.promo,'rate',o.rate,'created',o.created_at,'left',case when o.offer_until is not null then greatest(0,round(extract(epoch from o.offer_until-now()))) end,'done',o.done_at,'manual',o.manual,
  'name',case when full_info then o.name else split_part(o.name,' ',1) end,'phone',case when full_info then o.phone end,'to_name',case when full_info then o.to_name end,'to_phone',case when full_info then o.to_phone end)) $$;

create or replace function ay.put_photo(old uuid, d text) returns uuid language plpgsql security definer set search_path = ay, pg_catalog as $$
declare i uuid; begin
 if coalesce(d,'')<>'' then
  if length(d)>70000 or d !~ '^data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/]+=*$' then raise exception 'photo'; end if;
  insert into ay.photos(data) values(d) returning id into i; end if;
 if old is not null then delete from ay.photos where id=old; end if; return i; end $$;
create or replace function public.ay_photo(i uuid) returns text language sql stable security definer set search_path = ay, pg_catalog as $$ select data from ay.photos where id=i $$;

/* ---------- customer ---------- */
create or replace function public.ay_me(tok text) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare c uuid := ay.cust(tok); begin perform ay.tick();
 return (select jsonb_build_object('name',u.name,'phone',u.phone,'photo',u.photo,'since',u.created_at,'points',ay.bal(c),'done',(select count(*) from ay.orders where customer_id=c and status='done'),'stars',ay.stars_c(c),
  'places',coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'kind',p.kind,'label',p.label,'txt',p.txt,'la',p.lat,'ln',p.lng) order by case p.kind when 'home' then 1 when 'work' then 2 else 3 end, p.at) from ay.places p where p.customer_id=c),'[]'),
  'orders',coalesce((select jsonb_agg(x.j) from (select (ay.card(o,true)-'id'-'manual'-'left')||jsonb_build_object('token',o.token,'earned',(select n from ay.points p where p.order_id=o.id and p.why='order'),'driver',(select d.name from ay.drivers d where d.id=o.driver_id)) j from ay.orders o where o.customer_id=c order by o.created_at desc limit 40) x),'[]'),
  'log',coalesce((select jsonb_agg(x.j) from (select jsonb_build_object('n',p.n,'why',p.why,'at',p.at,'no',(select no from ay.orders where id=p.order_id)) j from ay.points p where p.customer_id=c order by p.id desc limit 40) x),'[]')) from ay.customers u where u.id=c); end $$;

create or replace function public.ay_me_photo(tok text, d text) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare c uuid := ay.cust(tok); o uuid; i uuid; begin select photo into o from ay.customers where id=c for update; update ay.customers set photo=null where id=c; i := ay.put_photo(o,d); update ay.customers set photo=i where id=c; return jsonb_build_object('photo',i); end $$;

create or replace function public.ay_place_save(tok text, p jsonb) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare c uuid := ay.cust(tok); i uuid := nullif(p->>'id','')::uuid; k text := coalesce(p->>'kind','other'); x text := left(trim(coalesce(p->>'txt','')),200); l text := left(trim(coalesce(p->>'label','')),30); a float8 := (p->>'la')::float8; n float8 := (p->>'ln')::float8; begin
 if k not in('home','work','other') then raise exception 'kind'; end if; if length(x)<2 then raise exception 'from'; end if;
 if k='other' and length(l)<1 then raise exception 'label'; end if;
 if a is null or n is null or a not between 33 and 34.8 or n not between 35 and 36.7 then a:=null; n:=null; end if;
 if i is not null then update ay.places set label=l,txt=x,lat=a,lng=n where id=i and customer_id=c; if not found then raise exception 'gone'; end if; return jsonb_build_object('id',i); end if;
 if k<>'other' then delete from ay.places where customer_id=c and kind=k; end if;
 if (select count(*) from ay.places where customer_id=c)>=12 then raise exception 'many'; end if;
 insert into ay.places(customer_id,kind,label,txt,lat,lng) values(c,k,l,x,a,n) returning id into i; return jsonb_build_object('id',i); end $$;
create or replace function public.ay_place_drop(tok text, i uuid) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare c uuid := ay.cust(tok); begin delete from ay.places where id=i and customer_id=c; return '{"ok":true}'; end $$;

create or replace function ay.promo_ok(c uuid, k text) returns ay.promos language plpgsql stable security definer set search_path = ay, pg_catalog as $$
declare r ay.promos; begin
 select * into r from ay.promos where code=upper(trim(coalesce(k,''))) and active and (until is null or until >= (now() at time zone 'Asia/Beirut')::date); if not found then raise exception 'promo'; end if;
 if r.max_uses is not null and (select count(*) from ay.orders where promo=r.code and status<>'cancelled')>=r.max_uses then raise exception 'promo_end'; end if;
 if (select count(*) from ay.orders where promo=r.code and customer_id=c and status<>'cancelled')>=r.per_user then raise exception 'promo_used'; end if;
 if r.first_only and exists(select 1 from ay.orders where customer_id=c and status='done') then raise exception 'promo_first'; end if;
 return r; end $$;
create or replace function public.ay_promo_check(tok text, code text) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare c uuid := ay.cust(tok); r ay.promos; i text := 'p:'||c; begin
 if (select count(*) from ay.hits where who=i and at>now()-interval '1 hour')>=30 then raise exception 'busy'; end if; insert into ay.hits(who) values(i);
 begin r := ay.promo_ok(c,ay_promo_check.code); exception when raise_exception then return jsonb_build_object('error',sqlerrm); end;
 return jsonb_build_object('code',r.code,'usd',trim_scale(r.usd)); end $$;

create or replace function public.ay_order_create(tok text, p jsonb) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare c uuid := ay.cust(tok); u ay.customers; o ay.orders; s jsonb; i text := 'o:'||ay.ip(); r ay.promos; begin
 select v into s from ay.settings; if not (s->>'open')::boolean then raise exception 'closed'; end if;
 select * into u from ay.customers where id=c for update;
 if (select count(*) from ay.hits where who=i and at>now()-interval '1 hour')>=20 or (select count(*) from ay.orders where created_at>now()-interval '1 hour' and source='web')>=150 then raise exception 'busy'; end if;
 if (select count(*) from ay.orders where (customer_id=c or phone=u.phone) and status not in('done','cancelled'))>=2 then raise exception 'active'; end if;
 if (select count(*) from ay.orders where (customer_id=c or phone=u.phone) and created_at>now()-interval '1 hour')>=5 then raise exception 'busy'; end if;
 if (p->>'points')::boolean and ((s->>'reward_pts')::int<=0 or (s->>'reward_usd')::numeric<=0 or ay.bal(c)<(s->>'reward_pts')::int) then raise exception 'points'; end if;
 if nullif(trim(p->>'promo'),'') is not null then
  if (p->>'points')::boolean then raise exception 'one'; end if;
  perform 1 from ay.promos where code=upper(trim(p->>'promo')) for update; r := ay.promo_ok(c,p->>'promo'); end if;
 o := ay.make(p||jsonb_build_object('name',u.name,'phone','+'||u.phone),'web'); insert into ay.hits(who) values(i);
 update ay.orders set customer_id=c, promo=r.code, discount=coalesce(r.usd,0) where id=o.id;
 if (p->>'points')::boolean then
  update ay.orders set discount=(s->>'reward_usd')::numeric, pts_used=(s->>'reward_pts')::int where id=o.id;
  insert into ay.points(customer_id,order_id,n,why) values(c,o.id,-(s->>'reward_pts')::int,'reward'); end if;
 return jsonb_build_object('token',o.token,'no',o.no); end $$;

create or replace function public.ay_order_get(t uuid) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare o ay.orders; d ay.drivers; j jsonb; begin
 perform ay.tick();
 select * into o from ay.orders where token=t; if not found then raise exception 'missing'; end if;
 j := ay.card(o,true) - 'left' - 'manual' - 'id' || jsonb_build_object('cancel_by',o.cancel_by,'earned',(select n from ay.points where order_id=o.id and why='order'),'acc',o.customer_id is not null);
 if o.driver_id is not null and o.status in('accepted','arrived','picked','done') then
  select * into d from ay.drivers where id=o.driver_id;
  j := j || jsonb_build_object('driver', jsonb_strip_nulls(jsonb_build_object('name',d.name,'photo',d.photo,'moto',d.moto,'plate',d.plate,'stars',ay.stars_d(d.id))) || case when o.status<>'done' then jsonb_strip_nulls(jsonb_build_object('phone',d.phone,
    'lat',case when d.loc_at>now()-interval '5 minutes' then d.lat end,'lng',case when d.loc_at>now()-interval '5 minutes' then d.lng end)) else '{}'::jsonb end);
 end if; return j; end $$;

create or replace function public.ay_rate(tok text, t uuid, n int, tags text[] default null, txt text default null) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare c uuid := ay.cust(tok); o ay.orders; begin
 if n is null or n not between 1 and 5 then raise exception 'rate'; end if;
 select * into o from ay.orders where token=t and customer_id=c for update; if not found or o.status<>'done' or o.driver_id is null or o.done_at<now()-interval '14 days' then raise exception 'gone'; end if;
 if o.rate is not null then raise exception 'rated'; end if;
 update ay.orders set rate=n, rated_at=now(), rate_text=nullif(left(trim(coalesce(txt,'')),400),''), rate_tags=(select array_agg(distinct x) from unnest(tags) x where x in('polite','safe','fast','clean','late','unsafe','rude','price','careless')) where id=o.id;
 if n<=2 then perform ay.notify('admin',null,o.id,n||' stars for order #'||o.no,n||' نجوم للطلب #'||o.no,o.name||': '||coalesce(nullif(trim(txt),''),(select name from ay.drivers where id=o.driver_id)),o.name||': '||coalesce(nullif(trim(txt),''),(select name from ay.drivers where id=o.driver_id)),'/admin','r'||o.no); end if;
 return '{"ok":true}'; end $$;

create or replace function public.ay_report(tok text, t uuid, topic text, txt text) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare c uuid := ay.cust(tok); o ay.orders; u text; begin
 if topic not in('lost','price','driver','late','app','other') then raise exception 'topic'; end if; if length(trim(coalesce(txt,'')))<3 then raise exception 'txt'; end if;
 if (select count(*) from ay.reports where customer_id=c and at>now()-interval '1 day')>=5 then raise exception 'busy'; end if;
 if t is not null then select * into o from ay.orders where token=t and customer_id=c; if not found then raise exception 'gone'; end if; end if;
 insert into ay.reports(customer_id,order_id,topic,txt) values(c,o.id,topic,left(trim(txt),600)); select name into u from ay.customers where id=c;
 perform ay.notify('admin',null,null,u||' needs help',u||' بدو مساعدة',left(trim(txt),120),left(trim(txt),120),'/admin','help'); return '{"ok":true}'; end $$;

create or replace function public.ay_me_delete(tok text, pass text) returns jsonb language plpgsql security definer set search_path = ay, extensions, pg_catalog as $$
declare c uuid := ay.cust(tok); u ay.customers; begin select * into u from ay.customers where id=c for update;
 if crypt(coalesce(pass,''),u.pass_hash)<>u.pass_hash then raise exception 'wrong'; end if;
 if exists(select 1 from ay.orders where customer_id=c and status not in('done','cancelled')) then raise exception 'openorder'; end if;
 update ay.orders set name='Deleted account',phone='',to_name=null,to_phone=null,note=null,from_lat=null,from_lng=null,to_lat=null,to_lng=null,rate_text=null where customer_id=c;
 if u.photo is not null then delete from ay.photos where id=u.photo; end if; delete from ay.customers where id=c; return '{"ok":true}'; end $$;

/* ---------- driver ---------- */
create or replace function public.ay_driver_state(tok text, la float8 default null, ln float8 default null) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare d uuid := ay.who(tok,'driver'); me ay.drivers; c jsonb; begin
 update ay.drivers set last_seen=now(), lat=coalesce(la,lat), lng=case when la is null then lng else ln end, loc_at=case when la is null then loc_at else now() end where id=d returning * into me;
 perform ay.tick(); select v into c from ay.settings;
 return jsonb_build_object('me',jsonb_build_object('name',me.name,'phone',me.phone,'online',me.online,'photo',me.photo,'moto',me.moto,'plate',me.plate,'stars',ay.stars_d(d)),'secs',c->'offer_secs','mode',c->'mode','office',c->'phones',
  'offer',(select ay.card(o,false)||case when o.customer_id is not null then jsonb_build_object('cstars',ay.stars_c(o.customer_id)) else '{}'::jsonb end from ay.orders o where o.offer_to=d and o.status='offered' order by o.created_at limit 1),
  'jobs',coalesce((select jsonb_agg(ay.card(o,true)||jsonb_build_object('photo',(select u.photo from ay.customers u where u.id=o.customer_id)) order by o.accepted_at) from ay.orders o where o.driver_id=d and o.status in('accepted','arrived','picked')),'[]'),
  'pool',case when me.online and (c->>'pool')::boolean then coalesce((select jsonb_agg(ay.card(o,false) order by coalesce(o.at,o.created_at)) from ay.orders o where o.status='new' and (o.at is null or o.at<=now()+make_interval(mins=>(c->>'lead_min')::int))),'[]') else '[]'::jsonb end,
  'ask',(select jsonb_build_object('id',o.id,'no',o.no,'name',split_part(o.name,' ',1)) from ay.orders o where o.driver_id=d and o.status='done' and o.customer_id is not null and o.c_rate is null and o.done_at>now()-interval '2 hours' order by o.done_at desc limit 1),
  'today',coalesce((select jsonb_agg(ay.card(o,false) order by o.done_at desc) from ay.orders o where o.driver_id=d and o.status='done' and o.done_at>=ay.today()),'[]')); end $$;
create or replace function public.ay_driver_rate(tok text, oid uuid, n int) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare d uuid := ay.who(tok,'driver'); begin if n is null or n not between 1 and 5 then raise exception 'rate'; end if;
 update ay.orders set c_rate=n where id=oid and driver_id=d and status='done' and c_rate is null and done_at>now()-interval '2 days'; if not found then raise exception 'gone'; end if; return '{"ok":true}'; end $$;
create or replace function public.ay_driver_save(tok text, moto text, plate text) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare d uuid := ay.who(tok,'driver'); begin update ay.drivers set moto=nullif(left(trim(ay_driver_save.moto),40),''),plate=nullif(left(trim(ay_driver_save.plate),20),'') where id=d; return '{"ok":true}'; end $$;
create or replace function public.ay_driver_photo(tok text, d text) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare w uuid := ay.who(tok,'driver'); o uuid; i uuid; begin select photo into o from ay.drivers where id=w for update; update ay.drivers set photo=null where id=w; i := ay.put_photo(o,d); update ay.drivers set photo=i where id=w; return jsonb_build_object('photo',i); end $$;
create or replace function public.ay_driver_money(tok text) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare d uuid := ay.who(tok,'driver'); begin return jsonb_build_object(
 'days',(select jsonb_agg(jsonb_build_object('d',g::date,'n',coalesce(x.n,0),'c',coalesce(x.c,0)) order by g) from generate_series((now() at time zone 'Asia/Beirut')::date-6,(now() at time zone 'Asia/Beirut')::date,interval '1 day') g left join (select (done_at at time zone 'Asia/Beirut')::date dd,count(*) n,trim_scale(sum(ay.pay(o))) c from ay.orders o where driver_id=d and status='done' and done_at>now()-interval '9 days' group by 1) x on x.dd=g::date),
 'month',(select jsonb_build_object('n',count(*),'c',trim_scale(coalesce(sum(ay.pay(o)),0))) from ay.orders o where driver_id=d and status='done' and done_at>=date_trunc('month',now() at time zone 'Asia/Beirut') at time zone 'Asia/Beirut'),
 'list',coalesce((select jsonb_agg(x.j) from (select ay.card(o,false)-'rate' j from ay.orders o where driver_id=d and status='done' order by done_at desc limit 40) x),'[]'),
 'split',(select jsonb_object_agg(rate,n) from (select rate,count(*) n from ay.orders where driver_id=d and rate is not null group by rate) y),
 'words',coalesce((select jsonb_agg(z.j) from (select jsonb_build_object('n',rate,'tags',rate_tags,'txt',rate_text,'at',rated_at::date) j from ay.orders where driver_id=d and rate is not null and (rate_text is not null or rate_tags is not null) order by rated_at desc limit 15) z),'[]')); end $$;

/* ---------- admin ---------- */
create or replace function public.ay_admin_state(tok text) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
begin perform ay.who(tok,'admin'); perform ay.tick();
 return jsonb_build_object('settings',(select v from ay.settings),'help',(select count(*) from ay.reports where open),
  'orders',coalesce((select jsonb_agg(ay.card(o,true)||jsonb_build_object('token',o.token,'lang',o.lang,'driver_id',o.driver_id,'offer_to',o.offer_to,'source',o.source,'cancel_by',o.cancel_by,'accepted',o.accepted_at,
     'tried',(select count(*) from ay.offers f where f.order_id=o.id and f.result in('declined','expired'))) order by o.created_at desc) from ay.orders o where o.status not in('done','cancelled') or o.created_at>=ay.today()),'[]'),
  'drivers',coalesce((select jsonb_agg(jsonb_build_object('id',d.id,'name',d.name,'phone',d.phone,'photo',d.photo,'moto',d.moto,'plate',d.plate,'stars',ay.stars_d(d.id),'active',d.active,'online',d.online,'seen',d.last_seen,'lat',case when d.loc_at>now()-interval '15 minutes' then d.lat end,'lng',case when d.loc_at>now()-interval '15 minutes' then d.lng end,
     'push',exists(select 1 from ay.subs s where s.driver_id=d.id),'busy',exists(select 1 from ay.orders b where b.driver_id=d.id and b.status in('accepted','arrived','picked')),
     'jobs',(select count(*) from ay.orders b where b.driver_id=d.id and b.status='done' and b.done_at>=ay.today()),'cash',(select trim_scale(coalesce(sum(ay.pay(b)),0)) from ay.orders b where b.driver_id=d.id and b.status='done' and b.done_at>=ay.today())) order by d.active desc,d.online desc,d.name) from ay.drivers d),'[]')); end $$;

create or replace function public.ay_admin_care(tok text) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
begin perform ay.who(tok,'admin'); return jsonb_build_object(
 'reports',coalesce((select jsonb_agg(x.j) from (select jsonb_build_object('id',r.id,'topic',r.topic,'txt',r.txt,'open',r.open,'at',r.at,'name',u.name,'phone',u.phone,'no',o.no,'driver',d.name) j from ay.reports r left join ay.customers u on u.id=r.customer_id left join ay.orders o on o.id=r.order_id left join ay.drivers d on d.id=o.driver_id order by r.open desc,r.id desc limit 80) x),'[]'),
 'reviews',coalesce((select jsonb_agg(x.j) from (select jsonb_build_object('no',o.no,'n',o.rate,'tags',o.rate_tags,'txt',o.rate_text,'at',o.rated_at,'name',o.name,'phone',o.phone,'driver',d.name) j from ay.orders o join ay.drivers d on d.id=o.driver_id where o.rate is not null order by o.rated_at desc limit 100) x),'[]'),
 'avg',(select round(avg(rate),1) from ay.orders where rate is not null),
 'promos',coalesce((select jsonb_agg(jsonb_build_object('code',p.code,'usd',trim_scale(p.usd),'max',p.max_uses,'per',p.per_user,'first',p.first_only,'until',p.until,'active',p.active,'used',(select count(*) from ay.orders where promo=p.code and status<>'cancelled')) order by p.active desc,p.created_at desc) from ay.promos p),'[]')); end $$;
create or replace function public.ay_admin_report(tok text, i bigint, op boolean) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
begin perform ay.who(tok,'admin'); update ay.reports set open=op,closed_at=case when op then null else now() end where id=i; return '{"ok":true}'; end $$;
create or replace function public.ay_admin_promo(tok text, p jsonb) returns jsonb language plpgsql security definer set search_path = ay, pg_catalog as $$
declare k text := upper(regexp_replace(coalesce(p->>'code',''),'\s','','g')); u numeric := (p->>'usd')::numeric; m int := nullif(p->>'max','')::int; r int := coalesce(nullif(p->>'per','')::int,1); begin perform ay.who(tok,'admin');
 if p ? 'active' and not p ? 'usd' then update ay.promos set active=(p->>'active')::boolean where code=k; return '{"ok":true}'; end if;
 if k !~ '^[A-Z0-9]{3,16}$' then raise exception 'code'; end if; if u is null or u<=0 or u>50 then raise exception 'usd'; end if; if m<1 or r<1 then raise exception 'uses'; end if;
 insert into ay.promos(code,usd,max_uses,per_user,first_only,until) values(k,u,m,r,coalesce((p->>'first')::boolean,false),nullif(p->>'until','')::date) on conflict(code) do nothing; if not found then raise exception 'code_taken'; end if; return '{"ok":true}'; end $$;

do $m$ declare d text; a text; begin
 d := pg_get_functiondef('public.ay_admin_driver'::regproc); a := ' delete from ay.fails where who=''d:''||ph;'; if position(a in d)=0 then raise 'x1'; end if;
 d := replace(d,a,' if p ? ''moto'' then update ay.drivers set moto=nullif(left(trim(p->>''moto''),40),''''),plate=nullif(left(trim(p->>''plate''),20),'''') where id=i; end if;'||a); execute d;
 d := pg_get_functiondef('public.ay_admin_watch'::regproc); a := ' limit 15) x),''[]'');'; if position(a in d)=0 then raise 'x2'; end if;
 d := replace(d,a,' limit 15) x),''[]'') || coalesce((select jsonb_agg(jsonb_build_object(''no'',1000000+r.id,''s'',''report'',''src'',''report'',''name'',coalesce(u.name,''''),''from'',left(r.txt,120),''to'','''',''need'',false)) from ay.reports r left join ay.customers u on u.id=r.customer_id where r.open and r.at>now()-interval ''3 hours''),''[]'');'); execute d;
end $m$;
revoke all on all functions in schema ay from public, anon, authenticated;
CREATE OR REPLACE FUNCTION public.ay_admin_watch(tok text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'ay', 'pg_catalog'
AS $function$
begin perform ay.who(tok,'admin'); perform ay.tick();
 return coalesce((select jsonb_agg(jsonb_build_object('no',x.no,'type',x.type,'s',x.status,'from',x.from_text,'to',x.to_text,'name',x.name,'src',x.source,'need',x.alerted and x.status='new','by',x.cancel_by)) from (select * from ay.orders where created_at>now()-interval '3 hours' or (status='new' and alerted) order by no desc limit 15) x),'[]') || coalesce((select jsonb_agg(jsonb_build_object('no',1000000+r.id,'s','report','src','report','name',coalesce(u.name,''),'from',left(r.txt,120),'to','','need',false)) from ay.reports r left join ay.customers u on u.id=r.customer_id where r.open and r.at>now()-interval '3 hours'),'[]') || coalesce((select jsonb_agg(jsonb_build_object('no',2000000+o.no,'s','stars','src','stars','name',o.name,'from',o.rate||'/5, '||coalesce(d.name,'')||coalesce(': '||left(o.rate_text,120),''),'to','','need',false)) from ay.orders o left join ay.drivers d on d.id=o.driver_id where o.rate<=2 and o.rated_at>now()-interval '3 hours'),'[]'); end $function$;
