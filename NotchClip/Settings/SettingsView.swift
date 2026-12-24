import AppKit
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @Bindable var preferences: Preferences

    @State private var launchesAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    var body: some View {
        Form {
            Section("History") {
                Picker("Keep at most", selection: $preferences.limits.maxItems) {
                    ForEach([25, 50, 100, 200, 500], id: \.self) { Text("\($0) clips").tag($0) }
                }
                Picker("Delete after", selection: $preferences.limits.maxDays) {
                    ForEach([1, 3, 7, 14, 30], id: \.self) { Text($0 == 1 ? "1 day" : "\($0) days").tag($0) }
                }
                Text("Everything you copy is saved unencrypted on this Mac, including passwords. Pause capture from the island before copying something sensitive.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Section("General") {
                Toggle("Open at login", isOn: $launchesAtLogin)
                    .onChange(of: launchesAtLogin) { _, isOn in setLaunchAtLogin(isOn) }
                if let loginError {
                    Text(loginError).font(.callout).foregroundStyle(.red)
                }
                Toggle("Show animation when copying", isOn: $preferences.showsCopyAnimation)
            }

            Section("Clipboard access") {
                Text("If macOS keeps asking for permission, or nothing is captured, allow NotchClip to paste from other apps.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Button("Open Privacy & Security…", action: openPrivacySettings)
            }

            Section {
                Button("Quit NotchClip") { NSApp.terminate(nil) }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440, height: 500)
    }

    private func setLaunchAtLogin(_ isOn: Bool) {
        let service = SMAppService.mainApp
        guard isOn != (service.status == .enabled) else { return }
        loginError = nil
        do {
            if isOn { try service.register() } else { try service.unregister() }
        } catch {
            loginError = error.localizedDescription
        }
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        launchesAtLogin = service.status == .enabled
    }

    private func openPrivacySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy") else { return }
        NSWorkspace.shared.open(url)
    }
}
