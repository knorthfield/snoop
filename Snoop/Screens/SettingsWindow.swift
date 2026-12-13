import SwiftUI

struct SettingsWindow: View {
    var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") { placeholder }
            Tab("Band", systemImage: "applewatch") { placeholder }
            Tab("Profile", systemImage: "person") { placeholder }
            Tab("Data", systemImage: "externaldrive") { placeholder }
        }
        .frame(width: 480, height: 320)
    }

    private var placeholder: some View {
        Form {}.formStyle(.grouped)
    }
}
