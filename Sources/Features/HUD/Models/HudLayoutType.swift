import SwiftUI

enum HudLayoutType: String, CaseIterable {
    case compact
    case expanded
    
    var title: LocalizedStringKey {
        switch self {
        case .compact:
            return "settings.hud.layoutType.compact"
        case .expanded:
            return "settings.hud.layoutType.expanded"
        }
    }
}
