import Photos
import SwiftUI
import UIKit

/// 대진표 이미지 미리보기 → 카톡 공유 · 사진 앱 저장
struct ShareBracketSheet: View {
    @Environment(CourtStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var format = ShareFormat.story
    @State private var images: [UIImage] = []
    @State private var showsActivity = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: CNSpace.l) {
                CNChoiceRow(options: ShareFormat.allCases.map { ($0, $0.label) }, selection: $format, identifier: "share.format")
                TabView {
                    ForEach(images.indices, id: \.self) { i in
                        Image(uiImage: images[i])
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: CNRadius.field))
                            .overlay(RoundedRectangle(cornerRadius: CNRadius.field).strokeBorder(CNColor.border))
                            .accessibilityLabel("대진표 이미지 \(i + 1)")
                            .accessibilityIdentifier("share.image.\(i)")
                            .padding(.bottom, images.count > 1 ? 44 : 0)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: images.count > 1 ? .always : .never))
                .indexViewStyle(.page(backgroundDisplayMode: .always))
                if let message {
                    Text(message).font(.footnote.weight(.semibold)).foregroundStyle(CNColor.accent).accessibilityIdentifier("share.message")
                }
                HStack(spacing: CNSpace.s) {
                    Button { Task { await save() } } label: { Label("사진에 저장", systemImage: "square.and.arrow.down") }
                        .buttonStyle(CNSecondaryButtonStyle())
                        .accessibilityIdentifier("share.save")
                    Button { showsActivity = true } label: { Label("카톡 공유", systemImage: "square.and.arrow.up") }
                        .buttonStyle(CNPrimaryButtonStyle())
                        .accessibilityIdentifier("share.send")
                }
                .disabled(images.isEmpty)
            }
            .padding(CNSpace.l)
            .background(CNColor.background.ignoresSafeArea())
            .navigationTitle("대진표 이미지")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("닫기") { dismiss() } } }
            .onChange(of: format, initial: true) { render() }
            .sheet(isPresented: $showsActivity) { ActivityView(items: images).presentationDetents([.medium, .large]) }
        }
    }

    private func render() {
        message = nil
        guard let schedule = store.meeting.schedule else { return }
        images = BracketShareImage.render(
            meeting: store.meeting, schedule: schedule, format: format, showsWatermark: store.limits.showsWatermark
        )
        if let folder = LaunchOptions.exportFolder {
            for (i, image) in images.enumerated() {
                try? image.pngData()?.write(to: folder.appendingPathComponent("share-\(format.rawValue)-\(i + 1).png"))
            }
        }
    }

    private func save() async {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            message = "설정 → \(AppBrand.displayName) → 사진에서 추가를 허용해 주세요."
            return
        }
        let images = images
        do {
            try await PhotoSaver.save(images)
            message = "사진 앱에 저장했어요"
        } catch {
            message = "저장하지 못했어요. 다시 시도해 주세요."
        }
    }
}

/// 사진 앱의 변경 블록은 백그라운드 큐에서 불리므로 화면(MainActor) 밖에 둔다
enum PhotoSaver {
    static func save(_ images: [UIImage]) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            for image in images { PHAssetChangeRequest.creationRequestForAsset(from: image) }
        }
    }
}

struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
