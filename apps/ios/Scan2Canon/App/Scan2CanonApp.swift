import SwiftUI

@main
struct Scan2CanonApp: App {
    private let runtime = AppRuntime.make()

    var body: some Scene {
        WindowGroup {
            RegistrationView(runtime: runtime)
                .tint(ScanAppearance.accent)
                .preferredColorScheme(.dark)
        }
    }
}
