import Foundation
import SwiftUI

struct NotchModel: Equatable {

    var liveActivityContent: NotchContentProtocol? = nil

    var alertContent: NotchContentProtocol? = nil

    var isExpanded: Bool = false

    var content: NotchContentProtocol? { alertContent ?? liveActivityContent }

    var baseWidth: CGFloat = 190

    var baseHeight: CGFloat = 38

    var scale: CGFloat = 1.0

    var isDynamicIsland: Bool = false

    var isPresentingExpanded: Bool {
        isExpanded && (content?.isExpandable ?? false)
    }

    var presentationID: String? {
        guard let content else { return nil }

        if isPresentingExpanded {
            return "\(content.id).expanded"
        }

        return content.id
    }

    var size: CGSize {
        guard let content else { return .init(width: baseWidth, height: baseHeight) }

        if isPresentingExpanded {
            if isDynamicIsland {
                return content.expandedDynamicIslandSize(baseWidth: baseWidth, baseHeight: baseHeight)
            }
            return content.expandedSize(baseWidth: baseWidth, baseHeight: baseHeight)
        }

        if isDynamicIsland {
            return content.compactDynamicIslandSize(baseWidth: baseWidth, baseHeight: baseHeight)
        }
        return content.compactSize(baseWidth: baseWidth, baseHeight: baseHeight)
    }

    var cornerRadius: (top: CGFloat, bottom: CGFloat) {
        let baseRadius = baseHeight / 3
        guard let content else { return (top: baseRadius - 4, bottom: baseRadius) }

        if isPresentingExpanded {
            return content.expandedCornerRadius(baseRadius: baseRadius)
        }

        return content.compactCornerRadius(baseRadius: baseRadius)
    }

    var strokeColor: Color { content?.strokeColor ?? .clear }

    var updateToken = UUID()

    var temporaryNotificationContent: NotchContentProtocol? {
        get { alertContent }
        set { alertContent = newValue }
    }

    var activityContent: NotchContentProtocol? {
        get { liveActivityContent }
        set { liveActivityContent = newValue }
    }

    var isLiveActivityExpanded: Bool {
        get { isExpanded }
        set { isExpanded = newValue }
    }

    var isPresentingExpandedLiveActivity: Bool {
        isPresentingExpanded
    }

    var activeLiveActivity: NotchContentProtocol? {
        liveActivityContent
    }

    var transientAlert: NotchContentProtocol? {
        alertContent
    }

    var activePresentation: NotchContentProtocol? {
        content
    }

    init() {}

    init(
        liveActivityContent: NotchContentProtocol? = nil,
        alertContent: NotchContentProtocol? = nil,
        isExpanded: Bool = false,
        baseWidth: CGFloat = 190,
        baseHeight: CGFloat = 38,
        scale: CGFloat = 1.0,
        isDynamicIsland: Bool = false
    ) {
        self.liveActivityContent = liveActivityContent
        self.alertContent = alertContent
        self.isExpanded = isExpanded
        self.baseWidth = baseWidth
        self.baseHeight = baseHeight
        self.scale = scale
        self.isDynamicIsland = isDynamicIsland
    }

    init(
        liveActivityContent: NotchContentProtocol?,
        temporaryNotificationContent: NotchContentProtocol?,
        isLiveActivityExpanded: Bool,
        baseWidth: CGFloat = 190,
        baseHeight: CGFloat = 38,
        scale: CGFloat = 1.0,
        isDynamicIsland: Bool = false
    ) {
        self.liveActivityContent = liveActivityContent
        self.alertContent = temporaryNotificationContent
        self.isExpanded = isLiveActivityExpanded
        self.baseWidth = baseWidth
        self.baseHeight = baseHeight
        self.scale = scale
        self.isDynamicIsland = isDynamicIsland
    }

    static func == (lhs: NotchModel, rhs: NotchModel) -> Bool {
        lhs.content?.id == rhs.content?.id &&
        lhs.isExpanded == rhs.isExpanded &&
        lhs.baseWidth == rhs.baseWidth &&
        lhs.baseHeight == rhs.baseHeight &&
        lhs.scale == rhs.scale &&
        lhs.isDynamicIsland == rhs.isDynamicIsland &&
        lhs.updateToken == rhs.updateToken
    }
}

