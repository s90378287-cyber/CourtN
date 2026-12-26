import SwiftUI

struct RootTabView: View {
    @Environment(CourtStore.self) private var store
    @State private var tab = AppTab.meeting

    var body: some View {
        // 시스템 탭 바는 숨기고(cnTabScreen) 떠 있는 탭 바를 쓴다. TabView 는 탭마다 화면 상태를 지켜 준다.
        TabView(selection: $tab) {
            MeetingView(openBracket: { tab = .bracket }).tag(AppTab.meeting)
            BracketView(openMeeting: { tab = .meeting }).tag(AppTab.bracket)
            SettlementView(openMeeting: { tab = .meeting }).tag(AppTab.settlement)
        }
        .environment(\.tabSelection, $tab)
        .font(CNFont.semi(15))
        .overlay(alignment: .bottom) { ToastView() }
        // 보관함 · 선수 추가 · 복붙 시트가 떠 있을 때는 시트가 대신 띄운다 (한 화면에서만 알림을 띄울 수 있다)
        .storeAlert(isActive: !store.isSheetOpen)
    }
}
