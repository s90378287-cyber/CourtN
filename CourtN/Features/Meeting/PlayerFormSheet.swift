import SwiftUI

/// 선수 추가 · 고치기 시트. 이름만 적고 나머지는 모두 눌러서 고른다.
/// 추가할 때는 엔터나 '저장 및 계속 추가'로 닫지 않고 여러 명을 이어서 넣는다.
struct PlayerFormSheet: View {
    @Environment(CourtStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Player
    @State private var partnerID: UUID?
    /// 이 시트를 열고 나서 추가한 이름
    @State private var addedNames: [String] = []
    @FocusState private var isNameFocused: Bool
    private let isNew: Bool

    /// `player` 가 nil 이면 새 선수를 추가한다
    init(player: Player? = nil) {
        isNew = player == nil
        _draft = State(initialValue: player ?? Player(name: ""))
        _partnerID = State(initialValue: player?.partnerID)
    }

    private var trimmedName: String { draft.name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isDuplicate: Bool { store.meeting.players.contains { $0.id != draft.id && $0.name == trimmedName } }
    private var canSave: Bool { !trimmedName.isEmpty && !isDuplicate }

    var body: some View {
        NavigationStack {
            Form {
                nameSection
                Section {
                    choice("성별") {
                        Picker("성별", selection: $draft.gender) {
                            ForEach(Gender.allCases, id: \.self) { Text($0.label).tag($0) }
                        }
                    }
                    if store.meeting.bracketOptions.usesSkill {
                        Picker("실력(NTRP)", selection: $draft.skill) {
                            Text("미정").tag(Double?.none)
                            ForEach(Skill.steps, id: \.self) { Text(Skill.label($0)).tag(Double?.some($0)) }
                        }
                        .accessibilityIdentifier("edit.skill")
                    }
                    Toggle("게스트", isOn: $draft.isGuest)
                        .tint(CNColor.court)
                        .accessibilityIdentifier("edit.guest")
                }
                attendanceSection
                Section {
                    Picker("고정 페어", selection: $partnerID) {
                        Text("없음").tag(UUID?.none)
                        ForEach(store.meeting.players.filter { $0.id != draft.id }) { Text($0.name).tag(UUID?.some($0.id)) }
                    }
                    .accessibilityIdentifier("edit.pair")
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle(isNew ? "선수 추가" : "선수 고치기")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(addedNames.isEmpty ? "취소" : "닫기") { dismiss() }.accessibilityIdentifier("edit.close")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") { if save() { dismiss() } }
                        .disabled(!canSave)
                        .accessibilityIdentifier("edit.save")
                }
            }
            .safeAreaInset(edge: .bottom) {
                if isNew {
                    Button("저장 및 계속 추가", action: saveAndContinue)
                        .buttonStyle(CNPrimaryButtonStyle())
                        .disabled(!canSave)
                        .accessibilityIdentifier("edit.saveNext")
                        .padding(.horizontal, CNSpace.l)
                        .padding(.vertical, CNSpace.s)
                        .background(.bar)
                }
            }
        }
        .presentationDetents([.large])
        .storeAlert()
        .onAppear {
            store.isSheetOpen = true
            if isNew { isNameFocused = true }
        }
        .onDisappear { store.isSheetOpen = false }
    }

    private var nameSection: some View {
        Section {
            TextField("이름", text: $draft.name)
                .focused($isNameFocused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(isNew ? .next : .done)
                .onSubmit { if isNew { saveAndContinue() } }
                .accessibilityIdentifier("edit.name")
        } footer: {
            if isDuplicate {
                Text("같은 이름이 있어요. 구별되게 적어 주세요. (예: 한울B)").foregroundStyle(CNColor.warning)
            } else if !addedNames.isEmpty {
                Text("\(addedNames.count)명 추가했어요: \(addedNames.joined(separator: ", "))")
                    .accessibilityIdentifier("edit.added")
            }
        }
    }

    private var attendanceSection: some View {
        Section {
            choice("참여 시간") {
                Picker("참여 시간", selection: Binding(
                    get: { draft.attendance.kind },
                    set: { draft.attendance = Attendance($0, percent: draft.attendance.isPartial ? draft.attendance.percent : 50) }
                )) {
                    ForEach(AttendanceKind.allCases, id: \.self) { Text($0.label).tag($0) }
                }
            }
            if draft.attendance.isPartial {
                Stepper("참석 비율 \(draft.attendance.percent)%", value: Binding(
                    get: { draft.attendance.percent },
                    set: { draft.attendance = Attendance(draft.attendance.kind, percent: $0) }
                ), in: 10...90, step: 5)
            }
        } footer: {
            Text("지각은 앞 라운드, 조퇴는 뒤 라운드에서 빼고 대진을 짜요.")
        }
    }

    private func choice(_ title: String, @ViewBuilder picker: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: CNSpace.s) {
            Text(title).font(.subheadline).foregroundStyle(CNColor.subtext).accessibilityHidden(true)
            picker().pickerStyle(.segmented)
        }
        .padding(.vertical, CNSpace.xs)
    }

    private func save() -> Bool {
        guard canSave else { return false }
        draft.name = trimmedName
        if isNew {
            guard store.apply([draft], .merge) else { return false }
        } else {
            store.update(draft)
        }
        if partnerID != store.meeting.players.player(draft.id)?.partnerID { store.setPair(draft.id, with: partnerID) }
        return true
    }

    private func saveAndContinue() {
        if save() {
            addedNames.append(draft.name)
            draft = Player(name: "")
            partnerID = nil
        }
        isNameFocused = true  // 엔터를 누르면 키보드가 내려가므로 다시 올린다
    }
}
