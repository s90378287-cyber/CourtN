import Foundation

/// UI 테스트 · 화면 캡처용 실행 옵션 (DEBUG 빌드에서만 동작, 릴리스에서는 항상 기본값).
enum LaunchOptions {
    /// `UITEST_SANDBOX=이름`: 실제 기록 대신 따로 떼어 둔 파일을 쓴다. `UITEST_RESET=1` 이면 켤 때 비운다.
    /// 비우면서 `UITEST_SEED=players|bracket` 을 주면 `UITEST_ROSTER` 명단(과 대진표)까지 채운 모임으로 시작한다.
    static var dataFile: AppDataFile {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if let name = environment["UITEST_SANDBOX"], !name.isEmpty {
            let folder = FileManager.default.temporaryDirectory
            let file = AppDataFile(url: folder.appendingPathComponent("uitest-\(name).json"))
            if environment["UITEST_RESET"] == "1" {
                try? FileManager.default.removeItem(at: file.url)
                if let seed = environment["UITEST_SEED"] { try? file.save(seededData(withBracket: seed == "bracket")) }
            }
            return file
        }
        #endif
        return .standard
    }

    /// 저장 파일과 같은 규칙으로, UI 테스트는 따로 떼어 둔 설정을 쓴다
    static var defaults: UserDefaults {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if let name = environment["UITEST_SANDBOX"], !name.isEmpty, let defaults = UserDefaults(suiteName: "uitest-\(name)") {
            if environment["UITEST_RESET"] == "1" { defaults.removePersistentDomain(forName: "uitest-\(name)") }
            return defaults
        }
        #endif
        return .standard
    }

    #if DEBUG
    /// 화면을 하나씩 짧게 검사하려고 앞 단계를 끝낸 상태로 만든다
    private static func seededData(withBracket: Bool) throws -> AppData {
        var meeting = Meeting()
        meeting.name = "우리모임"
        meeting.courtName = "중앙코트"
        meeting.courtFee = 80_000
        meeting.ballFee = 16_000
        meeting.players = RosterParser.parse(rosterText).players
        if withBracket {
            meeting.schedule = try BracketGenerator.generate(
                players: meeting.players, courts: meeting.courtCount, rounds: meeting.roundCount, mode: .balanced, seed: 1
            )
        }
        var data = AppData()
        data.current = meeting
        return data
    }
    #endif

    /// 명단 붙여넣기 칸에 미리 넣을 글 (느린 시뮬레이터에서 긴 한글을 타이핑하지 않으려고)
    static var rosterText: String {
        #if DEBUG
        return ProcessInfo.processInfo.environment["UITEST_ROSTER"] ?? ""
        #else
        return ""
        #endif
    }

    /// 사진에서 읽은 것처럼 넣을 줄 (`UITEST_OCR`, 위에서 아래로). 시스템 사진 선택 화면은 UI 테스트로 다루기 어려워 글자 인식 다음부터 검사한다.
    static var screenshotLines: [OCRLine]? {
        #if DEBUG
        guard let text = ProcessInfo.processInfo.environment["UITEST_OCR"], !text.isEmpty else { return nil }
        let lines = text.components(separatedBy: "\n")
        return lines.enumerated().map { i, line in
            OCRLine(text: line, boundingBox: CGRect(x: 0.2, y: 0.9 - 0.8 * Double(i + 1) / Double(lines.count), width: 0.4, height: 0.02))
        }
        #else
        return nil
        #endif
    }

    /// 시뮬레이터 설정과 상관없이 다크 모드로 켠다
    static var forcesDark: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["UITEST_DARK"] == "1"
        #else
        return false
        #endif
    }

    /// 안내 메시지가 떠 있는 시간. 느린 CI 에서 테스트가 놓치지 않게 UI 테스트 때만 길게 한다.
    static var toastSeconds: Double {
        #if DEBUG
        return ProcessInfo.processInfo.environment["UITEST_SANDBOX"] == nil ? 2 : 8
        #else
        return 2
        #endif
    }

    /// `-skipSplash` 실행 인자: 스플래시 없이 바로 메인 화면으로 켠다
    static var skipsSplash: Bool {
        #if DEBUG
        return SplashTiming.isSkipped(arguments: ProcessInfo.processInfo.arguments)
        #else
        return false
        #endif
    }

    /// 스플래시를 보여 주는 시간. 느린 CI 에서 화면을 캡처할 수 있게 `UITEST_SPLASH_SECONDS` 로 늘린다.
    static var splashSeconds: Double {
        #if DEBUG
        return ProcessInfo.processInfo.environment["UITEST_SPLASH_SECONDS"].flatMap(Double.init) ?? SplashTiming.visible
        #else
        return SplashTiming.visible
        #endif
    }

    /// 만든 공유 이미지를 PNG 로도 남길 폴더
    static var exportFolder: URL? {
        #if DEBUG
        return ProcessInfo.processInfo.environment["UITEST_EXPORT_DIR"].map { URL(fileURLWithPath: $0) }
        #else
        return nil
        #endif
    }
}
