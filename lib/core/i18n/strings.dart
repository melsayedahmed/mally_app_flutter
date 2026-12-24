import 'dart:convert';

import 'package:material_ui/material_ui.dart';

/// Interface text, the web app's way: the Arabic text is the key, and English
/// comes from the project's dictionary (`packages/shared/src/i18n/en.ts`).
/// Entries marked «not in en.ts» are new to the mobile app and still need to be
/// added to the shared dictionary when the Flutter app gets its build-time export.
const Map<String, String> _en = {
  // Brand
  'مالي': 'Mally',
  // «ملخص السنة» and the home banner (not in en.ts)
  '{0} جرام': '{0} g',
  'أضف معاملة': 'Add a transaction',
  'أغلبها على {0}': 'Mostly on {0}',
  'أغلى شهر — صرفت فيه': 'Priciest month — you spent',
  'أكبر مصروف في السنة': 'Biggest expense of the year',
  'أكتر 3 حاجات صرفت عليها': 'Your top 3 spending categories',
  'أكتر حاجة صرفت عليها': 'Top spending category',
  'أهدى شهر — صرفت فيه بس': 'Calmest month — you only spent',
  'إنجاز فتحته': 'achievements unlocked',
  'اتقدمت قد إيه؟': 'How far did you get?',
  'استثماراتك السنة دي': 'Your investing this year',
  'اضغط علشان تكمل': 'Tap to continue',
  'السنة دي سجّلت': 'This year you recorded',
  'المستوى': 'Level',
  'المشاركة من غير أي مبالغ': 'Shared without any amounts',
  'اليوم اللي الفلوس طارت فيه': 'The day the money flew',
  'تعذر تحميل ملخص السنة': 'Couldn\'t load your year in review',
  'خلصت': 'Done',
  'دخل وطلع': 'In and out',
  'دهب اشتريته': 'gold bought',
  'رحلتك في مالي': 'Your journey in Mally',
  'زادت': 'Up',
  'سنة كاملة من فلوسك… يلا نشوفها سوا': 'A whole year of your money… let\'s look at it together',
  'سنتك شهر بشهر': 'Your year, month by month',
  'شارك': 'Share',
  'شخصيتك المالية في {0}': 'Your money personality in {0}',
  'صافي ثروتك': 'Your net worth',
  'صرفت السنة دي': 'You spent this year',
  'صرفت زيادة عن دخلك': 'You spent more than you earned',
  'صرفت في يوم واحد': 'You spent in a single day',
  'عائد شهادات': 'certificate returns',
  'على {0} لوحده صرفت': 'On {0} alone you spent',
  'عم فلوس بيقولك': 'Uncle Money says',
  'عملية شرا أسهم': 'stock purchases',
  'فاضل {0} معاملة ونجهزهولك.': '{0} more transactions and it\'s ready.',
  'فضة اشتريتها': 'silver bought',
  'فلوسك اشتغلت كمان': 'Your money worked too',
  'فلوسك راحت فين؟': 'Where did your money go?',
  'في {0}': 'On {0}',
  'قلّت': 'Down',
  'مرة قبضت دورك في جمعية': 'association payouts received',
  'معاملة': 'transactions',
  'معاملة سجّلتها': 'Transactions recorded',
  'ملخص {0} في مالي 🎉': 'My {0} in Mally 🎉',
  'ملخص {0} لسه بيتجهز': 'Your {0} review is still on its way',
  'نسبة التوفير': 'Savings rate',
  'نقطة خبرة': 'XP earned',
  'وفّرت': 'You saved',
  'يعني {0} من دخلك': 'That\'s {0} of your income',
  'يوم كنت فيه ماسك فلوسك': 'days you were on top of your money',
  'يوم ورا بعض — أطول سلسلة ليك': 'days in a row — your longest streak',
  // P3 — planning & reports (budgets, income planning, payday, calendar & tasks, reports, export)
  // P4/P5 — wealth, investments & financial intelligence (en.ts, then the app's own)
  'منطقة الخطر': 'Danger zone', // not in en.ts
  'حذف الحساب نهائياً': 'Delete the account permanently',
  'حذف نهائي للحساب وكل بياناته المالية — لا يمكن التراجع عنه': 'Permanently delete the account and all its financial data — this can\'t be undone',
  'هيتحذف حسابك وكل بياناته من الخادم نهائياً. متأكد؟': 'Your account and all its data will be permanently deleted from the server. Are you sure?', // not in en.ts
  'حذف نهائي': 'Delete permanently',
  'حذف حسابي نهائياً': 'Delete my account permanently', // not in en.ts
  'سيتم حذف حسابك وكل ما سجلته: الدخل والمصروفات والمحافظ والتحويلات والقروض والجمعيات والذهب والفضة والشهادات والتقارير والتقدم. ننصحك بتصدير نسخة من بياناتك أولاً من صفحة الاستيراد والتصدير.': 'Your account and everything you recorded will be deleted: income, expenses, wallets, transfers, loans, associations, gold, silver, certificates, reports and progress. We recommend exporting a copy of your data first from the import and export page.',
  'اكتب «{0}» للتأكيد': 'Type “{0}” to confirm',
  'حذف حسابي': 'Delete my account',
  'تم حذف حسابك وكل بياناته نهائياً.': 'Your account and all its data were deleted permanently.',
  'غير متصل — بيانات محفوظة من {0}، للقراءة فقط': 'Offline — data saved {0}, read-only', // not in en.ts
  'إشعارات على الموبايل': 'Notifications on this phone', // not in en.ts
  'الإشعارات خارج التطبيق غير مفعّلة في هذه النسخة؛ الإشعارات تظهر هنا داخل التطبيق.': 'Notifications outside the app are not enabled in this build; they show here inside the app.', // not in en.ts
  'تنبيهاتك بتظهر في شريط الإشعارات وعلى شاشة القفل حتى والتطبيق مقفول. نص الإشعار لا يمر على أي خدمة خارجية: التطبيق يجيبه من حسابك مباشرة.': 'Your alerts appear in the notification shade and on the lock screen, even when the app is closed. The text never passes through an outside service: the app fetches it from your account directly.', // not in en.ts
  'الموبايل مانع إشعارات مالي — فعّلها من إعدادات الموبايل ← التطبيقات ← مالي ← الإشعارات.': 'This phone is blocking Mally\'s notifications — turn them on in Settings → Apps → Mally → Notifications.', // not in en.ts
  'إرسال إشعار تجريبي': 'Send a test notification', // not in en.ts
  'تم الإرسال — هيظهر الإشعار على الموبايل خلال ثوانٍ.': 'Sent — the notification will appear on the phone in a few seconds.', // not in en.ts
  'تعذر إرسال الإشعار التجريبي': 'Couldn\'t send the test notification', // not in en.ts
  'تعذر الحصول على رمز الإشعارات من الموبايل. تأكد من خدمات Google Play والاتصال بالإنترنت.': 'Couldn\'t get a notification token from the phone. Check Google Play services and the internet connection.', // not in en.ts
  'تجربة Pro': 'Pro trial', // not in en.ts
  'استخدم الأسهم لتحريك المحفظة، ثم احفظ الترتيب.': 'Use the arrows to move a wallet, then save the order.', // not in en.ts
  'اكتب اللون بصيغة #RRGGBB': 'Write the colour as #RRGGBB', // not in en.ts
  'تم حفظ الترتيب': 'Order saved', // not in en.ts
  'حدد محفظة ادخار من المحافظ (تعديل المحفظة ← «محفظة ادخار») لتُحسب إيداعاتك في تحديات الادخار.': 'Mark a savings wallet in Wallets (edit the wallet → “Savings wallet”) so your deposits count in savings challenges.', // not in en.ts
  'راجع التقرير الشهري والميزانية والتزاماتك القادمة، ثم سجّل أنك أنهيت المراجعة.': 'Review the monthly report, the budget and your upcoming commitments, then record that you finished the review.', // not in en.ts
  'لا توجد صورة لهذه الصفحة بعد': 'No screenshot for this page yet', // not in en.ts
  'يُعرض اسم العرض من الحساب، أو الاسم الأول إن لم يكن لديك اسم عرض.': 'Your display name from your account is shown, or your first name if you have none.', // not in en.ts
  '{0} ك.ب': '{0} KB', // not in en.ts
  'أدخل سعر الصرف: كم يساوي 1 من عملة المصدر بعملة المناسبة': 'Enter the rate: what 1 unit of the source\'s currency is worth in the event\'s currency', // not in en.ts
  'إيداع متوقع {0}': 'expected delivery {0}', // not in en.ts
  'استُلمت {0}': 'received {0}', // not in en.ts
  'اضغط للتراجع': 'tap to undo', // not in en.ts
  'افتراض للتخطيط فقط: لا يُسجَّل دخل ولا يتحرك أي رصيد.': 'A planning assumption only: no income is recorded and no balance moves.', // not in en.ts
  'الاسم (اختياري)': 'Name (optional)', // not in en.ts
  'الحقوق الممنوحة لا تكلفة لها: صافي البيع ربح محقق، ويضاف إلى نقدية المحفظة.': 'Granted rights cost nothing: the net sale is a realized gain and is added to the portfolio\'s cash.', // not in en.ts
  'النتيجة محاكاة من أرقامك المسجلة ومصادرك المتوقعة؛ لا يتحرك أي رصيد.': 'The result is a simulation from your recorded figures and expected sources; no balance moves.', // not in en.ts
  'بيانات غير كافية: يلزم {0} يوم تداول على الأقل لكل سهم في الفترة.': 'Not enough data: each stock needs at least {0} trading days in the period.', // not in en.ts
  'تبقى في السجل ملغاة مع السبب.': 'It stays in the record as voided, with the reason.', // not in en.ts
  'تحريك لأسفل': 'Move down', // not in en.ts
  'تحريك لأعلى': 'Move up', // not in en.ts
  'تعديل المصدر': 'Edit source', // not in en.ts
  'تفاصيل الطلب': 'Application details', // not in en.ts
  'تم تغيير الترتيب': 'Order changed', // not in en.ts
  'رقم موجب بحد أقصى 4 منازل عشرية': 'A positive number with at most 4 decimals', // not in en.ts
  'طلب الاكتتاب': 'Subscription application', // not in en.ts
  'عدد الشهور (فارغ: حتى موعد المناسبة)': 'Number of months (empty: until the event date)', // not in en.ts
  'لتشغيل تجربة تحتاج مصدر أسعار وأسهماً مستوردة واستراتيجية.': 'To run an experiment you need a price source, imported stocks and a strategy.', // not in en.ts
  'مرجع {0}': 'ref. {0}', // not in en.ts
  'مصدر أسعار جديد': 'New price source', // not in en.ts
  'مصدر تمويل': 'Funding source', // not in en.ts
  'ويُحذف الدخل المسجل في المحافظ: {0}': 'and the income recorded in wallets is deleted: {0}', // not in en.ts
  'عرض الكل ({0})': 'Show all ({0})', // not in en.ts
  '{0} · {1} عضو': '{0} · {1} members', // not in en.ts
  '{0} صف · {1} عمود': '{0} rows · {1} columns', // not in en.ts
  '{0} عنصر': '{0} items', // not in en.ts
  'أسئلة اليوم: {0} من {1}': 'Questions today: {0} of {1}',
  '{0} من {1} صف': '{0} of {1} rows', // not in en.ts
  '{0} مناسبة': '{0} events', // not in en.ts
  '{0} نقطة للمستوى التالي': '{0} points to the next level', // not in en.ts
  '{0}% · باقي {1} شهر': '{0}% · {1} months left', // not in en.ts
  'آخر إغلاق {0}': 'Last close {0}', // not in en.ts
  'آخر تغيير لكلمة المرور: {0}': 'Password last changed: {0}', // not in en.ts
  'أؤكد إنشاء العملية الفعلية': 'I confirm creating the real transaction', // not in en.ts
  'أثر التضخم {0}': 'Inflation effect {0}', // not in en.ts
  'أثر التكاليف على العائد': 'Cost drag on return', // not in en.ts
  'أجهزة الويدجت المرتبطة': 'Linked widget devices', // not in en.ts
  'أخبار الاستثمار': 'Investment news', // not in en.ts
  'أخبار الشركات وأثرها المحتمل على أسهمك': 'Company news and its possible effect on your stocks', // not in en.ts
  'أداء {0}': '{0} performance', // not in en.ts
  'أدخل البيانات كما في الإعلان الرسمي؛ يبقى الطرح «غير موثّق» حتى تتحقق منه.': 'Enter the data as in the official announcement; the offering stays “unverified” until you check it.', // not in en.ts
  'أدوات التحليل': 'Analysis tools', // not in en.ts
  'أدوات ذكية وأعمال': 'Smart tools & business', // not in en.ts
  'أرسلنا رابط التأكيد إلى بريدك': 'We sent the confirmation link to your email', // not in en.ts
  'أسئلة عم فلوس في اليوم': 'Questions to Uncle Money a day', // not in en.ts
  'أسهم ستُضاف: {0}': 'Stocks to be added: {0}', // not in en.ts
  'أسهم مفتوحة': 'Open holdings', // not in en.ts
  'أسهمي فقط': 'My stocks only', // not in en.ts
  'أضف البنود المعتادة': 'Add the usual items', // not in en.ts
  'أضف بنود المناسبة (القاعة، الأثاث…) لتعرف تكلفة كل جزء.': 'Add the event’s items (venue, furniture…) to know what each part costs.', // not in en.ts
  'أضف عميلاً أولاً.': 'Add a client first.', // not in en.ts
  'أضف مواعيد الجمعيات العمومية ونتائج الأعمال؛ وتظهر هنا تلقائياً مواعيد التوزيعات والإجراءات المسجلة.': 'Add general meetings and earnings dates; recorded dividends and corporate actions appear here automatically.', // not in en.ts
  'أقصى عدد مراكز مفتوحة': 'Maximum open positions', // not in en.ts
  'أكبر 5 أسهم': 'Top 5 stocks', // not in en.ts
  'أكبر سهم': 'Largest stock', // not in en.ts
  'أنشئ محفظة من «الاستثمارات» أولاً.': 'Create a portfolio from “Investments” first.', // not in en.ts
  'أو الصق الجدولين كما نسختهما من ثاندر:': 'Or paste the two tables as you copied them from Thndr:', // not in en.ts
  'أُنشئ: {0}': 'Created: {0}', // not in en.ts
  'إثبات الدفع (صورة أو PDF) — اختياري': 'Payment proof (image or PDF) — optional', // not in en.ts
  'إجمالي التكاليف': 'Total costs', // not in en.ts
  'إجمالي المحوَّل': 'Total transferred', // not in en.ts
  'إخفائي من ترتيب الداعين': 'Hide me from the referrers ranking', // not in en.ts
  'إرسال الطلب': 'Send request', // not in en.ts
  'إضافة دفعة مستحقة': 'Payment due added', // not in en.ts
  'إضافة مرحلة': 'Stage added', // not in en.ts
  'إعادة ترتيب المراحل': 'Stages reordered', // not in en.ts
  'إعادة فتح دفعة مستحقة': 'Payment due reopened', // not in en.ts
  'إعدادات عم فلوس': 'Uncle Money’s settings', // not in en.ts
  'إلغاء التحصيل': 'Reverse collection', // not in en.ts
  'إلغاء تحصيل': 'Collection reversed', // not in en.ts
  'إلغاء دفعة مستحقة': 'Payment due cancelled', // not in en.ts
  'إلغاء ربط الجهاز': 'Unlink device', // not in en.ts
  'إلى محفظة: {0}': 'Into portfolio: {0}', // not in en.ts
  'إنشاء العملية الفعلية في المحافظ': 'Create the real transaction in your wallets', // not in en.ts
  'إيقاف مشاركة بياناتك مع عم فلوس': 'Stop sharing your data with Uncle Money', // not in en.ts
  'ابدأ بعميل ومشروع': 'Start with a client and a project', // not in en.ts
  'ابدأ تجربة مجانية {0} أيام': 'Start a {0}-day free trial', // not in en.ts
  'اختبار استراتيجية على أسعار سابقة': 'Test a strategy on past prices', // not in en.ts
  'اختر العميل': 'Choose the client', // not in en.ts
  'ادخار إضافي شهرياً': 'Extra monthly saving', // not in en.ts
  'ادخرت هذا الشهر {0}': 'Saved this month: {0}', // not in en.ts
  'اسأل عن فلوسك: المصروفات والميزانية والديون والمواعيد القادمة. يمكنك أيضاً أن تطلب تسجيل مصروف أو تحويل، ويُعرض عليك قبل التنفيذ.': 'Ask about your money: spending, budget, debts and upcoming dates. You can also ask it to record an expense or a transfer — it is shown to you before anything is done.', // not in en.ts
  'استردادات منتظرة': 'Pending refunds', // not in en.ts
  'استورد من ملف Excel أو CSV': 'Import from an Excel or CSV file', // not in en.ts
  'استوردت هذا الملف من قبل ({0} مرة). المكرر يُكتشف ويُتخطى افتراضياً.': 'You imported this file before ({0} times). Duplicates are detected and skipped by default.', // not in en.ts
  'استيراد {0} صف': 'Import {0} rows', // not in en.ts
  'استيراد {0} عملية جديدة': 'Import {0} new transactions', // not in en.ts
  'استيراد المكرر أيضاً': 'Import duplicates too', // not in en.ts
  'استيراد ثاندر': 'Thndr import', // not in en.ts
  'استُورد {0} · تُخطّي {1} · فشل {2}': 'Imported {0} · skipped {1} · failed {2}', // not in en.ts
  'اسم المرحلة': 'Stage name', // not in en.ts
  'اسمك في لوحة المتصدرين': 'Your name on the leaderboard', // not in en.ts
  'اشتراكات المنصات': 'Platform subscriptions', // not in en.ts
  'اشتركوا': 'Subscribed', // not in en.ts
  'اعتماد الخطة': 'Adopt plan', // not in en.ts
  'افتح الصفحة': 'Open the page', // not in en.ts
  'اكتملت التجربة': 'Experiment completed', // not in en.ts
  'الأخبار من مصادرها كما نُشرت؛ ربطها بأسهمك آلي وقد يخطئ — راجع المصدر قبل أي قرار.': 'News is shown as its sources published it; linking it to your stocks is automatic and can be wrong — check the source before any decision.', // not in en.ts
  'الأداء': 'Performance', // not in en.ts
  'الأدوات والمساعدة': 'Tools & help', // not in en.ts
  'الأرباح غير المحققة لا تدخل في التقرير السنوي؛ تظهر في صفحة كل محفظة.': 'Unrealized gains are not in the annual report; they appear on each portfolio’s page.', // not in en.ts
  'الأفضل {0} يوم': 'Best {0} days', // not in en.ts
  'الأهلية من أسهمك': 'Eligibility from your stocks', // not in en.ts
  'الأهمية': 'Importance', // not in en.ts
  'الإجابات للمساعدة والتوعية فقط وليست استشارة مالية مرخّصة.': 'Answers are for help and awareness only, not licensed financial advice.', // not in en.ts
  'الإشارات الفنية': 'Technical signals', // not in en.ts
  'الإشارات الفنية لكل سهم ولماذا': 'Each stock’s technical signals and why', // not in en.ts
  'الإشارة وصف لما حدث في الأسعار المسجلة — ليست توصية.': 'A signal describes what happened in the recorded prices — it is not a recommendation.', // not in en.ts
  'الإضافات والتعديلات وأمان الحساب': 'Additions, edits and account security', // not in en.ts
  'الإنجازات والتقدم': 'Achievements & progress', // not in en.ts
  'الإيداعات': 'Deposits', // not in en.ts
  'الاسم والصورة وكلمة المرور والأجهزة': 'Name, picture, password and devices', // not in en.ts
  'الاشتراك في الخطة الاحترافية': 'Subscribe to Pro', // not in en.ts
  'الاشتراك والخطة': 'Subscription & plan', // not in en.ts
  'الاكتتاب بالحقوق وبيعها وانتهاؤها يُسجَّل من نسخة الويب حالياً.': 'Exercising, selling and expiring rights is recorded on the web version for now.', // not in en.ts
  'البريد الإلكتروني (اختياري)': 'Email (optional)', // not in en.ts
  'البنود': 'Items', // not in en.ts
  'البنود تُضاف بمبلغ رمزي؛ عدّل مبلغ كل بند من صفحة المناسبة.': 'Items are added with a token amount; set each item’s amount from the event’s page.', // not in en.ts
  'البيع عند الأهداف': 'Selling at targets', // not in en.ts
  'التأجيل (شهور)': 'Postponement (months)', // not in en.ts
  'التالي: {0} ({1} من {2})': 'Next: {0} ({1} of {2})', // not in en.ts
  'التجارب': 'Experiments', // not in en.ts
  'التجربة': 'Experiment', // not in en.ts
  'التجربة المجانية': 'Free trial', // not in en.ts
  'التحصيلات': 'Collections', // not in en.ts
  'التحليلات مبنية على بياناتك والأسعار المسجلة فقط — ليست توصية بالشراء أو البيع ولا وعداً بعائد.': 'Analyses use only your data and recorded prices — not a buy or sell recommendation, and no promised return.', // not in en.ts
  'التحويل ينقل المال بين محافظك — لا يُحسب دخلاً ولا مصروفاً.': 'A transfer moves money between your wallets — it is neither income nor an expense.', // not in en.ts
  'التراجع عن الاستيراد': 'Undo import', // not in en.ts
  'التراجع في الحدود': 'Drawdown within limits', // not in en.ts
  'الترتيب {0} من {1}': 'Rank {0} of {1}', // not in en.ts
  'التركّز في الحدود': 'Concentration within limits', // not in en.ts
  'التسليم {0}': 'Delivery {0}', // not in en.ts
  'التصدير في الشهر': 'Exports per month', // not in en.ts
  'التضخم السنوي المتوقع %': 'Expected yearly inflation %', // not in en.ts
  'التقارير والاكتتابات': 'Reports & offerings', // not in en.ts
  'التقدم الحالي {0} من {1}': 'Current progress {0} of {1}', // not in en.ts
  'التقديرات من بياناتك ونسبة التضخم التي تحددها — ليست وعداً. لا يتغير أي رصيد إلا إذا أكدت إنشاء عملية فعلية.': 'Estimates come from your data and the inflation rate you set — not a promise. No balance changes unless you confirm creating a real transaction.', // not in en.ts
  'التقرير السنوي والضرائب والتكاليف': 'Annual report, taxes and costs', // not in en.ts
  'التكاليف': 'Costs', // not in en.ts
  'التكلفة المخططة': 'Planned cost', // not in en.ts
  'التكلفة المستهدفة (بأسعار اليوم)': 'Target cost (today’s prices)', // not in en.ts
  'التنفيذ المباشر للعمليات البسيطة': 'Direct execution of simple operations', // not in en.ts
  'الجديد في مالي': 'What’s new in Mally', // not in en.ts
  'الجلسات': 'Sessions', // not in en.ts
  'الجمعيات العمومية والتوزيعات والإفصاحات': 'General meetings, dividends and disclosures', // not in en.ts
  'الحد الأدنى للكمية (اختياري)': 'Minimum quantity (optional)', // not in en.ts
  'الحد الأقصى للكمية (اختياري)': 'Maximum quantity (optional)', // not in en.ts
  'الحدود والاستخدام': 'Limits & usage', // not in en.ts
  'الحساب والأمان': 'Account & security', // not in en.ts
  'الحقوق': 'Rights', // not in en.ts
  'الحقوق المستحقة والمباعة والمتبقية': 'Rights entitled, sold and remaining', // not in en.ts
  'الخطة الاحترافية': 'Pro plan', // not in en.ts
  'الخطة المعتمدة': 'Adopted plan', // not in en.ts
  'الخطة تحتاج موارد إضافية': 'The plan needs additional resources', // not in en.ts
  'الخطة ممكنة بمواردك المسجلة': 'The plan is feasible with your recorded resources', // not in en.ts
  'الخيارات': 'Options', // not in en.ts
  'الربح المحقق من البيع': 'Realized profit from sales', // not in en.ts
  'الرقم بجانب العميل: المتبقي للتحصيل منه.': 'The figure next to a client: what is left to collect from them.', // not in en.ts
  'السحوبات': 'Withdrawals', // not in en.ts
  'السعر {0} · متوسط التكلفة {1} · {2}': 'Price {0} · average cost {1} · {2}', // not in en.ts
  'السلسلة الحالية': 'Current streak', // not in en.ts
  'السنة لم تنتهِ: حتى {0}': 'The year isn’t over: up to {0}', // not in en.ts
  'الشركة (اختياري)': 'Company (optional)', // not in en.ts
  'الصفوف الصحيحة فقط': 'Valid rows only', // not in en.ts
  'الصفوف المكررة': 'Duplicate rows', // not in en.ts
  'الطروحات': 'Offerings', // not in en.ts
  'الطروحات وطلباتك والتخصيص': 'Offerings, your applications and allocations', // not in en.ts
  'الظهور في لوحة المتصدرين': 'Leaderboard visibility', // not in en.ts
  'العائد الموزون بالزمن': 'Time-weighted return', // not in en.ts
  'العائد الموزون بالمبالغ': 'Money-weighted return', // not in en.ts
  'العائد محسوب من قيمك المسجلة؛ الأداء السابق لا يضمن نتائج مستقبلية.': 'Returns are computed from your recorded values; past performance doesn’t guarantee future results.', // not in en.ts
  'العجز': 'Shortfall', // not in en.ts
  'العمل الحر': 'Freelance', // not in en.ts
  'العملاء والمشاريع والتحصيل': 'Clients, projects and collections', // not in en.ts
  'العمولة لكل عملية %': 'Commission per trade %', // not in en.ts
  'الفائض': 'Surplus', // not in en.ts
  'القرار تطبيق لقواعدك على بياناتك المسجلة — ليس توصية ولا يضمن نتيجة.': 'A decision applies your rules to your recorded data — not a recommendation, and no guaranteed result.', // not in en.ts
  'القرارات': 'Decisions', // not in en.ts
  'القواعد': 'Rules', // not in en.ts
  'القيد المتوقع': 'Expected listing', // not in en.ts
  'القيمة {0} · النقدية {1} · {2} سهم': 'Value {0} · cash {1} · {2} stocks', // not in en.ts
  'القيمة في البداية': 'Starting value', // not in en.ts
  'المؤشرات وحالة الأسعار': 'Indices and price status', // not in en.ts
  'الماسح والمخاطر والأخبار والتقارير والاكتتابات': 'Scanner, risk, news, reports and offerings', // not in en.ts
  'المبلغ المتفق عليه': 'Agreed amount', // not in en.ts
  'المبلغ المتفق عليه ليس دخلاً: الدخل يُسجَّل عند التحصيل إلى محفظة.': 'The agreed amount is not income: income is recorded when collected into a wallet.', // not in en.ts
  'المبلغ يُضاف لخطة الدفع كصيانة مستحقة؛ لم يُحدد = يُخطط بصيانة الاستخدام (الأعلى).': 'The amount is added to the payment plan as maintenance due; undecided = planned at the usage maintenance (the higher one).', // not in en.ts
  'المتاح بحلول الموعد': 'Available by the date', // not in en.ts
  'المتحصلات': 'Proceeds', // not in en.ts
  'المحصَّل': 'Collected', // not in en.ts
  'المراحل (سطر لكل مرحلة، اختياري)': 'Stages (one per line, optional)', // not in en.ts
  'عم فلوس مش متاح دلوقتي': 'Uncle Money isn’t available right now', // not in en.ts
  'المستوى {0} · {1} نقطة خبرة': 'Level {0} · {1} XP', // not in en.ts
  'المستوى والتحديات والإنجازات': 'Level, challenges and achievements', // not in en.ts
  'المطلوب للتعافي': 'Needed to recover', // not in en.ts
  'المعاملات، الدخل، المصروفات، التحويلات، الذهب، الشهادات، المحافظ، التصنيفات ومصادر الدخل. 4 ميجابايت و5,000 صف على الأكثر.': 'Transactions, income, expenses, transfers, gold, certificates, wallets, categories and income sources. Up to 4 MB and 5,000 rows.', // not in en.ts
  'المكافآت': 'Rewards', // not in en.ts
  'المكسب': 'Gain', // not in en.ts
  'الملف أكبر من الحد: يُستورد أول 5,000 صف فقط.': 'The file is over the limit: only the first 5,000 rows are imported.', // not in en.ts
  'الملف كبير — 3 ميجابايت على الأكثر': 'The file is too large — 3 MB at most', // not in en.ts
  'المنتهي': 'Expired', // not in en.ts
  'المهام والتحديات والإنجازات': 'Tasks, challenges and achievements', // not in en.ts
  'المواعيد والشروط': 'Dates & terms', // not in en.ts
  'المُدّخر لها': 'Set aside for it', // not in en.ts
  'المُغطّى': 'Covered', // not in en.ts
  'المُكتتب به': 'Exercised', // not in en.ts
  'النتائج': 'Results', // not in en.ts
  'النتيجة محاكاة من أرقامك المسجلة؛ مصادر التمويل التفصيلية تُدار من نسخة الويب وتبقى كما هي عند الحفظ هنا.': 'The result is a simulation from your recorded figures; detailed funding sources are managed on the web and kept as they are when you save here.', // not in en.ts
  'النقاط تُحسب من نشاطك الحقيقي في التطبيق — لا تؤثر على أي رصيد.': 'Points come from your real activity in the app — they affect no balance.', // not in en.ts
  'النقاط على استخدامك المنظم للأدوات — لا علاقة لها بربح أو خسارة.': 'Points reward organized use of the tools — they have nothing to do with profit or loss.', // not in en.ts
  'النقدية بعد الاستيراد': 'Cash after import', // not in en.ts
  'الهدف الشهري للادخار': 'Monthly savings target', // not in en.ts
  'الهدف الشهري للادخار (اختياري)': 'Monthly savings target (optional)', // not in en.ts
  'الهواتف المرتبطة بويدجت الإضافة السريعة على الشاشة الرئيسية.': 'Phones linked to the quick-add home-screen widget.', // not in en.ts
  'الورقة': 'Sheet', // not in en.ts
  'الوقف المتحرك': 'Trailing stop', // not in en.ts
  'انتهت {0}': 'Finished {0}', // not in en.ts
  'بإشارات': 'With signals', // not in en.ts
  'باسمي': 'With my name', // not in en.ts
  'باقي {0}': '{0} left', // not in en.ts
  'باقي {0} يوم': '{0} days left', // not in en.ts
  'بدأت التجربة المجانية': 'Free trial started', // not in en.ts
  'بدون أسعار': 'Without prices', // not in en.ts
  'بدون اسم': 'Anonymous', // not in en.ts
  'بدون عملية فعلية: يُسجَّل المبلغ في المناسبة فقط ولا يتغير أي رصيد.': 'Without a real transaction: the amount is recorded in the event only and no balance changes.', // not in en.ts
  'بدون مزود أسعار مفعّل لا تظهر قيم المؤشرات؛ لم نخترع أي سعر.': 'Without an active price provider, index values don’t show; no price is invented.', // not in en.ts
  'بمعدل ادخارك الحالي تصل في {0}': 'At your current saving rate you get there on {0}', // not in en.ts
  'بند جديد': 'New item', // not in en.ts
  'تأكيد وتسجيل': 'Confirm & record', // not in en.ts
  'تابع طرحاً من تقويم الطروحات، أو أضف طرحاً من إعلانه الرسمي.': 'Follow an offering from the offerings calendar, or add one from its official announcement.', // not in en.ts
  'تبقى في السجل ملغاة ولا تُحسب في المتبقي.': 'It stays in the record as cancelled and isn’t counted as outstanding.', // not in en.ts
  'تجربة جديدة': 'New experiment', // not in en.ts
  'تحتاج {0} شهرياً · {1}': 'Needs {0} a month · {1}', // not in en.ts
  'تحديات مقفلة': 'Locked challenges', // not in en.ts
  'تحديات نشطة': 'Active challenges', // not in en.ts
  'تحصل على مزايا الخطة الاحترافية {0} أيام، مرة واحدة لكل حساب، بدون دفع.': 'You get Pro features for {0} days, once per account, without paying.', // not in en.ts
  'تخطّي المكرر': 'Skip duplicates', // not in en.ts
  'تشغيل': 'Run', // not in en.ts
  'تظهر أحدث {0} تحويلات من {1}.': 'Showing the latest {0} of {1} transfers.', // not in en.ts
  'تظهر هنا حقوق زيادات رأس المال المسجلة على أسهمك.': 'Rights from capital increases recorded on your stocks appear here.', // not in en.ts
  'تعديل التفاصيل': 'Edit details', // not in en.ts
  'تعديل الحدث': 'Edit event', // not in en.ts
  'تعديل الخطة': 'Edit plan', // not in en.ts
  'تعود صورتك إلى الحرف الأول من اسمك.': 'Your picture goes back to your name’s initial.', // not in en.ts
  'تغطية البيانات {0}%': 'Data coverage {0}%', // not in en.ts
  'تغيير': 'Change', // not in en.ts
  'تغيير الرقم يحتاج كلمة المرور الحالية': 'Changing the number needs your current password', // not in en.ts
  'تغيير حالة مرحلة': 'Stage status changed', // not in en.ts
  'تفاصيل الأصل': 'Asset details', // not in en.ts
  'تقارير الاستثمار': 'Investment reports', // not in en.ts
  'تقديم الطلب والدفع والتخصيص والاسترداد يُسجَّل من نسخة الويب حالياً؛ هنا متابعة الطروحات وأرقامها.': 'Applying, paying, allocations and refunds are recorded on the web for now; here you follow offerings and their figures.', // not in en.ts
  'تقويم السوق': 'Market calendar', // not in en.ts
  'تكاليف التداول': 'Trading costs', // not in en.ts
  'تكلفة التمويل': 'Financing cost', // not in en.ts
  'تم إرسال طلب الاشتراك — سيُراجع ويُفعّل بعد التأكد من الدفع': 'Subscription request sent — it is activated after the payment is confirmed', // not in en.ts
  'تم إلغاء التحصيل': 'Collection reversed', // not in en.ts
  'تم إلغاء الطلب': 'Request cancelled', // not in en.ts
  'تم اعتماد الخطة': 'Plan adopted', // not in en.ts
  'تم الإلغاء': 'Cancelled', // not in en.ts
  'تم الاستيراد': 'Imported', // not in en.ts
  'تم تحقيقها': 'Achieved', // not in en.ts
  'تم تسجيل التحصيل': 'Collection recorded', // not in en.ts
  'تم تسجيل المراجعة': 'Review recorded', // not in en.ts
  'تم حذف المستند': 'Document deleted', // not in en.ts
  'تم حفظ التفاصيل': 'Details saved', // not in en.ts
  'تمت إعادة الفتح': 'Reopened', // not in en.ts
  'تمت المراجعة': 'Reviewed', // not in en.ts
  'تمت الموافقة': 'Approved', // not in en.ts
  'تمت متابعة الطرح': 'Offering followed', // not in en.ts
  'توزيعات {0}': 'Dividends {0}', // not in en.ts
  'توزيعات {0} · تكاليف {1}': 'Dividends {0} · costs {1}', // not in en.ts
  'تُحتسب الدعوة بعد أن يؤكد صديقك بريده الإلكتروني.': 'An invite counts once your friend confirms their email.', // not in en.ts
  'تُحذف المناسبة وبنودها وخططها وسجلها. العمليات الفعلية التي أنشأتها تبقى في محافظك.': 'The event, its items, plans and history are deleted. Real transactions you created stay in your wallets.', // not in en.ts
  'تُحذف كل السجلات التي أضافها هذا الاستيراد وتعود الأرصدة كما كانت.': 'Every record this import added is deleted and balances return to what they were.', // not in en.ts
  'تُحذف كل محادثاتك مع عم فلوس نهائياً.': 'All your conversations with Uncle Money are deleted permanently.', // not in en.ts
  'تُحذف من سجل المناسبة. إن أنشأت عملية فعلية معها فهي تبقى في محفظتك.': 'It is removed from the event’s history. A real transaction created with it stays in your wallet.', // not in en.ts
  'تُحذف نتيجة التجربة فقط.': 'Only the experiment’s result is deleted.', // not in en.ts
  'جارٍ التفكير…': 'Thinking…', // not in en.ts
  'جدول الأوامر (Orders)': 'Orders table', // not in en.ts
  'جدول المعاملات (Transactions)': 'Transactions table', // not in en.ts
  'جرّب «مالي» لتنظيم فلوسك: {0}': 'Try Mally to organize your money: {0}', // not in en.ts
  'حدث جديد': 'New event', // not in en.ts
  'حدد أعمدة الحقول المطلوبة: {0}': 'Choose the columns of the required fields: {0}', // not in en.ts
  'حذف الحدث': 'Delete event', // not in en.ts
  'حذف الحركة': 'Delete entry', // not in en.ts
  'حذف الصورة الشخصية': 'Remove profile picture', // not in en.ts
  'حذف العميل نهائياً': 'Delete client permanently', // not in en.ts
  'حذف المناسبة': 'Delete event', // not in en.ts
  'حذف كل المحادثات': 'Delete all conversations', // not in en.ts
  'حقوق نشطة': 'Active rights', // not in en.ts
  'حوّل المبلغ إلى:': 'Transfer the amount to:', // not in en.ts
  'خطة جديدة': 'New plan', // not in en.ts
  'خطتك وحدودها': 'Your plan and its limits', // not in en.ts
  'خطتك وحدودها وطلبات الاشتراك': 'Your plan, its limits and subscription requests', // not in en.ts
  'خطط لمناسبة كبيرة': 'Plan a big event', // not in en.ts
  'دعوة الأصدقاء': 'Invite friends', // not in en.ts
  'دفعة مقدمة بدون جدول': 'Unscheduled advance', // not in en.ts
  'رأس المال الافتراضي': 'Assumed capital', // not in en.ts
  'رأس المال والنتيجة': 'Capital & result', // not in en.ts
  'رابط (اختياري)': 'Link (optional)', // not in en.ts
  'رابط نشرة الاكتتاب (اختياري)': 'Prospectus link (optional)', // not in en.ts
  'راجع شهر {0}: الدخل والمصروفات والميزانية، واحصل على نقاط.': 'Review {0}: income, expenses and budget — and earn points.', // not in en.ts
  'راجعت شهر {0}': 'You reviewed {0}', // not in en.ts
  'ربح غير محقق': 'Unrealized gain', // not in en.ts
  'رسوم وضرائب أخرى': 'Other fees and taxes', // not in en.ts
  'رقم الموبايل (اختياري)': 'Mobile number (optional)', // not in en.ts
  'رمز السهم (اختياري)': 'Stock symbol (optional)', // not in en.ts
  'رموز الاسترداد': 'Recovery codes', // not in en.ts
  'زواج، شقة، سيارة، سفر': 'Wedding, home, car, travel', // not in en.ts
  'زواج، شقة، سيارة، سفر — اعرف تكلفتها مع التضخم وكم تدخر كل شهر لتصل في موعدها.': 'Wedding, home, car, travel — know the cost with inflation and how much to save each month to get there on time.', // not in en.ts
  'سارية حتى {0}': 'Valid until {0}', // not in en.ts
  'ستظل مسجلاً على هذا الجهاز فقط.': 'You stay signed in on this device only.', // not in en.ts
  'سجل الإشارات': 'Signal history', // not in en.ts
  'سجل المتابعة': 'Follow-up log', // not in en.ts
  'سجلات الذهب والفضة': 'Gold & silver records', // not in en.ts
  'سجّل ما اتفقت عليه مع العميل، ومواعيد الدفعات، وما حصّلته — وتابع المتأخر والمتبقي.': 'Record what you agreed with the client, the payment dates and what you collected — and follow what’s overdue and outstanding.', // not in en.ts
  'سجّل ما يحدث للأصل بتاريخه: زيارة، تسليم، صيانة، عرض سعر.': 'Record what happens to the asset with its date: a visit, a handover, maintenance, an offer.', // not in en.ts
  'سجّلوا': 'Registered', // not in en.ts
  'سعر الطرح (اختياري)': 'Offer price (optional)', // not in en.ts
  'سعر الطرح {0}': 'Offer price {0}', // not in en.ts
  'سنوي {0}': 'Annual {0}', // not in en.ts
  'سيحتاج هذا الجهاز إلى تسجيل الدخول مرة أخرى.': 'This device will need to sign in again.', // not in en.ts
  'سيُستخدم': 'Will be used', // not in en.ts
  'سيُستورد': 'To import', // not in en.ts
  'سُجّلت {0} عملية · أسهم جديدة {1}': '{0} transactions recorded · new stocks {1}', // not in en.ts
  'شرح كل صفحة وخطواتها': 'Every page and its steps', // not in en.ts
  'شرح لكل صفحة مع خطوات المهام المهمة.': 'Every page explained, with steps for the key tasks.', // not in en.ts
  'شهور مكافأة': 'Reward months', // not in en.ts
  'صافي النتيجة': 'Net result', // not in en.ts
  'صحّح الأخطاء في الملف، أو اختر «الصفوف الصحيحة فقط».': 'Fix the errors in the file, or choose “Valid rows only”.', // not in en.ts
  'صديق #{0}': 'Friend #{0}', // not in en.ts
  'صفوف تحتاج انتباهك': 'Rows that need your attention', // not in en.ts
  'صندوق الطوارئ (اختياري)': 'Emergency fund (optional)', // not in en.ts
  'صنّف عملاءك ومشاريعك بوسوم مثل «تصميم» أو «شركات».': 'Tag your clients and projects, e.g. “Design” or “Companies”.', // not in en.ts
  'طريقة التسجيل': 'How to record', // not in en.ts
  'طريقة الدفع المتوقعة': 'Expected payment method', // not in en.ts
  'طلب اشتراك': 'Subscription request', // not in en.ts
  'طلبات الاشتراك': 'Subscription requests', // not in en.ts
  'طلبات الاكتتاب': 'Applications', // not in en.ts
  'طلباتك': 'Your applications', // not in en.ts
  'عدد التحويلات': 'Transfers', // not in en.ts
  'على المسار': 'On track', // not in en.ts
  'عن دفعة': 'For payment due', // not in en.ts
  'عند {0} مشتركين: {1} شهر': 'At {0} subscribers: {1} months', // not in en.ts
  'عند وجود أخطاء': 'When there are errors', // not in en.ts
  'غير متاح: {0}': 'Unavailable: {0}', // not in en.ts
  'غير مجدول': 'Unscheduled', // not in en.ts
  'غير موجودة في حسابك: {0}': 'Not in your account: {0}', // not in en.ts
  'فتح رابط الدفع': 'Open payment link', // not in en.ts
  'فتحت {0} من {1} إنجاز': 'You unlocked {0} of {1} achievements', // not in en.ts
  'فترة استخدام': 'Usage period', // not in en.ts
  'فترة تجريبية': 'Trial', // not in en.ts
  'فترة سماح': 'Grace period', // not in en.ts
  'فحص الملف': 'Check file', // not in en.ts
  'فلوسك اليومية': 'Everyday money', // not in en.ts
  'في اليد {0}': 'On hand {0}', // not in en.ts
  'قارن بين الشراء النقدي والتقسيط والتأجيل.': 'Compare paying cash, installments and postponing.', // not in en.ts
  'قرارات {0}': '{0} decisions', // not in en.ts
  'قسط شهري بعد الموعد': 'Monthly installment after the date', // not in en.ts
  'قواعدك': 'Your rules', // not in en.ts
  'قيمة التعاقد ليست دخلاً. التحصيل إلى محفظة يُسجَّل دخلاً تحت مصدر الدخل الذي تختاره؛ والتحصيل بدون محفظة يُتابع هنا فقط.': 'Contract value is not income. A collection into a wallet is recorded as income under the source you choose; one without a wallet is only tracked here.', // not in en.ts
  'كل {0} تسجيلات مؤكدة = شهر Pro': 'Every {0} confirmed sign-ups = one Pro month', // not in en.ts
  'كل تحويل حسب الشهر والمحفظة': 'Every transfer by month and wallet', // not in en.ts
  'كود الدعوة': 'Invite code', // not in en.ts
  'كود الدعوة والمكافآت': 'Invite code and rewards', // not in en.ts
  'كيف تُحسب الأرقام': 'How the figures are calculated', // not in en.ts
  'لا توجد أجهزة مرتبطة': 'No linked devices', // not in en.ts
  'لا توجد أخبار': 'No news', // not in en.ts
  'لا توجد أسهم للفحص': 'No stocks to scan', // not in en.ts
  'لا توجد إشارات حالياً': 'No signals now', // not in en.ts
  'لا توجد إشارات سابقة': 'No earlier signals', // not in en.ts
  'لا توجد تجارب بعد': 'No experiments yet', // not in en.ts
  'لا توجد تحويلات في هذا الشهر': 'No transfers this month', // not in en.ts
  'لا توجد حركات بعد': 'No entries yet', // not in en.ts
  'لا توجد حقوق اكتتاب': 'No subscription rights', // not in en.ts
  'لا توجد دفعات مجدولة': 'No scheduled payments', // not in en.ts
  'لا توجد طروحات': 'No offerings', // not in en.ts
  'لا توجد محادثات بعد': 'No conversations yet', // not in en.ts
  'لا توجد مراحل': 'No stages', // not in en.ts
  'لا توجد مشاريع': 'No projects', // not in en.ts
  'لا توجد وسوم': 'No tags', // not in en.ts
  'لا يغيّر أي رصيد ولا يُحسب دخلاً: يُتابع في المشروع فقط.': 'Changes no balance and isn’t income: tracked in the project only.', // not in en.ts
  'لا يوجد ادخار منتظم بعد': 'No regular saving yet', // not in en.ts
  'لا يوجد تذبذب محسوب': 'No volatility computed', // not in en.ts
  'لا يوجد تطبيق على الجهاز يفتح هذا الرابط': 'No app on this phone opens this link', // not in en.ts
  'لا يوجد عملاء': 'No clients', // not in en.ts
  'لا يوجد مزود أسعار مفعّل: التحليلات تعتمد على الأسعار التي تسجلها بنفسك.': 'No price provider is active: analyses rely on the prices you record yourself.', // not in en.ts
  'لا يُسجَّل شيء قبل أن تراجع النتيجة وتؤكد الاستيراد.': 'Nothing is recorded before you review the result and confirm the import.', // not in en.ts
  'لا يُسجَّل شيء قبل المعاينة والتأكيد؛ العمليات المسجلة من قبل لا تتكرر.': 'Nothing is recorded before the preview and your confirmation; transactions already recorded are not repeated.', // not in en.ts
  'لتشغيل تجربة تحتاج مصدر أسعار وأسهماً مستوردة واستراتيجية. الاستيراد وبناء الاستراتيجية من نسخة الويب.': 'To run an experiment you need a price source, imported stocks and a strategy. Importing and building strategies is on the web.', // not in en.ts
  'لديك طلب قيد المراجعة. يمكنك إلغاؤه وإرسال طلب جديد.': 'You have a request under review. You can cancel it and send a new one.', // not in en.ts
  'لم تستورد أي ملف بعد': 'You haven’t imported any file yet', // not in en.ts
  'لم تُضف تفاصيل بعد: المساحة والموقع والمشروع وغيرها.': 'No details yet: area, location, project and more.', // not in en.ts
  'لم يُحدد الاستخدام': 'Usage not decided', // not in en.ts
  'لم يُحدد بعد': 'Not decided yet', // not in en.ts
  'لم يُسجل تحصيل بعد': 'No collection recorded yet', // not in en.ts
  'لم يُفعَّل مزود الذكاء الاصطناعي على الخادم.': 'No AI provider is enabled on the server.', // not in en.ts
  'لن يُرسل أي شيء لعم فلوس حتى توافق مرة أخرى.': 'Nothing is sent to Uncle Money until you agree again.', // not in en.ts
  'لن يُستخدم': 'Won’t be used', // not in en.ts
  'ليست دخلاً': 'Not income', // not in en.ts
  'مؤشر المخاطر: {0}': 'Risk score: {0}', // not in en.ts
  'مؤشر وصفي من بياناتك المسجلة (0 أقل مخاطرة) — ليس تقييماً استثمارياً ولا توصية.': 'A descriptive score from your recorded data (0 = least risk) — not an investment rating or recommendation.', // not in en.ts
  'ما ادخرته لها حتى الآن (اختياري)': 'Saved for it so far (optional)', // not in en.ts
  'ما الذي يحتويه الملف؟': 'What does the file contain?', // not in en.ts
  'ما في الصفحة': 'On the page', // not in en.ts
  'ماسح الأسهم': 'Stock scanner', // not in en.ts
  'مبلغ يدوي': 'Manual amount', // not in en.ts
  'متأخر عن الخطة': 'Behind plan', // not in en.ts
  'متأخرة {0} يوم': '{0} days overdue', // not in en.ts
  'متابعة الطرح': 'Follow offering', // not in en.ts
  'متاح الاكتتاب': 'Can subscribe', // not in en.ts
  'متاح البيع': 'Can sell', // not in en.ts
  'متحصلات {0}': 'Proceeds {0}', // not in en.ts
  'متوسط ادخارك {0}': 'Your average saving {0}', // not in en.ts
  'متوسط التكلفة': 'Average cost', // not in en.ts
  'مثال: الدفعة المقدمة': 'e.g. the advance', // not in en.ts
  'محافظ الادخار': 'Savings wallets', // not in en.ts
  'محجوز حالياً': 'Held now', // not in en.ts
  'محصَّل {0}': 'Collected {0}', // not in en.ts
  'محصَّل {0} من {1}': 'Collected {0} of {1}', // not in en.ts
  'محفظة الادخار (اختياري)': 'Savings wallet (optional)', // not in en.ts
  'مخاطر {0}': '{0} risk', // not in en.ts
  'مخفي': 'Hidden', // not in en.ts
  'مدفوعة من مدخر المناسبة': 'Paid from the event’s savings', // not in en.ts
  'مراجعة المكرر': 'Review duplicates', // not in en.ts
  'مرتفع': 'High', // not in en.ts
  'مركز المساعدة': 'Help center', // not in en.ts
  'مركزك': 'Your position', // not in en.ts
  'مزود الأسعار: {0} · {1} ورقة مالية': 'Price provider: {0} · {1} securities', // not in en.ts
  'مزود البيانات غير مُعدّ': 'Data provider not configured', // not in en.ts
  'مستورد': 'Imported', // not in en.ts
  'مسجل': 'Recorded', // not in en.ts
  'مسجل يدوياً': 'Recorded by hand', // not in en.ts
  'مشروع': 'Project', // not in en.ts
  'مصروف أو دخل أو شراء ببطاقة مكتمل البيانات يُسجَّل بدون تأكيد. التحويلات والديون تحتاج تأكيدك دائماً.': 'A complete expense, income or card purchase is recorded without confirmation. Transfers and debts always need your confirmation.', // not in en.ts
  'معدل الدوران': 'Turnover', // not in en.ts
  'معمل الاستراتيجيات': 'Strategy Lab', // not in en.ts
  'مقارنة بالمؤشرات': 'Against benchmarks', // not in en.ts
  'مكافآت الاستثمار': 'Investment rewards', // not in en.ts
  'مكتمل {0}%': '{0}% complete', // not in en.ts
  'ملف Excel من ثاندر (اختياري)': 'Excel file from Thndr (optional)', // not in en.ts
  'من دعوتهم': 'People you invited', // not in en.ts
  'من قيمة التعاقد': 'Of the contract value', // not in en.ts
  'من ملف Excel أو CSV': 'From an Excel or CSV file', // not in en.ts
  'منخفض': 'Low', // not in en.ts
  'منه {0} لمحفظة': '{0} of it to a wallet', // not in en.ts
  'منه توزيعات': 'Of which dividends', // not in en.ts
  'منه غير محقق': 'Of which unrealized', // not in en.ts
  'منه محقق': 'Of which realized', // not in en.ts
  'مواعيد تسليم قريبة': 'Upcoming deadlines', // not in en.ts
  'موضوعات ذات صلة': 'Related topics', // not in en.ts
  'موعد الدفع (اختياري)': 'Payment date (optional)', // not in en.ts
  'مُغطّى {0} من {1}': 'Covered {0} of {1}', // not in en.ts
  'نتيجة الاختبار على أسعار سابقة لا تضمن نتائج مستقبلية.': 'A test on past prices doesn’t guarantee future results.', // not in en.ts
  'نسبة التمويل السنوية %': 'Yearly financing rate %', // not in en.ts
  'نسبة الربح': 'Gain %', // not in en.ts
  'نشرة الاكتتاب': 'Prospectus', // not in en.ts
  'نقاطك': 'Your points', // not in en.ts
  'نوع الخدمة (اختياري)': 'Service type (optional)', // not in en.ts
  'هذا الشهر {0}': 'This month {0}', // not in en.ts
  'يبدأ بعد ربح {0}': 'Starts after a {0} gain', // not in en.ts
  'يبقى التحصيل في السجل ملغى، ويُحذف دخله من المحفظة إن كان لها.': 'The collection stays in the record as reversed, and its income is removed from the wallet if it went to one.', // not in en.ts
  'يتوقف الويدجت على هذا الجهاز عن الإضافة لحسابك.': 'The widget on that device stops adding to your account.', // not in en.ts
  'يمكنك التراجع عن الاستيراد من سجل الاستيراد.': 'You can undo the import from the import history.', // not in en.ts
  'يُحذف «{0}» مع {1} مشروع و{2} دفعة مستحقة و{3} تحصيل.': '“{0}” is deleted with {1} projects, {2} payments due and {3} collections.', // not in en.ts
  'يُسجَّل تحويل من المحفظة المختارة إلى محفظة ادخار المناسبة.': 'A transfer is recorded from the chosen wallet to the event’s savings wallet.', // not in en.ts
  'يُسجَّل تحويل من محفظة ادخار المناسبة إلى المحفظة المختارة.': 'A transfer is recorded from the event’s savings wallet to the chosen wallet.', // not in en.ts
  'يُسجَّل دخلاً في المحفظة تحت مصدر الدخل المختار، ويزيد رصيدها.': 'Recorded as income in the wallet under the chosen source, raising its balance.', // not in en.ts
  'يُسجَّل مصروف من المحفظة المختارة تحت التصنيف المختار.': 'An expense is recorded from the chosen wallet under the chosen category.', // not in en.ts
  'يُقاس الادخار من محافظ الادخار التي تحددها في إعدادات المحفظة.': 'Saving is measured from the savings wallets you set in wallet settings.', // not in en.ts
  'يُلغى الطلب ولا يُراجع.': 'The request is cancelled and won’t be reviewed.', // not in en.ts
  'Pro حتى': 'Pro until',
  '{0} · بلا حد': '{0} · no limit',
  '{0} تجربة': '{0} experiments',
  '{0} عميل · {1} مشروع': '{0} clients · {1} projects',
  '{0} متأخرة': '{0} overdue',
  '{0} مشروع': '{0} projects',
  'آخر استخدام {0}': 'Last used {0}',
  'آخر التحديثات': 'Latest updates',
  'آخر النشاط': 'Latest activity',
  'آخر النقاط': 'Latest points',
  'آخر موعد للدفع': 'Payment deadline',
  'أبريل': 'April',
  'أخطاء': 'Errors',
  'أدخل الرمز المكوّن من 6 أرقام الذي يظهر في التطبيق.': 'Enter the 6-digit code the app shows.',
  'أدخل عدد شهور التأجيل': 'Enter the months to postpone',
  'أدخل عدد شهور التقسيط': 'Enter the installment months',
  'أدوات المطبخ': 'Kitchenware',
  'أساسي': 'Essential',
  'أسطوري': 'Legendary',
  'أسعار مسجلة غير كافية للفحص الفني': 'Not enough recorded prices for the technical checks',
  'أسماء الأشخاص في ديونك وسلفك': 'Names of the people in your debts and loans',
  'أسماء تصنيفاتك ومصادر دخلك ومحافظك وبطاقاتك وأرصدتها': 'The names of your categories, income sources, wallets and cards, and their balances',
  'أسهم ذات إشارات هابطة': 'Stocks with bearish signals',
  'أسهم مخصصة': 'Allocated shares',
  'أصل مملوك': 'Asset',
  'أغسطس': 'August',
  'أقصى تراجع': 'Maximum drawdown',
  'أكبر قطاع': 'Largest sector',
  'أكتوبر': 'October',
  'أكّد إنشاء العملية الفعلية أولاً': 'Confirm creating the real transaction first',
  'أمان': 'Security',
  'أمان الحساب': 'Account security',
  'أهداف الادخار': 'Savings goals',
  'أوافق وأبدأ': 'I agree, let\'s start',
  'أولوية {0}': '{0} priority',
  'أولوية عالية': 'High priority',
  'أولوية متوسطة': 'Medium priority',
  'أولوية منخفضة': 'Low priority',
  'أي بيانات لمستخدمين آخرين': 'Any data of other users',
  'أيام بيع أكبر مركز': 'Days to sell the largest position',
  'إجماليات الدخل والمصروفات لآخر 12 شهراً': 'Income and expense totals for the last 12 months',
  'إرسال': 'Send',
  'إزاي أوفر 10% من دخلي؟': 'How do I save 10% of my income?',
  'إشارات الماسح': 'Scanner signals',
  'إصلاح': 'Fix',
  'إعادة بيع': 'Resale',
  'إعادة تعيين كلمة المرور': 'Password reset',
  'إعادة فتح': 'Reopen',
  'إلغاء الربط': 'Unlink',
  'إلغاء الطلب': 'Cancel the application',
  'إلى (شهر-يوم)': 'To (month-day)',
  'إنشاء التصنيفات ومصادر الدخل غير الموجودة': 'Create the missing categories and income sources',
  'إنشاء المشروع': 'Create the project',
  'إنشاء رموز جديدة': 'Create new codes',
  'إنهاء جلسة على جهاز': 'Signed out a device',
  'إيقاف التحقق بخطوتين': 'Turn off two-step verification',
  'إيقاف المشاركة': 'Stop sharing',
  'إيه المصاريف المتكررة الجاية؟': 'What are the upcoming recurring expenses?',
  'ابحث في الدليل': 'Search the guide',
  'ابدأ': 'Start',
  'احتياطي التشغيل': 'Operating reserve',
  'احفظ رموز الاسترداد في مكان آمن الآن: لن تظهر مرة أخرى. كل رمز يعمل مرة واحدة إذا فقدت هاتفك.': 'Save the recovery codes somewhere safe now: they won\'t be shown again. Each works once if you lose your phone.',
  'اختر المحفظة التي يُضاف إليها التحصيل': 'Choose the wallet the collection is added to',
  'اختر اليوم والشهر': 'Choose the month and day',
  'اختر سهمًا واحدًا على الأقل': 'Choose at least one stock',
  'اختر طريقة الدفع': 'Choose a payment method',
  'اختيار': 'Choose',
  'اختيار ملف': 'Choose a file',
  'اختياري': 'Optional',
  'ادخار للمناسبة': 'Saving for the event',
  'استلام سداد سلفة': 'Receive a loan repayment',
  'استيراد البيانات': 'Import data',
  'استيراد ملف آخر': 'Import another file',
  'اسم الخطة': 'Plan name',
  'اسم العرض: {0}': 'Display name: {0}',
  'اسم المشروع': 'Project name',
  'اسم النوع': 'Type name',
  'اسم الوحدة أو الشاليه': 'Unit or chalet name',
  'اشترك في Pro': 'Subscribed to Pro',
  'افتح تطبيق المصادقة على هاتفك واختر إضافة حساب بمفتاح الإعداد (أو افتح الرابط من الهاتف).': 'Open the authenticator app on your phone and add an account with a setup key (or open the link on the phone).',
  'اكتب سؤالك': 'Type your question',
  'الأثاث': 'Furniture',
  'الأثاث والأجهزة': 'Furniture and appliances',
  'الأجهزة الكهربائية': 'Electrical appliances',
  'الأجهزة المسجّلة': 'Registered devices',
  'الأرقام اللي عم فلوس بيعتمد عليها': 'The figures Uncle Money relies on',
  'الأسهم': 'Stocks',
  'الأمان': 'Security',
  'الإجابات للمساعدة والتوعية فقط وليست استشارة مالية مرخّصة. يمكنك إيقاف المشاركة في أي وقت.': 'Answers are for help and awareness only and aren\'t licensed financial advice. You can stop sharing at any time.',
  'الإشارات': 'Signals',
  'الإضافات': 'Additions',
  'الإعلان': 'Announcement',
  'الإقامة': 'Accommodation',
  'الإكسسوارات': 'Accessories',
  'الإنجازات': 'Achievements',
  'الاتجاه (المتوسطان 20 و50)': 'Trend (20- and 50-day averages)',
  'الاستحقاق {0}': 'Due {0}',
  'الاستخدام': 'Usage',
  'الاستراتيجيات': 'Strategies',
  'الاستراتيجية': 'Strategy',
  'الاستلام الفعلي': 'Actual delivery',
  'الاستلام المتوقع': 'Expected delivery',
  'الاشتراك': 'Subscription',
  'الاشتراك ومواعيد الاستخدام': 'Subscription and usage dates',
  'الاكتتابات': 'Subscriptions',
  'البند': 'Item',
  'البند (اختياري)': 'Item (optional)',
  'التأشيرة': 'Visa',
  'التأمين': 'Insurance',
  'التحديات': 'Challenges',
  'التحديث': 'Update',
  'التحويلات بين المحافظ': 'Transfers between wallets',
  'التخصيص المتوقع': 'Expected allocation',
  'التذاكر': 'Tickets',
  'التذبذب': 'Volatility',
  'التذبذب السنوي': 'Annual volatility',
  'التراجع الحالي': 'Current drawdown',
  'التراجع من أعلى إغلاق': 'Fall from the highest close',
  'التراجع من القمة': 'Drawdown',
  'التراخيص': 'Permits',
  'الترخيص': 'Licensing',
  'التركّز': 'Concentration',
  'التسجيل والعمولة': 'Registration and commission',
  'التسويق': 'Marketing',
  'التشطيب': 'Finishing',
  'التعاقد والاستلام': 'Contract and delivery',
  'التعديلات': 'Edits',
  'التفاصيل': 'Details',
  'التكلفة الإجمالية': 'Total cost',
  'التكلفة المتوقعة': 'Projected cost',
  'الحجم (OBV)': 'Volume (OBV)',
  'الحد الأدنى': 'Minimum',
  'الحد الأقصى': 'Maximum',
  'الحد المرتفع للسهم': 'Stock high limit',
  'الخصم': 'Deduction',
  'الخطة المجانية': 'Free plan',
  'الدعم والمقاومة': 'Support and resistance',
  'الدفعات المستحقة': 'Payments due',
  'الدهانات': 'Painting',
  'الدور': 'Turn',
  'الرقم التسلسلي': 'Serial number',
  'الزواج': 'Wedding',
  'السباكة والكهرباء': 'Plumbing and electrics',
  'السفر': 'Travel',
  'السنة': 'Year',
  'الشبكة': 'Engagement jewelry',
  'الصفوف': 'Rows',
  'الصورة الشخصية': 'Profile photo',
  'الصيانة السنوية': 'Yearly maintenance',
  'الصيانة بدون استخدام': 'Maintenance when not used',
  'الصيانة عند الاستخدام': 'Maintenance when used',
  'الطرح': 'Offering',
  'العمالة': 'Labor',
  'العملاء': 'Clients',
  'العمليات في الشهر': 'Transactions per month',
  'العميل': 'Client',
  'الفستان والبدلة': 'Dress and suit',
  'القيم المسجلة': 'Recorded values',
  'القيم المسجلة متباعدة وليست يومية': 'The recorded values are far apart, not daily',
  'القيمة الآن': 'Value now',
  'الكل أو لا شيء': 'All or nothing',
  'المؤرشفة': 'Archived',
  'المؤشرات': 'Indices',
  'الماركة': 'Make',
  'المباع': 'Sold',
  'المبلغ المخطط': 'Planned amount',
  'المتبقي للتحصيل': 'Remaining to collect',
  'المتصدرون': 'Leaders',
  'المحادثات': 'Conversations',
  'المحافظة': 'Governorate',
  'المحذوفات': 'Deletions',
  'المخاطر': 'Risks',
  'المدينة': 'City',
  'المراحل': 'Stages',
  'المرحلة (اختياري)': 'Stage (optional)',
  'المساحة': 'Area',
  'المساعد الذكي': 'AI assistant',
  'عم فلوس محتاج موافقتك علشان يستخدم أرقامك': 'Uncle Money needs your consent to use your figures',
  'المسترد': 'Refunded',
  'المستفيدون والتوريث': 'Beneficiaries and inheritance',
  'المستندات والعقد': 'Documents and contract',
  'المشاريع': 'Projects',
  'المشروع': 'Project',
  'المشروع والوحدة': 'Project and unit',
  'المصروفات هناك': 'Spending there',
  'المطلوب دفعه': 'Amount to pay',
  'المطلوب شهرياً': 'Needed each month',
  'المطور العقاري': 'Developer',
  'المعدات': 'Equipment',
  'المفروشات': 'Linens and soft furnishings',
  'الملاحظات والأوصاف وتفاصيل معاملاتك الفردية': 'Notes, descriptions and the details of your individual transactions',
  'الملف كبير — 2 ميجابايت على الأكثر': 'The file is too big — 2 MB at most',
  'المناسبة': 'Event',
  'المنتجع أو القرية السياحية': 'Resort or holiday village',
  'المنتجع والوحدة': 'Resort and unit',
  'المنطقة': 'District',
  'المهر': 'Dowry',
  'المواد': 'Materials',
  'الموديل': 'Model',
  'الموعد المستهدف': 'Target date',
  'الموعد النهائي': 'Deadline',
  'الموقع': 'Site',
  'الموقع أو العنوان': 'Location or address',
  'الميزانيات النشطة': 'Active budgets',
  'الميزانية والمعاملات المتكررة، والمتبقي من كل دين وسلفة وموعده (بلا أسماء)': 'Your budget, recurring transactions, and what remains on each debt and loan with its due date (no names)',
  'النقل': 'Moving',
  'الوحدة': 'Unit',
  'الوزن في المحفظة': 'Portfolio weight',
  'انتهت صلاحيتها': 'Expired',
  'بالتقسيط': 'In installments',
  'بانتظار تأكيد البريد': 'Awaiting email confirmation',
  'بانتظار تأكيدك': 'Awaiting your confirmation',
  'بدء مشروع': 'Starting a business',
  'بداية الاكتتاب': 'Subscription opens',
  'بداية الملكية': 'Ownership start',
  'بدون تشطيب': 'Core and shell',
  'بريدك الإلكتروني ورقم موبايلك وكلمة المرور': 'Your email, mobile number and password',
  'بند': 'Item',
  'بنزين': 'Fuel',
  'بيانات الحساب': 'Account details',
  'بيانات السوق': 'Market data',
  'بيانات غير كافية': 'Insufficient data',
  'بياناتك المالية خاصة بهذا الحساب وحده': 'Your financial data belongs to this account alone',
  'تأثيث المنزل': 'Furnishing a home',
  'تأجيل الموعد': 'Postpone the date',
  'تأكيد البريد الإلكتروني': 'Confirm your email',
  'تأكيد كلمة المرور الجديدة': 'Confirm the new password',
  'تاريخ إنشاء الحساب': 'Account created on',
  'تاريخ البدء': 'Start date',
  'تاريخ التعاقد': 'Contract date',
  'تجديد المنزل': 'Renovating a home',
  'تحت الإنشاء': 'Under construction',
  'تحديث جديد': 'New update',
  'تحسين': 'Improvement',
  'تحصيل': 'Collection',
  'تحويل بنكي': 'Bank transfer',
  'تحويل جديد': 'New transfer',
  'تركّز القطاع': 'Sector concentration',
  'تسجيل التحصيل بدون التأثير على المحفظة': 'Record the collection without affecting the wallet',
  'تسجيل التحصيل وإضافته إلى محفظة': 'Record the collection and add it to a wallet',
  'تسجيل الخروج من {0}': 'Sign out of {0}',
  'تسجيل الخروج من الأجهزة الأخرى': 'Signed out of the other devices',
  'تسجيل الخروج من كل الأجهزة الأخرى': 'Sign out of all other devices',
  'تسجيل تحصيل': 'Record a collection',
  'تسجيل دخل': 'Record income',
  'تسجيل دخول': 'Sign in',
  'تسجيل دين عليك': 'Record a debt you owe',
  'تسجيل سلفة لشخص': 'Record a loan to someone',
  'تسجيل مصروف': 'Record an expense',
  'تسجيل ناجح': 'Successful sign-up',
  'تشطيب كامل': 'Fully finished',
  'تطبيق': 'Apply',
  'تعديل البند': 'Edit item',
  'تعديل الدفعة': 'Edit the payment',
  'تعديل الطرح': 'Edit the offering',
  'تعديل العميل': 'Edit the client',
  'تعديل المرحلة': 'Edit the stage',
  'تعديل المشروع': 'Edit the project',
  'تعديل المناسبة': 'Edit event',
  'تعديل الوسم': 'Edit tag',
  'تعديل دفعة مستحقة': 'Edit a due payment',
  'تعديل مرحلة': 'Edit a stage',
  'تعديلات مطلوبة': 'Changes requested',
  'تغيير الحالة': 'Change status',
  'تغيير الصورة': 'Change photo',
  'تغيير كلمة المرور': 'Change password',
  'تفاصيل الاقتناء': 'Acquisition details',
  'تفعيل التحقق بخطوتين': 'Turn on two-step verification',
  'تكلفة المباع': 'Cost of sold',
  'تم إلغاء ربط الجهاز': 'The device was unlinked',
  'تم إيقاف التحقق بخطوتين': 'Two-step verification turned off',
  'تم إيقاف مشاركة بياناتك مع عم فلوس': 'Sharing your data with Uncle Money was stopped',
  'تم التراجع': 'Reversed',
  'تم التراجع عن الاستيراد': 'The import was undone',
  'تم التنفيذ': 'Done',
  'تم النسخ': 'Copied',
  'تم تحديث الاسم': 'The name was updated',
  'تم تحديث رقم الموبايل': 'The mobile number was updated',
  'تم تسجيل الخروج من الجهاز': 'Signed out of the device',
  'تم تعديل {0}': '{0} edited',
  'تم تغيير كلمة المرور بنجاح، وتم تسجيل الخروج من الأجهزة الأخرى. ستظل مسجلاً على هذا الجهاز.': 'Your password was changed, and you were signed out of other devices. You\'ll stay signed in on this device.',
  'تم تفعيل التحقق بخطوتين': 'Two-step verification turned on',
  'تم حذف {0}': '{0} was deleted',
  'تم حذف الصورة الشخصية': 'Profile photo removed',
  'تم حفظ الصورة الشخصية': 'Profile photo saved',
  'تم حفظ العميل': 'The client was saved',
  'تم حفظ المشروع': 'The project was saved',
  'تم رفع المستند': 'Document uploaded',
  'تمت إضافة {0}': '{0} added',
  'تمت إضافة العميل': 'The client was added',
  'تمت إضافة المشروع': 'The project was added',
  'تمت إضافة المناسبة': 'Event added',
  'تنبيه': 'Alert',
  'تنبيهات': 'Cautions',
  'جاهز للاستلام': 'Ready for delivery',
  'جديد': 'New',
  'جزئي': 'Partial',
  'جمعيات': 'Associations',
  'جهاز غير معروف': 'Unknown device',
  'حالة العقار': 'Property status',
  'حجم الملف أكبر من الحد المسموح (4 ميجابايت)': 'The file is larger than allowed (4 MB)',
  'حد التنبيه للسهم': 'Stock warning limit',
  'حد القطاع': 'Sector limit',
  'حداثة السعر': 'Price freshness',
  'حذف البند': 'Remove item',
  'حذف التجربة': 'Delete the experiment',
  'حذف الطرح': 'Delete the offering',
  'حذف المستند': 'Delete the document',
  'حذف الوسم': 'Delete the tag',
  'حذف سنة': 'Delete a year',
  'حرج': 'Critical',
  'حسابك حساب مدير: صفحات الإدارة تحتاج تفعيل التحقق بخطوتين.': 'Yours is an administrator account: the admin pages need two-step verification.',
  'حسب السهم': 'By stock',
  'حسب الشهر': 'By month',
  'حصة الأسهم المفحوصة': 'Share of stocks checked',
  'حصة بدون سعر موثوق': 'Share without a reliable price',
  'حصة ذات إشارات هابطة': 'Share with bearish signals',
  'حفظتها': 'I saved them',
  'حقوق الاكتتاب': 'Subscription rights',
  'خروج': 'Sign out',
  'خطأ': 'Error',
  'خطة': 'Plan',
  'خطة بديلة': 'Alternative plan',
  'خطة تقسيط': 'Installment plan',
  'دفعات قادمة': 'Upcoming payments',
  'دفعات متأخرة': 'Overdue payments',
  'دفعة': 'Payment',
  'دفعة فعلية': 'Actual payment',
  'دفعة مستحقة جديدة': 'New payment due',
  'دليل الاستخدام': 'User guide',
  'ديسمبر': 'December',
  'ذكاء الاستثمار': 'Investment Intelligence',
  'ذهب أو فضة': 'Gold or silver',
  'رأس المال': 'Capital',
  'ربح محقق': 'Realized gain',
  'رفع صورة': 'Upload a photo',
  'رفع مستند': 'Upload a document',
  'رقم العمارة': 'Building no.',
  'رقم العملية أو اسم المحوِّل (اختياري)': 'Transaction number or sender name (optional)',
  'رقم الموبايل الجديد': 'New mobile number',
  'رقم الوحدة': 'Unit no.',
  'رمز التحقق أو رمز استرداد': 'Verification code or recovery code',
  'رمز من تطبيق المصادقة على هاتفك مع كلمة المرور عند كل تسجيل دخول': 'A code from the authenticator app on your phone, with your password, at every sign-in',
  'رموز استرداد جديدة': 'New recovery codes',
  'سؤالك وآخر رسائل المحادثة (ومنها أوامر العمليات التي تكتبها)': 'Your question and the latest messages of the conversation (including the transaction commands you write)',
  'سبب الرفض: {0}': 'Reason for rejection: {0}',
  'سبتمبر': 'September',
  'سجل الاستيراد': 'Import history',
  'سجل المشروع': 'Project history',
  'سجل النشاط': 'Activity log',
  'سحب من مدخر المناسبة': 'Withdrawal from the event\'s savings',
  'سداد بطاقة ائتمان': 'Credit card payment',
  'سعر الطرح': 'Offering price',
  'سنة {0}': 'Year {0}',
  'سنة الصنع': 'Year',
  'سهل': 'Easy',
  'سيتم تسجيل الخروج من كل الأجهزة الأخرى': 'All other devices will be signed out',
  'شائع': 'Common',
  'شراء ببطاقة ائتمان': 'Credit card purchase',
  'شراء سيارة': 'Buying a car',
  'شراء شقة أو منزل': 'Buying a home',
  'شراء نقدي': 'Cash purchase',
  'شهر الاستحقاق': 'Due month',
  'شهر العسل': 'Honeymoon',
  'صاعدة': 'Upward',
  'صحة': 'Health',
  'صعب': 'Hard',
  'صف {0}': 'Row {0}',
  'صلة القرابة': 'Relation',
  'صندوق الطوارئ': 'Emergency fund',
  'ضرائب التداول': 'Trading taxes',
  'طرح جديد': 'New offering',
  'طريقة أخرى': 'Another way',
  'عاجلة': 'Urgent',
  'عدد الأفراد المسموح بهم': 'People allowed',
  'عدد الحمامات': 'Bathrooms',
  'عدد الغرف': 'Rooms',
  'عدد الكيلومترات': 'Mileage (km)',
  'عدد شهور التقسيط': 'Installment months',
  'عدد عمليات البيع': 'Number of sales',
  'عرض المزيد': 'Show more',
  'عرض سعر': 'Show a price',
  'على الماكيت': 'Off-plan',
  'عمود {0}': 'Column {0}',
  'عمولات التداول': 'Trading commissions',
  'عميل جديد': 'New client',
  'غير مؤكَّد': 'Not confirmed',
  'غير مفعّل': 'Not enabled',
  'فبراير': 'February',
  'فتح في تطبيق المصادقة': 'Open in the authenticator app',
  'فترات الاستخدام': 'Usage periods',
  'فدان': 'Feddan',
  'فرصة': 'Opportunity',
  'فشل': 'Failed',
  'فودافون كاش': 'Vodafone Cash',
  'فوري': 'Fawry',
  'فين بصرف أكتر من اللازم؟': 'Where am I overspending?',
  'قارن مصروفاتي بالشهر اللي فات': 'Compare my expenses with last month',
  'قاعة الفرح': 'Wedding venue',
  'قهوة': 'Coffee',
  'قيد المراجعة': 'Under review',
  'قيراط': 'Qirat',
  'قيم مسجلة غير كافية': 'Not enough recorded values',
  'قيمة التعاقد': 'Contract value',
  'قيمة التعاقدات': 'Contracts\' value',
  'قيمة المحافظ': 'Portfolios\' value',
  'قيمة غير صالحة': 'Invalid value',
  'قيمة يدوية (اختياري)': 'Amount by hand (optional)',
  'كل الأخبار': 'All news',
  'كل الأنواع': 'All types',
  'كل جهاز دخلت منه إلى حسابك ولم تسجّل خروجه': 'Every device you signed in to your account from and didn\'t sign out of',
  'كل سنة: هتستخدم الوحدة ولا لا — وقيمة صيانتها بحسب اختيارك. كل سنة تحتفظ بقيمتها.': 'Each year: will you use the unit or not — its maintenance follows your choice. Each year keeps its own amount.',
  'كلمة المرور الجديدة': 'New password',
  'كلمة المرور الحالية': 'Current password',
  'كوبون الخصم (اختياري)': 'Discount coupon (optional)',
  'لا توجد أجهزة أخرى': 'No other devices',
  'لا توجد أحداث': 'No events',
  'لا توجد أسهم مسعّرة': 'No priced stocks',
  'لا توجد أسهم مملوكة': 'No stocks owned',
  'لا توجد بيانات': 'No data',
  'لا توجد تحديثات منشورة بعد': 'No published updates yet',
  'لا توجد سنوات مسجلة': 'No years recorded',
  'لا توجد محافظ بعد': 'No portfolios yet',
  'لا توجد مستندات': 'No documents',
  'لا يوجد': 'None',
  'لا يوجد حجم تداول موثوق (يحتاج مزود أسعار)': 'No reliable trading volume (needs a price provider)',
  'لا يوجد متصدرون بعد': 'No one on the leaderboard yet',
  'لا يوجد نشاط مطابق': 'No matching activity',
  'لخّص وضعي المالي هذا الشهر': 'Summarize my financial situation this month',
  'للإجابة على أسئلتك، يُرسَل ملخص لأرقامك إلى مزود الذكاء الاصطناعي ({0}) مع كل سؤال:': 'To answer your questions, a summary of your figures is sent to the AI provider ({0}) with each question:',
  'لم تبدأ': 'Not started',
  'لم تُصنَّف كل الأسهم في قطاعات': 'Not every stock has a sector',
  'لم يُضف بعد': 'Not added yet',
  'مؤجَّر': 'Rented',
  'مؤشر القوة النسبية': 'RSI',
  'مؤكَّد': 'Confirmed',
  'ما لا يُرسَل أبداً': 'What\'s never sent',
  'ما يُرسَل': 'What\'s sent',
  'مارس': 'March',
  'مايو': 'May',
  'متأخر {0}': 'Overdue {0}',
  'متر مربع': 'Square meters',
  'متوقف مؤقتاً': 'Temporarily paused',
  'محادثة جديدة': 'New conversation',
  'محايدة': 'Neutral',
  'محسوبة بدقة من بياناتك على الخادم — بدون ذكاء اصطناعي': 'Calculated precisely from your data on the server — without AI',
  'محفظة استثمارية': 'Investment portfolio',
  'مدة الاستخدام سنوياً': 'Usage per year',
  'مدفوعات قادمة': 'Upcoming payments',
  'مراجعة': 'Review',
  'مراجعة الشهر': 'Monthly review',
  'مرتب': 'Salary',
  'مرحلة': 'Stage',
  'مرحلة جديدة': 'New stage',
  'مرفوض': 'Rejected',
  'مستحقة قريباً': 'Due soon',
  'مستورد من قبل': 'Imported before',
  'مشاريع نشطة': 'Active projects',
  'مشروع جديد': 'New project',
  'مصادر الأسعار': 'Price sources',
  'مصدر الأسعار': 'Price source',
  'مطابقة الأعمدة': 'Column mapping',
  'معاينة': 'Preview',
  'مفتاح الإعداد:': 'Setup key:',
  'مفروش': 'Furnished',
  'مفعّل': 'On',
  'مفعّل منذ {0}. رموز الاسترداد المتبقية: {1}.': 'On since {0}. Recovery codes left: {1}.',
  'مقدم السيارة': 'Car down payment',
  'مقدم وتقسيط': 'Down payment and installments',
  'مكتمل': 'Completed',
  'مكرر': 'Duplicate',
  'ملحمي': 'Epic',
  'ملغى: {0}': 'Cancelled: {0}',
  'ملغي': 'Cancelled',
  'من (شهر-يوم)': 'From (month-day)',
  'من جمعية': 'From an association',
  'مناسبة أخرى': 'Another event',
  'مناسبة جديدة': 'New event',
  'منذ {0} يوم': '{0} days ago',
  'ميزانية': 'Budget',
  'ميزة جديدة': 'New feature',
  'نادر': 'Rare',
  'نسخ': 'Copy',
  'نسخ الرابط': 'Copy link',
  'نصف تشطيب': 'Semi-finished',
  'نظرة عامة': 'Overview',
  'نقداً': 'Cash',
  'نهاية الاكتتاب': 'Subscription ends',
  'نهاية الملكية (اختياري)': 'Ownership end (optional)',
  'نوع الطرح': 'Offering type',
  'نوع المناسبة': 'Type of event',
  'نوع النشاط': 'Business type',
  'نوفمبر': 'November',
  'هابطة': 'Downward',
  'هذا الجهاز': 'This device',
  'هل أنا ماشي على الميزانية؟': 'Am I on track with my budget?',
  'وحدة المساحة': 'Area unit',
  'وزن أكبر سهم': 'Largest stock\'s weight',
  'وزن أكبر قطاع': 'Largest sector\'s weight',
  'وقف الخسارة': 'Stop-loss',
  'يظهر في التطبيق، وفي لوحة المتصدرين إن اخترت إظهار اسمك.': 'Shown in the app, and on the leaderboard if you choose to show your name.',
  'يناير': 'January',
  'ينتهي {0}': 'Ends {0}',
  'يوليو': 'July',
  'يوم الاستحقاق (اختياري)': 'Due day (optional)',
  'يونيو': 'June',
  '(الدخل − المصروفات) ÷ الدخل: صفر أو أقل = 0، و20% أو أكثر = 100.': '(Income − expenses) ÷ income: zero or less = 0, 20% or more = 100.', // not in en.ts
  '30 يوماً': '30 days',
  '7 أيام': '7 days',
  '7 و30 و90 يوماً': '7, 30 and 90 days', // not in en.ts
  '90 يوماً': '90 days',
  '{0} · تكرر {1} مرات منذ {2} · {3}{4}': '{0} · repeated {1} times since {2} · {3}{4}', // not in en.ts
  '{0} × {1} · متوسط التكلفة {2} · {3}': '{0} × {1} · average cost {2} · {3}', // not in en.ts
  '{0} أصل': '{0} assets', // not in en.ts
  '{0} أضعاف المعتاد في «{1}» ({2}) — مقارنة بـ {3} مصروفاً سابقاً؛ الحد {4}.': '{0} times the usual in “{1}” ({2}) — compared with {3} earlier expenses; limit {4}.', // not in en.ts
  '{0} توزيع': '{0} dividends',
  '{0} جم': '{0} g',
  '{0} جم عيار {1}': '{0} g of {1}K', // not in en.ts
  '{0} دفعة': '{0} payments',
  '{0} سنة': '{0} years',
  '{0} سهم · متوسط {1}': '{0} shares · average {1}', // not in en.ts
  '{0} سهم مفتوح': '{0} open holdings', // not in en.ts
  '{0} شهر': '{0} months',
  '{0} عائد': '{0} returns',
  '{0} في «{1}» يساوي {2} أضعاف المعتاد ({3}).': '{0} in “{1}” is {2} times the usual ({3}).', // not in en.ts
  '{0} قطعة بتكلفتها (بدون سعر)': '{0} pieces at cost (no price)', // not in en.ts
  '{0} مدفوعات متأخرة محسوبة اليوم ({1}).': '{0} overdue payments counted today ({1}).', // not in en.ts
  '{0} موعد بدون مبلغ معروف غير محسوب.': '{0} dates with no known amount are not counted.', // not in en.ts
  '{0} موعد بعملة غير {1} غير محسوب.': '{0} dates in a currency other than {1} are not counted.', // not in en.ts
  '{0} يوم': '{0} days',
  '{0} يومياً': '{0} a day', // not in en.ts
  '{0}% ملكية · آخر تقييم {1}': '{0}% ownership · last valued {1}', // not in en.ts
  '«{0}» أعلى من معتادك': '“{0}” is above your usual', // not in en.ts
  '«{0}» لم يُستخدم منه {1}، ويغطي زيادة «{2}» ({3}) دون رفع إجمالي ميزانيتك.': '“{0}” has {1} unused, which covers the “{2}” overrun ({3}) without raising your total budget.', // not in en.ts
  '«{0}» هذا الشهر {1}، أعلى بنسبة {2}% من المعتاد لنفس الأيام ({3}).': '“{0}” this month is {1}, {2}% above the usual for the same days ({3}).', // not in en.ts
  '«{0}»: {1} من ميزانية {2} ({3}%).': '“{0}”: {1} of a {2} budget ({3}%).', // not in en.ts
  '«{0}»: {1} — أقل من الحد الذي حددته ({2}).': '“{0}”: {1} — below the limit you set ({2}).', // not in en.ts
  '، ': ', ',
  'آخر بيع {0}': 'Last sale {0}', // not in en.ts
  'آخر سعر {0}': 'Last price {0}', // not in en.ts
  'آخر سعر {0} في {1}{2}': 'Last price {0} on {1}{2}', // not in en.ts
  'أبرز ما تغير': 'Highlights', // not in en.ts
  'أدخل نسبة صحيحة': 'Enter a valid percentage',
  'أدوات': 'Tools', // not in en.ts
  'أرباح محققة من البيع': 'Realized gains from sales',
  'أرباح/خسائر غير محققة': 'Unrealized gain/loss', // not in en.ts
  'أرباح/خسائر محققة': 'Realized gain/loss', // not in en.ts
  'أرض': 'Land',
  'أرقامك ضمن الحدود: ميزانياتك وسيولتك ومعدل ادخارك.': 'Your figures are within limits: budgets, liquidity and savings rate.', // not in en.ts
  'أسعار أسهم قديمة: {0}': 'Stale stock prices: {0}', // not in en.ts
  'أسعار اليوم': 'Today\'s prices', // not in en.ts
  'أسهم بدون سعر محسوبة بتكلفتها: {0}': 'Unpriced stocks counted at cost: {0}', // not in en.ts
  'أسهم بدون سعر محسوبة بتكلفتها: {0} · أسعار قديمة: {1}': 'Unpriced stocks counted at cost: {0} · stale prices: {1}', // not in en.ts
  'أسهم تتابعها في هذه المحفظة': 'Stocks you watch in this portfolio', // not in en.ts
  'أسهم تتابعها ومراكز أغلقتها': 'Stocks you watch and closed positions', // not in en.ts
  'أصل جديد': 'New asset', // not in en.ts
  'أصول أخرى': 'Other assets',
  'أصول مستبعدة من صافي الثروة: {0}': 'Assets left out of net worth: {0}',
  'أصول مملوكة ضمن صافي الثروة: {0}': 'Owned assets in net worth: {0}',
  'أصولك': 'Your assets', // not in en.ts
  'أضف الأقساط أو الصيانة السنوية فتظهر مواعيدها ومتبقيها، وتُحسب الأقساط المتبقية التزاماً.': 'Add the installments or yearly maintenance to see their dates and what is left; installments left count as a liability.', // not in en.ts
  'أضف السهم إلى المحفظة أولاً («سهم»).': 'Add the stock to the portfolio first (“Stock”).', // not in en.ts
  'أضف سهماً إلى محفظة دون شرائه («سهم» في صفحة المحفظة) ليظهر هنا مع سعره وتغيره.': 'Add a stock to a portfolio without buying it (“Stock” on the portfolio page) to see it here with its price and moves.', // not in en.ts
  'أقل رصيد في الفترة': 'Lowest balance in the period', // not in en.ts
  'أقل من النصاب': 'Below the nisab', // not in en.ts
  'أكبر تصنيف إنفاق ({0}% من مصروفاتك) بدون ميزانية. متوسطه {1} — بداية مناسبة.': 'Your largest spending category ({0}% of your expenses) has no budget. Its average is {1} — a good start.', // not in en.ts
  'أكبر مصروف: {0} في «{1}» يوم {2}': 'Largest expense: {0} in “{1}” on {2}', // not in en.ts
  'أكثر ما تغير': 'What changed most', // not in en.ts
  'ألغِه لأصل مسجل في مكان آخر حتى لا يُحسب مرتين.': 'Untick it for an asset recorded elsewhere so it isn\'t counted twice.', // not in en.ts
  'أنشئ محفظة (مثلاً حسابك لدى شركة السمسرة) وسجّل عمليات الشراء والبيع والتوزيعات؛ يُحسب متوسط التكلفة والأرباح المحققة وغير المحققة تلقائياً.': 'Create a portfolio (e.g. your brokerage account) and record buys, sells and dividends; the average cost and realized and unrealized results are worked out automatically.', // not in en.ts
  'إجراءات': 'Actions',
  'إجمالي آخر 12 شهراً': 'Total for the last 12 months',
  'إجمالي الإنفاق': 'Total spending', // not in en.ts
  'إجمالي الالتزامات ÷ إجمالي الأصول: 80% أو أكثر = 0، و20% أو أقل = 100.': 'Total liabilities ÷ total assets: 80% or more = 0, 20% or less = 100.', // not in en.ts
  'إجمالي البيع': 'Total sale',
  'إجمالي السنة الحالية': 'This year\'s total',
  'إجمالي العائد': 'Total return',
  'إجمالي العوائد حتى الاستحقاق': 'Total returns until maturity', // not in en.ts
  'إجمالي منذ تاريخ البدء': 'Total since the start date',
  'إخفاء': 'Hide',
  'إضافة أقساط أو صيانة': 'Add installments or maintenance', // not in en.ts
  'إضافة سهم': 'Add a stock',
  'إلغاء الاسترداد': 'Undo redemption', // not in en.ts
  'إلغاء الاستلام': 'Cancel the receipt',
  'إلغاء البيع': 'Undo the sale', // not in en.ts
  'إلغاء التأكيد': 'Undo confirmation', // not in en.ts
  'إلغاء الدفعة': 'Cancel the payment',
  'إلغاء العملية': 'Reverse transaction', // not in en.ts
  'إلى محفظة (اختياري)': 'To wallet (optional)',
  'إنشاء': 'Create',
  'إنفاق متوقع غير مجدول': 'Expected unscheduled spending', // not in en.ts
  'إنفاقك أعلى بـ {0}{1} عن الفترة السابقة': 'You spent {0}{1} more than the previous period', // not in en.ts
  'إنفاقك أقل بـ {0}{1} عن الفترة السابقة': 'You spent {0}{1} less than the previous period', // not in en.ts
  'إيداع': 'Deposit',
  'إيداع في المحفظة': 'Deposit into the portfolio', // not in en.ts
  'إيداعات {0} − سحوبات {1}': 'Deposits {0} − withdrawals {1}', // not in en.ts
  'ابنِ احتياطي طوارئ': 'Build an emergency fund', // not in en.ts
  'اتجاه الإنفاق الشهري': 'Monthly spending trend', // not in en.ts
  'احسبه ضمن صافي الثروة': 'Count it in net worth',
  'اختر السهم': 'Choose the stock',
  'اختر المحفظة التي يقاس بها الهدف': 'Choose the wallet the goal is measured by',
  'ارفع معدل الادخار': 'Raise your savings rate', // not in en.ts
  'استرداد': 'Refund',
  'استرداد الأصل': 'Redeem the principal', // not in en.ts
  'استرداد قبل الاستحقاق: قد يخصم البنك جزءاً من العائد حسب شروطه.': 'Redeeming before maturity: the bank may deduct part of the return under its terms.', // not in en.ts
  'استعادة': 'Restore',
  'استُلم {0}{1}': 'Received {0}{1}', // not in en.ts
  'اسم الشركة': 'Company name',
  'اسم الهدف': 'Goal name',
  'اسم للحساب (مثال: زكاة 1448)': 'A name for this calculation (e.g. Zakat 1448)', // not in en.ts
  'افتح': 'Open', // not in en.ts
  'اقتراح': 'Suggestion', // not in en.ts
  'اقتراحات التكرار': 'Recurring suggestions', // not in en.ts
  'اقتراحات من أرقامك مع أثرها': 'Suggestions from your figures, with their effect', // not in en.ts
  'اكتمل الحول': 'Hawl completed', // not in en.ts
  'الأثر: {0} شهرياً — {1} في السنة': 'Effect: {0} a month — {1} a year', // not in en.ts
  'الأرباح': 'Gains',
  'الأرباح والخسائر المحققة': 'Realized gains and losses',
  'الأسعار هنا هي التي تسجلها بنفسك؛ لا يوجد مصدر أسعار آلي مفعّل على الخادم. السهم بدون سعر يُحسب بتكلفته.': 'Prices here are the ones you record; no automatic price source is active on the server. A stock without a price counts at cost.', // not in en.ts
  'الأسهم المحتفظ بها': 'Holdings', // not in en.ts
  'الأصل': 'Principal',
  'الأصل المحتفظ به': 'Principal held', // not in en.ts
  'الأصول والالتزامات وتطورها': 'Assets, liabilities and how they changed', // not in en.ts
  'الأصول والممتلكات حسب الفئة': 'Assets & properties by category', // not in en.ts
  'الأقدم أولاً': 'Earliest first', // not in en.ts
  'الأموال الخاضعة للزكاة': 'Wealth subject to zakat', // not in en.ts
  'الأهداف الاستثمارية': 'Investment goals', // not in en.ts
  'الإنفاق غير المجدول موزع على المحافظ بنسبة ما صُرف منها سابقاً.': 'Unscheduled spending is spread over the wallets by their share of past spending.', // not in en.ts
  'الإنفاق غير المجدول: {0} يومياً (متوسط آخر {1} يوماً، بدون ما سجّلته الجداول).': 'Unscheduled spending: {0} a day (average of the last {1} days, excluding what schedules recorded).', // not in en.ts
  'الإيجار المحصل (آخر 12 شهراً)': 'Rent collected (last 12 months)', // not in en.ts
  'الإيداع من محفظة تحويل لاستثماراتك وليس مصروفاً: ينقص رصيد المحفظة ويزيد نقدية محفظة الاستثمار بنفس المبلغ.': 'A deposit from a wallet is a transfer to your investments, not an expense: the wallet goes down and the portfolio\'s cash goes up by the same amount.', // not in en.ts
  'الاتجاه: إنفاقك مستقر': 'Trend: your spending is steady', // not in en.ts
  'الاتجاه: إنفاقك يزيد شهراً بعد شهر': 'Trend: your spending rises month after month', // not in en.ts
  'الاتجاه: إنفاقك يقل شهراً بعد شهر': 'Trend: your spending falls month after month', // not in en.ts
  'الاستقرار المالي': 'Financial stability', // not in en.ts
  'الافتراضات': 'Assumptions',
  'البطاقات الائتمانية ليست سيولة: مستحقاتها محسوبة مدفوعات في مواعيدها.': 'Credit cards aren\'t liquidity: what they owe is counted as payments on their dates.', // not in en.ts
  'التاريخ المستهدف': 'Target date', // not in en.ts
  'التاريخ المستهدف (اختياري)': 'Target date (optional)', // not in en.ts
  'التحليلات': 'Analyses', // not in en.ts
  'التزاماتك مرتفعة': 'Your obligations are high', // not in en.ts
  'التغير من الأسعار المسجلة فقط (اليوم: عن آخر سعر سابق؛ الشهر: عن سعر قبل 30 يوماً أو أكثر). لا يُقدَّر أي سعر.': 'Changes from recorded prices only (day: from the previous price; month: from a price 30+ days earlier). No price is estimated.', // not in en.ts
  'التقدم يُقاس من بياناتك المسجلة فقط (الأسعار التي سجلتها، المبيعات والتوزيعات الفعلية) — ليس توقعاً ولا وعداً بعائد.': 'Progress is measured from your recorded data only (your prices, actual sales and dividends) — not a forecast or a promise of any return.', // not in en.ts
  'التقييم لا يُعد دخلاً ولا مصروفاً: يغير قيمة الأصل في صافي الثروة فقط، ويُحفظ في سجل التقييمات.': 'A valuation is neither income nor an expense: it only changes the asset\'s value in net worth and is kept in the valuation history.', // not in en.ts
  'التقييمات': 'Valuations', // not in en.ts
  'التكلفة': 'Cost',
  'التكلفة {0}': 'Cost {0}', // not in en.ts
  'التكلفة المتبقية': 'Remaining cost', // not in en.ts
  'التنبيهات': 'Alerts',
  'التنبيهات الذكية': 'Smart alerts', // not in en.ts
  'التوزيعات': 'Dividends',
  'التوزيعات المستلمة': 'Dividends received',
  'التوزيعات تدخل نقدية المحفظة وتُحسب في عائدها مرة واحدة، ولا تُضاف دخلاً في محافظك حتى تسحبها.': 'Dividends go into the portfolio\'s cash and count in its return once; they aren\'t income in your wallets until you withdraw them.', // not in en.ts
  'التوصيات': 'Recommendations', // not in en.ts
  'التوصيات مبنية على أرقامك الفعلية (الميزانية والإنفاق والسيولة والتوقع) وتخص الميزانية والإنفاق والسيولة فقط. ليست نصيحة استثمارية ولا وعداً بأي عائد.': 'Recommendations are based on your actual figures (budget, spending, liquidity and the forecast) and cover budgeting, spending and liquidity only. Not investment advice and no promise of any return.', // not in en.ts
  'الثروة والاستثمار': 'Wealth & investments', // not in en.ts
  'الجزء من الدفعة الخاص بالثمن ينقص الالتزام ولا يُعد مصروفاً، والصيانة والرسوم تُسجل مصروفاً في «صيانة ورسوم الأصول» عند الدفع من محفظة.': 'The part of a payment toward the price reduces the liability and isn\'t an expense; maintenance and fees are recorded as an expense in “Asset maintenance & fees” when paid from a wallet.', // not in en.ts
  'الحالة': 'Status',
  'الحالي': 'Current',
  'الحساب على الوعاء كله: {0}': 'On the whole base: {0}', // not in en.ts
  'الحسابات المحفوظة': 'Saved calculations', // not in en.ts
  'الحول': 'Lunar year (hawl)',
  'الخسائر': 'Losses', // not in en.ts
  'الخصومات والرسوم': 'Deductions and fees',
  'الدخل ÷ المصروفات لآخر 3 شهور مكتملة: 0.90 أو أقل = 0، و1.25 أو أكثر = 100.': 'Income ÷ expenses over the last 3 complete months: 0.90 or less = 0, 1.25 or more = 100.', // not in en.ts
  'الدخل غير المجدول (غير المرتب والمعاملات المتكررة والعوائد) غير محسوب.': 'Unscheduled income (other than salary, recurring transactions and returns) isn\'t counted.', // not in en.ts
  'الدفعة': 'Payment',
  'الدمغة': 'Fineness', // not in en.ts
  'الذكاء المالي': 'Financial intelligence', // not in en.ts
  'الذهب المحسوب للادخار أو الاستثمار وليس للزينة': 'Gold held for saving or investment, not jewelry',
  'الذهب والفضة أصول: الشراء ليس مصروفاً والبيع ليس دخلاً. القيمة الحالية من سعر البيع المسجل للعيار نفسه (أو قائمة الأوزان)، وبدون سعر تُحسب القطعة بتكلفتها — لا يُقدَّر أي سعر.': 'Gold and silver are assets: buying isn\'t an expense and selling isn\'t income. The current value comes from the recorded sell price of the same purity (or the weight list); without a price a piece counts at cost — no price is estimated.', // not in en.ts
  'الذهب والفضة للادخار': 'Gold & silver held as savings', // not in en.ts
  'الذهب والفضة والأسهم المقيدة في البورصة والمحافظ لها صفحاتها وقيمها في صافي الثروة؛ لا تسجلها هنا حتى لا تُحتسب مرتين.': 'Gold, silver, listed shares and wallets have their own pages and values in net worth; don\'t enter them here, so they aren\'t counted twice.', // not in en.ts
  'الربح المحقق = صافي البيع − تكلفة الوزن المباع من القطعة. البيع ليس دخلاً: يعود المال من الذهب إلى المحفظة.': 'Realized gain = net proceeds − the cost of the weight sold from the piece. A sale isn\'t income: the money moves from gold back to the wallet.', // not in en.ts
  'الرصيد المتوقع يوم {0}': 'Expected balance on {0}', // not in en.ts
  'الرصيد والإنفاق والمواعيد': 'Balance, spending and due dates', // not in en.ts
  'الرصيد يوماً بيوم': 'Balance day by day', // not in en.ts
  'الرمز (اختياري)': 'Symbol (optional)',
  'الرمز من حروف إنجليزية وأرقام فقط (حتى 20)': 'The symbol is English letters and digits only (up to 20)',
  'الزكاة': 'Zakat',
  'الزكاة التقديرية المستحقة': 'Estimated zakat due', // not in en.ts
  'الزكاة بنسبة 2.5%': 'Zakat at 2.5%', // not in en.ts
  'السبائك حسب الوزن': 'Bars by weight', // not in en.ts
  'السجل أقصر من المطلوب': 'The history is shorter than needed', // not in en.ts
  'السجل قصير ({0} يوماً): الإنفاق المتوقع أقل دقة.': 'Short history ({0} days): expected spending is less accurate.', // not in en.ts
  'السحابات': 'Clouds',
  'السعر': 'Price',
  'السعر رقم موجب بحد أقصى 4 منازل عشرية': 'The price is a positive number with up to 4 decimal places',
  'السعر عبر الزمن': 'Price over time', // not in en.ts
  'السهم': 'Stock',
  'السيارات والمركبات': 'Cars and vehicles',
  'السيولة': 'Liquidity',
  'السيولة المتاحة ÷ متوسط المصروفات الشهرية: صفر = 0، و6 شهور أو أكثر = 100.': 'Available liquidity ÷ average monthly expenses: zero = 0, 6 months or more = 100.', // not in en.ts
  'الشراء ينقل المال من المحفظة إلى الذهب: أصل وليس مصروفاً، ويُحسب في صافي الثروة مرة واحدة.': 'Buying moves money from the wallet to gold: an asset, not an expense, counted once in net worth.', // not in en.ts
  'الشروط مكتملة حسب الإعدادات المختارة': 'The conditions are met per the selected settings',
  'الشهادات والودائع': 'Certificates & deposits', // not in en.ts
  'الشهادة': 'Certificate',
  'الشهادة أصل لا مصروف: الأصل يبقى ضمن استثماراتك حتى الاسترداد، والعائد يُسجل دخلاً عند استلامه فقط.': 'A certificate is an asset, not an expense: the principal stays in your investments until redeemed, and a return is income only when received.', // not in en.ts
  'الصحة المالية': 'Financial health', // not in en.ts
  'الضرائب': 'Taxes',
  'العائد {0}': 'Return {0}', // not in en.ts
  'العائد الدوري': 'Periodic return',
  'العائد السنوي': 'Annual return',
  'العائد القادم {0}': 'Next return {0}', // not in en.ts
  'العقارات': 'Real estate',
  'العقارات والسيارات والتايم شير': 'Property, vehicles and Time Share', // not in en.ts
  'العمليات غير المعتادة': 'Unusual transactions', // not in en.ts
  'العمولة والرسوم': 'Commission and fees',
  'العوائد القادمة': 'Upcoming returns',
  'العوائد المتبقية': 'Returns remaining', // not in en.ts
  'العوائد المستلمة': 'Received returns',
  'العوائد المستلمة خلال الفترة ما زالت في ملكي': 'Returns received during the period are still mine',
  'العوائد والاستحقاق': 'Returns and maturity', // not in en.ts
  'العوامل': 'Factors', // not in en.ts
  'العوامل المحسوبة: {0} من 100 من الأوزان': 'Factors counted: {0} of 100 weight', // not in en.ts
  'العيار': 'Karat',
  'الفئة': 'Category',
  'الفضة': 'Silver',
  'القطاع (اختياري)': 'Sector (optional)',
  'القطع': 'Pieces', // not in en.ts
  'القطع والأسعار والأرباح': 'Pieces, prices and gains', // not in en.ts
  'القيمة {0} + الرسوم والضرائب = تكلفة {1} تُخصم من نقدية المحفظة.': 'Value {0} + fees and taxes = a cost of {1} taken from the portfolio\'s cash.', // not in en.ts
  'القيمة {0} − الرسوم والضرائب = صافي {1}. الربح المحقق يحسبه الخادم بمتوسط التكلفة.': 'Value {0} − fees and taxes = net {1}. The server works out the realized gain at the average cost.', // not in en.ts
  'القيمة التقديرية الجديدة': 'New estimated value', // not in en.ts
  'القيمة التقديرية الحالية': 'Current estimated value',
  'القيمة الحالية': 'Current value',
  'القيمة الحالية {0}': 'Current value {0}', // not in en.ts
  'القيمة السوقية': 'Market value',
  'القيمة السوقية الكاملة': 'Full market value',
  'القيمة: {0}': 'Value: {0}', // not in en.ts
  'الكمية': 'Quantity',
  'المؤشر = Σ (درجة العامل × وزنه) ÷ مجموع أوزان العوامل المحسوبة. كل الأرقام من بياناتك المسجلة.': 'Score = Σ (factor score × its weight) ÷ the total weight of the factors counted. All figures come from your records.', // not in en.ts
  'المؤشر وعوامله': 'The score and its factors', // not in en.ts
  'المبلغ المستهدف': 'Target amount',
  'المبيعات': 'Sales', // not in en.ts
  'المتبقي {0}': 'Remaining {0}',
  'المتوسط {0}': 'Mean {0}',
  'المحافظ (بدون اختيار = كل المحافظ)': 'Portfolios (none chosen = all portfolios)', // not in en.ts
  'المحافظ والأسهم والأرباح': 'Portfolios, stocks and gains', // not in en.ts
  'المحافظ − الديون − مديونية البطاقات': 'Wallets − debts − credit card debt', // not in en.ts
  'المحفظة (الافتراضية إن لم تختر)': 'Wallet (the default if none is chosen)', // not in en.ts
  'المحفظة المحددة للعائد': 'The return\'s set wallet', // not in en.ts
  'المحقق = صافي البيع (بعد الرسوم والضرائب) − تكلفة الأسهم المباعة بمتوسط سعر الشراء.': 'Realized = net proceeds (after fees and taxes) − the cost of the shares sold at the average purchase price.', // not in en.ts
  'المدة': 'Term',
  'المدفوع': 'Paid',
  'المدفوع من الزكاة': 'Zakat paid', // not in en.ts
  'المدفوعات المجدولة خلال 30 يوماً ÷ متوسط الدخل الشهري: 60% أو أكثر = 0، و30% أو أقل = 100.': 'Scheduled payments in the next 30 days ÷ average monthly income: 60% or more = 0, 30% or less = 100.', // not in en.ts
  'المدفوعات والأقساط': 'Payments and installments', // not in en.ts
  'المرة القادمة المتوقعة: {0}': 'Next expected: {0}', // not in en.ts
  'المستهدف': 'Target', // not in en.ts
  'المستهدف والتقدم': 'Target and progress', // not in en.ts
  'المستهدف والتقدم والمتبقي': 'Target, progress and what\'s left', // not in en.ts
  'المشروعات التجارية': 'Business projects',
  'المواعيد المحسوبة': 'Dates counted', // not in en.ts
  'الموثوقية = 100 × طول السجل (حتى 90 يوماً) × ثبات الإنفاق الأسبوعي × نسبة المدفوعات المعروفة × مواعيد بدون مبلغ × بُعد الفترة. توقع وليس وعداً.': 'Confidence = 100 × history length (up to 90 days) × weekly spending steadiness × share of known payments × dates without amounts × horizon. A forecast, not a promise.', // not in en.ts
  'النصاب': 'Nisab',
  'النصاب والحول والمبلغ التقديري': 'Nisab, hawl and the estimated amount', // not in en.ts
  'النقاط الملونة: أيام الشراء والبيع': 'Colored dots: buy and sell days', // not in en.ts
  'النقدية المتاحة {0}': 'Available cash {0}', // not in en.ts
  'النقدية في المحافظ': 'Cash in portfolios', // not in en.ts
  'الوزن (جرام)': 'Weight (grams)',
  'الوزن {0}': 'Weight {0}',
  'الوزن المباع (جرام)': 'Weight sold (grams)',
  'الوزن المحتفظ به': 'Weight held', // not in en.ts
  'الوزن بالجرام (حتى 3 منازل عشرية)': 'Weight in grams (up to 3 decimals)', // not in en.ts
  'الوعاء': 'Base', // not in en.ts
  'الوعاء الكلي': 'Total base', // not in en.ts
  'انخفاض الرصيد': 'Low balance', // not in en.ts
  'انقل من «{0}» إلى «{1}»': 'Move from “{0}” to “{1}”', // not in en.ts
  'بانتظار موعد الاستلام': 'Awaiting the delivery date',
  'بحسب التوقع ينخفض رصيد المحافظ تحت الصفر يوم {0}. تحتاج {1} على الأقل قبله: أجّل مصروفاً غير ضروري أو حوّل من مدخرات.': 'By the forecast your wallets drop below zero on {0}. You need at least {1} before then: postpone a non-essential expense or move money from savings.', // not in en.ts
  'بحسب مواعيدك ومتوسط إنفاقك قد ينخفض رصيد محافظك تحت الصفر يوم {0} ({1}).': 'Based on your schedule and average spending, your wallets may drop below zero on {0} ({1}).', // not in en.ts
  'بداية الحول': 'Hawl start', // not in en.ts
  'بداية الحول غير محددة': 'Hawl start not set', // not in en.ts
  'بدون سعر': 'No price', // not in en.ts
  'بدون سعر — بتكلفتها': 'No price — at cost', // not in en.ts
  'بدون سعر: {0}': 'No price: {0}', // not in en.ts
  'بدون قيمة': 'No value', // not in en.ts
  'بدون مبلغ محدد': 'No set amount', // not in en.ts
  'بقي مالي فوق النصاب طوال الحول': 'My money stayed above the nisab throughout the lunar year',
  'بلغ النصاب': 'Nisab reached', // not in en.ts
  'بنتهاوس': 'Penthouse',
  'بنفس الوتيرة حتى آخر الشهر': 'At the same pace to month end', // not in en.ts
  'بيع': 'Sale',
  'بيع منها': 'Sold from it', // not in en.ts
  'بُعد الفترة': 'Horizon', // not in en.ts
  'تأكيد تحقيق الهدف': 'Confirm the goal is achieved', // not in en.ts
  'تاريخ أول دفعة': 'First payment date',
  'تاريخ الإيداع': 'Deposit date', // not in en.ts
  'تاريخ الاسترداد': 'Redemption date',
  'تاريخ البيع': 'Sale date',
  'تاريخ التقييم': 'Valuation date',
  'تاريخ التنفيذ': 'Execution date',
  'تاريخ السعر': 'Price date',
  'تاريخ الشراء (اختياري)': 'Purchase date (optional)', // not in en.ts
  'تاريخ الصرف': 'Payout date',
  'تاريخ بداية الحول': 'Lunar year start date',
  'تاريخ تغير القيمة': 'Value history', // not in en.ts
  'تايم شير': 'Time Share',
  'تبقى الدفعة في السجل ملغاة، ويعود مبلغها للمحفظة إن كانت منها.': 'The payment stays in the history as reversed, and its amount returns to the wallet if it came from one.', // not in en.ts
  'تبقى العملية في السجل ملغاة، ويُعاد حساب المحفظة كأنها لم تحدث.': 'The transaction stays in the log as reversed, and the portfolio is recalculated as if it never happened.', // not in en.ts
  'تجاهل': 'Ignore', // not in en.ts
  "مصروف النهارده": "Today's spending", // not in en.ts
  "مفيش مصروفات لسه": "No expenses yet", // not in en.ts
  "أعلى يوم": "Highest day", // not in en.ts
  "{0} {1}: {2} ({3} عملية)": "{0} {1}: {2} ({3} transactions)", // not in en.ts
  "المصروفات فقط · الأسبوع يبدأ السبت · اضغط على أي يوم لتفاصيله": "Expenses only · weeks start on Saturday · tap a day for its details", // not in en.ts
  "عن المنصة": "About the platform", // not in en.ts
  "عن المطوّر": "About the developer", // not in en.ts
  "من صمّم «مالي» وطوّره": "Who designed and developed “Mali”", // not in en.ts
  "صورة {0}": "Image {0}", // not in en.ts
  "م": "M", // not in en.ts
  "مهاب محمد": "Mohab Mohamed", // not in en.ts
  "مدير المشاريع والمنتجات": "Project and product manager", // not in en.ts
  "مطوّر واجهات أمامية ومدرّب Frontend": "Front-end developer and frontend trainer", // not in en.ts
  "مدير مشاريع ومطوّر واجهات أمامية ومدرّب Frontend، أركّز على بناء منتجات رقمية عالية الجودة وقابلة للتوسع، وأساعد الفرق على تحويل الأفكار إلى برمجيات حقيقية.": "A project manager, front-end developer and frontend trainer, focused on building high-quality, scalable digital products, and helping teams turn ideas into real software.", // not in en.ts
  "أقود المشاريع من التخطيط والتنفيذ حتى التسليم، وأجمع بين المعرفة التقنية والتفكير في المنتج والقيادة، مع اهتمام واضح بتجربة المستخدم.": "I lead projects from planning and execution through delivery, combining technical knowledge, product thinking and leadership, with a clear focus on user experience.", // not in en.ts
  "سنوات خبرة": "Years of experience", // not in en.ts
  "مشروع مكتمل": "Completed project", // not in en.ts
  "طالب تم تدريبه": "Students trained", // not in en.ts
  "شهادات معتمدة": "Accredited certificates", // not in en.ts
  "صُمّمت هذه المنصة وطُوّرت بواسطة": "This platform was designed and developed by", // not in en.ts
  "زيارة معرض أعمالي": "Visit my portfolio", // not in en.ts
  "الخصوصية": "Privacy", // not in en.ts
  "ما نجمعه من بيانات، ومع من نشاركه، وكيف تتحكم فيه": "What data we collect, who we share it with, and how you control it", // not in en.ts
  "يمكنك تصدير بياناتك أو حذف حسابك نهائياً في أي وقت من الإعدادات.": "You can export your data or permanently delete your account at any time from the settings.", // not in en.ts
  "اقرأ سياسة الخصوصية": "Read the privacy policy", // not in en.ts
  "اسم البنك (اختياري)": "Bank name (optional)", // not in en.ts
  "مثل: البنك الأهلي": "e.g. National Bank of Egypt", // not in en.ts
  "رقم الكارت (اختياري)": "Card number (optional)", // not in en.ts
  "آخر 4 أرقام أو الرقم كله": "Last 4 digits or the whole number", // not in en.ts
  "بنحفظ آخر 4 أرقام بس عشان نعرف الكارت في العمليات ورسائل البنك — رقم الكارت كله مش بيتبعت ولا بيتحفظ.": "Only the last 4 digits are kept, to recognise the card in transactions and bank messages — the full card number is never sent or stored.", // not in en.ts
  "اكتب آخر 4 أرقام من الكارت أو رقمه كله": "Enter the card's last 4 digits or its full number", // not in en.ts
  "تمت إضافة المحفظة، بس الكارت ما اتضافش — ضيفه من صفحة المحفظة ← وسائل الدفع": "The wallet was added, but the card wasn't — add it from the wallet's page → Payment methods", // not in en.ts
  'الإصدار {0}': 'Version {0}', // not in en.ts
  "إجراءات البيع": "Sale actions", // not in en.ts
  "إعدادات المحفظة": "Wallet settings", // not in en.ts
  "رسوم التحويل منها": "Transfer fees from it", // not in en.ts
  "معاملات متكررة على هذه المحفظة": "Recurring transactions on this wallet", // not in en.ts
  "لا توجد": "None", // not in en.ts
  "{0}% من المبلغ": "{0}% of the amount", // not in en.ts
  "{0} لكل {1}": "{0} per {1}", // not in en.ts
  "+ {0} ثابتة": "+ {0} fixed", // not in en.ts
  "حد أدنى {0}": "Minimum {0}", // not in en.ts
  "حد أقصى {0}": "Maximum {0}", // not in en.ts
  "تُخصم من هذه المحفظة فوق المبلغ": "Deducted from this wallet on top of the amount", // not in en.ts
  "تُخصم من المبلغ الواصل للمستلم": "Deducted from the amount reaching the recipient", // not in en.ts
  "تم حفظ التعديل": "Changes saved", // not in en.ts
  "محفظة بطاقة ائتمان — الاسم والحالة والحد من صفحة البطاقة.": "A credit card's wallet — its name, status and limit are set on the card's page.", // not in en.ts
  "تعديل البيع": "Edit sale", // not in en.ts
  "تعديل الشراء": "Edit purchase", // not in en.ts
  "بِيع {0} جم من هذه القطعة: عيارها ثابت، ووزنها لا يقل عن المباع، وتاريخها قبل أول بيع.": "{0} g of this piece was sold: its karat stays, its weight is at least what was sold, and its date is before the first sale.", // not in en.ts
  "تعديل المبلغ أو المحفظة أو التاريخ يعدّل أثره على المحفظة بنفس الفرق.": "Changing the amount, wallet or date changes its effect on the wallet by the same difference.", // not in en.ts
  "بيع {0} — من نفس القطعة؛ الوزن لا يزيد على المتبقي منها": "Sale of {0} — from the same piece; the weight can’t exceed what remains of it", // not in en.ts
  'عملية من رسائل البنك': 'A transaction from your bank messages', // not in en.ts
  '{0} — {1}. افتح مالي وأكّدها.': '{0} — {1}. Open Mally to confirm it.', // not in en.ts
  'عملية لقيناها في رسالة بنك أو محفظة، مستنية تأكيدك.': 'A transaction found in a bank or wallet message, waiting for you to confirm it.', // not in en.ts
  'أكّد المصروف ده؟': 'Confirm this expense?', // not in en.ts
  'أكّد الدخل ده؟': 'Confirm this income?', // not in en.ts
  'لقيناه في رسالة من {0} — فيه {1} عمليات مستنية': 'Found in a message from {0} — {1} transactions waiting', // not in en.ts
  'لقيناه في رسالة من {0}': 'Found in a message from {0}', // not in en.ts
  'مش عملية': 'Not a transaction', // not in en.ts
  'بعدين': 'Later', // not in en.ts
  'تفعّل قراءة رسائل البنك؟': 'Turn on reading bank messages?', // not in en.ts
  'أول ما توصلك رسالة من بنك أو محفظة، مالي يبعتلك إشعار ويسألك تأكد العملية — من غير ما تكتبها بإيدك.': 'When a message from a bank or wallet arrives, Mally notifies you and asks you to confirm the transaction — no typing it in.', // not in en.ts
  'الرسائل بتتقري على موبايلك بس: نصها مش بيتبعت لمالي ولا بيتحفظ، وباقي رسائلك مش بتتقري خالص.': 'Messages are read on your phone only: their text is never sent to Mally or kept, and your other messages are never read.', // not in en.ts
  'فعّلها': 'Turn it on', // not in en.ts
  'مش دلوقتي': 'Not now', // not in en.ts
  'متسألنيش تاني': "Don't ask again", // not in en.ts
  'قراءة رسائل البنك اشتغلت': 'Reading bank messages is on', // not in en.ts
  'تجاهل ما يقل عن (للعمليات غير المعتادة وتغير الإنفاق)': 'Ignore anything under (for unusual transactions and spending changes)', // not in en.ts
  'تجاوز الميزانية أو الاقتراب من حدها': 'Over budget or close to its limit', // not in en.ts
  'تجاوزت ميزانية «{0}»': 'You went over the “{0}” budget', // not in en.ts
  'تحديث القيمة': 'Update value',
  'تحقق': 'Triggered',
  'تحليل الإنفاق': 'Spending analysis', // not in en.ts
  'تخصيص التنبيهات': 'Customize alerts', // not in en.ts
  'تذبذب الدخل خلال 6 شهور (معامل الاختلاف): 0.6 أو أكثر = 0، و0.1 أو أقل = 100، ثم −10 لكل شهر زادت فيه المصروفات على الدخل.': 'Income volatility over 6 months (coefficient of variation): 0.6 or more = 0, 0.1 or less = 100, then −10 for each month with expenses above income.', // not in en.ts
  'تسجيل استلام العائد': 'Record the return received', // not in en.ts
  'تسجيل البيع': 'Record sale',
  'تسجيل الدفعة': 'Record the payment',
  'تسجيل الشراء': 'Record the purchase',
  'تسجيل دفعة': 'Record a payment',
  'تسجيل دفعة زكاة': 'Record a zakat payment',
  'تسجيل سعر': 'Record a price', // not in en.ts
  'تصلك هذه التنبيهات كإشعارات مرة واحدة لكل حدث (حسب تفضيلات الإشعارات «مالية»)، والتذكيرات بالمواعيد والأقساط والشهادات كما هي.': 'These alerts reach you as notifications once per event (per your “Financial” notification preferences); reminders of due dates, installments and certificates are unchanged.', // not in en.ts
  'تصنيف أعلى من معتاده هذا الشهر': 'A category above its usual this month', // not in en.ts
  'تصنيفات تجاوزت ميزانيتها: {0}': 'Categories over budget: {0}', // not in en.ts
  'تطور صافي الثروة': 'Net worth over time', // not in en.ts
  'تعديل الأصل': 'Edit asset',
  'تعديل الهدف': 'Edit goal',
  'تغير الإنفاق': 'Spending change', // not in en.ts
  'تغير في الإنفاق': 'Spending change',
  'تغير مفاجئ في الإنفاق': 'Sudden spending change', // not in en.ts
  'تقدير حسابي': 'Arithmetic estimate',
  'تقدير: يوم {0} من {1}': 'Estimate: day {0} of {1}', // not in en.ts
  'تكرر {0} مرات ({1}) بمبلغ {2}. تحويلها لمعاملة متكررة يُدخلها في التوقعات والتذكيرات — لن تُسجل إلا بعد موافقتك.': 'Repeated {0} times ({1}) at {2}. Making it a recurring transaction adds it to forecasts and reminders — nothing is recorded without your approval.', // not in en.ts
  'تكلفة الأسهم': 'Holdings cost', // not in en.ts
  'تكلفة الأسهم المحتفظ بها': 'Cost of holdings', // not in en.ts
  'تكلفة الجرام': 'Cost per gram', // not in en.ts
  'تكلفة الشراء': 'Purchase cost', // not in en.ts
  'تكلفة الشراء (حصتك)': 'Purchase cost (your share)', // not in en.ts
  'تم إلغاء الاسترداد': 'The refund was cancelled',
  'تم إلغاء الاستلام': 'Receipt undone', // not in en.ts
  'تم إلغاء البيع': 'Sale undone',
  'تم إلغاء الدفعة': 'The payment was cancelled',
  'تم إلغاء العملية': 'Transaction reversed', // not in en.ts
  'تم إنشاء المحفظة': 'Portfolio created', // not in en.ts
  'تم الإخفاء': 'Hidden', // not in en.ts
  'تم الاسترداد في {0}': 'Redeemed on {0}', // not in en.ts
  'تم الحفظ': 'Saved',
  'تم تحديث القيمة': 'Value updated', // not in en.ts
  'تم تسجيل الاستلام': 'Receipt recorded', // not in en.ts
  'تم تسجيل البيع': 'Sale recorded',
  'تم تسجيل التوزيعات': 'Dividends recorded', // not in en.ts
  'تم تسجيل الدفعة': 'The payment was recorded',
  'تم حذف البيع': 'Sale deleted', // not in en.ts
  'تم حفظ الأصل': 'Asset saved', // not in en.ts
  'تم حفظ الإعدادات': 'Settings saved',
  'تم حفظ الحساب': 'Calculation saved', // not in en.ts
  'تم حفظ السعر': 'Price saved', // not in en.ts
  'تم حفظ الهدف': 'The goal was saved',
  'تم سداد {0}': '{0} paid',
  'تم سداد {0} — المتبقي {1}': '{0} paid — {1} left', // not in en.ts
  'تمت إضافة الأصل': 'Asset added',
  'تمت إضافة السهم': 'The stock was added',
  'تمت إضافة الشراء': 'Purchase added', // not in en.ts
  'تمت إضافة الشهادة': 'The certificate was added',
  'تمت إضافة الهدف': 'The goal was added',
  'تمت الأرشفة': 'Archived',
  'تمت الإضافة': 'Added',
  'تمت الاستعادة': 'Restored',
  'تمويل مستقل': 'Standalone funding', // not in en.ts
  'تمويل من رأس مال جديد': 'Fund from new capital', // not in en.ts
  'تنبيهات أخفيتها: {0}': 'Alerts you hid: {0}', // not in en.ts
  'توزيع الأصول': 'Asset allocation',
  'توزيع المحفظة': 'Portfolio allocation', // not in en.ts
  'توزيعات': 'Dividends',
  'توزيعات أرباح': 'Dividends',
  'توقع التدفق النقدي': 'Cash-flow forecast', // not in en.ts
  'توقع نقص السيولة': 'Expected cash shortfall', // not in en.ts
  'توقع نقص في السيولة': 'Expected cash shortfall',
  'تُحذف القطعة، ويعود ثمنها للمحفظة إن كان منها.': 'The piece is deleted, and its price returns to the wallet if it came from one.', // not in en.ts
  'تُحذف المحفظة بكل عملياتها. لا يمكن التراجع.': 'The portfolio is deleted with all its transactions. This can\'t be undone.', // not in en.ts
  'تُطرح من صافي الثروة كالتزام': 'Taken off net worth as a liability', // not in en.ts
  'ثبات الإنفاق': 'Spending steadiness', // not in en.ts
  'جدول العوائد': 'Return schedule', // not in en.ts
  'جيدة': 'Good', // not in en.ts
  'حاسبة الذهب': 'Gold calculator',
  'حتى {0}': 'Until {0}',
  'حد الرصيد المنخفض': 'Low balance limit', // not in en.ts
  'حدد تاريخ البدء': 'Set the start date',
  'حدد رأس المال الذي سيُخصم من المحفظة': 'Set the capital to be deducted from the wallet',
  'حدد مبلغاً تريد الوصول إليه — قيمة محفظة أو أرباحاً محققة أو دخل توزيعات — وتابع تقدمك والمتبقي.': 'Set an amount you want to reach — a portfolio\'s value, realized profit or dividend income — and follow your progress and what\'s left.', // not in en.ts
  'حذف البيع': 'Delete the sale',
  'حذف الحساب': 'Delete the calculation',
  'حذف الهدف': 'Delete goal', // not in en.ts
  'حسب التصنيف': 'By category', // not in en.ts
  'حسب التصنيف ومقارنة الفترات والاتجاهات': 'By category, period comparisons and trends', // not in en.ts
  'حصة في مشروع أو شركة': 'Share in a business or company',
  'حصتك = آخر قيمة تقديرية × نسبة ملكيتك. لا تُعد زيادة التقدير دخلاً، وشراء الأصل ليس مصروفاً: الأصل يظهر بقيمته وما تبقى من ثمنه التزام.': 'Your share = the latest estimate × your ownership. A higher estimate isn\'t income, and buying an asset isn\'t an expense: the asset shows at its value and what is left of its price is a liability.', // not in en.ts
  'حصتك من القيمة': 'Your share of the value',
  'حصتك من القيمة التقديرية': 'Your share of the estimated value', // not in en.ts
  'حصتك من قيمة الأصول': 'Your share of asset value',
  'حفظ الحساب': 'Save calculation', // not in en.ts
  'حفظ هذا الحساب': 'Save this calculation',
  'خارج صافي الثروة': 'Not in net worth',
  'خصم من المرتب': 'Salary deduction', // not in en.ts
  'خطة الدفع': 'Payment plan', // not in en.ts
  'دخل توزيعات': 'Dividend income',
  'دخل مجدول': 'Scheduled income', // not in en.ts
  'دخلك أعلى بـ {0} ({1}%)': 'Your income is {0} higher ({1}%)', // not in en.ts
  'دخلك أقل بـ {0} ({1}%)': 'Your income is {0} lower ({1}%)', // not in en.ts
  'دفع الشهادة من محفظة ينقل المال إلى استثماراتك ولا يُعد مصروفاً.': 'Paying for a certificate from a wallet moves money to your investments; it isn\'t an expense.', // not in en.ts
  'دفعات متأخرة: {0}': 'Overdue payments: {0}', // not in en.ts
  'دفعة متأخرة': 'Overdue payment', // not in en.ts
  'دفعة مستحقة': 'Payment due', // not in en.ts
  'دوبلكس': 'Duplex',
  'دورية الصرف': 'Payout frequency', // not in en.ts
  'دورية صرف العائد': 'Return payout frequency',
  'دين مستحق': 'Debt due', // not in en.ts
  'دُفع من محفظة (اختياري)': 'Paid from a wallet (optional)', // not in en.ts
  'دُفعت من محفظة (اختياري)': 'Paid from a wallet (optional)', // not in en.ts
  'رأس المال الأولي (اختياري)': 'Starting capital (optional)', // not in en.ts
  'راجعت نوع الشهادات وملكيتها وقيود السحب': 'I reviewed the certificates\' type, ownership and withdrawal restrictions',
  'راعيت الديون والحاجات الأصلية': 'I took debts and basic needs into account',
  'ربح محقق من البيع': 'Realized gain from sales', // not in en.ts
  'ربح/خسارة غير محققة': 'Unrealized gain/loss',
  'ربح/خسارة محققة': 'Realized gain/loss',
  'رسوم {0}': 'Fee {0}',
  'رسوم وضرائب': 'Fees and taxes',
  'رصيد اليوم': 'Today\'s balance', // not in en.ts
  'رصيد متوقع تحت الصفر خلال 30 يوماً': 'Expected balance below zero within 30 days', // not in en.ts
  'رصيد محافظك بعد 7 و30 و90 يوماً': 'Your wallets\' balance after 7, 30 and 90 days', // not in en.ts
  'رصيد منخفض': 'Low balance',
  'رصيدك قد لا يكفي مدفوعاتك': 'Your balance may not cover your payments', // not in en.ts
  'رقم الشهادة': 'Certificate number',
  'سارية': 'Active', // not in en.ts
  'سارية: {0}': 'Active: {0}', // not in en.ts
  'ساعة': 'Watch',
  'سجل التداول': 'Trading log', // not in en.ts
  'سجل العمليات': 'Transaction history',
  'سجّل «{0}» كمعاملة متكررة': 'Record “{0}” as a recurring transaction', // not in en.ts
  'سجّل سعر عيار 24 اليوم لتظهر أسعار السبائك.': 'Record today\'s 24K price to see the bar prices.', // not in en.ts
  'سجّل سعرين على الأقل ليظهر الرسم.': 'Record at least two prices to see the chart.', // not in en.ts
  'سجّل شقة أو أرضاً أو سيارة أو حصة في مشروع أو تايم شير بقيمته التقديرية، فتُضاف حصتك منه إلى صافي الثروة.': 'Record an apartment, land, a car, a business share or a Time Share at its estimated value; your share of it is added to your net worth.', // not in en.ts
  'سجّل شهادة أو وديعة فيُحسب جدول عوائدها وموعد استحقاقها، وتُذكّرك بكل صرف.': 'Record a certificate or deposit to get its return schedule and maturity, with a reminder for each payout.', // not in en.ts
  'سجّل كل شراء بوزنه وعياره وسعره، فيُحسب متوسط التكلفة والربح عند وجود سعر.': 'Record each purchase with its weight, purity and price; the average cost and the gain are worked out when a price exists.', // not in en.ts
  'سجّلها كمعاملة متكررة': 'Record as a recurring transaction', // not in en.ts
  'سحب': 'Withdraw',
  'سحب من المحفظة': 'Withdrawal from the portfolio',
  'سعر': 'Price', // not in en.ts
  'سعر الإغلاق كما تراه في تطبيق السمسرة أو موقع البورصة. يُستخدم لتقييم الأسهم والربح غير المحقق فقط.': 'The closing price as shown in your brokerage app or the exchange\'s site. Used only to value stocks and the unrealized gain.', // not in en.ts
  'سعر البيع': 'Sale price',
  'سعر البيع (اختياري)': 'Sale price (optional)', // not in en.ts
  'سعر البيع للجرام': 'Sale price per gram',
  'سعر البيع هو ما تُقيَّم به قطعك (ما ستحصل عليه لو بعت اليوم).': 'The sell price is what your pieces are valued at (what you\'d get if you sold today).', // not in en.ts
  'سعر الجرام يوم الشراء (اختياري)': 'Price per gram on the purchase day (optional)', // not in en.ts
  'سعر السهم': 'Share price',
  'سعر الشراء (اختياري)': 'Purchase price (optional)', // not in en.ts
  'سعر الشراء = الوزن × (سعر الجرام + المصنعية)، وسعر البيع = الوزن × (سعر البيع + الكاش باك). الأرقام من الخادم كما في نسخة الويب.': 'Buy price = weight × (price per gram + workmanship); sell price = weight × (sell price + cash back). Figures from the server, as on the web.', // not in en.ts
  'سعر الشراء للجرام': 'Purchase price per gram',
  'سعر بيع جرام 24': '24K sell price per gram', // not in en.ts
  'سعر شراء جرام 24': '24K buy price per gram', // not in en.ts
  'سعر قديم: {0}': 'Stale price: {0}', // not in en.ts
  'سلف لك عند الآخرين': 'Loans owed to you', // not in en.ts
  'سلفة مستحقة لك': 'Loan due to you', // not in en.ts
  'سهم': 'Share',
  'سيارة': 'Car',
  'سيولة أكبر من احتياجك القريب': 'More liquidity than you need soon', // not in en.ts
  'سيولتك {0} تغطي {1} شهر من مصروفاتك. المستهدف 3 شهور ({2}): ادخار {3} شهرياً يسد الفرق ({4}) خلال سنة.': 'Your liquidity of {0} covers {1} months of expenses. The target is 3 months ({2}): saving {3} a month closes the gap ({4}) within a year.', // not in en.ts
  'سيولتك تغطي {0} شهر من مصروفاتك. راجع أهدافك قبل أي قرار؛ هذا ليس توصية استثمارية.': 'Your liquidity covers {0} months of expenses. Review your goals before any decision; this isn\'t investment advice.', // not in en.ts
  'شاليه': 'Chalet',
  'شراء الأسهم ليس مصروفاً: المال ينتقل من النقدية إلى الأسهم. الربح غير المحقق = القيمة بآخر سعر − التكلفة، والمحقق = صافي البيع − تكلفة الأسهم المباعة بمتوسط السعر. التوزيعات تُحسب مرة واحدة.': 'Buying shares isn\'t an expense: money moves from cash to shares. Unrealized gain = value at the latest price − cost; realized = net proceeds − the cost of the shares sold at the average price. Dividends count once.', // not in en.ts
  'شراء فضة': 'Silver purchase',
  'شقة': 'Apartment',
  'شهادات قرب الاستحقاق: {0}': 'Certificates near maturity: {0}', // not in en.ts
  'شهاداتك': 'Your certificates', // not in en.ts
  'شهادة {0}': 'Certificate {0}', // not in en.ts
  'شهادة جديدة': 'New certificate',
  'شهور بعجز': 'Deficit months', // not in en.ts
  'شهور بها دخل': 'Months with income', // not in en.ts
  'صافي {0}': 'Net {0}', // not in en.ts
  'صافي الثروة = إجمالي الأصول − إجمالي الالتزامات. الأصول: المحافظ والسلف والاستثمارات (ذهب وفضة وشهادات وأسهم وسحابات) والأصول؛ الالتزامات: الديون ومديونية البطاقات وأقساط الأصول المتبقية. كل بند يُحسب مرة واحدة، والسيولة تُعرض منفصلة عن الأصول.': 'Net worth = total assets − total liabilities. Assets: wallets, loans, investments (gold, silver, certificates, stocks and clouds) and assets; liabilities: debts, credit card debt and asset installments left. Each item counts once, and liquidity is shown apart from the assets.', // not in en.ts
  'صافي المتحصل': 'Net proceeds',
  'صافي المحقق': 'Net realized', // not in en.ts
  'صافي المستثمر': 'Net invested',
  'صرفت {0} من {1} (زيادة {2}). خفّض باقي الشهر أو عدّل الميزانية لتكون واقعية.': 'You spent {0} of {1} (over by {2}). Cut back for the rest of the month or make the budget realistic.', // not in en.ts
  'صندوق': 'Fund', // not in en.ts
  'صندوق مؤشرات': 'ETF', // not in en.ts
  'صيانة': 'Maintenance',
  'صيانة التايم شير حسب السنة': 'Time Share maintenance by year', // not in en.ts
  'ضريبة': 'Tax', // not in en.ts
  'ضعيفة': 'Weak', // not in en.ts
  'ضمن صافي الثروة': 'In net worth',
  'طبيعي — تجاهل': 'Normal — ignore', // not in en.ts
  'طريقة الاستلام': 'How it\'s received',
  'طريقة الدفع': 'Payment method',
  'طول السجل': 'History length', // not in en.ts
  'عاداتك في الإنفاق': 'Your spending habits', // not in en.ts
  'عدد الأسهم': 'Number of shares',
  'عدد الأسهم رقم موجب بحد أقصى 4 منازل عشرية': 'The number of shares is a positive number with up to 4 decimal places',
  'عدد الدفعات': 'Payments',
  'عدد العمليات {0} ← {1}: {2}': 'Transactions {0} → {1}: {2}', // not in en.ts
  'عدد العمليات: {0} · متوسط العملية: {1}': 'Number of transactions: {0} · average transaction: {1}', // not in en.ts
  'عرض العملية': 'View transaction', // not in en.ts
  'عقار آخر': 'Other real estate',
  'عمليات تتكرر ولم تُسجل كمعاملات متكررة': 'Repeating transactions not recorded as recurring', // not in en.ts
  'عمليات غير معتادة تستحق المراجعة: {0}': 'Unusual transactions worth reviewing: {0}', // not in en.ts
  'عملية مكررة محتملة': 'Possible duplicate',
  'عيادة': 'Clinic',
  'عيار {0}': '{0} karat',
  'غير متاح': 'Not available',
  'غير محدد': 'Not set',
  'غير محددة': 'Not set',
  'غير محسوب: {0}': 'Not counted: {0}', // not in en.ts
  'غير محققة': 'Unrealized', // not in en.ts
  'غير مستحق حسب الإعدادات المختارة': 'Not due per the selected settings',
  'غير مستحقة': 'Not due', // not in en.ts
  'غير مسجلة': 'Not recorded',
  'غير معروف': 'Unknown',
  'فترة حساب التوزيعات': 'Dividend period', // not in en.ts
  'فريلانس': 'Freelance',
  'فضة {0}': 'Silver {0}',
  'في {0} صرفت {1} مقابل متوسط {2} (+{3}%). العودة للمتوسط توفر الفرق كل شهر.': 'In {0} you spent {1} against an average of {2} (+{3}%). Getting back to the average saves the difference every month.', // not in en.ts
  'في المتوسط {0}% من إنفاقك الشهري يحدث في أول 10 أيام.': 'On average {0}% of your monthly spending happens in the first 10 days.', // not in en.ts
  'في محفظة (دخل)': 'Into a wallet (income)', // not in en.ts
  'في نهاية المدة': 'At maturity',
  'فيلا': 'Villa',
  'قائمة المتابعة': 'Watchlist',
  'قائمة المتابعة فارغة': 'Your watchlist is empty', // not in en.ts
  'قادمة': 'Upcoming',
  'قبض جمعية': 'Association payout',
  'قبل الموعد بـ': 'Days before', // not in en.ts
  'قد يكون مكرراً': 'Possible duplicate',
  'قد ينخفض رصيدك تحت الصفر يوم {0} ({1}).': 'Your balance may drop below zero on {0} ({1}).', // not in en.ts
  'قرب الاستحقاق': 'Near maturity', // not in en.ts
  'قرب حد الميزانية': 'Close to the budget limit', // not in en.ts
  'قسط أو صيانة أصل': 'Asset installment or maintenance', // not in en.ts
  'قسط متأخر': 'Overdue installment', // not in en.ts
  'قسط مستحق': 'Installment due', // not in en.ts
  'قطع بيعت بالكامل': 'Pieces sold in full', // not in en.ts
  'قطع ذهب أو فضة بدون سعر محسوبة بتكلفتها: {0}': 'Gold or silver pieces without a price counted at cost: {0}', // not in en.ts
  'قيد التسوية {0}': 'Settling {0}', // not in en.ts
  'قيمة الأسهم': 'Stocks\' value',
  'قيمة الأصول في نهاية كل سنة': 'Asset value at the end of each year',
  'قيمة الشهادة': 'Certificate value',
  'قيمة النصاب': 'Nisab value', // not in en.ts
  'قيمة عدة محافظ مجتمعة': 'The combined value of several portfolios',
  'قيمة محفظة': 'Portfolio value',
  'كل 3 شهور': 'Every 3 months',
  'كل 6 شهور': 'Every 6 months',
  'كل التحليلات محسوبة على الخادم من بياناتك المسجلة فقط، بنفس أرقام لوحة التحكم والتقارير. لا تُسجل أي عملية مالية تلقائياً.': 'Every analysis is computed on the server from your recorded data only, with the same figures as the dashboard and reports. No financial transaction is ever recorded automatically.', // not in en.ts
  'كل بيع: التكلفة والمتحصل والنتيجة': 'Each sale: cost, proceeds and result', // not in en.ts
  'كل شيء ضمن الحدود التي حددتها.': 'Everything is within the limits you set.', // not in en.ts
  'كيف تُحسب الموثوقية': 'How confidence is worked out', // not in en.ts
  'لا': 'No',
  'لا تكفي البيانات': 'Not enough data', // not in en.ts
  'لا توجد أسهم محتفظ بها': 'No stocks held', // not in en.ts
  'لا توجد أسهم محتفظ بها للبيع.': 'No stocks held to sell.', // not in en.ts
  'لا توجد أصول': 'No assets', // not in en.ts
  'لا توجد أصول بعد': 'No assets yet', // not in en.ts
  'لا توجد أهداف بعد': 'No goals yet',
  'لا توجد اقتراحات': 'No suggestions', // not in en.ts
  'لا توجد التزامات': 'No liabilities', // not in en.ts
  'لا توجد تنبيهات الآن': 'No alerts right now', // not in en.ts
  'لا توجد توصيات الآن': 'No recommendations right now', // not in en.ts
  'لا توجد حسابات محفوظة': 'No saved calculations',
  'لا توجد خطة دفع': 'No payment plan', // not in en.ts
  'لا توجد شهادات بعد': 'No certificates yet', // not in en.ts
  'لا توجد عمليات': 'No transactions',
  'لا توجد فضة بعد': 'No silver yet', // not in en.ts
  'لا توجد مبيعات بعد': 'No sales yet',
  'لا توجد محافظ استثمار بعد': 'No investment portfolios yet', // not in en.ts
  'لا توجد مدفوعات مسجلة': 'No payments recorded', // not in en.ts
  'لا توجد مصروفات في هذا الشهر': 'No expenses this month',
  'لا توجد مصروفات مسجلة': 'No expenses recorded', // not in en.ts
  'لا توجد مواعيد مجدولة في هذه الفترة': 'No scheduled dates in this period', // not in en.ts
  'لا تُسجل أي عملية تلقائياً: تفتح نموذج المعاملة المتكررة معبأ، وتراجعه وتحفظه بنفسك (يمكنك جعلها تنتظر تأكيدك في كل مرة).': 'Nothing is recorded automatically: the recurring transaction form opens filled in, and you review and save it yourself (it can wait for your confirmation each time).', // not in en.ts
  'لا شيء غير معتاد': 'Nothing unusual', // not in en.ts
  'لا ينطبق': 'Not applicable', // not in en.ts
  'لا يوجد جدول مرتب: المرتب غير متوقع إلا إن كان معاملة متكررة.': 'No salary schedule: salary isn\'t expected unless it is a recurring transaction.', // not in en.ts
  'لا يوجد دخل مسجل': 'No income recorded', // not in en.ts
  'لا يوجد ذهب بعد': 'No gold yet', // not in en.ts
  'لا يوجد سعر مسجل: تُحسب القطع بتكلفتها حتى تسجل سعر اليوم.': 'No price recorded: pieces count at cost until you record today\'s price.', // not in en.ts
  'لا يُعرض مؤشر إلا إذا توفرت بيانات لنصف الأوزان على الأقل — لا نخترع رقماً. سجّل دخلك ومصروفاتك لعدة أشهر.': 'A score is shown only when data covers at least half of the weight — we never invent a number. Record your income and expenses for several months.', // not in en.ts
  'للمتابعة فقط: لا تُغير الدفعة أي محفظة ولا تُسجل مصروفاً — سجّل المصروف بنفسك إن أردت.': 'For tracking only: the payment changes no wallet and records no expense — record the expense yourself if you like.', // not in en.ts
  'لم نجد في آخر 30 يوماً مصروفاً غير معتاد أو تكراراً محتملاً.': 'In the last 30 days we found no unusual expense or possible duplicate.', // not in en.ts
  'لم يكتمل الحول': 'Hawl not completed', // not in en.ts
  'لم يُسجل استلامه': 'Not recorded as received', // not in en.ts
  'لماذا تغير الإنفاق': 'Why spending changed', // not in en.ts
  'لن يظهر مرة أخرى': 'It won\'t show again', // not in en.ts
  'لن يُقترح مرة أخرى': 'It won\'t be suggested again', // not in en.ts
  'لوحة فنية': 'Artwork',
  'مؤشر الصحة المالية': 'Financial health score', // not in en.ts
  'مؤشر من 6 عوامل بطريقة حساب واضحة': 'A score from 6 factors with a clear method', // not in en.ts
  'ما تؤكده': 'What you confirm', // not in en.ts
  'ما يستحق قريباً أو تأخر': 'What is due soon or overdue', // not in en.ts
  'مبلغ كل دفعة': 'Amount of each payment', // not in en.ts
  'متابعة': 'Continue',
  'متوسط': 'Medium',
  'متوسط إنفاق كل يوم في آخر 12 أسبوعاً (بدون المدفوعات المجدولة).': 'Average spending per day over the last 12 weeks (excluding scheduled payments).', // not in en.ts
  'متوسط الدخل': 'Average income', // not in en.ts
  'متوسط الدخل الشهري': 'Average monthly income', // not in en.ts
  'متوسط العملية: {0}': 'Average transaction: {0}', // not in en.ts
  'متوسط المصروفات الشهرية': 'Average monthly expenses', // not in en.ts
  'متوسط تكلفة الجرام': 'Average cost per gram', // not in en.ts
  'متوسط سعر الشراء': 'Average purchase price',
  'متوسط شهري (آخر 12 شهراً ÷ 12)': 'Monthly average (last 12 months ÷ 12)',
  'متوقع ولم يُستلم': 'Expected, not received', // not in en.ts
  'مثال: البنك التجاري الدولي': 'Example: Commercial International Bank',
  'مثال: بنوك': 'e.g. Banks', // not in en.ts
  'مثال: تقييم السمسار': 'e.g. Broker\'s valuation', // not in en.ts
  'مثال: حسابي في ثاندر': 'e.g. My Thndr account', // not in en.ts
  'مثال: سبيكة 10 جرام': 'e.g. 10 g bar', // not in en.ts
  'مثال: شقة التجمع': 'e.g. New Cairo apartment', // not in en.ts
  'محافظ الأسهم': 'Portfolios',
  'محافظ بدون قيمة: {0}': 'Portfolios without a value: {0}', // not in en.ts
  'محتفظ به {0} سهم بمتوسط {1}': 'Holding {0} shares at an average of {1}', // not in en.ts
  'محفظة': 'Wallet',
  'محفظة استلام العائد': 'Return receiving wallet',
  'محفظة استلام العائد (اختياري)': 'Return wallet (optional)', // not in en.ts
  'محفظة الاستحقاق المحددة': 'The set maturity wallet', // not in en.ts
  'محفظة جديدة': 'New wallet',
  'محفظة رصيدها أقل من الحد': 'A wallet below the limit', // not in en.ts
  'محفظة رصيدها أقل من الحد اللي تحدده': 'A wallet below the limit you set', // not in en.ts
  'نبّهني لما رصيد محفظة يقل عن': 'Alert me when a wallet falls below', // not in en.ts
  'اكتب الحد اللي تحب يوصلك تنبيه لما الرصيد يقل عنه': 'Write the balance you want to be alerted below', // not in en.ts
  'محققة': 'Realized', // not in en.ts
  'محل': 'Shop',
  'مدفوع {0}': 'Paid {0}',
  'مدفوعات 30 يوماً': '30-day payments', // not in en.ts
  'مدفوعات مجدولة': 'Scheduled payments', // not in en.ts
  'مدفوعات مستحقة خلال {0} أيام: {1} بإجمالي {2}': 'Payments due within {0} days: {1} totaling {2}', // not in en.ts
  'مدفوعاتك المجدولة خلال 30 يوماً تساوي {0}% من دخلك الشهري. تجنب التزامات جديدة حتى تنخفض.': 'Your scheduled payments in the next 30 days equal {0}% of your monthly income. Avoid new commitments until they come down.', // not in en.ts
  'مدفوعة': 'Paid',
  'مدفوعة جزئياً': 'Partly paid',
  'مركبة أخرى': 'Other vehicle',
  'مركز مغلق': 'Closed position',
  'مستحقة': 'Due',
  'مستحقة اليوم': 'Due today',
  'مستردة': 'Redeemed',
  'مستقر': 'Flat',
  'مستلم': 'Received',
  'مشروع تجاري': 'Commercial project',
  'مصروف غير معتاد': 'Unusual expense',
  'مصروف غير معتاد أو تكرار محتمل': 'Unusual expense or possible duplicate', // not in en.ts
  'مصروفات تتكرر': 'Repeating expenses', // not in en.ts
  'مصروفات غير معتادة وتكرار محتمل': 'Unusual expenses and possible duplicates', // not in en.ts
  'مصروفاتك تجاوزت دخلك في هذه الفترة بـ {0}': 'Your expenses exceeded your income in this period by {0}', // not in en.ts
  'مصروفان بنفس المبلغ {0} في «{1}» من «{2}». راجعهما.': 'Two expenses of the same amount {0} in “{1}” from “{2}”. Review them.', // not in en.ts
  'مصروفان بنفس المبلغ والتصنيف والمحفظة خلال {0} يوم — هل سُجل مرتين؟': 'Two expenses with the same amount, category and wallet within {0} day — recorded twice?', // not in en.ts
  'مصنعية {0} · كاش باك {1} للجرام': 'Workmanship {0} · cash back {1} per gram', // not in en.ts
  'مع محفظة: تحويل بين محافظك واستثماراتك (ليس دخلاً ولا مصروفاً). بدون محفظة: رأس مال يدخل أو يخرج من المحفظة الاستثمارية وحدها.': 'With a wallet: a transfer between your wallets and investments (neither income nor an expense). Without one: capital entering or leaving the investment portfolio only.', // not in en.ts
  'معدات وآلات': 'Equipment and machinery',
  'معدل ادخارك {0}% (دخل {1}، مصروفات {2} شهرياً). الوصول إلى 10% يحتاج توفير {3} شهرياً.': 'Your savings rate is {0}% (income {1}, expenses {2} a month). Reaching 10% means saving {3} a month.', // not in en.ts
  'معدل الادخار': 'Savings rate', // not in en.ts
  'معدل الادخار حتى الآن {0}%': 'Savings rate so far {0}%', // not in en.ts
  'معدل العائد السنوي': 'Annual return rate', // not in en.ts
  'معدل العائد السنوي %': 'Annual return rate %', // not in en.ts
  'مقابل {0}': 'vs {0}', // not in en.ts
  'مقابل متوسط {0} شهور': 'vs the {0}-month average', // not in en.ts
  'مقابل نفس الأيام من {0}': 'vs the same days of {0}', // not in en.ts
  'مقابل نفس الشهر العام الماضي': 'vs the same month last year', // not in en.ts
  'مكتب إداري': 'Office',
  'مكونات الثروة': 'Parts of your wealth', // not in en.ts
  'ملاحظة (اختياري)': 'Note (optional)',
  'ملخص الأسبوع والشهر وأسباب التغير': 'The week and the month, and why they changed', // not in en.ts
  'ملغاة: {0}': 'Cancelled: {0}',
  'ممتازة': 'Excellent', // not in en.ts
  'ممتلكات ثمينة أخرى': 'Other valuable property',
  'مملوك': 'Owned',
  'من 1 إلى 600 دفعة': 'From 1 to 600 payments',
  'من {0} إلى {1} · {2} يوماً متبقية': 'From {0} to {1} · {2} days left', // not in en.ts
  'من {0} إلى {1} مقارنة بـ {2} – {3}': 'From {0} to {1} compared with {2} – {3}', // not in en.ts
  'من خارج المحافظ': 'From outside the wallets', // not in en.ts
  'من قطعة {0} — المتبقي {1} جم': 'From a {0} piece — {1} g left', // not in en.ts
  'من محفظة (اختياري)': 'From wallet (optional)',
  'منها صيانة ورسوم {0}': 'Of which maintenance & fees {0}', // not in en.ts
  'مهم': 'Important',
  'مواعيد بدون مبلغ': 'Dates without an amount', // not in en.ts
  'موثوقية التوقع': 'Forecast confidence', // not in en.ts
  'مُباع': 'Sold',
  'نسبة الإنجاز': 'Progress', // not in en.ts
  'نسبة المدفوعات المعروفة': 'Share of known payments', // not in en.ts
  'نسبة تغير الإنفاق': 'Spending change percentage', // not in en.ts
  'نسبة ملكيتك %': 'Your ownership %',
  'نشط': 'Active',
  'نعم': 'Yes',
  'نقترح هنا ما تكرر 3 مرات على الأقل بانتظام ولم تسجله معاملة متكررة.': 'We suggest here what repeated at least 3 times regularly and isn\'t a recurring transaction yet.', // not in en.ts
  'نوع الهدف': 'Goal type',
  'هدف جديد': 'New goal',
  'هذا الأسبوع': 'This week',
  'هذا الشهر حتى يوم {0}: أعلى بنسبة {1}% من متوسط نفس الأيام في آخر {2} شهور ({3}).': 'This month up to day {0}: {1}% above the average of the same days in the last {2} months ({3}).', // not in en.ts
  'هذه الأرقام حسابات تقديرية مبنية على بياناتك المسجلة والإعدادات التي تختارها، وليست فتوى. البرنامج لا يغني عن الرجوع إلى جهة إفتاء معتمدة، خاصة في الشهادات وعوائدها والديون والحاجات الأصلية.': 'These figures are estimated calculations based on your recorded data and the settings you choose, not a fatwa. The app doesn\'t replace consulting an accredited fatwa authority, especially on certificates and their returns, debts and basic needs.',
  'و{0} دفعة أخرى': 'and {0} more payments', // not in en.ts
  'و{0} موعداً آخر': 'and {0} more dates', // not in en.ts
  'وحدة تجارية أو إدارية': 'Commercial or office unit',
  'يبدأ السجل من {0}: تُحفظ قيمة كل يوم من الآن، ولا تُنسب قيمة اليوم لأيام سابقة.': 'History starts on {0}: each day\'s value is saved from now on, and today\'s value is never assigned to earlier days.', // not in en.ts
  'يحتاج مراجعة': 'Needs review',
  'يخرج الأصل من ممتلكاتك الحالية ومن صافي الثروة ويبقى سجله. لا تُنشأ أي عملية في محافظك؛ سعر البيع يُحفظ لحساب الربح أو الخسارة المحققة فقط.': 'The asset leaves your current holdings and net worth, and its history stays. No transaction is created in your wallets; the sale price is kept only to work out the realized gain or loss.',
  'يدخل صافي البيع في محفظة (اختياري)': 'Net proceeds go into a wallet (optional)', // not in en.ts
  'يزيد': 'Rising', // not in en.ts
  'يستحق {0}': 'Due {0}',
  'يظهر هنا كل بيع بتكلفته ومتحصله وربحه أو خسارته.': 'Each sale appears here with its cost, proceeds and gain or loss.', // not in en.ts
  'يعود {0} إلى المحفظة: تحويل من استثماراتك، وليس دخلاً.': '{0} returns to the wallet: a transfer from your investments, not income.', // not in en.ts
  'يعود الأصل محتفظاً به، ويُلغى ما سُجل من الاسترداد.': 'The principal is held again, and what the redemption recorded is undone.', // not in en.ts
  'يعود الأصل مملوكاً ويُحسب في صافي الثروة.': 'The asset is owned again and counts in net worth.', // not in en.ts
  'يعود الوزن المباع للقطعة، ويُلغى أثره على المحفظة إن وُجد.': 'The sold weight returns to the piece, and its effect on the wallet is undone if any.', // not in en.ts
  'يقل': 'Falling', // not in en.ts
  'يكتمل في': 'Funded on',
  'يُحذف الحساب المحفوظ فقط؛ لا تتغير أي بيانات.': 'Only the saved calculation is deleted; no data changes.', // not in en.ts
  'يُحذف الهدف فقط؛ لا تتغير أي بيانات.': 'Only the goal is deleted; no data changes.', // not in en.ts
  'يُحسب من تاريخ': 'Counted from', // not in en.ts
  'يُخصم من محفظة (اختياري)': 'Taken from a wallet (optional)', // not in en.ts
  'يُسجل إيداع بنفس التكلفة في نفس اليوم (بدون محفظة).': 'A deposit of the same cost is recorded on the same day (no wallet).', // not in en.ts
  'يُقارن كل مصروف بوسيط مصروفات تصنيفه السابقة (5 على الأقل)، ولا تُحسب المدفوعات المجدولة. «تجاهل» يخفي التنبيه فلا يتكرر.': 'Each expense is compared with the median of its category\'s earlier expenses (at least 5), and scheduled payments aren\'t counted. “Ignore” hides the alert so it doesn\'t come back.', // not in en.ts
  '(الدخل عدا استلام الجمعيات − المصروفات عدا أقساط الجمعيات) ÷ الدخل عدا استلام الجمعيات': '(Income without association collections − expenses without association installments) ÷ income without association collections',
  '(الدخل − كل المصروفات) ÷ الدخل — كما في التقرير الشهري': '(income − all expenses) ÷ income — as in the monthly report',
  '1. البيانات': '1. Data',
  '2. الفترة': '2. Period',
  '3. الصيغة': '3. Formula',
  '= المتبقي المتوقع': '= Expected remaining',
  '= المتبقي من المستلم': '= Remaining of received',
  'Excel وCSV وPDF للمشاركة': 'Excel, CSV and PDF to share', // not in en.ts
  '{0} التزام': '{0} commitments',
  '{0} تصنيف بميزانية': '{0} categories with a budget', // not in en.ts
  '{0} خصم': '{0} deductions',
  '{0} خصم/التزام · {1}': '{0} deductions/commitments · {1}',
  '{0} دخل · {1} مصروف': '{0} income · {1} expenses',
  '{0} شهر به عمليات': '{0} months with transactions',
  '{0} فقط': '{0} only',
  '{0} قريبة من الحد': '{0} near the limit', // not in en.ts
  '{0} من {1}': '{0} of {1}',
  '{0} مواعيد': '{0} events',
  '{0} موعد متأخر في هذه الفترة': '{0} overdue in this period',
  '{0} موعد متأخر قبل هذه الفترة': '{0} overdue before this period',
  '{0}% من الصافي': '{0}% of the net',
  '{0}% من المرتب': '{0}% of the salary',
  '{0}% من المصروفات': '{0}% of expenses',
  'آخر قبض في الخطة': 'Last payday in the plan',
  'آخر موعد {0}': 'Deadline {0}',
  'أحسنت! تم تسجيل مراجعة الشهر': 'Well done! The month\'s review was recorded',
  'أدخل المبلغ المتوقع': 'Enter the expected amount',
  'أدخل النسبة': 'Enter the rate',
  'أدخل مبلغاً صحيحاً': 'Enter a valid amount',
  'أرصدة المحافظ − الديون − مديونية البطاقات': 'Wallet balances − debts − card debt',
  'أسبوعياً': 'Weekly',
  'أصبحت ضمن الخطة': 'Now in the plan',
  'أصل': 'Principal',
  'أصل مشتريات التقسيط': 'Installment purchase principal',
  'أضف الإيجار، الادخار، أقساط القروض… وحدد من أي قبض تُخصم. لا يتغير أي رصيد حتى تؤكد الدفع.': 'Add rent, savings, loan installments… and choose which payday they\'re deducted from. No balance changes until you confirm the payment.',
  'أضف معاملة متكررة': 'Add a recurring transaction',
  'أضف مكالمة أو اجتماعاً أو متابعة مشروع أو أي مهمة شخصية لتظهر في التقويم وتصلك تذكيراتها.': 'Add a call, a meeting, a project follow-up or any personal task to see it in the calendar and get its reminders.',
  'أعلى تصنيف صرفاً': 'Top spending category',
  'أعلى من المتوقع': 'Higher than expected',
  'أقساط الأصول المتبقية': 'Asset installments left',
  'أقساط الأصول والعقارات': 'Asset and property installments',
  'أقساط الجمعيات': 'Association installments',
  'أقساط القروض': 'Loan installments',
  'أقساط سُددت من خارج التطبيق (بلا مصدر نقدي مسجل)': 'Installments paid outside the app (no recorded cash source)',
  'أقساط متبقية في الجمعيات النشطة': 'Remaining installments in active associations',
  'أقل من المتوقع': 'Lower than expected',
  'أنهيت مراجعة الشهر': 'I finished the month\'s review',
  'أول موعد قبض متوقع': 'First expected payday',
  'أيام العطلة': 'Holidays',
  'أُعيد فتح المهمة': 'Task reopened',
  'إجمالي {0}': 'Total {0}',
  'إجمالي الأصول': 'Total assets',
  'إجمالي الأصول − إجمالي الالتزامات': 'Total assets − total liabilities',
  'إجمالي الالتزامات': 'Total liabilities',
  'إجمالي الدخل': 'Total income',
  'إجمالي العمليات': 'Total transactions',
  'إجمالي الفعلي': 'Total actual',
  'إجمالي المتبقي': 'Total remaining',
  'إجمالي المصروفات': 'Total expenses',
  'إجمالي المصروفات ÷ {0} يوم': 'Total expenses ÷ {0} days',
  'إجمالي الميزانية': 'Total budget',
  'إجمالي مديونية البطاقات': 'Total credit card debt',
  'إحصائيات رئيسية': 'Key statistics',
  'إدارتها': 'Manage them',
  'إزالة ميزانية الشهر': 'Remove the month\'s budget',
  'إشعار قبلها بيوم وفي يومها، ومرة إذا تأخرت.': 'A notification the day before and on the day, and once if it\'s overdue.',
  'إضافة خصم': 'Add a deduction',
  'إضافة موعد': 'Add a date',
  'إعادة فتح المهمة': 'Reopen task',
  'إكمال المهمة': 'Complete task',
  'إكمال الموعد أو إلغاؤه يضيف الموعد التالي تلقائياً': 'Completing or cancelling an occurrence adds the next one automatically',
  'إلغاء التأجيل': 'Undo postpone',
  'إلغاء الدفع': 'Cancel the payment',
  'إلغاء المهمة': 'Cancel task',
  'إنشاء وتنزيل': 'Create and download',
  'إيقاف': 'Pause',
  'اتأجل «{0}» للقبض التالي': '“{0}” moved to the next payday',
  'اتركه فارغاً لإزالة الخطة (لا يوجد خطة)': 'Leave empty to remove the plan (no plan)',
  'اتركه فارغاً لإزالة ميزانية هذا الشهر': 'Leave empty to remove this month\'s budget',
  'اتركه فارغاً لإلغاء الميزانية الافتراضية': 'Leave empty to remove the default budget',
  'اجتماع': 'Meeting',
  'اختر الدين': 'Choose the debt',
  'اختر المحفظة المحوَّل إليها': 'Choose the destination wallet',
  'اختر المصدر': 'Choose the source', // not in en.ts
  'اختر الوقت': 'Choose a time', // not in en.ts
  'اختر اليوم': 'Choose the day',
  'اختر تاريخاً': 'Choose a date', // not in en.ts
  'اختر تصنيف المصروف': 'Choose the expense category',
  'اختر يوماً': 'Choose a day',
  'اختيارات سريعة': 'Quick picks',
  'اربطه لو كان له معاملة متكررة، حتى لا يُحسب مرتين.': 'Link it if it has a recurring transaction, so it isn\'t counted twice.',
  'استحقاق شهادة': 'Certificate maturity',
  'استرداد شهادات': 'Certificate redemptions',
  'استعادة الجدول': 'Restore the schedule',
  'استلام الجمعيات': 'Association payouts',
  'استلام جزئي': 'Partial receipt',
  'استهلاك': 'Consumption',
  'اضغط على شهر لترى أرقامه': 'Tap a month to see its figures', // not in en.ts
  'اضغط لوضع ميزانية': 'Tap to set a budget', // not in en.ts
  'الأصول والممتلكات': 'Assets & Properties',
  'الأموال': 'Money',
  'الأولوية': 'Priority',
  'الأولوية: {0}': 'Priority: {0}',
  'الإيجار والاشتراكات والادخار الشهري تظهر هنا تلقائياً عند إضافتها كمعاملات متكررة.': 'Rent, subscriptions and monthly savings appear here automatically when you add them as recurring transactions.',
  'الاستثمار': 'Investment',
  'الاستثمارات (ذهب وشهادات)': 'Investments (gold and certificates)',
  'الاستخدام = الفعلي ÷ الميزانية. من 80% حتى 100% «قريب من الحد»، وأكثر من 100% «تجاوز الميزانية». عند ميزانية = صفر لا تُحسب نسبة الاستخدام.': 'Usage = actual ÷ budget. From 80% to 100% is “near the limit”, and over 100% is “over budget”. With a budget of zero no usage percentage is calculated.',
  'الاستخدام {0}': 'Usage {0}', // not in en.ts
  'الاستخدام الكلي': 'Total usage',
  'الاستهلاك = المصروفات العادية + أصل مشتريات التقسيط (في تاريخ الشراء). لا تدخل أقساط الجمعيات (ادخار يعود عند الاستلام) ولا فوائد التقسيط ورسومه ولا فوائد الديون ولا الرسوم ولا المصروفات غير المصنّفة. أصل الديون والتحويلات والاستثمارات ليست مصروفات أصلاً. خطة تقسيط ملغاة لا يبقى لها مصروف.': 'Consumption = ordinary expenses + installment purchase principal (on the purchase date). Association contributions (saving returned by the payout), installment interest and fees, debt interest, fees and unclassified expenses are left out. Debt principal, transfers and investments are never expenses. A cancelled installment plan leaves no expense.',
  'الاستهلاك الفعلي': 'Actual consumption',
  'الالتزامات المالية المدفوعة': 'Financial obligations paid',
  'التخطيط والتقارير': 'Planning & reports', // not in en.ts
  'التدفق النقدي الحقيقي': 'True cash flow',
  'التزامات قبل القبض التالي': 'Commitments before the next payday',
  'التزامات مستحقة قبل القبض التالي': 'Commitments due before the next payday',
  'التشغيل': 'Operating',
  'التصنيفات ومصادر الدخل': 'Categories and income sources',
  'التقارير': 'Reports',
  'التقويم': 'Calendar', // not in en.ts
  'التمويل': 'Financing',
  'الحالة السنوية': 'Annual status',
  'الخصومات المخططة': 'Planned deductions',
  'الخصومات والالتزامات المخططة أكبر من المرتب المتوقع لهذا القبض.': 'The planned deductions and commitments are larger than the expected salary for this payday.',
  'الخطة (تقديرية)': 'Plan (estimate)',
  'الخطة الحالية تفترض قبضاً يومي 1 و 16 بنصف الدخل المتوقع لكل منهما. اضبط جدول مرتبك الفعلي — شهري، أسبوعي، كل أسبوعين أو مواعيد مخصصة.': 'The current plan assumes paydays on the 1st and 16th with half the expected income each. Set your actual salary schedule — monthly, weekly, every two weeks or custom dates.',
  'الدخل الفعلي {0}': 'Actual income {0}',
  'الدخل الفعلي حتى الآن (من عمليات الدخل المسجلة)': 'Actual income so far (from the income recorded)', // not in en.ts
  'الدخل المتوقع': 'Expected income',
  'الدخل المتوقع {0}': 'Expected income {0}',
  'الدخل المتوقع لكل شهر': 'Expected income per month',
  'الدخل المتوقع لكل شهر مقابل الفعلي': 'Expected income each month vs actual', // not in en.ts
  'الدخل المتوقع — {0} {1}': 'Expected income — {0} {1}',
  'الدخل مقابل المصروفات والصافي': 'Income vs expenses and net',
  'الدخل − المصروفات': 'Income − expenses',
  'الديون + مديونية البطاقات': 'Debts + card debt',
  'الديون + مديونية البطاقات + أقساط الأصول': 'Debts + card debt + asset installments',
  'الذهب + الفضة + الشهادات القائمة + البورصة + سحابات الادخار': 'Gold + silver + outstanding certificates + stocks + savings clouds',
  'السنة كاملة': 'Whole year',
  'السيولة المتاحة': 'Available liquidity',
  'الشهادات وعوائدها': 'Certificates and their returns',
  'الشهر الماضي': 'Last month',
  'الشهر المحدد': 'Selected month',
  'الشهري والسنوي والمالي الدقيق وصافي السيولة': 'Monthly, annual, precise and net liquidity', // not in en.ts
  'الشهور': 'Months',
  'الشهور التي ليس لها خطة فقط': 'Only months without a plan',
  'الصافي = الدخل − المصروفات': 'Net = income − expenses',
  'الصافي ÷ الدخل': 'Net ÷ income',
  'الصرف الفعلي': 'Actual spending',
  'العام الماضي': 'Last year',
  'العدد: {0}': 'Count: {0}', // not in en.ts
  'العنوان': 'Title',
  'الفترة تنطبق على العمليات المؤرخة. المحافظ والتصنيفات والمركز المالي تُصدَّر كما هي اليوم.': 'The period applies to dated transactions. Wallets, categories and the financial position are exported as they are today.',
  'الفرق': 'Difference',
  'الفرق (الفعلي − المتوقع)': 'Difference (actual − expected)',
  'الفعلي': 'Actual',
  'الفعلي (عمليات مسجلة)': 'Actual (recorded transactions)',
  'القادمة': 'Upcoming',
  'القبض بعد ذلك': 'The payday after',
  'القيم الحالية اليوم وليست في نهاية الشهر المحدد — لا تتوفر أرصدة تاريخية': 'Today\'s values, not the selected month\'s end — historical balances aren\'t available',
  'المبلغ التقريبي (اختياري)': 'Approximate amount (optional)',
  'المبلغ المتوقع': 'Expected amount',
  'المبلغ المتوقع كل مرة': 'Expected amount each time',
  'المبلغ المدفوع': 'Amount paid',
  'المبلغ المستحق على البطاقات الائتمانية': 'Amount owed on credit cards',
  'المبلغ المستلم': 'Amount received',
  'المتأخرة': 'Overdue',
  'المتبقي المتوقع': 'Expected remaining',
  'المتبقي المتوقع للشهر': 'Expected remaining for the month',
  'المتبقي في الجمعيات': 'Remaining in associations',
  'المتوقع': 'Expected',
  'المتوقع {0}': 'Expected {0}',
  'المحافظ + السلف + الاستثمارات + الأصول': 'Wallets + loans + investments + assets',
  'المحافظ والحسابات': 'Wallets and accounts',
  'المحافظ والحسابات النشطة — بدون البطاقات الائتمانية': 'Active wallets and accounts — credit cards left out',
  'المحفظة التي يصلها المرتب': 'Wallet the salary arrives in',
  'المحقق {0}%': 'Realized {0}%',
  'المرتب': 'Salary',
  'المرتب المتوقع': 'Expected salary',
  'المستلم': 'Received',
  'المستلم هذا الشهر': 'Received this month',
  'المصروف الفعلي في {0}': 'Actual spending in {0}', // not in en.ts
  'المصروفات حسب طبيعتها (أساس الاستحقاق)': 'Expenses by nature (accrual basis)',
  'المصروفات والالتزامات المتوقعة': 'Expected expenses and obligations',
  'المطابقة مع حركات المحافظ:': 'Reconciliation with wallet movements:',
  'المعاملات (دخل ومصروفات)': 'Transactions (income and expenses)',
  'المعاملات المتكررة في الخطة': 'Recurring transactions in the plan',
  'المعاملة المتكررة': 'Recurring transaction',
  'المكتملة': 'Completed',
  'الملف جاهز': 'The file is ready', // not in en.ts
  'الملفات تُنشأ على الخادم من بياناتك أنت فقط، ولا تحتوي على كلمات مرور أو بيانات دخول. ملفات CSV بترميز UTF-8 لتظهر العربية صحيحة في Excel.': 'Files are created on the server from your own data only, and contain no passwords or sign-in details. CSV files are UTF-8 encoded so Arabic shows correctly in Excel.',
  'المناسبات الكبرى': 'Life events',
  'المنتهية': 'Done',
  'المهام': 'Tasks',
  'المهمة «{0}» {1}': 'The task “{0}” is {1}', // not in en.ts
  'المهمة قيد التنفيذ': 'Task in progress',
  'المواعيد': 'Dates',
  'الموعد المتوقع': 'Expected date',
  'الموعد النهائي (اختياري)': 'Deadline (optional)',
  'الموعد النهائي لا يسبق تاريخ المهمة': 'The deadline can\'t be before the task\'s date',
  'الميزانية · لهذا الشهر': 'Budget · this month', // not in en.ts
  'الميزانية الشهرية': 'Monthly budget',
  'الميزانية الشهرية الافتراضية للتصنيف — تُطبق على كل شهر ليس له ميزانية خاصة.': 'The category\'s default monthly budget — applies to every month without its own budget.',
  'النسخة التجريبية لا تعرض أرقام تخطيط مخترعة.': 'The demo version shows no invented planning figures.', // not in en.ts
  'الوصف': 'Description',
  'الوقت (اختياري)': 'Time (optional)',
  'اليوم {0}': 'Day {0}',
  'اليوم، من التقرير الشهري — لا تتوفر قيم تاريخية': 'Today, from the monthly report — no historical values are available',
  'اليوم…': 'Day…',
  'بالقيمة الحالية حيث يوجد سعر، وإلا بسعر الشراء': 'At current value where there\'s a price, otherwise at the purchase price',
  'بدء التنفيذ': 'Start',
  'بدءاً من': 'Starting from',
  'بدون ربط': 'Not linked',
  'بدون ميزانية': 'No budget',
  'بطاقة ائتمان': 'Credit card',
  'بعد {0} {1}': 'After {0} {1}',
  'بعد يومين': 'In two days',
  'بيع ذهب وفضة': 'Gold and silver sales',
  'تأجيل': 'Postpone',
  'تأكيد استلام المرتب': 'Confirm the salary was received',
  'تأكيد الاستلام': 'Confirm the receipt',
  'تأكيد الدفع': 'Confirm the payment',
  'تاريخ الاستلام': 'Receipt date',
  'تاريخ الدفع': 'Payment date',
  'تاريخ النهاية قبل البداية': 'The end date is before the start',
  'تجاوزت الميزانية': 'You exceeded the budget',
  'تحدد المبلغ الفعلي لكل قبض من الخطة.': 'You set the actual amount of each payday from the plan.',
  'تحقق من جدول المرتب وأول موعد قبض متوقع.': 'Check the salary schedule and the first expected payday.',
  'تحويل {0} ← {1}': 'Transfer {0} ← {1}',
  'تحويل إلى محفظة': 'Transfer to a wallet',
  'تحويل متكرر': 'Recurring transfer',
  'تحويلات بين محافظك (مستبعدة)': 'Transfers between your wallets (excluded)',
  'تخصيص فقط — بدون عملية مالية': 'Allocation only — no financial transaction',
  'تخطيط الدخل': 'Income planning',
  'تذكير': 'Reminder',
  'تسجيل': 'Record',
  'تسجيل الاستلام': 'Record the receipt',
  'تسجيل الباقي': 'Record the rest',
  'تسجيل باقي المرتب': 'Record the rest of the salary',
  'تسجيل جزء آخر من المرتب': 'Record another part of the salary',
  'تصدير CSV / Excel': 'Export CSV / Excel',
  'تصدير البيانات': 'Export data',
  'تصدير سريع': 'Quick export',
  'تصدير كل البيانات (Excel)': 'Export all data (Excel)',
  'تطبيق الميزانية على': 'Apply the budget to',
  'تطبيق على {0} شهر': 'Apply to {0} months',
  'تظهر هنا تلقائياً أقساط الجمعيات والقروض، وعوائد الشهادات، والمعاملات المتكررة، ومواعيد سداد البطاقات والديون، والمرتب، ومواعيد المناسبات الكبرى — من سجلاتك نفسها.': 'Association and loan installments, certificate returns, recurring transactions, card and debt due dates, salary and life event dates show up here on their own — from your own records.',
  'تعبئة الدخل المتوقع — {0}': 'Fill in expected income — {0}',
  'تعبئة عدة شهور': 'Fill in several months',
  'تعديل {0}': 'Edit {0}',
  'تعديل الخصم': 'Edit the deduction',
  'تعديل المهمة': 'Edit task',
  'تعديل الموعد/المبلغ': 'Edit the date/amount',
  'تعديل ميزانية {0}': 'Edit the {0} budget',
  'تعديل هذا القبض فقط': 'Edit this payday only',
  'تعذر تسجيله': 'Couldn\'t record it',
  'تعذر تنفيذ العملية: {0}': 'Couldn\'t do that: {0}', // not in en.ts
  'تعذر حفظ الملف على الجهاز: {0}': 'Couldn\'t keep the file on the phone: {0}', // not in en.ts
  'تفعيل': 'Turn on',
  'تقديري — بعض المبالغ غير محددة': 'Estimated — some amounts aren\'t set',
  'تقديري، قبل أي مصروفات أخرى': 'Estimated, before any other expenses',
  'تقديرية: توجد مصروفات غير مصنّفة': 'Estimate: some expenses are unclassified',
  'تقرير الاستهلاك': 'Consumption report',
  'تقرير مالي جاهز للطباعة والمشاركة': 'A financial report ready to print and share',
  'تقرير هذا الشهر (PDF)': 'This month\'s report (PDF)',
  'تكلفة التمويل والرسوم': 'Financing costs and fees',
  'تم': 'Done',
  'تم إكمال المهمة': 'Task completed',
  'تم إلغاء الدفع': 'The payment was cancelled',
  'تم إلغاء المهمة': 'Task cancelled',
  'تم إيقاف الخصم': 'The deduction was paused',
  'تم الاستلام': 'Received',
  'تم الحفظ في {0}': 'Saved to {0}', // not in en.ts
  'تم تحديد الدخل المتوقع لـ {0} شهر': 'Expected income was set for {0} months',
  'تم تخطيه': 'Skipped',
  'تم تسجيل استلام المرتب': 'Receiving the salary was recorded',
  'تم تسجيل الدفع': 'The payment was recorded',
  'تم تسجيل العملية': 'The transaction was recorded',
  'تم تفعيل الخصم': 'The deduction was turned on',
  'تم حذف الخصم': 'The deduction was deleted',
  'تم حذف المهمة': 'Task deleted',
  'تم حفظ الخصم': 'The deduction was saved',
  'تم حفظ الدخل المتوقع': 'Expected income was saved',
  'تم حفظ المبلغ': 'The amount was saved',
  'تم حفظ المهمة': 'Task saved',
  'تم حفظ الميزانية': 'The budget was saved',
  'تم حفظ جدول المرتب': 'The salary schedule was saved',
  'تم حفظ موعد القبض': 'The payday was saved',
  'تم ربط الدخل بموعد القبض': 'The income was linked to the payday',
  'تم فك الربط — الدخل ما زال مسجلاً': 'Unlinked — the income is still recorded',
  'تمت إزالة ميزانية الشهر': 'The month\'s budget was removed', // not in en.ts
  'تمت إضافة الخصم': 'The deduction was added',
  'تمت إضافة المهمة': 'Task added',
  'تمت مراجعة الشهر': 'The month was reviewed',
  'تمويل السحابات': 'Cloud funding',
  'تمويل محافظ الأسهم': 'Stock portfolio funding',
  'تُحدد عند الاستلام': 'Set on receipt',
  'تُحدد عند الدفع': 'Set on payment',
  'جارٍ التحميل…': 'Loading…',
  'جارٍ تجهيز الملف على الخادم…': 'Preparing the file on the server…',
  'جدول المرتب': 'Salary schedule',
  'جدول المرتب والخصومات وخطة كل قبض': 'Salary schedule, deductions and each payday\'s plan', // not in en.ts
  'جمعية': 'Association',
  'حتى تاريخ (اختياري)': 'Until (optional)',
  'حد لكل تصنيف مقابل ما صرفته': 'A limit per category vs what you spent', // not in en.ts
  'حدد الدخل المتوقع لكل شهر. الدخل الفعلي يُحسب دائماً من عمليات الدخل المسجلة، والفرق = الفعلي − المتوقع.': 'Set the expected income for each month. Actual income is always calculated from the recorded income transactions, and the difference = actual − expected.',
  'حدد الدخل المتوقع للشهر': 'Set the month\'s expected income',
  'حدد المبلغ': 'Set the amount',
  'حدّد ميزانية للتصنيفات من صفحة الميزانية الشهرية.': 'Set budgets for categories from the monthly budget page.',
  'حذف «{0}»؟ المهمة متكررة: يتوقف تكرارها بحذف هذا الموعد، والمواعيد المكتملة تبقى في السجل.': 'Delete “{0}”? It repeats: deleting this occurrence ends the series, and completed occurrences stay in the history.',
  'حذف «{0}»؟ لا يمكن التراجع.': 'Delete “{0}”? This can\'t be undone.',
  'حذف الخصم': 'Delete the deduction',
  'حذف المهمة': 'Delete task',
  'حذف الموعد {0}': 'Delete the date {0}',
  'حركات دفاتر البطاقات (ليست نقداً)': 'Card ledger movements (not cash)',
  'حسب المعاملة المتكررة': 'By recurring transaction',
  'حصتك من آخر قيمة تقديرية للأصول المملوكة': 'Your share of the latest estimated value of owned assets',
  'حفظ الجدول': 'Save the schedule',
  'حفظ في التنزيلات': 'Save to Downloads', // not in en.ts
  'حفظ في الملفات': 'Save to Files', // the iPhone's label for the same button
  'حوالي {0}': 'About {0}',
  'خصم جديد': 'New deduction',
  'خصم جديد من القبض': 'New payday deduction',
  'خصومات القبض': 'Payday deductions',
  'خطة القبض': 'Payday plan',
  'دخل متكرر': 'Recurring income',
  'دخل متوقع': 'Expected income',
  'دفع': 'Payment',
  'دفع «{0}»': 'Pay “{0}”',
  'دفعة أو التزام مالي': 'Payment or financial obligation',
  'دفعة فريلانس': 'Freelance payment',
  'دفعة مخططة لمناسبة': 'Planned event payment',
  'ديون لسه عليا': 'Debts I still owe',
  'ديون مستلمة': 'Debts received',
  'ربط': 'Link',
  'ربط بمعاملة متكررة (اختياري)': 'Link to a recurring transaction (optional)',
  'رجع «{0}» لموعده': '“{0}” is back on its own date',
  'رسوم أخرى على المصروفات': 'Other fees on expenses',
  'رسوم الديون': 'Debt fees',
  'رسوم المحافظ على المصروفات': 'Wallet fees on expenses',
  'رسوم بيع الذهب مخصومة من حصيلة البيع وليست مصروفاً؛ تظهر هنا فقط ولا تُخصم مرتين.': 'Gold sale fees are deducted from the sale proceeds, not an expense; they show here only and are never deducted twice.',
  'رسوم مدفوعة': 'Fees paid',
  'رصيد دائن على البطاقات': 'Credit balance on cards',
  'ستُحذف العملية المسجلة لهذا الخصم ويعود رصيد المحفظة كما كان.': 'The transaction recorded for this deduction will be deleted and the wallet balance returns to what it was.',
  'سجلت هذا المرتب كدخل من قبل؟ اربطه بدلاً من تسجيله مرتين.': 'Did you record this salary as income before? Link it instead of recording it twice.',
  'سجّل دخلاً أو مصروفاً أو اختر سنة أخرى.': 'Record income or an expense, or choose another year.',
  'سحب من السحابات': 'Cloud withdrawals',
  'سحب من محافظ الأسهم': 'Stock portfolio withdrawals',
  'سحب نقدي من البطاقات': 'Card cash advances',
  'سداد أصل الديون': 'Debt principal repayments',
  'سداد البطاقات': 'Card repayments',
  'سداد بطاقة': 'Card payment',
  'سلف مستردة': 'Loans repaid to you',
  'سلف مقدّمة': 'Loans given',
  'سيعود الخصم غير مدفوع.': 'The deduction will go back to unpaid.',
  'سيُحذف «{0}» من الخطة. المصروفات والتحويلات التي سُجلت له تبقى كما هي.': '“{0}” will be removed from the plan. The expenses and transfers recorded for it stay as they are.',
  'شراء ذهب وفضة': 'Gold and silver purchases',
  'شراء شهادات': 'Certificate purchases',
  'شهادة': 'Certificate',
  'شهرياً': 'Monthly',
  'صافي التدفق النقدي': 'Net cash flow',
  'صافي المركز المالي': 'Net financial position',
  'صافي حركات الاستثمار': 'Net investment movements',
  'ضبط الجدول': 'Set the schedule',
  'ضبط جدول المرتب': 'Set the salary schedule',
  'ضع حداً شهرياً لكل تصنيف تهتم به، وتابع ما صرفته منه هنا مع تنبيه عند 25% و50% و75% و100%. يمكنك جعل الحد ثابتاً لكل شهر أو لهذا الشهر فقط.': 'Set a monthly limit for each category you care about and follow what you\'ve spent of it here, with an alert at 25%, 50%, 75% and 100%. A limit can apply every month or to this month only.',
  'ضع ميزانية لـ «{0}»': 'Set a budget for “{0}”',
  'طبيعي': 'Normal',
  'عائد شهادة': 'Certificate return',
  'عالية': 'High',
  'عند الدفع': 'On payment',
  'غداً': 'Tomorrow',
  'غير متاح على هذا الجهاز': 'Not available on this device', // not in en.ts
  'غير محسوب': 'Not counted',
  'غير مصنّف': 'Unclassified',
  'غير نشط': 'Inactive',
  'غيّر نوع الموعد أو المحفظة أو الحالة، أو انتقل إلى فترة أخرى.': 'Change the kind of event, the wallet or the status, or move to another period.',
  'فتح': 'Open',
  'فترة مخصصة': 'Custom period',
  'فك الربط': 'Unlink', // not in en.ts
  'فك الربط (يبقى الدخل مسجلاً)': 'Unlink (the income stays recorded)',
  'فك ربط هذا الدخل': 'Unlink this income',
  'فوائد التقسيط': 'Installment interest',
  'فوائد الديون': 'Debt interest',
  'فوائد تقسيط البطاقات': 'Card installment interest',
  'فوائد ورسوم الديون': 'Debt interest and fees',
  'في العطلات': 'On holidays',
  'في نفس اليوم دائماً': 'Always on the same day',
  'في يوم محدد من الشهر': 'On a specific day of the month',
  'قائمة': 'Agenda',
  'قبض {0} — يُسجَّل كدخل عادي في المحفظة التي تختارها.': 'Payday {0} — recorded as ordinary income in the wallet you choose.',
  'قد يكون مكرراً مع خصم «{0}» — اربطهما حتى لا يُحسب مرتين.': 'It may duplicate the “{0}” deduction — link them so it isn\'t counted twice.',
  'قرض أو دين': 'Loan or debt',
  'قريباً': 'Soon',
  'قسط جمعية': 'Association installment',
  'قسط قرض': 'Loan installment',
  'قيد التنفيذ': 'In progress',
  'قيمة الاستثمارات': 'Investments\' value',
  'كالسنة السابقة': 'Same as the previous year',
  'كالشهر السابق': 'Same as the previous month',
  'كل {0} أشهر': 'Every {0} months',
  'كل أسبوع': 'Every week',
  'كل أسبوعين يوم {0}': 'Every two weeks on {0}',
  'كل الأرقام المخططة تقديرية ولا تغيّر أي رصيد. المرتب يُحسب مستلماً فقط عند تسجيله أو ربطه بدخل، والخصم يُحسب مدفوعاً فقط عند تسجيل عمليته. المعاملة المتكررة المرتبطة بخصم تُحسب مرة واحدة.': 'All planned figures are estimates and don\'t change any balance. The salary counts as received only when it\'s recorded or linked to income, and a deduction counts as paid only when its transaction is recorded. A recurring transaction linked to a deduction is counted once.',
  'كل البيانات': 'All data',
  'كل الشهور': 'All months',
  'كل الفترات': 'All periods',
  'كل رقم في هذا التقرير محسوب على الخادم من نفس بيانات لوحة التحكم، فلا يختلف عنها.': 'Every figure in this report is computed on the server from the dashboard\'s own data, so the two never differ.', // not in en.ts
  'كل سنة': 'Every year',
  'كل شهر': 'Every month',
  'كل شهرين': 'Every two months',
  'كل شهور السنة (استبدال الموجود)': 'All months of the year (replace existing)',
  'كل قسط من القبض السابق لاستحقاقه': 'Each installment from the payday before it\'s due',
  'كل ملفات CSV (ZIP)': 'All CSV files (ZIP)',
  'كل مواعيدك المالية ومهامك': 'All your money dates and tasks', // not in en.ts
  'كلها من أول قبض في الشهر': 'All from the first payday of the month',
  'كم مرة يصلك المرتب؟': 'How often do you get your salary?',
  'لا توجد تصنيفات بهذه الحالة': 'No categories with this status', // not in en.ts
  'لا توجد حركات في هذه الفترة': 'No movements in this period',
  'لا توجد خصومات بعد': 'No deductions yet',
  'لا توجد خصومات على هذا القبض.': 'No deductions on this payday.',
  'لا توجد سجلات': 'No records',
  'لا توجد شهور مطابقة': 'No matching months',
  'لا توجد مصروفات أو تحويلات متكررة': 'No recurring expenses or transfers',
  'لا توجد معاملات متكررة أو أقساط مستحقة في هذه الفترة.': 'No recurring transactions or installments due in this period.',
  'لا توجد مهام قادمة': 'No upcoming tasks',
  'لا توجد مهام متأخرة': 'No overdue tasks',
  'لا توجد مهام مكتملة بعد': 'No completed tasks yet',
  'لا توجد ميزانية لهذا الشهر': 'No budget for this month',
  'لا توجد ميزانية محددة': 'No budget set',
  'لا تُحسب في الخطة': 'Not counted in the plan',
  'لا خصومات': 'No deductions',
  'لا مواعيد في هذا اليوم.': 'Nothing on this day.',
  'لا مواعيد مالية في هذه الفترة': 'No money dates in this period',
  'لا مواعيد مطابقة': 'No matching events',
  'لا مواعيد.': 'Nothing.',
  'لا يمكن أن تكون كل الأيام عطلة': 'All days can\'t be holidays',
  'لا يمكن تكرار نفس اليوم': 'The same day can\'t be repeated',
  'لا يوجد تطبيق على الموبايل يفتح هذا النوع من الملفات — شاركه أو احفظه': 'No app on this phone opens this kind of file — share it or save it', // not in en.ts
  'لا يوجد خطة': 'No plan',
  'لا يوجد دخل هذا الشهر': 'No income this month',
  'لا يوجد قبض متوقع في هذا الشهر': 'No payday expected this month',
  'لا يوجد قبض متوقع قريباً': 'No payday expected soon',
  'لا يوجد مبلغ متوقع لهذا القبض.': 'No expected amount for this payday.',
  'لا يُتوقع أي مرتب قبل هذا التاريخ.': 'No salary is expected before this date.',
  'لقبض {0} فقط.': 'For payday {0} only.',
  'للتصنيفات التي لها ميزانية': 'For categories with a budget',
  'لم تضع ميزانية لـ {0} بعد': 'No budget set for {0} yet',
  'لم يتجاوز أي تصنيف ميزانيته هذا الشهر.': 'No category exceeded its budget this month.',
  'لم يصل بعد': 'Not received yet',
  'لم يُدفع بعد': 'Not paid yet',
  'لم يُسجَّل': 'Not recorded',
  'لن تُحسب في الخطة': 'Won\'t be counted in the plan',
  'مؤجلة لقبض لاحق — غير محسوبة في هذا القبض': 'Postponed to a later payday — not counted on this one',
  'مؤرشف': 'Archived',
  'ما أنفقته فعلاً حسب التصنيف؛ أصل التقسيط في تاريخ الشراء، والفوائد والرسوم منفصلة.': 'What you actually spent by category; installment principal on the purchase date, interest and fees separate.',
  'ما تبقى من ثمن الأصول المشتراة بالتقسيط': 'What is left of the price of assets bought in installments',
  'مالي دقيق': 'Precise', // not in en.ts
  'مبالغ زائدة دفعتها للبطاقات — مستحقة لك': 'Overpayments on your cards — owed back to you',
  'مبالغ عليك للآخرين': 'Amounts you owe others',
  'مبالغ لك عند الآخرين': 'Amounts others owe you',
  'مبلغ «{0}»': 'Amount of “{0}”',
  'مبلغ الميزانية': 'Budget amount',
  'مبلغ تخطط لخصمه من المرتب. لا يُسجَّل أي شيء ولا يتغير رصيد إلا عندما تؤكد الدفع.': 'An amount you plan to deduct from the salary. Nothing is recorded and no balance changes until you confirm the payment.',
  'مبلغ متغير كل مرة': 'A varying amount each time',
  'مبلغ محدد لكل قبض': 'A specific amount for each payday',
  'مبلغ معدَّل لهذا القبض': 'Adjusted amount for this payday',
  'متأخرة': 'Overdue',
  'متابعة مشروع': 'Project follow-up',
  'متبقٍ {0}': '{0} left',
  'متكررة': 'Recurring',
  'متوسط الصرف اليومي': 'Average daily spending',
  'متوسطة': 'Medium',
  'متوقع': 'Expected',
  'متوقفة': 'Paused',
  'متى يصلك المرتب وكم يصلك في كل مرة. تغيير الجدول لا يغيّر أي مرتب أو عملية سُجّلت من قبل.': 'When your salary arrives and how much each time. Changing the schedule doesn\'t change any salary or transaction recorded before.',
  'متى يُخصم؟': 'When is it deducted?',
  'مثال: اتصل بالمحاسب بخصوص الإقرار': 'E.g. call the accountant about the tax return',
  'مثال: الإيجار، الادخار': 'Example: rent, savings',
  'مثلاً لو وافق عطلة رسمية.': 'For example if it falls on a public holiday.',
  'مجدول': 'Scheduled',
  'مجدولة': 'Scheduled',
  'محافظ النقد فقط: التحويل بين محافظك لا يُحتسب، وشراء البطاقة يظهر عند سدادها.': 'Cash wallets only: transfers between your wallets don\'t count, and a card purchase shows when you repay it.',
  'مخطط': 'Planned',
  'مخطط خصمه هذا الشهر': 'Planned to deduct this month',
  'مدفوعات الاستهلاك': 'Consumption payments',
  'مرة في الشهر': 'Once a month',
  'مرة واحدة': 'Once',
  'مرة واحدة · {0}': 'Once · {0}',
  'مرتب {0}': 'Salary {0}',
  'مرتبطة بخصم «{0}» — تُحسب مرة واحدة': 'Linked to the “{0}” deduction — counted once',
  'مرتبطة بـ (اختياري)': 'Linked to (optional)',
  'مرتين في الشهر': 'Twice a month',
  'مستبعد من الاستهلاك:': 'Excluded from consumption:',
  'مستحق {0} · {1}': 'Due {0} · {1}',
  'مشاركة': 'Participation',
  'مشاركة الملف': 'Share the file', // not in en.ts
  'مشوار': 'Errand',
  'مصاريف التقسيط': 'Installment fees',
  'مصاريف بيع الذهب والفضة': 'Gold and silver sale fees',
  'مصاريف تقسيط البطاقات': 'Card installment fees',
  'مصدر المبلغ المتوقع': 'Source of the expected amount',
  'مصروف {0} من {1}': 'Expense {0} of {1}',
  'مصروف أو التزام': 'Expense or obligation',
  'مصروف متكرر': 'Recurring expense',
  'مصروفات غير مصنّفة': 'Unclassified expenses',
  'مطابق': 'On target',
  'مفعّل — يظهر في الخطة': 'On — appears in the plan',
  'مكالمة': 'Call',
  'مكتملة': 'Completed',
  'ملاحظة': 'Note',
  'ملف لكل نوع (ZIP عند اختيار أكثر من نوع)': 'A file per type (ZIP when more than one type is chosen)',
  'من {0} إلى {1}': 'From {0} to {1}',
  'من {0} حتى ديسمبر': 'From {0} to December',
  'من أول قبض في الشهر': 'From the first payday of the month',
  'من المرتب بعد باقي خصومات نفس القبض.': 'From the salary after the payday\'s other deductions.',
  'من تخطيط الدخل': 'From income planning',
  'من تخطيط الدخل الشهري': 'From monthly income planning',
  'من ثاني قبض في الشهر': 'From the second payday of the month',
  'من جدول سابق': 'from an earlier schedule', // not in en.ts
  'من كل شهر': 'Of every month',
  'من كل قبض': 'From every payday',
  'من مبلغ المرتب (الفعلي بعد استلامه، والمتوقع قبله).': 'Of the salary amount (the actual after it\'s received, and the expected before).',
  'من هذا القبض فقط — ليس إجمالي رصيد محافظك.': 'From this payday only — not your wallets\' total balance.',
  'منخفضة': 'Low',
  'مهمة': 'Task',
  'مهمة جديدة': 'New task',
  'مهمة شخصية': 'Personal task',
  'مواعيد مخصصة': 'Custom dates',
  'موعد استرداد سلفة': 'Loan due back',
  'موعد القبض في العطلة': 'Payday on a holiday',
  'موعد سداد دين': 'Debt due',
  'موعد معدَّل': 'date changed', // not in en.ts
  'موعد مناسبة': 'Event date',
  'موعده في الجدول {0}. باقي المواعيد لا تتغير.': 'Its date in the schedule is {0}. The other dates don\'t change.',
  'موقوف': 'Paused',
  'ميزانية {0}': '{0} budget',
  'ميزانية خاصة بهذا الشهر تتقدم على الميزانية الافتراضية.': 'A budget specific to this month takes priority over the default budget.',
  'نسبة الادخار الحالية': 'Current savings rate',
  'نسبة الادخار المصححة': 'Corrected savings rate',
  'نسبة من المرتب': 'A percentage of the salary',
  'نسبة من صافي المرتب': 'A percentage of the net salary',
  'نقل بين أموالك': 'Moving your own money',
  'نهاية التكرار لا تسبق تاريخ المهمة': 'The repeat end can\'t be before the task\'s date',
  'نوع المبلغ': 'Amount type',
  'هذا الشهر': 'This month',
  'هذا العام': 'This year',
  'هذا دخل مختلف عن الدخل المسجل — سجّله على أي حال.': 'This is different income from the recorded income — record it anyway.',
  'هذه الشاشة تحتاج الاتصال بالخادم': 'This screen needs the server', // not in en.ts
  'ورقة ملخص + ورقة لكل نوع بيانات': 'A summary sheet + a sheet for each data type',
  'يبدأ من': 'Starts from',
  'يتبع مواعيد المعاملة المتكررة ومبلغها، ويُحسب مرة واحدة فقط في الخطة. يُسجَّل الدفع من خلالها.': 'It follows the recurring transaction\'s dates and amount, and is counted only once in the plan. The payment is recorded through it.',
  'يصل إلى': 'Reaches',
  'ينتظر التأكيد': 'Awaiting confirmation',
  'ينتهي في (اختياري)': 'Ends on (optional)',
  'يوم {0}': 'Day {0}',
  'يوم {0} {1}': 'Day {0} {1}',
  'يوم {0}:': 'Day {0}:',
  'يوم العمل التالي': 'The next working day',
  'يوم العمل السابق': 'The previous working day',
  'يوم واحد فقط يمكن أن يكون بعد يوم 28 (حتى لا يتطابق موعدان في الشهور القصيرة)': 'Only one day can be after the 28th (so two dates don\'t coincide in short months)',
  'يومياً': 'Daily',
  'يُحدد كل مرة': 'Set each time',
  'يُخصم من القبض السابق لهذا اليوم.': 'Deducted from the payday before this day.',
  'يُسجَّل تحويل بين المحفظتين (مع رسوم التحويل إن وُجدت).': 'A transfer between the two wallets is recorded (with transfer fees if any).',
  'يُسجَّل سداد على الدين من المحفظة المختارة.': 'A payment on the debt is recorded from the chosen wallet.',
  'يُسجَّل مصروف من المحفظة المختارة.': 'An expense is recorded from the chosen wallet.',
  'يُعلَّم كمدفوع فقط (مبلغ مُجنَّب) — لا تُسجَّل عملية ولا يتغير أي رصيد.': 'Marked as paid only (an amount set aside) — no transaction is recorded and no balance changes.',
  'يُقسم الدخل المتوقع لكل شهر (من صفحة تخطيط الدخل) بالتساوي على مرات القبض في ذلك الشهر.': 'Each month\'s expected income (from the income planning page) is split equally over that month\'s paydays.',
  '— البورصة': '— Stocks',
  '— الذهب': '— Gold',
  '— الشهادات البنكية': '— Bank certificates',
  '— الفضة': '— Silver',
  '— سحابات الادخار': '— Savings clouds',
  '− الالتزامات': '− Commitments',
  '− المدفوع': '− Paid', // not in en.ts
  '− الخصومات': '− Deductions',
  // Sign in (LoginPage / AuthLayout)
  'تسجيل الدخول': 'Sign in',
  'أهلاً بعودتك، سجّل الدخول لمتابعة أموالك': 'Welcome back, sign in to follow your money',
  'البريد الإلكتروني': 'Email',
  'كلمة المرور': 'Password',
  'نسيت كلمة المرور؟': 'Forgot your password?',
  'دخول': 'Sign in',
  'ليس لديك حساب؟{0}': "Don't have an account?{0}",
  'إنشاء حساب جديد': 'Create a new account',
  'سياسة الخصوصية': 'Privacy policy',
  'أدخل بريداً إلكترونياً صحيحاً': 'Enter a valid email',
  'هذا الحقل مطلوب': 'This field is required',
  'إخفاء كلمة المرور': 'Hide password',
  'عرض كلمة المرور': 'Show password', // not in en.ts
  // Dashboard (MobileDashboard / sections)
  'إجمالي أرصدة المحافظ': 'Total wallet balances',
  'مديونية البطاقات': 'Card debt',
  'غير محسوبة في الأرصدة': 'not counted in the balances',
  'ادخار في {0}': 'Saving in {0}',
  'عجز في {0}': 'Shortfall in {0}',
  'صافي الشهر = الدخل − المصروفات · لا يشمل التحويلات والسلف والديون': 'Net = income − expenses · excludes transfers, loans and debts',
  'دخل الشهر': "The month's income",
  'مصروفات الشهر': "The month's expenses",
  'المصروفات من الدخل': 'Expenses against income',
  'نسبة الادخار': 'Savings rate',
  'ملخص الشهر': "The month's summary",
  'أحدث العمليات': 'Latest transactions',
  'الكل': 'All',
  'القادم': 'Upcoming',
  'يوم القبض': 'Payday',
  'التقويم المالي': 'Financial calendar',
  'تنبيهات الميزانية': 'Budget alerts',
  'الميزانية': 'Budget',
  'الصرف': 'Spending',
  'من': 'of',
  'مزيد من التفاصيل': 'More details',
  'المستوى {0}': 'Level {0}',
  '{0} نقطة': '{0} points',
  'التقدم نحو المستوى التالي': 'Progress toward the next level',
  'القبض القادم': 'Next payday',
  ' · المتبقي بعد الخصومات': ' · remaining after deductions',
  'مستحق': 'Due',
  'مستحق اليوم': 'Due today',
  'مدفوع': 'Paid',
  'القسط': 'Installment',
  'عائد شهادة {0}': 'Certificate {0} return',
  'بعد {0} يوم': 'in {0} days', // not in en.ts (web composes «بعد» + number + «يوم»)
  'لا يوجد دخل مسجل هذا الشهر.': 'No income recorded this month.',
  '{0}: الدخل يساوي المصروفات': '{0}: income equals expenses',
  'لا توجد التزامات قادمة': 'No upcoming commitments',
  'لا توجد تنبيهات': 'No alerts',
  'كل التصنيفات أقل من 80% من ميزانيتها.': 'All categories are below 80% of their budget.',
  'لا توجد عمليات هذا الشهر': 'No transactions this month',
  '{0} أيام': '{0} days', // web StreakPill: «يوم» / «أيام» / «يوماً»
  'تجاوز الميزانية': 'Over budget',
  'قريب من الحد': 'Near the limit',
  'ارتفاع': 'Rise',
  'انخفاض': 'Fall',
  'بدون تغيير': 'No change',
  'دخل': 'Income',
  'مصروف': 'Expense',
  'تحويل وارد': 'Incoming transfer',
  'تحويل صادر': 'Outgoing transfer',
  'الملخص المالي': 'Financial summary',
  '9 مؤشرات · مقارنة بـ {0}': '9 figures · compared with {0}',
  'الدخل مقابل المصروفات': 'Income vs expenses',
  '{0} مقارنة بـ {1}': '{0} compared with {1}',
  'توزيع المصروفات': 'Expense breakdown',
  'الأعلى: {0}': 'Top: {0}',
  'المصروف اليومي': 'Daily spending',
  'المصروفات فقط · الأسبوع يبدأ السبت': 'Expenses only · the week starts on Saturday',
  'المحافظ': 'Wallets',
  '{0} محفظة': '{0} wallets',
  'أعلى رصيد': 'Highest balance',
  'الجمعيات والاستثمارات': 'Associations and investments',
  'أرصدة قائمة حالياً، منفصلة عن مصروفات الشهر': "Balances currently outstanding, separate from the month's expenses",
  'رحلتي المالية': 'My financial journey',
  'اليوم': 'Today',
  'أمس': 'Yesterday',
  'الشهر السابق': 'Previous month',
  'الشهر التالي': 'Next month',
  'اسحب لتغيير الشهر': 'Swipe to change the month', // not in en.ts
  '{0} أقساط متأخرة': '{0} installments overdue', // not in en.ts
  '{0} بانتظار التأكيد': '{0} awaiting confirmation',
  '{0} مفتوحة': '{0} open', // not in en.ts
  '{0} من {1} أقساط': '{0} of {1} installments', // not in en.ts
  'آخر 4 أرقام': 'Last 4 digits',
  'آخر 4 أرقام فقط': 'Last 4 digits only',
  'آخر محاولة فشلت': 'Last attempt failed', // not in en.ts
  'أثر الشراء على الحد': 'Effect on the limit', // not in en.ts
  'أخذت من حد': 'Borrowed from someone', // not in en.ts
  'أدخل رقماً من 1 إلى 12': 'Enter a number from 1 to 12', // not in en.ts
  'أدخل عدد الأقساط': 'Enter the number of installments', // not in en.ts
  'أدوارك في القبض': 'Your collection turns', // not in en.ts
  'أرباع سنة': 'Quarters',
  'أسابيع': 'Weeks',
  'أسبوع': 'Week',
  'أسبوعاً': 'weeks',
  'أسبوعي': 'Weekly',
  'أسبوعين': 'Two weeks',
  'أشهر': 'Months',
  'أصبح القسط غير مدفوع': 'The installment is unpaid again', // not in en.ts
  'أضف بطاقتك لتتابع المستحق والمتاح ومواعيد السداد.': 'Add your card to follow what\'s owed, what\'s available and the due dates.', // not in en.ts
  'أعطيت لحد': 'Lent to someone', // not in en.ts
  'أعطيت هذا الشهر': 'Given this month',
  'أقساط دُفعت قبل التسجيل': 'Installments paid before tracking', // not in en.ts
  'أقل قيمة 1': 'Minimum 1',
  'أوقفه لتسجيل دفعة قديمة بدون تغيير الأرصدة': 'Turn it off to record an old payment without changing balances', // not in en.ts
  'أوقفه لتسجيل سلفة أو دين قديم بدون تغيير الأرصدة': 'Turn it off to record an old loan or debt without changing balances', // not in en.ts
  'أيام بعد الشراء': 'Days after purchase', // not in en.ts
  'إجمالي العقد': 'Contract total',
  'إجمالي الفائدة': 'Total interest',
  'إجمالي تكلفة التمويل': 'Total finance charge', // not in en.ts
  'إسقاط الفوائد المستقبلية': 'Waive future interest', // not in en.ts
  'إشعارات الموبايل الفورية (Push) تحتاج إعداداً على الخادم وستُضاف لاحقاً؛ الإشعارات تظهر هنا داخل التطبيق.': 'Mobile push notifications need server setup and will come later; notifications show here in the app.', // not in en.ts
  'إضافة بطاقة': 'Add a card',
  'إضافة جمعية': 'Add an association',
  'إضافة دين': 'Add a debt',
  'إضافة سلفة': 'Add a loan',
  'إضافة معاملة متكررة': 'Add a recurring transaction',
  'إعدادات الإشعارات': 'Notification settings',
  'إعدادات البطاقة': 'Card settings', // not in en.ts
  'إلغاء الخطة': 'Cancel the plan',
  'إلغاء السداد': 'Reverse the payment',
  'إلغاء سداد القسط': 'Undo the installment payment', // not in en.ts
  'إن كان العقد يسمح بإعفاء الفوائد عند السداد المبكر': 'If the contract waives interest on early settlement', // not in en.ts
  'إنهاء': 'Finish',
  'إنهاء المعاملة المتكررة': 'End the recurring transaction', // not in en.ts
  'إيقاف البطاقة': 'Pause the card', // not in en.ts
  'إيقاف مؤقت': 'Pause',
  'ابحث بالاسم أو الوصف أو المبلغ في العمليات والمحافظ والجمعيات والسلف والبطاقات وغيرها.': 'Search by name, description or amount across transactions, wallets, associations, loans, cards and more.', // not in en.ts
  'ابحث في كل سجلاتك': 'Search all your records',
  'اختر المحفظة التي تسدد منها': 'Choose the wallet you pay from',
  'ادفعه الآن من محفظة': 'Pay it now from a wallet', // not in en.ts
  'استئناف': 'Resume',
  'استرددت هذا الشهر': 'Got back this month', // not in en.ts
  'اسم البطاقة': 'Card name',
  'اسم الجمعية': 'Association name',
  'اسم الدائن': 'Lender\'s name', // not in en.ts
  'اسم المقترض': 'Borrower\'s name', // not in en.ts
  'اضغط قسطاً لدفعه، أو قسطاً مدفوعاً لإلغاء سداده.': 'Tap an installment to pay it, or a paid one to undo its payment.', // not in en.ts
  'اقترضت هذا الشهر': 'Borrowed this month', // not in en.ts
  'اكتب المبلغ والتصنيف وعدد الأقساط لترى الجدول.': 'Enter the amount, category and number of installments to see the schedule.', // not in en.ts
  'اكتب المبلغ والشروط لترى جدول الأقساط.': 'Enter the amount and terms to see the schedule.', // not in en.ts
  'اكتب حرفين على الأقل للبحث': 'Type at least two characters to search',
  'الآن': 'Now',
  'الأصل المتبقي': 'Remaining principal',
  'الأصول': 'Assets',
  'الأقساط': 'Installments',
  'الأقساط القادمة': 'Upcoming installments',
  'الأقساط المدفوعة والمتبقية': 'Paid and remaining installments', // not in en.ts
  'الأقساط المفوترة فقط': 'Billed installments only',
  'الإجمالي': 'Total',
  'الإجمالي المستحق': 'Total payable', // not in en.ts
  'الإعدادات': 'Settings',
  'الاشتراكات والفواتير والمرتب': 'Subscriptions, bills and salary', // not in en.ts
  'الالتزام الشهري': 'Monthly commitment', // not in en.ts
  'الالتزامات': 'Commitments',
  'البطاقة': 'Card',
  'البنك (اختياري)': 'Bank (optional)', // not in en.ts
  'التحويلات': 'Transfers',
  'التراجع عن الدفعة': 'Reverse the payment',
  'التراجع عن السداد': 'Reverse the payment',
  'التراجع عن السداد (يبقى في السجل)': 'Reverse the payment (kept in history)', // not in en.ts
  'التقدم': 'Progress',
  'التكرار': 'Frequency',
  'الجمعية': 'Association',
  'الحد': 'Limit',
  'الحد الأدنى للسداد': 'Minimum payment',
  'الحد الائتماني': 'Credit limit',
  'الحساب': 'Account',
  'الخطط': 'Plans',
  'الدفعات': 'Payments',
  'الدور خارج عدد الفترات': 'The turn is outside the number of periods', // not in en.ts
  'الدورية': 'Frequency',
  'الدين': 'Debt',
  'الديون': 'Debts',
  'الذهب والفضة': 'Gold & silver',
  'السبب': 'Reason',
  'السجل': 'History',
  'السلف': 'Loans',
  'السلف والديون': 'Loans and debts',
  'السلفة': 'Loan',
  'السنة التالية': 'Next year',
  'السنة السابقة': 'Previous year',
  'الشهر الحالي': 'This month',
  'الفائدة': 'Interest',
  'الفترات': 'Periods', // not in en.ts
  'الفريلانس': 'Freelance',
  'الفوائد': 'Interest',
  'القبض ليس دخلاً: هو استرداد لما دفعته في الجمعية.': 'A payout isn\'t income: it returns what you paid into the association.', // not in en.ts
  'القسط {0}': 'Installment {0}',
  'القسط {0} · {1}': 'Installment {0} · {1}', // not in en.ts
  'القسط {0} من {1}': 'Installment {0} of {1}',
  'المبلغ أكبر من المتبقي': 'The amount is more than what\'s left', // not in en.ts
  'المبلغ المقبوض': 'Amount collected', // not in en.ts
  'المبلغ كله': 'The whole amount', // not in en.ts
  'المتأخر': 'Overdue', // not in en.ts
  'المتاح': 'Available', // not in en.ts
  'المتبقي': 'Remaining',
  'المتبقي من الأقساط': 'Remaining installments',
  'المحافظ الاستثمارية': 'Investment portfolios',
  'المحفظة الافتراضية للدفع': 'Default paying wallet', // not in en.ts
  'المدفوعات': 'Payments',
  'المستحق': 'Owed', // not in en.ts
  'المستحق على البطاقات': 'Owed on cards', // not in en.ts
  'المستحق والمتاح ومواعيد السداد': 'Owed, available and due dates', // not in en.ts
  'المستحقات': 'Dues', // not in en.ts
  'المسددة': 'Settled', // not in en.ts
  'المشتريات': 'Purchases',
  'المظهر الداكن': 'Dark appearance', // not in en.ts
  'المظهر الفاتح': 'Light appearance', // not in en.ts
  'المعاملات المتكررة': 'Recurring transactions',
  'المفتوحة': 'Open',
  'المقدم': 'Down payment',
  'المقدم (اختياري)': 'Down payment (optional)', // not in en.ts
  'المنظّم (اختياري)': 'Organizer (optional)', // not in en.ts
  'المواعيد القادمة': 'Upcoming dates',
  'النسبة السنوية %': 'Annual rate %', // not in en.ts
  'باقي عليك': 'You still owe', // not in en.ts
  'باقي عليك دفعه': 'Left to pay', // not in en.ts
  'باقي لك': 'Still yours', // not in en.ts
  'باقي لك تقبضه': 'Left to collect', // not in en.ts
  'بانتظار التأكيد': 'Awaiting confirmation',
  'بداية المتابعة': 'Start of tracking',
  'بدون': 'None',
  'بدون تأثير على المحافظ': 'No effect on wallets',
  'بدون فائدة': 'No interest', // not in en.ts
  'بدون فوائد': 'Interest-free',
  'بدون محفظة': 'No wallet',
  'بطاقات الائتمان': 'Credit cards',
  'بطاقاتك': 'Your cards', // not in en.ts
  'بعد الإغلاق بأيام': 'Days after closing', // not in en.ts
  'بعد عدد مرات': 'After a number of times',
  'تاريخ أول قسط': 'First installment date',
  'تاريخ الاستحقاق': 'Due date',
  'تاريخ الاستحقاق يجب أن يكون بعد التاريخ': 'The due date must be after the date', // not in en.ts
  'تاريخ الانتهاء': 'End date',
  'تاريخ الانتهاء يجب أن يكون بعد تاريخ البداية': 'The end date must be after the start date',
  'تاريخ البداية': 'Start date',
  'تاريخ الشراء': 'Purchase date',
  'تتوقف الأقساط القادمة ويبقى ما سُدد في السجل.': 'Coming installments stop; what was paid stays in history.', // not in en.ts
  'تخطي': 'Skip',
  'تخطي المرة القادمة': 'Skip the next one', // not in en.ts
  'تراجع': 'Reverse',
  'تسجيل استرداد': 'Record a refund',
  'تسجيل تلقائي': 'Record automatically', // not in en.ts
  'تسجيل سداد': 'Record a payment',
  'تظهر في موعدها لتؤكدها أو تتخطاها': 'It appears on its date for you to confirm or skip', // not in en.ts
  'تعديل الجمعية': 'Edit the association',
  'تعديل الدين': 'Edit debt', // not in en.ts
  'تعديل السلفة': 'Edit loan', // not in en.ts
  'تعديل المعاملة المتكررة': 'Edit the recurring transaction',
  'تعذر الحذف': 'Couldn\'t delete',
  'تعذر تحميل الإشعارات': 'Couldn\'t load the notifications',
  'تعذر حفظ الإعدادات': 'Couldn\'t save the settings', // not in en.ts
  'تفعيل البطاقة': 'Activate card',
  'تكلفة تمويل ثابتة': 'Fixed finance charge', // not in en.ts
  'تم إلغاء الخطة': 'The plan was cancelled',
  'تم إيقاف البطاقة': 'Card paused', // not in en.ts
  'تم الإنهاء': 'Ended', // not in en.ts
  'تم الإيقاف المؤقت': 'Paused',
  'تم الاستئناف': 'Resumed', // not in en.ts
  'تم الاسترداد': 'Refunded',
  'تم التخطي': 'Skipped',
  'تم التراجع عن الدفعة': 'Payment reversed', // not in en.ts
  'تم التراجع عن السداد': 'Payment reversed', // not in en.ts
  'تم التسجيل': 'Recorded',
  'تم الحذف': 'Deleted',
  'تم السداد': 'Paid off', // not in en.ts
  'تم تخطي المرة القادمة': 'Next one skipped', // not in en.ts
  'تم تخطيها': 'Skipped', // not in en.ts
  'تم تسجيل الاسترداد': 'The refund was recorded',
  'تم تسجيل الدين': 'The debt was recorded',
  'تم تسجيل السداد': 'The payment was recorded',
  'تم تسجيل السلفة': 'The loan was recorded',
  'تم تسجيل الشراء': 'Purchase recorded', // not in en.ts
  'تم تسجيل القبض': 'Payout recorded', // not in en.ts
  'تم تعليم كل الإشعارات كمقروءة': 'All notifications marked as read', // not in en.ts
  'تم تفعيل البطاقة': 'The card was activated',
  'تم حذف البطاقة': 'The card was deleted',
  'تم حذف الجمعية': 'The association was deleted',
  'تم حذف الخطة': 'Plan deleted',
  'تم حذف الدفعة': 'The payment was deleted',
  'تم حذف الدين': 'Debt deleted', // not in en.ts
  'تم حذف السلفة': 'Loan deleted', // not in en.ts
  'تم حذف الشراء': 'The purchase was deleted',
  'تم دفع القسط': 'Installment paid', // not in en.ts
  'تم سداد الخطة': 'Plan paid off', // not in en.ts
  'تم سداد القرض': 'Loan paid off', // not in en.ts
  'تم سداد القسط': 'Installment paid', // not in en.ts
  'تمت أرشفة البطاقة': 'The card was archived',
  'تمت إضافة البطاقة': 'The card was added',
  'تمت إضافة الجمعية': 'The association was added',
  'تمت إضافة المعاملة المتكررة': 'The recurring transaction was added',
  'تمت إضافة خطة التقسيط': 'Installment plan added', // not in en.ts
  'تنبيه فقط': 'Warn only', // not in en.ts
  'تنتظر تأكيدك': 'Waits for your confirmation', // not in en.ts
  'تُحذف الجمعية بدفعاتها واستلاماتها، وتعود المحافظ كما كانت.': 'The association is deleted with its payments and payouts, and wallets return to how they were.', // not in en.ts
  'تُحذف الدفعة ويعود المبلغ إلى المحفظة ومستحقاً على البطاقة.': 'The payment is deleted; the amount returns to the wallet and is owed on the card again.', // not in en.ts
  'تُسجّل العملية في موعدها دون تدخل': 'Recorded on its date without you', // not in en.ts
  'تُسجّل تلقائياً': 'Recorded automatically', // not in en.ts
  'تُعكس الدفعة ويعود مبلغها إلى المحفظة، وتبقى في السجل.': 'The payment is reversed and its amount returns to the wallet; it stays in history.', // not in en.ts
  'تُعكس دفعات هذا القسط وتبقى في السجل بالسبب الذي تكتبه.': 'This installment\'s payments are reversed and kept in history with your reason.', // not in en.ts
  'تُعكس كل دفعات الشراء وتُحذف الخطة وأقساطها. اكتب السبب للتأكيد.': 'Every payment of the purchase is reversed and the plan and its installments are deleted. Write the reason to confirm.', // not in en.ts
  'جدول الأقساط': 'Installment schedule',
  'جدول الأقساط المتوقع': 'Expected schedule', // not in en.ts
  'جرّب كلمة أخرى أو جزءاً من الاسم.': 'Try another word or part of the name.', // not in en.ts
  'حدد الحد الأدنى للسداد': 'Set the minimum payment',
  'حدد عدد أيام السداد': 'Set the number of payment days',
  'حدد عدد الأيام حتى موعد السداد': 'Set the number of days until the payment date',
  'حدد يوم إغلاق الكشف': 'Set the statement closing day',
  'حدد يوم السداد': 'Set the payment day',
  'حددها من «تعديل».': 'Set them from “Edit”.', // not in en.ts
  'حذف البطاقة': 'Delete the card',
  'حذف الجمعية': 'Delete the association',
  'حذف الدفعة': 'Delete the payment',
  'حذف الدفعة نهائياً': 'Delete the payment permanently', // not in en.ts
  'حذف الدين': 'Delete debt', // not in en.ts
  'حذف السلفة': 'Delete loan', // not in en.ts
  'حذف الشراء': 'Delete the purchase',
  'حذف المعاملة المتكررة': 'Delete the recurring transaction',
  'حذف عملية الشراء نهائياً': 'Delete purchase permanently',
  'خرج المبلغ من محفظة': 'The amount left a wallet', // not in en.ts
  'خطة التقسيط': 'Installment plan',
  'خطط التقسيط': 'Installment plans',
  'خيارات': 'Options', // not in en.ts
  'دخل المبلغ إلى محفظة': 'The amount entered a wallet', // not in en.ts
  'دفع القسط {0}': 'Pay installment {0}', // not in en.ts
  'دفع القسط القادم': 'Pay the next installment', // not in en.ts
  'دور حصة كاملة': 'Whole-share turn', // not in en.ts
  'دور نص فرد (نصف القبض)': 'Half-share turn (half the pot)', // not in en.ts
  'دين': 'Debt',
  'دين عادي': 'Simple debt',
  'ديون عليك لم تُسدد': 'Debts you haven\'t paid', // not in en.ts
  'دُفع من خارج التطبيق: يُسدد القسط ودين البطاقة دون خصم من أي محفظة': 'Paid outside the app: the installment and the card debt are paid without touching any wallet', // not in en.ts
  'دُفع من محفظة': 'Paid from a wallet', // not in en.ts
  'ربع سنة': 'Quarter',
  'ربع سنوي': 'Quarterly',
  'ربعي سنة': 'Two quarters',
  'رسوم': 'Fees',
  'رسوم (اختياري)': 'Fees (optional)',
  'رسوم إدارية (اختياري)': 'Admin fees (optional)', // not in en.ts
  'رصيد افتتاحي': 'Opening balance', // not in en.ts
  'رفض الشراء': 'Refuse the purchase',
  'ستحتاج إلى تسجيل الدخول مرة أخرى على هذا الجهاز.': 'You\'ll need to sign in again on this device.', // not in en.ts
  'ستختفي البطاقة من القوائم ويبقى سجلها ({0} مشتريات، {1} دفعات) ويمكن استرجاعها لاحقاً.': 'The card disappears from the lists; its history ({0} purchases, {1} payments) stays and it can be restored later.', // not in en.ts
  'ستُحذف الدفعة ويعود المتبقي كما كان، وتتعدل المحفظة.': 'The payment is deleted, what\'s left goes back to before, and the wallet is adjusted.', // not in en.ts
  'ستُحذف مع دفعاتها، وتعود المحافظ كما كانت قبلها.': 'It is deleted with its payments, and the wallets return to how they were.', // not in en.ts
  'سجّل': 'Record', // not in en.ts
  'سجّل الاشتراكات والفواتير والمرتب مرة واحدة، وتُسجّل في مواعيدها.': 'Set up subscriptions, bills and salary once; they\'re recorded on their dates.', // not in en.ts
  'سجّل جمعيتك لتتابع الأقساط ودورك في القبض.': 'Add your association to follow installments and your turn to collect.', // not in en.ts
  'سجّل ديناً عليك لتتابع سداده.': 'Record a debt to follow its repayment.', // not in en.ts
  'سجّل سلفة أعطيتها لتتابع ما رُدّ منها.': 'Record a loan you gave to follow what comes back.', // not in en.ts
  'سداد': 'Payment',
  'سداد البطاقة': 'Card payment',
  'سداد الخطة': 'Pay off the plan', // not in en.ts
  'سداد القرض': 'Pay off the loan', // not in en.ts
  'سداد القسط {0}': 'Pay installment {0}', // not in en.ts
  'سداد بدون التأثير على المحفظة': 'Pay without touching a wallet', // not in en.ts
  'سداد مبكر': 'Early payment',
  'سداد مبكر للخطة': 'Early payment of the plan',
  'سداد مبكر للقرض': 'Early loan payoff', // not in en.ts
  'سداد من «{0}»': 'Payment from “{0}”', // not in en.ts
  'سددت هذا الشهر': 'Paid this month',
  'سلف أعطيتها': 'Loans given',
  'سلف لم تُرد بعد': 'Loans not yet repaid', // not in en.ts
  'سلفة': 'Loan',
  'سنة': 'Year',
  'سنتين': 'Two years',
  'سنوات': 'Years',
  'سنوي': 'Annual',
  'سنوية': 'Annual', // not in en.ts
  'سُجّلت': 'Recorded',
  'شراء': 'Purchase',
  'شراء بالبطاقة': 'Card purchase', // not in en.ts
  'شراء بالتقسيط': 'Installment purchase',
  'شروط البنك': 'Bank terms', // not in en.ts
  'شروط القرض لا تتغير بعد تسجيله؛ عدّل الأقساط من صفحته على الويب.': 'Loan terms don\'t change once recorded; adjust installments from its page on the web.', // not in en.ts
  'شهر': 'Month',
  'شهراً': 'months',
  'شهري': 'Monthly',
  'شهرية': 'Monthly', // not in en.ts
  'شهرين': 'Two months',
  'طريقة السداد': 'Payment method',
  'عدد أيام السداد بعد كل شراء': 'Days to pay after each purchase', // not in en.ts
  'عدد الأقساط': 'Number of installments',
  'عدد الأقساط مطلوب': 'The number of installments is required',
  'عدد الأقساط يجب أن يكون 2 على الأقل': 'The number of installments must be at least 2',
  'عدد الأيام بعد الإغلاق': 'Days after closing', // not in en.ts
  'عدد الحصص (نصف حصة = نص فرد)': 'Shares (a half share = half a turn)', // not in en.ts
  'عدد الفترات': 'Number of periods',
  'عدد المرات': 'Number of times',
  'عند تجاوز الحد': 'When the limit is exceeded',
  'غير المقروءة': 'Unread',
  'غير مقروء': 'Unread',
  'فشلت': 'Failed',
  'فوائد مستحقة': 'Interest due', // not in en.ts
  'فوائد مُعفاة': 'Waived interest',
  'في تاريخ': 'On a date', // not in en.ts
  'قادم': 'Upcoming',
  'قبض الدور': 'Collect the turn', // not in en.ts
  'قراءة الكل': 'Read all', // not in en.ts
  'قرض بالتقسيط': 'Installment loan',
  'قسط': 'Installment',
  'قسّط مشترياتك من صفحة البطاقة: «شراء بالتقسيط».': 'Split purchases from a card\'s page: “Installment purchase”.', // not in en.ts
  'قيمة الحصة في كل فترة': 'Share amount per period', // not in en.ts
  'كشف حساب': 'Statement', // not in en.ts
  'كشف شهري': 'Monthly statement', // not in en.ts
  'كل': 'Every',
  'كل {0}': 'Every {0}',
  'كل {0} {1}': 'Every {0} {1}',
  'كل أسبوعين': 'Every two weeks',
  'لا تكتب رقم البطاقة كاملاً أو الرقم السري أبداً.': 'Never enter the full card number or the PIN.', // not in en.ts
  'لا توجد إشعارات': 'No notifications', // not in en.ts
  'لا توجد إشعارات غير مقروءة': 'No unread notifications', // not in en.ts
  'لا توجد بطاقات': 'No cards', // not in en.ts
  'لا توجد جمعيات': 'No associations',
  'لا توجد خطط تقسيط': 'No installment plans', // not in en.ts
  'لا توجد دفعات بعد': 'No payments yet',
  'لا توجد دفعات مسجلة في التطبيق': 'No payments recorded in the app', // not in en.ts
  'لا توجد ديون': 'No debts',
  'لا توجد سلف': 'No loans',
  'لا توجد مدفوعات': 'No payments', // not in en.ts
  'لا توجد مستحقات': 'Nothing due', // not in en.ts
  'لا توجد مشتريات': 'No purchases', // not in en.ts
  'لا توجد معاملات متكررة': 'No recurring transactions', // not in en.ts
  'لا يمكن حذف هذه الخطة': 'This plan can\'t be deleted', // not in en.ts
  'لا ينتهي': 'Never ends', // not in en.ts
  'لغة التطبيق': 'App language', // not in en.ts
  'لم تُحدد أدوار القبض بعد': 'Collection turns aren\'t set yet', // not in en.ts
  'لم تُرد': 'Not repaid',
  'لم تُسجّل أي مرة بعد': 'Nothing recorded yet', // not in en.ts
  'لم يُحدد': 'Not set', // not in en.ts
  'لن تُسجّل مرات جديدة، ويبقى ما سُجّل.': 'No new occurrences will be recorded; what was recorded stays.', // not in en.ts
  'له تاريخ استحقاق': 'Has a due date', // not in en.ts
  'ما أعطيته وما عليك': 'What you lent and what you owe', // not in en.ts
  'ما تم سداده': 'Paid so far', // not in en.ts
  'ما رُدّ': 'Repaid', // not in en.ts
  'ما قبضته': 'Collected', // not in en.ts
  'ماذا اشتريت؟': 'What did you buy?', // not in en.ts
  'مبلغ الدين': 'Debt amount', // not in en.ts
  'مبلغ السلفة': 'Loan amount', // not in en.ts
  'مبلغ الشراء': 'Purchase amount',
  'متأخر': 'Overdue',
  'متبقي العقد': 'Contract remaining', // not in en.ts
  'متناقصة': 'Reducing', // not in en.ts
  'متوقفة مؤقتاً': 'Temporarily paused',
  'مثل: اشتراك الإنترنت': 'e.g. Internet subscription', // not in en.ts
  'محفظة السداد': 'Repayment wallet', // not in en.ts
  'مرتين شهرياً': 'Twice a month', // not in en.ts
  'مستحق سابق على البطاقة (اختياري)': 'Already owed on the card (optional)', // not in en.ts
  'مستحق هذا الشهر': 'Due this month',
  'مسددة': 'Settled', // not in en.ts
  'مشتريات لم تُفوتر': 'Unbilled purchases',
  'معاملة متكررة': 'Recurring item',
  'مقسّط': 'In installments', // not in en.ts
  'ملغاة': 'Cancelled',
  'ملغى': 'Cancelled',
  'منتهية': 'Ended',
  'منذ {0} دقيقة': '{0} min ago', // not in en.ts
  'منذ {0} ساعة': '{0} h ago', // not in en.ts
  'موعد أول قسط': 'First installment date',
  'موعد السداد': 'Payment date',
  'موقوفة': 'Paused', // not in en.ts
  'مُلغاة': 'Reversed', // not in en.ts
  'نسبة الاستخدام': 'Usage rate',
  'نسبة الفائدة %': 'Interest rate %',
  'نسبة ثابتة': 'Flat rate', // not in en.ts
  'نسبة من المستحق': 'Share of what\'s owed', // not in en.ts
  'نصف سنوي': 'Semi-annual',
  'نظام الجمعية': 'Association type',
  'هذه الحركة تُدار من نسخة الويب حالياً': 'This movement is managed on the web for now', // not in en.ts
  'هذه الصفحة متاحة في نسخة الويب حالياً': 'This page is on the web for now', // not in en.ts
  'هذه العملية تحتاج الاتصال بالخادم': 'This needs the server', // not in en.ts
  'وإلا يبقى مستحقاً على البطاقة': 'Otherwise it stays owed on the card', // not in en.ts
  'يتبع إعداد الموبايل حتى تغيّره': 'Follows the phone\'s setting until you change it', // not in en.ts
  'يحسب الخادم المتبقي من الأصل والفوائد والرسوم ويسجّل السداد من المحفظة المختارة.': 'The server works out the remaining principal, interest and fees and records the payment from the chosen wallet.', // not in en.ts
  'يعود المبلغ مستحقاً على البطاقة ويعود إلى المحفظة، ويبقى السداد في السجل كمُلغى.': 'The amount is owed on the card again and returns to the wallet; the payment stays in history as reversed.', // not in en.ts
  'ينتهي': 'Ends', // not in en.ts
  'يوم إغلاق الكشف': 'Statement closing day',
  'يوم الدفع الأول': 'First payment day', // not in en.ts
  'يوم الدفع الثاني': 'Second payment day', // not in en.ts
  'يوم السداد': 'Payment day',
  'يوم ثابت في الشهر': 'Fixed day of the month', // not in en.ts
  'يومي': 'Daily',
  'يومين': 'Two days',
  'يُحذف الجدول؛ العمليات التي سُجّلت منه تبقى كما هي.': 'The schedule is deleted; transactions it recorded stay.', // not in en.ts
  'يُحذف الشراء ويقل المستحق على البطاقة.': 'The purchase is deleted and what\'s owed on the card drops.', // not in en.ts
  '8 أحرف على الأقل، منها حرف ورقم': 'At least 8 characters, with a letter and a digit', // not in en.ts
  '{0} متأخر': '{0} overdue',
  '· على المحفظة المرسلة': '· paid by the sending wallet', // not in en.ts
  '· على المحفظة المستلمة': '· paid by the receiving wallet', // not in en.ts
  'أخبار مالي والتحديثات': 'Mally news and updates', // not in en.ts
  'أخرى': 'Other',
  'أدخل أحد رموز الاسترداد التي حفظتها عند تفعيل التحقق بخطوتين.': 'Enter one of the recovery codes you saved when you turned on two-step verification.', // not in en.ts
  'أدخل الرمز المكوّن من 6 أرقام من تطبيق المصادقة': 'Enter the 6-digit code from your authenticator app',
  'أدخل الرمز المكوّن من 6 أرقام من تطبيق المصادقة.': 'Enter the 6-digit code from your authenticator app.', // not in en.ts
  'أدخل بريدك وسنرسل لك رابطاً لتعيين كلمة مرور جديدة': 'Enter your email and we\'ll send you a link to set a new password',
  'أدخل رقم موبايل صحيحاً، مثل 01012345678 أو ‎+201012345678': 'Enter a valid mobile number, such as 01012345678 or ‎+201012345678',
  'أدخل رمز التطبيق أو رمز استرداد': 'Enter the app code or a recovery code',
  'أدخل سعر الصرف': 'Enter the exchange rate',
  'أدخل مبلغاً صحيحاً (رقم موجب بحد أقصى منزلتين عشريتين)': 'Enter a valid amount (a positive number with up to two decimal places)',
  'أدخل وزن الذهب وقيمته معاً': 'Enter the gold weight and its value together',
  'أدخل وزناً صحيحاً بالجرام': 'Enter a valid weight in grams',
  'أرشفة': 'Archive',
  'أرشفة المحفظة': 'Archive wallet',
  'أرصدتك الحالية': 'Your current balances',
  'أضف محفظة أولاً': 'Add a wallet first', // not in en.ts
  'أضف محفظتك الأولى: الكاش أو حسابك البنكي أو محفظتك الإلكترونية.': 'Add your first wallet: cash, your bank account or your e-wallet.', // not in en.ts
  'أهلاً بك في مالي': 'Welcome to Mali',
  'أيام': 'Days',
  'إجمالي أموالك في كل المحافظ': 'All your money in every wallet',
  'إجمالي أموالك في كل المحافظ — لكل عملة وحدها': 'All your money in every wallet — each currency on its own',
  'إخفاء المؤرشفة': 'Hide archived', // not in en.ts
  'إرسال رابط إعادة التعيين': 'Send the reset link',
  'إضافة دخل': 'Add income',
  'إغلاق': 'Close',
  'إلغاء': 'Cancel',
  'إلى': 'To',
  'إلى محفظة': 'To a wallet',
  'إن كان هذا البريد مسجلاً لدينا، فستصلك رسالة بها رابط إعادة التعيين خلال دقائق.': 'If this email has an account, a message with a reset link will arrive within minutes.', // not in en.ts
  'إنستاباي': 'InstaPay',
  'إنشاء الحساب': 'Create the account',
  'ابدأ استخدام مالي': 'Start using Mally', // not in en.ts
  'ابدأ بتسجيل أول عملية من زر + في الأسفل.': 'Start by recording your first transaction with the + button below.', // not in en.ts
  'ابدأ في تنظيم أموالك خلال دقيقة': 'Start organising your money in a minute', // not in en.ts
  'اختر التصنيف': 'Choose a category',
  'اختر المحفظة': 'Choose the wallet',
  'اختر ما يهمك؛ يمكنك تغييره لاحقاً.': 'Choose what matters to you; you can change it later.', // not in en.ts
  'اختر مصدر الدخل': 'Choose the income source',
  'ادخار': 'Savings',
  'استخدم رمز استرداد': 'Use a recovery code', // not in en.ts
  'استخدم رمز التطبيق': 'Use the app code', // not in en.ts
  'اسم العرض': 'Display name',
  'اسم المحفظة': 'Wallet name',
  'الأردن': 'Jordan',
  'الأقساط والسداد والمواعيد': 'Installments, repayments and due dates', // not in en.ts
  'الأقساط ودورك في القبض': 'Installments and your payout turn',
  'الإمارات': 'UAE',
  'الاسم': 'Name',
  'الاسم الكامل': 'Full name',
  'الاسم طويل جداً': 'The name is too long',
  'البحرين': 'Bahrain',
  'البريد غير مفعّل على هذا الخادم.': 'Email isn\'t set up on this server.', // not in en.ts
  'البطاقات الائتمانية': 'Credit cards',
  'البنك': 'Bank',
  'التاريخ': 'Date',
  'التالي': 'Next',
  'التحقق بخطوتين': 'Two-step verification',
  'التحويل يحتاج محفظتين على الأقل': 'A transfer needs at least two wallets', // not in en.ts
  'التقدم والتحديات': 'Progress and challenges', // not in en.ts
  'الجمعيات': 'Associations',
  'الخطوة {0} من {1}': 'Step {0} of {1}',
  'الدخل والمصروفات': 'Income and expenses',
  'الدولة': 'Country',
  'الذهب': 'Gold',
  'الذهب (جرام)': 'Gold (grams)', // not in en.ts
  'الذهب والشهادات معاً': 'Gold and certificates together',
  'الرسوم': 'Fees',
  'الرسوم لكل شريحة': 'Fees per tier',
  'الرصيد الافتتاحي': 'Opening balance',
  'الرصيد الحالي': 'Current balance',
  'السابق': 'Previous',
  'السعودية': 'Saudi Arabia',
  'الشهادات': 'Certificates',
  'الشهادات البنكية': 'Bank certificates',
  'الشهادات بالبريد': 'Certificates by email', // not in en.ts
  'العمليات تُسجّل على محفظة. أضف محفظة من صفحة المحافظ.': 'Transactions are recorded on a wallet. Add one from the Wallets page.', // not in en.ts
  'العوائد والاستحقاقات': 'Returns and maturities', // not in en.ts
  'العوائد ومواعيد الاستحقاق': 'Returns and maturity dates',
  'العودة لتسجيل الدخول': 'Back to sign-in',
  'الكاش والمحافظ': 'Cash and wallets',
  'الكويت': 'Kuwait',
  'اللون': 'Color',
  'المؤرشفة ({0})': 'Archived ({0})', // not in en.ts
  'المبلغ': 'Amount',
  'المبلغ المستحق': 'Amount owed',
  'المبلغ يجب أن يكون أكبر من صفر': 'The amount must be greater than zero',
  'المحفظة المرسلة': 'Sending wallet', // not in en.ts
  'المحفظة المستلمة': 'Receiving wallet', // not in en.ts
  'المحفظة عليها عمليات، لذا ستُؤرشف بدلاً من الحذف: يبقى سجلها كما هو ولا تظهر في الاختيارات.': 'This wallet has transactions, so it will be archived instead: its history stays and it no longer appears in choices.', // not in en.ts
  'المرتب والمصاريف اليومية': 'Salary and daily expenses',
  'المستويات والتحديات والإنجازات': 'Levels, challenges and achievements', // not in en.ts
  'المشتريات وقيمتها الحالية': 'Purchases and their current value',
  'المملكة المتحدة': 'United Kingdom',
  'النسبة %': 'Rate %',
  'النقدية': 'Cash',
  'النقدية (الكاش)': 'Cash', // not in en.ts
  'النوع': 'Type',
  'الوسوم (اختياري)': 'Tags (optional)', // not in en.ts
  'الوصف (اختياري)': 'Description (optional)',
  'الولايات المتحدة': 'United States',
  'انتهت جلستك. سجّل الدخول مرة أخرى.': 'Your session has ended. Sign in again.', // not in en.ts
  'بالتناسب': 'Proportionally', // not in en.ts
  'بدون رسوم': 'No fees',
  'بطاقة': 'Card',
  'بياناتك': 'Your data',
  'بياناتك خاصة بك ولا يراها غيرك': 'Your data is yours; nobody else sees it', // not in en.ts
  'بين محفظتين': 'Between two wallets', // not in en.ts
  'تأكيد كلمة المرور': 'Confirm password',
  'تاريخ الرصيد الافتتاحي': 'Opening balance date',
  'تبديل المحفظتين': 'Swap the wallets', // not in en.ts
  'تجاهل التغييرات؟': 'Discard changes?', // not in en.ts
  'تحقق ودخول': 'Verify and sign in',
  'تحويل بين المحافظ': 'Transfer between wallets',
  'تخطي الآن': 'Skip for now',
  'تذكيرات بالأقساط والعوائد في وقتها': 'Timely reminders for installments and returns', // not in en.ts
  'تسجيل دخول جديد وتغيير كلمة المرور': 'New sign-ins and password changes', // not in en.ts
  'تطبيق رسوم التحويل': 'Apply transfer fees',
  'تطبيق رسوم العملية': 'Apply the transaction fees',
  'تعديل التحويل': 'Edit the transfer',
  'تعديل الدخل': 'Edit income', // not in en.ts
  'تعديل المحفظة': 'Edit the wallet',
  'تعديل المصروف': 'Edit expense', // not in en.ts
  'تعذر الاتصال بالخادم': 'Couldn\'t reach the server',
  'تفاصيل التحويل': 'Transfer details', // not in en.ts
  'تقريب لأسفل': 'Round down', // not in en.ts
  'تقريب لأعلى': 'Round up', // not in en.ts
  'تم تسجيل التحويل': 'Transfer recorded', // not in en.ts
  'تم تسجيل الدخل': 'The income was recorded',
  'تم تسجيل المصروف': 'The expense was recorded',
  'تم حذف التحويل': 'Transfer deleted', // not in en.ts
  'تم حذف الدخل': 'The income was deleted',
  'تم حذف المحفظة': 'The wallet was deleted',
  'تم حذف المصروف': 'The expense was deleted',
  'تم حفظ أرصدتك الافتتاحية. يمكنك تعديلها من صفحة المحافظ.': 'Your opening balances are saved. You can change them from the Wallets page.', // not in en.ts
  'تم حفظ التعديلات': 'Changes saved',
  'تمت أرشفة المحفظة': 'Wallet archived', // not in en.ts
  'تمت إضافة المحفظة': 'Wallet added', // not in en.ts
  'تنبيهات مالية': 'Financial alerts', // not in en.ts
  'تُحسب الرسوم حسب قاعدة المحفظة وتُسجّل كمصروف منفصل.': 'The fee follows the wallet\'s rule and is recorded as a separate expense.', // not in en.ts
  'جارٍ التحميل': 'Loading',
  'جاهز': 'Ready',
  'حجم الشريحة': 'Slab size', // not in en.ts
  'حد أدنى (اختياري)': 'Minimum (optional)', // not in en.ts
  'حد أقصى (اختياري)': 'Maximum (optional)', // not in en.ts
  'حذف التحويل': 'Delete the transfer',
  'حذف الدخل': 'Delete the income',
  'حذف المحفظة': 'Delete wallet',
  'حذف المصروف': 'Delete the expense',
  'حساب بنكي': 'Bank account',
  'حفظ': 'Save',
  'حفظ التعديلات': 'Save changes',
  'خارج': 'Out',
  'خروج بدون حفظ': 'Leave without saving', // not in en.ts
  'داخل': 'In',
  'داخل التطبيق': 'In the app',
  'دخلت فلوس': 'Money came in', // not in en.ts
  'دقيقتان لإعداد مساحتك المالية: بياناتك، وأرصدتك الحالية، وإشعاراتك.': 'Two minutes to set up your space: your details, your current balances and your notifications.', // not in en.ts
  'رجوع': 'Back',
  'رسائل الأمان بالبريد': 'Security emails', // not in en.ts
  'رسوم التحويل': 'Transfer fees',
  'رسوم تُخصم عند التحويل من هذه المحفظة': 'A fee charged when transferring from this wallet', // not in en.ts
  'رصيد آخر الشهر': 'End-of-month balance',
  'رصيد أول الشهر': 'Start-of-month balance',
  'رصيد البنك': 'Bank balance', // not in en.ts
  'رصيد بالسالب': 'Negative balance', // not in en.ts
  'رقم الموبايل': 'Mobile number',
  'رمز الاسترداد': 'Recovery code',
  'رمز الاسترداد غير صالح': 'Invalid recovery code',
  'رمز التحقق': 'Verification code',
  'ستُحذف المحفظة نهائياً.': 'The wallet will be deleted permanently.', // not in en.ts
  'سجّلنا أرصدتك الافتتاحية.': 'Your opening balances are recorded.', // not in en.ts
  'سعر الصرف': 'Exchange rate',
  'بتتحدّث تلقائياً كل يوم الساعة 9 الصبح و9 بالليل من خدمات أسعار عامة. ده سعر السوق، فممكن يفرق شوية عن سعر بنكك — وفي كل عملية بعملة تانية بيظهرلك السعر تأكده أو تغيّره، والعملية بتحتفظ بالسعر اللي اتطبق عليها.': 'They update automatically every day at 9 am and 9 pm from public rate services. This is the market rate, so it may differ a little from your bank\'s — every operation in another currency shows the rate to confirm or change, and keeps the rate it applied.',
  'الأسعار التلقائية': 'Automatic rates',
  'آخر تحديث: {0}': 'Last update: {0}',
  'لسه ما اتجابتش أسعار — هتظهر بعد أول تحديث.': 'No rates fetched yet — they appear after the first update.',
  'سعر أدخلته': 'A rate you entered',
  'تأكيد سعر الصرف': 'Confirm the exchange rate',
  'هتدفع': 'You\'re paying',
  'ده سعر الصرف دلوقتي — غيّره لو البنك حسب بسعر تاني.': 'This is the exchange rate now — change it if your bank used another.',
  'أيوه، احفظ': 'Yes, save',
  'الشراء كان بعملة تانية': 'The purchase was in another currency',
  'عملة الشراء': 'Purchase currency',
  'السعر اللي البنك حسب بيه، ومعاه رسوم الشراء بعملة أجنبية لو فيه.': 'The rate your bank charged, including any foreign-purchase fee.',
  'هيتخصم من «{0}»:': 'Taken from “{0}”:',
  'اكتب المبلغ والسعر': 'Enter the amount and the rate',
  'المبلغ بعد التحويل أقل من أن يُسجّل': 'The converted amount is too small to record',
  'المبلغ الأصلي': 'Original amount',
  'سعر الصرف يجب أن يكون رقماً أكبر من صفر بحد أقصى 6 منازل عشرية': 'The exchange rate must be a number greater than zero with up to 6 decimal places',
  'سيعود المبلغ من «{0}» إلى «{1}»، وتُحذف رسومه إن وجدت.': 'The amount goes back from “{0}” to “{1}”, and its fee, if any, is deleted.', // not in en.ts
  'صرفت فلوس': 'Money went out', // not in en.ts
  'عام': 'General', // not in en.ts
  'عدّ الشرائح': 'Tier counting',
  'عند الاقتراب من الحد أو تجاوزه': 'When nearing or passing the limit', // not in en.ts
  'عُمان': 'Oman',
  'غير النشطة لا تظهر في اختيارات العمليات الجديدة': 'Inactive wallets don\'t appear when recording new transactions', // not in en.ts
  'غير نشطة': 'Inactive', // not in en.ts
  'قطر': 'Qatar',
  'قيمة الرسوم': 'Fee amount', // not in en.ts
  'قيمته الحالية': 'Its current value', // not in en.ts
  'كاش': 'Cash',
  'كشف حساب {0}': '{0} statement',
  'كل الأرقام تُحسب تلقائياً من عملياتك': 'Every figure is worked out from your transactions', // not in en.ts
  'كل شيء جاهز!': 'All set!', // not in en.ts
  'كلمة المرور يجب ألا تزيد عن 128 حرفاً': 'The password must not exceed 128 characters', // not in en.ts
  'كلمة المرور يجب ألا تقل عن 8 أحرف': 'The password must be at least 8 characters', // not in en.ts
  'كلمة المرور يجب أن تحتوي على حرف واحد ورقم واحد على الأقل': 'The password must contain at least one letter and one digit',
  'كلمتا المرور غير متطابقتين': 'The passwords don\'t match',
  'كم معك الآن؟ نسجّلها مرة واحدة كأرصدة افتتاحية. اترك ما لا ينطبق فارغاً.': 'How much do you have now? We record it once as opening balances. Leave anything that doesn\'t apply empty.', // not in en.ts
  'كيف نناديك؟ كل الحقول اختيارية.': 'What should we call you? Every field is optional.', // not in en.ts
  'لا توجد حركات في {0}': 'No movements in {0}',
  'لا توجد محافظ': 'No wallets',
  'لا يمكن التحويل إلى نفس المحفظة': 'You can\'t transfer to the same wallet',
  'لا يوجد مبلغ متوقع': 'No expected amount',
  'لا يوجد مستحق': 'Nothing owed', // not in en.ts
  'لديك حساب بالفعل؟{0}': 'Already have an account?{0}',
  'لكل شريحة': 'Per slab', // not in en.ts
  'لم تُحفظ التغييرات بعد. هل تريد الخروج بدون حفظ؟': 'Your changes aren\'t saved yet. Leave without saving?', // not in en.ts
  'لم تُطبق الرسوم': 'No fee applied', // not in en.ts
  'لنبدأ': 'Let\'s start', // not in en.ts
  'مؤرشفة': 'Archived',
  'ما الذي تريد أن نخبرك به؟': 'What would you like to hear about?', // not in en.ts
  'ما تتابعه': 'What you track',
  'ما يُضاف إليها يُحسب في تحديات الادخار': 'What you add to it counts toward savings challenges', // not in en.ts
  'مبلغ ثابت': 'Fixed amount',
  'مبلغ ثابت يُضاف (اختياري)': 'Fixed amount added (optional)', // not in en.ts
  'متابعة التعديل': 'Keep editing', // not in en.ts
  'مثل حساب مكشوف يبدأ بمديونية': 'Like an overdrawn account that starts in debt', // not in en.ts
  'مثل: أحمد': 'e.g. Ahmed', // not in en.ts
  'مثل: سوبر ماركت': 'e.g. Supermarket', // not in en.ts
  'مثل: كاش البيت': 'e.g. Home cash', // not in en.ts
  'مثل: مرتب الشهر': 'e.g. Monthly salary', // not in en.ts
  'محافظك': 'Your wallets', // not in en.ts
  'محفظة إلكترونية': 'E-wallet',
  'محفظة ادخار': 'Savings wallet',
  'مدفوع جزئياً': 'Partly paid',
  'مرحباً': 'Hello',
  'مصر': 'Egypt',
  'ملاحظات (اختياري)': 'Notes (optional)',
  'ملخص شهري لأموالك': 'A monthly summary of your money', // not in en.ts
  'ملخصات بالبريد': 'Email summaries', // not in en.ts
  'من محفظة': 'From a wallet',
  'من يدفع الرسوم': 'Who pays the fee', // not in en.ts
  'نسبة': 'Percentage', // not in en.ts
  'نشطة': 'Active',
  'نقدي': 'Cash',
  'هذه العملية مرتبطة بوحدة أخرى وتُدار من هناك': 'This transaction is linked to another module and is managed there', // not in en.ts
  'وسم جديد': 'New tag',
  'يحسب الخادم الرسوم عند كل تحويل وتُسجّل كمصروف منفصل.': 'The server works out the fee on every transfer and records it as a separate expense.', // not in en.ts
  'يحسب الخادم المبلغ الواصل بالعملة الأخرى بهذا السعر.': 'The server works out the amount received in the other currency at this rate.', // not in en.ts
  'يوم': 'Day',
  'يوم آخر': 'Another day', // not in en.ts
  'يوماً': 'days',
  '🎯 تحديات أسبوع جديد': '🎯 A new week of challenges',
  'الاثنين': 'Monday',
  'الثلاثاء': 'Tuesday',
  'الأربعاء': 'Wednesday',
  'الخميس': 'Thursday',
  'الجمعة': 'Friday',
  'السبت': 'Saturday',
  'الأحد': 'Sunday',
  '+ رسوم': '+ Fees',
  '{0} عملية': '{0} transactions',
  '· إجمالي الخارج': '· Total out',
  '· إجمالي الخصم': '· Total deducted',
  '· الخصم': '· Deduction',
  'آخر تعديل': 'Last edited',
  'إجمالي الخارج': 'Total out',
  'إجمالي الخصم من المحفظة': 'Total deducted from the wallet',
  'إجمالي ما خرج من المحفظة': 'Total that left the wallet',
  'إضافة مصروف': 'Add an expense',
  'إيداع في سحابة ادخار': 'Deposit into a savings cloud',
  'استرداد شهادة': 'Redeem a certificate',
  'استلام جمعية': 'Association payout',
  'التصنيف': 'Category',
  'التصنيف ومصدر الدخل والوسوم متاحة عند اختيار «مصروفات» أو «دخل».': 'Category, income source and tags are available when you choose “Expenses” or “Income”.',
  'الدخل': 'Income',
  'السجل غير موجود — ربما حُذف': 'The record wasn\'t found — it may have been deleted',
  'الصافي': 'Net',
  'العملة': 'Currency',
  'الفلاتر': 'Filters',
  'الفلاتر ({0} مفعّل)': 'Filters ({0} on)',
  'المحفظة': 'Wallet',
  'المصروفات': 'Expenses',
  'الوسوم': 'Tags',
  'بحث بالاسم أو الملاحظة أو المبلغ': 'Search by name, note or amount',
  'بدون وسوم': 'No tags',
  'بيع ذهب': 'Gold sale',
  'تاريخ التسجيل': 'Registration date',
  'تحويل': 'Transfer',
  'تحويلات': 'Transfers',
  'تعديل': 'Edit',
  'تعذر تحميل المزيد — إعادة المحاولة': 'Couldn\'t load more — try again', // not in en.ts
  'تعذر تحميل ملخص الشهر': 'Couldn\'t load the month\'s summary', // not in en.ts
  'تعرض هذه القائمة حتى {0} حركة في الشهر، الأحدث أولاً. البحث هنا في الوصف واسم المحفظة؛ للبحث الكامل وكل العمليات اختر «مصروفات» أو «دخل».': 'This list shows up to {0} movements a month, newest first. Search here looks at the description and wallet name; for a full search and every transaction, choose “Expenses” or “Income”.',
  'تفاصيل الدخل': 'Income details',
  'تفاصيل المصروف': 'Expense details',
  'تمويل محفظة استثمار': 'Fund an investment portfolio',
  'جارٍ تحميل العمليات': 'Loading transactions', // not in en.ts
  'جارٍ تحميل المزيد': 'Loading more', // not in en.ts
  'حذف': 'Delete',
  'دين مستلم': 'Debt received',
  'رسوم التحويل (المصروف المحتسب)': 'Transfer fees (the counted expense)',
  'رسوم العملية (مصروف منفصل)': 'Transaction fees (separate expense)',
  'رسوم على مصروف': 'Fees on an expense',
  'رسوم من تحويل': 'Fees from a transfer',
  'سجّل دخلاً أو مصروفاً ليظهر هنا.': 'Record income or an expense for it to appear here.',
  'سحب من سحابة ادخار': 'Withdrawal from a savings cloud',
  'سداد دين': 'Debt repayment',
  'سداد سلفة': 'Loan repayment',
  'سداد قسط بدون محفظة': 'Installment paid without a wallet',
  'سلف وديون': 'Loans & debts',
  'سلفة ممنوحة': 'Loan given',
  'شراء ذهب': 'Gold purchase',
  'شراء شهادة': 'Certificate purchase',
  'عائد من محفظة استثمار': 'Return from an investment portfolio',
  'عرض {0} نتيجة': 'Show {0} results',
  'عرض النتائج': 'Show results',
  'قسط أصل': 'Asset installment',
  'كل التصنيفات': 'All categories',
  'كل الحركات': 'All movements',
  'كل العملات': 'All currencies',
  'كل المحافظ': 'All wallets',
  'كل المصادر': 'All sources',
  'لا توجد عمليات تطابق الفلاتر الحالية. غيّر الفلاتر أو امسحها لعرض كل العمليات.': 'No transactions match the current filters. Change or clear the filters to see all transactions.',
  'لا توجد عمليات في {0}': 'No transactions in {0}',
  'لا توجد نتائج': 'No results',
  'مبلغ التحويل': 'Transfer amount',
  'مبلغ المصروف': 'Expense amount',
  'مبلغ المصروف (بدون الرسوم)': 'Expense amount (without fees)',
  'مرتبط بوحدة أخرى': 'Linked to another unit',
  'مسح': 'Clear',
  'مسح البحث': 'Clear search',
  'مسح الفلاتر': 'Clear filters',
  'مصدر الدخل': 'Income source',
  'مصروفات': 'Expenses',
  'ملاحظات': 'Notes',
  'ملخص {0}': '{0} summary',
  'هذا الدخل استلام من جمعية ويُدار من شاشة الجمعيات: حذف الاستلام يحذفه.': 'This income is an association collection and is managed from the Associations screen: deleting the collection deletes it.',
  'هذا الدخل تحصيل من مشروع فريلانس ويُدار من شاشة الفريلانس: التراجع عن التحصيل يحذفه.': 'This income is a collection from a freelance project and is managed from the freelance screen: reversing the collection deletes it.',
  'هذا الدخل ناتج عن عائد شهادة بنكية ويُدار من شاشة الشهادات.': 'This income comes from a bank certificate return and is managed from the certificates screen.',
  'هذا المصروف جزء من خطة تقسيط على بطاقة ائتمان ويُدار من صفحة الخطة في البطاقات.': 'This expense is part of a credit card installment plan and is managed from the plan\'s page in cards.',
  'هذا المصروف رسوم تحويل ويُدار من شاشة التحويلات: يتغير أو يُحذف مع التحويل.': 'This expense is a transfer fee and is managed from the transfers screen: it changes or is deleted with the transfer.',
  'هذا المصروف صيانة أو رسوم سداد على أصل ويُدار من صفحة الأصل: يُلغى مع السداد.': 'This expense is maintenance or fees paid on an asset and is managed from the asset\'s page: it goes when the payment is reversed.',
  'هذا المصروف فوائد ورسوم دفعة على قرض بالتقسيط ويُدار من صفحة الديون: يتغير أو يُحذف مع الدفعة.': 'This expense is the interest and fees of an installment loan payment and is managed from the Debts page: it changes or is deleted with the payment.',
  'هذا المصروف ناتج عن قسط جمعية ويُدار من شاشة الجمعيات.': 'This expense comes from an association installment and is managed from the associations screen.',
  'هذه رسوم عملية على مصروف وتُدار مع المصروف الأصلي: تتغير أو تُحذف معه.': 'This is a transaction fee on an expense and is managed with the original expense: it changes or is deleted with it.',
  'وصل هذا الشهر إلى الحد: تُعرض أحدث {0} حركة فقط، والحركات الأقدم في الشهر لا تظهر هنا. اختر «مصروفات» أو «دخل» لعرض كل عملياتهما.': 'This month has reached the limit: only the latest {0} movements are shown, and the month’s older movements don’t appear here. Choose “Expenses” or “Income” to see all of them.',
  'يزيد رصيد «{0}»': 'Adds to the “{0}” balance',
  'يقلل رصيد «{0}»': 'Takes from the “{0}” balance',
  'المستوى والتحديات والإنجازات ولوحة المتصدرين.': 'Level, challenges, achievements and the leaderboard.',
  'صافي الادخار': 'Net savings',
  'سلف لم تُرد': 'Loans not repaid',
  'ديون عليّ': 'My debts', // not in en.ts
  'الاستثمارات': 'Investments',
  'صافي الثروة': 'Net worth',
  'المنظّم المالي': 'Financial Organizer',
  // Shell (MobileNav)
  'الرئيسية': 'Home',
  'العمليات': 'Transactions',
  'إضافة': 'Add',
  'إضافة عملية': 'Add a transaction',
  'المزيد': 'More',
  'التنقل الرئيسي': 'Main navigation',
  'بحث': 'Search',
  'الإشعارات': 'Notifications',
  'إخفاء المبالغ': 'Hide amounts',
  'إظهار المبالغ': 'Show amounts',
  'تسجيل الخروج': 'Sign out',
  'ج.م': 'EGP',
  // States (web DashboardPage / States)
  'مرحباً بك في مالي': 'Welcome to Mally', // en.ts: "Welcome to Mali" — the brand's English name is Mally
  'ابدأ بإضافة محفظتك الأولى. كل الأرصدة والتقارير تُحسب تلقائياً من العمليات التي تسجلها.':
      'Start by adding your first wallet. All balances and reports are calculated automatically from the transactions you record.',
  'إضافة محفظة': 'Add a wallet',
  'تعذر تحميل البيانات': "Couldn't load the data",
  'إعادة المحاولة': 'Try again',
  'حدث خطأ غير متوقع': 'An unexpected error occurred',
  'تعذر الاتصال بالخادم. حاول مرة أخرى بعد قليل.': "Couldn't reach the server. Try again shortly.",
  'جارٍ تحميل لوحة التحكم': 'Loading the dashboard',
  'مبتدئ': 'Beginner',
  // Mobile build notices (not in en.ts)
  'بيانات تجريبية': 'Demo data',
  'وضع تجريبي — لا يتصل بالخادم ولا يحفظ شيئاً.': 'Demo mode — not connected to the server; nothing is saved.',
  'هذه الأرقام تجريبية للمراجعة البصرية فقط، وليست بيانات حسابك.': 'These figures are demo data for design review only, not your account.',
  'غير متاح في هذه المرحلة': 'Not available in this phase',
  'يُضاف في مرحلة لاحقة.': 'Added in a later phase.',
  'المظهر': 'Theme',
  'داكن': 'Dark',
  'فاتح': 'Light',
  'تبقى في السجل مع السبب ولا تُحتسب.': 'It stays in the history with the reason and no longer counts.', // web-only pages in the app
  'أسعار تُدخلها بنفسك لتحويلاتك بين عملتين': 'Rates you enter for transfers between two currencies', // web-only pages in the app
  'تغيير عملة الحساب': 'Change the account currency', // web-only pages in the app
  'سعر غير صالح': 'Invalid rate', // web-only pages in the app
  'تقرير الذهب': 'Gold report', // web-only pages in the app
  'تصنيفاتك ومصادر دخلك': 'Your categories and income sources', // web-only pages in the app
  'العنصر المستخدم في عمليات يُؤرشف بدل حذفه، فيبقى تاريخك صحيحاً. الموقوف يظهر في التقارير ولا يُختار لعمليات جديدة.': 'An item used by entries is archived instead of deleted, so your history stays right. A paused item still shows in reports but can’t be chosen for new entries.', // web-only pages in the app
  'متوقع {0}': 'Expected {0}', // web-only pages in the app
  'تمت إضافة التصنيف': 'Category added', // web-only pages in the app
  'تمت إضافة مصدر الدخل': 'Income source added', // web-only pages in the app
  'مثال: مرتب الشركة، عمل حر': 'e.g. Company salary, freelance', // web-only pages in the app
  'التصنيفات والميزانيات ومصادر الدخل': 'Categories, budgets and income sources', // web-only pages in the app
  'وسوم ملوّنة لتنظيم الدخل والمصروفات': 'Coloured tags to organise income and expenses', // web-only pages in the app
  'لغة الواجهة وعملة الحساب': 'Interface language and account currency', // web-only pages in the app
  'Claude و ChatGPT و Cursor و VS Code': 'Claude, ChatGPT, Cursor and VS Code', // web-only pages in the app
  'أرصدة باسم تنمو بعائد سنوي تحدده': 'Named balances growing at an annual return you set', // web-only pages in the app
  'أسهم مجانية وتجزئة وحقوق اكتتاب وانقسامات': 'Bonus shares, splits, rights issues and spin-offs', // web-only pages in the app
  'مصدر الأسعار والمؤشرات وحدود التركّز': 'Price source, indicators and concentration limits', // web-only pages in the app
  // Certificates receipt, wallet paging, karat calculator, payment method fees (2026-12-12)
  '{0} من {1} حركة': '{0} of {1} movements',
  'عرض المزيد ({0})': 'Show more ({0})',
  'استلام استثنائي': 'Exceptional receipt',
  'استلام العائد {0}': 'Receive return {0}',
  'استلام استثنائي — العائد {0}': 'Exceptional receipt — return {0}',
  'شهادة {0} · العائد {1}': 'Certificate {0} · return {1}',
  'شهادة {0} · المتوقع {1} بتاريخ {2}': 'Certificate {0} · {1} expected on {2}',
  'يعود العائد متوقعاً.': 'The return goes back to expected.',
  'يعود العائد متوقعاً ويُحذف الدخل المسجل له من المحفظة.': 'The return goes back to expected, and the income recorded for it is removed from the wallet.',
  'يُضاف {0} إلى «{1}» مرة واحدة ويُسجل دخلاً تحت «عائد شهادات». أصل الشهادة لا يتغير.': '{0} is added to “{1}” once and recorded as income under “Certificate returns”. The certificate’s principal doesn’t change.',
  'لن يُضاف أي مبلغ إلى أي محفظة ولن يُسجل دخل في التطبيق؛ يُسجل العائد كمستلم فقط. أصل الشهادة لا يتغير.': 'No amount is added to any wallet and no income is recorded; the return is only marked as received. The certificate’s principal doesn’t change.',
  'تحويل بين حساباتك': 'Transfer between your accounts',
  'أكّد التحويل ده؟': 'Confirm this transfer?',
  'الأوزان — عيار {0}': 'Weights — {0}K',
  'سعر شراء جرام {0}': '{0}K gram buy price',
  'سعر بيع جرام {0}': '{0}K gram sell price',
  'سجّل سعر عيار {0} اليوم لتظهر أسعار الشراء والبيع.': 'Record today’s {0}K price to see the buy and sell prices.',
  'سعر الشراء = الوزن × (سعر الجرام + المصنعية)، وسعر البيع = الوزن × (سعر البيع + الكاش باك). لكل عيار صفوفه وسعره، وسعر البيع يقيّم قطعك من نفس العيار والوزن تماماً.': 'Buy price = weight × (gram price + workmanship), sell price = weight × (sell price + cash back). Each karat has its own rows and price; the sell price values your pieces of exactly the same karat and weight.',
  'إضافة صف — عيار {0}': 'Add a row — {0}K',
  'تعديل صف — عيار {0}': 'Edit row — {0}K',
  'المصنعية/العمولة للجرام': 'Workmanship/commission per gram',
  'أدخل وزناً صحيحاً (حتى 3 منازل)': 'Enter a valid weight (up to 3 decimals)',
  'أدخل رقماً صحيحاً (صفر أو أكثر)': 'Enter a valid number (zero or more)',
  'سعرا الشراء والبيع يُحسبان من سعر عيار {0} اليوم. تعديل الصف يغيّر القيمة الحالية لقطعك بهذا الوزن والعيار، ولا يغيّر تكلفتها.': 'The buy and sell prices are calculated from today’s {0}K price. Editing the row changes the current value of your pieces of this weight and karat, not their cost.',
  'حذف الصف': 'Delete row',
  'عند التشغيل تُحسب هذه الرسوم بدل رسوم المحفظة على كل مصروف أو تحويل أو قسط جمعية تدفعه بها، وتُسجّل كمصروف منفصل. عند الإيقاف تُطبق رسوم المحفظة كالمعتاد.': 'When on, this fee is charged instead of the wallet’s on every expense, transfer or association installment paid with it, and recorded as a separate expense. When off, the wallet’s fee applies as usual.',
  'تُحسب رسوم «{0}» على هذه الدفعة وتُسجّل كمصروف منفصل.': 'The fee of “{0}” is charged on this payment and recorded as a separate expense.',
  'الحساب اللي آخره {0} تبع أنهي محفظة؟': 'Which wallet is the account ending in {0}?',
  'الكارت اللي آخره {0} تبع أنهي محفظة؟': 'Which wallet is the card ending in {0}?',
  'آخر 4 أرقام المحفوظة للبطاقة ({0}) هتتغير لـ {1}.': 'The card\'s saved last 4 digits ({0}) will change to {1}.', // not in en.ts
  'هنسألك مرة واحدة بس: بعد كده أي رسالة عنه هتتسجل على المحفظة دي لوحدها.': 'We only ask once: after that, every message about it goes to this wallet on its own.',
  'مش حسابي': 'Not mine',
  // P1·S7 — payment instruments (the rest come from en.ts through assets/en.json)
  'اكتب آخر 4 أرقام فقط': 'Enter the last 4 digits only', // not in en.ts
  'هذه الخاصية غير متاحة حالياً': "This feature isn't available right now", // not in en.ts
  'وسيلة الدفع غير موجودة': 'Payment method not found', // not in en.ts
  'وسيلة الدفع المحددة غير موجودة': "The chosen payment method doesn't exist", // not in en.ts
  'تحويل دمج — يتعدّل أو يتحذف بالتراجع عن الدمج فقط': 'Merge transfer — changed or removed only by undoing the merge', // not in en.ts
  'حركة أخرى': 'Other movement', // not in en.ts
  "رسائل البنك": "Bank messages", // not in en.ts
  "اقتراح العمليات من رسائل البنوك والمحافظ": "Records suggested from bank and wallet messages", // not in en.ts
  "قراءة رسائل البنك": "Read bank messages", // not in en.ts
  "لما تشغّلها، كل ما تفتح التطبيق بيقرأ رسائل البنوك والمحافظ المعروفة بس (زي الأهلي ومصر وCIB وإنستاباي وفودافون كاش) ويقترح عليك العملية: المبلغ، والكارت ومحفظته من وسائل الدفع، والتاجر. مفيش حاجة بتتسجل غير لما تأكدها بنفسك.": "When it’s on, each time you open the app it reads only messages from known banks and wallets (such as Al Ahly, Banque Misr, CIB, InstaPay and Vodafone Cash) and suggests the record: the amount, the card and its wallet from your payment methods, and the shop. Nothing is recorded until you confirm it yourself.", // not in en.ts
  "الرسائل بتتقري على موبايلك بس: نصها مش بيتبعت لمالي ولا بيتحفظ، وباقي رسائلك مش بتتقري خالص. لما تقفلها القراءة بتقف والاقتراحات بتتمسح.": "Messages are read on your phone only: their text is never sent to Mally or kept, and your other messages are never read. Turning it off stops the reading and clears the suggestions.", // not in en.ts
  "الموبايل مانع قراءة الرسائل — اسمح بها لمالي من إعدادات الموبايل ← التطبيقات ← مالي ← الأذونات، ثم شغّلها هنا.": "Your phone doesn’t let Mally read messages — allow it in the phone’s Settings → Apps → Mally → Permissions, then turn it on here.", // not in en.ts
  "{0} عملية جديدة من رسائل البنك": "{0} new records from bank messages", // not in en.ts
  "مفيش رسائل بنك جديدة": "No new bank messages", // not in en.ts
  "افحص الرسائل الآن": "Check messages now", // not in en.ts
  "عمليات مقترحة": "Suggested records", // not in en.ts
  "مفيش عمليات مستنية. أي رسالة بنك جديدة هتظهر هنا لما تفتح التطبيق.": "Nothing waiting. Any new bank message shows here when you open the app.", // not in en.ts
  "كارت ينتهي بـ {0} — اختار محفظته": "Card ending in {0} — choose its wallet", // not in en.ts
  "اختار المحفظة": "Choose the wallet", // not in en.ts
  "{0} عملية من رسائل البنك مستنية تأكيدك": "{0} records from bank messages are waiting for you", // not in en.ts
  'الكارت أو التطبيق يختار محفظته معه — الرصيد يتغير في المحفظة وحدها.': 'A card or app chooses its wallet with it — only the wallet’s balance changes.', // not in en.ts
  'دمج المحافظ غير متاح في وضع التجربة': 'Merging wallets isn’t available in the demo', // not in en.ts
  'الاسترداد غير متاح في وضع التجربة': 'Refunds aren’t available in the demo', // not in en.ts
  // App lock (fingerprint)
  'افتح مالي': 'Unlock Mally',
  'استخدم البصمة أو قفل الشاشة': 'Use your fingerprint or screen lock',
  'مالي مقفول': 'Mally is locked',
  'افتحه بالبصمة أو بقفل شاشة الموبايل.': "Unlock it with your fingerprint or your phone's screen lock.",
  'افتح بالبصمة': 'Unlock',
  'اضغط تاني لتسجيل الخروج (هتحتاج كلمة المرور)': "Tap again to sign out (you'll need your password)",
  'تشغيل قفل التطبيق': 'Turn on app lock',
  'أكّد إنك صاحب الموبايل': "Confirm you're the phone's owner",
  'اتشغل قفل التطبيق: مالي هيطلب البصمة كل ما يتفتح': 'App lock is on: Mally asks for your fingerprint every time it opens',
  'اعمل قفل شاشة للموبايل (بصمة أو PIN) الأول': 'Set a screen lock on your phone (fingerprint or PIN) first',
  'اتقفل قفل التطبيق': 'App lock is off',
  'قفل التطبيق بالبصمة': 'Fingerprint app lock',
  // Home-screen widgets
  'فاضل {0} يوم للمرتب': '{0} days to payday',
  'فاضل {0} يوم في الشهر': '{0} days left this month',
  'سجّل دخل الشهر عشان نحسب': 'Record this month\'s income to work it out',
  'صرفت دخل الشهر كله': 'You\'ve spent all of this month\'s income',
  'تقدر تصرف النهارده': 'You can spend today',
  'صرفت {0}% من دخل الشهر': 'Spent {0}% of this month\'s income',
  'الأرقام مخفية — افتح مالي': 'Amounts hidden — open Mally',
  '+ مصروف': '+ Expense',
  // «عم فلوس»
  'بيتكتب من أرقامك: المبلغ، الوقت، الفئة، اللي اتصرف في الشهر، والميزانية. من غير ذكاء اصطناعي، ومفيش حاجة بتخرج برة السيرفر.': 'Written from your figures: the amount, the time, the category, the month\'s spending and the budget. No AI, and nothing leaves the server.',
  'عم فلوس': 'Uncle Money',
  'تعليق صريح على كل مصروف بعد ما تسجله': 'A frank comment on each expense after you record it',
  'بعد كل مصروف بـ {0} دقايق، عم فلوس بيبص عليه ويبعتلك تعليق صريح.': '{0} minutes after each expense, Uncle Money looks at it and sends you a frank comment.',
  'اختار أسلوب الرد': 'Choose the tone',
  'بيوصلك كإشعار على الموبايل والمتصفح لو الإشعارات شغالة، بحد أقصى {0} تعليق في اليوم.': 'It arrives as a notification on your phone and browser if notifications are on, at most {0} comments a day.',
  'مش بيعلّق على المصروفات القديمة، ولا الاستيراد، ولا رسوم التحويل، ولا لو مسحت المصروف قبل ما يوصل.': 'It doesn\'t comment on past expenses, imports or transfer fees, or if you delete the expense before it arrives.',
  'اتبعت النهارده: {0}': 'Sent today: {0}',
  'بلطف': 'Gently',
  'بصراحة': 'Frankly',
  'من غير رحمة': 'No mercy',
  'مثال': 'Example',
  'دفعت 350 ج.م الساعة 2 بالليل. مش مشكلة مرة، بس خلّي بالك إن السهر بيغلّي الحاجات. بكرة يوم جديد.': 'You paid EGP 350 at 2 a.m. Once is fine, but late nights make things pricier. Tomorrow is a new day.',
  '350 ج.م الساعة 2 بالليل؟ ده مش احتياج، ده سهر. لو كنت استنيت للصبح كنت هتدفعهم؟': 'EGP 350 at 2 a.m.? That\'s not a need, that\'s staying up. Would you have paid it if you\'d waited till morning?',
  'الساعة 2 بالليل والناس نايمة إلا محفظتك. 350 ج.م على حاجة مش لازمة، وآخر الشهر هتشتكي إن المرتب مش مكفّي. اقفل الموبايل ونام.': 'It\'s 2 a.m. and everyone\'s asleep except your wallet. EGP 350 on something you don\'t need, and at the end of the month you\'ll complain your salary isn\'t enough. Put the phone down and sleep.',
  'يطلب البصمة أو قفل الشاشة لما مالي يتفتح': 'Asks for your fingerprint or screen lock when Mally opens',
  // Card installments, statements and editing records (web parity, 2026-12-21)
  '13 – 24 شهراً': '13 – 24 months',
  '7 – 12 شهراً': '7 – 12 months',
  'أصل متبقٍ': 'Remaining principal',
  'أقساط محددة': 'Selected installments',
  'أكثر من 24 شهراً': 'More than 24 months',
  'إعادة جدولة الأقساط القادمة': 'Reschedule the upcoming installments',
  'الأقساط التي تحمله': 'Installments carrying it',
  'الأقساط غير المدفوعة': 'Unpaid installments',
  'التراجع عن تسجيل المقدم': 'Undo down payment',
  'الرقم': 'Number',
  'السداد': 'Payment',
  'الفترة': 'Period',
  'الموعد الجديد': 'New date',
  'بدون محفظة — لا تتأثر أي محفظة': 'No wallet — no wallet is affected',
  'تأكيد إعادة الجدولة': 'Confirm the rescheduling',
  'تأكيد التراجع': 'Confirm the reversal',
  'تأكيد السداد': 'Confirm the payment',
  'تأكيد السداد {0}': 'Confirm the {0} payment',
  'تاريخ السداد': 'Payment date',
  'تصحيح السداد': 'Correct the payment',
  'تعديل الشهادة': 'Edit the certificate',
  'تعديل بيانات الخطة': 'Edit the plan\'s details',
  'تعديل دفعة القسط {0}': 'Edit the payment of installment {0}',
  'تعديل دفعة زكاة': 'Edit a zakat payment',
  'تعليم كغير مدفوع': 'Mark as unpaid',
  'تم التراجع عن تسجيل المقدم': 'The down payment was undone',
  'تم تصحيح السداد': 'The payment was corrected',
  'تم تعديل الدفعة': 'The payment was edited',
  'تم تغيير رقم القسط': 'The installment number was changed',
  'تم حفظ القسط': 'The installment was saved',
  'تم ربط السداد بهذا القسط': 'The payment was linked to this installment',
  'تمت إعادة الجدولة': 'Rescheduled',
  'تُعاد جدولة الأقساط التي لم تُفوتر بعد فقط. الأقساط المفوترة أو المدفوعة وكشوف الحساب المغلقة تبقى كما هي، والأقساط القديمة تُحفظ في السجل.': 'Only installments not yet billed are rescheduled. Billed or paid installments and closed statements stay as they are, and the old installments are kept in the history.',
  'حتى 6 شهور': 'Up to 6 months',
  'حدد نسبة الفائدة': 'Set the interest rate',
  'حفظ التصحيح': 'Save the correction',
  'حفظ الرقم': 'Save the number',
  'حفظ الموعد': 'Save date',
  'ربط سداد موجود': 'Link an existing payment',
  'رصيد الكشف': 'Statement balance',
  'رقم القسط': 'Installment number',
  'سبب التصحيح': 'Correction reason',
  'سبب التعديل (للسجل)': 'Reason for the edit (for the history)',
  'سداد أقساط': 'Installment payments',
  'سداد للبطاقة من محفظتك (ليس مصروفاً جديداً). مثل أي سداد للبطاقة، يُخصم من الأقدم استحقاقاً عليها أولاً.': 'A card payment from your wallet (not a new expense). Like any card payment, it\'s deducted from the earliest due on it first.',
  'سُددت مبكراً': 'Paid early',
  'فوائد حالية': 'Current interest',
  'كشف {0}': 'Statement {0}',
  'كشف الحساب': 'Statement',
  'كل الأقساط مدفوعة.': 'All installments are paid.',
  'كل البطاقات': 'All cards',
  'كل الحالات': 'All statuses',
  'كل المدد': 'All terms',
  'لا تتحرك أي أموال: يُحسب السداد لهذا القسط أولاً بدلاً من الأقدم استحقاقاً.': 'No money moves: the payment counts toward this installment first instead of the earliest due.',
  'لا توجد خطط تطابق الفلاتر.': 'No plans match the filters.',
  'لا يتغير موعد قسط عليه سداد — تراجع عن السداد أولاً.': 'An installment with a payment keeps its date — undo the payment first.',
  'لا يمكن التراجع الآن — لم يتغير شيء': 'Can\'t undo it now — nothing was changed',
  'ما الذي تسدده': 'What you\'re paying',
  'مبلغ (سداد جزئي)': 'Amount (partial payment)',
  'مصاريف متبقية': 'Remaining charges',
  'مفتوح': 'Open',
  'مفتوحة (عليها متبقٍ)': 'Open (with a remaining amount)',
  'من 1 إلى {0}. إن كان الرقم لقسط آخر يُبدَّل الرقمان. الاستحقاق والمبلغ والمدفوعات لا تتغير؛ ترتيب السداد العام يتبع تاريخ الاستحقاق.': 'From 1 to {0}. If the number belongs to another installment, the two numbers are swapped. The due date, amount and payments don\'t change; the order of general payments follows the due date.',
  'من {0}': 'From {0}',
  'موعد أول قسط جديد': 'New first installment date',
  'موعد الاستحقاق': 'Due date',
  'هذا القسط مسدد ضمن سداد عام للبطاقة (يُوزَّع على الأقدم استحقاقاً). لتعليمه كغير مدفوع أو تصحيح سداده، اربط ذلك السداد بهذا القسط أولاً من الأسفل.': 'This installment was paid within a general card payment (allocated to the earliest due). To mark it unpaid or correct its payment, link that payment to this installment first from below.',
  'هذا القسط مُفوتر أو حل موعد فوترته — يبقى موعده كما هو.': 'This installment is billed or its billing date has come — its date stays as it is.',
  'يتغير موعد هذا القسط وحده؛ المبلغ والأقساط الأخرى والمدفوعات لا تتغير. في بطاقة الكشف يُضبط الموعد على تاريخ استحقاق الكشف الذي يُفوتر فيه.': 'Only this installment\'s date changes; its amount, the other installments and the payments stay the same. On a statement card the date is set to the due date of the statement it\'s billed on.',
  'يعود إلى {0}': 'Returns to {0}',
  'يعود مبلغ المقدم إلى المبلغ الممول وتحمله الأقساط التي لم تُفوتر بعد بنفس شروط الخطة. مبلغ الشراء والأقساط المفوترة والمدفوعة لا تتغير.': 'The down payment returns to the financed amount and is carried by the installments not billed yet, on the plan\'s terms. The purchase amount and the billed and paid installments don\'t change.',
  'يُتراجع عن سداد المقدم {0} بتاريخ {1}': 'The down payment\'s payment of {0} on {1} is reversed',
  'أقساط على هذا الكشف': 'Installments on this statement', // not in en.ts
  'إلغاء خطة': 'Plan cancelled', // not in en.ts
  'اختر قسطاً واحداً على الأقل': 'Choose at least one installment', // not in en.ts
  'اضغط سداداً لتصحيحه.': 'Tap a payment to correct it.', // not in en.ts
  'اضغط قسطاً لسداده أو تصحيح سداده أو تغيير موعده ورقمه.': 'Tap an installment to pay it, correct its payment, or change its due date and number.', // not in en.ts
  'القسط بعد': 'Installment after', // not in en.ts
  'القسط قبل': 'Installment before', // not in en.ts
  'الكشوف': 'Statements', // not in en.ts
  'المشتريات والرسوم': 'Purchases and fees', // not in en.ts
  'تراجع عن مقدم': 'Down payment undone', // not in en.ts
  'تغيير محفظة استلام العائد ينقل العوائد غير المستلمة فقط؛ العوائد المستلمة لا تتغير.': 'Changing the wallet for returns moves only the returns not received yet; received returns never change.', // not in en.ts
  'تم نقل موعد القسط': 'Installment due date moved', // not in en.ts
  'حذف شراء': 'Purchase deleted', // not in en.ts
  'خصومات بعد الإغلاق': 'Credits after closing', // not in en.ts
  'دُفع من خارج التطبيق: لا يُخصم من أي محفظة': 'Paid outside the app: no wallet is charged', // not in en.ts
  'عدد الأقساط الجديدة': 'New number of installments', // not in en.ts
  'فلترة': 'Filter', // not in en.ts
  'فلترة (مفعّلة)': 'Filter (on)', // not in en.ts
  'لا توجد أقساط لم تُفوتر لإعادة جدولتها.': 'There are no unbilled installments to reschedule.', // not in en.ts
  'لا توجد كشوف حساب بعد': 'No statements yet', // not in en.ts
  'لا توجد مشتريات على هذا الكشف': 'No purchases on this statement', // not in en.ts
  'مربوط بقسط آخر': 'linked to another installment', // not in en.ts
  'مسدد': 'Paid', // not in en.ts
  'مسدد جزئياً': 'Partly paid', // not in en.ts
  'يستحق': 'Due', // not in en.ts
  'يُستبدل السداد القديم بالجديد ويبقى القديم في السجل بالسبب.': 'The old payment is replaced by the new one and kept in the history with the reason.', // not in en.ts
  // «السلسلة» (streak page, 2026-12-21)
  'أطول سلسلة': 'Longest streak',
  'أهدافك': 'Your goals',
  'أيام {0}': 'Days in {0}',
  'أيام متتالية': 'days in a row',
  'أيام نشطة': 'Active days',
  'أيام هذا الشهر': 'Days this month',
  'السلسلة': 'Streak',
  'بدأت أنظّم فلوسي في مالي 🔥': 'I started organizing my money in Mally 🔥',
  'سجّل أي عملية مالية النهارده عشان تبدأ سلسلة جديدة.': 'Record any money activity today to start a new streak.',
  'سجّل أي عملية مالية النهارده عشان توصل {0}.': 'Record any money activity today to reach {0}.',
  'سجّلت النهارده — السلسلة مكمّلة. ارجع بكرة عشان توصل {0}.': 'You recorded today — the streak goes on. Come back tomorrow to reach {0}.',
  'سلسلتي في مالي: {0} {1} بسجّل فيها فلوسي 🔥': 'My Mally streak: {0} {1} of tracking my money 🔥',
  'مشاركة السلسلة': 'Share the streak',
  'هدف {0} يوم': '{0}-day goal',
  'هدف {0} يوم — تحقق': '{0}-day goal — reached',
  'يوماً متتالياً': 'days in a row',
  // Subcategories (2026-12-21)
  '{0} من المصروفات عليه هتفضل في التصنيف الرئيسي من غير تصنيف فرعي.': '{0} expenses in it will stay in the main category, without a subcategory.',
  'اختيارية. يمكن أن تبقى المعاملة تحت التصنيف الرئيسي.': 'Optional. A transaction can stay under the main category.',
  'اسم التصنيف الفرعي': 'Subcategory name',
  'اكتب اسم التصنيف الفرعي': 'Write the subcategory’s name',
  'التصنيف الفرعي': 'Subcategory',
  'التصنيف الفرعي (اختياري)': 'Subcategory (optional)',
  'التصنيفات الفرعية': 'Subcategories',
  'بدون تصنيف فرعي': 'No subcategory',
  'بعد إضافة التصنيف تقدر تضيف له تصنيفات فرعية من «تعديل».': 'After adding the category, you can add subcategories to it from “Edit”.',
  'تصنيف فرعي جديد': 'New subcategory',
  'تعديل التصنيف الفرعي': 'Edit subcategory', // not in en.ts
  'تم حذف «{0}»': '“{0}” deleted',
  'تم حفظ التصنيف الفرعي': 'Subcategory saved',
  'تمت إضافة «{0}»': '“{0}” added',
  'حذف {0}': 'Delete {0}',
  'حذف «{0}»': 'Delete “{0}”',
  'كل التصنيفات الفرعية': 'All subcategories',
  'مفيش مصروفات عليه.': 'No expenses are in it.',
  'ميزانية شهرية (اختياري)': 'Monthly budget (optional)',
  'أسعار الذهب اليوم': 'Today’s gold prices',
  'أسعار الفضة اليوم': 'Today’s silver prices',
  'لسه ما اتجابتش أسعار الذهب والفضة — هتظهر بعد أول تحديث.': 'No gold or silver prices fetched yet — they appear after the first update.',
  'سعر كتبته بإيدك': 'A price you typed',
  'بتتحدّث تلقائياً كل 6 ساعات من مواقع أسعار الذهب في مصر — مفيش إدخال يدوي.': 'Updated automatically every 6 hours from Egyptian gold-price sites — nothing to type.',
  'لسه مفيش سعر تلقائي لعيار {0} — هيظهر بعد أول تحديث، وبعدها يتحسب سعرا الشراء والبيع.': 'No automatic price for {0}K yet — it appears after the first update, and the buy and sell prices are worked out then.',
  'الذهب والفضة أصول: الشراء ليس مصروفاً والبيع ليس دخلاً. القيمة الحالية من سعر البيع التلقائي للعيار نفسه (أو قائمة الأوزان)، وبدون سعر تُحسب القطعة بتكلفتها.': 'Gold and silver are assets: a purchase isn’t an expense and a sale isn’t income. The current value comes from the automatic sell price of the same purity (or the weight list); without a price a piece counts at its cost.',
  'سعر السهم ده بيتحدث تلقائياً كل 15 دقيقة أثناء الجلسة، وسعر الإغلاق بعدها — مش محتاج تكتبه.': 'This stock’s price updates automatically every 15 minutes during the session, and its close afterwards — no need to type it.',
  'أسعار الأسهم المقيدة في البورصة بتيجي تلقائياً — هنا بتسجل أسعار الصناديق والأسهم اللي مش بتيجي تلقائياً.': 'Listed stocks’ prices arrive automatically — here you record the prices of funds and of stocks that don’t.',
  'تلقائي': 'Automatic',
  'صافي السيولة': 'Net liquidity',
  'فلوسك في الشهر ده أو شهرين أو 3 بعد اللي عليك فيهم.': 'Your money this month, or over two or three, after what you owe in them.',
  'الناتج': 'Result',
  'عليك أكتر من اللي معاك بـ {0}': 'You owe {0} more than you have',
  'معاك {0} بعد ما تسدد كل اللي عليك': 'You have {0} left after paying everything you owe',
  'الحسبة': 'The calculation',
  'رصيد المحافظ': 'Wallet balances',
  'محافظك وحساباتك النشطة بعملة حسابك، من غير كروت الائتمان': 'Your active wallets and accounts in your account currency, without credit cards',
  'مبالغ زيادة دفعتها للكروت، البنك مديون لك بيها': 'Amounts you overpaid to cards: the bank owes you them',
  'سداد الكروت في الفترة': 'Card payments in the period',
  'الديون والأقساط في الفترة': 'Debts and installments in the period',
  'اللي ميعاد سداده لحد {0}، والمتأخر': 'What is due by {0}, and anything late',
  'السلف اللي ليك عند الناس': 'Loans others owe you',
  'معاك': 'You have',
  'عليك': 'You owe',
  'اللي عليك والخارج في الفترة': 'What you owe and spend in the period',
  'الفلوس اللي إنت مستلفها من حد تتسجل «دين». «السلفة» في التطبيق هي فلوس إنت مسلّفها لحد، ولو اتسجلت غلط هتتحسب لك مش عليك.': 'Money you borrowed from someone is recorded as a «debt». A «loan» in the app is money you lent to someone; recorded the wrong way, it counts for you instead of against you.',
  'زوّد على الحسبة': 'Add to the calculation',
  'علّم على اللي عايز تحسبه معاك.': 'Tick what you want counted with you.',
  'الباقي ليك عند الناس': 'What others still owe you',
  'الدهب': 'Gold',
  'بسعر البيع النهارده، واللي ملوش سعر بتمن شرايته': 'At today’s selling price; anything without a price at its purchase price',
  'بسعر البيع لعيارها، واللي ملوش سعر بتمن شرايته': 'At its purity’s selling price; anything without a price at its purchase price',
  'الأسهم (البورصة)': 'Stocks (EGX)',
  'بآخر سعر تلقائي (متأخر حوالي ربع ساعة)': 'At the latest automatic price (about 15 minutes late)',
  'بالمبلغ الأصلي من غير العائد': 'At the principal, without returns',
  'السحابات (الادخار)': 'Savings clouds',
  'بقيمتها الحالية': 'At their current value',
  'حصتك من القيمة التقديرية، والأقساط اللي باقية عليها بتتخصم معاها': 'Your share of the estimated value, with the installments still owed on them subtracted',
  'مفيش حاجة مسجلة': 'Nothing recorded',
  'رصيد المحافظ واللي علّمت عليه': 'Wallet balances and what you ticked',
  'اللي عليك والخارج في الفترة + أقساط الأصول': 'What you owe and spend in the period + asset installments',
  // The bar's tabs: «عم فلوس» is the assistant, «العمليات» the first row of «المزيد» (not in en.ts)
  'مساعدك الذكي': 'Your AI assistant',
  'افتح عم فلوس': 'Open Uncle Money',
  'تقدر تسأله مثلاً': 'You could ask him',
  'مساعد الاستثمار الذكي لم يُبنَ بعد. هذه حالة عم فلوس، المساعد الذكي الحالي.': 'The AI investment assistant isn’t built yet. This is the state of Uncle Money, the current AI assistant.',
  'تعليقات عم فلوس': 'Uncle Money’s comments',
  'كل اللي دخل وطلع في الشهر، يوم بيوم': 'Everything in and out this month, day by day',
  // «المزيد» in five sections, «الإعدادات», «التحليل» and «المساعدة» (not in en.ts)
  'الثروة': 'Wealth',
  'التقارير والتحليل': 'Reports & analysis',
  'تاني': 'Other',
  'الإشعارات وبياناتك واللغة والحساب': 'Notifications, your data, language and account',
  'التحليل': 'Analysis',
  'التوقع': 'Forecast',
  'المساعدة': 'Help',
  'دليل الاستخدام وطريقة حساب الأرقام': 'The user guide and how the numbers are calculated',
  'العملات وأسعار الصرف': 'Currencies & exchange rates',
  'عملة الحساب والأسعار التلقائية': 'Account currency and automatic rates',
  'بتتحدّث تلقائياً مرتين في اليوم': 'Updated automatically twice a day',
  'تصنيفات المصروفات ومصادر الدخل': 'Expense categories and income sources',
  'كل التحويلات': 'All transfers',
  'الأصول والالتزامات وصافي السيولة': 'Assets, liabilities and net liquidity',
  'المحافظ والأسهم والسوق وذكاء الاستثمار': 'Portfolios, stocks, the market and investment intelligence',
  'ملخص الشهر وتوقع التدفق النقدي والصحة المالية': 'The month at a glance, cash-flow forecast and financial health',
  // An expense paid with a credit card (not in en.ts)
  'المستحق على البطاقة': 'Due on the card',
  // «صافي السيولة» over a period with the money coming (not in en.ts)
  '3 شهور': '3 months',
  'الأرصدة حتى {0}، واللي جاي لك واللي عليك لحد {1}': 'Balances as of {0}; money coming and what you owe until {1}',
  'تعذر تحميل اللي جاي لك واللي عليك في الفترة — الناتج من غيرهم.': 'Couldn’t load the money coming and what you owe in the period — the result leaves them out.',
  'فلوس عليك في الفترة': 'What you owe in the period',
  'لحد {0}: سداد الكروت وأقساط القروض والديون اللي ميعادها جوه الفترة، والمتأخر منها. اللي ميعاده بعد كده مش محسوب. شيل العلامة من اللي مش عايز تحسبه.': 'Until {0}: card payments, loan installments and debts due within the period, and the late ones. Anything due later is not counted. Untick what you don’t want to count.',
  'تعذر تحميل اللي عليك في الفترة — الناتج من غيره.': 'Couldn’t load what you owe in the period — the result leaves it out.',
  'مفيش حاجة عليك ميعادها في الفترة دي.': 'Nothing you owe falls due in this period.',
  'متأخر — لسه ما اتدفعش': 'Late — not paid yet',
  'لسه ما نزلش في كشف': 'Not on a statement yet',
  // The assistant on a free-tier key, and its daily allowance (also in en.ts; the bundled assets/en.json is older)
  'يعمل عم فلوس حالياً على الباقة المجانية من المزود: قد يستخدم المزود سؤالك والإجابة وملخص أرقامك لتحسين منتجاته، وقد يقرؤها موظفون لديه. لا تكتب في أسئلتك ما لا تريد مشاركته.': 'Uncle Money currently runs on the provider’s free tier: the provider may use your question, the answer and the summary of your figures to improve its products, and its staff may read them. Don’t write anything in your questions you don’t want to share.',
  'استخدمت أسئلتك المتاحة اليوم. يتجدد الحد غداً.': 'You have used today’s questions. The limit renews tomorrow.',
  // The assistant for Pro only (also in en.ts)
  'المساعد الذكي متاح لمشتركي Pro فقط. اشترك في Pro من صفحة «الاشتراك».': 'The AI assistant is for Pro subscribers only. Subscribe to Pro from the Subscription page.',
  'عم فلوس — لمشتركي Pro': 'Uncle Money — for Pro subscribers',
  'محادثاتك السابقة محفوظة: يمكنك قراءتها أو حذفها. اشترك في Pro لتسأل من جديد.': 'Your earlier conversations are kept: you can read or delete them. Subscribe to Pro to ask again.',
  'اسأل عن أموالك بكلماتك واحصل على إجابة من أرقامك، أو اطلب منه تجهيز عملية لتراجعها وتؤكدها. متاح لمشتركي Pro وفي التجربة المجانية.': 'Ask about your money in your own words and get an answer from your figures, or ask it to prepare an entry for you to review and confirm. Available to Pro subscribers and during the free trial.',
  'لمشتركي Pro': 'Pro only',
  // The evening reminder on a day without a recorded expense (also in en.ts)
  'تذكير المصروفات اليومي': 'Daily expense reminder',
  'كل مساء لم تسجّل في يومه أي مصروف': 'On the evening of a day with no recorded expense',
  'امتى آخر مرة راجعت فيها مصروفك؟': 'When did you last go over your spending?',
  'لسه ما سجّلتش أي مصروف. ابدأ بمصاريف النهارده.': 'You haven’t recorded an expense yet. Start with today’s.',
  'آخر مصروف سجّلته كان امبارح. سجّل مصاريف النهارده قبل ما تنساها.': 'You last recorded an expense yesterday. Add today’s before you forget them.',
  'من غير ميعاد سداد': 'No due date',
  'فلوس جاية لك': 'Money coming to you',
  'لحد {0}، من غير اللي شلت علامته': 'Until {0}, without the ones you unticked',
  'من {0} لحد {1}: المرتب والدخل المتكرر وقبض الجمعيات وعوائد الشهادات والفريلانس اللي لسه ما اتسجلتش. شيل العلامة من اللي مش عايز تحسبه.': 'From {0} to {1}: the salary, recurring income, association payouts, certificate returns and freelance payments not recorded yet. Untick what you don\'t want to count.',
  'تعذر تحميل الفلوس الجاية — الناتج من غيرها.': 'Couldn\'t load the money coming — the result leaves it out.',
  'مفيش فلوس جاية متسجلة في الفترة دي.': 'No money coming is scheduled in this period.',
  'متأخر — لسه ما اتسجلش': 'Late — not recorded yet',
  '{0} بعملة تانية مش محسوبين هنا.': '{0} in another currency are not counted here.',
  'رصيد المحافظ والفلوس الجاية واللي علّمت عليه': 'Wallet balances, money coming and what you ticked',
  'رصيد المحافظ + الفلوس الجاية − (سداد الكروت + الديون والأقساط + الفلوس الخارجة + مصروفك اليومي المتوقع) في الفترة + اللي علّمت عليه = الناتج. المتأخر بيتحسب، والدين اللي من غير ميعاد سداد بيتحسب كمان، واللي ميعاده بعد الفترة مش محسوب. أوطى رصيد محسوب يوم بيوم زي «توقع التدفق النقدي».': 'Wallet balances + money coming − (card payments + debts and installments + money going out + your expected daily spending) in the period + what you ticked = the result. Late items count, a debt with no due date counts too, and anything due after the period does not. The lowest balance is worked out day by day, as in the «cash-flow forecast».',
  'أوطى رصيد في الفترة: {0} يوم {1}': 'Lowest balance in the period: {0} on {1}',
  'هتبقى تحت الصفر من يوم {0}': 'You go below zero from {0}',
  'تعذر تحميل مصروفك اليومي المتوقع — الناتج من غيره.': 'Couldn’t load your expected daily spending — the result leaves it out.',
  'شهر بشهر': 'Month by month',
  'رصيدك المتوقع آخر كل شهر، وأوطى رصيد فيه.': 'Your expected balance at the end of each month, and its lowest point.',
  'آخر {0}': 'End of {0}',
  'أوطى رصيد: {0} يوم {1}': 'Lowest: {0} on {1}',
  'فلوس خارجة': 'Money going out',
  'المصاريف المتكررة وأقساط الجمعيات لحد {0}، من غير اللي شلت علامته': 'Recurring expenses and association installments until {0}, without the ones you unticked',
  'مصروفك اليومي المتوقع': 'Your expected daily spending',
  '{0} يوم × {1}': '{0} days × {1}',
  'من {0} لحد {1}: المصاريف المتكررة (فواتير واشتراكات) وأقساط الجمعيات اللي لسه ما اتسجلتش، ومصروفك اليومي المتوقع. شيل العلامة من اللي مش عايز تحسبه.': 'From {0} to {1}: recurring expenses (bills and subscriptions) and association installments not recorded yet, and your expected daily spending. Untick what you don’t want to count.',
  'تعذر تحميل الفلوس الخارجة — الناتج من غيرها.': 'Couldn’t load the money going out — the result leaves it out.',
  'مفيش فلوس خارجة متسجلة في الفترة دي.': 'No money going out is scheduled in this period.',
  '{0} يوم × {1} — متوسط صرفك في اليوم، من غير المصاريف المتكررة': '{0} days × {1} — your average day of spending, without recurring expenses',
};

const _arabicMonths = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
const _englishMonths = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
// DateTime.weekday order: Monday first.
const _arabicDays = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
const _englishShortDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _englishShortMonths = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// The web app's whole dictionary (packages/shared/src/i18n/en.ts, bundled as
/// assets/en.json): the English of texts the server sends in Arabic (challenge
/// names, error messages, labels) that the app's own table does not list.
/// Loaded once at launch ([loadServerEnglish]); empty until then.
Map<String, String> _serverEnglish = const {};

Future<void> loadServerEnglish(AssetBundle bundle) async {
  try {
    final m = jsonDecode(await bundle.loadString('assets/en.json')) as Map<String, dynamic>;
    _serverEnglish = {for (final e in m.entries) if (e.value is String) e.key: e.value as String};
  } catch (_) {
    // Without it, server texts stay in Arabic in English mode.
  }
}

extension Tr on BuildContext {
  bool get isEnglish => Localizations.localeOf(this).languageCode == 'en';

  /// `t('ادخار في {0}', ['ديسمبر'])` — the Arabic text in Arabic, its English in English.
  String t(String arabic, [List<Object> args = const []]) {
    var text = isEnglish ? (_en[arabic] ?? _serverEnglish[arabic] ?? arabic) : arabic;
    for (var i = 0; i < args.length; i++) {
      text = text.replaceAll('{$i}', '${args[i]}');
    }
    return text;
  }

  /// «ديسمبر 2026» / «December 2026».
  String monthLabel(int year, int month) => '${(isEnglish ? _englishMonths : _arabicMonths)[month - 1]} $year';

  /// «5 ديسمبر» / «Dec 5» — Latin digits in both languages, like the web (ar-EG-u-nu-latn).
  /// A day heading for grouped lists: «اليوم» · «أمس» · «الأحد، 30 نوفمبر» / «Sun, Nov 30».
  String dayLabel(DateTime d, DateTime now) {
    // Calendar days in UTC, so a daylight-saving change can't shift the count.
    final diff = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
    if (diff == 0) return t('اليوم');
    if (diff == 1) return t('أمس');
    return isEnglish ? '${_englishShortDays[d.weekday - 1]}, ${shortDate(d)}' : '${_arabicDays[d.weekday - 1]}، ${shortDate(d)}';
  }

  /// «الأحد» / «Sunday».
  String weekday(DateTime d) => t(_arabicDays[d.weekday - 1]);

  /// A day heading of «العمليات» (web): «اليوم · 5 ديسمبر» · «الأحد · 30 نوفمبر».
  String dayHeading(DateTime d, DateTime now) {
    final diff = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
    final day = diff == 0 ? t('اليوم') : (diff == 1 ? t('أمس') : weekday(d));
    return '$day · ${shortDate(d)}';
  }

  /// «5 ديسمبر 2026» / «Dec 5, 2026».
  String longDate(DateTime d) => isEnglish ? '${shortDate(d)}, ${d.year}' : '${shortDate(d)} ${d.year}';

  /// «5 ديسمبر 2026، 14:05» / «Dec 5, 2026, 14:05» — Latin digits, 24-hour.
  String timestamp(DateTime d) => '${longDate(d)}${isEnglish ? ',' : '،'} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  /// «1,234» — Latin digits, grouped.
  String count(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

  String shortDate(DateTime d) => isEnglish ? '${_englishShortMonths[d.month - 1]} ${d.day}' : '${d.day} ${_arabicMonths[d.month - 1]}';
}
