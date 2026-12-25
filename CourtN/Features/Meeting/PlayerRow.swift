import SwiftUI

/// 선수 카드 한 줄. 이름 줄을 누르면 고치기 시트가 열리고, 칩을 한 번 누르면 바로 바뀐다 (성별 · 게스트 = 토글, 실력 · 참석 · 페어 = 메뉴).
struct PlayerRow: View {
    @Environment(CourtStore.self) private var store
    let player: Player
    let edit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CNSpace.s) {
            HStack(spacing: 0) {
                Button(action: edit) {
                    HStack(spacing: CNSpace.xs) {
                        Text(player.name).font(.body.weight(.bold)).foregroundStyle(CNColor.text)
                        Image(systemName: "pencil").font(.caption).foregroundStyle(CNColor.subtext)
                    }
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(player.name) 고치기")
                .accessibilityIdentifier("player.\(player.name)")
                Button { store.removePlayer(player.id) } label: {
                    Image(systemName: "xmark").font(.footnote.weight(.semibold)).foregroundStyle(CNColor.subtext)
                        .frame(width: 44, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(player.name) 빼기")
            }
            // 옆으로 밀어야 보이는 칩이 없게, 다 안 들어가면 다음 줄로 넘긴다
            CNFlow {
                genderChip
                if store.meeting.bracketOptions.usesSkill { skillMenu }
                attendanceMenu
                pairMenu
                guestChip
            }
        }
    }

    private func change(_ edit: (inout Player) -> Void) {
        var copy = player
        edit(&copy)
        store.update(copy)
    }

    private var genderChip: some View {
        Button { change { $0.gender = $0.gender.next } } label: {
            CNChip(text: player.gender == .unknown ? "성별" : player.gender.label, isOn: player.gender != .unknown,
                   color: player.gender == .female ? CNColor.female : CNColor.male, isEmpty: player.gender == .unknown)
        }
        .buttonStyle(.plain)
        .cnSelected(player.gender != .unknown)
        .accessibilityLabel("성별 \(player.gender.label)")
        .accessibilityIdentifier("player.\(player.name).gender")
    }

    private var skillMenu: some View {
        Menu {
            Button("초 (2.0)") { change { $0.skill = Skill.beginner } }
            Button("중 (3.0)") { change { $0.skill = Skill.intermediate } }
            Button("상 (4.0)") { change { $0.skill = Skill.advanced } }
            Divider()
            ForEach(Skill.steps, id: \.self) { value in
                Button(Skill.label(value)) { change { $0.skill = value } }
            }
            Divider()
            Button("미정") { change { $0.skill = nil } }
        } label: {
            CNChip(text: player.skill == nil ? "실력" : Skill.label(player.skill), isOn: player.skill != nil,
                   kind: .menu, isEmpty: player.skill == nil)
        }
        .cnSelected(player.skill != nil)
        .accessibilityLabel("실력 \(Skill.label(player.skill))")
        .accessibilityIdentifier("player.\(player.name).skill")
    }

    private var guestChip: some View {
        Button { change { $0.isGuest.toggle() } } label: {
            CNChip(text: "게스트", isOn: player.isGuest, color: CNColor.warning, kind: .checkbox)
        }
        .buttonStyle(.plain)
        .cnSelected(player.isGuest)
        .accessibilityIdentifier("player.\(player.name).guest")
    }

    private var attendanceMenu: some View {
        Menu {
            Button("전체 참석") { change { $0.attendance = .full } }
            ForEach([AttendanceKind.late, .leaveEarly], id: \.self) { kind in
                Section(kind.label) {
                    ForEach(Attendance.partialPercents, id: \.self) { percent in
                        Button("\(kind.label) · \(percent)% 참석") { change { $0.attendance = Attendance(kind, percent: percent) } }
                    }
                }
            }
        } label: {
            CNChip(text: player.attendance.label, isOn: player.attendance.isPartial, color: CNColor.warning, kind: .menu)
        }
        .cnSelected(player.attendance.isPartial)
        .accessibilityLabel("참석 \(player.attendance.label)")
        .accessibilityIdentifier("player.\(player.name).attendance")
    }

    private var pairMenu: some View {
        let partner = player.partnerID.flatMap { store.meeting.players.player($0) }
        return Menu {
            if partner != nil {
                Button("페어 풀기", role: .destructive) { store.setPair(player.id, with: nil) }
                Divider()
            }
            ForEach(store.meeting.players.filter { $0.id != player.id }) { other in
                Button(other.name) { store.setPair(player.id, with: other.id) }
            }
        } label: {
            CNChip(text: partner?.name ?? "페어", icon: "link", isOn: partner != nil, kind: .menu, isEmpty: partner == nil)
        }
        .cnSelected(partner != nil)
        .accessibilityLabel(partner.map { "고정 페어 \($0.name)" } ?? "고정 페어 없음")
        .accessibilityIdentifier("player.\(player.name).pair")
    }
}
