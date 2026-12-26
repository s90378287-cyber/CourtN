#if canImport(UIKit)
import UIKit
import XCTest
@testable import CourtN

/// 그린 화면을 실제 글자 인식(Vision)에 넣어 이름이 나오는지. 시뮬레이터에서만 돈다.
final class RosterOCRTests: XCTestCase {
    func testNamesFromRenderedScreenshot() throws {
        let size = CGSize(width: 1206, height: 2622)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let png = UIGraphicsImageRenderer(size: size, format: format).pngData { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            func draw(_ text: String, x: CGFloat, y: CGFloat, size: CGFloat = 48) {
                (text as NSString).draw(at: CGPoint(x: x, y: y), withAttributes: [.font: UIFont.systemFont(ofSize: size), .foregroundColor: UIColor.black])
            }
            draw("6:47", x: 150, y: 60)
            draw("공지", x: 90, y: 500)
            draw("투표", x: 90, y: 640)
            draw("대화상대 4", x: 90, y: 900, size: 40)
            for (i, name) in ["민수", "이서연", "박지훈 테니스 코치", "김코치"].enumerated() { draw(name, x: 260, y: 1050 + CGFloat(i) * 180) }
        }
        let lines = try RosterOCRService.recognizeLines(in: png)
        XCTAssertEqual(
            ScreenshotNameExtractor.extractNames(from: [lines]), ["민수", "이서연", "박지훈 테니스 코치", "김코치"],
            "읽은 줄: \(lines.map(\.text))"
        )
    }

    func testNotAnImageThrows() {
        XCTAssertThrowsError(try RosterOCRService.recognizeLines(in: Data("사진 아님".utf8)))
    }
}
#endif
