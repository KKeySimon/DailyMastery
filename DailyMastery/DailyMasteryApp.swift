import SwiftUI

@main
struct DailyMasteryApp: App {
    @StateObject private var store = WorkspaceStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(store)
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        store.pullFromLinkedFolder()
                    }
                }
        }
    }
}

struct RootTabView: View {
    var body: some View {
        TabView {
            HabitsHomeView()
                .tabItem {
                    Label("Habits", systemImage: "checkmark.circle.fill")
                }

            CalendarOverviewView()
                .tabItem {
                    Label("Calendar", systemImage: "calendar")
                }

            ProgressFeedView()
                .tabItem {
                    Label("Journal", systemImage: "photo.on.rectangle.angled")
                }
        }
    }
}
