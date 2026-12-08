import SwiftUI

struct CanopyGeneralSettingsView: View {
    @ObservedObject var applicationSettings: ApplicationSettingsStore
    @Binding var selectedTab: GeneralTab

    var body: some View {
        SettingsPageScrollView {
            HStack(spacing: 14) {
                Image(systemName: "capsule.portrait.fill")
                    .font(.system(size: 26, weight: .light))
                    .foregroundStyle(.white.opacity(0.9))
                    .frame(width: 54, height: 54)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(.white.opacity(0.20), lineWidth: 0.7)
                    }
                VStack(alignment: .leading, spacing: 3) {
                    Text("Dynamic Island")
                        .font(.system(size: 18, weight: .semibold))
                    Text("Настройки острова Mac")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)

            SettingsCard {
                settingToggle("Запускать при входе", isOn: $applicationSettings.isLaunchAtLoginEnabled)
                    .accessibilityIdentifier("settings.general.launchAtLogin")
            }

            sectionTitle("Дисплей")
            SettingsCard {
                HStack(spacing: 12) {
                    Image(systemName: "display")
                        .font(.system(size: 18))
                        .frame(width: 25)
                    Text("Дисплей")
                        .fontWeight(.medium)
                    Spacer()
                    Menu {
                        ForEach(NotchDisplayLocation.allCases, id: \.self) { display in
                            Button { applicationSettings.displayLocation = display } label: {
                                Text(display.title)
                            }
                        }
                    } label: {
                        Text(displayTitle)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }
                .frame(minHeight: 32)
                .accessibilityIdentifier("settings.general.displayLocation")
            }
            Text("Выберите, на каком экране показывать остров.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)

            sectionTitle("Видимость")
            SettingsCard(spacing: 0) {
                settingToggle("Скрывать события в полном экране, кроме музыки", isOn: $applicationSettings.isNotchHiddenInFullscreenEnabled)
                    .accessibilityIdentifier("settings.general.hideNotchInFullscreen")
                Divider()
                settingToggle("Скрывать плавающий остров в полноэкранном режиме", isOn: $applicationSettings.isDynamicIslandHiddenInFullscreenEnabled)
                    .accessibilityIdentifier("settings.general.hideDynamicIslandInFullscreen")
                Divider()
                settingToggle("Значок в строке меню", isOn: $applicationSettings.isMenuBarIconVisible)
                    .accessibilityIdentifier("settings.general.menuBarIcon")
            }

            sectionTitle("Стекло")
            SettingsCard(spacing: 0) {
                settingToggle("Вид Liquid Glass", isOn: $applicationSettings.isLiquidGlassEnabled)
                    .accessibilityIdentifier("settings.notch.liquidGlass")
                Divider()
                HStack(spacing: 12) {
                    Text("Оттенок стекла")
                        .fontWeight(.medium)
                    Slider(value: $applicationSettings.liquidGlassTint, in: 0...1)
                    Text("\(Int((applicationSettings.liquidGlassTint * 100).rounded()))%")
                        .monospacedDigit()
                        .frame(width: 44, alignment: .trailing)
                }
                .frame(minHeight: 45)
                .disabled(!applicationSettings.isLiquidGlassEnabled)
                .accessibilityIdentifier("settings.notch.glassTint")
            }

            sectionTitle("Поведение")
            SettingsCard(spacing: 0) {
                settingToggle("Тактильный отклик", isOn: $applicationSettings.isNotchHoverHapticEnabled)
                    .accessibilityIdentifier("settings.notch.hoverHaptic")
                Divider()
                HStack {
                    Text("Разворачивать при")
                    Spacer()
                    Picker("", selection: $applicationSettings.notchExpandInteraction) {
                        ForEach(NotchExpandInteraction.allCases, id: \.self) { interaction in
                            Text(interaction.title).tag(interaction)
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
                .frame(minHeight: 45)
            }

            SettingsCard(spacing: 0) {
                Button("Язык приложения") { selectedTab = .language }
                Divider()
                Button("Дополнительные настройки") { selectedTab = .other }
            }
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.leading, 17)
            .padding(.top, 6)
    }

    private var displayTitle: String {
        switch applicationSettings.displayLocation {
        case .main: "Основной"
        case .builtIn: "Встроенный"
        case .specific: "Выбранный"
        }
    }

    private func settingToggle(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(Color(red: 0.10, green: 0.49, blue: 0.98))
                .fixedSize()
        }
        .frame(minHeight: 44)
    }
}
