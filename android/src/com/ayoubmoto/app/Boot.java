package com.ayoubmoto.app;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** After a restart, the admin phone goes back to watching for orders by itself. */
public class Boot extends BroadcastReceiver {
    @Override public void onReceive(Context c, Intent i) {
        if ("admin".equals(App.role(c)) && !App.get(c, "tok").isEmpty()) Watch.start(c);
    }
}
