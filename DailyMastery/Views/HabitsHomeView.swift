import SwiftUI
import UniformTypeIdentifiers

struct HabitsHomeView: View {
    @EnvironmentObject var store: WorkspaceStore

    @State private var showFolderImporter = false
    @State private var showNewHabitSheet = false
    @State private var loggingHabit: Habit?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    overviewHeaderCard

                    ForEach(store.data.habits) { habit in
                        NavigationLink(value: habit.id) {
                            HabitCardView(
                                habit: habit,
                                onToggleDate: { date in
                                    store.toggleCheckIn(habitId: habit.id, on: date)
                                },
                                onQuickLog: {
                                    loggingHabit = habit
                                }
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        showNewHabitSheet = true
                    } label: {
                        Label("Add Another Habit", systemImage: "plus.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.bordered)
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("My Habits")
            .navigationDestination(for: UUID.self) { habitId in
                HabitDetailView(habitId: habitId)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showFolderImporter = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: store.isFolderLinked ? "checkmark.icloud.fill" : "icloud.slash")
                            if store.isFolderLinked, let name = store.syncedFolderName {
                                Text(name).font(.caption2.weight(.semibold))
                            }
                        }
                        .foregroundStyle(store.isFolderLinked ? .green : .secondary)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showNewHabitSheet = true
                    } label: {
                        Label("New Habit", systemImage: "plus.circle.fill")
                    }
                }
            }
            .fileImporter(
                isPresented: $showFolderImporter,
                allowedContentTypes: [.folder],
                allowsMultipleSelection: false
            ) { result in
                if case .success(let urls) = result, let first = urls.first {
                    store.linkFolder(url: first)
                }
            }
            .sheet(isPresented: $showNewHabitSheet) {
                HabitEditorSheet(existingHabit: nil)
            }
            .sheet(item: $loggingHabit) { habit in
                RecordProgressSheet(
                    initialHabitId: habit.id,
                    initialGoalId: nil,
                    initialStep: nil,
                    initialDate: Date()
                )
            }
        }
    }

    private var overviewHeaderCard: some View {
        let doneTodayCount = store.data.habits.filter { store.isCheckedIn($0, on: Date()) }.count
        return HStack(spacing: 12) {
            statTile(title: "Today", value: "\(doneTodayCount)/\(store.data.habits.count)", icon: "checkmark.circle.fill", tint: .green)
            statTile(title: "Active Streak", value: "\(store.overallStreak)d", icon: "flame.fill", tint: .orange)
            statTile(title: "Total Sessions", value: "\(store.totalCheckInsCount)", icon: "chart.bar.fill", tint: .indigo)
        }
    }

    private func statTile(title: String, value: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: icon)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(tint)
            Text(value)
                .font(.title3.weight(.bold))
                .monospacedDigit()
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Main Habit Card (1-Tap Check-In + 7-Day Strip + Stats So Far)

struct HabitCardView: View {
    @EnvironmentObject var store: WorkspaceStore
    let habit: Habit
    let onToggleDate: (Date) -> Void
    let onQuickLog: () -> Void

    private var last7Days: [Date] {
        let cal = Calendar.current
        return (0..<7).compactMap { offset in
            cal.date(byAdding: .day, value: -(6 - offset), to: Date())
        }
    }

    var body: some View {
        let color = habit.themeColor.color
        let doneToday = store.isCheckedIn(habit, on: Date())
        let currentStreak = store.streak(for: habit)
        let monthCount = store.completedDaysThisMonth(for: habit)

        VStack(alignment: .leading, spacing: 14) {
            // Top Row: Icon, Title, 1-Tap Check-In
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(color.opacity(0.15))
                        .frame(width: 44, height: 44)
                    Image(systemName: habit.iconName)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(color)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(habit.name)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text("\(habit.totalDaysCompleted) total days • \(monthCount) this month")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    onToggleDate(Date())
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: doneToday ? "checkmark.circle.fill" : "circle")
                        Text(doneToday ? "Done" : "Check In")
                    }
                    .font(.subheadline.weight(.bold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(doneToday ? color : Color.secondary.opacity(0.14), in: Capsule())
                    .foregroundStyle(doneToday ? .white : .primary)
                }
                .buttonStyle(.plain)
            }

            // Middle Row: Interactive Last 7 Days Dots
            HStack(spacing: 0) {
                ForEach(last7Days, id: \.self) { day in
                    let isDone = store.isCheckedIn(habit, on: day)
                    let isToday = Calendar.current.isDateInToday(day)
                    Button {
                        onToggleDate(day)
                    } label: {
                        VStack(spacing: 4) {
                            Text(shortWeekday(day))
                                .font(.system(size: 10, weight: isToday ? .bold : .medium))
                                .foregroundStyle(isToday ? color : .secondary)

                            ZStack {
                                Circle()
                                    .fill(isDone ? color : Color.secondary.opacity(0.12))
                                    .frame(width: 28, height: 28)
                                if isDone {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(.white)
                                } else {
                                    Text("\(Calendar.current.component(.day, from: day))")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }

            // Bottom Row: Streak, Optional Active Goal Peek, & Quick Log Button
            HStack {
                Label("\(currentStreak)d streak", systemImage: "flame.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(currentStreak > 0 ? .orange : .secondary)

                if let nextGoal = habit.activeGoals.first {
                    Text("• \(nextGoal.title)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                Button(action: onQuickLog) {
                    Label("Log Note / Photo", systemImage: "plus.bubble")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(color)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(15)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }

    private func shortWeekday(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "EEEEE"
        return f.string(from: date)
    }
}

// MARK: - Habit Detail View (Stats + Recent Logs + Completely Optional Goals!)

struct HabitDetailView: View {
    @EnvironmentObject var store: WorkspaceStore
    @Environment(\.dismiss) private var dismiss
    let habitId: UUID

    @State private var showEditHabit = false
    @State private var showNewGoal = false
    @State private var editingGoal: Goal?
    @State private var showLogSheet = false

    private var habit: Habit? {
        store.habit(withId: habitId)
    }

    var body: some View {
        Group {
            if let habit {
                let color = habit.themeColor.color
                let recentLogs = store.data.progressEntries.filter { $0.habitId == habit.id }

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        // Habit Stats So Far
                        HStack(spacing: 10) {
                            detailStat(label: "Total Days", value: "\(habit.totalDaysCompleted)", tint: color)
                            detailStat(label: "Current Streak", value: "\(store.streak(for: habit))d", tint: .orange)
                            detailStat(label: "This Month", value: "\(store.completedDaysThisMonth(for: habit))", tint: .green)
                        }

                        Button {
                            showLogSheet = true
                        } label: {
                            Label("Log \(habit.name) Entry (Note / Photo / Audio)", systemImage: "plus.circle.fill")
                                .font(.subheadline.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(color)

                        // Optional Goals Section (Cleanly tucked away if empty, e.g. Cooking!)
                        optionalGoalsSection(for: habit)

                        // Recent Logs for This Habit
                        VStack(alignment: .leading, spacing: 10) {
                            Text("\(habit.name) Journal (\(recentLogs.count))")
                                .font(.headline)

                            if recentLogs.isEmpty {
                                Text("No journal entries yet—your check-ins are already tracked above! Add a note or photo anytime.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(14)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
                            } else {
                                ForEach(recentLogs) { entry in
                                    ProgressEntryCard(entry: entry) {
                                        store.deleteProgressEntry(entry)
                                    }
                                }
                            }
                        }
                    }
                    .padding()
                }
                .background(Color(.systemGroupedBackground))
                .navigationTitle(habit.name)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button {
                                showEditHabit = true
                            } label: {
                                Label("Edit Habit", systemImage: "pencil")
                            }
                            Button {
                                showNewGoal = true
                            } label: {
                                Label("Add Optional Goal", systemImage: "flag")
                            }
                            if store.data.habits.count > 1 {
                                Divider()
                                Button(role: .destructive) {
                                    store.deleteHabit(id: habit.id)
                                    dismiss()
                                } label: {
                                    Label("Delete Habit", systemImage: "trash")
                                }
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
                .sheet(isPresented: $showEditHabit) {
                    HabitEditorSheet(existingHabit: habit)
                }
                .sheet(isPresented: $showNewGoal) {
                    GoalEditorSheet(habit: habit, existingGoal: nil)
                }
                .sheet(item: $editingGoal) { g in
                    GoalEditorSheet(habit: habit, existingGoal: g)
                }
                .sheet(isPresented: $showLogSheet) {
                    RecordProgressSheet(
                        initialHabitId: habit.id,
                        initialGoalId: nil,
                        initialStep: nil,
                        initialDate: Date()
                    )
                }
            }
        }
    }

    private func detailStat(label: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.weight(.bold))
                .foregroundStyle(tint)
                .monospacedDigit()
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    @ViewBuilder
    private func optionalGoalsSection(for habit: Habit) -> some View {
        if habit.activeGoals.isEmpty {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("No Structured Goals Needed")
                        .font(.subheadline.weight(.semibold))
                    Text("Keep tracking \(habit.name) freely, or add an optional goal if you ever want steps.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Add Goal") {
                    showNewGoal = true
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
        } else {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Optional Goals & Steps")
                        .font(.headline)
                    Spacer()
                    Button {
                        showNewGoal = true
                    } label: {
                        Label("Add Goal", systemImage: "plus")
                            .font(.caption.weight(.bold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                ForEach(habit.activeGoals) { goal in
                    GoalCardView(
                        habit: habit,
                        goal: goal,
                        onEditGoal: { editingGoal = goal }
                    )
                }
            }
        }
    }
}

struct GoalCardView: View {
    @EnvironmentObject var store: WorkspaceStore
    let habit: Habit
    let goal: Goal
    let onEditGoal: () -> Void

    @State private var isExpanded = true
    @State private var newStepTitle = ""

    var body: some View {
        let color = habit.themeColor.color
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(goal.title)
                            .font(.subheadline.weight(.bold))
                        if let due = goal.targetDate {
                            Text("Due \(due.formatted(.dateTime.month(.abbreviated).day()))")
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(color.opacity(0.15), in: Capsule())
                                .foregroundStyle(color)
                        }
                    }
                    if !goal.subtitle.isEmpty {
                        Text(goal.subtitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Menu {
                    Button(action: onEditGoal) {
                        Label("Edit Goal", systemImage: "pencil")
                    }
                    Button {
                        store.toggleGoalArchive(habitId: habit.id, goalId: goal.id)
                    } label: {
                        Label("Archive Goal", systemImage: "checkmark.seal")
                    }
                    Button(role: .destructive) {
                        store.deleteGoal(habitId: habit.id, goalId: goal.id)
                    } label: {
                        Label("Delete Goal", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(.secondary)
                }
                Button {
                    withAnimation(.snappy) { isExpanded.toggle() }
                } label: {
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            if !goal.steps.isEmpty {
                ProgressView(value: goal.progressFraction)
                    .tint(color)
            }

            if isExpanded {
                ForEach(goal.steps) { step in
                    HStack(alignment: .top, spacing: 10) {
                        Button {
                            store.toggleStep(habitId: habit.id, goalId: goal.id, stepId: step.id)
                        } label: {
                            Image(systemName: step.isCompleted ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(step.isCompleted ? color : .secondary)
                        }
                        .buttonStyle(.plain)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(step.title)
                                .font(.subheadline)
                                .strikethrough(step.isCompleted, color: .secondary)
                            if let raw = step.resourceURL, let url = URL(string: raw) {
                                Link("Open Resource", destination: url)
                                    .font(.caption2.weight(.semibold))
                            }
                        }
                        Spacer()
                        Button(role: .destructive) {
                            store.deleteStep(habitId: habit.id, goalId: goal.id, stepId: step.id)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 2)
                }

                HStack(spacing: 8) {
                    Image(systemName: "plus.circle")
                        .foregroundStyle(color)
                    TextField("Add a step...", text: $newStepTitle)
                        .font(.subheadline)
                        .submitLabel(.done)
                        .onSubmit(submitStep)
                    if !newStepTitle.trimmingCharacters(in: .whitespaces).isEmpty {
                        Button("Add", action: submitStep)
                            .font(.caption.weight(.bold))
                            .buttonStyle(.borderedProminent)
                            .tint(color)
                            .controlSize(.mini)
                    }
                }
                .padding(8)
                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func submitStep() {
        let t = newStepTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        store.addStep(habitId: habit.id, goalId: goal.id, title: t)
        newStepTitle = ""
    }
}

// MARK: - Create / Edit Habit & Optional Goal Sheets

struct HabitEditorSheet: View {
    @EnvironmentObject var store: WorkspaceStore
    @Environment(\.dismiss) private var dismiss
    let existingHabit: Habit?

    @State private var name = ""
    @State private var tagline = ""
    @State private var iconName = "fork.knife"
    @State private var themeColor: HabitThemeColor = .emerald

    private let icons = [
        "fork.knife", "frying.pan.fill", "pencil.and.outline", "pianokeys",
        "book.fill", "figure.run", "paintbrush.fill", "dumbbell.fill",
        "cup.and.saucer.fill", "guitars.fill", "laptopcomputer", "star.fill"
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("Habit") {
                    TextField("Habit Name (e.g., Cooking, Exercise, Reading)", text: $name)
                    TextField("Short description (optional)", text: $tagline)
                    Picker("Color", selection: $themeColor) {
                        ForEach(HabitThemeColor.allCases) { c in
                            Text(c.label).tag(c)
                        }
                    }
                }
                Section("Icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                        ForEach(icons, id: \.self) { icon in
                            Button {
                                iconName = icon
                            } label: {
                                Image(systemName: icon)
                                    .font(.title3)
                                    .frame(width: 44, height: 44)
                                    .background(iconName == icon ? themeColor.color : Color.secondary.opacity(0.14),
                                                in: RoundedRectangle(cornerRadius: 10))
                                    .foregroundStyle(iconName == icon ? .white : .primary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(existingHabit == nil ? "New Habit" : "Edit Habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let cleanName = name.trimmingCharacters(in: .whitespaces)
                        if let existingHabit {
                            store.updateHabit(id: existingHabit.id, name: cleanName, tagline: tagline, iconName: iconName, themeColor: themeColor)
                        } else {
                            store.addHabit(name: cleanName, tagline: tagline, iconName: iconName, themeColor: themeColor)
                        }
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let h = existingHabit {
                    name = h.name
                    tagline = h.tagline
                    iconName = h.iconName
                    themeColor = h.themeColor
                }
            }
        }
    }
}

struct GoalEditorSheet: View {
    @EnvironmentObject var store: WorkspaceStore
    @Environment(\.dismiss) private var dismiss

    let habit: Habit
    let existingGoal: Goal?

    @State private var title = ""
    @State private var subtitle = ""
    @State private var hasDeadline = false
    @State private var targetDate = Calendar.current.date(byAdding: .day, value: 14, to: Date()) ?? Date()
    @State private var rawSteps = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Optional Goal for \(habit.name)") {
                    TextField("Goal Title (e.g., Song Name, Course Section)", text: $title)
                    TextField("Notes (optional)", text: $subtitle)
                }
                Section("Deadline (Optional)") {
                    Toggle("Set Target Date", isOn: $hasDeadline)
                    if hasDeadline {
                        DatePicker("Target Date", selection: $targetDate, displayedComponents: [.date])
                    }
                }
                if existingGoal == nil {
                    Section("Steps (Optional — 1 per line)") {
                        TextEditor(text: $rawSteps)
                            .frame(minHeight: 100)
                    }
                }
            }
            .navigationTitle(existingGoal == nil ? "Add Goal" : "Edit Goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let due = hasDeadline ? targetDate : nil
                        if let existingGoal {
                            store.updateGoal(habitId: habit.id, goalId: existingGoal.id, title: title.trimmingCharacters(in: .whitespaces), subtitle: subtitle, targetDate: due)
                        } else {
                            let steps = rawSteps
                                .components(separatedBy: .newlines)
                                .map { $0.trimmingCharacters(in: .whitespaces) }
                                .filter { !$0.isEmpty }
                                .map { GoalStep(title: $0) }
                            store.addGoal(to: habit.id, title: title.trimmingCharacters(in: .whitespaces), subtitle: subtitle, targetDate: due, initialSteps: steps)
                        }
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let g = existingGoal {
                    title = g.title
                    subtitle = g.subtitle
                    hasDeadline = (g.targetDate != nil)
                    if let d = g.targetDate { targetDate = d }
                }
            }
        }
    }
}
