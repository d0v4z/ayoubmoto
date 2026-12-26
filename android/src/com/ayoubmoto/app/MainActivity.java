package com.ayoubmoto.app;

import android.Manifest;
import android.app.Activity;
import android.app.AlertDialog;
import android.app.NotificationManager;
import android.content.ContentValues;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.graphics.Insets;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.PowerManager;
import android.provider.MediaStore;
import android.provider.Settings;
import android.view.Gravity;
import android.view.View;
import android.view.WindowInsets;
import android.view.WindowManager;
import android.webkit.GeolocationPermissions;
import android.webkit.JavascriptInterface;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.ArrayList;
import org.json.JSONObject;

/** The screens are the live site's own pages; alerts, ringing, location and calls are the phone's. */
public class MainActivity extends Activity {
    static volatile boolean visible;
    private static MainActivity me;

    private WebView web;
    private LinearLayout off;
    private String base, start;
    private GeolocationPermissions.Callback geo;
    private String geoFrom;
    private boolean failed;
    private ValueCallback<Uri[]> picking;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        me = this;
        base = getString(R.string.base);
        start = base + getString(R.string.start);
        getWindow().setStatusBarColor(0xff0d0c0d);
        getWindow().setNavigationBarColor(0xff0d0c0d);
        FrameLayout root = new FrameLayout(this);
        root.setBackgroundColor(0xff0d0c0d);
        if (Build.VERSION.SDK_INT >= 30) {
            getWindow().setDecorFitsSystemWindows(false);
            root.setOnApplyWindowInsetsListener((v, in) -> {
                Insets i = in.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout() | WindowInsets.Type.ime());
                v.setPadding(i.left, i.top, i.right, i.bottom);
                return WindowInsets.CONSUMED;
            });
        }
        web = new WebView(this);
        web.setBackgroundColor(0xffe6e8eb);
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setGeolocationEnabled(true);
        s.setMediaPlaybackRequiresUserGesture(false);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setTextZoom(100);
        s.setUserAgentString(s.getUserAgentString() + " AyoubApp/" + getString(R.string.version) + " " + App.role(this));
        if (getResources().getBoolean(R.bool.test)) WebView.setWebContentsDebuggingEnabled(true);
        web.addJavascriptInterface(new Bridge(), "AyoubApp");
        web.setWebViewClient(new Pages());
        web.setWebChromeClient(new WebChromeClient() {
            /** Choosing a profile photo from the phone. */
            @Override public boolean onShowFileChooser(WebView v, ValueCallback<Uri[]> cb, FileChooserParams p) {
                if (picking != null) picking.onReceiveValue(null);
                picking = cb;
                try { startActivityForResult(Intent.createChooser(new Intent(Intent.ACTION_GET_CONTENT).setType("image/*").addCategory(Intent.CATEGORY_OPENABLE), null), 7); }
                catch (Exception e) { picking = null; cb.onReceiveValue(null); }
                return true;
            }
            @Override public void onGeolocationPermissionsShowPrompt(String origin, GeolocationPermissions.Callback cb) {
                if (!origin.startsWith(base)) { cb.invoke(origin, false, false); return; }
                if (has(Manifest.permission.ACCESS_FINE_LOCATION) || has(Manifest.permission.ACCESS_COARSE_LOCATION)) cb.invoke(origin, true, false);
                else { geo = cb; geoFrom = origin; requestPermissions(new String[]{Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION}, 1); }
            }
        });
        root.addView(web, -1, -1);
        root.addView(offline(), -1, -1);
        setContentView(root);
        Watch.channels(this);
        ringScreen(getIntent());
        web.loadUrl(start);
        update();
    }

    private View offline() {
        off = new LinearLayout(this);
        off.setOrientation(LinearLayout.VERTICAL);
        off.setGravity(Gravity.CENTER);
        off.setBackgroundColor(0xffdc1a1f);
        off.setPadding(60, 0, 60, 0);
        TextView h = new TextView(this);
        h.setText(App.t(this, "No internet", "ما في إنترنت"));
        h.setTextColor(Color.WHITE); h.setTextSize(30); h.setGravity(Gravity.CENTER); h.setTypeface(null, android.graphics.Typeface.BOLD);
        TextView p = new TextView(this);
        p.setText(App.t(this, "Check your connection and try again.", "شوف الاتصال وجرّب مرة تانية."));
        p.setTextColor(Color.WHITE); p.setTextSize(17); p.setGravity(Gravity.CENTER); p.setPadding(0, 16, 0, 40);
        Button b = new Button(this);
        b.setText(App.t(this, "Try again", "جرّب مرة تانية"));
        b.setAllCaps(false); b.setTextSize(18); b.setPadding(70, 26, 70, 26);
        b.setOnClickListener(v -> { failed = false; web.loadUrl(web.getUrl() == null ? start : web.getUrl()); });
        off.addView(h); off.addView(p); off.addView(b, -2, -2);
        off.setVisibility(View.GONE);
        return off;
    }

    private class Pages extends WebViewClient {
        @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
            Uri u = r.getUrl();
            if (u.toString().startsWith(base + "/")) {
                if ("/".equals(u.getPath())) { v.loadUrl(start); return true; }
                if (u.getPath().endsWith(".apk")) { out(u); return true; }
                return false;
            }
            out(u);
            return true;
        }
        @Override public void onReceivedError(WebView v, WebResourceRequest r, WebResourceError e) { if (r.isForMainFrame()) { failed = true; off.setVisibility(View.VISIBLE); } }
        @Override public void onPageFinished(WebView v, String url) { if (!failed) off.setVisibility(View.GONE); }
        @Override public boolean onRenderProcessGone(WebView v, RenderProcessGoneDetail d) { recreate(); return true; }
    }

    private void out(Uri u) {
        String s = u.getScheme();
        if (!"https".equals(s) && !"tel".equals(s) && !"whatsapp".equals(s) && !"geo".equals(s)) return;
        try { startActivity(new Intent("tel".equals(s) ? Intent.ACTION_DIAL : Intent.ACTION_VIEW, u)); }
        catch (Exception e) { Toast.makeText(this, App.t(this, "No app can open this", "ما في تطبيق يفتحو"), Toast.LENGTH_LONG).show(); }
    }

    private boolean has(String p) { return checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED; }

    /** An incoming order wakes the screen and shows over the lock screen. */
    private void ringScreen(Intent i) {
        boolean r = i != null && i.getBooleanExtra("ring", false);
        if (Build.VERSION.SDK_INT >= 27) { setShowWhenLocked(r); setTurnScreenOn(r); }
        else if (r) getWindow().addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED | WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON);
    }

    @Override protected void onNewIntent(Intent i) { super.onNewIntent(i); setIntent(i); ringScreen(i); tell(); }
    @Override protected void onResume() { super.onResume(); visible = true; web.onResume(); web.resumeTimers(); tell(); }
    @Override protected void onPause() { visible = false; web.onPause(); web.pauseTimers(); super.onPause(); }
    @Override protected void onDestroy() { if (me == this) me = null; web.destroy(); super.onDestroy(); }

    /** Makes the page check for news now. */
    private void tell() { web.evaluateJavascript("document.dispatchEvent(new Event('push'));document.dispatchEvent(new Event('appchange'))", null); }
    static void nudge() { MainActivity a = me; if (a != null) a.runOnUiThread(a::tell); }

    @Override public void onBackPressed() {
        if (off.getVisibility() == View.VISIBLE) { super.onBackPressed(); return; }
        web.evaluateJavascript("(window.AY&&AY.back)?AY.back():false", v -> { if (!"true".equals(v)) { if (web.canGoBack()) web.goBack(); else moveTaskToBack(true); } });
    }

    @Override protected void onActivityResult(int code, int result, Intent d) {
        if (code != 7 || picking == null) return;
        picking.onReceiveValue(result == RESULT_OK && d != null && d.getData() != null ? new Uri[]{d.getData()} : null);
        picking = null;
    }

    @Override public void onRequestPermissionsResult(int code, String[] p, int[] r) {
        if (geo != null) {
            boolean ok = has(Manifest.permission.ACCESS_FINE_LOCATION) || has(Manifest.permission.ACCESS_COARSE_LOCATION);
            geo.invoke(geoFrom, ok, false);
            geo = null;
        }
        watchAgain();
        tell();
    }

    private void watchAgain() {
        String role = App.role(this);
        boolean on = "customer".equals(role) ? !App.get(this, "order").isEmpty() : !App.get(this, "tok").isEmpty() && (!"driver".equals(role) || "1".equals(App.get(this, "online")));
        if (on) Watch.start(this); else Watch.stop(this);
    }

    private void need(boolean location) {
        ArrayList<String> l = new ArrayList<>();
        if (Build.VERSION.SDK_INT >= 33 && !has(Manifest.permission.POST_NOTIFICATIONS)) l.add(Manifest.permission.POST_NOTIFICATIONS);
        if (location && !has(Manifest.permission.ACCESS_FINE_LOCATION)) { l.add(Manifest.permission.ACCESS_FINE_LOCATION); l.add(Manifest.permission.ACCESS_COARSE_LOCATION); }
        if (!l.isEmpty()) requestPermissions(l.toArray(new String[0]), 2);
    }

    /** What the site's pages can ask the phone to do. Only our own pages are ever loaded here. */
    private class Bridge {
        /** The customer has an open order: follow it even when the phone is locked. */
        @JavascriptInterface public void order(String token, String lang) {
            runOnUiThread(() -> { App.put(MainActivity.this, "lang", lang); boolean fresh = !token.equals(App.get(MainActivity.this, "order")); App.put(MainActivity.this, "order", token); if (fresh && !token.isEmpty()) need(false); watchAgain(); });
        }
        /** Driver or admin signed in, out, online or offline. */
        @JavascriptInterface public void session(String token, boolean online, String lang) {
            runOnUiThread(() -> {
                MainActivity a = MainActivity.this;
                boolean was = "1".equals(App.get(a, "online")), in = App.get(a, "tok").isEmpty();
                App.put(a, "lang", lang); App.put(a, "tok", token); App.put(a, "online", online ? "1" : "0");
                boolean d = "driver".equals(App.role(a));
                if (!token.isEmpty() && (d ? online && !was : in)) need(d);
                watchAgain();
            });
        }
        @JavascriptInterface public void quiet() { Watch.mute(); }
        @JavascriptInterface public String state() {
            try {
                PowerManager pm = getSystemService(PowerManager.class);
                NotificationManager n = getSystemService(NotificationManager.class);
                return new JSONObject().put("role", App.role(MainActivity.this)).put("v", getString(R.string.version)).put("notif", n.areNotificationsEnabled()).put("loc", has(Manifest.permission.ACCESS_FINE_LOCATION))
                    .put("battery", pm.isIgnoringBatteryOptimizations(getPackageName())).put("full", Build.VERSION.SDK_INT < 34 || n.canUseFullScreenIntent()).toString();
            } catch (Exception e) { return "{}"; }
        }
        @JavascriptInterface public void fix(String what) {
            runOnUiThread(() -> {
                Uri pkg = Uri.parse("package:" + getPackageName());
                try {
                    if ("notif".equals(what)) {
                        if (Build.VERSION.SDK_INT >= 33 && !has(Manifest.permission.POST_NOTIFICATIONS) && (shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS) || App.get(MainActivity.this, "asked").isEmpty())) { App.put(MainActivity.this, "asked", "1"); requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, 2); }
                        else startActivity(new Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, getPackageName()));
                    } else if ("loc".equals(what)) {
                        if (shouldShowRequestPermissionRationale(Manifest.permission.ACCESS_FINE_LOCATION) || App.get(MainActivity.this, "askedloc").isEmpty()) { App.put(MainActivity.this, "askedloc", "1"); requestPermissions(new String[]{Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION}, 1); }
                        else startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkg));
                    } else if ("battery".equals(what)) startActivity(new Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, pkg));
                    else if ("full".equals(what) && Build.VERSION.SDK_INT >= 34) startActivity(new Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, pkg));
                } catch (Exception e) { startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkg)); }
            });
        }
        @JavascriptInterface public void share(String text) { runOnUiThread(() -> startActivity(Intent.createChooser(new Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text), null))); }
        @JavascriptInterface public void awake(boolean on) { runOnUiThread(() -> { if (on) getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); else getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); }); }
        /** Saves the history file into Downloads. */
        @JavascriptInterface public boolean file(String name, String text) {
            if (Build.VERSION.SDK_INT < 29) return false;
            try {
                ContentValues v = new ContentValues();
                v.put(MediaStore.Downloads.DISPLAY_NAME, name.replaceAll("[^A-Za-z0-9._-]", "-"));
                v.put(MediaStore.Downloads.MIME_TYPE, "text/csv");
                Uri u = getContentResolver().insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, v);
                OutputStream o = getContentResolver().openOutputStream(u);
                o.write(text.getBytes("UTF-8"));
                o.close();
                return true;
            } catch (Exception e) { return false; }
        }
    }

    /** Tells the person when a newer version of the app is on the website. */
    private void update() {
        new Thread(() -> {
            try {
                HttpURLConnection h = (HttpURLConnection) new URL(base + "/app/version.json").openConnection();
                h.setConnectTimeout(10000); h.setReadTimeout(10000);
                JSONObject j = new JSONObject(App.read(h.getInputStream()));
                if (j.optInt("code") <= getPackageManager().getPackageInfo(getPackageName(), 0).versionCode) return;
                String url = base + "/app/" + getString(R.string.apk);
                runOnUiThread(() -> { if (!isFinishing()) new AlertDialog.Builder(this).setTitle(App.t(this, "New version ready", "في نسخة جديدة")).setMessage(App.t(this, "Download it to keep everything working.", "نزّلها ليضل كل شي شغّال.")).setPositiveButton(App.t(this, "Download", "نزّل"), (d, w) -> out(Uri.parse(url))).setNegativeButton(App.t(this, "Later", "بعدين"), null).show(); });
            } catch (Exception ignored) { }
        }).start();
    }
}
