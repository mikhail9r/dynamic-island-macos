import SwiftUI

struct SettingsCard<Content: View>: View {
    let title: LocalizedStringKey?
    let titleText: Text?
    let spacing: CGFloat
    let padding: CGFloat
    
    private let content: Content
    
    init(
        title: LocalizedStringKey? = nil,
        spacing: CGFloat = 9,
        padding: CGFloat = 16,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.titleText = title.map { Text($0) }
        self.spacing = spacing
        self.padding = padding
        self.content = content()
    }

    init(
        verbatimTitle: String,
        spacing: CGFloat = 9,
        padding: CGFloat = 16,
        @ViewBuilder content: () -> Content
    ) {
        self.title = nil
        self.titleText = Text(verbatim: verbatimTitle)
        self.spacing = spacing
        self.padding = padding
        self.content = content()
    }
    
    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: spacing) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            
        } label: {
            if let titleText {
                VStack(alignment: .leading) {
                    titleText
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.82))
                }
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 2)
        .groupBoxStyle(SettingsCardGroupBoxStyle(padding: padding))
    }
}

private struct SettingsCardGroupBoxStyle: GroupBoxStyle {
    let padding: CGFloat
    
    @Environment(\.colorScheme) private var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            configuration.label
                .padding(.leading, 15)
            configuration.content
                .padding(.horizontal, padding)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
                    shape
                        .fill(.ultraThinMaterial)
                        .overlay {
                            shape.fill(cardTint)
                        }
                        .overlay {
                            shape.fill(
                                LinearGradient(
                                    colors: [.white.opacity(0.075), .clear, .black.opacity(0.045)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        }
                        .overlay {
                            shape.strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.23), .white.opacity(0.08)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.8
                            )
                        }
                        .shadow(color: .black.opacity(0.09), radius: 10, y: 5)
                }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var cardTint: Color {
        colorScheme == .dark
            ? Color(red: 0.36, green: 0.35, blue: 0.38).opacity(0.56)
            : Color.white.opacity(0.55)
    }
}

