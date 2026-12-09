import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import Runner

private struct ImageFixtureError: Error {}

struct RunnerTests {
  private var photoA: String { "photo-" + String(repeating: "a", count: 64) }
  private var photoB: String { "photo-" + String(repeating: "b", count: 64) }

  private func card(_ json: String, at instant: String, in zone: String = "Asia/Shanghai") throws -> WidgetCard {
    let payload = try JSONDecoder().decode(NiceDayWidgetPayload.self, from: Data(json.utf8))
    let date = try #require(ISO8601DateFormatter().date(from: instant))
    return payload.card(on: date, in: try #require(TimeZone(identifier: zone)))
  }

  private func document(_ json: String) throws -> NiceDayWidgetDocument {
    try JSONDecoder().decode(NiceDayWidgetDocument.self, from: Data(json.utf8))
  }

  private func agenda(_ json: String, at instant: String,
                      in zone: String = "Asia/Shanghai",
                      limit: Int = 6) throws -> WidgetAgenda {
    let payload = try document(json)
    let date = try #require(ISO8601DateFormatter().date(from: instant))
    return payload.upcomingAgenda(on: date, in: try #require(TimeZone(identifier: zone)),
                                  limit: limit)
  }

  private func versionTwo(background: String) -> String {
    #"""
    {
      "version": 2,
      "main": {"kind":"countdown","title":"出发","date":"2026-12-09"},
      "agenda": [],
      "background": \#(background)
    }
    """#
  }

  private func photoJSON(id: String, tone: String = "light", scrim: Int = 64) -> String {
    versionTwo(background: #"{"id":"\#(id)","tone":"\#(tone)","scrim":\#(scrim)}"#)
  }

  private func imageData(width: Int = 2, height: Int = 2,
                         type: UTType = .png, fill: CGColor? = nil) throws -> Data {
    let context = try #require(
      CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
      )
    )
    if let fill {
      context.setFillColor(fill)
      context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    }
    let image = try #require(context.makeImage())
    let data = NSMutableData()
    let destination = try #require(
      CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil)
    )
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
      throw ImageFixtureError()
    }
    return data as Data
  }

  private func cgImage(_ data: Data) throws -> CGImage {
    let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
    return try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
  }

  private func temporaryStoreDirectory() throws -> URL {
    let directory = FileManager.default.temporaryDirectory
      .appendingPathComponent("nice-day-widget-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return directory
  }

  @Test func yearChangesAtLocalMidnight() throws {
    let year = #"{"kind":"year"}"#
    #expect(try card(year, at: "2027-12-30T16:00:00Z").metric == .days(0))
    #expect(try card(year, at: "2027-12-31T16:00:00Z").metric == .days(365))
    #expect(try card(year, at: "2027-12-31T16:00:00Z", in: "America/Los_Angeles").metric == .days(0))
  }

  @Test func yearFooterSharesYearEndCalculation() throws {
    let zone = try #require(TimeZone(identifier: "Asia/Shanghai"))
    let dec31 = try #require(ISO8601DateFormatter().date(from: "2026-12-31T04:00:00Z"))
    let dec30 = try #require(ISO8601DateFormatter().date(from: "2026-12-30T04:00:00Z"))
    let finalDay = WidgetDay(localDate: dec31, in: zone)
    #expect(WidgetYearProgress.remainingDays(for: finalDay) == 0)
    #expect(WidgetYearProgress.card(for: finalDay).metric == .days(0))
    #expect(WidgetYearProgress.remainingDays(for: WidgetDay(localDate: dec30, in: zone)) == 1)

    let payload = try document(#"""
    {
      "version": 2,
      "main": {"kind":"year"},
      "agenda": [
        {"kind":"countdown","title":"年底","date":"2026-12-31"}
      ]
    }
    """#)
    let result = payload.upcomingAgenda(on: dec31, in: zone)
    #expect(result.yearRemainingDays == 0)
    #expect(result.items.map { $0.title } == ["年底"])
  }

  @Test func fixedDatesAndDueWeeks() throws {
    let countdown = #"{"kind":"countdown","title":"出发","date":"2026-03-09"}"#
    let due = #"{"kind":"due","title":"到期","date":"2026-03-09"}"#
    #expect(try card(countdown, at: "2026-03-08T08:00:00Z", in: "America/Los_Angeles").metric == .days(1))
    for payload in [countdown, due] {
      #expect(try card(payload, at: "2026-03-09T04:00:00Z").metric == .today)
      let past = try card(payload, at: "2026-03-18T04:00:00Z")
      #expect(past.lead == "已过")
      #expect(past.metric == .days(9))
    }
    #expect(try card(due, at: "2026-03-03T04:00:00Z").metric == .days(6))
    #expect(try card(due, at: "2026-03-02T04:00:00Z").metric == .weeks(1, remainingDays: 0))
    #expect(try card(due, at: "2026-03-01T04:00:00Z").metric == .weeks(1, remainingDays: 1))
  }

  @Test func eventFormatsOverrideAutomaticAndIgnoreInvalidValues() throws {
    let due = #"{"kind":"due","title":"到期","date":"2026-02-07"}"#
    #expect(try card(due, at: "2026-01-31T04:00:00Z").metric == .weeks(1, remainingDays: 0))
    #expect(
      try card(
        #"{"kind":"due","title":"到期","date":"2026-02-07","format":"days"}"#,
        at: "2026-01-31T04:00:00Z"
      ).metric == .days(7)
    )
    for invalid in [#""unknown""#, "1", "true", "null"] {
      let json = #"{"kind":"due","title":"到期","date":"2026-02-07","format":\#(invalid)}"#
      #expect(try card(json, at: "2026-01-31T04:00:00Z").metric
        == .weeks(1, remainingDays: 0))
    }

    let countdown = #"{"kind":"countdown","title":"出发","date":"2026-02-10"}"#
    #expect(try card(countdown, at: "2026-01-31T04:00:00Z").metric == .days(10))
    #expect(
      try card(
        #"{"kind":"countdown","title":"出发","date":"2026-02-10","format":"weeks"}"#,
        at: "2026-01-31T04:00:00Z"
      ).metric == .weeks(1, remainingDays: 3)
    )
    #expect(
      try card(
        #"{"kind":"countdown","title":"出发","date":"2026-03-30","format":"months"}"#,
        at: "2026-01-31T04:00:00Z"
      ).metric == .months(1, remainingDays: 30)
    )
    #expect(
      try card(
        #"{"kind":"countdown","title":"出发","date":"2026-03-30","format":"days"}"#,
        at: "2026-01-31T04:00:00Z"
      ).metric == .days(58)
    )
  }

  @Test func explicitWeeksUseAbsoluteDaysAndOmitZeroRemainder() throws {
    let short = #"{"kind":"countdown","title":"近","date":"2026-02-06","format":"weeks"}"#
    let whole = #"{"kind":"countdown","title":"整周","date":"2026-02-07","format":"weeks"}"#
    let mixed = #"{"kind":"countdown","title":"周天","date":"2026-03-02","format":"weeks"}"#
    let past = #"{"kind":"countdown","title":"已过","date":"2026-01-01","format":"weeks"}"#

    #expect(try card(short, at: "2026-01-31T04:00:00Z").metric == .days(6))
    #expect(try card(whole, at: "2026-01-31T04:00:00Z").metric
      == .weeks(1, remainingDays: 0))
    #expect(try card(whole, at: "2026-01-31T04:00:00Z").metric.compactLabel == "1 周")
    #expect(try card(mixed, at: "2026-01-31T04:00:00Z").metric
      == .weeks(4, remainingDays: 2))
    let pastCard = try card(past, at: "2026-01-31T04:00:00Z")
    #expect(pastCard.lead == "已过")
    #expect(pastCard.metric == .weeks(4, remainingDays: 2))
  }

  @Test func calendarMonthFormatUsesEarlierDateAnchorAndClamps() throws {
    let short = #"{"kind":"countdown","title":"不足月","date":"2026-02-20","format":"months"}"#
    let february = #"{"kind":"countdown","title":"二月","date":"2026-02-28","format":"months"}"#
    let march30 = #"{"kind":"countdown","title":"三月末","date":"2026-03-30","format":"months"}"#
    let march31 = #"{"kind":"countdown","title":"整两月","date":"2026-03-31","format":"months"}"#
    let leap = #"{"kind":"countdown","title":"闰月","date":"2028-02-29","format":"months"}"#
    let past = #"{"kind":"countdown","title":"过去","date":"2026-01-31","format":"months"}"#

    #expect(try card(short, at: "2026-01-31T04:00:00Z").metric == .days(20))
    #expect(try card(february, at: "2026-01-31T04:00:00Z").metric
      == .months(1, remainingDays: 0))
    #expect(try card(february, at: "2026-01-31T04:00:00Z").metric.compactLabel
      == "1 个月")
    #expect(try card(march30, at: "2026-01-31T04:00:00Z").metric
      == .months(1, remainingDays: 30))
    #expect(try card(march30, at: "2026-01-31T04:00:00Z").metric.compactLabel
      == "1 个月 30 天")
    #expect(try card(march31, at: "2026-01-31T04:00:00Z").metric
      == .months(2, remainingDays: 0))
    #expect(try card(leap, at: "2028-01-31T04:00:00Z").metric
      == .months(1, remainingDays: 0))

    let pastCard = try card(past, at: "2026-03-30T04:00:00Z")
    #expect(pastCard.lead == "已过")
    #expect(pastCard.metric == .months(1, remainingDays: 30))
  }

  @Test func anniversariesResolveNextOccurrenceBeforeFormatting() throws {
    let solar = #"""
    {"kind":"anniversary","title":"生日","date":"2020-01-31","format":"months"}
    """#
    let solarCard = try card(solar, at: "2026-02-01T04:00:00Z")
    #expect(solarCard.dateLabel == "2027 年 1 月 31 日")
    #expect(solarCard.metric == .months(11, remainingDays: 30))

    let lunar = #"""
    {"kind":"lunar","title":"农历生日","dates":["2026-03-30","2027-03-20"],
     "format":"months"}
    """#
    let lunarCard = try card(lunar, at: "2026-01-31T04:00:00Z")
    #expect(lunarCard.dateLabel == "2026 年 3 月 30 日")
    #expect(lunarCard.metric == .months(1, remainingDays: 30))
  }

  @Test func yearFormatAppliesToMainCardAndAgendaFooter() throws {
    let weeksJSON = #"""
    {
      "version": 2,
      "yearFormat": "weeks",
      "main": {"kind":"year","format":"months"},
      "agenda": [
        {"kind":"countdown","title":"年底","date":"2026-12-31"}
      ]
    }
    """#
    let weeks = try document(weeksJSON)
    let today = try #require(ISO8601DateFormatter().date(from: "2026-12-07T04:00:00Z"))
    let zone = try #require(TimeZone(identifier: "Asia/Shanghai"))
    #expect(weeks.yearFormat == .weeks)
    #expect(weeks.card(on: today, in: zone).metric == .weeks(3, remainingDays: 3))
    #expect(weeks.upcomingAgenda(on: today, in: zone).yearMetric
      == .weeks(3, remainingDays: 3))

    let monthsJSON = #"""
    {
      "version": 2,
      "yearFormat": "months",
      "main": {"kind":"year"},
      "agenda": [
        {"kind":"countdown","title":"年底","date":"2026-12-31"}
      ]
    }
    """#
    let months = try document(monthsJSON)
    let january = try #require(ISO8601DateFormatter().date(from: "2026-01-31T04:00:00Z"))
    #expect(months.card(on: january, in: zone).metric == .months(11, remainingDays: 0))
    #expect(months.upcomingAgenda(on: january, in: zone).yearMetric
      == .months(11, remainingDays: 0))

    let finalDay = try #require(ISO8601DateFormatter().date(from: "2026-12-31T04:00:00Z"))
    #expect(weeks.card(on: finalDay, in: zone).metric == .days(0))
    #expect(months.card(on: finalDay, in: zone).metric == .days(0))
    #expect(weeks.upcomingAgenda(on: finalDay, in: zone).yearMetric == .days(0))
    #expect(months.upcomingAgenda(on: finalDay, in: zone).yearMetric == .days(0))
  }

  @Test func eventFormatsStayPerObjectAndYearFormatFallsBackSafely() throws {
    let json = #"""
    {
      "version": 2,
      "main": {"kind":"countdown","title":"主卡","date":"2026-03-30","format":"months"},
      "agenda": [
        {"kind":"countdown","title":"清单缺省","date":"2026-03-30"},
        {"kind":"due","title":"清单自动","date":"2026-02-07"},
        {"kind":"countdown","title":"清单周","date":"2026-02-10","format":"weeks"}
      ]
    }
    """#
    let payload = try document(json)
    let today = try #require(ISO8601DateFormatter().date(from: "2026-01-31T04:00:00Z"))
    let zone = try #require(TimeZone(identifier: "Asia/Shanghai"))
    let main = payload.card(on: today, in: zone)
    let result = payload.upcomingAgenda(on: today, in: zone)
    #expect(main.metric == .months(1, remainingDays: 30))
    #expect(result.items.first { $0.title == "清单缺省" }?.metric == .days(58))
    #expect(result.items.first { $0.title == "清单自动" }?.metric
      == .weeks(1, remainingDays: 0))
    #expect(result.items.first { $0.title == "清单周" }?.metric
      == .weeks(1, remainingDays: 3))

    for invalid in [#""unknown""#, "1", "true", "null"] {
      let yearJSON = #"""
      {
        "version": 2,
        "yearFormat": \#(invalid),
        "main": {"kind":"year"},
        "agenda": []
      }
      """#
      let year = try document(yearJSON)
      #expect(year.yearFormat == .automatic)
      let dec7 = try #require(ISO8601DateFormatter().date(from: "2026-12-07T04:00:00Z"))
      #expect(year.card(on: dec7, in: zone).metric == .days(24))
      #expect(year.upcomingAgenda(on: dec7, in: zone).yearMetric == .days(24))
    }
  }

  @Test func anniversaryKeepsOriginalYearAndLeapDay() throws {
    let birthday = #"{"kind":"anniversary","title":"生日","date":"2028-02-29"}"#
    #expect(try card(birthday, at: "2026-02-28T04:00:00Z").dateLabel == "2028 年 2 月 29 日")
    #expect(try card(birthday, at: "2028-02-29T04:00:00Z").metric == .today)
    #expect(try card(birthday, at: "2029-02-28T04:00:00Z").metric == .today)
    #expect(try card(birthday, at: "2031-03-01T04:00:00Z").dateLabel == "2032 年 2 月 29 日")
  }

  @Test func lunarDatesIncludeTodayThenExpire() throws {
    let lunar = #"{"kind":"lunar","title":"生日","dates":["2026-04-01","2027-03-21"]}"#
    #expect(try card(lunar, at: "2026-04-01T04:00:00Z").metric == .today)
    #expect(try card(lunar, at: "2026-04-02T04:00:00Z").dateLabel == "2027 年 3 月 21 日")
    #expect(try card(lunar, at: "2027-03-21T04:00:00Z").metric == .today)
    let past = try card(lunar, at: "2027-03-22T04:00:00Z")
    #expect(past.metric == .update)
    #expect(past.lead == "农历纪念日")
    #expect(past.dateLabel == "打开 App 更新")
  }

  @Test func lunarMonthlyUsesDatesWithMonthlyCopy() throws {
    let monthly = #"""
    {"kind":"lunar","title":"农历初一","monthly":true,
     "dates":["2026-12-06","2027-01-05","2027-02-04"]}
    """#
    let upcoming = try card(monthly, at: "2026-12-07T04:00:00Z")
    #expect(upcoming.lead == "还有")
    #expect(upcoming.detail == "农历每月")
    #expect(upcoming.dateLabel == "2027 年 1 月 5 日")
    #expect(upcoming.metric == .days(29))

    let today = try card(monthly, at: "2027-01-05T04:00:00Z")
    #expect(today.lead == "农历每月")
    #expect(today.detail == "")
    #expect(today.metric == .today)

    let expired = try card(monthly, at: "2027-02-05T04:00:00Z")
    #expect(expired.metric == .update)
    #expect(expired.lead == "农历每月")
  }

  @Test func lunarMonthlySubtitleAvoidsYearlyWording() throws {
    let monthly = try JSONDecoder().decode(
      NiceDayWidgetPayload.self,
      from: Data(
        #"{"kind":"lunar","title":"农历初一","monthly":true,"dates":["2999-01-01"]}"#
          .utf8
      )
    )
    let monthlySelection = NiceDayWidgetEvent(id: "monthly", payload: monthly).selection
    #expect(monthlySelection?.subtitle == "2999 年 1 月 1 日 · 农历每月")
    #expect(monthlySelection?.subtitle.contains("每年") == false)
    #expect(monthlySelection?.subtitle.contains("纪念") == false)

    let legacy = try JSONDecoder().decode(
      NiceDayWidgetPayload.self,
      from: Data(
        #"{"kind":"lunar","title":"农历生日","dates":["2999-01-02"]}"#.utf8
      )
    )
    #expect(
      NiceDayWidgetEvent(id: "legacy", payload: legacy).selection?.subtitle
        == "2999 年 1 月 2 日 · 农历每年"
    )

    let invalidMonthly = try JSONDecoder().decode(
      NiceDayWidgetPayload.self,
      from: Data(
        #"{"kind":"lunar","title":"农历生日","monthly":"yes","dates":["2999-01-03"]}"#
          .utf8
      )
    )
    #expect(
      NiceDayWidgetEvent(id: "invalid", payload: invalidMonthly).selection?.subtitle
        == "2999 年 1 月 3 日 · 农历每年"
    )
  }

  @Test func invalidDatesRejectTheUpdate() {
    for date in ["2027-02-29", "2026-02-30", "2026-2-01", "2026-00-12"] {
      let json = #"{"kind":"due","title":"到期","date":"\#(date)"}"#
      #expect(throws: (any Error).self) {
        try JSONDecoder().decode(NiceDayWidgetPayload.self, from: Data(json.utf8))
      }
    }
  }

  @Test func emptyPayloadRendersAddPromptWithoutSelection() throws {
    let payload = try JSONDecoder().decode(
      NiceDayWidgetPayload.self,
      from: Data(#"{"kind":"empty"}"#.utf8)
    )
    #expect(payload.isYearOrEmpty)
    #expect(payload.pickerTitle == nil)
    let today = try #require(ISO8601DateFormatter().date(from: "2026-12-07T04:00:00Z"))
    let card = payload.card(on: today, in: try #require(TimeZone(identifier: "Asia/Shanghai")))
    #expect(card.title == "圈个日子")
    #expect(card.metric == .empty)
    #expect(card.dateLabel == "打开 App 添加")
    #expect(NiceDayWidgetEvent(id: "empty", payload: payload).selection == nil)
  }

  @Test func temporaryStoreRoundTripsPayload() throws {
    let json = #"{"kind":"due","title":"到期","date":"2026-03-09"}"#
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("nice-day-widget-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: url) }
    #expect(try NiceDayWidgetStore.update(json, at: url))
    let loaded = NiceDayWidgetStore.load(from: url)
    let today = try #require(ISO8601DateFormatter().date(from: "2026-02-21T04:00:00Z"))
    #expect(loaded.card(on: today).metric == .weeks(2, remainingDays: 2))
  }

  @Test func agendaFiltersSortsAndKeepsSameDayInputOrder() throws {
    let json = #"""
    {
      "version": 2,
      "main": {"kind":"due","title":"宝宝","date":"2027-02-03"},
      "agenda": [
        {"kind":"countdown","title":"今天","date":"2026-12-07"},
        {"kind":"countdown","title":"后天 A","date":"2026-12-09"},
        {"kind":"countdown","title":"后天 B","date":"2026-12-09"},
        {"kind":"countdown","title":"早已过去","date":"2026-12-06"},
        {"kind":"due","title":"六天","date":"2026-12-13"},
        {"kind":"due","title":"七天","date":"2026-12-14"},
        {"kind":"due","title":"十天","date":"2026-12-17"},
        {"kind":"lunar","title":"农历耗尽","dates":["2026-12-01"]},
        {"kind":"lunar","title":"农历下周","dates":["2026-12-16"]},
        {"kind":"anniversary","title":"明年生日","date":"2026-01-18"}
      ]
    }
    """#
    let payload = try document(json)
    let result = try agenda(json, at: "2026-12-07T04:00:00Z", limit: 100)
    let capped = try agenda(json, at: "2026-12-07T04:00:00Z")
    let titles = result.items.map { $0.title }
    #expect(titles == [
      "今天", "后天 A", "后天 B", "六天", "七天", "农历下周", "十天", "明年生日",
      "早已过去", "农历耗尽"
    ])
    #expect(result.total == 10)
    #expect(capped.total == 10)
    #expect(capped.items.count == 6)
    #expect(result.items[0].metric == .today)
    #expect(result.items[0].isToday)
    #expect(result.items[3].metric == .days(6))
    #expect(result.items[4].metric == .weeks(1, remainingDays: 0))
    #expect(result.items[4].metric.compactLabel == "1 周")
    #expect(result.items[6].metric == .weeks(1, remainingDays: 3))
    #expect(result.items[6].metric.compactLabel == "1 周 3 天")
    #expect(result.items[5].dateLabel == "12/16")
    #expect(result.items[8].metricLabel == "已过 1 天")
    #expect(result.items[9].metricLabel == "已过 6 天")
    let today = try #require(ISO8601DateFormatter().date(from: "2026-12-07T04:00:00Z"))
    let main = payload.card(on: today, in: try #require(TimeZone(identifier: "Asia/Shanghai")))
    #expect(main.title == "宝宝")
    #expect(main.metric == .weeks(8, remainingDays: 2))
  }

  @Test func annualAgendaRespectsStartYearAndRollsForward() throws {
    let json = #"""
    {
      "version": 2,
      "main": {"kind":"year"},
      "agenda": [
        {"kind":"anniversary","title":"未来闰日","date":"2028-02-29"},
        {"kind":"anniversary","title":"旧闰日","date":"2020-02-29"}
      ]
    }
    """#
    let first = try agenda(json, at: "2026-12-07T04:00:00Z")
    #expect(first.items.map { $0.title } == ["旧闰日", "未来闰日"])
    #expect(first.items[0].date.label == "2027 年 2 月 28 日")
    #expect(first.items[1].date.label == "2028 年 2 月 29 日")

    let afterFirst = try agenda(json, at: "2027-03-01T04:00:00Z")
    #expect(afterFirst.items.map { $0.title } == ["未来闰日", "旧闰日"])
    #expect(afterFirst.items.allSatisfy { $0.date.label == "2028 年 2 月 29 日" })
  }

  @Test func oldSinglePayloadFeedsMainAndAgenda() throws {
    let countdown = try document(#"{"kind":"countdown","title":"出发","date":"2026-03-09"}"#)
    let start = try #require(ISO8601DateFormatter().date(from: "2026-03-01T04:00:00Z"))
    let zone = try #require(TimeZone(identifier: "Asia/Shanghai"))
    let result = countdown.upcomingAgenda(on: start, in: zone)
    #expect(countdown.card(on: start, in: zone).metric == .days(8))
    #expect(result.items.map { $0.title } == ["出发"])

    let year = try document(#"{"kind":"year"}"#)
    #expect(year.upcomingAgenda(on: start, in: zone).items.isEmpty)

    let expiredLunar = try document(
      #"{"kind":"lunar","title":"生日","dates":["2026-04-01","2027-03-21"]}"#
    )
    let expiredDate = try #require(ISO8601DateFormatter().date(from: "2027-03-22T04:00:00Z"))
    #expect(expiredLunar.card(on: expiredDate, in: zone).metric == .update)
    let expiredItems = expiredLunar.upcomingAgenda(on: expiredDate, in: zone).items
    #expect(expiredItems.map { $0.title } == ["生日"])
    #expect(expiredItems[0].isPast)
    #expect(expiredItems[0].metricLabel == "已过 1 天")
  }

  @Test func versionTwoAllowsExplicitEmptyAgenda() throws {
    let empty = try document(#"{"version":2,"main":{"kind":"year"},"agenda":[]}"#)
    let today = try #require(ISO8601DateFormatter().date(from: "2026-12-07T04:00:00Z"))
    let zone = try #require(TimeZone(identifier: "Asia/Shanghai"))
    #expect(empty.upcomingAgenda(on: today, in: zone).total == 0)
    #expect(empty.upcomingAgenda(on: today, in: zone).savedCount == 0)
    #expect(empty.card(on: today, in: zone).title == "2026 年度进度")

    let fullAgenda = try document(#"""
    {
      "version": 2,
      "main": {"kind":"year"},
      "agenda": [
        {"kind":"countdown","title":"A","date":"2026-12-08"},
        {"kind":"countdown","title":"B","date":"2026-12-09"}
      ]
    }
    """#)
    #expect(fullAgenda.upcomingAgenda(on: today, in: zone).total == 2)
  }

  @Test func agendaShowsUpcomingBeforePastAndSelectionUsesStableIDs() throws {
    let payload = try document(#"""
    {
      "version": 2,
      "main": {"kind": "year"},
      "agenda": [
        {"id":"past","kind":"countdown","title":"已经过去","date":"2026-10-26"},
        {"id":"future","kind":"countdown","title":"马上到来","date":"2027-01-01"}
      ]
    }
    """#)
    let today = try #require(ISO8601DateFormatter().date(from: "2026-12-07T04:00:00Z"))
    let zone = try #require(TimeZone(identifier: "Asia/Shanghai"))
    let result = payload.upcomingAgenda(on: today, in: zone)
    #expect(result.total == 2)
    #expect(result.savedCount == 2)
    #expect(result.items.map { $0.title } == ["马上到来", "已经过去"])
    #expect(result.items[1].metricLabel == "已过 42 天")
    #expect(payload.selections.map(\.id) == ["past", "future"])
    #expect(payload.agenda(on: today, in: zone, selectedIDs: ["future"]).items
      .map(\.title) == ["马上到来"])
    #expect(payload.agenda(on: today, in: zone, selectedIDs: ["past"], limit: 1).items
      .map(\.metricLabel) == ["已过 42 天"])
    #expect(payload.agenda(on: today, in: zone, selectedIDs: []).total == 2)
    #expect(payload.agenda(on: today, in: zone, selectedIDs: ["past", "future"], limit: 1)
      .total == 2)
    #expect(payload.card(on: today, in: zone, selectedID: "past").title == "已经过去")
    #expect(payload.agenda(on: today, in: zone, selectedIDs: ["missing"]).items.isEmpty)
    let afterBoth = try #require(ISO8601DateFormatter().date(from: "2027-01-02T04:00:00Z"))
    let pastOnly = payload.upcomingAgenda(on: afterBoth, in: zone)
    #expect(pastOnly.total == 2)
    #expect(pastOnly.items.map { $0.title } == ["马上到来", "已经过去"])
    #expect(pastOnly.savedCount == 2)
  }

  @Test func agendaSeparatesDatesDirectionsAndFormattedNumbers() throws {
    let result = try agenda(#"""
      {"version":2,"main":{"kind":"year"},"agenda":[
        {"kind":"countdown","title":"期待","date":"2026-10-26","format":"weeks"},
        {"kind":"countdown","title":"我的天哪","date":"2021-04-18"},
        {"kind":"countdown","title":"元旦","date":"2027-01-01"},
        {"kind":"countdown","title":"见面","date":"2026-12-08"}
      ]}
      """#, at: "2026-12-08T04:00:00Z")
    #expect(result.items.map(\.dateStatusLabel) == [
      "12/08", "2027/01/01 · 还有", "10/26 · 已过", "2021/04/18 · 已过"
    ])
    #expect(result.items.map(\.metricLabel) == ["今天", "还有 24 天", "已过 6 周 1 天", "已过 2060 天"])
    #expect(result.items[2].metric.amounts.map(\.value) == [6, 1])
    #expect(result.items[2].metric.amounts.map(\.unit) == ["周", "天"])
    #expect(WidgetMetric.months(2, remainingDays: 0).amounts.map(\.unit) == ["个月"])
  }

  @Test func smallAgendaReservesFourRowsAndAdaptsToLargerType() {
    for side: CGFloat in [141, 158, 170] {
      let size = CGSize(width: side, height: side)
      let regular = WidgetCompactAgendaLayout(size: size, scale: 1, itemCount: 6)
      #expect(regular.visibleCount == 4)
      #expect(4 * regular.rowHeight + 2 * regular.verticalInset <= side)
      let enlarged = WidgetCompactAgendaLayout(size: size, scale: 2, itemCount: 6)
      #expect((1...2).contains(enlarged.visibleCount))
      #expect(enlarged.rowHeight > regular.rowHeight)
      #expect(enlarged.titleSize > regular.titleSize)
      #expect(enlarged.numberSize > regular.numberSize)
      let largest = WidgetCompactAgendaLayout(size: size, scale: 3.15, itemCount: 4)
      #expect(largest.visibleCount == 1)
    }
  }

  @Test func smallAgendaCentersShortListsAndHandlesEmptySelections() {
    let size = CGSize(width: 158, height: 158)
    let short = WidgetCompactAgendaLayout(size: size, scale: 1, itemCount: 2)
    #expect(short.visibleCount == 2)
    #expect(short.rowHeight * 2 < size.height - 2 * short.verticalInset)
    let empty = WidgetCompactAgendaLayout(size: size, scale: 1, itemCount: 0)
    #expect(empty.visibleCount == 0)
  }

  @Test func widgetGalleryShowsMixedFormatsInFirstFourRows() throws {
    let date = try #require(ISO8601DateFormatter().date(from: "2026-12-08T04:00:00Z"))
    let zone = try #require(TimeZone(identifier: "Asia/Shanghai"))
    let preview = NiceDayWidgetDocument.preview(on: date, in: zone)
    let rows = preview.agenda(on: date, in: zone, limit: WidgetCompactAgendaLayout.maximumRows)
    #expect(rows.items.map(\.metricLabel) == ["今天", "还有 24 天", "还有 8 周 2 天", "已过 2060 天"])
    #expect(rows.total == 6)
  }

  @Test func widgetSelectionsSurviveRenamesAndDoNotMoveToReplacementEvents() throws {
    let today = try #require(ISO8601DateFormatter().date(from: "2026-12-07T04:00:00Z"))
    let zone = try #require(TimeZone(identifier: "Asia/Shanghai"))
    let old = try document(#"""
    {"version":2,"main":{"kind":"year"},"agenda":[
      {"kind":"countdown","title":"旧快照","date":"2021-04-18"}
    ]}
    """#)
    #expect(old.agenda(on: today, in: zone).items.map(\.title) == ["旧快照"])
    #expect(old.selections.isEmpty)

    let edited = try document(#"""
    {"version":2,"main":{"kind":"year"},"agenda":[
      {"id":"another","kind":"countdown","title":"同名","date":"2026-12-08"},
      {"id":"kept","kind":"countdown","title":"改名后","date":"2021-04-18"}
    ]}
    """#)
    #expect(edited.agenda(on: today, in: zone, selectedIDs: ["kept", "deleted"]).items
      .map(\.title) == ["改名后"])
    #expect(edited.agenda(on: today, in: zone, selectedIDs: ["another"]).items
      .map(\.title) == ["同名"])
    #expect(edited.agenda(on: today, in: zone, selectedIDs: ["deleted"]).total == 0)
    #expect(edited.card(on: today, in: zone, selectedID: "deleted").title == "2026 年度进度")
  }

  @Test func versionTwoRejectsMissingOrNullShellFields() {
    let malformedShells = [
      #"{"version":2,"agenda":[]}"#,
      #"{"version":2,"main":null,"agenda":[]}"#,
      #"{"version":2,"main":{"kind":"year"}}"#,
      #"{"version":2,"main":{"kind":"year"},"agenda":null}"#,
    ]
    for json in malformedShells {
      #expect(throws: (any Error).self) {
        try JSONDecoder().decode(NiceDayWidgetDocument.self, from: Data(json.utf8))
      }
    }
  }

  @Test func malformedShellKeepsExistingStoredFile() throws {
    let oldJSON = #"{"kind":"countdown","title":"原始","date":"2026-12-09"}"#
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("nice-day-widget-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: url) }
    #expect(try NiceDayWidgetStore.update(oldJSON, at: url))
    let oldData = try Data(contentsOf: url)

    let malformedShells = [
      #"{"version":2,"agenda":[]}"#,
      #"{"version":2,"main":null,"agenda":[]}"#,
      #"{"version":2,"main":{"kind":"year"}}"#,
      #"{"version":2,"main":{"kind":"year"},"agenda":null}"#,
    ]
    for json in malformedShells {
      #expect(throws: (any Error).self) {
        try NiceDayWidgetStore.update(json, at: url)
      }
      let preserved = try Data(contentsOf: url)
      #expect(preserved == oldData)
    }

    let loaded = NiceDayWidgetStore.load(from: url)
    let today = try #require(ISO8601DateFormatter().date(from: "2026-12-07T04:00:00Z"))
    let zone = try #require(TimeZone(identifier: "Asia/Shanghai"))
    #expect(loaded.card(on: today, in: zone).title == "原始")
  }

  @Test func timelineUsesSevenLocalMidnights() throws {
    let zone = try #require(TimeZone(identifier: "Asia/Shanghai"))
    let now = try #require(ISO8601DateFormatter().date(from: "2026-12-07T15:30:00Z"))
    let instants = NiceDayWidgetTimeline.instants(from: now, in: zone)
    #expect(instants.count == 8)

    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    for instant in instants.dropFirst() {
      let components = calendar.dateComponents([.hour, .minute, .second], from: instant)
      #expect(components.hour == 0)
      #expect(components.minute == 0)
      #expect(components.second == 0)
    }
    let firstMidnight = try #require(ISO8601DateFormatter().date(from: "2026-12-07T16:00:00Z"))
    #expect(instants[1] == firstMidnight)
  }

  @Test func versionTwoStoreRoundTripsMainAndAgenda() throws {
    let json = #"""
    {
      "version": 2,
      "main": {"kind":"countdown","title":"出发","date":"2026-12-09"},
      "agenda": [
        {"kind":"countdown","title":"出发","date":"2026-12-09"},
        {"kind":"due","title":"宝宝","date":"2026-12-14"}
      ]
    }
    """#
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("nice-day-widget-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: url) }
    #expect(try NiceDayWidgetStore.update(json, at: url))
    let unchanged = try NiceDayWidgetStore.update(json, at: url)
    #expect(!unchanged)
    let loaded = NiceDayWidgetStore.load(from: url)
    let today = try #require(ISO8601DateFormatter().date(from: "2026-12-07T04:00:00Z"))
    let zone = try #require(TimeZone(identifier: "Asia/Shanghai"))
    #expect(loaded.card(on: today, in: zone).title == "出发")
    #expect(loaded.upcomingAgenda(on: today, in: zone).total == 2)
  }

  @Test func backgroundConfigurationValidatesIDsToneAndScrim() throws {
    for preset in ["mist", "coast", "dune", "moon"] {
      let payload = try document(versionTwo(
        background: #"{"id":"\#(preset)","tone":"dark","scrim":255}"#
      ))
      #expect(payload.background?.id == preset)
      #expect(payload.background?.tone == .dark)
      #expect(payload.background?.scrim == 255)
    }

    let photo = try document(versionTwo(
      background: #"{"id":"\#(photoA)","tone":"light","scrim":0}"#
    ))
    #expect(photo.background?.id == photoA)
    #expect(photo.background?.tone == .light)
    #expect(photo.background?.scrim == 0)
    #expect(NiceDayWidgetBackground.isValidID(photoA))

    let invalidBackgrounds = [
      "null",
      #"{"id":"fog","tone":"light","scrim":0}"#,
      #"{"id":"photo-\#(String(repeating: "a", count: 63))","tone":"light","scrim":0}"#,
      #"{"id":"photo-\#(String(repeating: "A", count: 64))","tone":"light","scrim":0}"#,
      #"{"id":"mist","tone":"auto","scrim":0}"#,
      #"{"id":"mist","tone":"light","scrim":-1}"#,
      #"{"id":"mist","tone":"light","scrim":256}"#,
      #"{"id":"mist","tone":"light","scrim":1.5}"#,
      #"{"id":"mist","tone":"light","scrim":"0"}"#,
      #"{"tone":"light","scrim":0}"#,
      #"{"id":"mist","scrim":0}"#,
      #"{"id":"mist","tone":"light"}"#,
    ]
    for background in invalidBackgrounds {
      #expect(throws: (any Error).self) {
        try document(versionTwo(background: background))
      }
    }

    #expect(try document(#"{"kind":"year"}"#).background == nil)
  }

  @Test func photoStoreCommitsImageAndCleansReplacedAssets() throws {
    let directory = try temporaryStoreDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("widget.json")
    let png = try imageData()
    let jpeg = try imageData(type: .jpeg)

    #expect(try NiceDayWidgetStore.update(photoJSON(id: photoA), image: png, at: url))
    let imageAURL = NiceDayWidgetStore.imageURL(for: photoA, beside: url)
    #expect(try Data(contentsOf: imageAURL) == png)
    #expect(NiceDayWidgetStore.snapshot(from: url).artwork != nil)

    #expect(try NiceDayWidgetStore.update(
      photoJSON(id: photoB, tone: "dark", scrim: 180),
      image: jpeg,
      at: url
    ))
    let imageBURL = NiceDayWidgetStore.imageURL(for: photoB, beside: url)
    #expect(!FileManager.default.fileExists(atPath: imageAURL.path))
    #expect(try Data(contentsOf: imageBURL) == jpeg)
    #expect(NiceDayWidgetStore.load(from: url).background?.id == photoB)

    let preset = versionTwo(background: #"{"id":"moon","tone":"light","scrim":24}"#)
    #expect(try NiceDayWidgetStore.update(preset, at: url))
    let presetImageURL = NiceDayWidgetStore.imageURL(for: "moon", beside: url)
    #expect(!FileManager.default.fileExists(atPath: presetImageURL.path))
    #expect(NiceDayWidgetStore.snapshot(from: url).artwork == nil)
    let presetImage = try imageData(width: 3, height: 2)
    #expect(try NiceDayWidgetStore.update(preset, image: presetImage, at: url))
    #expect(try Data(contentsOf: presetImageURL) == presetImage)
    #expect(NiceDayWidgetStore.snapshot(from: url).artwork != nil)
    #expect(try !NiceDayWidgetStore.update(preset, image: presetImage, at: url))

    let unrelatedURL = directory.appendingPathComponent("fog.image")
    let unrelatedData = Data("unrelated".utf8)
    try unrelatedData.write(to: unrelatedURL)

    let paper = #"""
    {
      "version": 2,
      "main": {"kind":"countdown","title":"出发","date":"2026-12-09"},
      "agenda": []
    }
    """#
    #expect(try NiceDayWidgetStore.update(paper, at: url))
    let remainingImages = try FileManager.default.contentsOfDirectory(
      at: directory,
      includingPropertiesForKeys: nil
    ).filter { $0.pathExtension == "image" }
    #expect(remainingImages.map(\.lastPathComponent) == ["fog.image"])
    #expect(try Data(contentsOf: unrelatedURL) == unrelatedData)
    #expect(NiceDayWidgetStore.snapshot(from: url).artwork == nil)
  }

  @Test func unchangedPhotoJSONWritesOrRepairsMissingImage() throws {
    let directory = try temporaryStoreDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("widget.json")
    let json = photoJSON(id: photoA, tone: "dark", scrim: 96)
    let image = try imageData()
    let imageURL = NiceDayWidgetStore.imageURL(for: photoA, beside: url)

    #expect(try NiceDayWidgetStore.update(json, at: url))
    #expect(!FileManager.default.fileExists(atPath: imageURL.path))
    #expect(try NiceDayWidgetStore.update(json, image: image, at: url))
    #expect(try Data(contentsOf: imageURL) == image)
    #expect(try !NiceDayWidgetStore.update(json, image: image, at: url))

    try FileManager.default.removeItem(at: imageURL)
    #expect(try NiceDayWidgetStore.update(json, image: image, at: url))
    #expect(try Data(contentsOf: imageURL) == image)
    #expect(NiceDayWidgetStore.snapshot(from: url).artwork != nil)
  }

  @Test func sameIDImageReplacementAndJSONFailureKeepOldState() throws {
    let directory = try temporaryStoreDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("widget.json")
    let imageURL = NiceDayWidgetStore.imageURL(for: photoA, beside: url)
    let firstJSON = photoJSON(id: photoA, tone: "light", scrim: 64)
    let firstImage = try imageData()
    #expect(try NiceDayWidgetStore.update(firstJSON, image: firstImage, at: url))

    let secondJSON = photoJSON(id: photoA, tone: "dark", scrim: 128)
    let secondImage = try imageData(type: .jpeg)
    #expect(try NiceDayWidgetStore.update(secondJSON, image: secondImage, at: url))
    let secondJSONData = try Data(contentsOf: url)
    #expect(try Data(contentsOf: imageURL) == secondImage)
    #expect(NiceDayWidgetStore.load(from: url).background?.tone == .dark)

    let backups = try FileManager.default.contentsOfDirectory(
      at: directory,
      includingPropertiesForKeys: nil
    ).filter { $0.lastPathComponent.hasSuffix(".backup") }
    #expect(backups.isEmpty)

    let thirdImage = try imageData(width: 3, height: 1, type: .png)
    try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: url.path)
    defer { try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: url.path) }
    #expect(throws: (any Error).self) {
      try NiceDayWidgetStore.update(
        photoJSON(id: photoA, tone: "light", scrim: 24),
        image: thirdImage,
        at: url
      )
    }
    try FileManager.default.setAttributes([.immutable: false], ofItemAtPath: url.path)

    #expect(try Data(contentsOf: url) == secondJSONData)
    #expect(try Data(contentsOf: imageURL) == secondImage)
    #expect(NiceDayWidgetStore.load(from: url).background?.tone == .dark)
  }

  @Test func missingCorruptOrInvalidBackgroundFallsBackToPaperData() throws {
    let directory = try temporaryStoreDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("widget.json")
    let json = photoJSON(id: photoA)
    #expect(try NiceDayWidgetStore.update(json, at: url))

    let missing = NiceDayWidgetStore.snapshot(from: url)
    #expect(missing.artwork == nil)
    let today = try #require(ISO8601DateFormatter().date(from: "2026-12-07T04:00:00Z"))
    let zone = try #require(TimeZone(identifier: "Asia/Shanghai"))
    #expect(missing.document.card(on: today, in: zone).title == "出发")

    let imageURL = NiceDayWidgetStore.imageURL(for: photoA, beside: url)
    try Data("not an image".utf8).write(to: imageURL)
    #expect(NiceDayWidgetStore.snapshot(from: url).artwork == nil)

    let invalidBackground = #"""
    {
      "version": 2,
      "main": {"kind":"countdown","title":"原始","date":"2026-12-09"},
      "agenda": [],
      "background": {"id":"fog","tone":"light","scrim":0}
    }
    """#
    try Data(invalidBackground.utf8).write(to: url, options: .atomic)
    let invalid = NiceDayWidgetStore.snapshot(from: url)
    #expect(invalid.artwork == nil)
    #expect(invalid.document.background == nil)
    #expect(invalid.document.card(on: today, in: zone).title == "原始")
  }

  @Test func invalidImagesAndPublishFailurePreserveCommittedStore() throws {
    let directory = try temporaryStoreDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("widget.json")
    let oldJSON = photoJSON(id: photoA)
    let oldImage = try imageData()
    #expect(try NiceDayWidgetStore.update(oldJSON, image: oldImage, at: url))
    let oldData = try Data(contentsOf: url)
    let oldImageURL = NiceDayWidgetStore.imageURL(for: photoA, beside: url)

    for invalid in [
      Data("not an image".utf8),
      Data(repeating: 0, count: NiceDayWidgetStore.maximumImageBytes + 1),
      try imageData(width: 1025, height: 1),
    ] {
      #expect(throws: (any Error).self) {
        try NiceDayWidgetStore.update(
          photoJSON(id: photoB, tone: "dark", scrim: 30),
          image: invalid,
          at: url
        )
      }
      #expect(try Data(contentsOf: url) == oldData)
      #expect(try Data(contentsOf: oldImageURL) == oldImage)
    }

    let blockedURL = NiceDayWidgetStore.imageURL(for: photoB, beside: url)
    try FileManager.default.createDirectory(at: blockedURL, withIntermediateDirectories: false)
    #expect(throws: (any Error).self) {
      try NiceDayWidgetStore.update(
        photoJSON(id: photoB, tone: "dark", scrim: 30),
        image: try imageData(),
        at: url
      )
    }
    #expect(try Data(contentsOf: url) == oldData)
    #expect(try Data(contentsOf: oldImageURL) == oldImage)
    #expect(NiceDayWidgetStore.load(from: url).background?.id == photoA)
  }

  @Test func timelineSnapshotDecodesPhotoOnceAndSkipsMissingFiles() throws {
    let directory = try temporaryStoreDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("widget.json")
    let data = try imageData()
    #expect(try NiceDayWidgetStore.update(photoJSON(id: photoA), image: data, at: url))

    let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
    let decoded = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    var decodeCount = 0
    let present = NiceDayWidgetStore.snapshot(from: url) { _ in
      decodeCount += 1
      return decoded
    }
    #expect(decodeCount == 1)
    #expect(present.artwork != nil)

    let imageURL = NiceDayWidgetStore.imageURL(for: photoA, beside: url)
    try FileManager.default.removeItem(at: imageURL)
    let missing = NiceDayWidgetStore.snapshot(from: url) { _ in
      decodeCount += 1
      return decoded
    }
    #expect(decodeCount == 1)
    #expect(missing.artwork == nil)
  }

  @Test func widgetBackgroundSelectionResolvesPerWidgetOverrides() throws {
    let image = try cgImage(try imageData(width: 4, height: 2))
    let mainDocument = try document(versionTwo(
      background: #"{"id":"mist","tone":"light","scrim":104}"#
    ))
    let mainArtwork = NiceDayWidgetArtwork(
      background: try #require(mainDocument.background),
      image: image
    )
    let snapshot = NiceDayWidgetSnapshot(document: mainDocument, artwork: mainArtwork)

    let follow = NiceDayWidgetBackgroundResolver.artwork(
      for: .follow,
      photoData: nil,
      snapshot: snapshot,
      presetImage: { _ in nil },
      photoArtwork: { _ in nil }
    )
    #expect(follow?.background.id == "mist")

    let paper = NiceDayWidgetBackgroundResolver.artwork(
      for: .paper,
      photoData: nil,
      snapshot: snapshot,
      presetImage: { _ in nil },
      photoArtwork: { _ in nil }
    )
    #expect(paper == nil)

    let moon = NiceDayWidgetBackgroundResolver.artwork(
      for: .moon,
      photoData: nil,
      snapshot: snapshot,
      presetImage: { id in id == "moon" ? image : nil },
      photoArtwork: { _ in nil }
    )
    #expect(moon?.background.id == "moon")
    #expect(moon?.background.tone == .dark)
    #expect(moon?.background.scrim == 65)

    let fallback = NiceDayWidgetBackgroundResolver.artwork(
      for: .moon,
      photoData: nil,
      snapshot: snapshot,
      presetImage: { _ in nil },
      photoArtwork: { _ in nil }
    )
    #expect(fallback?.background.id == "mist")
  }

  @Test func missingMainImageAndEmptySnapshotStillShowBundledPreset() throws {
    let image = try cgImage(try imageData(width: 4, height: 2))
    let moonDocument = try document(versionTwo(
      background: #"{"id":"moon","tone":"dark","scrim":65}"#
    ))

    let missingMainImage = NiceDayWidgetSnapshot(document: moonDocument, artwork: nil)
    let followed = NiceDayWidgetBackgroundResolver.artwork(
      for: .follow,
      photoData: nil,
      snapshot: missingMainImage,
      presetImage: { id in id == "moon" ? image : nil },
      photoArtwork: { _ in nil }
    )
    #expect(followed?.background.id == "moon")
    #expect(followed?.background.tone == .dark)

    let emptySnapshot = NiceDayWidgetBackgroundResolver.artwork(
      for: .moon,
      photoData: nil,
      snapshot: .empty,
      presetImage: { id in id == "moon" ? image : nil },
      photoArtwork: { _ in nil }
    )
    #expect(emptySnapshot?.background.id == "moon")
    #expect(emptySnapshot?.background.scrim == 65)

    let followedEmpty = NiceDayWidgetBackgroundResolver.artwork(
      for: .follow,
      photoData: nil,
      snapshot: .empty,
      presetImage: { id in id == "moon" ? image : nil },
      photoArtwork: { _ in nil }
    )
    #expect(followedEmpty?.background.id == "moon")
    #expect(followedEmpty?.background.tone == .dark)

    let paper = NiceDayWidgetBackgroundResolver.artwork(
      for: .paper,
      photoData: nil,
      snapshot: .empty,
      presetImage: { id in id == "moon" ? image : nil },
      photoArtwork: { _ in nil }
    )
    #expect(paper == nil)

    let storedPaperDocument = try document(#"""
    {"version":2,"main":{"kind":"year"},"agenda":[]}
    """#)
    let storedPaper = NiceDayWidgetSnapshot(
      document: storedPaperDocument,
      artwork: nil
    )
    let followedStoredPaper = NiceDayWidgetBackgroundResolver.artwork(
      for: .follow,
      photoData: nil,
      snapshot: storedPaper,
      presetImage: { id in id == "moon" ? image : nil },
      photoArtwork: { _ in nil }
    )
    #expect(followedStoredPaper == nil)
  }

  @Test func widgetPhotoUsesStableIDAndDetectsDarkOrLightArtwork() throws {
    let darkData = try imageData(
      width: 8,
      height: 8,
      fill: CGColor(red: 0.04, green: 0.04, blue: 0.05, alpha: 1)
    )
    let lightData = try imageData(
      width: 8,
      height: 8,
      fill: CGColor(red: 0.96, green: 0.95, blue: 0.92, alpha: 1)
    )
    let dark = try #require(NiceDayWidgetStore.photoArtwork(from: darkData))
    let light = try #require(NiceDayWidgetStore.photoArtwork(from: lightData))

    #expect(dark.background.id == NiceDayWidgetBackground.photoID(for: darkData))
    #expect(dark.background.tone == .dark)
    #expect(dark.background.scrim == NiceDayWidgetBackground.photoScrim)
    #expect(light.background.tone == .light)

    let resolved = NiceDayWidgetBackgroundResolver.artwork(
      for: .photo,
      photoData: darkData,
      snapshot: .empty,
      presetImage: { _ in nil }
    )
    #expect(resolved?.background.id == dark.background.id)
  }
}
