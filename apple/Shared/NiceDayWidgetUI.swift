import AppIntents
import Foundation
import SwiftUI
import UniformTypeIdentifiers
import WidgetKit

struct NiceDayWidgetEntry: TimelineEntry {
    let date: Date
    let card: WidgetCard
    let eventID: String?
    let background: NiceDayWidgetArtwork?
}

struct NiceDayAgendaEntry: TimelineEntry {
    let date: Date
    let agenda: WidgetAgenda
    let background: NiceDayWidgetArtwork?
}

private func placeholderArtwork() -> NiceDayWidgetArtwork? {
    NiceDayWidgetBackgroundResolver.artwork(
        for: .follow,
        photoData: nil,
        snapshot: .empty
    )
}

struct NiceDayWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> NiceDayWidgetEntry {
        let now = Date()
        return NiceDayWidgetEntry(
            date: now,
            card: NiceDayWidgetDocument.year.card(on: now),
            eventID: nil,
            background: placeholderArtwork()
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (NiceDayWidgetEntry) -> Void) {
        let now = Date()
        let snapshot = context.isPreview ? NiceDayWidgetSnapshot.empty : NiceDayWidgetStore.snapshot()
        completion(NiceDayWidgetEntry(
            date: now,
            card: snapshot.document.card(on: now),
            eventID: snapshot.document.eventID(),
            background: NiceDayWidgetBackgroundResolver.artwork(
                for: .follow,
                photoData: nil,
                snapshot: snapshot
            )
        ))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NiceDayWidgetEntry>) -> Void) {
        let snapshot = NiceDayWidgetStore.snapshot()
        let artwork = NiceDayWidgetBackgroundResolver.artwork(
            for: .follow,
            photoData: nil,
            snapshot: snapshot
        )
        let timeZone = TimeZone.current
        let entries = NiceDayWidgetTimeline.instants(from: Date(), in: timeZone).map {
            NiceDayWidgetEntry(
                date: $0,
                card: snapshot.document.card(on: $0, in: timeZone),
                eventID: snapshot.document.eventID(),
                background: artwork
            )
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct NiceDayAgendaProvider: TimelineProvider {
    func placeholder(in context: Context) -> NiceDayAgendaEntry {
        let now = Date()
        return entry(for: now, payload: .preview(on: now), background: placeholderArtwork())
    }

    func getSnapshot(in context: Context, completion: @escaping (NiceDayAgendaEntry) -> Void) {
        let now = Date()
        if context.isPreview {
            completion(entry(for: now, payload: .preview(on: now), background: placeholderArtwork()))
            return
        }
        let snapshot = NiceDayWidgetStore.snapshot()
        completion(entry(
            for: now,
            payload: snapshot.document,
            background: NiceDayWidgetBackgroundResolver.artwork(
                for: .follow,
                photoData: nil,
                snapshot: snapshot
            )
        ))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NiceDayAgendaEntry>) -> Void) {
        let snapshot = NiceDayWidgetStore.snapshot()
        let artwork = NiceDayWidgetBackgroundResolver.artwork(
            for: .follow,
            photoData: nil,
            snapshot: snapshot
        )
        let timeZone = TimeZone.current
        let entries = NiceDayWidgetTimeline.instants(from: Date(), in: timeZone).map {
            entry(
                for: $0,
                payload: snapshot.document,
                background: artwork,
                timeZone: timeZone
            )
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func entry(for date: Date, payload: NiceDayWidgetDocument,
                       background: NiceDayWidgetArtwork?,
                       timeZone: TimeZone = .current) -> NiceDayAgendaEntry {
        NiceDayAgendaEntry(
            date: date,
            agenda: payload.upcomingAgenda(on: date, in: timeZone),
            background: background
        )
    }
}

private enum WidgetPalette {
    static func paper(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color(red: 0.16, green: 0.17, blue: 0.15)
            : Color(red: 0.96, green: 0.94, blue: 0.89)
    }

    static func ink(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color(red: 0.95, green: 0.94, blue: 0.89)
            : Color(red: 0.15, green: 0.15, blue: 0.13)
    }

    static func cinnabar(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color(red: 0.95, green: 0.60, blue: 0.50)
            : Color(red: 0.68, green: 0.28, blue: 0.19)
    }

    static func primary(_ tone: NiceDayWidgetBackground.Tone) -> Color {
        tone == .light
            ? Color(red: 32.0 / 255, green: 36.0 / 255, blue: 31.0 / 255)
            : Color(red: 255.0 / 255, green: 252.0 / 255, blue: 243.0 / 255)
    }

    static func secondary(_ tone: NiceDayWidgetBackground.Tone) -> Color {
        tone == .light
            ? Color(red: 52.0 / 255, green: 58.0 / 255, blue: 50.0 / 255)
            : Color(red: 245.0 / 255, green: 240.0 / 255, blue: 229.0 / 255)
    }

    static func accent(_ tone: NiceDayWidgetBackground.Tone) -> Color {
        tone == .light
            ? Color(red: 119.0 / 255, green: 47.0 / 255, blue: 35.0 / 255)
            : Color(red: 255.0 / 255, green: 235.0 / 255, blue: 203.0 / 255)
    }
}

private struct WidgetForeground {
    let primary: Color
    let secondary: Color
    let accent: Color
}

private struct WidgetBackgroundSurface: View {
    let artwork: NiceDayWidgetArtwork?
    let colorScheme: ColorScheme

    var body: some View {
        ZStack {
            base
            if let artwork {
                (artwork.tone == .light ? Color.white : Color.black)
                    .opacity(Double(artwork.scrim) / 255)
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }

    @ViewBuilder private var base: some View {
        if let artwork {
            GeometryReader { proxy in
                Image(decorative: artwork.image, scale: 1, orientation: .up)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
            }
        } else {
            WidgetPalette.paper(colorScheme)
        }
    }
}

private struct WidgetAgendaLayout {
    let sideInset: CGFloat
    let verticalInset: CGFloat
    let visibleCount: Int
    let hiddenCount: Int
    let showsYear: Bool
    let stacked: Bool
    let showsStackedDate: Bool
    let rowHeight: CGFloat
    let metricWidth: CGFloat
    let titleSize: CGFloat
    let numberSize: CGFloat
    let captionSize: CGFloat
    let footerSize: CGFloat
    let footerHeight: CGFloat

    init(size: CGSize, family: WidgetFamily, scale: CGFloat, agenda: WidgetAgenda) {
        let large = family == .systemLarge
        sideInset = large ? 18 : 16
        verticalInset = large ? 14 : 8
        let width = max(0, size.width - 2 * sideInset)
        let height = max(0, size.height - 2 * verticalInset)
        stacked = width < 212 || scale >= 1.6
        metricWidth = stacked ? width : width * 0.49
        let rowLimit = large ? 6 : 3
        let minimumRowHeight = ceil((stacked ? 43 : (large ? 40 : 36)) * scale)
        footerSize = min(20, 11.5 * scale)
        let footerSpace = ceil(footerSize * 1.25) + 3
        let availableCount = min(rowLimit, agenda.items.count)
        let fitsWithoutFooter = max(1, Int(height / minimumRowHeight))
        let needsOverflow = agenda.total > min(availableCount, fitsWithoutFooter)
        let rowsHeight = needsOverflow ? max(0, height - footerSpace) : height
        visibleCount = min(availableCount, max(1, Int(rowsHeight / minimumRowHeight)))
        hiddenCount = max(0, agenda.total - visibleCount)
        showsYear = large && visibleCount > 0
            && height - CGFloat(visibleCount) * minimumRowHeight >= footerSpace
            && (hiddenCount == 0 || scale < 1.6)
        footerHeight = hiddenCount > 0 || showsYear ? footerSpace : 0
        rowHeight = max(0, height - footerHeight) / CGFloat(max(1, visibleCount))

        let spacious = rowHeight >= 56 * scale
        let preferredTitleSize: CGFloat = spacious ? 19 : 16
        let preferredCaptionSize: CGFloat = spacious ? 13 : 12
        titleSize = min(preferredTitleSize * scale, width / 4.2)
        captionSize = min(preferredCaptionSize * scale, width / 7)
        let preferredNumberSize: CGFloat = spacious ? 34 : 26
        numberSize = min(preferredNumberSize * scale, rowHeight * (stacked ? 0.48 : 0.76),
                         metricWidth / 3.5)
        showsStackedDate = rowHeight >= (titleSize + captionSize + numberSize) * 1.24 + 4
    }
}

private struct WidgetPaper: View {
    let card: WidgetCard
    let eventID: String?
    let background: NiceDayWidgetArtwork?
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme

    private var small: Bool { family == .systemSmall }
    private var ink: Color { WidgetPalette.ink(colorScheme) }

    private var foreground: WidgetForeground {
        if let background {
            return WidgetForeground(
                primary: WidgetPalette.primary(background.tone),
                secondary: WidgetPalette.secondary(background.tone),
                accent: WidgetPalette.accent(background.tone)
            )
        }
        return WidgetForeground(
            primary: ink,
            secondary: ink,
            accent: WidgetPalette.cinnabar(colorScheme)
        )
    }

    private func secondaryColor(_ paperOpacity: Double) -> Color {
        background == nil ? ink.opacity(paperOpacity) : foreground.secondary
    }

    var body: some View {
        if #available(iOS 17.2, macOS 14.2, *) {
            linkedContent.containerBackground(for: .widget) {
                WidgetBackgroundSurface(artwork: background, colorScheme: colorScheme)
            }
        } else {
            linkedContent.background(
                WidgetBackgroundSurface(artwork: background, colorScheme: colorScheme)
            )
        }
    }

    private var linkedContent: some View {
        Group {
            if let url = NiceDayWidgetLink.event(eventID) {
                content.widgetURL(url)
            } else {
                content
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: card.title)
                .font(.system(size: small ? 15 : 17, weight: .semibold))
                .lineLimit(1)
            Spacer(minLength: 2)
            Text(verbatim: card.lead)
                .font(.caption.weight(.medium))
                .foregroundColor(foreground.accent)
            metric
                .lineLimit(1)
                .minimumScaleFactor(0.46)
            Spacer(minLength: 2)
            if let month = card.month {
                HStack(spacing: 3) {
                    ForEach(1...12, id: \.self) { segment in
                        Capsule()
                            .fill(
                                segment == month
                                    ? foreground.accent
                                    : foreground.primary.opacity(segment < month ? 0.65 : 0.14)
                            )
                            .frame(height: 3)
                    }
                }
                .accessibilityHidden(true)
                .padding(.bottom, 3)
            }
            HStack {
                Text(verbatim: card.dateLabel)
                if !small && !card.detail.isEmpty {
                    Spacer()
                    Text(verbatim: card.detail)
                }
            }
            .font(.caption2)
            .foregroundColor(secondaryColor(0.8))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .foregroundColor(foreground.primary)
        .padding(small ? 14 : 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var metric: some View {
        switch card.metric {
        case .days(let days):
            number(days, unit: "天")
        case let .weeks(weeks, remainingDays):
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                number(weeks, unit: "周")
                if remainingDays > 0 { number(remainingDays, unit: "天") }
            }
        case let .months(months, remainingDays):
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                number(months, unit: "个月")
                if remainingDays > 0 { number(remainingDays, unit: "天") }
            }
        case .today:
            Text("今天").font(.system(size: small ? 38 : 50, weight: .bold))
        case .empty:
            Text("添加").font(.system(size: small ? 30 : 42, weight: .semibold))
        case .update:
            Text("待更新").font(.system(size: small ? 30 : 42, weight: .semibold))
        }
    }

    private func number(_ value: Int, unit: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 1) {
            Text(verbatim: String(value))
                .font(.system(size: small ? 46 : 58, weight: .semibold, design: .serif))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.58)
                .allowsTightening(true)
            Text(verbatim: unit)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .allowsTightening(true)
        }
    }
}

private struct WidgetAgendaPaper: View {
    let agenda: WidgetAgenda
    let background: NiceDayWidgetArtwork?
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    private var ink: Color { WidgetPalette.ink(colorScheme) }

    private var foreground: WidgetForeground {
        if let background {
            return WidgetForeground(
                primary: WidgetPalette.primary(background.tone),
                secondary: WidgetPalette.secondary(background.tone),
                accent: WidgetPalette.accent(background.tone)
            )
        }
        return WidgetForeground(
            primary: ink,
            secondary: ink,
            accent: WidgetPalette.cinnabar(colorScheme)
        )
    }

    private var secondary: Color {
        background == nil ? ink.opacity(0.72) : foreground.secondary
    }

    private var divider: Color {
        background == nil ? ink.opacity(0.16) : foreground.secondary.opacity(0.32)
    }

    var body: some View {
        if #available(iOS 17.2, macOS 14.2, *) {
            content.containerBackground(for: .widget) {
                WidgetBackgroundSurface(artwork: background, colorScheme: colorScheme)
            }
        } else {
            content.background(
                WidgetBackgroundSurface(artwork: background, colorScheme: colorScheme)
            )
        }
    }

    private var content: some View {
        GeometryReader { proxy in
            if family == .systemSmall {
                compactList(size: proxy.size)
            } else {
                detailedList(size: proxy.size)
            }
        }
        .foregroundColor(foreground.primary)
    }

    private func detailedList(size: CGSize) -> some View {
        let layout = WidgetAgendaLayout(size: size, family: family,
                                        scale: max(1, textScale), agenda: agenda)
        return VStack(alignment: .leading, spacing: 0) {
            if agenda.items.isEmpty {
                emptyState
            } else {
                ForEach(0..<layout.visibleCount, id: \.self) { index in
                    rowLink(agenda.items[index], layout: layout)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(height: layout.rowHeight)
                        .overlay(alignment: .bottom) {
                            if index + 1 < layout.visibleCount {
                                Rectangle().fill(divider).frame(height: 0.5)
                                    .accessibilityHidden(true)
                            }
                        }
                }
                if layout.footerHeight > 0 { footer(layout) }
            }
        }
        .padding(.horizontal, layout.sideInset)
        .padding(.vertical, layout.verticalInset)
        .frame(width: size.width, height: size.height, alignment: .leading)
    }

    private func compactList(size: CGSize) -> some View {
        let layout = WidgetCompactAgendaLayout(size: size, scale: textScale, itemCount: agenda.items.count)
        return VStack(alignment: .leading, spacing: 0) {
            if agenda.items.isEmpty {
                emptyState
            } else {
                ForEach(0..<layout.visibleCount, id: \.self) { index in
                    let item = agenda.items[index]
                    let hidden = index + 1 == layout.visibleCount ? agenda.total - layout.visibleCount : 0
                    compactRowLink(item, layout: layout)
                        .frame(height: layout.rowHeight)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: "\(item.title)，\(item.metricLabel)，\(item.date.label)"
                            + (hidden > 0 ? "，另 \(hidden) 项" : "")))
                }
            }
        }
        .padding(.horizontal, layout.sideInset)
        .padding(.vertical, layout.verticalInset)
        .frame(width: size.width, height: size.height, alignment: .leading)
    }

    private func compactRow(_ item: WidgetAgendaItem, layout: WidgetCompactAgendaLayout) -> some View {
        let title = Text(verbatim: item.title)
            .font(.system(size: layout.titleSize, weight: .semibold))
            .lineLimit(1)
        let direction = item.direction.map {
            Text(verbatim: $0).font(.system(size: layout.captionSize, weight: .regular))
                .foregroundColor(secondary).lineLimit(1).fixedSize()
        }
        let titleLine = HStack(alignment: .firstTextBaseline, spacing: 4) {
            title
            direction
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        let value = compactMetric(item, layout: layout)
            .foregroundColor(item.isToday ? foreground.accent : foreground.primary)
        return Group {
            if layout.usesLargeType {
                VStack(alignment: .leading, spacing: 1) {
                    titleLine
                    value.frame(maxWidth: .infinity, alignment: .trailing)
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    title.frame(maxWidth: .infinity, alignment: .leading)
                    value.frame(maxWidth: layout.metricWidth, alignment: .trailing)
                }
            }
        }
    }

    @ViewBuilder
    private func compactRowLink(_ item: WidgetAgendaItem,
                                layout: WidgetCompactAgendaLayout) -> some View {
        if let url = NiceDayWidgetLink.event(item.eventID) {
            Link(destination: url) {
                compactRow(item, layout: layout)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            compactRow(item, layout: layout)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private func compactMetric(_ item: WidgetAgendaItem,
                                            layout: WidgetCompactAgendaLayout) -> some View {
        let label = metricText(item, numberSize: layout.numberSize, captionSize: layout.captionSize)
        if item.metric.amounts.count == 2 && !layout.usesLargeType {
            let splitSize = min(layout.numberSize, floor(layout.rowHeight * 0.40))
            let splitLabel = metricText(item, numberSize: splitSize,
                                        captionSize: min(layout.captionSize, splitSize * 0.7),
                                        separator: "\n")
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
                .minimumScaleFactor(0.72)
            if #available(iOS 16.0, macOS 13.0, *) {
                ViewThatFits(in: .horizontal) {
                    label.lineLimit(1).fixedSize()
                    metricText(item, numberSize: layout.numberSize * 0.84, captionSize: layout.captionSize)
                        .lineLimit(1).fixedSize()
                    splitLabel
                }
            } else {
                splitLabel
            }
        } else {
            label.lineLimit(1).minimumScaleFactor(0.64).allowsTightening(true)
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: agenda.savedCount > 0 ? "所选日子已不存在" : "还没有日子")
                .font(.headline)
            Text(verbatim: agenda.savedCount > 0 ? "长按小组件，重新选择日子" : "打开圈个日子，添加一个日子")
                .font(.caption)
                .foregroundColor(secondary)
        }
    }

    private func footer(_ layout: WidgetAgendaLayout) -> some View {
        HStack(spacing: 8) {
            if layout.hiddenCount > 0 {
                Text(verbatim: "另 \(layout.hiddenCount) 项").layoutPriority(1)
            }
            Spacer(minLength: 0)
            if layout.showsYear {
                Text(verbatim: "今年还剩 \(agenda.yearMetric.compactLabel)")
            }
        }
        .font(.system(size: layout.footerSize))
        .foregroundColor(secondary)
        .lineLimit(1)
        .frame(height: layout.footerHeight, alignment: .bottom)
    }

    private func row(_ item: WidgetAgendaItem, layout: WidgetAgendaLayout) -> some View {
        let title = Text(verbatim: item.title)
            .font(.system(size: layout.titleSize, weight: .semibold))
            .lineLimit(1)
        let metaFont = Font.system(size: layout.captionSize).monospacedDigit()
        return Group {
            if layout.stacked {
                VStack(alignment: .leading, spacing: 2) {
                    title
                    if layout.showsStackedDate {
                        metadata(item, font: metaFont)
                    }
                    metric(item, layout: layout, includeDirection: !layout.showsStackedDate)
                }
            } else {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        title
                        metadata(item, font: metaFont)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    metric(item, layout: layout, includeDirection: false)
                        .frame(maxWidth: layout.metricWidth, alignment: .trailing)
                        .fixedSize(horizontal: true, vertical: false)
                        .layoutPriority(1)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(item.title)，\(item.date.label)，\(item.metricLabel)"))
    }

    @ViewBuilder
    private func rowLink(_ item: WidgetAgendaItem, layout: WidgetAgendaLayout) -> some View {
        if let url = NiceDayWidgetLink.event(item.eventID) {
            Link(destination: url) {
                row(item, layout: layout)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            row(item, layout: layout)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func metadata(_ item: WidgetAgendaItem, font: Font) -> some View {
        Group {
            if #available(iOS 16.0, macOS 13.0, *) {
                ViewThatFits(in: .horizontal) {
                    Text(verbatim: item.dateStatusLabel).fixedSize(horizontal: true, vertical: false)
                    Text(verbatim: item.direction ?? item.dateLabel)
                }
            } else {
                Text(verbatim: item.dateStatusLabel).minimumScaleFactor(0.75).truncationMode(.head)
            }
        }
        .font(font)
        .foregroundColor(secondary)
        .lineLimit(1)
    }

    private func metric(_ item: WidgetAgendaItem, layout: WidgetAgendaLayout,
                        includeDirection: Bool) -> some View {
        metricText(item, numberSize: layout.numberSize, captionSize: layout.captionSize,
                   includeDirection: includeDirection)
            .foregroundColor(item.isToday ? foreground.accent : foreground.primary)
            .lineLimit(1)
            .minimumScaleFactor(layout.stacked ? 0.5 : 0.62)
            .allowsTightening(true)
    }

    private func metricText(_ item: WidgetAgendaItem, numberSize: CGFloat, captionSize: CGFloat,
                            includeDirection: Bool = false, separator: String = "  ") -> Text {
        let unitFont = Font.system(size: captionSize, weight: .medium)
        var label = AttributedString()
        if includeDirection, let direction = item.direction {
            var prefix = AttributedString("\(direction) ")
            prefix.font = unitFont
            prefix.foregroundColor = secondary
            label.append(prefix)
        }
        let amounts = item.metric.amounts
        if amounts.isEmpty {
            var word = AttributedString(item.metric.compactLabel)
            word.font = .system(size: numberSize * 0.82, weight: .semibold)
            label.append(word)
        }
        for (index, amount) in amounts.enumerated() {
            var number = AttributedString(String(amount.value))
            number.font = .system(size: numberSize, weight: .semibold, design: .rounded)
                .monospacedDigit()
            var unit = AttributedString("\u{2009}\(amount.unit)" + (index + 1 < amounts.count ? separator : ""))
            unit.font = unitFont
            label.append(number)
            label.append(unit)
        }
        return Text(label)
    }
}

struct NiceDayWidget: Widget {
    var body: some WidgetConfiguration {
        configuration
            .configurationDisplayName("圈个日子 · 主卡")
            .description("显示首页主卡，或选择一个日子单独查看。")
            .supportedFamilies([.systemSmall, .systemMedium])
            .contentMarginsDisabled()
    }

    private var configuration: some WidgetConfiguration {
        if #available(iOS 17.0, macOS 14.0, *) {
            return AppIntentConfiguration(kind: NiceDayWidgetStore.widgetKind,
                                          intent: NiceDayWidgetConfigurationIntent.self,
                                          provider: NiceDayWidgetIntentProvider()) {
                WidgetPaper(card: $0.card, eventID: $0.eventID, background: $0.background)
            }
        } else {
            return StaticConfiguration(kind: NiceDayWidgetStore.widgetKind, provider: NiceDayWidgetProvider()) {
                WidgetPaper(card: $0.card, eventID: $0.eventID, background: $0.background)
            }
        }
    }
}

struct NiceDayAgendaWidget: Widget {
    var body: some WidgetConfiguration {
        configuration
            .configurationDisplayName("圈个日子 · 清单")
            .description("小号可以同时查看四个日子，过去和未来都能选。")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
            .contentMarginsDisabled()
    }

    private var configuration: some WidgetConfiguration {
        if #available(iOS 17.0, macOS 14.0, *) {
            return AppIntentConfiguration(kind: NiceDayWidgetStore.agendaWidgetKind,
                                          intent: NiceDayAgendaConfigurationIntent.self,
                                          provider: NiceDayAgendaIntentProvider()) {
                WidgetAgendaPaper(agenda: $0.agenda, background: $0.background)
            }
        } else {
            return StaticConfiguration(kind: NiceDayWidgetStore.agendaWidgetKind, provider: NiceDayAgendaProvider()) {
                WidgetAgendaPaper(agenda: $0.agenda, background: $0.background)
            }
        }
    }
}

@available(iOS 17.0, macOS 14.0, *)
struct NiceDayWidgetDayEntity: AppEntity {
    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "日子")
    static var defaultQuery = NiceDayWidgetDayQuery()

    let id: String
    let title: String
    let subtitle: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)", subtitle: "\(subtitle)")
    }
}

@available(iOS 17.0, macOS 14.0, *)
struct NiceDayWidgetDayQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [NiceDayWidgetDayEntity] {
        let byID = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return identifiers.map { id in
            byID[id] ?? NiceDayWidgetDayEntity(id: id, title: "已删除的日子", subtitle: "请重新选择")
        }
    }

    func suggestedEntities() async throws -> [NiceDayWidgetDayEntity] {
        all
    }

    func entities(matching string: String) async throws -> [NiceDayWidgetDayEntity] {
        let query = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return all }
        return all.filter { $0.title.localizedStandardContains(query) || $0.subtitle.localizedStandardContains(query) }
    }

    private var all: [NiceDayWidgetDayEntity] {
        NiceDayWidgetStore.load().selections.map {
            NiceDayWidgetDayEntity(id: $0.id, title: $0.title, subtitle: $0.subtitle)
        }
    }
}

@available(iOS 17.0, macOS 14.0, *)
extension NiceDayWidgetBackgroundSelection: AppEnum, @unchecked Sendable {
    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "背景")
    static var caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .follow: "跟随主界面",
        .paper: "纸色",
        .mist: "雾山",
        .coast: "潮汐",
        .dune: "沙丘",
        .moon: "月夜",
        .photo: "自选照片",
    ]
}

@available(iOS 17.0, macOS 14.0, *)
struct NiceDayWidgetConfigurationIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "选择日子"
    static var description = IntentDescription("不选择时继续显示首页主卡。")

    @Parameter(title: "显示的日子", description: "留空时显示首页主卡。")
    var day: NiceDayWidgetDayEntity?

    @Parameter(title: "背景", description: "默认跟随主界面的背景。", default: .follow)
    var background: NiceDayWidgetBackgroundSelection

    @Parameter(
        title: "自选照片",
        description: "把背景选为「自选照片」后，使用这里选择的图片。",
        supportedTypeIdentifiers: ["public.image"]
    )
    var photo: IntentFile?
}

@available(iOS 17.0, macOS 14.0, *)
struct NiceDayAgendaConfigurationIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "选择日子"
    static var description = IntentDescription("留空时从全部日子中按日期排列。")

    @Parameter(title: "显示的日子", description: "可以多选，留空时自动显示。",
               size: [.systemSmall: .init(min: 0, max: 4),
                      .systemMedium: .init(min: 0, max: 3),
                      .systemLarge: .init(min: 0, max: 6)])
    var days: [NiceDayWidgetDayEntity]?

    @Parameter(title: "背景", description: "默认跟随主界面的背景。", default: .follow)
    var background: NiceDayWidgetBackgroundSelection

    @Parameter(
        title: "自选照片",
        description: "把背景选为「自选照片」后，使用这里选择的图片。",
        supportedTypeIdentifiers: ["public.image"]
    )
    var photo: IntentFile?
}

@available(iOS 17.0, macOS 14.0, *)
private extension NiceDayWidgetConfigurationIntent {
    var widgetPhotoData: Data? {
        resolvedWidgetPhotoData(from: photo, background: background)
    }

    func artwork(in snapshot: NiceDayWidgetSnapshot) -> NiceDayWidgetArtwork? {
        NiceDayWidgetBackgroundResolver.artwork(
            for: background,
            photoData: widgetPhotoData,
            snapshot: snapshot
        )
    }
}

@available(iOS 17.0, macOS 14.0, *)
private extension NiceDayAgendaConfigurationIntent {
    var widgetPhotoData: Data? {
        resolvedWidgetPhotoData(from: photo, background: background)
    }

    func artwork(in snapshot: NiceDayWidgetSnapshot) -> NiceDayWidgetArtwork? {
        NiceDayWidgetBackgroundResolver.artwork(
            for: background,
            photoData: widgetPhotoData,
            snapshot: snapshot
        )
    }
}

@available(iOS 17.0, macOS 14.0, *)
private func resolvedWidgetPhotoData(
    from photo: IntentFile?,
    background: NiceDayWidgetBackgroundSelection
) -> Data? {
    guard background == .photo, let photo else { return nil }
    if let url = photo.fileURL,
       let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
       size > NiceDayWidgetStore.maximumPickedImageBytes {
        return nil
    }
    let data = photo.data
    guard data.count <= NiceDayWidgetStore.maximumPickedImageBytes else { return nil }
    return data
}

@available(iOS 17.0, macOS 14.0, *)
struct NiceDayWidgetIntentProvider: AppIntentTimelineProvider {
    typealias Intent = NiceDayWidgetConfigurationIntent

    func placeholder(in context: Context) -> NiceDayWidgetEntry {
        let now = Date()
        return NiceDayWidgetEntry(
            date: now,
            card: NiceDayWidgetDocument.year.card(on: now),
            eventID: nil,
            background: placeholderArtwork()
        )
    }

    func snapshot(for configuration: Intent, in context: Context) async -> NiceDayWidgetEntry {
        let now = Date()
        let snapshot = context.isPreview && configuration.day == nil
            ? NiceDayWidgetSnapshot.empty
            : NiceDayWidgetStore.snapshot()
        return NiceDayWidgetEntry(
            date: now,
            card: snapshot.document.card(on: now, selectedID: configuration.day?.id),
            eventID: snapshot.document.eventID(selectedID: configuration.day?.id),
            background: configuration.artwork(in: snapshot)
        )
    }

    func timeline(for configuration: Intent, in context: Context) async -> Timeline<NiceDayWidgetEntry> {
        let snapshot = NiceDayWidgetStore.snapshot()
        let artwork = configuration.artwork(in: snapshot)
        let timeZone = TimeZone.current
        let entries = NiceDayWidgetTimeline.instants(from: Date(), in: timeZone).map {
            NiceDayWidgetEntry(
                date: $0,
                card: snapshot.document.card(
                    on: $0,
                    in: timeZone,
                    selectedID: configuration.day?.id
                ),
                eventID: snapshot.document.eventID(selectedID: configuration.day?.id),
                background: artwork
            )
        }
        return Timeline(entries: entries, policy: .atEnd)
    }
}

@available(iOS 17.0, macOS 14.0, *)
struct NiceDayAgendaIntentProvider: AppIntentTimelineProvider {
    typealias Intent = NiceDayAgendaConfigurationIntent

    func placeholder(in context: Context) -> NiceDayAgendaEntry {
        let now = Date()
        return entry(for: now, document: .preview(on: now), background: placeholderArtwork(),
                     configuration: Intent())
    }

    func snapshot(for configuration: Intent, in context: Context) async -> NiceDayAgendaEntry {
        let now = Date()
        if context.isPreview && configuration.days?.isEmpty != false {
            let preview = NiceDayWidgetSnapshot(
                document: .preview(on: now),
                artwork: nil
            )
            let backgroundSnapshot = configuration.background == .follow
                ? NiceDayWidgetSnapshot.empty
                : preview
            return entry(
                for: now,
                document: preview.document,
                background: configuration.artwork(in: backgroundSnapshot),
                configuration: configuration
            )
        }
        let snapshot = NiceDayWidgetStore.snapshot()
        return entry(
            for: now,
            document: snapshot.document,
            background: configuration.artwork(in: snapshot),
            configuration: configuration
        )
    }

    func timeline(for configuration: Intent,
                  in context: Context) async -> Timeline<NiceDayAgendaEntry> {
        let snapshot = NiceDayWidgetStore.snapshot()
        let artwork = configuration.artwork(in: snapshot)
        let timeZone = TimeZone.current
        let entries = NiceDayWidgetTimeline.instants(from: Date(), in: timeZone).map {
            entry(
                for: $0,
                document: snapshot.document,
                background: artwork,
                configuration: configuration,
                timeZone: timeZone
            )
        }
        return Timeline(entries: entries, policy: .atEnd)
    }

    private func entry(for date: Date, document: NiceDayWidgetDocument,
                       background: NiceDayWidgetArtwork?,
                       configuration: Intent,
                       timeZone: TimeZone = .current) -> NiceDayAgendaEntry {
        let selectedIDs = configuration.days.map { Set($0.map(\.id)) }
        return NiceDayAgendaEntry(
            date: date,
            agenda: document.agenda(on: date, in: timeZone, selectedIDs: selectedIDs),
            background: background
        )
    }
}

@main
struct NiceDayWidgetBundle: WidgetBundle {
    @WidgetBundleBuilder
    var body: some Widget {
        NiceDayWidget()
        NiceDayAgendaWidget()
    }
}
