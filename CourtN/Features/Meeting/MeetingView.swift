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
                VStack(spacing: CNSpace.m) {
                    MeetingHero()
                    roster
                    addButtons.padding(.bottom, CNSpace.xs)
                    MeetingInfoCard()
                    if !store.meeting.players.isEmpty {
                        Button("대진표 만들러 가기", action: openBracket)
                            .buttonStyle(CNPrimaryButtonStyle())
                    }
                }
                .padding(CNSpace.l)
            }
            .cnTabScreen("오늘 모임") {
                Button("보관함") { sheet = .archive }
                    .buttonStyle(CNHeaderButtonStyle())
                    .accessibilityLabel("모임 보관함")
                    .accessibilityIdentifier("meeting.archive")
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
                TextField("모임 이름 입력", text: $rosterName)
                Button("저장") { store.saveRoster(named: rosterName) }
                Button("취소", role: .cancel) {}
            } message: {
                Text("같은 이름이 있으면 새 명단으로 바꿔요.")
            }
        }
    }

    @ViewBuilder private var roster: some View {
        let players = store.meeting.players
        if players.isEmpty {
            CNCard {
                VStack(spacing: CNSpace.s) {
                    Text("오늘 나온 선수를 추가해 주세요").font(CNFont.extra(18, .title3)).foregroundStyle(CNColor.text)
                    Text("이름만 적고 나머지는 눌러서 골라요.").font(CNFont.semi(14, .subheadline)).foregroundStyle(CNColor.subtext)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, CNSpace.s)
            }
        } else {
            together(players)
            HStack {
                Text(summary(players)).font(CNFont.semi(13, .footnote)).foregroundStyle(CNColor.subtext)
                Spacer()
                Button {
                    rosterName = store.meeting.name
                    asksRosterName = true
                } label: {
                    Label("명단 저장", systemImage: "square.and.arrow.down")
                        .font(CNFont.semi(13, .footnote))
                        .foregroundStyle(CNColor.teal)
                        .frame(minHeight: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("roster.save")
            }
            ForEach(players) { player in
                CNCard { PlayerRow(player: player, edit: { sheet = .edit(player) }) }
            }
        }
    }

    /// 이름 아바타를 나란히. 아래 선수 카드에 같은 이름이 있어 VoiceOver 에서는 건너뛴다.
    private func together(_ players: [Player]) -> some View {
        VStack(alignment: .leading, spacing: CNSpace.s) {
            HStack(alignment: .firstTextBaseline) {
                Text("함께 치는 사람").font(CNFont.extra(15, .headline)).foregroundStyle(CNColor.text)
                Spacer()
                Text("\(players.count)명 모두 참석")
                    .font(CNFont.semi(12, .caption))
                    .foregroundStyle(CNColor.subtext)
                    .accessibilityIdentifier("roster.count")
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(players.enumerated()), id: \.element.id) { index, player in CNAvatar(name: player.name, index: index) }
                }
            }
            .accessibilityHidden(true)
        }
        .padding(.top, CNSpace.xs)
    }

    /// 직접 추가가 기본, 명단 복붙과 저장된 명단은 보조 버튼
    private var addButtons: some View {
        VStack(spacing: CNSpace.s) {
            Button { sheet = .add } label: { Label("선수 추가", systemImage: "plus") }
                .buttonStyle(CNPrimaryButtonStyle(height: 44))
                .accessibilityIdentifier("roster.add")
            HStack(spacing: CNSpace.s) {
                Button("명단 복붙") { sheet = .paste }
                    .accessibilityIdentifier("roster.paste")
                Button("저장된 명단") { sheet = .archive }
                    .accessibilityIdentifier("roster.load")
            }
            .buttonStyle(CNSecondaryButtonStyle())
        }
    }

    private func summary(_ players: [Player]) -> String {
        let men = players.filter { $0.gender == .male }.count
        let women = players.filter { $0.gender == .female }.count
        let unknown = players.count - men - women
        return "남 \(men) · 여 \(women)" + (unknown > 0 ? " · 미정 \(unknown)" : "")
    }
}

private struct MeetingHero: View {
    @Environment(CourtStore.self) private var store

    var body: some View {
        let meeting = store.meeting
        CNHero(title: Formats.day(meeting.date), titleIdentifier: "meeting.hero") {
            CNHeroBadge(text: meeting.name.isEmpty ? "오늘 모임" : meeting.name)
        } info: {
            Text(info(meeting)).font(CNFont.semi(10, .caption2)).foregroundStyle(CNColor.onCourtSub)
        }
    }

    private func info(_ meeting: Meeting) -> String {
        var parts = meeting.courtName.isEmpty ? [] : [meeting.courtName]
        parts += ["\(meeting.players.count)명", Formats.spokenTime(meeting.date), "코트 \(meeting.courtCount)면", Formats.duration(meeting.totalMinutes)]
        return parts.joined(separator: " · ")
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
            field("모임 이름", prompt: "모임 이름 입력", text: $store.meeting.name, identifier: "meeting.name")
            field("코트", prompt: "코트 이름 입력", text: $store.meeting.courtName, identifier: "meeting.court")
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
            Divider().overlay(CNColor.border)
            CNRow(title: "코트비") { CNWonField(value: $store.meeting.courtFee, identifier: "meeting.courtFee") }
            CNRow(title: "캔볼비") { CNWonField(value: $store.meeting.ballFee, identifier: "meeting.ballFee") }
            CNRow(title: "기타 비용") { CNWonField(value: $store.meeting.otherFee, identifier: "meeting.otherFee") }
        }
    }

    private func field(_ title: String, prompt: String, text: Binding<String>, identifier: String) -> some View {
        CNRow(title: title) {
            TextField(prompt, text: text)
                .multilineTextAlignment(.trailing)
                .font(CNFont.semi(15, .body))
                .foregroundStyle(CNColor.text)
                .submitLabel(.done)
                .accessibilityIdentifier(identifier)
        }
    }
}
