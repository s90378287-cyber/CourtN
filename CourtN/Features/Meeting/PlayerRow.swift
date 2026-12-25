import SwiftUI

/// 선수 카드 한 줄. 칩을 한 번 누르면 바로 바뀐다 (성별 · 게스트 = 토글, 실력 · 참석 · 페어 = 메뉴).
struct PlayerRow: View {
    @Environment(CourtStore.self) private var store
    let player: Player
    let edit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CNSpace.s) {
            HStack {
                Button(action: edit) {
                    HStack(spacing: CNSpace.xs) {
                        Text(player.name).font(.body.weight(.bold)).foregroundStyle(CNColor.text)
                        Image(systemName: "pencil").font(.caption).foregroundStyle(CNColor.subtext)
                    }
                    .frame(minHeight: 32)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(player.name) 고치기")
                .accessibilityIdentifier("player.\(player.name)")
                Spacer()
                Button { store.removePlayer(player.id) } label: {
                    Image(systemName: "xmark").font(.footnote.weight(.semibold)).foregroundStyle(CNColor.subtext)
                        .frame(width: 44, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(player.name) 빼기")
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    genderChip
                    if store.meeting.bracketOptions.usesSkill { skillMenu }
                    guestChip
                    attendanceMenu
                    pairMenu
                }
            }
        }
    }

    private func change(_ edit: (inout Player) -> Void) {
        var copy = player
        edit(&copy)
        store.update(copy)
    }

    private var genderChip: some View {
        Button { change { $0.gender = $0.gender.next } } label: {
            CNChip(text: player.gender == .unknown ? "성별" : player.gender.label, isOn: player.gender != .unknown,
                   color: player.gender == .female ? CNColor.female : CNColor.male)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("성별 \(player.gender.label)")
        .accessibilityIdentifier("player.\(player.name).gender")
    }

    private var skillMenu: some View {
        Menu {
            Button("초 (2.0)") { change { $0.skill = Skill.beginner } }
            Button("중 (3.0)") { change { $0.skill = Skill.intermediate } }
            Button("상 (4.0)") { change { $0.skill = Skill.advanced } }
            Divider()
            ForEach(Skill.steps, id: \.self) { value in
                Button(Skill.label(value)) { change { $0.skill = value } }
            }
            Divider()
            Button("미정") { change { $0.skill = nil } }
        } label: {
            CNChip(text: player.skill == nil ? "실력" : Skill.label(player.skill), isOn: player.skill != nil)
        }
        .accessibilityLabel("실력 \(Skill.label(player.skill))")
        .accessibilityIdentifier("player.\(player.name).skill")
    }

    private var guestChip: some View {
        Button { change { $0.isGuest.toggle() } } label: {
            CNChip(text: "게스트", isOn: player.isGuest, color: CNColor.warning)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(player.isGuest ? .isSelected : [])
        .accessibilityIdentifier("player.\(player.name).guest")
    }

    private var attendanceMenu: some View {
        Menu {
            Button("전체 참석") { change { $0.attendance = .full } }
            ForEach([AttendanceKind.late, .leaveEarly], id: \.self) { kind in
                Section(kind.label) {
                    ForEach(Attendance.partialPercents, id: \.self) { percent in
                        Button("\(kind.label) · \(percent)% 참석") { change { $0.attendance = Attendance(kind, percent: percent) } }
                    }
                }
            }
        } label: {
            CNChip(text: player.attendance.label, isOn: player.attendance.isPartial, color: CNColor.warning)
        }
        .accessibilityLabel("참석 \(player.attendance.label)")
        .accessibilityIdentifier("player.\(player.name).attendance")
    }

    private var pairMenu: some View {
        let partner = player.partnerID.flatMap { store.meeting.players.player($0) }
        return Menu {
            if partner != nil {
                Button("페어 풀기", role: .destructive) { store.setPair(player.id, with: nil) }
                Divider()
            }
            ForEach(store.meeting.players.filter { $0.id != player.id }) { other in
                Button(other.name) { store.setPair(player.id, with: other.id) }
            }
        } label: {
            CNChip(text: partner?.name ?? "페어", icon: "link", isOn: partner != nil)
        }
        .accessibilityLabel(partner.map { "고정 페어 \($0.name)" } ?? "고정 페어 없음")
        .accessibilityIdentifier("player.\(player.name).pair")
    }
}

/// 이름을 비롯해 한 선수의 정보를 한 화면에서 고친다
struct PlayerEditSheet: View {
    @Environment(CourtStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Player
    @State private var partnerID: UUID?

    init(player: Player) {
        _draft = State(initialValue: player)
        _partnerID = State(initialValue: player.partnerID)
    }

    private var trimmedName: String { draft.name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isDuplicate: Bool { store.meeting.players.contains { $0.id != draft.id && $0.name == trimmedName } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("이름", text: $draft.name).accessibilityIdentifier("edit.name")
                } footer: {
                    if isDuplicate { Text("같은 이름이 있어요. 구별되게 적어 주세요. (예: 한울B)").foregroundStyle(CNColor.warning) }
                }
                Section {
                    Picker("성별", selection: $draft.gender) {
                        ForEach(Gender.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    if store.meeting.bracketOptions.usesSkill {
                        Picker("실력", selection: $draft.skill) {
                            Text("미정").tag(Double?.none)
                            ForEach(Skill.steps, id: \.self) { Text(Skill.label($0)).tag(Double?.some($0)) }
                        }
                    }
                    Toggle("게스트", isOn: $draft.isGuest)
                }
                Section {
                    Picker("참석", selection: Binding(
                        get: { draft.attendance.kind },
                        set: { draft.attendance = Attendance($0, percent: draft.attendance.isPartial ? draft.attendance.percent : 50) }
                    )) {
                        ForEach(AttendanceKind.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    if draft.attendance.isPartial {
                        Stepper("참석 비율 \(draft.attendance.percent)%", value: Binding(
                            get: { draft.attendance.percent },
                            set: { draft.attendance = Attendance(draft.attendance.kind, percent: $0) }
                        ), in: 10...90, step: 5)
                    }
                } footer: {
                    Text("지각은 앞 라운드, 조퇴는 뒤 라운드에서 빼고 대진을 짜요.")
                }
                Section {
                    Picker("고정 페어", selection: $partnerID) {
                        Text("없음").tag(UUID?.none)
                        ForEach(store.meeting.players.filter { $0.id != draft.id }) { Text($0.name).tag(UUID?.some($0.id)) }
                    }
                }
            }
            .navigationTitle("선수 고치기")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        draft.name = trimmedName
                        store.update(draft)
                        if partnerID != store.meeting.players.player(draft.id)?.partnerID { store.setPair(draft.id, with: partnerID) }
                        dismiss()
                    }
                    .disabled(trimmedName.isEmpty || isDuplicate)
                    .accessibilityIdentifier("edit.save")
                }
            }
        }
        .presentationDetents([.large])
    }
}
