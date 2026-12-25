import SwiftUI
import UIKit

/// 앱을 켤 때 잠깐 보이는 브랜드 화면. 배경은 런치 화면(LaunchBackground)과 같은 색이라 이어져 보인다.
struct SplashView: View {
    /// 다 보여 줬을 때 부른다. 사라지는 페이드는 이 뷰의 transition 이 맡는다.
    let onFinish: () -> Void

    @State private var showsContent = UIAccessibility.isReduceMotionEnabled

    var body: some View {
        GeometryReader { proxy in
            Image("CourtNWordmark")
                .resizable()
                .scaledToFit()
                .frame(width: proxy.size.width * 0.5)
                .accessibilityLabel(AppBrand.displayName)
                .accessibilityIdentifier("splash.wordmark")
                // 워드마크가 화면 한가운데 오도록 문구는 자리를 차지하지 않게 아래에 매단다
                .overlay(alignment: .bottom) {
                    phrases.alignmentGuide(.bottom) { $0[.top] - 46 }
                }
                .opacity(showsContent ? 1 : 0)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(CNColor.courtDeep)
        .ignoresSafeArea()
        .task {
            withAnimation(.easeOut(duration: SplashTiming.fade)) { showsContent = true }
            try? await Task.sleep(for: .seconds(LaunchOptions.splashSeconds))
            guard !Task.isCancelled else { return }
            onFinish()
        }
    }

    private var phrases: some View {
        VStack(spacing: 10) {
            Text("치는 즐거움만 남기다")
                .font(.custom("Pretendard-SemiBold", fixedSize: 16))
                .foregroundStyle(CNColor.cream)
            Text(verbatim: "READY. SET. CourtN.")
                .font(.custom("Poppins-Medium", fixedSize: 11))
                .foregroundStyle(CNColor.softMint)
        }
        .multilineTextAlignment(.center)
        .fixedSize()
    }
}
