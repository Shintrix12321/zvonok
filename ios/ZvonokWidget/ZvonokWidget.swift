import SwiftUI
import UIKit
import WidgetKit

// Виджет «Звонок» для iOS.
//
// Как подключить (нужен Mac + Xcode):
// 1. File → New → Target → Widget Extension, имя `ZvonokWidget`,
//    снять «Include Configuration Intent».
// 2. Заменить созданные файлы этим файлом.
// 3. В Signing & Capabilities у Runner и ZvonokWidget добавить App Group
//    `group.ru.zvonok.zvonok`.
// 4. В Runner → Info → URL Types ничего не нужно, а ATS-исключение
//    для ishnk.ru уже есть в Info.plist.
// 5. Собрать: данные из Flutter приходят в UserDefaults этой группы
//    под ключом `payload` (см. lib/services/widget_service.dart).

private let appGroup = "group.ru.zvonok.zvonok"

struct ZvonokEntry: TimelineEntry {
    let date: Date
    let payload: Payload?
}

struct Payload: Decodable {
    let header: String
    let day: String
    let subject: String
    let meta: String
    let timeStart: String
    let timeEnd: String
    let chip: String
    let nowTitle: String
    let nowSubtitle: String
    let afterSubject: String
    let afterTime: String
    let accent: String
    let dots: [Bool]
    let todayIndex: Int
    let showDate: Bool
    let showDots: Bool
    let showNowNext: Bool
    let textSize: Int
    let nowIsLesson: Bool
}

struct ZvonokProvider: TimelineProvider {
    func placeholder(in context: Context) -> ZvonokEntry {
        ZvonokEntry(date: Date(), payload: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (ZvonokEntry) -> Void) {
        completion(ZvonokEntry(date: Date(), payload: loadPayload()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ZvonokEntry>) -> Void) {
        let entry = ZvonokEntry(date: Date(), payload: loadPayload())
        let next = Calendar.current.date(byAdding: .minute, value: 20, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func loadPayload() -> Payload? {
        guard
            let defaults = UserDefaults(suiteName: appGroup),
            let raw = defaults.string(forKey: "payload"),
            let data = raw.data(using: .utf8)
        else { return nil }
        return try? JSONDecoder().decode(Payload.self, from: data)
    }
}

struct ZvonokWidgetView: View {
    let entry: ZvonokEntry

    private var gold: Color {
        Color(hex: entry.payload?.accent ?? "#D49A35")
    }

    private var ink: Color { Color(hex: "#2B1B04") }
    private var softInk: Color { Color(hex: "#7A5320") }

    private var subjectSize: CGFloat {
        switch entry.payload?.textSize ?? 1 {
        case 0: return 15
        case 2: return 20
        default: return 17
        }
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            gold.opacity(0.92).blend(with: .white, amount: 0.35),
                            gold,
                            gold.blend(with: .black, amount: 0.2),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [.white.opacity(0.28), .clear],
                        startPoint: .top,
                        endPoint: .center
                    )
                )

            if let data = entry.payload {
                content(data)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("ЗВОНОК").font(.system(size: 9, weight: .semibold)).kerning(1.2)
                    Text("Открой приложение").font(.system(size: 17, weight: .semibold))
                    Text("Расписание появится здесь")
                        .font(.system(size: 11))
                }
                .foregroundColor(ink)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .padding(16)
            }
        }
        .widgetContainerBackground()
    }

    @ViewBuilder
    private func content(_ data: Payload) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(data.header)
                    .font(.system(size: 8.5, weight: .semibold))
                    .kerning(1.1)
                    .foregroundColor(softInk)
                    .lineLimit(1)

                if data.showDate {
                    Text("\(data.day) · \(data.timeStart)")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(softInk)
                        .lineLimit(1)
                }

                Text(data.subject)
                    .font(.system(size: subjectSize, weight: .semibold))
                    .foregroundColor(ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)

                Text(data.meta)
                    .font(.system(size: 10.5))
                    .foregroundColor(softInk)
                    .lineLimit(1)

                if data.showDots {
                    HStack(spacing: 4) {
                        ForEach(Array(data.dots.prefix(7).enumerated()), id: \.offset) { index, on in
                            Circle()
                                .fill(ink)
                                .opacity(index == data.todayIndex ? 0.95 : (on ? 0.6 : 0.18))
                                .frame(width: index == data.todayIndex ? 5.5 : 4.5,
                                       height: index == data.todayIndex ? 5.5 : 4.5)
                        }
                    }
                    .padding(.top, 3)
                }

                Spacer(minLength: 0)
            }

            if data.showNowNext {
                VStack(alignment: .leading, spacing: 4) {
                    Text(data.nowIsLesson ? "СЕЙЧАС ИДЁТ" : "СЕЙЧАС")
                        .font(.system(size: 7.5, weight: .semibold))
                        .kerning(0.8)
                        .foregroundColor(softInk)
                        .lineLimit(1)

                    Text(data.nowTitle)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(ink)
                        .lineLimit(3)

                    Text(data.chip)
                        .font(.system(size: 9.5))
                        .foregroundColor(softInk)
                        .lineLimit(2)
                }
                .padding(9)
                .frame(width: 104, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.white.opacity(0.22))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(Color.white.opacity(0.3), lineWidth: 0.6)
                        )
                )
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}

@main
struct ZvonokWidget: Widget {
    let kind = "ZvonokWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ZvonokProvider()) { entry in
            ZvonokWidgetView(entry: entry)
        }
        .configurationDisplayName("Звонок")
        .description("Следующая пара, обратный отсчёт и неделя.")
        .supportedFamilies([.systemMedium])
    }
}

private extension View {
    @ViewBuilder
    func widgetContainerBackground() -> some View {
        if #available(iOS 17.0, *) {
            containerBackground(for: .widget) { Color.clear }
        } else {
            self
        }
    }
}

private extension Color {
    init(hex: String) {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") { value.removeFirst() }
        guard value.count == 6, let number = UInt32(value, radix: 16) else {
            self = Color(red: 0.83, green: 0.6, blue: 0.21)
            return
        }
        self = Color(
            red: Double((number >> 16) & 0xFF) / 255,
            green: Double((number >> 8) & 0xFF) / 255,
            blue: Double(number & 0xFF) / 255
        )
    }

    func blend(with other: Color, amount: Double) -> Color {
        let components = UIColor(self).cgColor.components ?? [0, 0, 0, 1]
        let others = UIColor(other).cgColor.components ?? [1, 1, 1, 1]
        return Color(
            red: Double(components[0]) * (1 - amount) + Double(others[0]) * amount,
            green: Double(components[1]) * (1 - amount) + Double(others[1]) * amount,
            blue: Double(components[2]) * (1 - amount) + Double(others[2]) * amount
        )
    }
}
