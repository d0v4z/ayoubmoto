/* Ayoub Moto: receives phone notifications */
self.addEventListener('install',function(){self.skipWaiting();});
self.addEventListener('activate',function(e){e.waitUntil(self.clients.claim());});
self.addEventListener('push',function(e){
 var d={};try{d=e.data.json();}catch(x){}
 var offer=d.role==='driver'&&d.tag==='offer';
 e.waitUntil(Promise.all([
  self.registration.showNotification(d.title||'Ayoub Moto',{body:d.body||'',icon:'/img/'+(d.role==='driver'?'driver':d.role==='admin'?'admin':'icon')+'-192.png',badge:'/img/badge-96.png',tag:d.tag||'ay',renotify:true,requireInteraction:offer,vibrate:offer?[300,100,300,100,300]:[150,80,150],lang:d.lang,dir:d.lang==='ar'?'rtl':'ltr',data:{url:d.url||'/'}}),
  self.clients.matchAll({type:'window',includeUncontrolled:true}).then(function(cs){cs.forEach(function(c){c.postMessage({ay:1,role:d.role,tag:d.tag});});})]));
});
self.addEventListener('notificationclick',function(e){
 e.notification.close();var u=new URL(e.notification.data&&e.notification.data.url||'/',self.location.origin);
 e.waitUntil(self.clients.matchAll({type:'window',includeUncontrolled:true}).then(function(cs){
  for(var i=0;i<cs.length;i++)if(new URL(cs[i].url).pathname===u.pathname)return cs[i].focus();
  return self.clients.openWindow(u.href);}));
});
