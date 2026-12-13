package se.jonsolberg.sourdough;

import android.content.Context;
import android.content.pm.PackageManager;
import android.os.Handler;
import android.os.Looper;

import com.garmin.android.connectiq.ConnectIQ;
import com.garmin.android.connectiq.IQApp;
import com.garmin.android.connectiq.IQDevice;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * Talks to "Levain for Garmin" on the user's watch through Garmin Connect
 * (Connect IQ Mobile SDK), directly over Bluetooth. Does nothing at all on
 * phones without Garmin Connect, and needs no internet.
 *
 * Phone -> watch: {t: "timers", timers: [[id, label, endAt (s since 1970)], ...]}
 *   whenever a timer starts or stops, and when the watch asks.
 * Watch -> phone: {t: "hello"} asks for the timers; {t: "cancel", id} stops one.
 *
 * Part of Levain. Licensed under the GNU General Public License v3.
 */
final class Watch {
    /** Must match the application id in garmin/manifest.xml. */
    static final String APP_ID = "33ff8e3e-0fd1-433b-8780-3ba82be3d15b";
    private static final String GARMIN_CONNECT = "com.garmin.android.apps.connectmobile";

    private final Context context;
    private final Runnable onTimersChanged;
    private final Handler main = new Handler(Looper.getMainLooper());
    private final IQApp app = new IQApp(APP_ID);
    private final List<IQDevice> devices = new ArrayList<>();
    private ConnectIQ ciq;
    private boolean ready;

    Watch(Context context, Runnable onTimersChanged) {
        this.context = context.getApplicationContext();
        this.onTimersChanged = onTimersChanged;
    }

    private static boolean hasGarminConnect(Context c) {
        try {
            c.getPackageManager().getPackageInfo(GARMIN_CONNECT, 0);
            return true;
        } catch (PackageManager.NameNotFoundException e) {
            return false;
        }
    }

    void start() {
        if (!hasGarminConnect(context)) return;
        try {
            ciq = ConnectIQ.getInstance(context, ConnectIQ.IQConnectType.WIRELESS);
            ciq.initialize(context, false, new ConnectIQ.ConnectIQListener() {
                @Override
                public void onSdkReady() {
                    ready = true;
                    register();
                    sendTimers();
                }

                @Override
                public void onInitializeError(ConnectIQ.IQSdkErrorStatus status) {
                    ready = false;
                }

                @Override
                public void onSdkShutDown() {
                    ready = false;
                }
            });
        } catch (Throwable t) {
            ciq = null;
        }
    }

    void stop() {
        if (ciq == null) return;
        try {
            if (ready) ciq.unregisterAllForEvents();
            ciq.shutdown(context);
        } catch (Throwable ignored) {
        }
        ready = false;
    }

    private void register() {
        devices.clear();
        try {
            List<IQDevice> known = ciq.getKnownDevices();
            if (known == null) return;
            for (IQDevice d : known) {
                devices.add(d);
                ciq.registerForAppEvents(d, app, (device, iqApp, messages, status) -> {
                    if (status != ConnectIQ.IQMessageStatus.SUCCESS || messages == null) return;
                    for (Object m : messages) main.post(() -> handle(m));
                });
            }
        } catch (Throwable ignored) {
        }
    }

    private void handle(Object message) {
        if (!(message instanceof Map)) return;
        Map<?, ?> m = (Map<?, ?>) message;
        String t = String.valueOf(m.get("t"));
        if ("cancel".equals(t) && m.get("id") instanceof Number) {
            Timers.cancel(context, ((Number) m.get("id")).intValue());
            onTimersChanged.run();
        }
        sendTimers();
    }

    /** Sends the running timers to every known watch. */
    void sendTimers() {
        if (ciq == null || !ready) return;
        main.post(() -> {
            try {
                JSONArray all = Timers.all(context);
                List<Object> list = new ArrayList<>();
                for (int i = 0; i < all.length(); i++) {
                    JSONObject o = all.optJSONObject(i);
                    if (o == null) continue;
                    List<Object> t = new ArrayList<>();
                    t.add(o.optInt("id"));
                    t.add(o.optString("label"));
                    t.add((int) (o.optLong("endAt") / 1000));
                    list.add(t);
                }
                Map<String, Object> msg = new HashMap<>();
                msg.put("t", "timers");
                msg.put("timers", list);
                for (IQDevice d : devices) {
                    try {
                        ciq.sendMessage(d, app, msg, (device, iqApp, status) -> { });
                    } catch (Throwable ignored) {
                        // watch not connected or app not installed on it
                    }
                }
            } catch (Throwable ignored) {
            }
        });
    }
}
