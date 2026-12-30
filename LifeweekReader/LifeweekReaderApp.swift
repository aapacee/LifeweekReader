import SwiftUI

@main
struct LifeweekReaderApp: App {
    @State private var service = LifeweekService()

    var body: some Scene {
        WindowGroup {
            CoverGridView(service: service)
        }
    }
}
