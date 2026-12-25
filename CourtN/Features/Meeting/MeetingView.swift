import SwiftUI

/// 탭 1: 오늘 모임 — 선수 추가 · 목록 + 모임 정보
struct MeetingView: View {
    @Environment(CourtStore.self) private var store
    let openBracket: () -> Void

    @State private var sheet: MeetingSheet?
    @State private var asksRosterName = false
    @State private var rosterName = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: CNSpace.l) {
                    rosterCard
                    MeetingInfoCard()
                    if !store.meeting.players.isEmpty {
                        Button("대진표 만들러 가기", action: openBracket)
                            .buttonStyle(CNPrimaryButtonStyle())
                    }
                }
                .padding(CNSpace.l)
            }
            .cnScreen()
            .navigationTitle("오늘 모임")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { sheet = .archive } label: { Label("모임 보관함", systemImage: "archivebox") }
                        .accessibilityIdentifier("meeting.archive")
                }
            }
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .archive: ArchiveView()
                case .paste: RosterPasteSheet()
                case .add: PlayerFormSheet()
                case .edit(let player): PlayerFormSheet(player: player)
                }
            }
            .alert("모임 명단 저장", isPresented: $asksRosterName) {
                TextField("모임 이름 (예: 루키즈)", text: $rosterName)
                Button("저장") { store.saveRoster(named: rosterName) }
                Button("취소", role: .cancel) {}
            } message: {
                Text("같은 이름이 있으면 새 명단으로 바꿔요.")
            }
        }
    }

    private var rosterCard: some View {
        let players = store.meeting.players
        return CNCard {
            if players.isEmpty {
                VStack(spacing: CNSpace.s) {
                    Image(systemName: "person.badge.plus").font(.system(size: 34)).foregroundStyle(CNColor.accent)
                    Text("오늘 나온 선수를 추가해 주세요").font(.title3.bold()).foregroundStyle(CNColor.text)
                    Text("이름만 적고 나머지는 눌러서 골라요.").font(.subheadline).foregroundStyle(CNColor.subtext)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, CNSpace.s)
            } else {
                HStack {
                    Text("선수 \(players.count)명")
                        .font(.headline)
                        .foregroundStyle(CNColor.text)
                        .accessibilityIdentifier("roster.count")
                    Text(summary(players)).font(.footnote).foregroundStyle(CNColor.subtext)
                    Spacer()
                    Button {
                        rosterName = store.meeting.name
                        asksRosterName = true
                    } label: { Label("명단 저장", systemImage: "square.and.arrow.down").font(.footnote.weight(.semibold)) }
                        .accessibilityIdentifier("roster.save")
                }
            }
            addButtons
            ForEach(players) { player in
                Divider()
                PlayerRow(player: player, edit: { sheet = .edit(player) })
            }
        }
    }

    /// 직접 추가가 기본, 카톡 복붙과 저장된 명단은 작은 보조 버튼
    private var addButtons: some View {
        VStack(spacing: CNSpace.xs) {
            Button { sheet = .add } label: { Label("선수 추가", systemImage: "plus") }
                .buttonStyle(CNPrimaryButtonStyle())
                .accessibilityIdentifier("roster.add")
            HStack(spacing: CNSpace.s) {
                helperButton("카톡 복붙", icon: "doc.on.clipboard", identifier: "roster.paste") { sheet = .paste }
                Divider().frame(height: 14)
                helperButton("저장된 명단", icon: "archivebox", identifier: "roster.load") { sheet = .archive }
            }
        }
    }

    private func helperButton(_ title: String, icon: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(CNColor.accent)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private func summary(_ players: [Player]) -> String {
        let men = players.filter { $0.gender == .male }.count
        let women = players.filter { $0.gender == .female }.count
        let unknown = players.count - men - women
        return "남 \(men) · 여 \(women)" + (unknown > 0 ? " · 미정 \(unknown)" : "")
    }
}

private enum MeetingSheet: Identifiable {
    case archive, paste, add, edit(Player)

    var id: String {
        switch self {
        case .archive: "archive"
        case .paste: "paste"
        case .add: "add"
        case .edit(let player): player.id.uuidString
        }
    }
}

private struct MeetingInfoCard: View {
    @Environment(CourtStore.self) private var store

    var body: some View {
        @Bindable var store = store
        CNCard(title: "모임 정보") {
            field("모임 이름", prompt: "예: 루키즈", text: $store.meeting.name, identifier: "meeting.name")
            field("코트", prompt: "예: 올림픽공원", text: $store.meeting.courtName, identifier: "meeting.court")
            CNRow(title: "날짜") {
                DatePicker("날짜", selection: $store.meeting.date)
                    .labelsHidden()
                    .environment(\.locale, Locale(identifier: "ko_KR"))
            }
            CNRow(title: "코트 수") {
                CNStepper(
                    label: "\(store.meeting.courtCount)면",
                    canDecrease: store.meeting.courtCount > Meeting.courtRange.lowerBound,
                    canIncrease: store.meeting.courtCount < Meeting.courtRange.upperBound,
                    identifier: "meeting.courts"
                ) { store.meeting.courtCount += $0 }
            }
            CNRow(title: "총 시간") {
                CNStepper(
                    label: Formats.duration(store.meeting.totalMinutes),
                    canDecrease: store.meeting.totalMinutes > Meeting.minuteRange.lowerBound,
                    canIncrease: store.meeting.totalMinutes < Meeting.minuteRange.upperBound,
                    identifier: "meeting.time"
                ) { store.meeting.totalMinutes += $0 * 30 }
            }
            SkillOptionRow()
            Divider()
            CNRow(title: "코트비") { CNWonField(value: $store.meeting.courtFee, identifier: "meeting.courtFee") }
            CNRow(title: "캔볼비") { CNWonField(value: $store.meeting.ballFee, identifier: "meeting.ballFee") }
            CNRow(title: "기타 비용") { CNWonField(value: $store.meeting.otherFee, identifier: "meeting.otherFee") }
        }
    }

    private func field(_ title: String, prompt: String, text: Binding<String>, identifier: String) -> some View {
        CNRow(title: title) {
            TextField(prompt, text: text)
                .multilineTextAlignment(.trailing)
                .font(.body.weight(.semibold))
                .foregroundStyle(CNColor.text)
                .submitLabel(.done)
                .accessibilityIdentifier(identifier)
        }
    }
}
