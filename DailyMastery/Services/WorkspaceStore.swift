import Foundation
import SwiftUI

@MainActor
final class WorkspaceStore: ObservableObject {
    @Published var data: AppWorkspaceData = AppWorkspaceData()
    @Published var isFolderLinked: Bool = false
    @Published var syncedFolderName: String?
    @Published var lastSyncStatus: String = "Saved on iPhone (Link iCloud folder to sync with Mac)"

    private let localDataKey = "DailyMastery.HabitWorkspaceData.v4"
    private let folderBookmarkKey = "DailyMastery.FolderBookmark.v1"
    private let syncFileName = "habits-sync.json"

    init() {
        loadLocalState()
        if data.habits.isEmpty {
            data.habits = DefaultHabits.makeInitialHabits()
            saveLocalState()
        }
        restoreFolderBookmarkAndPull()
    }

    func habit(withId id: UUID) -> Habit? {
        data.habits.first(where: { $0.id == id })
    }

    // MARK: - Habit Check-Ins (Primary Action — No Plan Needed!)

    func isCheckedIn(_ habit: Habit, on date: Date = Date()) -> Bool {
        let stamp = Self.dayStamp(date)
        return habit.checkInDates.contains(stamp)
    }

    func toggleCheckIn(habitId: UUID, on date: Date = Date()) {
        guard let idx = data.habits.firstIndex(where: { $0.id == habitId }) else { return }
        let stamp = Self.dayStamp(date)
        if let existing = data.habits[idx].checkInDates.firstIndex(of: stamp) {
            data.habits[idx].checkInDates.remove(at: existing)
        } else {
            data.habits[idx].checkInDates.append(stamp)
            data.habits[idx].checkInDates.sort()
        }
        saveAndSync()
    }

    func ensureCheckedIn(habitId: UUID, on date: Date) {
        guard let idx = data.habits.firstIndex(where: { $0.id == habitId }) else { return }
        let stamp = Self.dayStamp(date)
        if !data.habits[idx].checkInDates.contains(stamp) {
            data.habits[idx].checkInDates.append(stamp)
            data.habits[idx].checkInDates.sort()
        }
    }

    func streak(for habit: Habit) -> Int {
        Self.computeStreak(from: Set(habit.checkInDates))
    }

    func completedDaysThisMonth(for habit: Habit, monthDate: Date = Date()) -> Int {
        let cal = Calendar.current
        guard let interval = cal.dateInterval(of: .month, for: monthDate) else { return 0 }
        let stamps = Set(habit.checkInDates)
        var count = 0
        var cursor = interval.start
        while cursor < interval.end {
            if stamps.contains(Self.dayStamp(cursor)) { count += 1 }
            guard let next = cal.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }
        return count
    }

    // MARK: - Habit CRUD

    @discardableResult
    func addHabit(name: String, tagline: String, iconName: String, themeColor: HabitThemeColor) -> UUID {
        let habit = Habit(name: name, tagline: tagline, iconName: iconName, themeColor: themeColor)
        data.habits.append(habit)
        saveAndSync()
        return habit.id
    }

    func updateHabit(id: UUID, name: String, tagline: String, iconName: String, themeColor: HabitThemeColor) {
        guard let idx = data.habits.firstIndex(where: { $0.id == id }) else { return }
        data.habits[idx].name = name
        data.habits[idx].tagline = tagline
        data.habits[idx].iconName = iconName
        data.habits[idx].themeColor = themeColor
        saveAndSync()
    }

    func deleteHabit(id: UUID) {
        data.habits.removeAll { $0.id == id }
        saveAndSync()
    }

    // MARK: - Optional Goals & Steps CRUD (Inside Any Habit)

    func addGoal(to habitId: UUID, title: String, subtitle: String, targetDate: Date?, initialSteps: [GoalStep]) {
        guard let hIdx = data.habits.firstIndex(where: { $0.id == habitId }) else { return }
        let goal = Goal(title: title, subtitle: subtitle, targetDate: targetDate, steps: initialSteps)
        data.habits[hIdx].goals.insert(goal, at: 0)
        saveAndSync()
    }

    func updateGoal(habitId: UUID, goalId: UUID, title: String, subtitle: String, targetDate: Date?) {
        guard let hIdx = data.habits.firstIndex(where: { $0.id == habitId }),
              let gIdx = data.habits[hIdx].goals.firstIndex(where: { $0.id == goalId }) else { return }
        data.habits[hIdx].goals[gIdx].title = title
        data.habits[hIdx].goals[gIdx].subtitle = subtitle
        data.habits[hIdx].goals[gIdx].targetDate = targetDate
        saveAndSync()
    }

    func toggleGoalArchive(habitId: UUID, goalId: UUID) {
        guard let hIdx = data.habits.firstIndex(where: { $0.id == habitId }),
              let gIdx = data.habits[hIdx].goals.firstIndex(where: { $0.id == goalId }) else { return }
        data.habits[hIdx].goals[gIdx].isArchived.toggle()
        saveAndSync()
    }

    func deleteGoal(habitId: UUID, goalId: UUID) {
        guard let hIdx = data.habits.firstIndex(where: { $0.id == habitId }) else { return }
        data.habits[hIdx].goals.removeAll { $0.id == goalId }
        saveAndSync()
    }

    func addStep(habitId: UUID, goalId: UUID, title: String) {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty,
              let hIdx = data.habits.firstIndex(where: { $0.id == habitId }),
              let gIdx = data.habits[hIdx].goals.firstIndex(where: { $0.id == goalId }) else { return }
        data.habits[hIdx].goals[gIdx].steps.append(GoalStep(title: clean))
        saveAndSync()
    }

    func toggleStep(habitId: UUID, goalId: UUID, stepId: UUID) {
        guard let hIdx = data.habits.firstIndex(where: { $0.id == habitId }),
              let gIdx = data.habits[hIdx].goals.firstIndex(where: { $0.id == goalId }),
              let sIdx = data.habits[hIdx].goals[gIdx].steps.firstIndex(where: { $0.id == stepId }) else { return }
        let nowDone = !data.habits[hIdx].goals[gIdx].steps[sIdx].isCompleted
        data.habits[hIdx].goals[gIdx].steps[sIdx].isCompleted = nowDone
        data.habits[hIdx].goals[gIdx].steps[sIdx].completedAt = nowDone ? Date() : nil
        if nowDone {
            // Checking off a goal step also counts as checking into that habit today!
            ensureCheckedIn(habitId: habitId, on: Date())
        }
        saveAndSync()
    }

    func deleteStep(habitId: UUID, goalId: UUID, stepId: UUID) {
        guard let hIdx = data.habits.firstIndex(where: { $0.id == habitId }),
              let gIdx = data.habits[hIdx].goals.firstIndex(where: { $0.id == goalId }) else { return }
        data.habits[hIdx].goals[gIdx].steps.removeAll { $0.id == stepId }
        saveAndSync()
    }

    // MARK: - Progress Journal & Media

    var localMediaDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("ProgressMedia", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func addProgressEntry(
        habit: Habit,
        goal: Goal?,
        stepTitle: String?,
        date: Date,
        durationMinutes: Int?,
        note: String,
        alsoCheckInHabit: Bool,
        attachmentKind: AttachmentKind?,
        attachmentData: Data?,
        fileExtension: String?
    ) {
        var savedFileName: String?
        if let attachmentData, let ext = fileExtension {
            let cleanExt = ext.trimmingCharacters(in: CharacterSet(charactersIn: "."))
            let fileName = "log-\(Int(Date().timeIntervalSince1970))-\(UUID().uuidString.prefix(5)).\(cleanExt)"
            let localURL = localMediaDirectory.appendingPathComponent(fileName)
            try? attachmentData.write(to: localURL, options: .atomic)

            withLinkedFolder { folderURL in
                let mediaDir = folderURL.appendingPathComponent("media", isDirectory: true)
                try? FileManager.default.createDirectory(at: mediaDir, withIntermediateDirectories: true)
                try? attachmentData.write(to: mediaDir.appendingPathComponent(fileName), options: .atomic)
            }
            savedFileName = fileName
        }

        if alsoCheckInHabit {
            ensureCheckedIn(habitId: habit.id, on: date)
        }

        let entry = ProgressEntry(
            habitId: habit.id,
            habitName: habit.name,
            habitTheme: habit.themeColor,
            goalId: goal?.id,
            goalTitle: goal?.title,
            stepTitle: stepTitle,
            date: date,
            durationMinutes: durationMinutes,
            note: note,
            attachmentKind: attachmentKind,
            attachmentFileName: savedFileName
        )
        data.progressEntries.insert(entry, at: 0)
        data.progressEntries.sort { $0.date > $1.date }
        saveAndSync()
    }

    func deleteProgressEntry(_ entry: ProgressEntry) {
        data.progressEntries.removeAll { $0.id == entry.id }
        if let fileName = entry.attachmentFileName {
            try? FileManager.default.removeItem(at: localMediaDirectory.appendingPathComponent(fileName))
        }
        saveAndSync()
    }

    func resolveMediaURL(fileName: String) -> URL {
        let localURL = localMediaDirectory.appendingPathComponent(fileName)
        if FileManager.default.fileExists(atPath: localURL.path) {
            return localURL
        }
        withLinkedFolder { folderURL in
            let remoteURL = folderURL.appendingPathComponent("media", isDirectory: true).appendingPathComponent(fileName)
            if FileManager.default.fileExists(atPath: remoteURL.path) {
                try? FileManager.default.copyItem(at: remoteURL, to: localURL)
            }
        }
        return localURL
    }

    // MARK: - Calendar & Overall Consistency Queries

    struct DayActivitySummary {
        var checkedInHabits: [Habit] = []
        var completedGoalSteps: [(habit: Habit, goalTitle: String, stepTitle: String)] = []
        var logs: [ProgressEntry] = []

        var themeColors: [HabitThemeColor] {
            var seen = Set<HabitThemeColor>()
            var ordered: [HabitThemeColor] = []
            for h in checkedInHabits where !seen.contains(h.themeColor) {
                seen.insert(h.themeColor)
                ordered.append(h.themeColor)
            }
            for log in logs where !seen.contains(log.habitTheme) {
                seen.insert(log.habitTheme)
                ordered.append(log.habitTheme)
            }
            return ordered
        }

        var isEmpty: Bool {
            checkedInHabits.isEmpty && completedGoalSteps.isEmpty && logs.isEmpty
        }
    }

    func activity(on date: Date, filterHabitId: UUID? = nil) -> DayActivitySummary {
        let cal = Calendar.current
        let stamp = Self.dayStamp(date)
        var summary = DayActivitySummary()

        let targetHabits = filterHabitId == nil
            ? data.habits
            : data.habits.filter { $0.id == filterHabitId }

        for habit in targetHabits {
            if habit.checkInDates.contains(stamp) {
                summary.checkedInHabits.append(habit)
            }
            for goal in habit.goals {
                for step in goal.steps {
                    if step.isCompleted, let d = step.completedAt, cal.isDate(d, inSameDayAs: date) {
                        summary.completedGoalSteps.append((habit, goal.title, step.title))
                    }
                }
            }
        }

        summary.logs = data.progressEntries.filter { entry in
            cal.isDate(entry.date, inSameDayAs: date) && (filterHabitId == nil || entry.habitId == filterHabitId)
        }
        return summary
    }

    var overallStreak: Int {
        var allStamps = Set<String>()
        for h in data.habits {
            allStamps.formUnion(h.checkInDates)
        }
        for log in data.progressEntries {
            allStamps.insert(Self.dayStamp(log.date))
        }
        return Self.computeStreak(from: allStamps)
    }

    var totalCheckInsCount: Int {
        data.habits.reduce(0) { $0 + Set($1.checkInDates).count }
    }

    private static func computeStreak(from stamps: Set<String>) -> Int {
        guard !stamps.isEmpty else { return 0 }
        let cal = Calendar.current
        var cursor = Date()
        if !stamps.contains(dayStamp(cursor)) {
            guard let yesterday = cal.date(byAdding: .day, value: -1, to: cursor),
                  stamps.contains(dayStamp(yesterday)) else { return 0 }
            cursor = yesterday
        }
        var count = 0
        while stamps.contains(dayStamp(cursor)) {
            count += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return count
    }

    // MARK: - iCloud Sync

    func linkFolder(url: URL) {
        let gotAccess = url.startAccessingSecurityScopedResource()
        defer { if gotAccess { url.stopAccessingSecurityScopedResource() } }
        do {
            let bookmark = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
            UserDefaults.standard.set(bookmark, forKey: folderBookmarkKey)
            syncedFolderName = url.lastPathComponent
            isFolderLinked = true
            pullFromLinkedFolder()
            saveAndSync()
        } catch {
            lastSyncStatus = "Could not link folder: \(error.localizedDescription)"
        }
    }

    func pullFromLinkedFolder() {
        withLinkedFolder { folderURL in
            syncedFolderName = folderURL.lastPathComponent
            isFolderLinked = true
            let syncURL = folderURL.appendingPathComponent(syncFileName)
            try? FileManager.default.startDownloadingUbiquitousItem(at: syncURL)

            if let raw = try? Data(contentsOf: syncURL),
               let remote = try? Self.jsonDecoder.decode(AppWorkspaceData.self, from: raw) {
                if remote.lastUpdated > data.lastUpdated {
                    data = remote
                    saveLocalState()
                }
            }
            lastSyncStatus = "Synced with '\(folderURL.lastPathComponent)' • \(Self.shortTime())"
        }
    }

    func saveAndSync() {
        data.lastUpdated = Date()
        saveLocalState()

        withLinkedFolder { folderURL in
            let syncURL = folderURL.appendingPathComponent(syncFileName)
            if let encoded = try? Self.jsonEncoder.encode(data) {
                try? encoded.write(to: syncURL, options: .atomic)
            }
            let mdURL = folderURL.appendingPathComponent("habits-overview.md")
            try? renderMarkdownOverview().write(to: mdURL, atomically: true, encoding: .utf8)
            lastSyncStatus = "Synced to iCloud '\(folderURL.lastPathComponent)' • \(Self.shortTime())"
        }
    }

    private func renderMarkdownOverview() -> String {
        var lines: [String] = ["# My Habits So Far", ""]
        for habit in data.habits {
            lines.append("## \(habit.name) — \(habit.totalDaysCompleted) total days (\(streak(for: habit))d streak)")
            if !habit.goals.isEmpty {
                for goal in habit.goals where !goal.isArchived {
                    lines.append("### Goal: \(goal.title)")
                    for step in goal.steps {
                        lines.append("- [\(step.isCompleted ? "x" : " ")] \(step.title)")
                    }
                }
            }
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }

    private func restoreFolderBookmarkAndPull() {
        guard UserDefaults.standard.data(forKey: folderBookmarkKey) != nil else { return }
        pullFromLinkedFolder()
    }

    private func withLinkedFolder(_ work: (URL) -> Void) {
        guard let bookmark = UserDefaults.standard.data(forKey: folderBookmarkKey) else { return }
        var isStale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &isStale) else { return }
        let gotAccess = url.startAccessingSecurityScopedResource()
        defer { if gotAccess { url.stopAccessingSecurityScopedResource() } }
        if isStale, let fresh = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
            UserDefaults.standard.set(fresh, forKey: folderBookmarkKey)
        }
        work(url)
    }

    private func loadLocalState() {
        guard let raw = UserDefaults.standard.data(forKey: localDataKey),
              let decoded = try? Self.jsonDecoder.decode(AppWorkspaceData.self, from: raw) else { return }
        data = decoded
    }

    private func saveLocalState() {
        if let raw = try? Self.jsonEncoder.encode(data) {
            UserDefaults.standard.set(raw, forKey: localDataKey)
        }
    }

    private static let jsonEncoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private static let jsonDecoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    static func dayStamp(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    private static func shortTime() -> String {
        let f = DateFormatter()
        f.timeStyle = .short
        return f.string(from: Date())
    }
}
