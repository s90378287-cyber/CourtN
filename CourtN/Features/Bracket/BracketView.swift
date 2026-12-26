import SwiftUI
import UIKit

/// 탭 2: 대진표 — 옵션 → 자동 생성 → 손으로 고치기 · 점수 · 공유
struct BracketView: View {
    @Environment(CourtStore.self) private var store
    let openMeeting: () -> Void

    /// 맞바꾸려고 먼저 고른 자리
    @State private var picked: Seat?
    @State private var scoring: Match?
    @State private var showsShare = false
    @State private var asksRegenerate = false

    var body: some View {
        NavigationStack {
            ScrollView {
                if store.meeting.players.count < 4 {
                    CNEmptyState(
                        icon: "sportscourt", title: "선수가 4명부터 필요해요",
                        message: "지금은 \(store.meeting.players.count)명이에요. 오늘 모임에서 명단을 먼저 넣어 주세요.",
                        buttonTitle: "명단 넣으러 가기", action: openMeeting
                    )
                    .padding(CNSpace.l)
                } else {
                    LazyVStack(spacing: CNSpace.m) {
                        optionsCard
                        if let schedule = store.meeting.schedule { board(schedule) }
                    }
                    .padding(CNSpace.l)
                }
            }
            .cnTabScreen("대진표") {
                if let schedule = store.meeting.schedule, store.meeting.players.count >= 4 {
                    Button {
                        UIPasteboard.general.string = BracketText.make(meeting: store.meeting, schedule: schedule)
                        store.showToast("텍스트 대진표를 복사했어요")
                    } label: { Image(systemName: "doc.on.doc") }
                        .buttonStyle(CNHeaderButtonStyle())
                        .accessibilityLabel("텍스트 복사")
                        .accessibilityIdentifier("bracket.copy")
                    Button { showsShare = true } label: { Image(systemName: "square.and.arrow.up") }
                        .buttonStyle(CNHeaderButtonStyle())
                        .accessibilityLabel("이미지 공유")
                        .accessibilityIdentifier("bracket.share")
                }
            }
            .sheet(isPresented: $showsShare) { ShareBracketSheet() }
            .sheet(item: $scoring) { ScoreSheet(match: $0) }
            .confirmationDialog("대진표를 새로 만들까요?", isPresented: $asksRegenerate, titleVisibility: .visible) {
                Button("새로 만들기", role: .destructive, action: generate)
                Button("취소", role: .cancel) {}
            } message: {
                Text("적어 둔 경기 점수가 지워져요.")
            }
        }
    }

    // MARK: 옵션

    private var optionsCard: some View {
        @Bindable var store = store
        return CNCard(title: "매칭 방식") {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: CNSpace.s), GridItem(.flexible())], spacing: CNSpace.s) {
                ForEach(MatchMode.allCases, id: \.self) { modeButton($0) }
            }
            CNRow(title: "한 경기") {
                Menu {
                    ForEach(BracketOptions.minuteChoices, id: \.self) { minutes in
                        Button("\(minutes)분") { store.meeting.bracketOptions.minutesPerGame = minutes }
                    }
                } label: {
                    CNChip(text: "\(store.meeting.bracketOptions.minutesPerGame)분", icon: "clock", isOn: true, kind: .menu, isOutlined: true)
                }
                .cnSelected(true)
                .accessibilityIdentifier("bracket.minutes")
            }
            CNRow(title: "라운드") {
                CNStepper(
                    label: "\(store.meeting.roundCount)라운드",
                    canDecrease: store.meeting.roundCount > BracketOptions.roundRange.lowerBound,
                    canIncrease: store.meeting.roundCount < BracketOptions.roundRange.upperBound,
                    identifier: "bracket.rounds",
                    isOutlined: true
                ) { step in
                    let value = store.meeting.roundCount + step
                    // 총 시간으로 계산한 값과 같아지면 다시 자동으로
                    store.meeting.bracketOptions.manualRounds = value == store.meeting.suggestedRounds ? nil : value
                }
            }
            SkillOptionRow()
            Text("\(store.meeting.players.count)명 · 코트 \(store.meeting.courtCount)면 · \(Formats.duration(store.meeting.totalMinutes))")
                .font(CNFont.semi(13, .footnote))
                .foregroundStyle(CNColor.subtext)
            if needsGender {
                Text("성별이 미정인 선수가 있어요. 정해 주면 더 정확하게 짜요.").font(CNFont.semi(13, .footnote)).foregroundStyle(CNColor.clay)
            }
            Button {
                if store.meeting.schedule?.hasAnyScore == true { asksRegenerate = true } else { generate() }
            } label: {
                if store.isGenerating {
                    ProgressView()
                } else {
                    Label(store.meeting.schedule == nil ? "대진표 만들기" : "다시 섞기", systemImage: "shuffle")
                }
            }
            .buttonStyle(CNPrimaryButtonStyle())
            .disabled(store.isGenerating)
            .accessibilityIdentifier("bracket.generate")
        }
    }

    private var needsGender: Bool {
        [.mixed, .separated].contains(store.meeting.bracketOptions.mode) && store.meeting.players.contains { $0.gender == .unknown }
    }

    private func modeButton(_ mode: MatchMode) -> some View {
        let isOn = store.meeting.bracketOptions.mode == mode
        return Button { store.meeting.bracketOptions.mode = mode } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(mode.label).font(CNFont.extra(14, .subheadline))
                Text(mode == .balanced && !store.meeting.bracketOptions.usesSkill ? "NTRP를 꺼서 랜덤과 같아요" : mode.detail)
                    .font(CNFont.semi(12, .caption))
                    .foregroundStyle(isOn ? CNColor.sage : CNColor.subtext)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .padding(.horizontal, CNSpace.m)
            .foregroundStyle(isOn ? CNColor.onCourt : CNColor.text)
            .background(isOn ? CNColor.court : CNColor.surface, in: RoundedRectangle(cornerRadius: CNRadius.field))
            .overlay { if !isOn { RoundedRectangle(cornerRadius: CNRadius.field).strokeBorder(CNColor.border, lineWidth: 1) } }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("bracket.mode.\(mode.rawValue)")
    }

    private func generate() {
        picked = nil
        Task { await store.generateBracket() }
    }

    // MARK: 대진

    @ViewBuilder private func board(_ schedule: Schedule) -> some View {
        if store.meeting.isScheduleStale {
            Label("명단이 바뀌었어요. '다시 섞기'를 누르면 새 명단으로 짜요.", systemImage: "exclamationmark.triangle.fill")
                .font(CNFont.semi(13, .footnote))
                .foregroundStyle(CNColor.clay)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        ReportCard(report: BracketReport(schedule: schedule, players: store.meeting.players), mode: schedule.mode,
                   showsSkill: store.meeting.bracketOptions.usesSkill)
        Text(picked == nil ? "선수를 누르거나 끌어서 같은 라운드 안에서 자리를 바꿀 수 있어요." : "바꿀 상대를 눌러 주세요. 한 번 더 누르면 취소돼요.")
            .font(CNFont.semi(13, .footnote))
            .foregroundStyle(picked == nil ? CNColor.subtext : CNColor.teal)
            .frame(maxWidth: .infinity, alignment: .leading)
        ForEach(schedule.rounds) { round in
            RoundCard(
                round: round,
                time: BracketText.startTime(of: round, meeting: store.meeting, schedule: schedule),
                picked: picked,
                tap: { tap($0) },
                drop: { swap($0, $1) },
                score: { scoring = $0 }
            )
        }
        let records = ScoreSummary.records(schedule: schedule, players: store.meeting.players)
        if !records.isEmpty { ScoreSummaryCard(records: records) }
    }

    private func tap(_ seat: Seat) {
        guard let first = picked, first.round == seat.round else { picked = seat; return }
        if first != seat { swap(first, seat) }
        picked = nil
    }

    private func swap(_ a: Seat, _ b: Seat) {
        guard a.round == b.round else {
            store.showToast("같은 라운드 안에서만 바꿀 수 있어요")
            return
        }
        withAnimation(.snappy) { _ = store.meeting.schedule?.swapPlayers(a.player, b.player, inRound: a.round) }
        picked = nil
    }
}

/// 한 라운드 안의 한 선수 자리. 끌어 옮길 때는 글자로 바꿔 전달한다.
struct Seat: Equatable {
    let round: UUID
    let player: UUID

    var payload: String { "\(round.uuidString)|\(player.uuidString)" }

    init(round: UUID, player: UUID) {
        self.round = round
        self.player = player
    }

    init?(payload: String) {
        let parts = payload.split(separator: "|").compactMap { UUID(uuidString: String($0)) }
        guard parts.count == 2 else { return nil }
        self.init(round: parts[0], player: parts[1])
    }
}

private struct ReportCard: View {
    let report: BracketReport
    let mode: MatchMode
    let showsSkill: Bool

    var body: some View {
        CNCard {
            VStack(alignment: .leading, spacing: CNSpace.s) {
                line("연속 휴식", report.consecutiveRests == 0 ? "없음" : "\(report.consecutiveRests)번", good: report.consecutiveRests == 0)
                line("3경기 이상 연속", report.longStreakPlayers == 0 ? "없음" : "\(report.longStreakPlayers)명 (최대 \(report.longestStreak)경기)",
                     good: report.longStreakPlayers == 0)
                line("파트너 중복", report.repeatedPartners == 0 ? "없음" : "\(report.repeatedPartners)번", good: report.repeatedPartners == 0)
                if report.brokenPairs > 0 { line("떨어진 고정 페어", "\(report.brokenPairs)번", good: false) }
                if mode == .mixed || mode == .separated {
                    line("성별이 안 맞는 경기", report.genderMismatches == 0 ? "없음" : "\(report.genderMismatches)경기", good: report.genderMismatches == 0)
                }
                line("1인 경기 수", report.fewestGames == report.mostGames ? "\(report.mostGames)경기" : "\(report.fewestGames)~\(report.mostGames)경기",
                     good: report.mostGames - report.fewestGames <= 1)
                if showsSkill {
                    line("팀 실력 차", String(format: "평균 %.2f", report.averageSkillGap), good: mode != .balanced || report.averageSkillGap <= 0.5)
                }
            }
            if report.consecutiveRests > 0 || report.longStreaks > 0 {
                Text("코트 수에 비해 인원이 적거나 많으면 다 지킬 수 없어요. 코트 수를 줄이거나 라운드를 조절해 보세요.").font(CNFont.semi(12, .caption)).foregroundStyle(CNColor.subtext)
            }
        }
        .accessibilityIdentifier("bracket.report")
    }

    private func line(_ title: String, _ value: String, good: Bool) -> some View {
        HStack {
            Image(systemName: good ? "checkmark.circle.fill" : "info.circle.fill").foregroundStyle(good ? CNColor.teal : CNColor.clay)
            Text(title).foregroundStyle(CNColor.subtext)
            Spacer()
            Text(value).fontWeight(.semibold).foregroundStyle(CNColor.text)
        }
        .font(CNFont.semi(14, .subheadline))
        .accessibilityElement(children: .combine)
    }
}
