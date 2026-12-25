import SwiftUI

enum AppTab: Hashable {
    case meeting, bracket, settlement
}

struct RootTabView: View {
    @Environment(CourtStore.self) private var store
    @State private var tab = AppTab.meeting

    var body: some View {
        TabView(selection: $tab) {
            MeetingView(openBracket: { tab = .bracket })
                .tabItem { Label("오늘 모임", systemImage: "person.3.fill") }
                .tag(AppTab.meeting)
            BracketView(openMeeting: { tab = .meeting })
                .tabItem { Label("대진표", systemImage: "square.grid.2x2.fill") }
                .tag(AppTab.bracket)
            SettlementView(openMeeting: { tab = .meeting })
                .tabItem { Label("정산", systemImage: "wonsign.circle.fill") }
                .tag(AppTab.settlement)
        }
        .overlay(alignment: .bottom) { ToastView() }
        // 보관함 · 선수 추가 · 복붙 시트가 떠 있을 때는 시트가 대신 띄운다 (한 화면에서만 알림을 띄울 수 있다)
        .storeAlert(isActive: !store.isSheetOpen)
    }
}
