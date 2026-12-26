package com.ayoubmoto.app;

import android.Manifest;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.pm.ServiceInfo;
import android.location.Location;
import android.location.LocationListener;
import android.location.LocationManager;
import android.media.AudioAttributes;
import android.media.MediaPlayer;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.IBinder;
import android.os.Looper;
import android.os.PowerManager;
import android.os.VibrationEffect;
import android.os.Vibrator;
import android.util.Log;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import org.json.JSONArray;
import org.json.JSONObject;

/** Keeps checking for orders while the phone is locked, and rings. Runs only while there is something to watch. */
public class Watch extends Service implements LocationListener {
    static final int ID_ON = 1, ID_OFFER = 2, ID_ORDER = 3;
    private static MediaPlayer horn;
    private static Vibrator buzz;
    private static volatile String ringing = "";

    private final Object gate = new Object();
    private volatile boolean run;
    private volatile Location here;
    private Thread loop;
    private PowerManager.WakeLock lock;
    private NotificationManager nm;
    private String shown = "", last = "", lastTok = "";
    private JSONArray jobs;
    private final HashSet<Integer> pool = new HashSet<>();
    private Map<Integer, String> seen;

    static void start(Context c) {
        try { c.startForegroundService(new Intent(c, Watch.class)); } catch (Exception e) { Log.w("Ayoub", "start", e); }
    }
    static void stop(Context c) { quiet(c); c.stopService(new Intent(c, Watch.class)); }

    @Override public IBinder onBind(Intent i) { return null; }

    @Override public void onCreate() {
        nm = getSystemService(NotificationManager.class);
        channels(this);
        lock = getSystemService(PowerManager.class).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "ayoub:watch");
        lock.setReferenceCounted(false);
    }

    static void channels(Context c) {
        NotificationManager n = c.getSystemService(NotificationManager.class);
        n.createNotificationChannel(new NotificationChannel(App.CH_ON, App.t(c, "Running", "شغّال"), NotificationManager.IMPORTANCE_LOW));
        NotificationChannel r = new NotificationChannel(App.CH_RING, App.t(c, "Incoming orders", "الطلبات الجاية"), NotificationManager.IMPORTANCE_HIGH);
        r.setSound(null, null);
        r.setLockscreenVisibility(Notification.VISIBILITY_PUBLIC);
        n.createNotificationChannel(r);
        NotificationChannel w = new NotificationChannel(App.CH_NEWS, App.t(c, "New orders", "طلبات جديدة"), NotificationManager.IMPORTANCE_HIGH);
        w.setSound(Uri.parse("android.resource://" + c.getPackageName() + "/" + R.raw.horn), new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION).build());
        w.enableVibration(true);
        n.createNotificationChannel(w);
        n.createNotificationChannel(new NotificationChannel(App.CH_ORDER, App.t(c, "Your order", "طلبك"), NotificationManager.IMPORTANCE_HIGH));
    }

    @Override public int onStartCommand(Intent i, int flags, int id) {
        String role = App.role(this);
        String a = i == null ? null : i.getAction();
        if (!foreground(role, "driver".equals(role) ? App.t(this, "You're online", "إنت أونلاين") : "admin".equals(role) ? App.t(this, "Watching for orders", "ناطرين الطلبات") : App.t(this, "Following your order", "عم نتابع طلبك"))) { stopSelf(); return START_NOT_STICKY; }
        if ("no".equals(a) || "yes".equals(a)) answer(i.getStringExtra("oid"), "yes".equals(a));
        if ("driver".equals(role)) locate();
        lock.acquire(12 * 3600 * 1000L);
        if (loop == null || !loop.isAlive()) { run = true; loop = new Thread(this::work, "watch"); loop.start(); }
        else poke();
        return START_STICKY;
    }

    private boolean foreground(String role, String text) {
        shown = text;
        Notification n = base(App.CH_ON, text, null).setOngoing(true).setOnlyAlertOnce(true).build();
        try {
            if (Build.VERSION.SDK_INT >= 34) {
                boolean loc = "driver".equals(role) && may(Manifest.permission.ACCESS_FINE_LOCATION);
                try { startForeground(ID_ON, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE | (loc ? ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION : 0)); }
                catch (SecurityException e) { startForeground(ID_ON, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE); }
            } else if (Build.VERSION.SDK_INT >= 29 && "driver".equals(role)) startForeground(ID_ON, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION);
            else startForeground(ID_ON, n);
            return true;
        } catch (Exception e) { Log.w("Ayoub", "foreground", e); return false; }
    }

    private void status(String text) {
        if (text.equals(shown)) return;
        shown = text;
        nm.notify(ID_ON, base(App.CH_ON, text, null).setOngoing(true).setOnlyAlertOnce(true).build());
    }

    private Notification.Builder base(String ch, String title, String body) {
        Notification.Builder b = new Notification.Builder(this, ch).setSmallIcon(R.drawable.badge).setColor(0xffdc1a1f).setContentTitle(title).setContentIntent(open(0, false)).setShowWhen(!App.CH_ON.equals(ch));
        if (Build.VERSION.SDK_INT >= 31) b.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE);
        if (body != null) b.setContentText(body).setStyle(new Notification.BigTextStyle().bigText(body));
        return b;
    }

    private PendingIntent open(int code, boolean ring) {
        Intent i = new Intent(this, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP).putExtra("ring", ring);
        return PendingIntent.getActivity(this, code, i, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }

    private boolean may(String p) { return checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED; }

    private void poke() { synchronized (gate) { gate.notifyAll(); } }

    private void work() {
        String role = App.role(this);
        while (run) {
            long wait;
            try { wait = "driver".equals(role) ? driver() : "admin".equals(role) ? admin() : customer(); }
            catch (App.Err e) {
                if ("auth".equals(e.getMessage()) || "missing".equals(e.getMessage())) { App.put(this, "customer".equals(role) ? "order" : "tok", ""); wait = -1; }
                else wait = 9000;
            } catch (Exception e) { Log.i("Ayoub", "check: " + e); wait = 9000; }
            if (wait < 0) break;
            synchronized (gate) { try { gate.wait(wait); } catch (InterruptedException e) { break; } }
        }
        if (run) stopSelf();
    }

    /* ---------- driver ---------- */
    private long driver() throws Exception {
        String tok = App.get(this, "tok");
        if (tok.isEmpty() || !"1".equals(App.get(this, "online"))) { quiet(this); return -1; }
        JSONObject a = new JSONObject().put("tok", tok);
        Location l = here;
        if (l != null && System.currentTimeMillis() - l.getTime() < 120000) a.put("la", l.getLatitude()).put("ln", l.getLongitude());
        JSONObject r = new JSONObject(App.rpc(this, "ay_driver_ping", a));
        if (!r.optBoolean("on")) { App.put(this, "online", "0"); quiet(this); return -1; }
        JSONObject o = r.optJSONObject("offer");
        if (o == null) quiet(this); else if (!o.getString("id").equals(ringing)) offer(o);
        JSONArray j = r.getJSONArray("jobs");
        if (jobs != null && !MainActivity.visible) for (int i = 0; i < jobs.length(); i++) {
            boolean still = false;
            for (int k = 0; k < j.length(); k++) still |= j.getInt(k) == jobs.getInt(i);
            if (!still) news(100 + jobs.getInt(i), App.t(this, "Order #" + jobs.getInt(i) + " was cancelled", "انلغى الطلب #" + jobs.getInt(i)), App.t(this, "Open the app to see what's next.", "افتح التطبيق لتشوف شو بعدو."));
        }
        jobs = j;
        JSONArray p = r.getJSONArray("pool");
        for (int i = 0; i < p.length(); i++) {
            JSONObject x = p.getJSONObject(i);
            if (pool.add(x.getInt("no")) && !MainActivity.visible && o == null) news(50, App.t(this, "An order is waiting", "في طلب ناطر"), trip(x));
        }
        status(j.length() > 0 ? App.t(this, "You're online, on an order", "إنت أونلاين، معك طلب") : App.t(this, "You're online, waiting for orders", "إنت أونلاين، ناطرين الطلبات"));
        return o != null ? 3000 : 5000;
    }

    private String trip(JSONObject x) { return App.t(this, x.optString("from") + " → " + x.optString("to"), "من " + x.optString("from") + " إلى " + x.optString("to")); }

    private void offer(JSONObject o) throws Exception {
        ringing = o.getString("id");
        ring(this);
        boolean ride = "ride".equals(o.optString("type"));
        String price = o.has("price") ? "$" + trim(o.getDouble("price")) : "";
        String title = (ride ? App.t(this, "New ride", "توصيلة جديدة") : App.t(this, "New delivery", "ديليفري جديد")) + (price.isEmpty() ? "" : ", \u200e" + price);
        Notification.Builder b = base(App.CH_RING, title, trip(o)).setCategory(Notification.CATEGORY_CALL).setOngoing(true).setVisibility(Notification.VISIBILITY_PUBLIC).setContentIntent(open(1, true)).setFullScreenIntent(open(1, true), true);
        if (o.has("left")) b.setTimeoutAfter((o.getLong("left") + 3) * 1000);
        if (!price.isEmpty()) b.addAction(act("yes", App.t(this, "Accept", "قبول")));
        else b.addAction(new Notification.Action.Builder(null, App.t(this, "Open", "افتح"), open(1, true)).build());
        b.addAction(act("no", App.t(this, "Decline", "رفض")));
        nm.notify(ID_OFFER, b.build());
    }

    private Notification.Action act(String a, String label) {
        Intent i = new Intent(this, Watch.class).setAction(a).putExtra("oid", ringing);
        return new Notification.Action.Builder(null, label, PendingIntent.getForegroundService(this, "yes".equals(a) ? 11 : 12, i, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE)).build();
    }

    private void answer(final String oid, final boolean yes) {
        quiet(this);
        if (oid == null) return;
        new Thread(() -> {
            try {
                App.rpc(this, "ay_driver_respond", new JSONObject().put("tok", App.get(this, "tok")).put("oid", oid).put("yes", yes));
                if (yes) news(60, App.t(this, "It's yours", "صار إلك"), App.t(this, "Tap for the customer's number and directions.", "كبوس لرقم الزبون والطريق."));
            } catch (Exception e) { if (yes) news(60, App.t(this, "This order is gone", "الطلب راح"), App.t(this, "Someone else took it or it was cancelled.", "أخدو غيرك أو انلغى.")); }
            poke();
            MainActivity.nudge();
        }).start();
    }

    static String trim(double d) { return d == Math.rint(d) ? String.valueOf((long) d) : String.format(java.util.Locale.US, "%.2f", d); }

    /* ---------- customer ---------- */
    private long customer() throws Exception {
        String tok = App.get(this, "order");
        if (tok.isEmpty()) return -1;
        if (!tok.equals(lastTok)) { lastTok = tok; last = ""; }
        JSONObject o = new JSONObject(App.rpc(this, "ay_order_get", new JSONObject().put("t", tok)));
        String s = o.getString("status");
        if ("offered".equals(s)) s = "new";
        String d = o.optJSONObject("driver") == null ? "" : o.getJSONObject("driver").optString("name");
        boolean del = "delivery".equals(o.optString("type"));
        String pay = o.has("pay") ? "\u200e$" + trim(o.getDouble("pay")) : "";
        String title, body = "";
        switch (s) {
            case "accepted": title = App.t(this, d + " is on the way", d + " بالطريق لعندك"); body = App.t(this, "Price: " + pay + ". Tap to follow him on the map.", "السعر: " + pay + ". كبوس لتلحقو عالخريطة."); break;
            case "arrived": title = App.t(this, d + " is here", d + " وصل"); body = App.t(this, "He is waiting at " + o.optString("from") + ".", "ناطرك عند " + o.optString("from") + "."); break;
            case "picked": title = del ? App.t(this, d + " has your package", "الغرض مع " + d) : App.t(this, "On the way to " + o.optString("to"), "بالطريق على " + o.optString("to")); break;
            case "done": title = del ? App.t(this, "Delivered", "وصل الغرض") : App.t(this, "You have arrived", "وصلت");
                body = o.optInt("earned") > 0 ? App.t(this, "You earned " + o.optInt("earned") + " points.", "ربحت " + o.optInt("earned") + " نقاط.") : App.t(this, "Thanks for ordering with Ayoub Moto.", "شكراً لأنك طلبت من أيوب موتو."); break;
            case "cancelled": title = App.t(this, "Order #" + o.optInt("no") + " was cancelled", "انلغى الطلب #" + o.optInt("no")); body = "customer".equals(o.optString("cancel_by")) ? "" : App.t(this, "Call us if you still need a moto.", "اتصل فينا إذا بعدك بحاجة لموتو."); break;
            default: title = App.t(this, "Finding you a driver", "عم نلاقيلك سائق");
        }
        boolean end = "done".equals(s) || "cancelled".equals(s);
        if (!last.isEmpty() && !last.equals(s) && !("cancelled".equals(s) && "customer".equals(o.optString("cancel_by"))) && !("picked".equals(s) && !del))
            nm.notify(ID_ORDER, base(App.CH_ORDER, title, body.isEmpty() ? null : body).setAutoCancel(true).build());
        last = s;
        if (end) { App.put(this, "order", ""); return -1; }
        status(title);
        if ("new".equals(s) && !o.isNull("at")) return 30000;
        return "new".equals(s) || "accepted".equals(s) ? 7000 : 12000;
    }

    /* ---------- admin ---------- */
    private long admin() throws Exception {
        String tok = App.get(this, "tok");
        if (tok.isEmpty()) return -1;
        JSONArray l = new JSONArray(App.rpc(this, "ay_admin_watch", new JSONObject().put("tok", tok)));
        Map<Integer, String> now = new HashMap<>();
        int open = 0;
        for (int i = l.length() - 1; i >= 0; i--) {
            JSONObject o = l.getJSONObject(i);
            int no = o.getInt("no");
            String s = o.getString("s"), k = s + (o.optBoolean("need") ? "!" : ""), was = seen == null ? null : seen.get(no);
            now.put(no, k);
            if ("new".equals(s) || "offered".equals(s)) open++;
            if ("report".equals(s)) { if (seen != null && was == null) news(3000 + no % 100000, App.t(this, o.optString("name") + " needs help", o.optString("name") + " بدو مساعدة"), o.optString("from")); continue; }
            if ("stars".equals(s)) { if (seen != null && was == null) news(200000 + no % 100000, App.t(this, "Low rating from " + o.optString("name"), "تقييم واطي من " + o.optString("name")), o.optString("from")); continue; }
            if (seen == null) { if (k.endsWith("!")) need(no, o); continue; }
            if (was == null && "web".equals(o.optString("src"))) news(1000 + no, ("ride".equals(o.optString("type")) ? App.t(this, "New ride #", "توصيلة جديدة #") : App.t(this, "New delivery #", "ديليفري جديد #")) + no, o.optString("name") + ": " + trip(o));
            else if (k.endsWith("!") && (was == null || !was.endsWith("!"))) need(no, o);
            else if ("cancelled".equals(s) && was != null && !was.startsWith("cancelled") && !"admin".equals(o.optString("by"))) news(1000 + no, App.t(this, "Order #" + no + " cancelled", "انلغى الطلب #" + no), o.optString("name") + ": " + trip(o));
        }
        seen = now;
        status(open > 0 ? App.t(this, "Orders waiting: " + open, "طلبات ناطرة: " + open) : App.t(this, "Watching for orders", "ناطرين الطلبات"));
        return 8000;
    }

    private void need(int no, JSONObject o) { news(1000 + no, App.t(this, "Order #" + no + " needs a driver", "الطلب #" + no + " بدو سائق"), trip(o)); }

    private void news(int id, String title, String body) { nm.notify(id, base(App.CH_NEWS, title, body).setAutoCancel(true).build()); }

    /* ---------- ringing ---------- */
    static synchronized void ring(Context c) {
        hush();
        try {
            horn = new MediaPlayer();
            horn.setAudioAttributes(new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build());
            horn.setDataSource(c, Uri.parse("android.resource://" + c.getPackageName() + "/" + R.raw.horn));
            horn.setLooping(true);
            horn.prepare();
            horn.start();
        } catch (Exception e) { Log.w("Ayoub", "horn", e); }
        try {
            buzz = c.getSystemService(Vibrator.class);
            buzz.vibrate(VibrationEffect.createWaveform(new long[]{0, 400, 200, 400, 1100}, 0), new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build());
        } catch (Exception ignored) { }
    }
    private static void hush() {
        if (horn != null) { try { horn.release(); } catch (Exception ignored) { } horn = null; }
        if (buzz != null) { buzz.cancel(); buzz = null; }
    }
    /** Stops the ringing but remembers the order, so it doesn't start again for the same one. */
    static synchronized void mute() { hush(); }
    static synchronized void quiet(Context c) {
        hush();
        if (ringing.isEmpty()) return;
        ringing = "";
        c.getSystemService(NotificationManager.class).cancel(ID_OFFER);
    }

    /* ---------- location (driver only, while online) ---------- */
    private boolean locating;
    private void locate() {
        if (locating || !may(Manifest.permission.ACCESS_FINE_LOCATION) && !may(Manifest.permission.ACCESS_COARSE_LOCATION)) return;
        LocationManager m = getSystemService(LocationManager.class);
        List<String> all = m.getProviders(true);
        for (String p : new String[]{"fused", LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER}) if (all.contains(p)) try {
            Location l = m.getLastKnownLocation(p);
            if (l != null && (here == null || l.getTime() > here.getTime())) here = l;
            m.requestLocationUpdates(p, 7000, 8, this, Looper.getMainLooper());
            locating = true;
        } catch (SecurityException e) { Log.i("Ayoub", "location " + e); }
    }
    @Override public void onLocationChanged(Location l) { if (here == null || l.getAccuracy() <= 60 || l.getTime() - here.getTime() > 15000) here = l; }
    @Override public void onProviderEnabled(String p) { }
    @Override public void onProviderDisabled(String p) { }
    @Override public void onStatusChanged(String p, int s, Bundle b) { }

    @Override public void onDestroy() {
        run = false;
        poke();
        quiet(this);
        if (locating) getSystemService(LocationManager.class).removeUpdates(this);
        if (lock.isHeld()) lock.release();
    }
}
