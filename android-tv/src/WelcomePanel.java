package com.encarstays.tv;

import android.content.Context;
import android.graphics.Color;
import android.view.Gravity;
import android.view.View;
import android.webkit.CookieManager;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.FrameLayout;
import android.widget.TextView;

final class WelcomePanel extends FrameLayout {
    private static final int GREEN = Color.rgb(16, 46, 35);
    private static final String READY = "document.body && document.body.dataset.tvReady === 'true'";
    private final WebView screen;
    private final TextView cover;
    private boolean active;
    private int generation;
    private final Runnable retry = this::openWelcome;
    private final Runnable poll = this::showWhenReady;

    WelcomePanel(Context context) {
        super(context);
        setBackgroundColor(GREEN);
        cover = new TextView(context);
        cover.setGravity(Gravity.CENTER);
        cover.setBackgroundColor(GREEN);
        cover.setTextColor(Color.rgb(255, 249, 234));
        cover.setTextSize(25);
        cover.setText("Encar Stays\n\nConectando con tu alojamiento…");
        screen = new WebView(context);
        screen.setBackgroundColor(GREEN);
        screen.setFocusable(false);
        if (android.os.Build.VERSION.SDK_INT >= 26) {
            screen.setImportantForAutofill(View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS);
        }
        WebSettings settings = screen.getSettings();
        settings.setJavaScriptEnabled(true);
        settings.setAllowFileAccess(false);
        settings.setAllowContentAccess(false);
        settings.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        settings.setCacheMode(WebSettings.LOAD_NO_CACHE);
        CookieManager.getInstance().setAcceptCookie(true);
        CookieManager.getInstance().setAcceptThirdPartyCookies(screen, false);
        screen.setWebViewClient(new WebViewClient() {
            @Override public boolean shouldOverrideUrlLoading(WebView view, String url) {
                return !Build.TV_URL.equals(url);
            }
            @Override public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                return !Build.TV_URL.equals(request.getUrl().toString());
            }
            @Override public void onPageStarted(WebView view, String url, android.graphics.Bitmap icon) {
                hideAndScheduleRetry();
            }
            @Override public void onPageCommitVisible(WebView view, String url) {
                if (active && Build.TV_URL.equals(url)) showWhenReady();
            }
        });
        addView(screen);
        addView(cover);
    }

    private void hideAndScheduleRetry() {
        generation++;
        cover.setVisibility(View.VISIBLE);
        screen.removeCallbacks(poll);
        screen.removeCallbacks(retry);
        if (active) screen.postDelayed(retry, 20000);
    }

    private void openWelcome() {
        if (!active) return;
        hideAndScheduleRetry();
        screen.loadUrl(Build.TV_URL);
    }

    private void showWhenReady() {
        int current = generation;
        screen.evaluateJavascript(READY, result -> {
            if (!active || current != generation || !Build.TV_URL.equals(screen.getUrl())) return;
            if ("true".equals(result)) {
                screen.removeCallbacks(retry);
                CookieManager.getInstance().flush();
                cover.setVisibility(View.GONE);
            } else {
                screen.postDelayed(poll, 500);
            }
        });
    }

    void resume() {
        active = true;
        screen.onResume();
        openWelcome();
    }

    void pause() {
        active = false;
        hideAndScheduleRetry();
        screen.stopLoading();
        screen.onPause();
    }

    void destroy() {
        removeView(screen);
        screen.destroy();
    }
}
