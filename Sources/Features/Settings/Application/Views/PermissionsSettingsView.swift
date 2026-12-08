import SwiftUI
import Combine

struct PermissionsSettingsView: View {
    @ObservedObject var permissionController: SettingsPermissionController
    @ObservedObject var applicationSettings: ApplicationSettingsStore
    @StateValue private var imageAppear = false

    private func localized(_ key: String, fallback: String) -> String {
        applicationSettings.appLanguage.locale.dn(key, fallback: fallback)
    }

    var body: some View {
        SettingsPageScrollView {
            permissionsCard
            Text("После локальной пересборки macOS может потребовать выдать доступ повторно. Проверьте переключатель Dynamic Island.app, затем перезапустите приложение.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                imageAppear = true
            }
            permissionController.refresh()
        }
        .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in
            permissionController.refresh(includeAutomation: false)
        }
    }

    private var permissionsCard: some View {
        SettingsCard {
            ForEach(Array(permissionController.permissionItems.enumerated()), id: \.element.id) { index, item in
                permissionRow(for: item)

                if index < permissionController.permissionItems.count - 1 {
                    Divider()
                        .opacity(0.6)
                        .padding(.leading, 0)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                }
            }
        }
    }

    @ViewBuilder
    private func permissionRow(for item: PermissionItem) -> some View {
        HStack(alignment: .center, spacing: 12) {
            if let assetImageName = item.assetImageName {
                SettingsIconBadge(
                    imageName: assetImageName,
                    tint: item.tintColor,
                    size: 30,
                    iconColor: item.iconColor,
                    iconSize: 14,
                    cornerRadius: 9
                )
            } else {
                SettingsIconBadge(
                    systemImage: item.systemImage,
                    tint: item.tintColor,
                    size: 30,
                    iconColor: item.iconColor,
                    iconSize: 14,
                    cornerRadius: 9
                )
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(localized(item.titleKey, fallback: item.fallbackTitle))
                HStack(spacing: 5) {
                    Image(systemName: item.isGranted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .font(.system(size: 11, weight: .semibold))
                    Text(
                        localized(
                            item.isGranted ?
                            "settings.permissions.status.granted" :
                            "settings.permissions.status.needsAccess",
                            fallback: item.isGranted ? "Granted" : "Needs access"
                        )
                    )
                    .font(.system(size: 11, weight: .medium))
                }
                .foregroundStyle(item.isGranted ? .green : .orange)

                Text(localized(item.descriptionKey, fallback: item.fallbackDescription))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 12)

            if let actionTitleKey = item.actionTitleKey,
               let fallbackActionTitle = item.fallbackActionTitle {
                let isOpenPrivacySettings = actionTitleKey == "settings.permissions.action.openPrivacySettings"

                Button {
                    permissionController.performAction(for: item.kind)
                } label: {
                    if isOpenPrivacySettings {
                        Image(systemName: "gearshape")
                    } else {
                        Text(localized(actionTitleKey, fallback: fallbackActionTitle))
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(isOpenPrivacySettings ? localized(actionTitleKey, fallback: fallbackActionTitle) : "")
                .accessibilityLabel(localized(actionTitleKey, fallback: fallbackActionTitle))
                .accessibilityIdentifier("\(item.accessibilityIdentifier).action")
            } else {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.green)
                    .accessibilityHidden(true)
            }
        }
        .modifier(SettingsAccessibilityModifier(identifier: item.accessibilityIdentifier))
    }
}
