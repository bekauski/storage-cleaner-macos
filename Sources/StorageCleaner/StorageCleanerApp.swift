import SwiftUI

@main
struct StorageCleanerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel()

    var body: some Scene {
        Window("Storage Cleaner", id: "main") {
            RootView()
                .environment(model)
                .frame(minWidth: 920, minHeight: 600)
        }
        .defaultSize(width: 1140, height: 740)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(before: .sidebar) {
                ForEach(Array(AppSection.allCases.enumerated()), id: \.element) { index, section in
                    Button(section.title) { model.section = section }
                        .keyboardShortcut(KeyEquivalent(Character(String(index + 1))))
                }
                Divider()
            }
            CommandMenu("Scan") {
                Button("Scan") { model.analyze() }
                    .keyboardShortcut("r")
                    .disabled(model.isBusy)
                Button("Stop Scan") { model.stop() }
                    .keyboardShortcut(".")
                    .disabled(!model.scan.isScanning)
            }
        }
    }
}
