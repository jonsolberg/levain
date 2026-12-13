package se.jonsolberg.sourdough;

import android.Manifest;
import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.res.Configuration;
import android.os.Build;
import android.net.Uri;
import android.os.Bundle;
import android.view.View;
import android.view.WindowInsets;
import android.view.WindowInsetsAnimation;
import android.view.WindowInsetsController;
import android.widget.FrameLayout;
import java.util.List;
import android.view.WindowManager;
import android.webkit.JavascriptInterface;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

/**
 * Hosts the bundled, fully offline Levain bread calculator (assets/index.html) in a WebView.
 * The app has no INTERNET permission; nothing is loaded from the network.
 */
public class MainActivity extends Activity {

    private WebView web;
    private FrameLayout root;
    private Watch watch;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        web = new WebView(this);
        web.setBackgroundColor(getColor(R.color.bg));
        // Behave like an app rather than a page: no scrollbars, no overscroll stretch of the
        // whole screen (the content scrolls inside the page), no zoom.
        web.setVerticalScrollBarEnabled(false);
        web.setHorizontalScrollBarEnabled(false);
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        root = new FrameLayout(this);
        barsBg.set(getColor(systemDark() ? R.color.bg_dark : R.color.bg_light), getColor(systemDark() ? R.color.card_dark : R.color.card_light));
        root.setBackground(barsBg);
        root.addView(web, new FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT));
        setContentView(root);
        fitSystemBars();
        if (savedInstanceState == null) UpdateChecker.start(this);

        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);          // saved recipes + settings (localStorage)
        s.setAllowContentAccess(false);
        s.setBlockNetworkLoads(true);          // belt and braces: never touch the network
        s.setTextZoom(100);
        s.setSupportZoom(false);
        s.setBuiltInZoomControls(false);
        s.setDisplayZoomControls(false);

        web.setWebViewClient(new WebViewClient() {
            @Override
            public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                Uri u = request.getUrl();
                // Ko-fi, GitHub and jonsolberg.se open in the phone's browser; the app itself stays offline.
                String host = u.getHost();
                if ("https".equals(u.getScheme()) && ("ko-fi.com".equals(host) || "github.com".equals(host) || "jonsolberg.se".equals(host))) {
                    try { startActivity(new Intent(Intent.ACTION_VIEW, u)); }
                    catch (ActivityNotFoundException ignored) { }
                    return true;
                }
                // Only the bundled page may load inside the app.
                return !"file".equals(u.getScheme());
            }
        });
        web.addJavascriptInterface(new Bridge(), "Android");

        if (savedInstanceState != null) {
            web.restoreState(savedInstanceState);
        } else {
            web.loadUrl("file:///android_asset/index.html");
        }

        // Levain for Garmin: only does anything when Garmin Connect is installed.
        watch = new Watch(this, () -> web.evaluateJavascript("window.onTimersChanged&&onTimersChanged()", null));
        watch.start();
    }

    @Override
    protected void onResume() {
        super.onResume();
        // Timers may have been cancelled or rung from the notification while we were away.
        web.evaluateJavascript("window.onTimersChanged&&onTimersChanged()", null);
        if (watch != null) watch.sendTimers();
    }

    /**
     * Android 15 draws apps edge to edge and no longer resizes them for the keyboard. Keep the
     * page between the status bar and the navigation bar, and above the keyboard, so the tab bar
     * sits where a native one would - and follow the keyboard as it slides, instead of jumping.
     */
    private int barsBottom, imeBottom;
    /** Page colour behind the status bar, tab-bar colour behind the gesture bar. */
    private final BarsBackground barsBg = new BarsBackground();

    private static class BarsBackground extends android.graphics.drawable.Drawable {
        final android.graphics.Paint top = new android.graphics.Paint(), bottom = new android.graphics.Paint();
        int bottomHeight;
        void set(int topColor, int bottomColor){ top.setColor(topColor); bottom.setColor(bottomColor); invalidateSelf(); }
        @Override public void draw(android.graphics.Canvas c){
            android.graphics.Rect b = getBounds();
            c.drawRect(b, top);
            if (bottomHeight > 0) c.drawRect(b.left, b.bottom - bottomHeight, b.right, b.bottom, bottom);
        }
        @Override public void setAlpha(int a){}
        @Override public void setColorFilter(android.graphics.ColorFilter f){}
        @Override public int getOpacity(){ return android.graphics.PixelFormat.OPAQUE; }
    }

    private void padBottom(int px){
        root.setPadding(root.getPaddingLeft(), root.getPaddingTop(), root.getPaddingRight(), px);
        barsBg.bottomHeight = px; barsBg.invalidateSelf();
    }
    private boolean imeAnimating;

    private void fitSystemBars() {
        if (Build.VERSION.SDK_INT < 30) {
            root.setFitsSystemWindows(true);   // older Android: adjustResize does the keyboard
            return;
        }
        fitInsets();
    }

    @android.annotation.TargetApi(30)
    private void fitInsets() {
        getWindow().setDecorFitsSystemWindows(false);
        root.setOnApplyWindowInsetsListener((v, insets) -> {
            android.graphics.Insets bars = insets.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout());
            barsBottom = bars.bottom;
            if (!imeAnimating) imeBottom = insets.getInsets(WindowInsets.Type.ime()).bottom;
            v.setPadding(bars.left, bars.top, bars.right, v.getPaddingBottom());
            padBottom(Math.max(barsBottom, imeBottom));
            return WindowInsets.CONSUMED;
        });
        root.setWindowInsetsAnimationCallback(new WindowInsetsAnimation.Callback(WindowInsetsAnimation.Callback.DISPATCH_MODE_STOP) {
            @Override
            public void onPrepare(WindowInsetsAnimation animation) {
                if ((animation.getTypeMask() & WindowInsets.Type.ime()) != 0) imeAnimating = true;
            }

            @Override
            public WindowInsets onProgress(WindowInsets insets, List<WindowInsetsAnimation> running) {
                imeBottom = insets.getInsets(WindowInsets.Type.ime()).bottom;
                padBottom(Math.max(barsBottom, imeBottom));
                return insets;
            }

            @Override
            public void onEnd(WindowInsetsAnimation animation) {
                if ((animation.getTypeMask() & WindowInsets.Type.ime()) != 0) { imeAnimating = false; root.requestApplyInsets(); }
            }
        });
    }

    private void askNotificationPermission() {
        if (Build.VERSION.SDK_INT >= 33
                && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, 1);
        }
    }

    @Override
    protected void onSaveInstanceState(Bundle outState) {
        super.onSaveInstanceState(outState);
        web.saveState(outState);
    }

    @Override
    @SuppressWarnings("deprecation")
    public void onBackPressed() {
        if (web.canGoBack()) web.goBack();   // closes baking mode
        else super.onBackPressed();
    }

    private boolean systemDark() {
        return (getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK)
                == Configuration.UI_MODE_NIGHT_YES;
    }

    @Override
    public void onConfigurationChanged(Configuration newConfig) {
        super.onConfigurationChanged(newConfig);
        boolean dark = (newConfig.uiMode & Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES;
        web.evaluateJavascript("window.onSystemTheme&&onSystemTheme(" + dark + ")", null);
    }

    @Override
    protected void onDestroy() {
        if (watch != null) watch.stop();
        web.destroy();
        super.onDestroy();
    }

    private void applyBars(boolean dark) {
        int color = getColor(dark ? R.color.bg_dark : R.color.bg_light);
        getWindow().setStatusBarColor(color);
        getWindow().setNavigationBarColor(color);
        getWindow().getDecorView().setBackgroundColor(color);
        barsBg.set(color, getColor(dark ? R.color.card_dark : R.color.card_light));
        web.setBackgroundColor(color);
        WindowInsetsController c = getWindow().getInsetsController();
        if (c != null) {
            int mask = WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS
                    | WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS;
            c.setSystemBarsAppearance(dark ? 0 : mask, mask);
        } else {
            View d = getWindow().getDecorView();
            int f = View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR | View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR;
            d.setSystemUiVisibility(dark ? (d.getSystemUiVisibility() & ~f) : (d.getSystemUiVisibility() | f));
        }
    }

    /** Called from JavaScript as window.Android.* */
    private class Bridge {
        /** A light tick, like native tabs and switches. */
        @JavascriptInterface
        public void tick() {
            runOnUiThread(() -> web.performHapticFeedback(android.view.HapticFeedbackConstants.CLOCK_TICK));
        }

        @JavascriptInterface
        public void share(String text, String title) {
            runOnUiThread(() -> {
                Intent send = new Intent(Intent.ACTION_SEND);
                send.setType("text/plain");
                send.putExtra(Intent.EXTRA_SUBJECT, title);
                send.putExtra(Intent.EXTRA_TEXT, text);
                startActivity(Intent.createChooser(send, getString(R.string.share_title)));
            });
        }

        @JavascriptInterface
        public void keepAwake(boolean on) {
            runOnUiThread(() -> {
                if (on) getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
                else getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
            });
        }

        @JavascriptInterface
        public boolean isSystemDark() {
            return systemDark();
        }

        @JavascriptInterface
        public void setDark(boolean dark) {
            runOnUiThread(() -> applyBars(dark));
        }

        /** Starts (or restarts) one of Levain's own timers. Returns when it ends, in ms since 1970. */
        @JavascriptInterface
        public double startTimer(int id, String label, int seconds) {
            runOnUiThread(MainActivity.this::askNotificationPermission);
            double endAt = Timers.start(MainActivity.this, id, label, seconds);
            if (watch != null) watch.sendTimers();
            return endAt;
        }

        @JavascriptInterface
        public void cancelTimer(int id) {
            Timers.cancel(MainActivity.this, id);
            if (watch != null) watch.sendTimers();
        }

        /** Running timers as JSON: [{id, label, endAt}]. */
        @JavascriptInterface
        public String getTimers() {
            return Timers.all(MainActivity.this).toString();
        }

        @JavascriptInterface
        public boolean isAlarmRinging() {
            return AlarmService.isRinging();
        }

        @JavascriptInterface
        public void stopAlarm() {
            AlarmService.stop(MainActivity.this);
        }
    }
}
