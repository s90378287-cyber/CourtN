// swift-tools-version: 5.9
// 앱을 만드는 파일이 아니다. 앱은 project.yml(XcodeGen)로 만든다.
// 이 패키지는 화면 없는 계산 코드(CourtN/Core)를 Mac 없이 Linux · Windows 에서 `swift test` 로 검사하려고 둔다.
import PackageDescription

let package = Package(
    name: "CourtNCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    targets: [
        .target(name: "CourtNCore", path: "CourtN/Core"),
        .testTarget(name: "CourtNTests", dependencies: ["CourtNCore"], path: "CourtNTests"),
    ]
)
