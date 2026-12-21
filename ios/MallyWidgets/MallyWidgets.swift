import SwiftUI
import WidgetKit

// The home-screen widgets on iPhone: «فاضل كام» (what you can spend today, «+ مصروف» and the month's top categories),
// «عم فلوس» (his last comment) and «مصروف» (small: one tap opens the expense form). The app writes what to show in the App Group (packages/mally_widgets); nothing is
// computed here and nothing leaves the phone. Amounts are hidden while the app lock is on.

private let appGroup = "group.app.mali.mally"

private struct Category: Decodable {
    let id: Int
    let label: String
}

private struct SpendData: Decodable {
    var rtl: Bool?
    var title: String?
    var days: String?
    var caption: String?
    var amount: String?
    var hasProgress: Bool?
    var progress: Int?
    var progressLabel: String?
    var hiddenText: String?
    var addLabel: String?
    var categories: [Category]?
}

private struct UncleData: Decodable {
    var rtl: Bool?
    var title: String?
    var text: String?
    var time: String?
    var hiddenText: String?
    var emptyText: String?
}

private func load<T: Decodable>(_ kind: String) -> T? {
    guard let data = UserDefaults(suiteName: appGroup)?.data(forKey: "mally_widgets.\(kind)") else { return nil }
    return try? JSONDecoder().decode(T.self, from: data)
}

private var amountsHidden: Bool { UserDefaults(suiteName: appGroup)?.bool(forKey: "mally_widgets.hidden") ?? false }

private func link(_ action: String) -> URL { URL(string: "mally-widget://\(action)")! }

private let green = LinearGradient(colors: [Color(red: 0.02, green: 0.31, blue: 0.23), Color(red: 0.02, green: 0.37, blue: 0.27), Color(red: 0.06, green: 0.46, blue: 0.43)], startPoint: .topLeading, endPoint: .bottomTrailing)
private let greenGold = LinearGradient(colors: [Color(red: 0.02, green: 0.31, blue: 0.23), Color(red: 0.02, green: 0.37, blue: 0.27), Color(red: 0.57, green: 0.25, blue: 0.05)], startPoint: .topLeading, endPoint: .bottomTrailing)
private let gold = Color(red: 0.98, green: 0.75, blue: 0.14)
private let brown = Color(red: 0.47, green: 0.21, blue: 0.06)

// ---------------------------------------------------------------- timeline

struct Entry: TimelineEntry {
    let date: Date
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(Entry(date: Date())) }
    // The app reloads the widgets whenever it sends new figures; no schedule of our own.
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        completion(Timeline(entries: [Entry(date: Date())], policy: .never))
    }
}

private extension View {
    @ViewBuilder func widgetBackground(_ background: LinearGradient) -> some View {
        if #available(iOS 17.0, *) {
            containerBackground(for: .widget) { background }
        } else {
            self.padding().background(background)
        }
    }
}

// ---------------------------------------------------------------- «فاضل كام»

struct SpendView: View {
    let entry: Entry

    var body: some View {
        let d: SpendData? = load("spend")
        let hidden = amountsHidden
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(d?.title ?? "مالي").font(.system(size: 13, weight: .bold)).foregroundColor(.white)
                Spacer()
                Text(d?.days ?? "").font(.system(size: 12)).foregroundColor(.white.opacity(0.8))
            }
            Text(d?.caption ?? "افتح مالي عشان يتحدّث").font(.system(size: 12)).foregroundColor(.white.opacity(0.8))
            Text(d == nil ? "—" : hidden ? "••••" : (d?.amount ?? "—"))
                .font(.system(size: 26, weight: .bold)).foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.6)
            if let d = d, !hidden, d.hasProgress == true {
                ProgressView(value: Double(d.progress ?? 0), total: 100).tint(gold)
                Text(d.progressLabel ?? "").font(.system(size: 11)).foregroundColor(.white.opacity(0.8)).lineLimit(1)
            } else if hidden, let d = d {
                Text(d.hiddenText ?? "").font(.system(size: 11)).foregroundColor(.white.opacity(0.8)).lineLimit(1)
            }
            Spacer(minLength: 2)
            HStack(spacing: 6) {
                Link(destination: link("expense")) {
                    Text(d?.addLabel ?? "+").font(.system(size: 13, weight: .bold)).foregroundColor(brown)
                        .padding(.horizontal, 12).frame(height: 30).background(gold).clipShape(RoundedRectangle(cornerRadius: 14))
                }
                ForEach(Array((d?.categories ?? []).prefix(3).enumerated()), id: \.offset) { _, c in
                    Link(destination: link("expense?category=\(c.id)")) {
                        Text(c.label).font(.system(size: 12)).foregroundColor(.white).lineLimit(1)
                            .padding(.horizontal, 6).frame(maxWidth: .infinity).frame(height: 30)
                            .background(Color.white.opacity(0.2)).clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                }
            }
        }
        .environment(\.layoutDirection, (d?.rtl ?? true) ? .rightToLeft : .leftToRight)
        .widgetURL(link("open"))
        .widgetBackground(green)
    }
}

struct SpendWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MallySpend", provider: Provider()) { entry in SpendView(entry: entry) }
            .configurationDisplayName("مالي · فاضل كام")
            .description("تقدر تصرف كام النهارده، وزرار تسجيل مصروف")
            .supportedFamilies([.systemMedium])
    }
}

// ---------------------------------------------------------------- «عم فلوس»

struct UncleView: View {
    let entry: Entry

    var body: some View {
        let d: UncleData? = load("uncle")
        let text = d?.text ?? ""
        HStack(alignment: .top, spacing: 10) {
            Text("ف").font(.system(size: 18, weight: .bold)).foregroundColor(brown).frame(width: 36, height: 36).background(gold).clipShape(Circle())
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(d?.title ?? "عم فلوس").font(.system(size: 14, weight: .bold)).foregroundColor(.white)
                    Spacer()
                    Text(d?.time ?? "").font(.system(size: 11)).foregroundColor(.white.opacity(0.7))
                }
                Text(d == nil ? "افتح مالي عشان يتحدّث" : text.isEmpty ? (d?.emptyText ?? "") : amountsHidden ? (d?.hiddenText ?? "") : text)
                    .font(.system(size: 14)).foregroundColor(.white).lineLimit(5)
            }
        }
        .environment(\.layoutDirection, (d?.rtl ?? true) ? .rightToLeft : .leftToRight)
        .widgetURL(link("notifications"))
        .widgetBackground(greenGold)
    }
}

struct UncleWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MallyUncle", provider: Provider()) { entry in UncleView(entry: entry) }
            .configurationDisplayName("مالي · عم فلوس")
            .description("آخر تعليق لعم فلوس على مصروفك")
            .supportedFamilies([.systemMedium, .systemLarge])
    }
}

// ---------------------------------------------------------------- «مصروف» (small)

/// One tap opens the expense form; no figures, so nothing to hide while the app lock is on.
struct ExpenseView: View {
    let entry: Entry

    var body: some View {
        VStack(spacing: 8) {
            Text("+").font(.system(size: 30, weight: .bold)).foregroundColor(Color(red: 0.02, green: 0.31, blue: 0.23))
                .frame(width: 54, height: 54).background(gold).clipShape(RoundedRectangle(cornerRadius: 16))
            Text("مصروف").font(.system(size: 14, weight: .bold)).foregroundColor(.white)
        }
        .widgetURL(link("expense"))
        .widgetBackground(green)
    }
}

struct ExpenseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MallyExpense", provider: Provider()) { entry in ExpenseView(entry: entry) }
            .configurationDisplayName("مالي · مصروف")
            .description("ضغطة واحدة لتسجيل مصروف")
            .supportedFamilies([.systemSmall])
    }
}

@main
struct MallyWidgetsBundle: WidgetBundle {
    var body: some Widget {
        SpendWidget()
        UncleWidget()
        ExpenseWidget()
    }
}
