import SwiftUI

struct SoftwareUpdateSettingsView: View {
    @ObservedObject private var updater = AppUpdater.shared
    
    
    var body: some View {
        SettingsPageScrollView {
            versionCard
            optionsCard
        }
    }
    
    private var versionCard: some View {
        SettingsCard {
            SettingsButtonRow(
                title: "Dynamic Island",
                description: "\(AppVersionText.appVersionText)",
                imageName: "simplifiedLogo",
                iconSize: 30,
                color: .clear,
                buttonTitle: "settings.update.checkNow",
                isButtonDisabled: !updater.canCheckForUpdates,
                accessibilityIdentifier: "settings.update.versionCard"
            ) {
                updater.checkForUpdates()
            }
        }
    }
    
    private var optionsCard: some View {
        SettingsCard {
            SettingsToggleRow(
                title: "settings.update.autoCheck.title",
                description: "settings.update.autoCheck.desc",
                systemImage: "bell.badge.fill",
                color: .red,
                isOn: $updater.automaticallyChecksForUpdates,
                accessibilityIdentifier: "settings.update.automaticallyChecks"
            )
        }
    }
}

