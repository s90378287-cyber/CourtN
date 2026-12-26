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
                genderSection
                if store.meeting.bracketOptions.usesSkill {
                    Section {
                        Picker("실력(NTRP)", selection: $draft.skill) {
                            Text("미정").tag(Double?.none)
                            ForEach(Skill.steps, id: \.self) { Text(Skill.label($0)).tag(Double?.some($0)) }
                        }
                        .accessibilityIdentifier("edit.skill")
                    }
                    .listRowBackground(CNColor.card)
                }
                Section {
                    Picker("고정 페어", selection: $partnerID) {
                        Text("없음").tag(UUID?.none)
                        ForEach(store.meeting.players.filter { $0.id != draft.id }) { Text($0.name).tag(UUID?.some($0.id)) }
                    }
                    .accessibilityIdentifier("edit.pair")
                }
                .listRowBackground(CNColor.card)
                Section {
                    Toggle("게스트", isOn: $draft.isGuest)
                        .tint(CNColor.clay)
                        .accessibilityIdentifier("edit.guest")
                }
                .listRowBackground(CNColor.card)
                Section {
                    Text("성별 · 실력은 대진표를 짤 때 쓰고, 페어 · 게스트는 정산에도 반영돼요.")
                        .font(CNFont.semi(13, .footnote))
                        .foregroundStyle(CNColor.subtext)
                }
                .listRowBackground(CNColor.field)
            }
            .listSectionSpacing(CNSpace.m)
            .cnForm()
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle(isNew ? "선수 추가" : "선수 고치기")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(addedNames.isEmpty ? "취소" : "닫기") { dismiss() }
                        .foregroundStyle(CNColor.subtext)
                        .accessibilityIdentifier("edit.close")
                }
                // 고칠 때는 아래 큰 '저장' 하나만 둔다
                if isNew { ToolbarItem(placement: .confirmationAction) { saveButton } }
            }
            .safeAreaInset(edge: .bottom) {
                Group {
                    if isNew {
                        Button("저장 및 계속 추가", action: saveAndContinue)
                            .disabled(!canSave)
                            .accessibilityIdentifier("edit.saveNext")
                    } else {
                        saveButton
                    }
                }
                .buttonStyle(CNPrimaryButtonStyle())
                .padding(.horizontal, CNSpace.l)
                .padding(.vertical, CNSpace.s)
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

    private var saveButton: some View {
        Button("저장") { if save() { dismiss() } }
            .disabled(!canSave)
            .accessibilityIdentifier("edit.save")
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
                Text("같은 이름이 있어요. 구별되게 적어 주세요. (예: 서연B)").foregroundStyle(CNColor.clay)
            } else if !addedNames.isEmpty {
                Text("\(addedNames.count)명 추가했어요: \(addedNames.joined(separator: ", "))")
                    .accessibilityIdentifier("edit.added")
            }
        }
        .listRowBackground(CNColor.card)
    }

    private var genderSection: some View {
        Section {
            HStack(spacing: CNSpace.s) {
                Text("성별").foregroundStyle(CNColor.text)
                Spacer()
                ForEach(Gender.allCases, id: \.self) { gender in
                    let isOn = draft.gender == gender
                    Button { draft.gender = gender } label: { CNChip(text: gender.label, isOn: isOn, height: 36) }
                        .buttonStyle(.plain)
                        .cnSelected(isOn)
                        .accessibilityLabel(gender.label)
                        .accessibilityIdentifier("edit.gender.\(gender.label)")
                }
            }
        }
        .listRowBackground(CNColor.card)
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
