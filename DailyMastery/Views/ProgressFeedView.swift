import AVFoundation
import PhotosUI
import SwiftUI

struct ProgressFeedView: View {
    @EnvironmentObject var store: WorkspaceStore

    @State private var filterHabitId: UUID?
    @State private var showRecordSheet = false

    private var filteredEntries: [ProgressEntry] {
        guard let filterHabitId else { return store.data.progressEntries }
        return store.data.progressEntries.filter { $0.habitId == filterHabitId }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    filterPills
                    if filteredEntries.isEmpty {
                        emptyFeedCard
                    } else {
                        ForEach(filteredEntries) { entry in
                            ProgressEntryCard(entry: entry) {
                                store.deleteProgressEntry(entry)
                            }
                        }
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Journal")
            .toolbar {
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
                    initialDate: Date()
                )
            }
        }
    }

    private var filterPills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    filterHabitId = nil
                } label: {
                    Text("All")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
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

    private var emptyFeedCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text("Habit Moments & Progress")
                .font(.headline)
            Text("Save photos of meals you cooked, sketchbook pages, piano clips, or quick notes whenever you want to remember what you made.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                showRecordSheet = true
            } label: {
                Label("Add Entry", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }
}

struct ProgressEntryCard: View {
    @EnvironmentObject var store: WorkspaceStore
    let entry: ProgressEntry
    let onDelete: () -> Void

    @State private var isMirrored = false
    @State private var audioPlayer: AVAudioPlayer?
    @State private var isPlayingAudio = false

    var body: some View {
        let color = entry.habitTheme.color
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(entry.habitName)
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(color.opacity(0.15), in: Capsule())
                    .foregroundStyle(color)

                if let goalTitle = entry.goalTitle, !goalTitle.isEmpty {
                    Text(goalTitle)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                if let mins = entry.durationMinutes {
                    Label("\(mins)m", systemImage: "clock")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                Text(entry.date, style: .date)
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                        .font(.caption)
                }
                .buttonStyle(.plain)
            }

            if let stepTitle = entry.stepTitle, !stepTitle.isEmpty {
                Text(stepTitle)
                    .font(.subheadline.weight(.semibold))
            }

            if !entry.note.isEmpty {
                Text(entry.note)
                    .font(.subheadline)
            }

            if let kind = entry.attachmentKind, let fileName = entry.attachmentFileName {
                let url = store.resolveMediaURL(fileName: fileName)
                if kind == .photo, let uiImage = UIImage(contentsOfFile: url.path) {
                    ZStack(alignment: .bottomTrailing) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 260)
                            .scaleEffect(x: isMirrored ? -1 : 1, y: 1)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .frame(maxWidth: .infinity)

                        Button {
                            withAnimation(.snappy) { isMirrored.toggle() }
                        } label: {
                            Label(isMirrored ? "Mirrored" : "Flip", systemImage: "arrow.left.and.right.righttriangle.left.righttriangle.right")
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .padding(8)
                    }
                } else if kind == .audio {
                    Button {
                        togglePlayback(url: url)
                    } label: {
                        Label(isPlayingAudio ? "Stop Audio Clip" : "Play Audio Clip",
                              systemImage: isPlayingAudio ? "stop.circle.fill" : "play.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(color)
                    .controlSize(.small)
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func togglePlayback(url: URL) {
        if isPlayingAudio {
            audioPlayer?.stop()
            isPlayingAudio = false
            return
        }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        if let player = try? AVAudioPlayer(contentsOf: url) {
            audioPlayer = player
            player.play()
            isPlayingAudio = true
            let dur = player.duration
            DispatchQueue.main.asyncAfter(deadline: .now() + dur + 0.1) {
                isPlayingAudio = false
            }
        }
    }
}

struct RecordProgressSheet: View {
    @EnvironmentObject var store: WorkspaceStore
    @Environment(\.dismiss) private var dismiss

    let initialHabitId: UUID?
    let initialGoalId: UUID?
    let initialStep: GoalStep?
    let initialDate: Date

    @State private var selectedHabitId: UUID = UUID()
    @State private var selectedGoalId: UUID?
    @State private var selectedStepId: UUID?
    @State private var alsoCheckInHabit: Bool = true
    @State private var includeDuration: Bool = false
    @State private var durationMinutes: Int = 30
    @State private var entryDate: Date = Date()
    @State private var note: String = ""

    @State private var photoItem: PhotosPickerItem?
    @State private var attachedImageData: Data?
    @State private var recordedAudioURL: URL?
    @State private var recorder: AVAudioRecorder?
    @State private var isRecordingAudio = false
    @State private var recordSeconds = 0
    @State private var recordTimer: Timer?
    @State private var micPermissionMessage: String?

    private var selectedHabit: Habit? {
        store.habit(withId: selectedHabitId) ?? store.data.habits.first
    }

    private var selectedGoal: Goal? {
        guard let habit = selectedHabit, let gId = selectedGoalId else { return nil }
        return habit.goals.first(where: { $0.id == gId })
    }

    private var selectedStep: GoalStep? {
        guard let goal = selectedGoal, let sId = selectedStepId else { return nil }
        return goal.steps.first(where: { $0.id == sId })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Habit") {
                    Picker("Habit", selection: $selectedHabitId) {
                        ForEach(store.data.habits) { habit in
                            Text(habit.name).tag(habit.id)
                        }
                    }
                    .onChange(of: selectedHabitId) { _, _ in
                        selectedGoalId = nil
                        selectedStepId = nil
                    }

                    DatePicker("Date", selection: $entryDate, displayedComponents: [.date])
                    Toggle("Mark habit done for this date", isOn: $alsoCheckInHabit)

                    // Only show Goal picker if this habit actually has optional goals!
                    if let habit = selectedHabit, !habit.activeGoals.isEmpty {
                        Picker("Optional Goal", selection: $selectedGoalId) {
                            Text("None").tag(Optional<UUID>.none)
                            ForEach(habit.activeGoals) { goal in
                                Text(goal.title).tag(Optional(goal.id))
                            }
                        }
                    }

                    if let goal = selectedGoal, !goal.steps.isEmpty {
                        Picker("Optional Step", selection: $selectedStepId) {
                            Text("None").tag(Optional<UUID>.none)
                            ForEach(goal.steps) { step in
                                Text(step.title).tag(Optional(step.id))
                            }
                        }
                    }
                }

                Section("Note") {
                    TextField("What did you make, practice, or notice?", text: $note, axis: .vertical)
                        .lineLimit(3...6)

                    Toggle("Log session duration", isOn: $includeDuration)
                    if includeDuration {
                        Stepper("\(durationMinutes) minutes", value: $durationMinutes, in: 5...240, step: 5)
                    }
                }

                Section("Photo or Audio (Optional)") {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label(attachedImageData == nil ? "Attach Photo (Dish / Sketch / Progress)" : "Replace Photo",
                              systemImage: "photo.on.rectangle")
                    }

                    if let data = attachedImageData, let img = UIImage(data: data) {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 180)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        Button("Remove Photo", role: .destructive) { attachedImageData = nil }
                    }

                    if attachedImageData == nil {
                        HStack {
                            Button {
                                isRecordingAudio ? stopRecording() : startRecording()
                            } label: {
                                Label(isRecordingAudio ? "Stop Recording (\(recordSeconds)s)" : (recordedAudioURL == nil ? "Record Audio Clip" : "Re-Record Audio Clip"),
                                      systemImage: isRecordingAudio ? "stop.circle.fill" : "mic.circle.fill")
                                    .foregroundStyle(isRecordingAudio ? .red : .accentColor)
                            }
                            if recordedAudioURL != nil && !isRecordingAudio {
                                Spacer()
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                            }
                        }
                        if let micPermissionMessage {
                            Text(micPermissionMessage).font(.caption2).foregroundStyle(.red)
                        }
                    }
                }
            }
            .navigationTitle("Log Entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        stopRecording()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { saveEntry() }
                        .disabled(selectedHabit == nil)
                }
            }
            .onChange(of: photoItem) { _, newValue in
                guard let newValue else { return }
                Task {
                    if let raw = try? await newValue.loadTransferable(type: Data.self) {
                        attachedImageData = UIImage(data: raw)?.jpegData(compressionQuality: 0.82) ?? raw
                        recordedAudioURL = nil
                    }
                    photoItem = nil
                }
            }
            .onAppear {
                entryDate = initialDate
                if let hId = initialHabitId, let h = store.habit(withId: hId) {
                    selectedHabitId = h.id
                    selectedGoalId = initialGoalId
                    selectedStepId = initialStep?.id
                } else if let first = store.data.habits.first {
                    selectedHabitId = first.id
                }
            }
        }
    }

    private func saveEntry() {
        if isRecordingAudio { stopRecording() }
        guard let habit = selectedHabit else { return }

        var kind: AttachmentKind?
        var payloadData: Data?
        var ext: String?

        if let imgData = attachedImageData {
            kind = .photo
            payloadData = imgData
            ext = "jpg"
        } else if let audioURL = recordedAudioURL, let audioData = try? Data(contentsOf: audioURL) {
            kind = .audio
            payloadData = audioData
            ext = "m4a"
        }

        if let goal = selectedGoal, let step = selectedStep, !step.isCompleted {
            store.toggleStep(habitId: habit.id, goalId: goal.id, stepId: step.id)
        }

        store.addProgressEntry(
            habit: habit,
            goal: selectedGoal,
            stepTitle: selectedStep?.title,
            date: entryDate,
            durationMinutes: includeDuration ? durationMinutes : nil,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            alsoCheckInHabit: alsoCheckInHabit,
            attachmentKind: kind,
            attachmentData: payloadData,
            fileExtension: ext
        )
        dismiss()
    }

    private func startRecording() {
        Task {
            let allowed = await AVAudioApplication.requestRecordPermission()
            guard allowed else {
                micPermissionMessage = "Enable Microphone access in Settings to record audio clips."
                return
            }
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try? session.setActive(true)

            let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("progress-clip.m4a")
            try? FileManager.default.removeItem(at: tempURL)

            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]
            if let rec = try? AVAudioRecorder(url: tempURL, settings: settings) {
                rec.record()
                recorder = rec
                recordedAudioURL = tempURL
                recordSeconds = 0
                isRecordingAudio = true
                recordTimer?.invalidate()
                recordTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
                    Task { @MainActor in recordSeconds += 1 }
                }
            }
        }
    }

    private func stopRecording() {
        recorder?.stop()
        recorder = nil
        isRecordingAudio = false
        recordTimer?.invalidate()
        recordTimer = nil
    }
}
