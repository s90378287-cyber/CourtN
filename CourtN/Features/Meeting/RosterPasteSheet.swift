import PhotosUI
import SwiftUI

/// 복사한 명단이나 대화상대 스크린샷으로 한 번에 넣는 보조 시트
struct RosterPasteSheet: View {
    @Environment(CourtStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var text = LaunchOptions.rosterText
    @State private var result: ParsedRoster?
    /// 지금 글을 그대로 담으면 어떻게 될지
    @State private var preview: ParsedRoster?
    @State private var selectedPhotos: [PhotosPickerItem] = []
    @State private var readingPhotos: Task<Void, Never>?
    /// 사진에서 읽은 이름. 있으면 붙여넣기 대신 고르는 단계를 보여 준다.
    @State private var scanned: [ScannedName] = []
    @State private var photoMessage: String?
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
            Group {
                if scanned.isEmpty {
                    pasteScreen
                } else {
                    ScannedNameList(rows: $scanned) { names in submit(ParsedRoster(players: names.map { Player(name: $0) })) }
                }
            }
            .navigationTitle(scanned.isEmpty ? "명단 붙여넣기" : "사진에서 읽은 이름")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("닫기") { dismiss() }.accessibilityIdentifier("paste.close") }
                if !scanned.isEmpty {
                    ToolbarItem(placement: .confirmationAction) { Button("다시 고르기") { scanned = [] }.accessibilityIdentifier("ocr.back") }
                }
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
        .presentationDetents([.large])
        .overlay(alignment: .bottom) { ToastView() }
        .storeAlert()
        .onChange(of: selectedPhotos) { readPhotos() }
        .onAppear {
            store.isSheetOpen = true
            if let lines = LaunchOptions.screenshotLines { show(.init(names: ScreenshotNameExtractor.extractNames(from: [lines]))) }
        }
        .onDisappear {
            store.isSheetOpen = false
            readingPhotos?.cancel()
        }
    }

    private var pasteScreen: some View {
        ScrollView { card.padding(CNSpace.l) }
            .cnScreen()
            .safeAreaInset(edge: .bottom) {
                Button("선수로 바꾸기", action: parse)
                    .buttonStyle(CNPrimaryButtonStyle())
                    .disabled(isTextEmpty)
                    .accessibilityIdentifier("roster.parse")
                    .cnBottomBar()
            }
            .onChange(of: text, initial: true) { preview = isTextEmpty ? nil : RosterParser.parse(text) }
    }

    private var isTextEmpty: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private var card: some View {
        CNCard {
            Text("이름만 있어도 되고, 여/남 · 실력 · 게스트를 적으면 같이 담겨요.").font(CNFont.semi(14, .subheadline)).foregroundStyle(CNColor.subtext)
            HStack(spacing: CNSpace.s) {
                PasteButton(payloadType: String.self) { strings in
                    let pasted = strings.joined(separator: "\n")
                    Task { @MainActor in text = pasted }
                }
                .labelStyle(.titleAndIcon)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
                .tint(CNColor.court)
                photoButton
                Spacer(minLength: 0)
            }
            if readingPhotos != nil {
                ProgressView("이름 읽는 중...")
                    .font(CNFont.semi(14, .subheadline))
                    .foregroundStyle(CNColor.subtext)
                    .frame(maxWidth: .infinity)
            }
            if let photoMessage {
                Text(photoMessage)
                    .font(CNFont.semi(13, .footnote))
                    .foregroundStyle(CNColor.clay)
                    .accessibilityIdentifier("ocr.empty")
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
    }

    /// 고른 사진만 받는 시스템 화면이라 사진 접근 권한을 묻지 않는다
    private var photoButton: some View {
        PhotosPicker(selection: $selectedPhotos, maxSelectionCount: 10, selectionBehavior: .ordered, matching: .images) {
            Label("사진에서 불러오기", systemImage: "photo.on.rectangle").foregroundStyle(CNColor.onCourt)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.small)
        .tint(CNColor.court)
        .disabled(readingPhotos != nil)
        .accessibilityIdentifier("roster.pickPhotos")
    }

    private func readPhotos() {
        guard !selectedPhotos.isEmpty else { return }
        let items = selectedPhotos
        selectedPhotos = []  // 같은 사진을 다시 골라도 읽게 비워 둔다
        isFocused = false
        photoMessage = nil
        readingPhotos = Task { @MainActor in
            let reading = await RosterOCRService.readNames(from: items)
            guard !Task.isCancelled else { return }
            readingPhotos = nil
            show(reading)
        }
    }

    private func show(_ reading: RosterOCRService.Reading) {
        scanned = reading.names.enumerated().map { ScannedName(index: $0, name: $1) }
        photoMessage = scanned.isEmpty ? "사진에서 이름을 찾지 못했어요. 대화상대 목록이 보이는 화면으로 다시 시도해 주세요." : nil
        if reading.failedCount > 0 {
            // 빠진 사진이 있으면 숨기지 않는다
            store.showToast("사진 \(reading.failedCount)장은 읽지 못했어요")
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
        } else {
            submit(roster)
        }
    }

    /// 이미 선수가 있으면 더할지 바꿀지 먼저 묻는다
    private func submit(_ roster: ParsedRoster) {
        if store.meeting.players.isEmpty { apply(roster, .merge) } else { pending = roster }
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
