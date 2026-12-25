import Foundation
import Observation

/// 화면이 쓰는 유일한 저장소. 바뀔 때마다 기기 안 JSON 파일에 저장한다 (서버 · 로그인 없음).
@MainActor
@Observable
final class CourtStore {
    private(set) var data: AppData
    var alertMessage: String?
    var isSheetOpen = false
    private(set) var toast: Toast?
    private(set) var isGenerating = false
    /// 개인 지출에 직접 적었던 항목 (최근순)
    private(set) var recentExpenseLabels: [String]

    struct Toast: Equatable {
        let id = UUID()
        let text: String
    }

    @ObservationIgnored private let file: AppDataFile
    @ObservationIgnored private let recentLabels: RecentLabels
    @ObservationIgnored private var pendingSave: Task<Void, Never>?
    /// 저장 파일을 읽지도 옮기지도 못했으면 덮어쓰지 않게 저장을 막는다
    @ObservationIgnored private var canSave = true
    @ObservationIgnored private var hasUnsavedChanges = false

    init(file: AppDataFile, defaults: UserDefaults) {
        self.file = file
        let recent = RecentLabels(defaults: defaults)
        recentLabels = recent
        recentExpenseLabels = recent.all
        data = AppData()
        do {
            switch try file.load() {
            case .loaded(let saved): data = saved
            case .empty: break
            case .damaged(let kept):
                alertMessage = "저장된 기록을 읽지 못해 새로 시작해요. 원래 파일은 지우지 않고 '\(kept.lastPathComponent)'로 남겨 두었어요."
            }
        } catch {
            canSave = false
            alertMessage = "저장된 기록을 열 수 없어요. 기록을 지키려고 이번에는 저장하지 않아요. 앱을 다시 켜 주세요."
        }
    }

    // MARK: 읽기 · 쓰기

    var meeting: Meeting {
        get { data.current }
        set {
            guard newValue != data.current else { return }
            data.current = newValue
            changed()
        }
    }

    var account: BankAccount {
        get { data.account }
        set {
            guard newValue != data.account else { return }
            data.account = newValue
            changed()
        }
    }

    var limits: FeatureLimits { FeatureLimits.current }

    private func changed() {
        hasUnsavedChanges = true
        pendingSave?.cancel()
        pendingSave = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    func saveNow() {
        guard canSave, hasUnsavedChanges else { return }
        pendingSave?.cancel()
        do {
            try file.save(data)
            hasUnsavedChanges = false
        } catch {
            alertMessage = "저장하지 못했어요. 기기 저장 공간을 확인해 주세요."
        }
    }

    func showToast(_ text: String) {
        let new = Toast(text: text)
        toast = new
        Task {
            try? await Task.sleep(for: .seconds(LaunchOptions.toastSeconds))
            if toast == new { toast = nil }
        }
    }

    // MARK: 선수

    enum RosterChange { case merge, replace }

    /// 인원 제한을 넘으면 바꾸지 않고 false
    @discardableResult
    func apply(_ players: [Player], _ change: RosterChange) -> Bool {
        var updated = change == .replace ? [] : meeting.players
        updated.merge(players)
        guard limits.allowsPlayers(count: updated.count) else {
            alertMessage = "무료 버전은 \(FeatureLimits.freeMaxPlayers)명까지 넣을 수 있어요."
            return false
        }
        meeting.players = updated
        if change == .replace {
            meeting.schedule = nil
            meeting.paidPlayerIDs = []
            meeting.personalExpenses = []
        }
        return true
    }

    func update(_ player: Player) {
        guard let i = meeting.players.firstIndex(where: { $0.id == player.id }) else { return }
        var new = player
        new.partnerID = meeting.players[i].partnerID  // 페어는 setPair 로만
        meeting.players[i] = new
    }

    func setPair(_ id: UUID, with partner: UUID?) { meeting.players.setPair(id, with: partner) }

    func removePlayer(_ id: UUID) {
        meeting.players.removePlayer(id)
        meeting.paidPlayerIDs.remove(id)
        meeting.personalExpenses.removeAll { $0.playerID == id }
    }

    // MARK: 개인 지출

    /// 새 지출이면 더하고, 있던 지출이면 고친다. `typedLabel`: 직접 적은 항목이면 다음에 제안하게 기억한다.
    func saveExpense(_ expense: PersonalExpense, typedLabel: String?) {
        if let i = meeting.personalExpenses.firstIndex(where: { $0.id == expense.id }) {
            meeting.personalExpenses[i] = expense
        } else {
            meeting.personalExpenses.append(expense)
        }
        if let typedLabel {
            recentLabels.add(typedLabel)
            recentExpenseLabels = recentLabels.all
        }
    }

    // MARK: 대진표

    func generateBracket() async {
        guard !isGenerating else { return }
        isGenerating = true
        defer { isGenerating = false }
        let source = meeting
        let result = await Task.detached(priority: .userInitiated) {
            Result {
                try BracketGenerator.generate(
                    players: source.players, courts: source.courtCount, rounds: source.roundCount,
                    mode: source.bracketOptions.mode, minutesPerGame: source.bracketOptions.minutesPerGame,
                    usesSkill: source.bracketOptions.usesSkill
                )
            }
        }.value
        switch result {
        case .success(let schedule):
            // 만드는 동안 다른 모임으로 바뀌었으면 버린다
            if meeting.id == source.id { meeting.schedule = schedule }
        case .failure(let error):
            alertMessage = (error as? BracketError)?.message ?? "대진표를 만들지 못했어요."
        }
    }

    // MARK: 모임 보관함

    /// 같은 이름이 있으면 그 명단을 새 내용으로 바꾼다
    @discardableResult
    func saveRoster(named rawName: String) -> Bool {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !meeting.players.isEmpty else { return false }
        if let i = data.rosters.firstIndex(where: { $0.name == name }) {
            data.rosters[i].players = meeting.players
            data.rosters[i].courtName = meeting.courtName
            data.rosters[i].courtCount = meeting.courtCount
            data.rosters[i].updatedAt = Date()
        } else {
            guard limits.allowsSavingRoster(existingCount: data.rosters.count) else {
                alertMessage = "무료 버전은 모임을 \(FeatureLimits.freeMaxSavedRosters)개까지 저장할 수 있어요."
                return false
            }
            data.rosters.insert(
                SavedRoster(name: name, players: meeting.players, courtName: meeting.courtName, courtCount: meeting.courtCount), at: 0
            )
        }
        changed()
        showToast("'\(name)' 명단을 저장했어요")
        return true
    }

    func loadRoster(_ roster: SavedRoster, _ change: RosterChange) {
        guard apply(roster.players.copiedForNewMeeting(), change) else { return }
        if meeting.name.isEmpty { meeting.name = roster.name }
        if meeting.courtName.isEmpty {
            meeting.courtName = roster.courtName
            meeting.courtCount = roster.courtCount
        }
        showToast("'\(roster.name)' 명단을 불러왔어요")
    }

    func duplicateRoster(_ roster: SavedRoster) {
        guard limits.allowsSavingRoster(existingCount: data.rosters.count) else {
            alertMessage = "무료 버전은 모임을 \(FeatureLimits.freeMaxSavedRosters)개까지 저장할 수 있어요."
            return
        }
        var copy = roster
        copy.id = UUID()
        copy.updatedAt = Date()
        var number = 1
        repeat {
            copy.name = roster.name + " 복사본" + (number > 1 ? " \(number)" : "")
            number += 1
        } while data.rosters.contains { $0.name == copy.name }
        data.rosters.insert(copy, at: 0)
        changed()
    }

    func deleteRoster(_ id: UUID) {
        data.rosters.removeAll { $0.id == id }
        changed()
    }

    // MARK: 지난 모임

    /// 지금 모임을 지난 모임으로 옮기고 빈 모임을 연다
    func startNewMeeting() {
        archiveCurrent()
        let usesSkill = data.current.bracketOptions.usesSkill  // 모임마다 다시 끄지 않게 이어 간다
        data.current = Meeting()
        data.current.bracketOptions.usesSkill = usesSkill
        changed()
    }

    func openPastMeeting(_ id: UUID) {
        guard let past = data.history.first(where: { $0.id == id }) else { return }
        data.history.removeAll { $0.id == id }
        archiveCurrent()
        data.current = past
        changed()
    }

    func deletePastMeeting(_ id: UUID) {
        data.history.removeAll { $0.id == id }
        changed()
    }

    private func archiveCurrent() {
        guard data.current.hasContent else { return }
        data.history.insert(data.current, at: 0)
    }

    // MARK: 백업 · 초기화

    func backupFile() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(AppBrand.displayName)-백업.json")
        try AppDataFile.encode(data).write(to: url, options: .atomic)
        return url
    }

    func restore(from url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            data = try AppDataFile.decode(Data(contentsOf: url))
            changed()
            showToast("백업을 불러왔어요")
        } catch {
            alertMessage = "이 파일은 \(AppBrand.displayName) 백업이 아니거나 읽을 수 없어요. 지금 기록은 그대로예요."
        }
    }

    func resetAll() {
        data = AppData()
        recentLabels.clear()
        recentExpenseLabels = []
        changed()
        showToast("모두 지웠어요")
    }
}
