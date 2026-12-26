import ImageIO
import PhotosUI
import SwiftUI
import Vision

/// 고른 사진의 글자를 기기 안에서만 읽어 이름을 뽑는다. 사진은 저장하거나 밖으로 보내지 않는다.
enum RosterOCRService {
    struct Reading: Sendable {
        var names: [String] = []
        /// 열지 못했거나 글자를 읽지 못하고 실패한 사진 수
        var failedCount = 0
    }

    enum ReadError: Error { case notAnImage }

    /// 화면을 막지 않게 백그라운드에서 한 장씩 읽는다 (여러 장을 한꺼번에 펼치면 메모리를 많이 쓴다)
    nonisolated static func readNames(from items: [PhotosPickerItem]) async -> Reading {
        var pages: [[OCRLine]] = []
        var reading = Reading()
        for item in items {
            if Task.isCancelled { break }  // 시트를 닫으면 남은 사진은 읽지 않는다
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else { throw ReadError.notAnImage }
                pages.append(try autoreleasepool { try recognizeLines(in: data) })
            } catch {
                reading.failedCount += 1
            }
        }
        reading.names = ScreenshotNameExtractor.extractNames(from: pages)
        return reading
    }

    static func recognizeLines(in data: Data) throws -> [OCRLine] {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw ReadError.notAnImage }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let orientation = (properties?[kCGImagePropertyOrientation] as? UInt32).flatMap { CGImagePropertyOrientation(rawValue: $0) } ?? .up

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["ko-KR", "en-US"]
        request.usesLanguageCorrection = false  // 이름 · 닉네임을 흔한 낱말로 바꾸지 않게
        try VNImageRequestHandler(cgImage: image, orientation: orientation).perform([request])
        return (request.results ?? []).compactMap { observation in
            observation.topCandidates(1).first.map { OCRLine(text: $0.string, boundingBox: observation.boundingBox) }
        }
    }
}
