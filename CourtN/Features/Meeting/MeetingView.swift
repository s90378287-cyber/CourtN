import SwiftUI

/// 탭 1: 오늘 모임 — 정보 입력 + 카톡 명단 붙여넣기 + 선수 목록
struct MeetingView: View {
    @Environment(CourtStore.self) private var store
    let openBracket: () -> Void

    @State private var showsArchive = false
    @State private var editing: Player?
    @State private var asksRosterName = false
    @State private var rosterName = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: CNSpace.l) {
                    MeetingInfoCard()
                    RosterPasteCard(openArchive: { showsArchive = true })
                    rosterCard
                }
                .padding(CNSpace.l)
            }
            .cnScreen()
            .navigationTitle("오늘 모임")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showsArchive = true } label: { Label("모임 보관함", systemImage: "archivebox") }
                        .accessibilityIdentifier("meeting.archive")
                }
            }
            .sheet(isPresented: $showsArchive) { ArchiveView() }
            .sheet(item: $editing) { PlayerEditSheet(player: $0) }
            .alert("모임 명단 저장", isPresented: $asksRosterName) {
                TextField("모임 이름 (예: 루키즈)", text: $rosterName)
                Button("저장") { store.saveRoster(named: rosterName) }
                Button("취소", role: .cancel) {}
            } message: {
                Text("같은 이름이 있으면 새 명단으로 바꿔요.")
            }
        }
    }

    @ViewBuilder private var rosterCard: some View {
        let players = store.meeting.players
        if players.isEmpty {
            Text("명단을 붙여 넣으면 선수 카드가 여기에 생겨요.")
                .font(.subheadline)
                .foregroundStyle(CNColor.subtext)
                .padding(.vertical, CNSpace.l)
        } else {
            CNCard {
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
                ForEach(players) { player in
                    if player.id != players.first?.id { Divider() }
                    PlayerRow(player: player, edit: { editing = player })
                }
                Button { addPlayer() } label: { Label("선수 직접 추가", systemImage: "plus") }
                    .buttonStyle(CNSecondaryButtonStyle())
                    .accessibilityIdentifier("roster.add")
            }
            Button("대진표 만들러 가기", action: openBracket)
                .buttonStyle(CNPrimaryButtonStyle())
        }
    }

    private func summary(_ players: [Player]) -> String {
        let men = players.filter { $0.gender == .male }.count
        let women = players.filter { $0.gender == .female }.count
        let unknown = players.count - men - women
        return "남 \(men) · 여 \(women)" + (unknown > 0 ? " · 미정 \(unknown)" : "")
    }

    private func addPlayer() {
        var number = store.meeting.players.count + 1
        while store.meeting.players.contains(where: { $0.name == "선수 \(number)" }) { number += 1 }
        let new = Player(name: "선수 \(number)")
        if store.apply([new], .merge) { editing = new }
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
