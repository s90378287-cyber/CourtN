import SwiftUI

/// 복사한 명단을 한 번에 넣는 보조 시트
struct RosterPasteSheet: View {
    @Environment(CourtStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var text = LaunchOptions.rosterText
    @State private var result: ParsedRoster?
    /// 지금 글을 그대로 담으면 어떻게 될지
    @State private var preview: ParsedRoster?
    @State private var pending: ParsedRoster?
    @FocusState private var isFocused: Bool

    private static let placeholder = """
    형식 신경 쓰지 않고 붙여 넣으면 자동으로 인식해요.

    예)
    민수
    이서연 여 2.5
    박지훈 게스트
    (이름만 적어도, 성별·실력·게스트를 같이 적어도 돼요)
    """

    var body: some View {
        NavigationStack {
            ScrollView { card.padding(CNSpace.l) }
                .cnScreen()
                .safeAreaInset(edge: .bottom) {
                    Button("선수로 바꾸기", action: parse)
                        .buttonStyle(CNPrimaryButtonStyle())
                        .disabled(isTextEmpty)
                        .accessibilityIdentifier("roster.parse")
                        .padding(.horizontal, CNSpace.l)
                        .padding(.vertical, CNSpace.s)
                }
                .onChange(of: text, initial: true) { preview = isTextEmpty ? nil : RosterParser.parse(text) }
                .navigationTitle("명단 붙여넣기")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("닫기") { dismiss() }.accessibilityIdentifier("paste.close") }
                }
        }
        .presentationDetents([.large])
        .storeAlert()
        .onAppear { store.isSheetOpen = true }
        .onDisappear { store.isSheetOpen = false }
    }

    private var isTextEmpty: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private var card: some View {
        CNCard {
            HStack {
                Text("이름만 있어도 되고, 여/남 · 실력 · 게스트를 적으면 같이 담겨요.").font(CNFont.semi(14, .subheadline)).foregroundStyle(CNColor.subtext)
                Spacer()
                PasteButton(payloadType: String.self) { strings in
                    let pasted = strings.joined(separator: "\n")
                    Task { @MainActor in text = pasted }
                }
                .labelStyle(.titleAndIcon)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
                .tint(CNColor.court)
            }
            ZStack(alignment: .topLeading) {
                TextEditor(text: $text)
                    .focused($isFocused)
                    .scrollContentBackground(.hidden)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .font(CNFont.semi(15, .body))
                    .foregroundStyle(CNColor.text)
                    .padding(.horizontal, CNSpace.s)
                    .padding(.vertical, CNSpace.xs)
                    .accessibilityIdentifier("roster.text")
                if text.isEmpty {
                    Text(Self.placeholder)
                        .font(CNFont.semi(15, .body))
                        .foregroundStyle(CNColor.subtext.opacity(0.7))
                        .padding(.horizontal, CNSpace.m)
                        .padding(.vertical, CNSpace.m)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .frame(height: 210)
            .background(CNColor.surface, in: RoundedRectangle(cornerRadius: CNRadius.field))
            .overlay(RoundedRectangle(cornerRadius: CNRadius.field).strokeBorder(CNColor.border, lineWidth: 1))

            if let result { feedback(result) }
            if let preview, !preview.players.isEmpty { previewList(preview.players) }
        }
        .confirmationDialog("이미 선수 \(store.meeting.players.count)명이 있어요", isPresented: Binding(
            get: { pending != nil }, set: { if !$0 { pending = nil } }
        ), titleVisibility: .visible, presenting: pending) { roster in
            Button("지금 명단에 더하기") { apply(roster, .merge) }
            Button("새 명단으로 바꾸기", role: .destructive) { apply(roster, .replace) }
            Button("취소", role: .cancel) {}
        } message: { _ in
            Text("바꾸면 지금 대진표와 입금 체크도 지워져요.")
        }
    }

    private func previewList(_ players: [Player]) -> some View {
        VStack(alignment: .leading, spacing: CNSpace.s) {
            Text("이렇게 담을게요").font(CNFont.extra(15, .headline)).foregroundStyle(CNColor.text)
            ForEach(Array(players.enumerated()), id: \.element.id) { index, player in
                HStack(spacing: CNSpace.s) {
                    CNAvatar(name: player.name, index: index, diameter: 36)
                    CNFlow {
                        if player.gender != .unknown { CNChip(text: player.gender.label, isOn: true) }
                        if let skill = player.skill { CNChip(text: Skill.label(skill), isOn: true) }
                        if player.isGuest { CNChip(text: "게스트", isOn: true, color: CNColor.clay, kind: .checkbox) }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("paste.preview")
    }

    private func parse() {
        isFocused = false
        let roster = RosterParser.parse(text)
        if roster.players.isEmpty {
            result = roster
        } else if store.meeting.players.isEmpty {
            apply(roster, .merge)
        } else {
            pending = roster
        }
    }

    private func apply(_ roster: ParsedRoster, _ change: CourtStore.RosterChange) {
        guard store.apply(roster.players, change) else { return }
        text = ""
        if roster.excludedNames.isEmpty, roster.mergedNames.isEmpty, roster.ignoredLines.isEmpty {
            store.showToast("선수 \(roster.players.count)명을 읽었어요")
            dismiss()
        } else {
            result = roster  // 빠진 사람이 없는지 보고 닫게 한다
        }
    }

    /// 읽지 못한 줄을 숨기지 않고 보여 준다 (빠진 사람이 없는지 확인하도록)
    @ViewBuilder private func feedback(_ roster: ParsedRoster) -> some View {
        VStack(alignment: .leading, spacing: CNSpace.xs) {
            if roster.players.isEmpty {
                Text("이름을 찾지 못했어요. 한 줄에 한 명씩, 또는 쉼표로 나눠 적어 주세요.").foregroundStyle(CNColor.clay)
            } else {
                Text("선수 \(roster.players.count)명을 읽었어요. 빠진 사람이 없는지 확인해 주세요.")
                    .fontWeight(.semibold)
                    .foregroundStyle(CNColor.text)
                    .accessibilityIdentifier("paste.result")
            }
            if !roster.excludedNames.isEmpty {
                Text("불참 · 대기라서 뺐어요: \(roster.excludedNames.joined(separator: ", "))")
            }
            if !roster.mergedNames.isEmpty {
                Text("두 번 적혀 있어 하나로 합쳤어요: \(roster.mergedNames.joined(separator: ", "))")
            }
            if !roster.ignoredLines.isEmpty {
                Text("선수로 읽지 않은 줄: \(roster.ignoredLines.joined(separator: " / "))").lineLimit(4)
            }
        }
        .font(CNFont.semi(13, .footnote))
        .foregroundStyle(CNColor.subtext)
    }
}
