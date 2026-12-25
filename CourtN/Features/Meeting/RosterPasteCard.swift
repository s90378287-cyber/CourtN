import SwiftUI

/// 카톡 명단을 붙여 넣는 칸
struct RosterPasteCard: View {
    @Environment(CourtStore.self) private var store
    let openArchive: () -> Void

    @State private var text = LaunchOptions.rosterText
    @State private var result: ParsedRoster?
    @State private var pending: ParsedRoster?
    @FocusState private var isFocused: Bool

    var body: some View {
        CNCard {
            HStack {
                Text("카톡 명단 붙여넣기").font(.headline).foregroundStyle(CNColor.text)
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
                    .font(.body)
                    .foregroundStyle(CNColor.text)
                    .padding(.horizontal, CNSpace.s)
                    .padding(.vertical, CNSpace.xs)
                    .accessibilityIdentifier("roster.text")
                if text.isEmpty {
                    Text("1. 김한울(여/2.5)\n2. 장재순(남/3.0)\n3. 박아름 게스트\n\n한울, 아름, 지원처럼 이름만 적어도 돼요")
                        .font(.body)
                        .foregroundStyle(CNColor.subtext.opacity(0.7))
                        .padding(.horizontal, CNSpace.m)
                        .padding(.vertical, CNSpace.m)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .frame(height: 150)
            .background(CNColor.field, in: RoundedRectangle(cornerRadius: CNRadius.field))

            HStack(spacing: CNSpace.s) {
                Button(action: openArchive) { Label("저장된 명단", systemImage: "archivebox") }
                    .buttonStyle(CNSecondaryButtonStyle())
                    .accessibilityIdentifier("roster.load")
                Button("선수로 바꾸기", action: parse)
                    .buttonStyle(CNPrimaryButtonStyle())
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("roster.parse")
            }
            if let result { feedback(result) }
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
        result = roster
        text = ""
        store.showToast("선수 \(roster.players.count)명을 읽었어요")
    }

    /// 읽지 못한 줄을 숨기지 않고 보여 준다 (빠진 사람이 없는지 확인하도록)
    @ViewBuilder private func feedback(_ roster: ParsedRoster) -> some View {
        VStack(alignment: .leading, spacing: CNSpace.xs) {
            if roster.players.isEmpty {
                Text("이름을 찾지 못했어요. 한 줄에 한 명씩, 또는 쉼표로 나눠 적어 주세요.").foregroundStyle(CNColor.warning)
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
        .font(.footnote)
        .foregroundStyle(CNColor.subtext)
    }
}
