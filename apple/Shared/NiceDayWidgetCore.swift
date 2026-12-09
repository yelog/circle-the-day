import CoreGraphics
import CryptoKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

private extension CodingUserInfoKey {
    static let allowsInvalidWidgetBackground = CodingUserInfoKey(
        rawValue: "NiceDayWidgetAllowsInvalidBackground"
    )!
}

struct NiceDayWidgetBackground: Decodable, Equatable {
    enum Tone: String, Decodable, Equatable {
        case light, dark
    }

    let id: String
    let tone: Tone
    let scrim: Int

    private struct Preset {
        let tone: Tone
        let scrim: Int
    }

    private static let presets: [String: Preset] = [
        "mist": Preset(tone: .light, scrim: 104),
        "coast": Preset(tone: .light, scrim: 74),
        "dune": Preset(tone: .light, scrim: 77),
        "moon": Preset(tone: .dark, scrim: 65),
    ]
    private static let presetIDs = Set(presets.keys)
    static let photoScrim = 96

    private enum Keys: String, CodingKey { case id, tone, scrim }

    init(id: String, tone: Tone, scrim: Int) {
        self.id = id
        self.tone = tone
        self.scrim = scrim
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: Keys.self)
        let id = try fields.decode(String.self, forKey: .id)
        guard Self.isValidID(id) else {
            throw WidgetStoreError.invalidPayload
        }
        let tone = try fields.decode(Tone.self, forKey: .tone)
        let scrim = try fields.decode(Int.self, forKey: .scrim)
        guard (0...255).contains(scrim) else {
            throw WidgetStoreError.invalidPayload
        }
        self.id = id
        self.tone = tone
        self.scrim = scrim
    }

    static func isValidID(_ id: String) -> Bool {
        presetIDs.contains(id) || isPhotoID(id)
    }

    static func isPresetID(_ id: String) -> Bool {
        presetIDs.contains(id)
    }

    static func preset(_ id: String) -> Self? {
        guard let preset = presets[id] else { return nil }
        return Self(id: id, tone: preset.tone, scrim: preset.scrim)
    }

    static func photoID(for data: Data) -> String {
        "photo-" + SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private static func isPhotoID(_ id: String) -> Bool {
        let bytes = Array(id.utf8)
        guard bytes.count == 70, Array(bytes.prefix(6)) == Array("photo-".utf8) else {
            return false
        }
        return bytes.dropFirst(6).allSatisfy {
            (48...57).contains($0) || (97...102).contains($0)
        }
    }
}

struct NiceDayWidgetArtwork {
    let background: NiceDayWidgetBackground
    let image: CGImage

    var tone: NiceDayWidgetBackground.Tone { background.tone }
    var scrim: Int { background.scrim }
}

struct NiceDayWidgetSnapshot {
    let document: NiceDayWidgetDocument
    let artwork: NiceDayWidgetArtwork?
    let hasStoredDocument: Bool

    init(document: NiceDayWidgetDocument,
         artwork: NiceDayWidgetArtwork?,
         hasStoredDocument: Bool = true) {
        self.document = document
        self.artwork = artwork
        self.hasStoredDocument = hasStoredDocument
    }

    static let empty = NiceDayWidgetSnapshot(
        document: .year,
        artwork: nil,
        hasStoredDocument: false
    )
}

enum NiceDayWidgetLink {
    static func event(_ id: String?) -> URL? {
        guard let id = id?.trimmingCharacters(in: .whitespacesAndNewlines),
              !id.isEmpty else {
            return nil
        }
        var components = URLComponents()
        components.scheme = "niceday"
        components.host = "event"
        components.queryItems = [URLQueryItem(name: "id", value: id)]
        return components.url
    }

    static func eventID(from url: URL) -> String? {
        guard url.scheme?.lowercased() == "niceday",
              url.host?.lowercased() == "event",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let id = components.queryItems?
                .first(where: { $0.name == "id" })?
                .value?
                .trimmingCharacters(in: .whitespacesAndNewlines),
              !id.isEmpty
        else {
            return nil
        }
        return id
    }
}

enum NiceDayWidgetBackgroundSelection: String, CaseIterable, Equatable {
    case follow
    case paper
    case mist
    case coast
    case dune
    case moon
    case photo

    var presetID: String? {
        switch self {
        case .mist, .coast, .dune, .moon:
            return rawValue
        case .follow, .paper, .photo:
            return nil
        }
    }
}

enum NiceDayWidgetBackgroundResolver {
    static func artwork(
        for selection: NiceDayWidgetBackgroundSelection,
        photoData: Data?,
        snapshot: NiceDayWidgetSnapshot,
        presetImage: (String) -> CGImage? = {
            NiceDayWidgetStore.presetImage(for: $0)
        },
        photoArtwork: (Data) -> NiceDayWidgetArtwork? = {
            NiceDayWidgetStore.photoArtwork(from: $0)
        }
    ) -> NiceDayWidgetArtwork? {
        switch selection {
        case .follow:
            return followArtwork(snapshot: snapshot, presetImage: presetImage)
        case .paper:
            return nil
        case .photo:
            guard let photoData, let artwork = photoArtwork(photoData) else {
                return followArtwork(snapshot: snapshot, presetImage: presetImage)
            }
            return artwork
        case .mist, .coast, .dune, .moon:
            guard let id = selection.presetID,
                  let background = NiceDayWidgetBackground.preset(id),
                  let image = presetImage(id)
            else {
                return followArtwork(snapshot: snapshot, presetImage: presetImage)
            }
            return NiceDayWidgetArtwork(background: background, image: image)
        }
    }

    private static func followArtwork(
        snapshot: NiceDayWidgetSnapshot,
        presetImage: (String) -> CGImage?
    ) -> NiceDayWidgetArtwork? {
        if let artwork = snapshot.artwork { return artwork }
        if !snapshot.hasStoredDocument {
            guard let background = NiceDayWidgetBackground.preset("moon"),
                  let image = presetImage("moon")
            else {
                return nil
            }
            return NiceDayWidgetArtwork(background: background, image: image)
        }
        guard let background = snapshot.document.background,
              NiceDayWidgetBackground.isPresetID(background.id),
              let image = presetImage(background.id)
        else {
            return nil
        }
        return NiceDayWidgetArtwork(background: background, image: image)
    }
}

enum WidgetCountFormat: Equatable {
    case automatic
    case days
    case weeks
    case months

    init(wireValue: String?) {
        switch wireValue {
        case "days": self = .days
        case "weeks": self = .weeks
        case "months": self = .months
        default: self = .automatic
        }
    }

    fileprivate func resolved(distance: Int, automaticWeeks: Bool) -> Self {
        guard self == .automatic else { return self }
        return automaticWeeks && distance >= 7 ? .weeks : .days
    }
}

enum NiceDayWidgetPayload: Decodable {
    case year
    case empty
    case countdown(String, WidgetDay, WidgetCountFormat = .automatic)
    case due(String, WidgetDay, WidgetCountFormat = .automatic)
    case anniversary(String, WidgetDay, WidgetCountFormat = .automatic)
    case monthly(String, WidgetDay, WidgetCountFormat = .automatic)
    case lunar(String, [WidgetDay], WidgetCountFormat = .automatic, monthly: Bool = false)

    private enum Kind: String, Decodable { case year, empty, countdown, due, anniversary, monthly, lunar }
    private enum Keys: CodingKey { case kind, title, date, dates, format, monthly }

    var isYear: Bool {
        if case .year = self { return true }
        return false
    }

    var isYearOrEmpty: Bool {
        switch self {
        case .year, .empty:
            return true
        default:
            return false
        }
    }

    var pickerTitle: String? {
        switch self {
        case .year, .empty:
            return nil
        case let .countdown(title, _, _),
             let .due(title, _, _),
             let .anniversary(title, _, _),
             let .monthly(title, _, _),
             let .lunar(title, _, _, _):
            return title
        }
    }

    var pickerSubtitle: String? {
        switch self {
        case .year, .empty:
            return nil
        case let .countdown(_, date, _), let .due(_, date, _):
            return date.label
        case let .anniversary(_, date, _):
            return "\(date.label) · 每年"
        case let .monthly(_, date, _):
            return "每月 \(date.day) 日"
        case let .lunar(_, dates, _, monthly):
            let today = WidgetDay(localDate: Date(), in: .current)
            if monthly {
                guard let next = dates.first(where: { $0 >= today }) else { return "农历每月" }
                return "\(next.label) · 农历每月"
            }
            guard let next = dates.first(where: { $0 >= today }) else { return "农历 · 每年" }
            return "\(next.label) · 农历每年"
        }
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: Keys.self)
        let kind = try fields.decode(Kind.self, forKey: .kind)
        if kind == .year {
            self = .year
            return
        }
        if kind == .empty {
            self = .empty
            return
        }
        let title = try fields.decode(String.self, forKey: .title)
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw WidgetStoreError.invalidPayload
        }
        let format = WidgetCountFormat(
            wireValue: try? fields.decode(String.self, forKey: .format)
        )
        switch kind {
        case .year: self = .year
        case .empty: self = .empty
        case .countdown:
            self = .countdown(
                title,
                try fields.decode(WidgetDay.self, forKey: .date),
                format
            )
        case .due:
            self = .due(
                title,
                try fields.decode(WidgetDay.self, forKey: .date),
                format
            )
        case .anniversary:
            self = .anniversary(
                title,
                try fields.decode(WidgetDay.self, forKey: .date),
                format
            )
        case .monthly:
            self = .monthly(title, try fields.decode(WidgetDay.self, forKey: .date), format)
        case .lunar:
            self = .lunar(
                title,
                try fields.decode([WidgetDay].self, forKey: .dates),
                format,
                monthly: (try? fields.decode(Bool.self, forKey: .monthly)) ?? false
            )
        }
    }

    func card(on date: Date, in timeZone: TimeZone = .current) -> WidgetCard {
        let today = WidgetDay(localDate: date, in: timeZone)
        switch self {
        case .year:
            return WidgetYearProgress.card(for: today)
        case .empty:
            return WidgetCard(
                title: "圈个日子",
                lead: "还没有日子",
                metric: .empty,
                dateLabel: "打开 App 添加",
                detail: ""
            )
        case let .countdown(title, target, format):
            return .event(
                title,
                label: "倒数日",
                target: target,
                today: today,
                format: format
            )
        case let .due(title, target, format):
            return .event(
                title,
                label: "预产日期",
                target: target,
                today: today,
                format: format,
                automaticWeeks: true
            )
        case let .anniversary(title, start, format):
            return .event(
                title,
                label: "纪念日",
                target: nextAnnualDate(from: start, onOrAfter: today),
                today: today,
                format: format
            )
        case let .monthly(title, start, format):
            return .event(title, label: "每月 \(start.day) 日",
                          target: nextMonthlyDate(from: start, onOrAfter: today),
                          today: today, format: format)
        case let .lunar(title, dates, format, monthly):
            let label = monthly ? "农历每月" : "农历纪念日"
            guard let target = dates.first(where: { $0 >= today }) else {
                return WidgetCard(title: title, lead: label, metric: .update,
                                  dateLabel: "打开 App 更新", detail: "")
            }
            return .event(
                title,
                label: label,
                target: target,
                today: today,
                format: format
            )
        }
    }

    func agendaItem(on today: WidgetDay, eventID: String? = nil) -> WidgetAgendaItem? {
        switch self {
        case .year, .empty:
            return nil
        case let .countdown(title, target, format):
            return .event(
                title,
                target: target,
                today: today,
                format: format,
                eventID: eventID
            )
        case let .due(title, target, format):
            return .event(
                title,
                target: target,
                today: today,
                format: format,
                automaticWeeks: true,
                eventID: eventID
            )
        case let .anniversary(title, start, format):
            return .event(
                title,
                target: nextAnnualDate(from: start, onOrAfter: today),
                today: today,
                format: format,
                eventID: eventID
            )
        case let .monthly(title, start, format):
            return .event(title, target: nextMonthlyDate(from: start, onOrAfter: today),
                          today: today, format: format, eventID: eventID)
        case let .lunar(title, dates, format, _):
            guard let target = dates.filter({ $0 >= today }).min() ?? dates.max() else {
                return nil
            }
            return .event(
                title,
                target: target,
                today: today,
                format: format,
                eventID: eventID
            )
        }
    }
}

struct NiceDayWidgetSelection: Equatable {
    let id: String
    let title: String
    let subtitle: String
}

struct NiceDayWidgetEvent: Decodable {
    let id: String?
    let payload: NiceDayWidgetPayload

    private enum Keys: CodingKey { case id }

    init(id: String? = nil, payload: NiceDayWidgetPayload) {
        let trimmed = id?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.id = trimmed?.isEmpty == false ? trimmed : nil
        self.payload = payload
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: Keys.self)
        self.init(id: try? fields.decode(String.self, forKey: .id),
                  payload: try NiceDayWidgetPayload(from: decoder))
    }

    var isYear: Bool { payload.isYear }

    var selection: NiceDayWidgetSelection? {
        guard let id, let title = payload.pickerTitle,
              let subtitle = payload.pickerSubtitle else {
            return nil
        }
        return NiceDayWidgetSelection(id: id, title: title, subtitle: subtitle)
    }
}

struct NiceDayWidgetDocument: Decodable {
    let main: NiceDayWidgetEvent
    let agenda: [NiceDayWidgetEvent]
    let background: NiceDayWidgetBackground?
    let yearFormat: WidgetCountFormat

    private enum Keys: CodingKey { case version, main, agenda, background, yearFormat }

    init(main: NiceDayWidgetEvent, agenda: [NiceDayWidgetEvent],
         background: NiceDayWidgetBackground? = nil,
         yearFormat: WidgetCountFormat = .automatic) {
        self.main = main
        self.agenda = agenda
        self.background = background
        self.yearFormat = yearFormat
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: Keys.self)
        if fields.contains(.version) {
            guard try fields.decode(Int.self, forKey: .version) == 2 else {
                throw WidgetStoreError.invalidPayload
            }
            yearFormat = WidgetCountFormat(
                wireValue: try? fields.decode(String.self, forKey: .yearFormat)
            )
            main = try fields.decode(NiceDayWidgetEvent.self, forKey: .main)
            agenda = try fields.decode([NiceDayWidgetEvent].self, forKey: .agenda)
                .filter { !$0.isYear }
            if fields.contains(.background) {
                if decoder.userInfo[.allowsInvalidWidgetBackground] as? Bool == true {
                    background = try? fields.decode(NiceDayWidgetBackground.self, forKey: .background)
                } else {
                    background = try fields.decode(NiceDayWidgetBackground.self, forKey: .background)
                }
            } else {
                background = nil
            }
        } else {
            let item = try NiceDayWidgetPayload(from: decoder)
            main = NiceDayWidgetEvent(payload: item)
            agenda = item.isYearOrEmpty ? [] : [NiceDayWidgetEvent(payload: item)]
            background = nil
            yearFormat = .automatic
        }
    }

    static let year = NiceDayWidgetDocument(
        main: NiceDayWidgetEvent(payload: .year),
        agenda: []
    )

    static func preview(on date: Date, in timeZone: TimeZone = .current) -> Self {
        let today = WidgetDay(localDate: date, in: timeZone)
        return NiceDayWidgetDocument(
            main: NiceDayWidgetEvent(payload: .year),
            agenda: [
                NiceDayWidgetEvent(id: "preview-reading", payload: .countdown("读书会", today)),
                NiceDayWidgetEvent(id: "preview-trip", payload: .countdown(
                    "旅行出发", today.adding(days: 24)
                )),
                NiceDayWidgetEvent(id: "preview-baby", payload: .due(
                    "宝宝见面", today.adding(days: 58)
                )),
                NiceDayWidgetEvent(id: "preview-home", payload: .countdown(
                    "搬进新家", today.adding(days: -2060)
                )),
                NiceDayWidgetEvent(id: "preview-meeting", payload: .countdown(
                    "第一次见面", today.adding(days: -2200), .months
                )),
                NiceDayWidgetEvent(id: "preview-graduation", payload: .countdown(
                    "大学毕业", today.adding(days: -3000)
                )),
            ]
        )
    }

    func card(on date: Date, in timeZone: TimeZone = .current,
              selectedID: String? = nil) -> WidgetCard {
        if let selectedID, let event = agenda.first(where: { $0.id == selectedID }) {
            return event.payload.card(on: date, in: timeZone)
        }
        let today = WidgetDay(localDate: date, in: timeZone)
        if main.payload.isYear {
            return WidgetYearProgress.card(for: today, format: yearFormat)
        }
        return main.payload.card(on: date, in: timeZone)
    }

    func eventID(selectedID: String? = nil) -> String? {
        if let selectedID, let event = agenda.first(where: { $0.id == selectedID }) {
            return event.id
        }
        return main.payload.isYear ? nil : main.id
    }

    var selections: [NiceDayWidgetSelection] {
        agenda.compactMap(\.selection)
    }

    func agenda(on date: Date, in timeZone: TimeZone = .current,
                selectedIDs: Set<String>? = nil, limit: Int = 6) -> WidgetAgenda {
        let today = WidgetDay(localDate: date, in: timeZone)
        let resolved = agenda.enumerated().compactMap {
            index, event -> (Int, WidgetAgendaItem)? in
            if let selectedIDs, !selectedIDs.isEmpty {
                guard let id = event.id, selectedIDs.contains(id) else { return nil }
            }
            guard let item = event.payload.agendaItem(on: today, eventID: event.id) else {
                return nil
            }
            return (index, item)
        }
        let items = resolved.sorted { lhs, rhs in
            if lhs.1.isPast != rhs.1.isPast { return !lhs.1.isPast }
            if lhs.1.date == rhs.1.date { return lhs.0 < rhs.0 }
            return lhs.1.isPast ? lhs.1.date > rhs.1.date : lhs.1.date < rhs.1.date
        }.map(\.1)
        return WidgetAgenda(total: items.count, savedCount: agenda.count,
                            items: Array(items.prefix(max(0, limit))),
                            yearRemainingDays: WidgetYearProgress.remainingDays(for: today),
                            yearMetric: WidgetYearProgress.metric(for: today,
                                                                  format: yearFormat))
    }

    func upcomingAgenda(on date: Date, in timeZone: TimeZone = .current,
                        limit: Int = 6) -> WidgetAgenda {
        agenda(on: date, in: timeZone, limit: limit)
    }
}

struct WidgetDay: Decodable, Comparable {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.isLenient = false
        return formatter
    }()

    private let midnightUTC: Date

    init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer().decode(String.self)
        guard value.utf8.count == 10, let date = Self.formatter.date(from: value),
              Self.formatter.string(from: date) == value else { throw WidgetStoreError.invalidPayload }
        midnightUTC = date
    }

    fileprivate init(year: Int, month: Int, day: Int) {
        midnightUTC = Self.calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    init(localDate: Date, in timeZone: TimeZone) {
        var local = Self.calendar
        local.timeZone = timeZone
        midnightUTC = Self.calendar.date(from: local.dateComponents([.year, .month, .day], from: localDate))!
    }

    var year: Int { Self.calendar.component(.year, from: midnightUTC) }
    var month: Int { Self.calendar.component(.month, from: midnightUTC) }
    var day: Int { Self.calendar.component(.day, from: midnightUTC) }
    var label: String { "\(year) 年 \(month) 月 \(day) 日" }
    var monthDayLabel: String { String(format: "%02d/%02d", month, day) }

    func distance(to target: Self) -> Int {
        Self.calendar.dateComponents([.day], from: midnightUTC, to: target.midnightUTC).day!
    }

    func anniversary(in year: Int) -> Self {
        let first = WidgetDay(year: year, month: month, day: 1)
        let monthLength = Self.calendar.range(of: .day, in: .month, for: first.midnightUTC)!.count
        return WidgetDay(year: year, month: month, day: min(day, monthLength))
    }

    func adding(days: Int) -> Self {
        let date = Self.calendar.date(byAdding: .day, value: days, to: midnightUTC)!
        let components = Self.calendar.dateComponents([.year, .month, .day], from: date)
        return WidgetDay(year: components.year!, month: components.month!, day: components.day!)
    }

    func adding(months: Int) -> Self {
        let firstOfMonth = Self.calendar.date(
            from: DateComponents(year: year, month: month, day: 1)
        )!
        let shifted = Self.calendar.date(
            byAdding: .month,
            value: months,
            to: firstOfMonth
        )!
        let components = Self.calendar.dateComponents([.year, .month], from: shifted)
        let monthLength = Self.calendar.range(of: .day, in: .month, for: shifted)!.count
        return WidgetDay(
            year: components.year!,
            month: components.month!,
            day: min(day, monthLength)
        )
    }

    func calendarMonthsAndDays(to target: Self) -> (months: Int, days: Int) {
        let earlier = self <= target ? self : target
        let later = self <= target ? target : self
        let roughMonths = (later.year - earlier.year) * 12
            + later.month - earlier.month
        var months = max(0, roughMonths)
        while months > 0 && earlier.adding(months: months) > later {
            months -= 1
        }
        let days = earlier.adding(months: months).distance(to: later)
        return (months, days)
    }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.midnightUTC < rhs.midnightUTC }
}

enum WidgetMetric: Equatable {
    case days(Int)
    case weeks(Int, remainingDays: Int)
    case months(Int, remainingDays: Int)
    case today
    case empty
    case update

    var amounts: [(value: Int, unit: String)] {
        switch self {
        case .days(let days):
            return [(days, "天")]
        case let .weeks(weeks, remainingDays):
            return [(weeks, "周")] + (remainingDays == 0 ? [] : [(remainingDays, "天")])
        case let .months(months, remainingDays):
            return [(months, "个月")] + (remainingDays == 0 ? [] : [(remainingDays, "天")])
        case .today, .empty, .update:
            return []
        }
    }

    var compactLabel: String {
        switch self {
        case .today: return "今天"
        case .empty: return "添加"
        case .update: return "待更新"
        default: return amounts.map { "\($0.value) \($0.unit)" }.joined(separator: " ")
        }
    }

    fileprivate static func event(distance: Int, from today: WidgetDay, to target: WidgetDay,
                                  format: WidgetCountFormat,
                                  automaticWeeks: Bool = false) -> Self {
        guard distance != 0 else { return .today }
        return interval(
            from: today,
            to: target,
            format: format,
            automaticWeeks: automaticWeeks
        )
    }

    fileprivate static func interval(from start: WidgetDay, to end: WidgetDay,
                                     format: WidgetCountFormat,
                                     automaticWeeks: Bool = false) -> Self {
        let distance = start.distance(to: end)
        let absoluteDistance = abs(distance)
        guard absoluteDistance > 0 else { return .days(0) }

        switch format.resolved(distance: distance, automaticWeeks: automaticWeeks) {
        case .automatic, .days:
            return .days(absoluteDistance)
        case .weeks:
            guard absoluteDistance >= 7 else { return .days(absoluteDistance) }
            return .weeks(absoluteDistance / 7, remainingDays: absoluteDistance % 7)
        case .months:
            let earlier = distance < 0 ? end : start
            let later = distance < 0 ? start : end
            let (months, days) = earlier.calendarMonthsAndDays(to: later)
            return months == 0 ? .days(days) : .months(months, remainingDays: days)
        }
    }
}

struct WidgetAgendaItem: Equatable {
    let title: String
    let date: WidgetDay
    let metric: WidgetMetric
    let isToday: Bool
    let isPast: Bool
    let dateLabel: String
    let eventID: String?

    var direction: String? { isToday ? nil : (isPast ? "已过" : "还有") }

    var dateStatusLabel: String {
        direction.map { "\(dateLabel) · \($0)" } ?? dateLabel
    }

    var metricLabel: String {
        direction.map { "\($0) \(metric.compactLabel)" } ?? metric.compactLabel
    }

    fileprivate static func event(_ title: String, target: WidgetDay, today: WidgetDay,
                                  format: WidgetCountFormat,
                                  automaticWeeks: Bool = false,
                                  eventID: String? = nil) -> Self {
        let delta = today.distance(to: target)
        let metric = WidgetMetric.event(
            distance: delta,
            from: today,
            to: target,
            format: format,
            automaticWeeks: automaticWeeks
        )
        let dateLabel = target.year == today.year
            ? target.monthDayLabel
            : "\(target.year)/\(target.monthDayLabel)"
        return WidgetAgendaItem(
            title: title,
            date: target,
            metric: metric,
            isToday: delta == 0,
            isPast: delta < 0,
            dateLabel: dateLabel,
            eventID: eventID
        )
    }
}

struct WidgetAgenda: Equatable {
    let total: Int
    let savedCount: Int
    let items: [WidgetAgendaItem]
    let yearRemainingDays: Int
    let yearMetric: WidgetMetric

    init(total: Int, savedCount: Int, items: [WidgetAgendaItem],
         yearRemainingDays: Int, yearMetric: WidgetMetric? = nil) {
        self.total = total
        self.savedCount = savedCount
        self.items = items
        self.yearRemainingDays = yearRemainingDays
        self.yearMetric = yearMetric ?? .days(yearRemainingDays)
    }
}

struct WidgetCompactAgendaLayout {
    static let maximumRows = 4
    let sideInset: CGFloat = 12
    let verticalInset: CGFloat = 8
    let visibleCount: Int
    let rowHeight: CGFloat
    let titleSize: CGFloat
    let captionSize: CGFloat
    let numberSize: CGFloat
    let metricWidth: CGFloat
    let usesLargeType: Bool

    init(size: CGSize, scale: CGFloat, itemCount: Int) {
        let scale = max(1, scale)
        let width = max(0, size.width - 2 * sideInset)
        let height = max(0, size.height - 2 * verticalInset)
        let minimumRowHeight = ceil(31 * scale)
        visibleCount = min(Self.maximumRows, itemCount, max(1, Int(height / minimumRowHeight)))
        rowHeight = min(ceil(50 * scale), height / CGFloat(max(1, visibleCount)))
        usesLargeType = scale >= 1.6
        titleSize = min(15 * scale, rowHeight * (usesLargeType ? 0.36 : 0.51))
        captionSize = min(10.5 * scale, titleSize * 0.72)
        numberSize = min(21 * scale, rowHeight * (usesLargeType ? 0.46 : 0.70))
        let nameWidth = min(width * 0.50, ceil(4.3 * titleSize))
        metricWidth = usesLargeType ? width : max(0, width - nameWidth - 4)
    }
}

enum WidgetYearProgress {
    static func remainingDays(for today: WidgetDay) -> Int {
        today.distance(to: WidgetDay(year: today.year, month: 12, day: 31))
    }

    static func metric(for today: WidgetDay,
                       format: WidgetCountFormat = .automatic) -> WidgetMetric {
        WidgetMetric.interval(
            from: today,
            to: WidgetDay(year: today.year, month: 12, day: 31),
            format: format
        )
    }

    static func card(for today: WidgetDay,
                     format: WidgetCountFormat = .automatic) -> WidgetCard {
        let lastDay = WidgetDay(year: today.year, month: 12, day: 31)
        let daysLeft = remainingDays(for: today)
        let total = WidgetDay(year: today.year, month: 1, day: 1).distance(to: lastDay) + 1
        return WidgetCard(title: "\(today.year) 年度进度", lead: "今年还剩",
                          metric: metric(for: today, format: format),
                          dateLabel: "第 \(total - daysLeft) / \(total) 天", detail: "12 月 31 日",
                          month: today.month)
    }
}

struct WidgetCard {
    let title: String
    let lead: String
    let metric: WidgetMetric
    let dateLabel: String
    let detail: String
    var month: Int? = nil

    fileprivate static func event(_ title: String, label: String, target: WidgetDay,
                                  today: WidgetDay,
                                  format: WidgetCountFormat = .automatic,
                                  automaticWeeks: Bool = false) -> Self {
        let delta = today.distance(to: target)
        let metric = WidgetMetric.event(
            distance: delta,
            from: today,
            to: target,
            format: format,
            automaticWeeks: automaticWeeks
        )
        return WidgetCard(title: title, lead: delta == 0 ? label : (delta < 0 ? "已过" : "还有"),
                          metric: metric, dateLabel: target.label, detail: delta == 0 ? "" : label)
    }
}

private func nextAnnualDate(from start: WidgetDay, onOrAfter today: WidgetDay) -> WidgetDay {
    var target = start.anniversary(in: max(start.year, today.year))
    if target < today {
        target = start.anniversary(in: target.year + 1)
    }
    return target
}

private func nextMonthlyDate(from start: WidgetDay, onOrAfter today: WidgetDay) -> WidgetDay {
    guard start < today else { return start }
    let months = (today.year - start.year) * 12 + today.month - start.month
    let candidate = start.adding(months: months)
    return candidate < today ? start.adding(months: months + 1) : candidate
}

enum WidgetStoreError: Error {
    case invalidPayload
    case invalidImage
    case groupUnavailable
}

enum NiceDayWidgetTimeline {
    static func instants(from now: Date, in timeZone: TimeZone, days: Int = 7) -> [Date] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        var date = now
        var instants = [now]
        for _ in 0..<max(0, days) {
            guard let midnight = calendar.dateInterval(of: .day, for: date)?.end else { break }
            date = midnight
            instants.append(midnight)
        }
        return instants
    }
}

enum NiceDayWidgetStore {
    static let widgetKind = "NiceDayWidget"
    static let agendaWidgetKind = "NiceDayAgendaWidget"
    static let widgetKinds = [widgetKind, agendaWidgetKind]
    static let maximumImageBytes = 5 * 1024 * 1024
    static let maximumPickedImageBytes = 32 * 1024 * 1024
    static let maximumImageDimension = 1024
    static let presetFolderName = "Backgrounds"

    private static let updateLock = NSLock()

    private static func fileURL() throws -> URL {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "NiceDayWidgetAppGroup") as? String,
              let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
        else { throw WidgetStoreError.groupUnavailable }
        return container.appendingPathComponent("widget.json")
    }

    static func imageURL(for id: String, beside jsonURL: URL) -> URL {
        jsonURL.deletingLastPathComponent().appendingPathComponent("\(id).image")
    }

    static func update(_ json: String, image: Data? = nil) throws -> Bool {
        updateLock.lock()
        defer { updateLock.unlock() }
        return try updateWithoutLock(json, image: image, at: try fileURL())
    }

    static func update(_ json: String, image: Data? = nil, at url: URL) throws -> Bool {
        updateLock.lock()
        defer { updateLock.unlock() }
        return try updateWithoutLock(json, image: image, at: url)
    }

    private static func updateWithoutLock(_ json: String, image: Data?, at url: URL) throws -> Bool {
        let data = Data(json.utf8)
        let document: NiceDayWidgetDocument
        do {
            document = try JSONDecoder().decode(NiceDayWidgetDocument.self, from: data)
        } catch {
            throw WidgetStoreError.invalidPayload
        }

        if let image {
            guard document.background != nil else {
                throw WidgetStoreError.invalidPayload
            }
            try validateImage(image)
        }

        let fileManager = FileManager.default
        let directory = url.deletingLastPathComponent()
        let oldData = try? Data(contentsOf: url)
        let jsonChanged = oldData != data

        let activeImageID = document.background?.id
        let activeImageURL = activeImageID.map { imageURL(for: $0, beside: url) }
        let imageChanged: Bool
        if let image, let activeImageURL {
            imageChanged = (try? Data(contentsOf: activeImageURL)) != image
        } else {
            imageChanged = false
        }
        guard jsonChanged || imageChanged else { return false }

        var stagedImageURL: URL?
        var backupImageURL: URL?
        var committedImageURL: URL?
        do {
            if imageChanged, let image, let activeImageURL {
                let staged = directory.appendingPathComponent(
                    ".nice-day-\(UUID().uuidString).tmp"
                )
                try image.write(to: staged, options: .atomic)
                stagedImageURL = staged

                backupImageURL = try publishImage(
                    from: staged,
                    to: activeImageURL,
                    in: directory
                )
                committedImageURL = activeImageURL
            }
            if jsonChanged {
                try data.write(to: url, options: .atomic)
            }
        } catch {
            if let stagedImageURL {
                try? fileManager.removeItem(at: stagedImageURL)
            }
            if let committedImageURL {
                restoreImage(
                    at: committedImageURL,
                    backup: backupImageURL,
                    fileManager: fileManager
                )
            }
            throw error
        }

        if let backupImageURL {
            try? fileManager.removeItem(at: backupImageURL)
        }
        cleanupImages(in: directory, keeping: activeImageID)
        return true
    }

    static func load() -> NiceDayWidgetDocument {
        guard let url = try? fileURL() else { return .year }
        return load(from: url)
    }

    static func load(from url: URL) -> NiceDayWidgetDocument {
        guard let data = try? Data(contentsOf: url) else { return .year }
        return decodeDocument(data) ?? .year
    }

    static func snapshot() -> NiceDayWidgetSnapshot {
        guard let url = try? fileURL() else { return .empty }
        return snapshot(from: url)
    }

    static func snapshot(from url: URL) -> NiceDayWidgetSnapshot {
        snapshot(from: url, imageDecoder: decodeImage)
    }

    static func snapshot(from url: URL,
                         imageDecoder: (Data) -> CGImage?) -> NiceDayWidgetSnapshot {
        guard let data = try? Data(contentsOf: url),
              let document = decodeDocument(data)
        else {
            return .empty
        }
        guard let background = document.background else {
            return NiceDayWidgetSnapshot(document: document, artwork: nil)
        }
        let url = imageURL(for: background.id, beside: url)
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe),
              data.count <= maximumImageBytes,
              let image = imageDecoder(data)
        else {
            return NiceDayWidgetSnapshot(document: document, artwork: nil)
        }
        return NiceDayWidgetSnapshot(
            document: document,
            artwork: NiceDayWidgetArtwork(background: background, image: image)
        )
    }

    private static func decodeDocument(_ data: Data) -> NiceDayWidgetDocument? {
        let decoder = JSONDecoder()
        decoder.userInfo[.allowsInvalidWidgetBackground] = true
        return try? decoder.decode(NiceDayWidgetDocument.self, from: data)
    }

    static func validateImage(_ data: Data) throws {
        guard decodeImage(data) != nil else {
            throw WidgetStoreError.invalidImage
        }
    }

    static func presetImage(for id: String, bundle: Bundle = .main) -> CGImage? {
        guard NiceDayWidgetBackground.isPresetID(id) else { return nil }
        let url = bundle.url(
            forResource: id,
            withExtension: "jpg",
            subdirectory: presetFolderName
        ) ?? bundle.url(forResource: id, withExtension: "jpg")
        guard let url,
              let data = try? Data(contentsOf: url, options: .mappedIfSafe),
              data.count <= maximumImageBytes
        else {
            return nil
        }
        return decodeImage(data)
    }

    static func photoArtwork(from data: Data) -> NiceDayWidgetArtwork? {
        guard !data.isEmpty, data.count <= maximumPickedImageBytes,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) > 0,
              let typeName = CGImageSourceGetType(source) as String?,
              let type = UTType(typeName),
              type.conforms(to: .image),
              let image = thumbnail(from: source, maxPixelSize: maximumImageDimension)
        else {
            return nil
        }
        let background = NiceDayWidgetBackground(
            id: NiceDayWidgetBackground.photoID(for: data),
            tone: tone(for: image),
            scrim: NiceDayWidgetBackground.photoScrim
        )
        return NiceDayWidgetArtwork(background: background, image: image)
    }

    private static func decodeImage(_ data: Data) -> CGImage? {
        guard !data.isEmpty, data.count <= maximumImageBytes,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) > 0,
              let typeName = CGImageSourceGetType(source) as String?,
              let type = UTType(typeName),
              type.conforms(to: .jpeg) || type.conforms(to: .png),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)
                as NSDictionary?,
              let width = properties[kCGImagePropertyPixelWidth] as? NSNumber,
              let height = properties[kCGImagePropertyPixelHeight] as? NSNumber,
              width.intValue > 0, height.intValue > 0,
              max(width.intValue, height.intValue) <= maximumImageDimension
        else {
            return nil
        }
        return thumbnail(from: source, maxPixelSize: maximumImageDimension)
    }

    private static func thumbnail(from source: CGImageSource,
                                  maxPixelSize: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    private static func tone(for image: CGImage) -> NiceDayWidgetBackground.Tone {
        var pixel = [UInt8](repeating: 0, count: 4)
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
            | CGBitmapInfo.byteOrder32Big.rawValue
        guard let context = CGContext(
            data: &pixel,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: bitmapInfo
        ) else {
            return .light
        }
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        context.interpolationQuality = .medium
        context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        let red = Double(pixel[0]) / 255
        let green = Double(pixel[1]) / 255
        let blue = Double(pixel[2]) / 255
        let luminance = 0.2126 * red + 0.7152 * green + 0.0722 * blue
        return luminance < 0.45 ? .dark : .light
    }

    private static func publishImage(from stagedURL: URL, to targetURL: URL,
                                     in directory: URL) throws -> URL? {
        let fileManager = FileManager.default
        var isDirectory: ObjCBool = false
        if fileManager.fileExists(atPath: targetURL.path, isDirectory: &isDirectory) {
            guard !isDirectory.boolValue else {
                throw WidgetStoreError.invalidImage
            }
            let backupName = ".nice-day-\(UUID().uuidString).backup"
            let backupURL = directory.appendingPathComponent(backupName)
            try fileManager.copyItem(at: targetURL, to: backupURL)
            do {
                _ = try fileManager.replaceItemAt(
                    targetURL,
                    withItemAt: stagedURL,
                    backupItemName: nil,
                    options: []
                )
                return backupURL
            } catch {
                restoreImage(at: targetURL, backup: backupURL, fileManager: fileManager)
                throw error
            }
        } else {
            try fileManager.moveItem(at: stagedURL, to: targetURL)
            return nil
        }
    }

    private static func restoreImage(at url: URL, backup: URL?,
                                     fileManager: FileManager) {
        if let backup, fileManager.fileExists(atPath: backup.path) {
            if fileManager.fileExists(atPath: url.path) {
                _ = try? fileManager.replaceItemAt(
                    url,
                    withItemAt: backup,
                    backupItemName: nil,
                    options: []
                )
            } else {
                try? fileManager.moveItem(at: backup, to: url)
            }
        } else {
            try? fileManager.removeItem(at: url)
        }
    }

    private static func cleanupImages(in directory: URL, keeping activeID: String?) {
        let fileManager = FileManager.default
        guard let urls = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return
        }
        for url in urls where url.pathExtension == "image" {
            let id = url.deletingPathExtension().lastPathComponent
            guard NiceDayWidgetBackground.isValidID(id), id != activeID else {
                continue
            }
            guard (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true
            else { continue }
            try? fileManager.removeItem(at: url)
        }
    }
}
