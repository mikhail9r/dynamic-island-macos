import SwiftUI

struct AboutAppSettingsView: View {
    private var currentVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        return "\(version)"
    }
    
    private var appVersionText: String {
        "v\(currentVersion)"
    }
    
    var body: some View {
        SettingsPageScrollView {
            headerCard
        }
        .accessibilityIdentifier("settings.about.root")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Text(appVersionText)
                    .padding(.horizontal, 10)
            }
        }
    }
    
    private var headerCard: some View {
        VStack(spacing: 16) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 90, height: 90)
                .padding(.top, 20)
            
            VStack(spacing: 8) {
                Text("Dynamic Island")
                    .font(.system(size: 20, weight: .bold))
                
                Text("settings.about.description")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 50)
            }
        }
    }
}
