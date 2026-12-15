package app.mali.widgets;

import android.appwidget.AppWidgetManager;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.app.PendingIntent;
import android.net.Uri;

import org.json.JSONObject;

/**
 * What the widgets show, as the app last sent it (this phone only, the app's own storage): the «فاضل كام» figures,
 * «عم فلوس»'s last comment, and whether amounts are hidden (the app lock is on). Every text is already in the app's
 * language. Signing out clears it all.
 */
final class Store {
    static final String SCHEME = "mally-widget";
    private static final String PREFS = "mally_widgets";

    private Store() {}

    static SharedPreferences prefs(Context c) {
        return c.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    static JSONObject read(Context c, String key) {
        String s = prefs(c).getString(key, null);
        if (s == null) return null;
        try {
            return new JSONObject(s);
        } catch (Exception e) {
            return null;
        }
    }

    static boolean hidden(Context c) {
        return prefs(c).getBoolean("hidden", false);
    }

    /** Redraws every placed widget of both kinds. */
    static void refreshAll(Context c) {
        AppWidgetManager m = AppWidgetManager.getInstance(c);
        SpendWidget.render(c, m, m.getAppWidgetIds(new ComponentName(c, SpendWidget.class)));
        UncleWidget.render(c, m, m.getAppWidgetIds(new ComponentName(c, UncleWidget.class)));
    }

    static int placed(Context c) {
        AppWidgetManager m = AppWidgetManager.getInstance(c);
        return m.getAppWidgetIds(new ComponentName(c, SpendWidget.class)).length + m.getAppWidgetIds(new ComponentName(c, UncleWidget.class)).length;
    }

    /** Opens the app with an action the app reads (mally-widget://expense?category=12, …/notifications, …/open). */
    static PendingIntent open(Context c, int request, String action) {
        Intent launch = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
        if (launch == null) launch = new Intent();
        launch.setData(Uri.parse(SCHEME + "://" + action));
        launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        return PendingIntent.getActivity(c, request, launch, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }
}
