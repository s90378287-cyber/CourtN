import XCTest
#if canImport(CourtNCore)
@testable import CourtNCore
#else
@testable import CourtN
#endif

final class ModelTests: XCTestCase {
    func testPairingIsAlwaysMutual() {
        var p = Sample.players(4)
        p.setPair(p[0].id, with: p[1].id)
        p.setPair(p[2].id, with: p[0].id)
        XCTAssertEqual(p.map(\.partnerID), [p[2].id, nil, p[0].id, nil])
        p.removePlayer(p[0].id)
        XCTAssertTrue(p.allSatisfy { $0.partnerID == nil })
    }

    func testRosterCopyHasNewIDsAndKeepsPairs() {
        var p = Sample.players(3)
        p.setPair(p[0].id, with: p[2].id)
        p[1].attendance = Attendance(.late)
        let copy = p.copiedForNewMeeting()
        XCTAssertTrue(Set(copy.map(\.id)).isDisjoint(with: p.map(\.id)))
        XCTAssertEqual(copy[0].partnerID, copy[2].id)
        XCTAssertEqual(copy[1].attendance, .full)
    }

    func testMergeKeepsExistingInfo() {
        var p = [Player(name: "서연", gender: .female, skill: 2.5)]
        p.merge([Player(name: "서연", isGuest: true), Player(name: "지훈")])
        XCTAssertEqual(p.map(\.name), ["서연", "지훈"])
        XCTAssertEqual(p[0].skill, 2.5)
        XCTAssertTrue(p[0].isGuest)
    }

    func testFeatureLimits() {
        let mvp = FeatureLimits()
        XCTAssertTrue(mvp.isProUnlocked)
        XCTAssertTrue(mvp.allowsPlayers(count: 100))
        XCTAssertTrue(mvp.allowsSavingRoster(existingCount: 50))
        XCTAssertTrue(mvp.showsWatermark)

        let free = FeatureLimits(isProUnlocked: false, mvpForcesWatermark: false)
        XCTAssertTrue(free.allowsPlayers(count: 8))
        XCTAssertFalse(free.allowsPlayers(count: 9))
        XCTAssertTrue(free.allowsSavingRoster(existingCount: 0))
        XCTAssertFalse(free.allowsSavingRoster(existingCount: 1))
        XCTAssertTrue(free.showsWatermark)
        XCTAssertFalse(FeatureLimits(isProUnlocked: true, mvpForcesWatermark: false).showsWatermark)
    }

    /// 홈 화면 이름(project.yml)과 앱 안 이름이 어긋나지 않게
    func testDisplayNameMatchesProject() throws {
        let project = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("project.yml")
        let text = try String(contentsOf: project, encoding: .utf8)
        XCTAssertTrue(text.contains("APP_DISPLAY_NAME: \(AppBrand.displayName)\n"))
    }

    func testNewMeetingStartsOnTheHour() {
        let next = Meeting.nextHour(after: Sample.date.addingTimeInterval(58 * 60 + 12))
        XCTAssertEqual(Formats.time(next, calendar: Sample.seoul), "20:00")
    }

    func testFormats() {
        XCTAssertEqual(Formats.won(0), "0원")
        XCTAssertEqual(Formats.won(1_234_567), "1,234,567원")
        XCTAssertEqual(Formats.signedWon(2_000), "+2,000원")
        XCTAssertEqual(Formats.number(-1_000), "-1,000")
        XCTAssertEqual(Formats.duration(150), "2시간 30분")
        XCTAssertEqual(Formats.day(Sample.date, calendar: Sample.seoul), "12월 28일(월)")
    }

    // MARK: 저장 파일

    private func temporaryFile() throws -> AppDataFile {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return AppDataFile(url: folder.appendingPathComponent("courtn.json"))
    }

    func testSaveAndLoadRoundTrip() throws {
        let file = try temporaryFile()
        XCTAssertEqual(try file.load(), .empty)
        var players = Sample.players(9)
        players.setPair(players[0].id, with: players[1].id)
        var data = AppData()
        data.current = Meeting(name: "우리모임", date: Sample.date, courtFee: 1, players: players, settlement: .init(partialDiscount: .amount(3_000)))
        data.current.schedule = try BracketGenerator.generate(players: players, courts: 2, rounds: 3, mode: .mixed, seed: 1)
        data.current.paidPlayerIDs = [players[3].id]
        data.rosters = [SavedRoster(name: "평일모임", players: players, updatedAt: Sample.date)]
        data.account = BankAccount(bank: "은행", number: "1", holder: "총무")
        try file.save(data)
        XCTAssertEqual(try file.load(), .loaded(data))
    }

    func testSkillOptionIsSavedAndOldFilesDefaultToOn() throws {
        XCTAssertTrue(BracketOptions().usesSkill)
        var data = AppData()
        data.current.bracketOptions.usesSkill = false
        let saved = try AppDataFile.encode(data)
        XCTAssertFalse(try AppDataFile.decode(saved).current.bracketOptions.usesSkill)

        // 이 설정이 생기기 전 파일: 키가 없다
        let old = String(decoding: saved, as: UTF8.self).replacingOccurrences(of: #",\s*"usesSkill" : false"#, with: "", options: .regularExpression)
        XCTAssertFalse(old.contains("usesSkill"))
        XCTAssertTrue(try AppDataFile.decode(Data(old.utf8)).current.bracketOptions.usesSkill)
    }

    func testCustomNoticeIsSavedAndOldFilesHaveNone() throws {
        var data = AppData()
        data.current.customNotice = "8시까지 부탁해요"
        let saved = try AppDataFile.encode(data)
        XCTAssertEqual(try AppDataFile.decode(saved).current.customNotice, "8시까지 부탁해요")

        // 고치지 않으면 키를 쓰지 않으므로 이 기능이 생기기 전 파일과 모양이 같다
        let old = try AppDataFile.encode(AppData())
        XCTAssertFalse(String(decoding: old, as: UTF8.self).contains("customNotice"))
        XCTAssertNil(try AppDataFile.decode(old).current.customNotice)
    }

    func testPersonalExpensesAreSavedAndOldFilesHaveNone() throws {
        var data = AppData()
        data.current = Meeting(name: "우리모임", date: Sample.date, courtFee: 80_000, players: Sample.players(4))
        data.current.paidPlayerIDs = [data.current.players[0].id]
        data.current.customNotice = "8시까지 부탁해요"
        data.current.settlement = .init(rounding: .thousand, guestSurcharge: 2_000, partialDiscount: .percent(30))
        // 이 기능이 생기기 전 파일: 두 키가 없다
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: AppDataFile.encode(data)) as? [String: Any])
        var current = try XCTUnwrap(json["current"] as? [String: Any])
        var settlement = try XCTUnwrap(current["settlement"] as? [String: Any])
        XCTAssertNotNil(current.removeValue(forKey: "personalExpenses"))
        XCTAssertNotNil(settlement.removeValue(forKey: "usesPartialDiscount"))
        current["settlement"] = settlement
        json["current"] = current
        XCTAssertEqual(try AppDataFile.decode(JSONSerialization.data(withJSONObject: json)), data)

        data.current.personalExpenses = [PersonalExpense(playerID: data.current.players[1].id, label: "캔볼", amount: 9_000)]
        data.current.settlement.usesPartialDiscount = false
        XCTAssertEqual(try AppDataFile.decode(AppDataFile.encode(data)), data)
    }

    func testGuideCoversLevelsInOrder() {
        XCTAssertEqual(NTRPGuide.levels.map(\.score), ["1.5", "2.0", "2.5", "3.0", "3.5", "4.0", "4.5+"])
    }

    func testDamagedFileIsKept() throws {
        let file = try temporaryFile()
        try Data("{깨짐".utf8).write(to: file.url)
        guard case .damaged(let kept) = try file.load() else { return XCTFail("깨진 파일로 알아채지 못했어요") }
        XCTAssertEqual(try Data(contentsOf: kept), Data("{깨짐".utf8))
        XCTAssertEqual(try file.load(), .empty)
    }

    func testNewerVersionIsNotRead() throws {
        var data = AppData()
        data.formatVersion = 99
        XCTAssertThrowsError(try AppDataFile.decode(AppDataFile.encode(data)))
    }
}
