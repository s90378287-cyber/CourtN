import XCTest

/// 사람이 쓰듯 앱을 조작하는 테스트. 실제 기록과 떨어진 임시 파일(UITEST_SANDBOX)만 쓴다.
/// 이름은 모두 지어낸 것이다. 단계별 화면은 UITEST_SCREENSHOT_DIR 에 PNG 로 남긴다.
final class CourtNUITests: XCTestCase {
    private var app: XCUIApplication!

    private static let roster = """
    🎾 우리모임 월요 정모
    장소: 중앙코트
    1. 이서연(여/2.5)
    2. 박지훈(남/3.0)
    3. 김하늘 게스트
    4. 최유진 남 3.5
    5. 정우진(남/2.0) 지각
    6. 강수아(여/3.0)
    7. 한준호(남/중)
    8. 윤소라 여 2.0
    9. 오태민(남/4.0)
    """

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func launch(sandbox: String, reset: Bool = true, roster: String? = nil, screenshot: String? = nil, seed: String? = nil, splashSeconds: Int? = nil) {
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        if let splashSeconds {
            app.launchEnvironment["UITEST_SPLASH_SECONDS"] = String(splashSeconds)
        } else {
            app.launchArguments.append("-skipSplash")
        }
        app.launchEnvironment["UITEST_SANDBOX"] = sandbox
        app.launchEnvironment["UITEST_RESET"] = reset ? "1" : "0"
        app.launchEnvironment["UITEST_ROSTER"] = roster
        app.launchEnvironment["UITEST_OCR"] = screenshot
        app.launchEnvironment["UITEST_SEED"] = seed
        app.launchEnvironment["UITEST_EXPORT_DIR"] = ProcessInfo.processInfo.environment["UITEST_SCREENSHOT_DIR"]
        app.launch()
    }

    // 느린 CI 에서도 시간 안에 끝나고 어디서 막혔는지 바로 보이게, 화면마다 따로 도는 테스트로 나눈다.
    // 테스트 이름을 바꾸거나 더하면 .github/workflows/ios-build.yml 의 tests 목록도 고친다.

    // MARK: - 스플래시: 로고와 문구가 보이고, 저절로 메인 화면으로 넘어간다

    func testSplash() throws {
        // 느린 CI 에서는 요소 하나를 찾는 데 10초 넘게 걸리기도 해서, 확인과 캡처가 끝날 때까지 넉넉히 띄워 둔다
        launch(sandbox: "splash", splashSeconds: 120)
        let wordmark = element("splash.wordmark")
        XCTAssertTrue(wordmark.waitForExistence(timeout: 30), "스플래시가 안 보여요")
        shot("00-splash")
        XCTAssertTrue(wordmark.exists, "캡처하기 전에 스플래시가 사라졌어요")
        XCTAssertEqual(wordmark.label, "코트N")
        XCTAssertTrue(app.staticTexts["치는 즐거움만 남기다"].exists)
        XCTAssertTrue(app.staticTexts["READY. SET. CourtN."].exists)
        XCTAssertTrue(wordmark.waitForNonExistence(timeout: 180), "스플래시가 사라지지 않아요")
        XCTAssertTrue(element("roster.add").waitForExistence(timeout: 30), "메인 화면이 안 나와요")
    }

    // MARK: - 선수 추가: 이름만 적고 나머지는 눌러서 → 이어서 추가 → 고치기

    func testAddPlayersByTouch() throws {
        launch(sandbox: "touch")
        let add = element("roster.add")
        XCTAssertTrue(add.waitForExistence(timeout: 60))
        XCTAssertTrue(isComfortablyVisible(add), "빈 화면에서 선수 추가 버튼이 바로 보여야 해요")
        XCTAssertFalse(element("roster.text").exists, "붙여넣기 칸은 기본 화면에 없어야 해요")
        shot("01-empty")

        // 한 명: 이름 + 성별 → 저장 및 계속 추가
        add.tap()
        let name = element("edit.name")
        type("이서연", into: name)
        gender("여").tap()
        shot("02-add-player")
        element("edit.saveNext").tap()
        XCTAssertTrue(waitForLabel(element("edit.added"), containing: "이서연"), "이어서 추가되지 않았어요")

        // 두 명째: 이름 + 엔터
        type("박지훈", into: name)
        name.typeText("\n")
        XCTAssertTrue(waitForLabel(element("edit.added"), containing: "박지훈"), "엔터로 추가되지 않았어요")

        // 세 명째: 나머지 옵션도 모두 눌러서 고르고 저장
        type("김하늘", into: name)
        drag(from: 0.4, to: 0.3)  // 화면을 밀면 키보드가 내려간다
        XCTAssertTrue(wait { !self.app.keyboards.firstMatch.exists }, "키보드가 내려가지 않아요")
        XCTAssertFalse(gender("여").isSelected, "앞 선수의 성별이 남아 있어요")
        gender("남").tap()
        app.switches["edit.guest"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        scrolled("edit.pair").tap()
        let partner = app.buttons["이서연"].firstMatch
        XCTAssertTrue(partner.waitForExistence(timeout: 15), "페어 목록이 안 열렸어요")
        partner.tap()
        XCTAssertTrue(gender("남").isSelected)
        shot("02b-add-options")
        element("edit.save").tap()

        XCTAssertTrue(waitForLabel(element("roster.count"), containing: "3명"))
        XCTAssertTrue(element("player.이서연.gender").label.contains("여"))
        XCTAssertTrue(element("player.김하늘.gender").label.contains("남"))
        XCTAssertTrue(element("player.김하늘.guest").isSelected)
        XCTAssertFalse(element("player.김하늘.attendance").exists, "참석 칩이 남아 있어요")
        XCTAssertTrue(element("player.김하늘.pair").label.contains("이서연"))
        for chip in ["gender", "pair"] {
            XCTAssertTrue(element("player.김하늘.\(chip)").isSelected, "\(chip) 칩이 선택으로 읽히지 않아요")
        }
        XCTAssertFalse(element("player.김하늘.skill").isSelected)
        XCTAssertFalse(element("player.박지훈.guest").isSelected)
        let pairFrame = element("player.김하늘.pair").frame, guestFrame = element("player.김하늘.guest").frame
        XCTAssertTrue(guestFrame.minX >= pairFrame.maxX || guestFrame.minY >= pairFrame.maxY, "게스트 칩이 맨 끝이 아니에요")
        shot("02c-player-list")

        // 목록에서 선수를 누르면 같은 시트로 고친다
        scrolled("player.박지훈").tap()
        XCTAssertTrue(app.navigationBars["선수 고치기"].waitForExistence(timeout: 15), "고치기 시트가 안 열렸어요")
        XCTAssertFalse(element("edit.saveNext").exists)
        gender("남").tap()
        shot("02d-edit-player")
        element("edit.save").tap()
        XCTAssertTrue(waitForLabel(element("player.박지훈.gender"), containing: "남"), "고친 성별이 반영되지 않았어요")

        // 게스트는 목록에서 한 번에
        let guest = scrolled("player.박지훈.guest")
        guest.tap()
        XCTAssertTrue(wait { guest.isSelected })
    }

    // MARK: - 모임 정보 입력 → 명단 복붙 시트 → 칩 · NTRP

    func testMeetingAndRoster() throws {
        launch(sandbox: "meeting", roster: Self.roster)
        XCTAssertTrue(element("meeting.name").waitForExistence(timeout: 60))
        type("우리모임", into: scrolled("meeting.name"))
        dismissKeyboard()
        type("중앙코트", into: scrolled("meeting.court"))
        dismissKeyboard()  // 키보드가 아래 칸을 가리지 않게
        type("80000", into: scrolled("meeting.courtFee"))
        dismissKeyboard()
        type("16000", into: scrolled("meeting.ballFee"))
        dismissKeyboard()
        importRoster(shots: true)
        XCTAssertTrue(scrolled("player.김하늘.guest").isSelected, "게스트로 읽어야 해요")
        shot("03-player-cards")

        // 칩 한 번으로 성별 바꾸기
        let gender = element("player.김하늘.gender")
        XCTAssertTrue(gender.label.contains("미정"))
        gender.tap()
        XCTAssertTrue(waitForLabel(gender, containing: "남"))
        gender.tap()
        XCTAssertTrue(waitForLabel(gender, containing: "여"))

        // NTRP 가이드 → 끄면 실력 칩이 사라지고, 켜면 입력해 둔 값이 그대로 돌아온다
        XCTAssertTrue(element("player.김하늘.skill").exists)
        scrolled("skill.guide").tap()  // 모임 정보는 선수 목록 아래에 있다
        XCTAssertTrue(element("guide.close").waitForExistence(timeout: 15), "NTRP 가이드가 안 열렸어요")
        shot("03c-ntrp-guide")
        element("guide.close").tap()
        XCTAssertTrue(wait { !self.element("guide.close").exists })
        let toggle = app.switches["skill.toggle"].firstMatch
        toggle.tap()
        XCTAssertTrue(wait { !self.element("player.김하늘.skill").exists }, "NTRP를 껐는데 실력 칩이 남아 있어요")
        toggle.tap()
        XCTAssertTrue(wait { self.element("player.박지훈.skill").exists })
        XCTAssertTrue(element("player.박지훈.skill").label.contains("3.0"))
    }

    // MARK: - 대진표: 옵션 → 만들기 → NTRP 끄기 → 맞교체 → 점수

    func testBracketAndScore() throws {
        launch(sandbox: "bracket", roster: Self.roster, seed: "players")
        XCTAssertTrue(element("tab.bracket").waitForExistence(timeout: 60))
        element("tab.bracket").tap()
        scrolled("bracket.mode.mixed").tap()
        shot("03b-bracket-options")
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

        // 눌러서 고르기
        let seat = scrolled("seat.1.정우진")
        seat.tap()
        XCTAssertTrue(wait { seat.isSelected }, "고른 선수가 표시되지 않아요")
        shot("05-swap-picked")
        seat.tap()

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
        XCTAssertTrue(element("tab.bracket").waitForExistence(timeout: 60))
        element("tab.bracket").tap()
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
        XCTAssertTrue(element("tab.settlement").waitForExistence(timeout: 60))
        element("tab.settlement").tap()
        XCTAssertTrue(waitForLabel(element("settle.unpaid"), containing: "미입금 9명"))
        scrolled("settle.guest.2000").tap()
        scrolled("settle.account").tap()
        type("코트은행", into: element("account.bank"))
        type("123-456-7890", into: element("account.number"))
        type("이서연", into: element("account.holder"))
        element("account.save").tap()
        let notice = element("settle.notice")
        XCTAssertTrue(waitForLabel(notice, containing: "코트은행 123-456-7890 (이서연)"))
        // (96,000 − 2,000) ÷ 9 = 10,444.4 → 10,500 · 게스트 12,444.4 → 12,500
        for expected in ["총 96,000원", "1인 10,500원", "게스트 12,500원 (김하늘)"] {
            XCTAssertTrue(notice.label.contains(expected), "\(expected) 없음: \(notice.label)")
        }
        XCTAssertFalse(notice.label.contains("지각"), "지각 줄이 남아 있어요: \(notice.label)")
        shot("09-settlement-notice", scrollTo: element("settle.copy"))
        scrolled("settle.copy").tap()
        XCTAssertTrue(element("toast").waitForExistence(timeout: 10))
        let pay = scrolled("pay.이서연")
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
        element("tab.settlement").tap()
        XCTAssertTrue(waitForLabel(element("settle.unpaid"), containing: "미입금 8명"), "기록이 남아 있지 않아요")
    }

    // MARK: - 정산 공지: 길게 눌러 고치기 → 비용이 바뀌어도 유지 → 고친 그대로 복사 → 원래대로

    func testNoticeEdit() throws {
        launch(sandbox: "notice", roster: Self.roster, seed: "players")
        XCTAssertTrue(element("tab.settlement").waitForExistence(timeout: 60))
        element("tab.settlement").tap()
        let notice = element("settle.notice")
        XCTAssertTrue(notice.waitForExistence(timeout: 20))
        XCTAssertTrue(notice.label.contains("입금 후 알려 주세요"))
        shot("09b-notice-auto", scrollTo: element("settle.copy"))

        // 길게 눌러 고치기
        notice.press(forDuration: 1.5)
        let editor = element("notice.text")
        let mine = "8시까지 부탁해요"
        type(mine, into: editor)
        shot("09c-notice-editing")
        element("notice.save").tap()
        XCTAssertTrue(waitForLabel(notice, containing: mine), "고친 문구가 보이지 않아요")
        XCTAssertTrue(element("settle.noticeEdited").exists)
        shot("09d-notice-edited")

        // 비용이 바뀌어도 고친 문구는 그대로
        scrollUp(to: element("settle.guest.3000"))
        element("settle.guest.3000").tap()
        XCTAssertTrue(waitForLabel(element("settle.base"), containing: "10,400원"))
        XCTAssertTrue(notice.label.contains(mine), "고친 문구가 사라졌어요")
        XCTAssertFalse(notice.label.contains("게스트 13,400원"))

        // 고친 그대로 복사되는지: 명단 붙여넣기 칸에 붙여 본다
        scrolled("settle.copy").tap()
        XCTAssertTrue(element("toast").waitForExistence(timeout: 10))
        element("tab.meeting").tap()
        element("roster.paste").tap()
        let paste = app.buttons["붙여넣기"].firstMatch
        XCTAssertTrue(paste.waitForExistence(timeout: 15))
        paste.tap()
        XCTAssertTrue(wait { (self.element("roster.text").value as? String ?? "").contains(mine) }, "고친 문구가 복사되지 않았어요")
        element("paste.close").tap()
        XCTAssertTrue(wait { !self.element("roster.text").exists })

        // 원래대로: 바뀐 비용으로 새로 만든 문구
        element("tab.settlement").tap()
        scrollUp(to: element("settle.editNotice"))
        element("settle.editNotice").tap()
        XCTAssertTrue(element("notice.reset").waitForExistence(timeout: 15), "수정 시트가 안 열렸어요")
        element("notice.reset").tap()
        element("notice.save").tap()
        XCTAssertTrue(waitForLabel(notice, containing: "게스트 13,400원 (김하늘)"), "최신 자동 문구로 돌아가지 않았어요")
        XCTAssertFalse(notice.label.contains(mine))
        XCTAssertFalse(element("settle.noticeEdited").exists)
        shot("09e-notice-restored")
    }

    // MARK: - 개인 지출: 선수 · 항목 · 금액 → 공제 → 최근 항목 제안 → 지우기

    func testPersonalExpenses() throws {
        launch(sandbox: "expense", roster: Self.roster, seed: "players")
        XCTAssertTrue(element("tab.settlement").waitForExistence(timeout: 60))
        element("tab.settlement").tap()
        XCTAssertTrue(element("settle.unpaid").waitForExistence(timeout: 20))

        addExpense(player: "박지훈", label: "캔볼", amount: "9000", shotName: "16-expense-sheet")
        XCTAssertTrue(waitForLabel(element("expense.박지훈.캔볼"), containing: "9,000원"), "개인 지출이 추가되지 않았어요")
        // 105,000 ÷ 9 = 11,666.7 → 11,700 · 박지훈 2,666.7 → 2,700
        let notice = element("settle.notice")
        for expected in ["총 105,000원", "캔볼 9,000(박지훈)", "1인 11,700원", "박지훈 2,700원 (캔볼 9,000 공제)"] {
            XCTAssertTrue(waitForLabel(notice, containing: expected), "\(expected) 없음: \(notice.label)")
        }

        // 여러 명
        addExpense(player: "이서연", label: "그립", amount: "5000")
        XCTAssertTrue(waitForLabel(element("expense.이서연.그립"), containing: "5,000원"))
        shot("16b-expense-list")
        checkRecentLabels(["그립", "캔볼"])

        // 110,000 ÷ 9 = 12,222.2 → 12,300
        for expected in ["1인 12,300원", "이서연 7,300원 (그립 5,000 공제)", "박지훈 3,300원 (캔볼 9,000 공제)"] {
            XCTAssertTrue(notice.label.contains(expected), "\(expected) 없음: \(notice.label)")
        }
        shot("16c-expense-notice", scrollTo: element("settle.copy"))
        XCTAssertTrue(scrolled("pay.박지훈").label.contains("캔볼 9,000 공제"))
        shot("16d-expense-payments")

        // 모두 지우면 카드가 사라진다
        for key in ["박지훈.캔볼", "이서연.그립"] {
            scrollUp(to: element("expense.\(key).delete"))
            element("expense.\(key).delete").tap()
            XCTAssertTrue(wait { !self.element("expense.\(key)").exists }, "\(key) 지출이 안 지워졌어요")
        }
        XCTAssertTrue(waitForLabel(notice, containing: "총 96,000원"))
        XCTAssertFalse(notice.label.contains("공제"))
    }

    /// 저장한 항목만 최근순으로 제안하고, 누르면 칸에 채워지는지
    private func checkRecentLabels(_ labels: [String]) {
        scrolled("settle.addExpense").tap()
        let field = element("expense.label")
        XCTAssertTrue(field.waitForExistence(timeout: 15), "개인 지출 시트가 안 열렸어요")
        field.tap()
        let chips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "expense.recent."))
        XCTAssertTrue(element("expense.recent.\(labels[0])").waitForExistence(timeout: 20), "최근 항목이 안 보여요")
        XCTAssertEqual(chips.allElementsBoundByIndex.map(\.identifier), labels.map { "expense.recent.\($0)" })
        shot("16e-expense-recent")
        element("expense.recent.\(labels[0])").tap()
        XCTAssertTrue(wait { field.value as? String == labels[0] }, "누른 항목이 칸에 안 들어갔어요")
        XCTAssertTrue(wait { chips.count == 0 }, "다 채웠는데 제안이 남아 있어요")
        app.buttons["취소"].firstMatch.tap()
        XCTAssertTrue(wait { !self.element("expense.save").exists }, "개인 지출 시트가 안 닫혔어요")
    }

    private func addExpense(player: String, label: String, amount: String, shotName: String? = nil) {
        scrolled("settle.addExpense").tap()
        XCTAssertTrue(element("expense.player").waitForExistence(timeout: 15), "개인 지출 시트가 안 열렸어요")
        element("expense.player").tap()
        let choice = app.buttons[player].firstMatch
        XCTAssertTrue(choice.waitForExistence(timeout: 15), "선수 목록이 안 열렸어요")
        choice.tap()
        XCTAssertTrue(wait { self.element("expense.label").isHittable })
        type(label, into: element("expense.label"))
        type(amount, into: element("expense.amount"))
        if let shotName { shot(shotName) }
        element("expense.save").tap()
        XCTAssertTrue(wait { !self.element("expense.save").exists }, "개인 지출 시트가 안 닫혔어요")
    }

    // MARK: - 직접 타이핑 + 보관함 저장 · 불러오기

    func testTypedNamesAndArchive() throws {
        launch(sandbox: "archive")
        XCTAssertTrue(element("meeting.name").waitForExistence(timeout: 60))
        shot("12-empty")
        element("roster.paste").tap()
        type("서연, 하늘, 유진, 지훈", into: element("roster.text"))
        dismissKeyboard()
        element("roster.parse").tap()  // 확인할 줄이 없으면 시트가 저절로 닫힌다
        XCTAssertTrue(wait { !self.element("roster.text").exists }, "복붙 시트가 안 닫혔어요")
        XCTAssertTrue(waitForLabel(element("roster.count"), containing: "4명"))

        scrolled("roster.save").tap()
        let field = app.alerts.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 15))
        field.typeText("평일모임")
        app.alerts.buttons["저장"].tap()

        element("meeting.archive").tap()
        XCTAssertTrue(element("archive.roster.평일모임").waitForExistence(timeout: 15), "저장한 명단이 없어요")
        shot("13-archive")
        element("archive.new").tap()
        let start = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "새 모임 시작", "archive.new")).firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 15))
        start.tap()
        XCTAssertTrue(wait { !self.element("roster.count").exists && self.element("meeting.name").exists }, "새 모임이 비어 있지 않아요")

        element("roster.load").tap()  // 선수 추가 아래 '저장된 명단'도 같은 보관함을 연다
        XCTAssertTrue(element("archive.roster.평일모임").waitForExistence(timeout: 15))
        element("archive.roster.평일모임").tap()
        XCTAssertTrue(waitForLabel(scrolled("roster.count"), containing: "4명"), "명단을 불러오지 못했어요")
    }

    // MARK: - 사진에서 불러오기: 읽은 이름 고르기 · 고치기 → 담기 → 이미 있는 명단에 더하기 → 못 읽었을 때

    func testScreenshotRoster() throws {
        let screenshot = "일정\n공지\n대화상대 5\n초대하기\n나 민수\n이서연\n박지훈 테니스 코치\n김코치\n이서언"
        launch(sandbox: "ocr", screenshot: screenshot)
        XCTAssertTrue(element("roster.paste").waitForExistence(timeout: 60))
        element("roster.paste").tap()
        let summary = element("ocr.summary"), apply = element("ocr.apply"), all = element("ocr.selectAll")
        XCTAssertTrue(waitForLabel(summary, containing: "5명 읽음 · 5명 선택됨"), "읽은 이름이 안 보여요")
        XCTAssertEqual(element("ocr.name.0").value as? String, "민수")
        shot("17-ocr-names")

        // 전체 해제 → 담을 수 없음 → 전체 선택
        all.tap()
        XCTAssertTrue(waitForLabel(summary, containing: "0명 선택됨"))
        XCTAssertFalse(apply.isEnabled)
        all.tap()
        XCTAssertTrue(waitForLabel(apply, containing: "선택한 5명 담기"))

        // 한 명 빼고, 한 명 지우고, 한 명 고치기
        element("ocr.check.1").tap()
        XCTAssertTrue(waitForLabel(apply, containing: "선택한 4명 담기"))
        element("ocr.delete.3").tap()
        XCTAssertTrue(waitForLabel(summary, containing: "4명 읽음 · 3명 선택됨"))
        type("B", into: element("ocr.name.4"))
        dismissKeyboard()
        shot("17b-ocr-edited")
        apply.tap()
        XCTAssertTrue(wait { !apply.exists }, "시트가 안 닫혔어요")
        XCTAssertTrue(waitForLabel(element("roster.count"), containing: "3명"))
        XCTAssertTrue(element("player.민수").exists)
        XCTAssertFalse(element("player.이서연").exists)

        // 이미 선수가 있으면 더할지 묻는다. 겹치는 이름은 한 명으로 남는다: 3명 + 이서연 · 김코치 · 이서언
        scrolled("roster.paste").tap()
        XCTAssertTrue(apply.waitForExistence(timeout: 20))
        apply.tap()
        let merge = app.buttons["지금 명단에 더하기"].firstMatch
        XCTAssertTrue(merge.waitForExistence(timeout: 15), "더할지 묻지 않아요")
        merge.tap()
        XCTAssertTrue(wait { !apply.exists })
        scrollUp(to: element("roster.count"))
        XCTAssertTrue(waitForLabel(element("roster.count"), containing: "6명"))

        // 이름이 없는 사진
        app.terminate()
        launch(sandbox: "ocr", screenshot: "일정\n공지\n6:47")
        XCTAssertTrue(element("roster.paste").waitForExistence(timeout: 60))
        element("roster.paste").tap()
        XCTAssertTrue(waitForLabel(element("ocr.empty"), containing: "이름을 찾지 못했어요"))
        XCTAssertTrue(element("roster.pickPhotos").exists)
        XCTAssertTrue(element("roster.text").exists)
        shot("17c-ocr-empty")
    }

    // MARK: - 다크 모드 화면

    func testDarkMode() throws {
        app.launchEnvironment["UITEST_DARK"] = "1"
        launch(sandbox: "dark", roster: Self.roster)
        XCTAssertTrue(element("meeting.name").waitForExistence(timeout: 60))
        importRoster()
        shot("14-dark-meeting")
        XCTAssertLessThan(screenBrightness(), 0.35, "다크 모드인데 화면이 밝아요")
        element("tab.bracket").tap()
        scrolled("bracket.generate").tap()
        XCTAssertTrue(scrolled("score.1.1").waitForExistence(timeout: 60))
        shot("15-dark-bracket")
        XCTAssertLessThan(screenBrightness(), 0.35, "다크 모드인데 화면이 밝아요")
    }

    // MARK: - 도구

    /// '명단 복붙' 시트를 열어 UITEST_ROSTER 명단을 넣고 닫는다
    private func importRoster(shots: Bool = false) {
        scrollUp(to: element("roster.paste"))
        element("roster.paste").tap()
        XCTAssertTrue(element("roster.parse").waitForExistence(timeout: 15), "명단 복붙 시트가 안 열렸어요")
        if shots {
            XCTAssertTrue(app.staticTexts["이렇게 담을게요"].exists, "미리보기가 안 보여요")
            shot("01b-paste-sheet")
        }
        element("roster.parse").tap()
        XCTAssertTrue(waitForLabel(element("paste.result"), containing: "9명"))
        if shots { shot("01c-paste-result") }
        element("paste.close").tap()
        XCTAssertTrue(wait { !self.element("roster.parse").exists }, "명단 복붙 시트가 안 닫혔어요")
        XCTAssertTrue(waitForLabel(element("roster.count"), containing: "9명"))
    }

    /// 선수 시트의 성별 칩
    private func gender(_ label: String) -> XCUIElement { element("edit.gender.\(label)") }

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
