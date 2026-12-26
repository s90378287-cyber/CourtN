import SwiftUI
import UIKit

/// 공유 이미지 한 장 (1080 × 1920 또는 1080 × 1080). 다크 모드와 상관없이 늘 같은 색으로 그린다.
struct BracketShareImage: View {
    let meeting: Meeting
    let schedule: Schedule
    let format: ShareFormat
    let page: Int
    let showsWatermark: Bool

    private var layout: SharePageLayout {
        SharePageLayout(format: format, roundCount: schedule.rounds.count, courts: schedule.rounds.map(\.matches.count).max() ?? 1)
    }

    private let ink = Color(hex: 0x16241F)
    private let court = Color(hex: 0x123B36)
    private let cream = Color(hex: 0xF5F0E1)
    private let sage = Color(hex: 0xA9CDB8)
    private let teal = Color(hex: 0x3E8E7E)
    private let muted = Color(hex: 0x5E6E66)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .frame(height: SharePageLayout.headerHeight, alignment: .topLeading)
            VStack(alignment: .leading, spacing: SharePageLayout.roundSpacing) {
                ForEach(schedule.rounds[layout.pages[page]]) { roundBlock($0) }
            }
            Spacer(minLength: 0)
            footer.frame(height: SharePageLayout.footerHeight, alignment: .bottom)
        }
        .padding(SharePageLayout.margin)
        .frame(width: format.width, height: format.height, alignment: .top)
        .background(Color(hex: 0xF5F4F0))
        .environment(\.colorScheme, .light)
        .environment(\.dynamicTypeSize, .large)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 24) {
            VStack(alignment: .leading, spacing: 10) {
                Text(meeting.displayName)
                    .font(.system(size: 58, weight: .heavy))
                    .foregroundStyle(cream)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(subtitle)
                    .font(.system(size: 30, weight: .medium))
                    .foregroundStyle(cream.opacity(0.85))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            Spacer(minLength: 0)
            Circle()
                .fill(sage)
                .overlay { BallSeam().stroke(cream, lineWidth: 6).clipShape(Circle()) }
                .frame(width: 92, height: 92)
        }
        .padding(.horizontal, 36)
        .frame(maxWidth: .infinity)
        .frame(height: SharePageLayout.headerHeight - 30)
        .background(court, in: RoundedRectangle(cornerRadius: 32))
    }

    private var subtitle: String {
        var parts = ["\(Formats.day(meeting.date)) \(Formats.time(meeting.date))"]
        if !meeting.courtName.isEmpty { parts.append(meeting.courtName) }
        if layout.pages.count > 1 { parts.append("\(page + 1)/\(layout.pages.count)") }
        return parts.joined(separator: " · ")
    }

    private func roundBlock(_ round: Round) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                Text("\(round.number)R").font(.system(size: 28, weight: .heavy)).foregroundStyle(court)
                Text(BracketText.startTime(of: round, meeting: meeting, schedule: schedule))
                    .font(.system(size: 25, weight: .medium).monospacedDigit())
                    .foregroundStyle(muted)
                Spacer(minLength: 20)
                if !round.resting.isEmpty {
                    Text("휴식 " + round.resting.map(name).joined(separator: ", "))
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                }
            }
            .frame(height: SharePageLayout.roundHeaderHeight)
            let columns = layout.columns
            VStack(spacing: SharePageLayout.cellSpacing) {
                ForEach(Array(stride(from: 0, to: round.matches.count, by: columns)), id: \.self) { start in
                    HStack(spacing: SharePageLayout.cellSpacing) {
                        ForEach(0..<columns, id: \.self) { offset in
                            if start + offset < round.matches.count {
                                cell(round.matches[start + offset])
                            } else {
                                Color.clear.frame(height: layout.cellHeight)
                            }
                        }
                    }
                }
            }
        }
    }

    private func cell(_ match: Match) -> some View {
        // 칸 높이에 맞춰 글자 크기를 정한다 (두 사람 이름이 두 줄)
        let size = min(40, layout.cellHeight * (layout.columns == 3 ? 0.23 : 0.27))
        return HStack(spacing: 8) {
            team(match.teamA, size: size, won: match.hasScore && match.scoreA! > match.scoreB!)
            VStack(spacing: 4) {
                Text(Formats.court(match.court)).font(.system(size: 19, weight: .bold)).foregroundStyle(teal)
                Text(match.hasScore ? "\(match.scoreA!):\(match.scoreB!)" : "VS")
                    .font(.system(size: match.hasScore ? size * 0.9 : 22, weight: .heavy).monospacedDigit())
                    .foregroundStyle(match.hasScore ? ink : muted)
            }
            .fixedSize()
            team(match.teamB, size: size, won: match.hasScore && match.scoreB! > match.scoreA!)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
        .frame(height: layout.cellHeight)
        .background(.white, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Color(hex: 0xE4E3DC), lineWidth: 2))
    }

    private func team(_ ids: [UUID], size: Double, won: Bool) -> some View {
        VStack(spacing: size * 0.18) {
            ForEach(ids, id: \.self) { id in
                (Text(name(id)).font(.system(size: size, weight: .bold)).foregroundStyle(ink)
                    + Text(skillSuffix(id)).font(.system(size: size * 0.55, weight: .medium)).foregroundStyle(muted))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(won ? sage.opacity(0.5) : .clear, in: RoundedRectangle(cornerRadius: 14))
    }

    private var footer: some View {
        HStack {
            Spacer()
            if showsWatermark {
                Text(AppBrand.displayName).font(.system(size: 22, weight: .semibold)).foregroundStyle(muted.opacity(0.75))
            }
            Spacer()
        }
    }

    private func name(_ id: UUID) -> String { meeting.players.player(id)?.name ?? "빠진 선수" }

    /// NTRP 를 쓸 때만 이름 옆에 작은 숫자
    private func skillSuffix(_ id: UUID) -> String {
        guard meeting.bracketOptions.usesSkill, let skill = meeting.players.player(id)?.skill else { return "" }
        return " " + Skill.label(skill)
    }

    // MARK: 그림으로 만들기

    @MainActor
    static func render(meeting: Meeting, schedule: Schedule, format: ShareFormat, showsWatermark: Bool) -> [UIImage] {
        let courts = schedule.rounds.map(\.matches.count).max() ?? 1
        let pages = SharePageLayout(format: format, roundCount: schedule.rounds.count, courts: courts).pages.count
        return (0..<pages).compactMap { page in
            let renderer = ImageRenderer(content: BracketShareImage(
                meeting: meeting, schedule: schedule, format: format, page: page, showsWatermark: showsWatermark
            ))
            renderer.scale = 1
            renderer.isOpaque = true
            return renderer.uiImage
        }
    }
}

/// 테니스공 솔기
private struct BallSeam: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let r = rect.width * 0.62
        path.addEllipse(in: CGRect(x: rect.minX - r * 1.35, y: rect.midY - r, width: r * 2, height: r * 2))
        path.addEllipse(in: CGRect(x: rect.maxX - r * 0.65, y: rect.midY - r, width: r * 2, height: r * 2))
        return path
    }
}
