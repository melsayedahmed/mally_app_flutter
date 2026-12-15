package app.mali.widgets;

import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.Context;
import android.view.View;
import android.widget.RemoteViews;

import org.json.JSONObject;

/**
 * «عم فلوس»: his last comment on your spending (the notification the server sent), when it came; a tap opens the
 * notifications. While the app lock is on only "a new comment" shows, never its text (it has your amounts).
 */
public class UncleWidget extends AppWidgetProvider {
    @Override
    public void onUpdate(Context c, AppWidgetManager m, int[] ids) {
        render(c, m, ids);
    }

    static void render(Context c, AppWidgetManager m, int[] ids) {
        if (ids.length == 0) return;
        JSONObject d = Store.read(c, "uncle");
        boolean hidden = Store.hidden(c);
        RemoteViews v = new RemoteViews(c.getPackageName(), R.layout.mally_widget_uncle);
        v.setOnClickPendingIntent(R.id.mw_root, Store.open(c, 200, "notifications"));
        if (d == null) {
            v.setTextViewText(R.id.mw_title, "عم فلوس");
            v.setTextViewText(R.id.mw_time, "");
            v.setTextViewText(R.id.mw_text, c.getString(R.string.mally_widget_open));
        } else {
            v.setInt(R.id.mw_root, "setLayoutDirection", d.optBoolean("rtl", true) ? View.LAYOUT_DIRECTION_RTL : View.LAYOUT_DIRECTION_LTR);
            v.setTextViewText(R.id.mw_title, d.optString("title"));
            v.setTextViewText(R.id.mw_time, d.optString("time"));
            String text = d.optString("text");
            v.setTextViewText(R.id.mw_text, text.isEmpty() ? d.optString("emptyText") : hidden ? d.optString("hiddenText") : text);
        }
        m.updateAppWidget(ids, v);
    }
}
