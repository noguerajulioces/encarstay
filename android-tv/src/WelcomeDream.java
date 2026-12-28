package com.encarstays.tv;

import android.service.dreams.DreamService;
import android.view.WindowManager;

public final class WelcomeDream extends DreamService {
    private WelcomePanel panel;

    @Override public void onAttachedToWindow() {
        super.onAttachedToWindow();
        setInteractive(false);
        setFullscreen(true);
        setScreenBright(true);
        if (!Build.LOCAL) getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
        panel = new WelcomePanel(this);
        setContentView(panel);
    }

    @Override public void onDreamingStarted() {
        super.onDreamingStarted();
        panel.resume();
    }

    @Override public void onDreamingStopped() {
        panel.pause();
        super.onDreamingStopped();
    }

    @Override public void onDetachedFromWindow() {
        panel.destroy();
        super.onDetachedFromWindow();
    }
}
