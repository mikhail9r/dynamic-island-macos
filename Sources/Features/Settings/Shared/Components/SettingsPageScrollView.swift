import SwiftUI

struct SettingsPageScrollView<Content: View>: View {
    private let content: Content
    
    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }
    
    var body: some View {
        if #available(macOS 26.0, *) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 17) {
                    content
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 18)
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            
        } else {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 17) {
                    content
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 18)
            }
        }
    }
}
