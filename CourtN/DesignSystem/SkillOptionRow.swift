import SwiftUI

/// "NTRP(실력 등급) 사용" 토글 + (?) 가이드. 오늘 모임 · 대진표 두 화면이 같은 설정을 쓴다.
struct SkillOptionRow: View {
    @Environment(CourtStore.self) private var store
    @State private var showsGuide = false

    var body: some View {
        @Bindable var store = store
        HStack(spacing: CNSpace.xs) {
            Text("NTRP(실력 등급) 사용")
                .font(CNFont.semi(14, .subheadline))
                .foregroundStyle(CNColor.subtext)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Button { showsGuide = true } label: {
                Image(systemName: "questionmark.circle")
                    .font(CNFont.semi(15, .body))
                    .foregroundStyle(CNColor.court)
                    .frame(width: 44, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("NTRP 가이드")
            .accessibilityIdentifier("skill.guide")
            Spacer(minLength: 0)
            Toggle("NTRP(실력 등급) 사용", isOn: $store.meeting.bracketOptions.usesSkill)
                .labelsHidden()
                .tint(CNColor.court)
                .accessibilityIdentifier("skill.toggle")
        }
        .frame(minHeight: 40)
        .sheet(isPresented: $showsGuide) { NTRPGuideSheet() }
    }
}

struct NTRPGuideSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(NTRPGuide.levels) { level in
                        if level != NTRPGuide.levels.first { Divider() }
                        HStack(alignment: .top, spacing: CNSpace.m) {
                            Text(level.score)
                                .font(CNFont.extra(18, .title3).monospacedDigit())
                                .foregroundStyle(CNColor.court)
                                .frame(width: 54, alignment: .leading)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(level.tier).font(CNFont.extra(14, .subheadline)).foregroundStyle(CNColor.text)
                                Text(level.summary)
                                    .font(CNFont.semi(14, .subheadline))
                                    .foregroundStyle(CNColor.subtext)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 10)
                        .accessibilityElement(children: .combine)
                    }
                    Text("쉽게 풀어 쓴 참고용 기준이에요. 애매하면 낮은 쪽을 고르고, 명단에 초 · 중 · 상으로 적으면 2.0 · 3.0 · 4.0으로 읽어요.")
                        .font(CNFont.semi(13, .footnote))
                        .foregroundStyle(CNColor.subtext)
                        .padding(.top, CNSpace.m)
                }
                .padding(CNSpace.l)
            }
            .background(CNColor.paper.ignoresSafeArea())
            .navigationTitle("NTRP 가이드")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("닫기") { dismiss() }.accessibilityIdentifier("guide.close") }
            }
        }
        .presentationDetents([.large])
    }
}
