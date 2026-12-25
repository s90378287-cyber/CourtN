import SwiftUI
import UIKit

/// 탭 3: 정산 — 차등 N빵 + 입금 체크 + 공지 고치기 · 복사
struct SettlementView: View {
    @Environment(CourtStore.self) private var store
    let openMeeting: () -> Void
    @State private var showsAccount = false
    @State private var editsNotice = false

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
                    VStack(spacing: CNSpace.l) {
                        TotalCard(result: result, unpaid: store.meeting.unpaidShares.count)
                        costCard
                        RulesCard()
                        noticeCard
                        PaymentCard(result: result)
                    }
                    .padding(CNSpace.l)
                }
            }
            .cnScreen()
            .navigationTitle("정산")
            .sheet(isPresented: $showsAccount) { AccountSheet(account: store.account) }
            .sheet(isPresented: $editsNotice) { NoticeEditSheet(text: noticeText) }
        }
    }

    private var costCard: some View {
        @Bindable var store = store
        return CNCard(title: "비용") {
            CNRow(title: "코트비") { CNWonField(value: $store.meeting.courtFee, identifier: "settle.courtFee") }
            CNRow(title: "캔볼비") { CNWonField(value: $store.meeting.ballFee, identifier: "settle.ballFee") }
            CNRow(title: "기타 비용") { CNWonField(value: $store.meeting.otherFee, identifier: "settle.otherFee") }
        }
    }

    private var noticeText: String { SettlementNotice.text(meeting: store.meeting, account: store.account) }

    private var noticeCard: some View {
        let text = noticeText
        let isEdited = store.meeting.customNotice != nil
        return CNCard {
            HStack {
                Text("정산 공지").font(.headline).foregroundStyle(CNColor.text)
                Spacer()
                Button { editsNotice = true } label: {
                    Label("문구 수정", systemImage: "pencil")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(CNColor.accent)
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
                .font(.subheadline)
                .foregroundStyle(CNColor.accent)
                .frame(minHeight: 40)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settle.account")
            Text(text)
                .font(.callout)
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
                    .font(.footnote)
                    .foregroundStyle(CNColor.subtext)
                    .accessibilityIdentifier("settle.noticeEdited")
            }
            Button {
                UIPasteboard.general.string = text
                store.showToast("정산 공지를 복사했어요")
            } label: { Label("공지 복사", systemImage: "doc.on.doc.fill") }
                .buttonStyle(CNPrimaryButtonStyle())
                .disabled(store.meeting.totalCost == 0 && !isEdited)
                .accessibilityIdentifier("settle.copy")
            if store.meeting.totalCost == 0, !isEdited {
                Text("비용을 넣으면 복사할 수 있어요.").font(.footnote).foregroundStyle(CNColor.subtext)
            }
        }
    }
}

private struct TotalCard: View {
    let result: Settlement
    let unpaid: Int

    var body: some View {
        VStack(alignment: .leading, spacing: CNSpace.s) {
            HStack {
                Text("1인 금액").font(.subheadline).opacity(0.85)
                Spacer()
                Text(badge)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(CNColor.onBall)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(CNColor.ball, in: Capsule())
                    .accessibilityIdentifier("settle.unpaid")
            }
            Text(result.baseAmount.map(Formats.won) ?? "차등 금액")
                .font(.system(size: 38, weight: .heavy).monospacedDigit())
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .accessibilityIdentifier("settle.base")
            Text("총 \(Formats.won(result.total)) · \(result.shares.count)명")
                .font(.subheadline)
                .opacity(0.85)
            if result.surplus > 0 {
                Text("올림해서 \(Formats.won(result.surplus))이 남아요 (걷는 돈 \(Formats.won(result.collected)))").font(.footnote).opacity(0.85)
            } else if result.surplus < 0 {
                Text("할인이 너무 커서 \(Formats.won(-result.surplus))이 모자라요").font(.footnote.weight(.bold)).foregroundStyle(CNColor.ball)
            }
        }
        .foregroundStyle(.white)
        .padding(CNSpace.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CNColor.court, in: RoundedRectangle(cornerRadius: CNRadius.card))
    }

    private var badge: String {
        if result.total == 0 { return "비용 입력 전" }
        return unpaid == 0 ? "모두 입금" : "미입금 \(unpaid)명"
    }
}

/// 올림 · 게스트 추가금 · 지각/조퇴 할인
private struct RulesCard: View {
    @Environment(CourtStore.self) private var store

    private enum DiscountKind: Hashable { case attendance, percent, amount }

    var body: some View {
        @Bindable var store = store
        CNCard(title: "나누는 방법") {
            Text("올림 단위").font(.subheadline).foregroundStyle(CNColor.subtext)
            CNChoiceRow(options: RoundingUnit.allCases.map { ($0, $0.label) }, selection: $store.meeting.settlement.rounding, identifier: "settle.rounding")
            Divider()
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
            Text("게스트가 더 내는 만큼 회원이 덜 내요.").font(.caption).foregroundStyle(CNColor.subtext)
            Divider()
            Text("지각 · 조퇴 할인").font(.subheadline).foregroundStyle(CNColor.subtext)
            CNChoiceRow(
                options: [(DiscountKind.attendance, "참석 비율"), (.percent, "% 할인"), (.amount, "금액 할인")],
                selection: discountKind, identifier: "settle.discount"
            )
            switch store.meeting.settlement.partialDiscount {
            case .byAttendance:
                Text("선수마다 정한 참석 비율만큼만 내요. (50% 참석 → 절반)").font(.caption).foregroundStyle(CNColor.subtext)
            case .percent(let value):
                CNRow(title: "모두 똑같이") {
                    CNStepper(label: "\(value)%", canDecrease: value > 10, canIncrease: value < 100, identifier: "settle.percent") {
                        store.meeting.settlement.partialDiscount = .percent(value + $0 * 10)
                    }
                }
            case .amount(let value):
                CNRow(title: "1인당 빼 주는 돈") {
                    CNWonField(value: Binding(
                        get: { value }, set: { store.meeting.settlement.partialDiscount = .amount($0) }
                    ), identifier: "settle.discountAmount")
                }
            }
        }
    }

    private var discountKind: Binding<DiscountKind> {
        Binding(
            get: {
                switch store.meeting.settlement.partialDiscount {
                case .byAttendance: .attendance
                case .percent: .percent
                case .amount: .amount
                }
            },
            set: { kind in
                store.meeting.settlement.partialDiscount = switch kind {
                case .attendance: .byAttendance
                case .percent: .percent(50)
                case .amount: .amount(5_000)
                }
            }
        )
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
                            .font(.title3)
                            .foregroundStyle(isPaid ? CNColor.accent : CNColor.subtext)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(share.name).font(.body.weight(.semibold)).foregroundStyle(CNColor.text)
                            if share.isGuest || share.attendance.isPartial {
                                Text([share.isGuest ? "게스트" : nil, share.attendance.isPartial ? share.attendance.label : nil]
                                    .compactMap { $0 }.joined(separator: " · "))
                                    .font(.caption)
                                    .foregroundStyle(CNColor.warning)
                            }
                        }
                        Spacer()
                        Text(Formats.won(share.amount))
                            .font(.body.weight(.semibold).monospacedDigit())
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
                    .font(.body)
                    .foregroundStyle(CNColor.text)
                    .padding(CNSpace.s)
                    .background(CNColor.field, in: RoundedRectangle(cornerRadius: CNRadius.field))
                    .accessibilityIdentifier("notice.text")
                Button { text = automatic } label: { Label("원래대로", systemImage: "arrow.counterclockwise") }
                    .buttonStyle(CNSecondaryButtonStyle())
                    .disabled(text == automatic)
                    .accessibilityIdentifier("notice.reset")
                Text("'원래대로'를 누르면 지금 비용 · 인원 · 계좌로 만든 문구로 돌아가요.")
                    .font(.footnote)
                    .foregroundStyle(CNColor.subtext)
            }
            .padding(CNSpace.l)
            .background(CNColor.background.ignoresSafeArea())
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
