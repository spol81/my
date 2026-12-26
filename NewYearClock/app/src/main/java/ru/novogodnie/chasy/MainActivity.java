package ru.novogodnie.chasy;

import android.app.Activity;
import android.os.Bundle;
import android.view.View;
import android.webkit.WebSettings;
import android.webkit.WebView;

public class MainActivity extends Activity {
    @Override public void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        getWindow().getDecorView().setSystemUiVisibility(
            View.SYSTEM_UI_FLAG_FULLSCREEN |
            View.SYSTEM_UI_FLAG_HIDE_NAVIGATION |
            View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY |
            View.SYSTEM_UI_FLAG_LAYOUT_STABLE
        );
        WebView web = new WebView(this);
        web.setBackgroundColor(0xFF07152B);
        WebSettings settings = web.getSettings();
        settings.setJavaScriptEnabled(true);
        settings.setDomStorageEnabled(true);
        android.content.SharedPreferences prefs = getSharedPreferences("clock", MODE_PRIVATE);
        web.addJavascriptInterface(new Object() {
            @android.webkit.JavascriptInterface public void feedback() {
                web.post(() -> web.performHapticFeedback(android.view.HapticFeedbackConstants.CLOCK_TICK));
            }
            @android.webkit.JavascriptInterface public String readTheme() {
                return prefs.getString("theme", "");
            }
            @android.webkit.JavascriptInterface public void saveTheme(String theme) {
                if ("party".equals(theme) || "sled".equals(theme) || "square".equals(theme) || "opera".equals(theme) || "city".equals(theme) || "night".equals(theme) || "deer".equals(theme)) {
                    prefs.edit().putString("theme", theme).commit();
                }
            }
        }, "ClockPreferences");
        web.loadUrl("file:///android_asset/index.html");
        setContentView(web);
    }
}
