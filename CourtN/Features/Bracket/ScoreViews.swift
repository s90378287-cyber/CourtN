import SwiftUI

struct ScoreSheet: View {
    @Environment(CourtStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let match: Match
    @State private var a: Int
    @State private var b: Int

    init(match: Match) {
        self.match = match
        _a = State(initialValue: match.scoreA ?? 0)
        _b = State(initialValue: match.scoreB ?? 0)
    }

    var body: some View {
        VStack(spacing: CNSpace.l) {
            Text("\(Formats.court(match.court)) 점수").font(CNFont.extra(15, .headline)).foregroundStyle(CNColor.text)
            HStack(alignment: .top, spacing: CNSpace.l) {
                side(match.teamA, value: $a, identifier: "scoreA")
                Text(":").font(.largeTitle.bold()).foregroundStyle(CNColor.subtext).padding(.top, 44)
                side(match.teamB, value: $b, identifier: "scoreB")
            }
            Button("저장") {
                store.meeting.schedule?.setScore(a, b, matchID: match.id)
                dismiss()
            }
            .buttonStyle(CNPrimaryButtonStyle())
            .accessibilityIdentifier("score.save")
            if match.hasScore {
                Button("점수 지우기", role: .destructive) {
                    store.meeting.schedule?.setScore(nil, nil, matchID: match.id)
                    dismiss()
                }
                .font(CNFont.semi(14, .subheadline))
            }
        }
        .padding(CNSpace.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CNColor.paper)
        .presentationDetents([.height(340)])
        .presentationDragIndicator(.visible)
    }

    private func side(_ ids: [UUID], value: Binding<Int>, identifier: String) -> some View {
        VStack(spacing: CNSpace.m) {
            Text(ids.map { store.meeting.players.player($0)?.name ?? "빠진 선수" }.joined(separator: " · "))
                .font(CNFont.semi(14, .subheadline))
                .foregroundStyle(CNColor.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("\(value.wrappedValue)").font(.system(size: 48, weight: .bold).monospacedDigit()).foregroundStyle(CNColor.court)
            HStack(spacing: CNSpace.s) {
                button("minus", identifier) { value.wrappedValue = max(0, value.wrappedValue - 1) }
                button("plus", identifier) { value.wrappedValue = min(99, value.wrappedValue + 1) }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func button(_ symbol: String, _ identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(CNFont.extra(15, .headline)).frame(width: 52, height: 44)
                .background(CNColor.field, in: RoundedRectangle(cornerRadius: CNRadius.chip))
        }
        .buttonStyle(.plain)
        .foregroundStyle(CNColor.court)
        .accessibilityLabel(symbol == "plus" ? "한 게임 더하기" : "한 게임 빼기")
        .accessibilityIdentifier("\(identifier).\(symbol)")
    }
}

struct ScoreSummaryCard: View {
    @Environment(CourtStore.self) private var store
    let records: [PlayerRecord]

    var body: some View {
        CNCard(title: "오늘의 결과") {
            ForEach(Array(records.enumerated()), id: \.element.id) { index, record in
                HStack(spacing: CNSpace.m) {
                    Text("\(index + 1)").font(CNFont.semi(14, .subheadline).monospacedDigit()).foregroundStyle(CNColor.subtext).frame(width: 22)
                    Text(store.meeting.players.player(record.id)?.name ?? "").font(CNFont.semi(14, .subheadline)).foregroundStyle(CNColor.text)
                    Spacer()
                    Text(record.recordLabel).font(CNFont.semi(14, .subheadline).monospacedDigit()).foregroundStyle(CNColor.text)
                    Text(record.differenceLabel)
                        .font(CNFont.extra(14, .subheadline).monospacedDigit())
                        .foregroundStyle(record.difference < 0 ? CNColor.subtext : CNColor.court)
                        .frame(width: 40, alignment: .trailing)
                }
                .accessibilityElement(children: .combine)
            }
            Text("오른쪽 숫자는 얻은 게임 − 잃은 게임이에요.").font(CNFont.semi(12, .caption)).foregroundStyle(CNColor.subtext)
        }
        .accessibilityIdentifier("bracket.summary")
    }
}
