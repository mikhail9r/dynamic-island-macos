import SwiftUI
import Combine

struct PermissionsSettingsView: View {
    @ObservedObject var permissionController: SettingsPermissionController
    @ObservedObject var applicationSettings: ApplicationSettingsStore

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
            permissionController.refresh()
        }
        .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in
            permissionController.refresh(includeAutomation: false)
        }
    }

    private var permissionsCard: some View {
        SettingsCard {
            let items = permissionController.permissionItems
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                permissionRow(for: item)

                if index < items.count - 1 {
                    Divider()
                        .opacity(0.6)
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
                    .fixedSize(horizontal: false, vertical: true)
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

                if let key = item.actionTitleKey, key != "settings.permissions.action.openPrivacySettings",
                   let fallback = item.fallbackActionTitle {
                    permissionAction(for: item, title: localized(key, fallback: fallback), settings: false)
                        .padding(.top, 3)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let key = item.actionTitleKey, key == "settings.permissions.action.openPrivacySettings",
               let fallback = item.fallbackActionTitle {
                permissionAction(for: item, title: localized(key, fallback: fallback), settings: true)
            } else if item.isGranted {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.green)
                    .accessibilityHidden(true)
            }
        }
        .modifier(SettingsAccessibilityModifier(identifier: item.accessibilityIdentifier))
    }

    private func permissionAction(for item: PermissionItem, title: String, settings: Bool) -> some View {
        Button {
            permissionController.performAction(for: item.kind)
        } label: {
            if settings {
                Image(systemName: "gearshape")
            } else {
                Text(title)
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .help(title)
        .accessibilityLabel(title)
        .accessibilityIdentifier("\(item.accessibilityIdentifier).action")
    }
}
