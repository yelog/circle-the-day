import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

private struct ImageFixtureError: Error {}

struct RunnerTests {
  private var photoA: String { "photo-" + String(repeating: "a", count: 64) }
  private var photoB: String { "photo-" + String(repeating: "b", count: 64) }

  private func card(
    _ json: String,
    at instant: String,
    in zone: String = "Asia/Shanghai"
  ) throws -> WidgetCard {
    let payload = try JSONDecoder().decode(
      NiceDayWidgetPayload.self,
      from: Data(json.utf8)
    )
    let date = try #require(ISO8601DateFormatter().date(from: instant))
    return payload.card(on: date, in: try #require(TimeZone(identifier: zone)))
  }

  private func document(_ json: String) throws -> NiceDayWidgetDocument {
    try JSONDecoder().decode(NiceDayWidgetDocument.self, from: Data(json.utf8))
  }

  private func agenda(
    _ json: String,
    at instant: String,
    in zone: String = "Asia/Shanghai",
    limit: Int = 6
  ) throws -> WidgetAgenda {
    let payload = try document(json)
    let date = try #require(ISO8601DateFormatter().date(from: instant))
    return payload.upcomingAgenda(
      on: date,
      in: try #require(TimeZone(identifier: zone)),
      limit: limit
    )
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

  @Test func localYearEndAndFixedDates() throws {
    #expect(try card(#"{"kind":"year"}"#, at: "2027-12-30T16:00:00Z").metric == .days(0))
    #expect(try card(#"{"kind":"year"}"#, at: "2027-12-31T16:00:00Z").metric == .days(365))
    #expect(try card(
      #"{"kind":"countdown","title":"出发","date":"2026-03-09"}"#,
      at: "2026-03-09T04:00:00Z"
    ).metric == .today)
    #expect(try card(
      #"{"kind":"due","title":"到期","date":"2026-03-09"}"#,
      at: "2026-03-01T04:00:00Z"
    ).metric == .weeks(1, remainingDays: 1))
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

  @Test func temporaryStoreRoundTripsPayload() throws {
    let json = #"{"kind":"lunar","title":"生日","dates":["2026-04-01","2027-03-21"]}"#
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("nice-day-widget-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: url) }
    #expect(try NiceDayWidgetStore.update(json, at: url))
    let loaded = NiceDayWidgetStore.load(from: url)
    let today = try #require(ISO8601DateFormatter().date(from: "2026-04-01T04:00:00Z"))
    #expect(loaded.card(on: today).metric == .today)
  }

  @Test func versionTwoAgendaUsesStableOrderAndSharedMetrics() throws {
    let json = #"""
    {
      "version": 2,
      "main": {"kind":"due","title":"宝宝","date":"2027-02-03"},
      "agenda": [
        {"kind":"countdown","title":"今天","date":"2026-12-07"},
        {"kind":"countdown","title":"同日一","date":"2026-12-09"},
        {"kind":"countdown","title":"同日二","date":"2026-12-09"},
        {"kind":"due","title":"不足一周","date":"2026-12-12"},
        {"kind":"due","title":"整周","date":"2026-12-14"},
        {"kind":"due","title":"周和天","date":"2026-12-17"},
        {"kind":"countdown","title":"已过","date":"2026-12-06"},
        {"kind":"lunar","title":"农历耗尽","dates":["2026-12-01"]}
      ]
    }
    """#
    let result = try agenda(json, at: "2026-12-07T04:00:00Z", limit: 100)
    #expect(result.items.map { $0.title } == [
      "今天", "同日一", "同日二", "不足一周", "整周", "周和天", "已过", "农历耗尽",
    ])
    #expect(result.total == 8)
    #expect(result.items[0].metric == .today)
    #expect(result.items[3].metric == .days(5))
    #expect(result.items[4].metric == .weeks(1, remainingDays: 0))
    #expect(result.items[5].metric == .weeks(1, remainingDays: 3))
    #expect(result.items[5].metric.compactLabel == "1 周 3 天")
    #expect(result.items[6].metricLabel == "已过 1 天")
    #expect(result.items[7].metricLabel == "已过 6 天")
  }

  @Test func versionTwoSupportsEmptyDataAndSevenMidnights() throws {
    let empty = try document(#"{"version":2,"main":{"kind":"year"},"agenda":[]}"#)
    let zone = try #require(TimeZone(identifier: "Asia/Shanghai"))
    let now = try #require(ISO8601DateFormatter().date(from: "2026-12-07T15:30:00Z"))
    #expect(empty.upcomingAgenda(on: now, in: zone).items.isEmpty)

    let instants = NiceDayWidgetTimeline.instants(from: now, in: zone)
    #expect(instants.count == 8)
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    #expect(instants.dropFirst().allSatisfy {
      calendar.component(.hour, from: $0) == 0
        && calendar.component(.minute, from: $0) == 0
    })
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

  @Test func oldSinglePayloadAndVersionTwoStoreStayCompatible() throws {
    let old = try document(#"{"kind":"countdown","title":"出发","date":"2026-12-09"}"#)
    let zone = try #require(TimeZone(identifier: "Asia/Shanghai"))
    let today = try #require(ISO8601DateFormatter().date(from: "2026-12-07T04:00:00Z"))
    #expect(old.upcomingAgenda(on: today, in: zone).total == 1)

    let json = #"""
    {
      "version": 2,
      "main": {"kind":"year"},
      "agenda": [
        {"kind":"countdown","title":"出发","date":"2026-12-09"}
      ]
    }
    """#
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("nice-day-widget-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: url) }
    #expect(try NiceDayWidgetStore.update(json, at: url))
    let loaded = NiceDayWidgetStore.load(from: url)
    #expect(loaded.upcomingAgenda(on: today, in: zone).total == 1)
  }

  @Test func backgroundConfigurationValidatesAndLoadsLeniently() throws {
    for preset in ["mist", "coast", "dune", "moon"] {
      let payload = try document(versionTwo(
        background: #"{"id":"\#(preset)","tone":"light","scrim":0}"#
      ))
      #expect(payload.background?.id == preset)
    }

    let photo = try document(versionTwo(
      background: #"{"id":"\#(photoA)","tone":"dark","scrim":255}"#
    ))
    #expect(photo.background?.id == photoA)
    #expect(photo.background?.tone == .dark)
    #expect(photo.background?.scrim == 255)

    let invalidBackgrounds = [
      "null",
      #"{"id":"fog","tone":"light","scrim":0}"#,
      #"{"id":"\#(photoA)X","tone":"light","scrim":0}"#,
      #"{"id":"mist","tone":"auto","scrim":0}"#,
      #"{"id":"mist","tone":"light","scrim":-1}"#,
      #"{"id":"mist","tone":"light","scrim":256}"#,
      #"{"id":"mist","tone":"light","scrim":1.5}"#,
    ]
    for background in invalidBackgrounds {
      #expect(throws: (any Error).self) {
        try document(versionTwo(background: background))
      }
    }

    let directory = try temporaryStoreDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("widget.json")
    let invalid = #"""
    {
      "version": 2,
      "main": {"kind":"countdown","title":"原始","date":"2026-12-09"},
      "agenda": [],
      "background": {"id":"mist","tone":"auto","scrim":0}
    }
    """#
    try Data(invalid.utf8).write(to: url)
    let loaded = NiceDayWidgetStore.snapshot(from: url)
    #expect(loaded.document.background == nil)
    #expect(loaded.artwork == nil)
    let today = try #require(ISO8601DateFormatter().date(from: "2026-12-07T04:00:00Z"))
    #expect(loaded.document.card(on: today).title == "原始")
  }

  @Test func photoStoreCommitsCleansAndRepairsImages() throws {
    let directory = try temporaryStoreDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("widget.json")
    let png = try imageData()
    let jpeg = try imageData(type: .jpeg)
    let jsonA = photoJSON(id: photoA)

    #expect(try NiceDayWidgetStore.update(jsonA, at: url))
    let imageAURL = NiceDayWidgetStore.imageURL(for: photoA, beside: url)
    #expect(!FileManager.default.fileExists(atPath: imageAURL.path))
    #expect(try NiceDayWidgetStore.update(jsonA, image: png, at: url))
    #expect(try Data(contentsOf: imageAURL) == png)
    #expect(try !NiceDayWidgetStore.update(jsonA, image: png, at: url))

    try FileManager.default.removeItem(at: imageAURL)
    #expect(try NiceDayWidgetStore.update(jsonA, image: png, at: url))
    #expect(NiceDayWidgetStore.snapshot(from: url).artwork != nil)

    #expect(try NiceDayWidgetStore.update(
      photoJSON(id: photoB, tone: "dark", scrim: 180),
      image: jpeg,
      at: url
    ))
    let imageBURL = NiceDayWidgetStore.imageURL(for: photoB, beside: url)
    #expect(!FileManager.default.fileExists(atPath: imageAURL.path))
    #expect(try Data(contentsOf: imageBURL) == jpeg)

    let preset = versionTwo(background: #"{"id":"coast","tone":"light","scrim":24}"#)
    #expect(try NiceDayWidgetStore.update(preset, at: url))
    let presetImageURL = NiceDayWidgetStore.imageURL(for: "coast", beside: url)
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

  @Test func missingAndInvalidImagesFallBackWithoutLosingData() throws {
    let directory = try temporaryStoreDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("widget.json")
    #expect(try NiceDayWidgetStore.update(photoJSON(id: photoA), at: url))

    let missing = NiceDayWidgetStore.snapshot(from: url)
    #expect(missing.artwork == nil)
    let today = try #require(ISO8601DateFormatter().date(from: "2026-12-07T04:00:00Z"))
    #expect(missing.document.card(on: today).title == "出发")

    let imageURL = NiceDayWidgetStore.imageURL(for: photoA, beside: url)
    try Data("not an image".utf8).write(to: imageURL)
    #expect(NiceDayWidgetStore.snapshot(from: url).artwork == nil)
    #expect(NiceDayWidgetStore.load(from: url).card(on: today).title == "出发")
  }

  @Test func invalidImageAndPublishFailureRollBackJSON() throws {
    let directory = try temporaryStoreDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("widget.json")
    let oldJSON = photoJSON(id: photoA)
    let oldImage = try imageData()
    #expect(try NiceDayWidgetStore.update(oldJSON, image: oldImage, at: url))
    let oldJSONData = try Data(contentsOf: url)
    let oldImageURL = NiceDayWidgetStore.imageURL(for: photoA, beside: url)

    for invalid in [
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
      #expect(try Data(contentsOf: url) == oldJSONData)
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
    #expect(try Data(contentsOf: url) == oldJSONData)
    #expect(try Data(contentsOf: oldImageURL) == oldImage)
    #expect(NiceDayWidgetStore.load(from: url).background?.id == photoA)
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

  @Test func snapshotDecodesPhotoOnlyOncePerTimelineLoad() throws {
    let directory = try temporaryStoreDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("widget.json")
    let data = try imageData()
    #expect(try NiceDayWidgetStore.update(photoJSON(id: photoA), image: data, at: url))

    let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
    let decoded = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    var decodeCount = 0
    let snapshot = NiceDayWidgetStore.snapshot(from: url) { _ in
      decodeCount += 1
      return decoded
    }
    #expect(decodeCount == 1)
    #expect(snapshot.artwork != nil)

    try FileManager.default.removeItem(
      at: NiceDayWidgetStore.imageURL(for: photoA, beside: url)
    )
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
