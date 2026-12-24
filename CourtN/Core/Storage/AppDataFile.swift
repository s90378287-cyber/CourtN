import Foundation

/// 저장 파일(JSON 하나) 읽기 · 쓰기. 서버로 보내는 것은 없다.
struct AppDataFile {
    let url: URL

    enum LoadResult: Equatable {
        case loaded(AppData)
        case empty
        /// 파일을 읽지 못했다. 원본은 `keptAt` 에 그대로 옮겨 두었다.
        case damaged(keptAt: URL)
    }

    enum BackupError: Error { case unsupportedVersion(Int) }

    static var standard: AppDataFile {
        let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return AppDataFile(url: folder.appendingPathComponent("courtn.json"))
    }

    /// 깨진 파일을 빈 내용으로 덮어쓰지 않는다. 옮겨 두지 못하면 오류를 던져 저장을 막는다.
    func load() throws -> LoadResult {
        guard FileManager.default.fileExists(atPath: url.path) else { return .empty }
        let raw = try Data(contentsOf: url)
        do {
            return .loaded(try Self.decode(raw))
        } catch {
            let stamp = Int(Date().timeIntervalSince1970)
            let kept = url.deletingLastPathComponent().appendingPathComponent("courtn-damaged-\(stamp)-\(UUID().uuidString.prefix(4)).json")
            try FileManager.default.moveItem(at: url, to: kept)
            return .damaged(keptAt: kept)
        }
    }

    func save(_ data: AppData) throws {
        try Self.encode(data).write(to: url, options: .atomic)
    }

    static func encode(_ data: AppData) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(data)
    }

    static func decode(_ raw: Data) throws -> AppData {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let data = try decoder.decode(AppData.self, from: raw)
        guard data.formatVersion <= AppData.currentVersion else { throw BackupError.unsupportedVersion(data.formatVersion) }
        return data
    }
}
