package app.mali.widgets;

import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.Context;
import android.widget.RemoteViews;

/**
 * «مصروف» (1×1): one tap opens the expense form. It shows no figures, so it needs no data from the app and has
 * nothing to hide while the app lock is on.
 */
public class ExpenseWidget extends AppWidgetProvider {
    @Override
    public void onUpdate(Context c, AppWidgetManager m, int[] ids) {
        if (ids.length == 0) return;
        RemoteViews v = new RemoteViews(c.getPackageName(), R.layout.mally_widget_expense);
        v.setOnClickPendingIntent(R.id.mw_root, Store.open(c, 300, "expense"));
        m.updateAppWidget(ids, v);
    }
}
