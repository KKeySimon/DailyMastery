import Foundation

enum DefaultHabits {
    static func makeInitialHabits() -> [Habit] {
        [makeDrawingHabit(), makePianoHabit(), makeCookingHabit()]
    }

    static func makeDrawingHabit() -> Habit {
        let coloso = "https://coloso.global/en/products/illustrator-hide-us"
        let posemaniacs = "https://www.posemaniacs.com/"

        let goal1 = Goal(
            title: "3D Forms & Perspective (Coloso Sec 5)",
            subtitle: "Lessons 11–14: planes, wrapping lines, torso boxes & camera angles",
            steps: [
                GoalStep(title: "Lesson 11: Planes, wrapping lines & T-overlaps", resourceURL: coloso),
                GoalStep(title: "Lesson 12: 3-part torso blocks & joint sockets", resourceURL: coloso),
                GoalStep(title: "Lesson 13: Simplified hands, feet & arm volumes", resourceURL: coloso),
                GoalStep(title: "Lesson 14: Figures in perspective boxes & horizon", resourceURL: posemaniacs),
                GoalStep(title: "6-angle 3D mannequin spread from memory")
            ]
        )

        let goal2 = Goal(
            title: "Anatomy & Joint Landmarks (Lessons 15–23)",
            subtitle: "Neck/clavicle, torso twist, hips/legs & grounded balance",
            steps: [
                GoalStep(title: "Head, neck, traps & collarbone linkage", resourceURL: coloso),
                GoalStep(title: "Torso torsion & front/back 3/4 angles", resourceURL: posemaniacs),
                GoalStep(title: "Lower body sockets, legs & grounded feet", resourceURL: coloso)
            ]
        )

        let goal3 = Goal(
            title: "Character Synthesis (Lessons 24–27)",
            subtitle: "Hair, clothing folds & full character poses",
            steps: [
                GoalStep(title: "Hair & clothing folds wrapping around 3D forms", resourceURL: coloso),
                GoalStep(title: "3 full-body dynamic character sketches")
            ]
        )

        return Habit(
            name: "Drawing",
            tagline: "Traditional sketchbook & figure drawing",
            iconName: "pencil.and.outline",
            themeColor: .orange,
            goals: [goal1, goal2, goal3]
        )
    }

    static func makePianoHabit() -> Habit {
        let chordGoal = Goal(
            title: "Chord Shapes & Inversions",
            subtitle: "Spot named chords & arpeggios quickly in sheet music",
            steps: [
                GoalStep(title: "Major (4+3) & Minor (3+4) triads", resourceURL: "https://www.musictheory.net/lessons"),
                GoalStep(title: "1st & 2nd Inversions (spot top vs. bottom gaps)"),
                GoalStep(title: "6 family chords in common keys"),
                GoalStep(title: "Maj7, m7 & Dom7 soundtrack/jazz chords")
            ]
        )

        return Habit(
            name: "Piano",
            tagline: "Daily playing, sight-reading & songs you love",
            iconName: "pianokeys",
            themeColor: .indigo,
            goals: [chordGoal]
        )
    }

    static func makeCookingHabit() -> Habit {
        // Pure habit — zero plans needed! Just check in & optionally snap dishes/notes.
        Habit(
            name: "Cooking",
            tagline: "Home-cooked meals, experiments & recipes",
            iconName: "fork.knife",
            themeColor: .emerald,
            goals: []
        )
    }
}
