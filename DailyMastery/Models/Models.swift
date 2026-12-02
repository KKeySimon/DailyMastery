import Foundation
import SwiftUI

enum HabitThemeColor: String, Codable, CaseIterable, Identifiable {
    case orange
    case indigo
    case emerald
    case rose
    case sky
    case amber

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .orange: return .orange
        case .indigo: return .indigo
        case .emerald: return .green
        case .rose: return .pink
        case .sky: return .cyan
        case .amber: return .yellow
        }
    }

    var label: String { rawValue.capitalized }
}

struct GoalStep: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var details: String = ""
    var resourceURL: String?
    var isCompleted: Bool = false
    var completedAt: Date?
}

struct Goal: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var subtitle: String = ""
    var targetDate: Date?
    var steps: [GoalStep] = []
    var isArchived: Bool = false
    var createdAt: Date = Date()

    var completedStepsCount: Int {
        steps.filter(\.isCompleted).count
    }

    var progressFraction: Double {
        guard !steps.isEmpty else { return isArchived ? 1.0 : 0.0 }
        return Double(completedStepsCount) / Double(steps.count)
    }

    var nextStep: GoalStep? {
        steps.first(where: { !$0.isCompleted })
    }
}

struct Habit: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var tagline: String = ""
    var iconName: String
    var themeColor: HabitThemeColor
    /// `"yyyy-MM-dd"` stamps for every day this habit was done (no plan required!)
    var checkInDates: [String] = []
    /// Completely optional goals/roadmaps (e.g. empty for Cooking, optional for Piano/Drawing)
    var goals: [Goal] = []
    var createdAt: Date = Date()

    var activeGoals: [Goal] {
        goals.filter { !$0.isArchived }
    }

    var archivedGoals: [Goal] {
        goals.filter { $0.isArchived }
    }

    var totalDaysCompleted: Int {
        Set(checkInDates).count
    }
}

enum AttachmentKind: String, Codable, CaseIterable, Identifiable {
    case photo = "Photo"
    case audio = "Audio Clip"

    var id: String { rawValue }
}

struct ProgressEntry: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var habitId: UUID
    var habitName: String
    var habitTheme: HabitThemeColor
    var goalId: UUID?
    var goalTitle: String?
    var stepTitle: String?
    var date: Date = Date()
    var durationMinutes: Int?
    var note: String
    var attachmentKind: AttachmentKind?
    var attachmentFileName: String?
}

struct AppWorkspaceData: Codable {
    var version: Int = 4
    var lastUpdated: Date = Date()
    var habits: [Habit] = []
    var progressEntries: [ProgressEntry] = []
}
