import SwiftUI
import ZTronTheme

@main
struct CanvaClassifierApp: App {
    @StateObject private var themeProvider = ZTronThemeProvider(initialValue: ZTronCommanderTheme())

    var body: some Scene {
        WindowGroup {
            NavigationView {
                ClassifierDemoView()
            }
            .navigationViewStyle(.stack)
            .environmentObject(themeProvider)
        }
    }
}
