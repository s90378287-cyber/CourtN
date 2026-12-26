import SwiftUI

struct RoundCard: View {
    let round: Round
    let time: String
    let picked: Seat?
    let tap: (Seat) -> Void
    let drop: (Seat, Seat) -> Void
    let score: (Match) -> Void

    var body: some View {
        CNCard {
            HStack {
                Text("\(round.number)라운드").font(CNFont.extra(15, .headline)).foregroundStyle(CNColor.text)
                Text(time).font(CNFont.semi(14, .subheadline).monospacedDigit()).foregroundStyle(CNColor.subtext)
            }
            if round.matches.isEmpty {
                Text("코트에 있는 선수가 4명이 안 돼서 이 시간은 비워 두었어요.").font(CNFont.semi(14, .subheadline)).foregroundStyle(CNColor.subtext)
            }
            ForEach(round.matches) { match in court(match) }
            if !round.resting.isEmpty { bench("휴식", round.resting) }
        }
    }

    private func court(_ match: Match) -> some View {
        VStack(spacing: CNSpace.s) {
            HStack {
                Text(Formats.court(match.court)).font(CNFont.extra(13, .footnote)).foregroundStyle(CNColor.teal)
                Spacer()
                Button { score(match) } label: {
                    CNChip(text: match.hasScore ? "\(match.scoreA!) : \(match.scoreB!)" : "점수 입력", icon: "pencil", isOn: match.hasScore)
                }
                .buttonStyle(.plain)
                .cnSelected(match.hasScore)
                .accessibilityIdentifier("score.\(round.number).\(match.court)")
            }
            HStack(spacing: CNSpace.s) {
                team(match.teamA)
                Text("vs").font(CNFont.extra(13, .footnote)).foregroundStyle(CNColor.subtext)
                team(match.teamB)
            }
        }
        .padding(CNSpace.m)
        .background(CNColor.field, in: RoundedRectangle(cornerRadius: CNRadius.field))
    }

    private func team(_ ids: [UUID]) -> some View {
        VStack(spacing: 6) {
            ForEach(ids, id: \.self) { SeatView(seat: Seat(round: round.id, player: $0), number: round.number, picked: picked, tap: tap, drop: drop) }
        }
        .frame(maxWidth: .infinity)
    }

    private func bench(_ title: String, _ ids: [UUID]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(CNFont.semi(13, .footnote)).foregroundStyle(CNColor.subtext)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 6)], alignment: .leading, spacing: 6) {
                ForEach(ids, id: \.self) { SeatView(seat: Seat(round: round.id, player: $0), number: round.number, picked: picked, tap: tap, drop: drop) }
            }
        }
    }
}

/// 누르거나 끌어서 맞바꾸는 선수 이름표
private struct SeatView: View {
    @Environment(CourtStore.self) private var store
    let seat: Seat
    let number: Int
    let picked: Seat?
    let tap: (Seat) -> Void
    let drop: (Seat, Seat) -> Void
    @State private var isTargeted = false

    var body: some View {
        let player = store.meeting.players.player(seat.player)
        let isPicked = picked == seat
        Button { tap(seat) } label: {
            HStack(spacing: CNSpace.xs) {
                Text(player?.name ?? "빠진 선수")
                    .font(CNFont.extra(14, .subheadline))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if store.meeting.bracketOptions.usesSkill, let skill = player?.skill {
                    Text(Skill.label(skill)).font(CNFont.semi(11, .caption2).monospacedDigit()).foregroundStyle(isPicked ? CNColor.onCourt : CNColor.subtext)
                }
            }
            .foregroundStyle(isPicked ? CNColor.onCourt : CNColor.text)
            .padding(.horizontal, CNSpace.s)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(isPicked ? CNColor.court : CNColor.surface, in: RoundedRectangle(cornerRadius: CNRadius.chip))
            .overlay(RoundedRectangle(cornerRadius: CNRadius.chip).strokeBorder(isTargeted ? CNColor.court : CNColor.border, lineWidth: isTargeted ? 2 : 1))
        }
        .buttonStyle(.plain)
        .draggable(seat.payload)
        .dropDestination(for: String.self) { items, _ in
            guard let from = items.first.flatMap(Seat.init(payload:)), from != seat else { return false }
            drop(from, seat)
            return true
        } isTargeted: { isTargeted = $0 }
        .accessibilityAddTraits(isPicked ? .isSelected : [])
        .accessibilityIdentifier("seat.\(number).\(player?.name ?? "")")
    }
}
