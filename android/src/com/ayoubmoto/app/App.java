package com.ayoubmoto.app;

import android.content.Context;
import android.content.SharedPreferences;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import org.json.JSONObject;

/** Saved sign-in, language, and calls to the same database functions the website uses. */
final class App {
    static final String CH_ON = "on", CH_RING = "ring", CH_NEWS = "news", CH_ORDER = "order";

    static class Err extends Exception { Err(String m) { super(m); } }

    static SharedPreferences prefs(Context c) { return c.getSharedPreferences("ayoub", 0); }
    static String get(Context c, String k) { return prefs(c).getString(k, ""); }
    static void put(Context c, String k, String v) { prefs(c).edit().putString(k, v == null ? "" : v).apply(); }
    static String t(Context c, String en, String ar) { return "ar".equals(get(c, "lang")) ? ar : en; }
    static String role(Context c) { return c.getString(R.string.role); }

    /** Returns the reply text. Throws Err with the database's own code ("auth", "gone"...) when it refuses. */
    static String rpc(Context c, String fn, JSONObject args) throws Exception {
        HttpURLConnection h = (HttpURLConnection) new URL(c.getString(R.string.api) + fn).openConnection();
        try {
            h.setRequestMethod("POST");
            h.setConnectTimeout(12000);
            h.setReadTimeout(15000);
            h.setDoOutput(true);
            h.setRequestProperty("Content-Type", "application/json");
            h.setRequestProperty("apikey", c.getString(R.string.api_key));
            h.getOutputStream().write(args.toString().getBytes("UTF-8"));
            int s = h.getResponseCode();
            String body = read(s < 400 ? h.getInputStream() : h.getErrorStream());
            if (s >= 400) {
                String m = "net";
                try { JSONObject e = new JSONObject(body); if ("P0001".equals(e.optString("code"))) m = e.optString("message", "net"); } catch (Exception ignored) { }
                throw new Err(m);
            }
            return body;
        } finally { h.disconnect(); }
    }

    static String read(InputStream in) throws Exception {
        if (in == null) return "";
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        byte[] b = new byte[4096];
        for (int n; (n = in.read(b)) > 0; ) o.write(b, 0, n);
        in.close();
        return o.toString("UTF-8");
    }
}
