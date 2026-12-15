package app.mali.widgets;

import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.Context;
import android.view.View;
import android.widget.RemoteViews;

import org.json.JSONArray;
import org.json.JSONObject;

/**
 * «فاضل كام»: what you can spend today (what's left of the month's income ÷ the days until payday), how much of the
 * income is spent, «سجّل مصروف» and the month's top categories (each opens the expense form on that category).
 * Amounts are hidden while the app lock is on. Nothing is computed here: the app sends the texts.
 */
public class SpendWidget extends AppWidgetProvider {
    private static final int[] CATS = {R.id.mw_cat1, R.id.mw_cat2, R.id.mw_cat3};

    @Override
    public void onUpdate(Context c, AppWidgetManager m, int[] ids) {
        render(c, m, ids);
    }

    static void render(Context c, AppWidgetManager m, int[] ids) {
        if (ids.length == 0) return;
        JSONObject d = Store.read(c, "spend");
        boolean hidden = Store.hidden(c);
        RemoteViews v = new RemoteViews(c.getPackageName(), R.layout.mally_widget_spend);
        v.setOnClickPendingIntent(R.id.mw_root, Store.open(c, 100, "open"));
        if (d == null) {
            v.setTextViewText(R.id.mw_title, "Mally · مالي");
            v.setTextViewText(R.id.mw_days, "");
            v.setTextViewText(R.id.mw_caption, c.getString(R.string.mally_widget_open));
            v.setTextViewText(R.id.mw_amount, "—");
            v.setViewVisibility(R.id.mw_progress, View.GONE);
            v.setTextViewText(R.id.mw_progress_label, "");
            v.setTextViewText(R.id.mw_add, "+");
            v.setOnClickPendingIntent(R.id.mw_add, Store.open(c, 101, "expense"));
            for (int id : CATS) v.setViewVisibility(id, View.GONE);
        } else {
            v.setInt(R.id.mw_root, "setLayoutDirection", d.optBoolean("rtl", true) ? View.LAYOUT_DIRECTION_RTL : View.LAYOUT_DIRECTION_LTR);
            v.setTextViewText(R.id.mw_title, d.optString("title"));
            v.setTextViewText(R.id.mw_days, d.optString("days"));
            v.setTextViewText(R.id.mw_caption, d.optString("caption"));
            v.setTextViewText(R.id.mw_amount, hidden ? "••••" : d.optString("amount"));
            boolean showProgress = !hidden && d.optBoolean("hasProgress", false);
            v.setViewVisibility(R.id.mw_progress, showProgress ? View.VISIBLE : View.GONE);
            v.setProgressBar(R.id.mw_progress, 100, d.optInt("progress", 0), false);
            v.setTextViewText(R.id.mw_progress_label, hidden ? d.optString("hiddenText") : d.optString("progressLabel"));
            v.setTextViewText(R.id.mw_add, d.optString("addLabel", "+"));
            v.setOnClickPendingIntent(R.id.mw_add, Store.open(c, 101, "expense"));
            JSONArray cats = d.optJSONArray("categories");
            for (int i = 0; i < CATS.length; i++) {
                JSONObject cat = cats == null ? null : cats.optJSONObject(i);
                if (cat == null) {
                    v.setViewVisibility(CATS[i], View.GONE);
                } else {
                    v.setViewVisibility(CATS[i], View.VISIBLE);
                    v.setTextViewText(CATS[i], cat.optString("label"));
                    v.setOnClickPendingIntent(CATS[i], Store.open(c, 110 + i, "expense?category=" + cat.optInt("id")));
                }
            }
        }
        m.updateAppWidget(ids, v);
    }
}
