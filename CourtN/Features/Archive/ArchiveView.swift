import SwiftUI
import UniformTypeIdentifiers

/// 모임 보관함: 저장한 명단 · 지난 모임 · 백업
struct ArchiveView: View {
    @Environment(CourtStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var loading: SavedRoster?
    @State private var asksNewMeeting = false
    @State private var asksReset = false
    @State private var showsImporter = false
    @State private var importing: URL?
    @State private var backup: URL?

    var body: some View {
        NavigationStack {
            List {
                rosterSection.listRowBackground(CNColor.card)
                meetingSection.listRowBackground(CNColor.card)
                backupSection.listRowBackground(CNColor.card)
            }
            .scrollContentBackground(.hidden)
            .navigationTitle("모임 보관함")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("닫기") { dismiss() }.accessibilityIdentifier("archive.close") } }
        }
        .presentationBackground(CNColor.paper.opacity(0.88))
        .overlay(alignment: .bottom) { ToastView() }
        .storeAlert()
        .onAppear { store.isSheetOpen = true }
        .onDisappear { store.isSheetOpen = false }
    }

    private var rosterSection: some View {
        Section {
            if store.data.rosters.isEmpty {
                Text("저장한 명단이 없어요.").foregroundStyle(CNColor.subtext)
            }
            ForEach(store.data.rosters) { roster in
                Button {
                    if store.meeting.players.isEmpty { load(roster, .replace) } else { loading = roster }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(roster.name).font(CNFont.semi(15, .body)).foregroundStyle(CNColor.text)
                        Text("\(roster.players.count)명 · " + roster.players.prefix(5).map(\.name).joined(separator: ", ") + (roster.players.count > 5 ? " …" : ""))
                            .font(CNFont.semi(13, .footnote))
                            .foregroundStyle(CNColor.subtext)
                            .lineLimit(1)
                    }
                }
                .accessibilityIdentifier("archive.roster.\(roster.name)")
                .swipeActions {
                    Button("삭제", role: .destructive) { store.deleteRoster(roster.id) }.tint(CNColor.clay)
                    Button("복사") { store.duplicateRoster(roster) }.tint(CNColor.court)
                }
                .contextMenu {
                    Button("복사본 만들기", systemImage: "doc.on.doc") { store.duplicateRoster(roster) }
                    Button("삭제", systemImage: "trash", role: .destructive) { store.deleteRoster(roster.id) }
                }
            }
        } header: {
            Text("모임 명단")
        } footer: {
            Text("누르면 오늘 모임으로 불러와요. 길게 누르면 복사하거나 지울 수 있어요. 새로 저장하려면 오늘 모임에서 '명단 저장'을 누르세요.")
        }
        .confirmationDialog("'\(loading?.name ?? "")' 명단 불러오기", isPresented: Binding(
            get: { loading != nil }, set: { if !$0 { loading = nil } }
        ), titleVisibility: .visible, presenting: loading) { roster in
            Button("지금 명단에 더하기") { load(roster, .merge) }
            Button("새 명단으로 바꾸기", role: .destructive) { load(roster, .replace) }
            Button("취소", role: .cancel) {}
        } message: { _ in
            Text("바꾸면 지금 대진표와 입금 체크도 지워져요.")
        }
    }

    private func load(_ roster: SavedRoster, _ change: CourtStore.RosterChange) {
        store.loadRoster(roster, change)
        dismiss()
    }

    private var meetingSection: some View {
        Section {
            Button { asksNewMeeting = true } label: { Label("새 모임 시작", systemImage: "plus") }
                .buttonStyle(CNPrimaryButtonStyle(height: 44))
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .disabled(!store.meeting.hasContent)
                .accessibilityIdentifier("archive.new")
                .confirmationDialog("새 모임을 시작할까요?", isPresented: $asksNewMeeting, titleVisibility: .visible) {
                    Button("새 모임 시작") {
                        store.startNewMeeting()
                        dismiss()
                    }
                    Button("취소", role: .cancel) {}
                } message: {
                    Text("지금 모임은 지난 모임에 그대로 남아요.")
                }
            ForEach(store.data.history) { past in
                Button {
                    store.openPastMeeting(past.id)
                    dismiss()
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(past.displayName).font(CNFont.semi(15, .body)).foregroundStyle(CNColor.text)
                            Text("\(Formats.day(past.date)) · \(past.players.count)명").font(CNFont.semi(13, .footnote)).foregroundStyle(CNColor.subtext)
                        }
                        Spacer()
                        let unpaid = past.unpaidShares.count
                        if unpaid > 0 { Text("미입금 \(unpaid)명").font(CNFont.semi(13, .footnote)).foregroundStyle(CNColor.clay) }
                    }
                }
                .swipeActions { Button("삭제", role: .destructive) { store.deletePastMeeting(past.id) }.tint(CNColor.clay) }
            }
        } header: {
            Text("지난 모임")
        }
    }

    private var backupSection: some View {
        Section {
            if let backup {
                ShareLink(item: backup) { Label("백업 파일 보내기", systemImage: "square.and.arrow.up") }
            } else {
                Button {
                    do { backup = try store.backupFile() } catch { store.alertMessage = "백업 파일을 만들지 못했어요." }
                } label: { Label("백업 파일 만들기", systemImage: "externaldrive") }
            }
            Button { showsImporter = true } label: { Label("백업 불러오기", systemImage: "square.and.arrow.down") }
                .fileImporter(isPresented: $showsImporter, allowedContentTypes: [.json]) { result in
                    if case .success(let url) = result { importing = url }
                }
                .confirmationDialog("백업으로 바꿀까요?", isPresented: Binding(
                    get: { importing != nil }, set: { if !$0 { importing = nil } }
                ), titleVisibility: .visible, presenting: importing) { url in
                    Button("백업으로 바꾸기", role: .destructive) { store.restore(from: url) }
                    Button("취소", role: .cancel) {}
                } message: { _ in
                    Text("지금 기기에 있는 모임 · 명단 · 계좌가 백업 내용으로 바뀌어요.")
                }
            Button { asksReset = true } label: { Label("모두 지우기", systemImage: "trash") }
                .foregroundStyle(CNColor.clay)
                .confirmationDialog("모두 지울까요?", isPresented: $asksReset, titleVisibility: .visible) {
                    Button("모두 지우기", role: .destructive) { store.resetAll() }
                    Button("취소", role: .cancel) {}
                } message: {
                    Text("모임, 명단, 계좌가 모두 지워지고 되돌릴 수 없어요.")
                }
        } header: {
            Text("백업")
        } footer: {
            Text("모든 기록은 이 기기 안에만 있어요. 백업 파일에는 총무 계좌번호도 들어가니 다른 사람에게 보내지 마세요.")
        }
    }
}
