import XCTest

/// 사람이 쓰듯 앱을 조작하는 테스트. 실제 기록과 떨어진 임시 파일(UITEST_SANDBOX)만 쓴다.
/// 이름은 모두 개발 지침에 적힌 예시다. 단계별 화면은 UITEST_SCREENSHOT_DIR 에 PNG 로 남긴다.
final class CourtNUITests: XCTestCase {
    private var app: XCUIApplication!

    private static let roster = """
    🎾 루키즈 월요 정모
    장소: 올림픽공원
    1. 김한울(여/2.5)
    2. 장재순(남/3.0)
    3. 박아름 게스트
    4. 최지원 남 3.5
    5. 이도윤(남/2.0) 지각
    6. 정민지(여/3.0)
    7. 한서준(남/중)
    8. 윤하은 여 2.0
    9. 오지호(남/4.0)
    """

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func launch(sandbox: String, reset: Bool = true, roster: String? = nil, seed: String? = nil) {
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launchEnvironment["UITEST_SANDBOX"] = sandbox
        app.launchEnvironment["UITEST_RESET"] = reset ? "1" : "0"
        app.launchEnvironment["UITEST_ROSTER"] = roster
        app.launchEnvironment["UITEST_SEED"] = seed
        app.launchEnvironment["UITEST_EXPORT_DIR"] = ProcessInfo.processInfo.environment["UITEST_SCREENSHOT_DIR"]
        app.launch()
    }

    // 느린 CI 에서도 시간 안에 끝나고 어디서 막혔는지 바로 보이게, 화면마다 따로 도는 테스트로 나눈다.
    // 테스트 이름을 바꾸거나 더하면 .github/workflows/ios-build.yml 의 tests 목록도 고친다.

    // MARK: - 오늘 모임: 정보 입력 → 명단 붙여넣기 → 칩 · NTRP

    func testMeetingAndRoster() throws {
        launch(sandbox: "meeting", roster: Self.roster)
        let name = element("meeting.name")
        XCTAssertTrue(name.waitForExistence(timeout: 60))
        shot("01-paste-roster", scrollTo: element("roster.parse"))
        scrollUp(to: name)
        type("루키즈", into: name)
        type("올림픽공원", into: element("meeting.court"))
        dismissKeyboard()  // 키보드가 아래 칸을 가리지 않게
        type("80000", into: scrolled("meeting.courtFee"))
        dismissKeyboard()
        type("16000", into: scrolled("meeting.ballFee"))
        dismissKeyboard()
        scrolled("roster.parse").tap()
        XCTAssertTrue(waitForLabel(element("roster.count"), containing: "9명"))
        XCTAssertTrue(scrolled("player.박아름.guest").isSelected, "게스트로 읽어야 해요")
        shot("02-player-cards")

        // 칩 한 번으로 성별 바꾸기
        let gender = element("player.박아름.gender")
        XCTAssertTrue(gender.label.contains("미정"))
        gender.tap()
        XCTAssertTrue(waitForLabel(gender, containing: "남"))
        gender.tap()
        XCTAssertTrue(waitForLabel(gender, containing: "여"))

        // NTRP 가이드 → 끄면 실력 칩이 사라지고, 켜면 입력해 둔 값이 그대로 돌아온다
        XCTAssertTrue(element("player.박아름.skill").exists)
        scrollUp(to: element("skill.guide"))
        element("skill.guide").tap()
        XCTAssertTrue(element("guide.close").waitForExistence(timeout: 15), "NTRP 가이드가 안 열렸어요")
        shot("02b-ntrp-guide")
        element("guide.close").tap()
        XCTAssertTrue(wait { !self.element("guide.close").exists })
        let toggle = app.switches["skill.toggle"].firstMatch
        toggle.tap()
        XCTAssertTrue(wait { !self.element("player.박아름.skill").exists }, "NTRP를 껐는데 실력 칩이 남아 있어요")
        toggle.tap()
        XCTAssertTrue(wait { self.element("player.장재순.skill").exists })
        XCTAssertTrue(element("player.장재순.skill").label.contains("3.0"))
    }

    // MARK: - 대진표: 옵션 → 만들기 → NTRP 끄기 → 맞교체 → 점수

    func testBracketAndScore() throws {
        launch(sandbox: "bracket", roster: Self.roster, seed: "players")
        XCTAssertTrue(app.tabBars.buttons["대진표"].waitForExistence(timeout: 60))
        app.tabBars.buttons["대진표"].tap()
        scrolled("bracket.mode.mixed").tap()
        shot("03-bracket-options")
        scrolled("bracket.mode.balanced").tap()
        scrolled("bracket.generate").tap()
        XCTAssertTrue(scrolled("score.1.1").waitForExistence(timeout: 60), "대진표가 안 만들어졌어요")
        shot("04-bracket")
        let gap = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '팀 실력 차'")).firstMatch
        XCTAssertTrue(gap.exists)
        let skillToggle = app.switches["skill.toggle"].firstMatch
        scrollUp(to: skillToggle)
        skillToggle.tap()
        XCTAssertTrue(wait { !gap.exists }, "NTRP를 껐는데 팀 실력 차가 남아 있어요")
        shot("04b-bracket-ntrp-off", scrollTo: element("score.1.1"))
        XCTAssertFalse(gap.exists, "NTRP를 껐는데 팀 실력 차가 남아 있어요")
        scrollUp(to: skillToggle)
        skillToggle.tap()
        _ = scrolled("score.1.1")  // 화면 밖 카드는 아직 안 만들어졌을 수 있어 지나가며 확인한다
        XCTAssertTrue(wait { gap.exists }, "NTRP를 다시 켰는데 팀 실력 차가 없어요")

        // 눌러서 맞교체: 쉬는 선수(1라운드의 지각 선수) ↔ 코트 선수
        let late = scrolled("seat.1.이도윤")
        late.tap()
        XCTAssertTrue(wait { late.isSelected }, "고른 선수가 표시되지 않아요")
        shot("05-swap-picked")
        late.tap()

        // 점수
        scrollUp(to: element("score.1.1"))
        element("score.1.1").tap()
        let plusA = element("scoreA.plus")
        XCTAssertTrue(plusA.waitForExistence(timeout: 15))
        for _ in 0..<6 { plusA.tap() }
        for _ in 0..<3 { element("scoreB.plus").tap() }
        shot("06-score")
        element("score.save").tap()
        XCTAssertTrue(wait { !plusA.exists })
        XCTAssertTrue(waitForLabel(element("score.1.1"), containing: "6 : 3"))
    }

    // MARK: - 텍스트 복사 · 공유 이미지

    func testShareImage() throws {
        launch(sandbox: "share", roster: Self.roster, seed: "bracket")
        XCTAssertTrue(app.tabBars.buttons["대진표"].waitForExistence(timeout: 60))
        app.tabBars.buttons["대진표"].tap()
        XCTAssertTrue(element("bracket.copy").waitForExistence(timeout: 20))
        element("bracket.copy").tap()
        XCTAssertTrue(element("toast").waitForExistence(timeout: 10))
        element("bracket.share").tap()
        XCTAssertTrue(element("share.image.0").waitForExistence(timeout: 30), "공유 이미지가 없어요")
        shot("07-share-story")
        element("share.format.정사각 1:1").tap()
        sleep(2)
        shot("08-share-square")
        app.buttons["닫기"].tap()
        XCTAssertTrue(wait { !self.element("share.image.0").exists })
    }

    // MARK: - 정산: 금액 → 계좌 → 공지 → 입금 체크 → 껐다 켜도 남는지

    func testSettlement() throws {
        launch(sandbox: "settle", roster: Self.roster, seed: "players")
        XCTAssertTrue(app.tabBars.buttons["정산"].waitForExistence(timeout: 60))
        app.tabBars.buttons["정산"].tap()
        XCTAssertTrue(waitForLabel(element("settle.unpaid"), containing: "미입금 9명"))
        scrolled("settle.guest.2000").tap()
        scrolled("settle.account").tap()
        type("코트은행", into: element("account.bank"))
        type("123-456-7890", into: element("account.number"))
        type("김한울", into: element("account.holder"))
        element("account.save").tap()
        let notice = element("settle.notice")
        XCTAssertTrue(waitForLabel(notice, containing: "코트은행 123-456-7890 (김한울)"))
        // (96,000 − 2,000) ÷ 8.5 = 11,058.8 → 11,100 · 게스트 13,100 · 지각 5,600
        for expected in ["총 96,000원", "1인 11,100원", "게스트 13,100원 (박아름)", "지각 5,600원 (이도윤)"] {
            XCTAssertTrue(notice.label.contains(expected), "\(expected) 없음: \(notice.label)")
        }
        shot("09-settlement-notice", scrollTo: element("settle.copy"))
        scrolled("settle.copy").tap()
        XCTAssertTrue(element("toast").waitForExistence(timeout: 10))
        let pay = scrolled("pay.김한울")
        pay.tap()
        XCTAssertTrue(wait { pay.isSelected })
        shot("10-payments")
        scrollUp(to: element("settle.unpaid"))
        XCTAssertTrue(waitForLabel(element("settle.unpaid"), containing: "미입금 8명"))
        shot("11-settlement-top")

        // 껐다 켜도 남아 있는지
        XCUIDevice.shared.press(.home)
        sleep(2)
        app.terminate()
        launch(sandbox: "settle", reset: false)
        app.tabBars.buttons["정산"].tap()
        XCTAssertTrue(waitForLabel(element("settle.unpaid"), containing: "미입금 8명"), "기록이 남아 있지 않아요")
    }

    // MARK: - 직접 타이핑 + 보관함 저장 · 불러오기

    func testTypedNamesAndArchive() throws {
        launch(sandbox: "archive")
        XCTAssertTrue(element("meeting.name").waitForExistence(timeout: 60))
        shot("12-empty")
        type("한울, 아름, 지원, 재순", into: scrolled("roster.text"))
        dismissKeyboard()
        scrolled("roster.parse").tap()
        XCTAssertTrue(waitForLabel(element("roster.count"), containing: "4명"))

        scrolled("roster.save").tap()
        let field = app.alerts.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 15))
        field.typeText("럽포")
        app.alerts.buttons["저장"].tap()

        element("meeting.archive").tap()
        XCTAssertTrue(element("archive.roster.럽포").waitForExistence(timeout: 15), "저장한 명단이 없어요")
        shot("13-archive")
        element("archive.new").tap()
        let start = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "새 모임 시작", "archive.new")).firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 15))
        start.tap()
        XCTAssertTrue(wait { !self.element("roster.count").exists && self.element("meeting.name").exists }, "새 모임이 비어 있지 않아요")

        element("meeting.archive").tap()
        XCTAssertTrue(element("archive.roster.럽포").waitForExistence(timeout: 15))
        element("archive.roster.럽포").tap()
        XCTAssertTrue(waitForLabel(scrolled("roster.count"), containing: "4명"), "명단을 불러오지 못했어요")
    }

    // MARK: - 다크 모드 화면

    func testDarkMode() throws {
        app.launchEnvironment["UITEST_DARK"] = "1"
        launch(sandbox: "dark", roster: Self.roster)
        XCTAssertTrue(element("meeting.name").waitForExistence(timeout: 60))
        scrolled("roster.parse").tap()
        XCTAssertTrue(waitForLabel(element("roster.count"), containing: "9명"))
        shot("14-dark-meeting")
        XCTAssertLessThan(screenBrightness(), 0.35, "다크 모드인데 화면이 밝아요")
        app.tabBars.buttons["대진표"].tap()
        scrolled("bracket.generate").tap()
        XCTAssertTrue(scrolled("score.1.1").waitForExistence(timeout: 60))
        shot("15-dark-bracket")
        XCTAssertLessThan(screenBrightness(), 0.35, "다크 모드인데 화면이 밝아요")
    }

    // MARK: - 도구

    /// 화면 전체의 평균 밝기 (0 = 검정, 1 = 흰색). 다크 모드가 정말 적용됐는지 캡처로 확인한다.
    private func screenBrightness() -> Double {
        guard let image = XCUIScreen.main.screenshot().image.cgImage else { return 1 }
        let side = 64
        var pixels = [UInt8](repeating: 0, count: side * side)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        return drawn ? Double(pixels.reduce(0) { $0 + Int($1) }) / Double(pixels.count) / 255 : 1
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// 화면 안(탭 바 위)에 보일 때까지 아래로 스크롤
    private func scrolled(_ identifier: String) -> XCUIElement {
        let target = element(identifier)
        for _ in 0..<14 where !isComfortablyVisible(target) { drag(from: 0.7, to: 0.4) }
        return target
    }

    private func scrollUp(to target: XCUIElement) {
        for _ in 0..<14 where !isComfortablyVisible(target) { drag(from: 0.35, to: 0.65) }
    }

    /// 입력 칸 위에서 끌면 스크롤이 안 될 수 있어 화면 왼쪽 가장자리를 끈다
    private func drag(from start: CGFloat, to end: CGFloat) {
        let a = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: start))
        a.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: end)), withVelocity: .default, thenHoldForDuration: 0.1)
    }

    private func isComfortablyVisible(_ target: XCUIElement) -> Bool {
        guard target.exists, !target.frame.isEmpty else { return false }
        let height = app.frame.height
        return target.frame.midY > height * 0.14 && target.frame.midY < height * 0.84 && target.isHittable
    }

    private func type(_ text: String, into field: XCUIElement) {
        XCTAssertTrue(field.waitForExistence(timeout: 15), "입력 칸이 없어요: \(field)")
        // 느린 러너에서는 첫 탭이 씹힐 수 있어, 이 칸이 정말 입력 상태인지 보고 다시 누른다
        for _ in 0..<5 {
            field.tap()
            if wait(8, { field.value(forKey: "hasKeyboardFocus") as? Bool == true }) { break }
        }
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 15), "키보드가 안 나왔어요")
        field.typeText(text)
        // 앱이 글자를 다 받기 전에 저장을 누르면 앞 글자만 저장된다 (숫자 칸은 쉼표를 넣어 보여 준다)
        func plain(_ text: String) -> String { text.replacingOccurrences(of: ",", with: "") }
        XCTAssertTrue(wait(30) { plain(field.value as? String ?? "").contains(plain(text)) }, "입력이 다 들어가지 않았어요: \(field.value ?? "")")
    }

    private func dismissKeyboard() {
        // 느린 러너에서는 탭이 씹힐 수 있어 키보드가 남아 있으면 다시 누른다
        let done = app.buttons["완료"].firstMatch
        for _ in 0..<3 {
            if done.exists { done.tap() }
            if wait(20, { !self.app.keyboards.firstMatch.exists }) { return }
        }
        XCTFail("키보드가 내려가지 않아요")
    }

    private func wait(_ timeout: TimeInterval = 15, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        return condition()
    }

    private func waitForLabel(_ target: XCUIElement, containing text: String) -> Bool {
        wait(20) { target.exists && target.label.contains(text) }
    }

    private func shot(_ name: String, scrollTo target: XCUIElement? = nil) {
        if let target { for _ in 0..<14 where !isComfortablyVisible(target) { drag(from: 0.7, to: 0.4) } }
        sleep(1)
        let capture = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: capture)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let folder = ProcessInfo.processInfo.environment["UITEST_SCREENSHOT_DIR"] {
            try? capture.pngRepresentation.write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(name).png"))
        }
    }

    override func tearDown() {
        if let run = testRun, run.failureCount > 0 { shot("zz-fail-\(name.filter(\.isLetter))") }
    }
}
