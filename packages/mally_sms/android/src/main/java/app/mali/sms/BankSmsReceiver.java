package app.mali.sms;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.os.Build;
import android.provider.Telephony;
import android.telephony.SmsMessage;

import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * A bank or wallet message the moment it arrives (direct-download build only: declared with RECEIVE_SMS in the app's
 * src/direct manifest, never in the Google Play build). When «قراءة رسائل البنك» is on and the sender is a known bank
 * or wallet, a message with an amount (never a code, never a balance alone) shows a notification: «افتح مالي وأكّدها».
 * Nothing is recorded here — the app reads the message again when opened and asks the user to confirm it. The text is
 * never kept or sent; every other message is ignored.
 */
public class BankSmsReceiver extends BroadcastReceiver {
    static final String PREFS = "app.mali.sms";
    private static final String CHANNEL_ID = "mally_bank_sms";

    private static final Pattern CODE = Pattern.compile(
            "\\b(otp|one[- ]time|verification|passcode|password|pin)\\b|كود|رمز التحقق|الرمز السري|كلمة السر|كلمة المرور|الرقم السري|رمز التفعيل",
            Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE);
    private static final Pattern BALANCE = Pattern.compile(
            "(available balance|avail(?:able)?\\.? ?bal(?:ance)?|avl\\.? ?bal|current balance|\\bbalance\\b|\\bbal\\b|الرصيد|رصيدك|رصيد متاح|رصيدكم|رصيد محفظتك)[^.\\n]*",
            Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE);
    private static final String CURRENCY = "(EGP|L\\.?E\\.?|E\\.?G\\.?P\\.?|USD|US\\$|\\$|EUR|SAR|AED|GBP|جنيه(?: مصري)?|جنيها|جم|ج\\.م\\.?|دولار|يورو|ريال|درهم)";
    private static final String NUMBER = "(\\d{1,3}(?:,\\d{3})+(?:\\.\\d{1,2})?|\\d+(?:\\.\\d{1,2})?)";
    private static final Pattern AMOUNT = Pattern.compile(NUMBER + "\\s*" + CURRENCY + "|" + CURRENCY + "\\s*" + NUMBER, Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE);

    @Override
    public void onReceive(Context context, Intent intent) {
        if (!Telephony.Sms.Intents.SMS_RECEIVED_ACTION.equals(intent.getAction())) return;
        SharedPreferences prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        if (!prefs.getBoolean("enabled", false)) return;
        SmsMessage[] parts;
        try {
            parts = Telephony.Sms.Intents.getMessagesFromIntent(intent);
        } catch (RuntimeException e) {
            return;
        }
        if (parts == null || parts.length == 0 || parts[0] == null) return;
        String sender = parts[0].getDisplayOriginatingAddress();
        if (!MallySmsPlugin.known(sender, prefs.getString("senders", "").split("\n"))) return;
        StringBuilder body = new StringBuilder();
        for (SmsMessage p : parts) if (p != null && p.getMessageBody() != null) body.append(p.getMessageBody());
        String amount = amountOf(body.toString());
        if (amount == null) return;
        notify(context, prefs, sender, amount);
    }

    /** The first amount with its currency, as the message wrote it; null for a code or a message without one. */
    static String amountOf(String raw) {
        String text = normalize(raw);
        if (text.isEmpty() || CODE.matcher(text).find()) return null;
        String moved = BALANCE.matcher(text).replaceAll(" ");
        Matcher m = AMOUNT.matcher(moved);
        while (m.find()) {
            String number = m.group(1) != null ? m.group(1) : m.group(4);
            String currency = m.group(1) != null ? m.group(2) : m.group(3);
            try {
                if (Double.parseDouble(number.replace(",", "")) > 0) return number + " " + currency;
            } catch (NumberFormatException ignored) {
            }
        }
        return null;
    }

    private static String normalize(String s) {
        StringBuilder b = new StringBuilder(s.length());
        for (char c : s.toCharArray()) {
            if (c >= '٠' && c <= '٩') b.append((char) ('0' + (c - '٠')));
            else if (c >= '۰' && c <= '۹') b.append((char) ('0' + (c - '۰')));
            else if (c == '٫') b.append('.');
            else if (c == '٬') b.append(',');
            else b.append(c);
        }
        return b.toString().replaceAll("\\s+", " ").trim();
    }

    private static void notify(Context context, SharedPreferences prefs, String sender, String amount) {
        NotificationManager manager = (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
        if (manager == null) return;
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            NotificationChannel c = new NotificationChannel(CHANNEL_ID, prefs.getString("channel", "رسائل البنك"), NotificationManager.IMPORTANCE_HIGH);
            c.setDescription(prefs.getString("channelDescription", ""));
            c.setLockscreenVisibility(Notification.VISIBILITY_PRIVATE);
            manager.createNotificationChannel(c);
        }
        Intent open = context.getPackageManager().getLaunchIntentForPackage(context.getPackageName());
        if (open == null) return;
        open.setFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        int id = (int) (System.currentTimeMillis() & 0x3fffffff) | 0x40000000; // Never a server notice's id.
        PendingIntent tap = PendingIntent.getActivity(context, id, open, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        String title = prefs.getString("title", "عملية من رسائل البنك");
        String body = prefs.getString("body", "{0} — {1}. افتح مالي وأكّدها.").replace("{0}", amount).replace("{1}", sender == null ? "" : sender);
        int icon = context.getResources().getIdentifier("ic_stat_mally", "drawable", context.getPackageName());
        Notification.Builder n = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O ? new Notification.Builder(context, CHANNEL_ID) : new Notification.Builder(context);
        n.setSmallIcon(icon != 0 ? icon : context.getApplicationInfo().icon)
                .setColor(Color.parseColor("#7C3AED"))
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(new Notification.BigTextStyle().bigText(body))
                .setContentIntent(tap)
                .setAutoCancel(true)
                .setShowWhen(true)
                .setVisibility(Notification.VISIBILITY_PRIVATE)
                .setCategory(Notification.CATEGORY_REMINDER);
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) n.setPriority(Notification.PRIORITY_HIGH).setDefaults(Notification.DEFAULT_ALL);
        try {
            manager.notify(id, n.build());
        } catch (SecurityException ignored) {
            // Notifications not allowed on this phone.
        }
    }
}
