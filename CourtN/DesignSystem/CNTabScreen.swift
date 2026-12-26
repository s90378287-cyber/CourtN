import SwiftUI
import UIKit

enum AppTab: String, Hashable, CaseIterable {
    case meeting, bracket, settlement

    var title: String {
        switch self {
        case .meeting: "오늘 모임"
        case .bracket: "대진표"
        case .settlement: "정산"
        }
    }
}

private struct TabSelectionKey: EnvironmentKey {
    static var defaultValue: Binding<AppTab> { .constant(.meeting) }
}

extension EnvironmentValues {
    /// 떠 있는 탭 바가 바꾸는 지금 탭
    var tabSelection: Binding<AppTab> {
        get { self[TabSelectionKey.self] }
        set { self[TabSelectionKey.self] = newValue }
    }
}

extension View {
    /// 탭 화면 틀: 위에 큰 제목과 버튼, 아래에 떠 있는 탭 바. 둘 다 스크롤해도 그대로 있다.
    func cnTabScreen(_ title: String, @ViewBuilder trailing: () -> some View) -> some View {
        modifier(TabScreen(title: title, trailing: trailing()))
    }

    func cnTabScreen(_ title: String) -> some View { cnTabScreen(title) { EmptyView() } }
}

private struct TabScreen<Trailing: View>: ViewModifier {
    let title: String
    let trailing: Trailing
    @Environment(CourtStore.self) private var store
    @State private var isKeyboardUp = false

    func body(content: Content) -> some View {
        content
            .cnScreen()
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                // 키보드 위에 탭 바까지 올라오면 입력 칸이 가려진다
                if !isKeyboardUp { CNTabBar() }
            }
            .toolbar(.hidden, for: .navigationBar)
            .toolbar(.hidden, for: .tabBar)
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
                // 시트 안의 키보드에는 뒤에 가려진 화면이 따라 움직이지 않는다
                if !store.isSheetOpen { isKeyboardUp = true }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in isKeyboardUp = false }
    }

    private var header: some View {
        HStack(spacing: CNSpace.s) {
            Text(title)
                .font(CNFont.extra(27, .title))
                .foregroundStyle(CNColor.text)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            trailing
        }
        .frame(minHeight: 44)
        .padding(.horizontal, CNSpace.l)
        .padding(.bottom, CNSpace.xs)
        .background(CNColor.paper, ignoresSafeAreaEdges: .top)
    }
}

/// 떠 있는 알약형 탭 바
private struct CNTabBar: View {
    @Environment(\.tabSelection) private var selection

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                let isOn = selection.wrappedValue == tab
                Button { selection.wrappedValue = tab } label: {
                    Text(tab.title)
                        .font(CNFont.extra(13, .footnote))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(isOn ? CNColor.onCourt : CNColor.subtext)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(isOn ? CNColor.court : .clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .cnSelected(isOn)
                .accessibilityIdentifier("tab.\(tab.rawValue)")
            }
        }
        .padding(5)
        .frame(height: 54)
        .background(CNColor.bar, in: Capsule())
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(CNColor.border, lineWidth: 1))
        .padding(.horizontal, 28)
        .padding(.top, CNSpace.s)
        .padding(.bottom, CNSpace.xs)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }
}

/// 머리글 오른쪽의 흰 알약 버튼
struct CNHeaderButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(CNFont.semi(13, .footnote))
            .foregroundStyle(CNColor.court)
            .padding(.horizontal, CNSpace.m)
            .frame(minWidth: 44, minHeight: 36)
            .background(CNColor.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(CNColor.border, lineWidth: 1))
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
