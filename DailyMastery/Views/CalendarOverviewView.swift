import SwiftUI

struct CalendarOverviewView: View {
    @EnvironmentObject var store: WorkspaceStore

    @State private var displayedMonth: Date = Date()
    @State private var selectedDate: Date = Date()
    @State private var filterHabitId: UUID?
    @State private var showRecordSheet = false

    private let cal = Calendar.current
    private let weekdaySymbols = Calendar.current.shortWeekdaySymbols

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    habitFilterStrip
                    monthCalendarCard
                    selectedDayCheckInsAndLogsCard
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Calendar")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Today") {
                        withAnimation(.snappy) {
                            displayedMonth = Date()
                            selectedDate = Date()
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showRecordSheet = true
                    } label: {
                        Label("Log Entry", systemImage: "plus.circle.fill")
                    }
                }
            }
            .sheet(isPresented: $showRecordSheet) {
                RecordProgressSheet(
                    initialHabitId: filterHabitId ?? store.data.habits.first?.id,
                    initialGoalId: nil,
                    initialStep: nil,
                    initialDate: selectedDate
                )
            }
        }
    }

    private var habitFilterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    filterHabitId = nil
                } label: {
                    Text("All Habits")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(filterHabitId == nil ? Color.accentColor : Color(.secondarySystemGroupedBackground), in: Capsule())
                        .foregroundStyle(filterHabitId == nil ? .white : .primary)
                }
                .buttonStyle(.plain)

                ForEach(store.data.habits) { habit in
                    let isSelected = (filterHabitId == habit.id)
                    let color = habit.themeColor.color
                    Button {
                        filterHabitId = habit.id
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: habit.iconName)
                            Text(habit.name)
                        }
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(isSelected ? color : Color(.secondarySystemGroupedBackground), in: Capsule())
                        .foregroundStyle(isSelected ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var monthCalendarCard: some View {
        let cells = daysForMonthGrid(displayedMonth)
        return VStack(spacing: 12) {
            HStack {
                Button { shiftMonth(by: -1) } label: {
                    Image(systemName: "chevron.left")
                        .font(.subheadline.weight(.bold))
                        .padding(6)
                }
                Spacer()
                Text(monthYearTitle(displayedMonth))
                    .font(.headline)
                Spacer()
                Button { shiftMonth(by: 1) } label: {
                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.bold))
                        .padding(6)
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 8) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                }

                ForEach(Array(cells.enumerated()), id: \.offset) { _, maybeDate in
                    if let date = maybeDate {
                        dayCell(for: date)
                    } else {
                        Color.clear.frame(height: 44)
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }

    private func dayCell(for date: Date) -> some View {
        let isSelected = cal.isDate(date, inSameDayAs: selectedDate)
        let isToday = cal.isDateInToday(date)
        let summary = store.activity(on: date, filterHabitId: filterHabitId)
        let dots = summary.themeColors

        return Button {
            withAnimation(.snappy) { selectedDate = date }
        } label: {
            VStack(spacing: 4) {
                Text("\(cal.component(.day, from: date))")
                    .font(.subheadline.weight(isToday || isSelected ? .bold : .regular))
                    .foregroundStyle(isSelected ? .white : (isToday ? .accentColor : .primary))

                HStack(spacing: 3) {
                    if dots.isEmpty {
                        Circle().fill(Color.clear).frame(width: 5, height: 5)
                    } else {
                        ForEach(dots.prefix(4)) { theme in
                            Circle()
                                .fill(isSelected ? Color.white : theme.color)
                                .frame(width: 5, height: 5)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(
                Group {
                    if isSelected {
                        RoundedRectangle(cornerRadius: 10).fill(Color.accentColor)
                    } else if !dots.isEmpty {
                        RoundedRectangle(cornerRadius: 10).fill(dots[0].color.opacity(0.14))
                    } else if isToday {
                        RoundedRectangle(cornerRadius: 10).stroke(Color.accentColor, lineWidth: 1.5)
                    }
                }
            )
        }
        .buttonStyle(.plain)
    }

    private var selectedDayCheckInsAndLogsCard: some View {
        let summary = store.activity(on: selectedDate, filterHabitId: filterHabitId)
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(selectedDate.formatted(date: .complete, time: .omitted))
                    .font(.subheadline.weight(.bold))
                Spacer()
                Button {
                    showRecordSheet = true
                } label: {
                    Label("Add Note / Photo", systemImage: "plus")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }

            // 1-Tap Habit Check-In Toggles for Any Selected Date!
            VStack(alignment: .leading, spacing: 6) {
                Text("Habits Done on This Date (Tap to Toggle)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                FlowHabitToggleRow(selectedDate: selectedDate)
            }

            if !summary.completedGoalSteps.isEmpty || !summary.logs.isEmpty {
                Divider()

                ForEach(Array(summary.completedGoalSteps.enumerated()), id: \.offset) { _, record in
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(record.habit.themeColor.color)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(record.habit.name) • \(record.goalTitle)")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(record.habit.themeColor.color)
                            Text(record.stepTitle)
                                .font(.subheadline)
                        }
                        Spacer()
                    }
                    .padding(10)
                    .background(record.habit.themeColor.color.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                }

                ForEach(summary.logs) { entry in
                    ProgressEntryCard(entry: entry) {
                        store.deleteProgressEntry(entry)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }

    private func shiftMonth(by delta: Int) {
        if let shifted = cal.date(byAdding: .month, value: delta, to: displayedMonth) {
            withAnimation(.snappy) { displayedMonth = shifted }
        }
    }

    private func monthYearTitle(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "LLLL yyyy"
        return f.string(from: date)
    }

    private func daysForMonthGrid(_ monthDate: Date) -> [Date?] {
        guard let monthInterval = cal.dateInterval(of: .month, for: monthDate),
              let daysRange = cal.range(of: .day, in: .month, for: monthDate) else { return [] }
        let firstWeekday = cal.component(.weekday, from: monthInterval.start)
        let leadingEmpty = (firstWeekday - cal.firstWeekday + 7) % 7
        var grid: [Date?] = Array(repeating: nil, count: leadingEmpty)
        for dayOffset in 0..<daysRange.count {
            if let date = cal.date(byAdding: .day, value: dayOffset, to: monthInterval.start) {
                grid.append(date)
            }
        }
        return grid
    }
}

private struct FlowHabitToggleRow: View {
    @EnvironmentObject var store: WorkspaceStore
    let selectedDate: Date

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(store.data.habits) { habit in
                    let isDone = store.isCheckedIn(habit, on: selectedDate)
                    let color = habit.themeColor.color
                    Button {
                        store.toggleCheckIn(habitId: habit.id, on: selectedDate)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                            Text(habit.name)
                        }
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(isDone ? color : Color(.tertiarySystemGroupedBackground), in: Capsule())
                        .foregroundStyle(isDone ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
