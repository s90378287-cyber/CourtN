import SwiftUI
import UIKit

/// 탭 3: 정산 — N빵 + 입금 체크 + 공지 고치기 · 복사
struct SettlementView: View {
    @Environment(CourtStore.self) private var store
    let openMeeting: () -> Void
    @State private var showsAccount = false
    @State private var editsNotice = false
    @State private var expenseDraft: ExpenseDraft?

    var body: some View {
        NavigationStack {
            ScrollView {
                if store.meeting.players.isEmpty {
                    CNEmptyState(
                        icon: "wonsign.circle", title: "정산할 선수가 없어요", message: "오늘 모임에서 명단을 먼저 넣어 주세요.",
                        buttonTitle: "명단 넣으러 가기", action: openMeeting
                    )
                    .padding(CNSpace.l)
                } else {
                    let result = store.meeting.settlementResult
                    VStack(spacing: CNSpace.m) {
                        TotalCard(result: result, unpaid: store.meeting.unpaidShares.count)
                        costCard
                        if !store.meeting.personalExpenses.isEmpty { expenseCard }
                        RulesCard(result: result)
                        noticeCard
                        PaymentCard(result: result)
                    }
                    .padding(CNSpace.l)
                }
            }
            .cnTabScreen("정산")
            .sheet(isPresented: $showsAccount) { AccountSheet(account: store.account) }
            .sheet(item: $expenseDraft) { ExpenseSheet(draft: $0) }
            .sheet(isPresented: $editsNotice) { NoticeEditSheet(text: noticeText) }
        }
    }

    private var costCard: some View {
        @Bindable var store = store
        return CNCard(title: "비용") {
            CNRow(title: "코트비") { CNWonField(value: $store.meeting.courtFee, identifier: "settle.courtFee") }
            CNRow(title: "캔볼비") { CNWonField(value: $store.meeting.ballFee, identifier: "settle.ballFee") }
            CNRow(title: "기타 비용") { CNWonField(value: $store.meeting.otherFee, identifier: "settle.otherFee") }
            // 개인 지출이 있으면 아래에 카드가 따로 나오고, 추가 버튼도 그리로 옮겨 간다
            if store.meeting.personalExpenses.isEmpty {
                addExpenseButton("개인 지출 추가")
                Text("선수가 먼저 산 캔볼이나 물값은 그 사람 몫에서 빼 줘요.").font(CNFont.semi(12, .caption)).foregroundStyle(CNColor.subtext)
            }
        }
    }

    private func addExpenseButton(_ title: String) -> some View {
        Button { expenseDraft = ExpenseDraft() } label: { Label(title, systemImage: "plus") }
            .buttonStyle(CNSecondaryButtonStyle())
            .accessibilityIdentifier("settle.addExpense")
    }

    private var expenseCard: some View {
        CNCard(title: "개인 지출") {
            ForEach(store.meeting.personalExpenses) { expense in
                let name = store.meeting.players.player(expense.playerID)?.name ?? "명단에 없는 선수"
                HStack(spacing: CNSpace.s) {
                    Button { expenseDraft = ExpenseDraft(expense) } label: {
                        HStack {
                            Text(name).font(CNFont.semi(15, .body)).foregroundStyle(CNColor.text)
                            Text(expense.label).font(CNFont.semi(14, .subheadline)).foregroundStyle(CNColor.subtext).lineLimit(1)
                            Spacer()
                            Text(Formats.won(expense.amount)).font(CNFont.semi(15, .body).monospacedDigit()).foregroundStyle(CNColor.text)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint("누르면 고칠 수 있어요")
                    .accessibilityIdentifier("expense.\(name).\(expense.label)")
                    Button { store.meeting.personalExpenses.removeAll { $0.id == expense.id } } label: {
                        Image(systemName: "xmark").font(CNFont.semi(13, .footnote)).foregroundStyle(CNColor.subtext).frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(name) \(expense.label) 지우기")
                    .accessibilityIdentifier("expense.\(name).\(expense.label).delete")
                }
            }
            let result = store.meeting.settlementResult
            Text("개인 지출 \(Formats.won(result.deducted))까지 더한 총액에서 나눠요. 걷을 비용은 \(Formats.won(result.total - result.deducted))이에요.")
                .font(CNFont.semi(12, .caption))
                .foregroundStyle(CNColor.subtext)
            addExpenseButton("추가")
        }
    }

    private var noticeText: String { SettlementNotice.text(meeting: store.meeting, account: store.account) }

    /// 공지 미리보기에서 1인 금액 줄만 눈에 띄게
    private func highlighted(_ notice: String) -> Text {
        let lines = notice.components(separatedBy: "\n")
        return lines.enumerated().reduce(Text(verbatim: "")) { result, line in
            let text = Text(verbatim: line.element + (line.offset < lines.count - 1 ? "\n" : ""))
            guard line.element.hasPrefix("💰") else { return result + text }
            return result + text.font(CNFont.extra(14, .callout)).foregroundStyle(CNColor.teal)
        }
    }

    private var noticeCard: some View {
        let text = noticeText
        let isEdited = store.meeting.customNotice != nil
        let hasCost = store.meeting.settlementResult.total > 0
        return CNCard {
            HStack {
                Text("정산 공지").font(CNFont.extra(15, .headline)).foregroundStyle(CNColor.text)
                Spacer()
                Button { editsNotice = true } label: {
                    Label("문구 수정", systemImage: "pencil")
                        .font(CNFont.semi(13, .footnote))
                        .foregroundStyle(CNColor.teal)
                        .frame(minHeight: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settle.editNotice")
            }
            Button { showsAccount = true } label: {
                HStack {
                    Image(systemName: "building.columns.fill")
                    Text(store.account.isComplete ? store.account.line : "총무 계좌를 한 번만 넣어 두세요").lineLimit(1).minimumScaleFactor(0.7)
                    Spacer()
                    Text(store.account.isComplete ? "고치기" : "넣기").fontWeight(.semibold)
                }
                .font(CNFont.semi(14, .subheadline))
                .foregroundStyle(CNColor.teal)
                .frame(minHeight: 40)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settle.account")
            highlighted(text)
                .font(CNFont.semi(14, .callout))
                .foregroundStyle(CNColor.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CNSpace.m)
                .background(CNColor.field, in: RoundedRectangle(cornerRadius: CNRadius.field))
                .contentShape(Rectangle())
                .onLongPressGesture { editsNotice = true }
                .accessibilityAction(named: "문구 수정") { editsNotice = true }
                .accessibilityIdentifier("settle.notice")
            if isEdited {
                Text("직접 고친 문구예요. 비용이나 계좌를 바꿨다면 '문구 수정'에서 '원래대로'를 눌러 새로 만들 수 있어요.")
                    .font(CNFont.semi(13, .footnote))
                    .foregroundStyle(CNColor.subtext)
                    .accessibilityIdentifier("settle.noticeEdited")
            }
            Button {
                UIPasteboard.general.string = text
                store.showToast("정산 공지를 복사했어요")
            } label: { Label("공지 복사", systemImage: "doc.on.doc.fill") }
                .buttonStyle(CNPrimaryButtonStyle())
                .disabled(!hasCost && !isEdited)
                .accessibilityIdentifier("settle.copy")
            if !hasCost, !isEdited {
                Text("비용을 넣으면 복사할 수 있어요.").font(CNFont.semi(13, .footnote)).foregroundStyle(CNColor.subtext)
            }
        }
    }
}

private struct TotalCard: View {
    let result: Settlement
    let unpaid: Int

    var body: some View {
        CNHero(title: result.baseAmount.map(Formats.won) ?? "게스트만 있어요", titleIdentifier: "settle.base") {
            Text("1인 금액").font(CNFont.semi(11, .caption2)).foregroundStyle(CNColor.sage)
            Spacer()
            CNHeroBadge(text: badge).accessibilityIdentifier("settle.unpaid")
        } info: {
            Text("총 \(Formats.won(result.total)) · \(result.shares.count)명").font(CNFont.semi(12, .caption)).foregroundStyle(CNColor.onCourtTotal)
        }
    }

    private var badge: String {
        if result.total == 0 { return "비용 입력 전" }
        return unpaid == 0 ? "모두 입금" : "미입금 \(unpaid)명"
    }
}

/// 올림 · 게스트 추가금
private struct RulesCard: View {
    @Environment(CourtStore.self) private var store

    let result: Settlement

    var body: some View {
        @Bindable var store = store
        CNCard(title: "나누는 방법") {
            Text("올림 단위").font(CNFont.semi(14, .subheadline)).foregroundStyle(CNColor.subtext)
            CNChoiceRow(options: RoundingUnit.allCases.map { ($0, $0.label) }, selection: $store.meeting.settlement.rounding, identifier: "settle.rounding")
            if result.surplus > 0 {
                Text("올림해서 \(Formats.won(result.surplus))이 남아요 (걷는 돈 \(Formats.won(result.collected))\(result.refunded > 0 ? ", 돌려줄 돈 \(Formats.won(result.refunded))" : ""))")
                    .font(CNFont.semi(12, .caption))
                    .foregroundStyle(CNColor.subtext)
            }
            Divider().overlay(CNColor.border)
            CNRow(title: "게스트 추가금") {
                CNWonField(value: $store.meeting.settlement.guestSurcharge, identifier: "settle.guest")
            }
            HStack(spacing: 6) {
                ForEach([0, 1_000, 2_000, 3_000, 5_000], id: \.self) { amount in
                    Button { store.meeting.settlement.guestSurcharge = amount } label: {
                        CNChip(text: amount == 0 ? "없음" : "+\(Formats.number(amount))", isOn: store.meeting.settlement.guestSurcharge == amount)
                    }
                    .buttonStyle(.plain)
                    .cnSelected(store.meeting.settlement.guestSurcharge == amount)
                    .accessibilityIdentifier("settle.guest.\(amount)")
                }
            }
            Text("게스트가 더 내는 만큼 회원이 덜 내요.").font(CNFont.semi(12, .caption)).foregroundStyle(CNColor.subtext)
        }
    }
}

private struct PaymentCard: View {
    @Environment(CourtStore.self) private var store
    let result: Settlement

    var body: some View {
        CNCard(title: "입금 확인") {
            ForEach(result.shares) { share in
                let isPaid = store.meeting.paidPlayerIDs.contains(share.id)
                Button { toggle(share.id) } label: {
                    HStack(spacing: CNSpace.m) {
                        Image(systemName: isPaid ? "checkmark.circle.fill" : "circle")
                            .font(CNFont.semi(18, .title3))
                            .foregroundStyle(isPaid ? CNColor.court : CNColor.subtext)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(share.name).font(CNFont.semi(15, .body)).foregroundStyle(CNColor.text)
                            let notes = [share.isGuest ? "게스트" : nil, share.deductionLabel]
                                .compactMap { $0 }
                            if !notes.isEmpty {
                                Text(notes.joined(separator: " · "))
                                    .font(CNFont.semi(12, .caption))
                                    .foregroundStyle(share.isGuest ? CNColor.clay : CNColor.subtext)
                            }
                        }
                        Spacer()
                        Text(share.refund > 0 ? "돌려받기 \(Formats.won(share.refund))" : Formats.won(share.amount))
                            .font(CNFont.semi(15, .body).monospacedDigit())
                            .foregroundStyle(isPaid ? CNColor.subtext : CNColor.text)
                            .strikethrough(isPaid)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(isPaid ? [.isButton, .isSelected] : .isButton)
                .accessibilityValue(isPaid ? "입금 완료" : "미입금")
                .accessibilityIdentifier("pay.\(share.name)")
            }
        }
    }

    private func toggle(_ id: UUID) {
        if store.meeting.paidPlayerIDs.contains(id) {
            store.meeting.paidPlayerIDs.remove(id)
        } else {
            store.meeting.paidPlayerIDs.insert(id)
        }
    }
}

/// 개인 지출 입력 시트에 넘기는 값. 새로 추가할 때는 `playerID` 를 비워 두고 고르게 한다.
struct ExpenseDraft: Identifiable {
    var id = UUID()
    var playerID: UUID?
    var label = ""
    var amount = 0

    init() {}

    init(_ expense: PersonalExpense) {
        id = expense.id
        playerID = expense.playerID
        label = expense.label
        amount = expense.amount
    }

    /// 선수 · 항목 · 금액 중 비어 있는 것이 있으면 nil
    var expense: PersonalExpense? {
        let label = self.label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let playerID, !label.isEmpty, amount > 0 else { return nil }
        return PersonalExpense(id: id, playerID: playerID, label: label, amount: amount)
    }
}

struct ExpenseSheet: View {
    @Environment(CourtStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var draft: ExpenseDraft
    @FocusState private var isLabelFocused: Bool

    private var isNew: Bool { !store.meeting.personalExpenses.contains { $0.id == draft.id } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("먼저 낸 선수", selection: $draft.playerID) {
                        Text("선택").tag(UUID?.none)
                        ForEach(store.meeting.players) { Text($0.name).tag(UUID?.some($0.id)) }
                    }
                    .accessibilityIdentifier("expense.player")
                }
                Section {
                    TextField("항목 (무엇을 샀나요?)", text: $draft.label)
                        .focused($isLabelFocused)
                        .accessibilityIdentifier("expense.label")
                    let suggestions = RecentLabels.suggestions(store.recentExpenseLabels, for: draft.label)
                    if isLabelFocused, !suggestions.isEmpty { recentChips(suggestions) }
                    CNRow(title: "금액") { CNWonField(value: $draft.amount, identifier: "expense.amount") }
                } footer: {
                    Text("모두가 나눠 낼 비용에 더하고, 먼저 낸 선수의 몫에서 빼 줘요.")
                }
            }
            .cnForm()
            .navigationTitle(isNew ? "개인 지출 추가" : "개인 지출 고치기")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장", action: save)
                        .disabled(draft.expense == nil)
                        .accessibilityIdentifier("expense.save")
                }
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        guard let expense = draft.expense else { return }
        store.saveExpense(expense)
        dismiss()
    }

    /// 최근에 적은 항목. 누르면 칸에 채워지고 이어서 고칠 수 있다.
    private func recentChips(_ labels: [String]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(labels, id: \.self) { label in
                    Button { draft.label = label } label: { CNChip(text: label, height: 36) }
                        .buttonStyle(.plain)
                        .accessibilityHint("누르면 항목 칸에 채워요")
                        .accessibilityIdentifier("expense.recent.\(label)")
                }
            }
        }
    }
}

/// 정산 공지 문구를 직접 고친다. 자동 문구 그대로 저장하면 다시 자동으로 갱신된다.
struct NoticeEditSheet: View {
    @Environment(CourtStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var text: String

    private var automatic: String { SettlementNotice.make(meeting: store.meeting, account: store.account) }

    var body: some View {
        NavigationStack {
            VStack(spacing: CNSpace.m) {
                TextEditor(text: $text)
                    .scrollContentBackground(.hidden)
                    .font(CNFont.semi(15, .body))
                    .foregroundStyle(CNColor.text)
                    .padding(CNSpace.s)
                    .background(CNColor.field, in: RoundedRectangle(cornerRadius: CNRadius.field))
                    .accessibilityIdentifier("notice.text")
                Button { text = automatic } label: { Label("원래대로", systemImage: "arrow.counterclockwise") }
                    .buttonStyle(CNSecondaryButtonStyle())
                    .disabled(text == automatic)
                    .accessibilityIdentifier("notice.reset")
                Text("'원래대로'를 누르면 지금 비용 · 인원 · 계좌로 만든 문구로 돌아가요.")
                    .font(CNFont.semi(13, .footnote))
                    .foregroundStyle(CNColor.subtext)
            }
            .padding(CNSpace.l)
            .background(CNColor.paper.ignoresSafeArea())
            .navigationTitle("공지 문구 수정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        store.meeting.customNotice = text == automatic ? nil : text
                        dismiss()
                    }
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("notice.save")
                }
            }
        }
        .presentationDetents([.large])
    }
}

struct AccountSheet: View {
    @Environment(CourtStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var account: BankAccount

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("은행", text: $account.bank).accessibilityIdentifier("account.bank")
                    TextField("계좌번호", text: $account.number)
                        .keyboardType(.numbersAndPunctuation)
                        .accessibilityIdentifier("account.number")
                    TextField("예금주", text: $account.holder).accessibilityIdentifier("account.holder")
                } footer: {
                    Text("이 기기 안에만 저장하고 어디에도 보내지 않아요. 정산 공지에만 들어가요.")
                }
            }
            .cnForm()
            .navigationTitle("총무 계좌")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        func trimmed(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
                        store.account = BankAccount(bank: trimmed(account.bank), number: trimmed(account.number), holder: trimmed(account.holder))
                        dismiss()
                    }
                    .accessibilityIdentifier("account.save")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
