package com.encarstays.tv;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.pm.ResolveInfo;
import android.os.Bundle;
import android.provider.Settings;
import android.view.KeyEvent;
import android.view.WindowManager;
import android.widget.Toast;

import java.util.ArrayList;
import java.util.List;

public final class WelcomeActivity extends Activity {
    private WelcomePanel panel;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        if (!Build.LOCAL) getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
        panel = new WelcomePanel(this);
        setContentView(panel);
    }

    @Override protected void onResume() {
        super.onResume();
        panel.resume();
    }

    @Override protected void onPause() {
        panel.pause();
        super.onPause();
    }

    @Override protected void onDestroy() {
        panel.destroy();
        super.onDestroy();
    }

    @Override public boolean onKeyDown(int key, KeyEvent event) {
        if (key == KeyEvent.KEYCODE_MENU || key == KeyEvent.KEYCODE_DPAD_CENTER
                || key == KeyEvent.KEYCODE_ENTER || key == KeyEvent.KEYCODE_BACK) {
            if (event.getRepeatCount() == 0) showMenu();
            return true;
        }
        return super.onKeyDown(key, event);
    }

    private void showMenu() {
        PackageManager packages = getPackageManager();
        Intent launcher = new Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LEANBACK_LAUNCHER);
        List<String> labels = new ArrayList<>();
        List<Runnable> actions = new ArrayList<>();
        labels.add("Volver a la bienvenida");
        actions.add(() -> {});
        labels.add("Inicio y reposo");
        actions.add(this::showStartup);
        for (ResolveInfo app : packages.queryIntentActivities(launcher, 0)) {
            if (app.activityInfo.packageName.equals(getPackageName())) continue;
            labels.add(app.loadLabel(packages).toString());
            actions.add(() -> open(new Intent(launcher).setClassName(app.activityInfo.packageName, app.activityInfo.name)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)));
        }
        labels.add("Ajustes del televisor");
        actions.add(() -> open(new Intent(Settings.ACTION_SETTINGS)));
        labels.add("Salir");
        actions.add(this::finish);
        new AlertDialog.Builder(this)
            .setTitle("Encar Stays  ·  Aplicaciones")
            .setItems(labels.toArray(new String[0]), (dialog, position) -> actions.get(position).run())
            .show();
    }

    private void showStartup() {
        PackageManager packages = getPackageManager();
        Intent home = new Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME);
        ResolveInfo target = packages.resolveActivity(home, PackageManager.MATCH_DEFAULT_ONLY);
        String current = target == null
            ? "Pulsá Inicio para comprobar qué aplicación abre el televisor."
            : "Android asigna el botón Inicio a «" + target.loadLabel(packages) + "».";
        Intent saver = new Intent(Settings.ACTION_DREAM_SETTINGS);
        boolean direct = saver.resolveActivity(packages) != null;
        new AlertDialog.Builder(this)
            .setTitle("Inicio y reposo")
            .setMessage(current + "\n\nDejá la bienvenida abierta y probá apagar y encender la TV. "
                + "Si aparece el menú del fabricante, buscá Encar Stays TV en Ajustes → Protector de pantalla "
                + "o agregá la app a Favoritos.")
            .setNeutralButton("Volver", null)
            .setNegativeButton(direct ? "Protector" : "Ajustes",
                (dialog, which) -> open(direct ? saver : new Intent(Settings.ACTION_SETTINGS)))
            .setPositiveButton("Elegir inicio", (dialog, which) -> open(new Intent(Settings.ACTION_HOME_SETTINGS)))
            .show();
    }

    private void open(Intent intent) {
        try {
            startActivity(intent);
        } catch (ActivityNotFoundException | SecurityException unavailable) {
            Toast.makeText(this, "Esta opción no está disponible en tu TV.", Toast.LENGTH_LONG).show();
        }
    }
}
