import SwiftUI

extension LinearGradient {
    static var orangeGradient: LinearGradient {
        LinearGradient(
            colors: [.orange, .yellow, .orange],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
    
    static var logoGradient: LinearGradient {
        LinearGradient(
            colors: [.green, .cyan],
            startPoint: .bottomLeading,
            endPoint: .topTrailing
        )
    }
}
