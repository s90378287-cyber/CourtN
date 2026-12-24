import Foundation

/// UI 테스트 · 화면 캡처용 실행 옵션 (DEBUG 빌드에서만 동작, 릴리스에서는 항상 기본값).
enum LaunchOptions {
    /// `UITEST_SANDBOX=이름`: 실제 기록 대신 따로 떼어 둔 파일을 쓴다. `UITEST_RESET=1` 이면 켤 때 비운다.
    static var dataFile: AppDataFile {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if let name = environment["UITEST_SANDBOX"], !name.isEmpty {
            let folder = FileManager.default.temporaryDirectory
            let file = AppDataFile(url: folder.appendingPathComponent("uitest-\(name).json"))
            if environment["UITEST_RESET"] == "1" { try? FileManager.default.removeItem(at: file.url) }
            return file
        }
        #endif
        return .standard
    }

    /// 명단 붙여넣기 칸에 미리 넣을 글 (느린 시뮬레이터에서 긴 한글을 타이핑하지 않으려고)
    static var rosterText: String {
        #if DEBUG
        return ProcessInfo.processInfo.environment["UITEST_ROSTER"] ?? ""
        #else
        return ""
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
