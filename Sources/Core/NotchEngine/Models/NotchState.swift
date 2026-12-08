import Foundation

enum NotchState {

    case showLiveActivity(NotchContentProtocol)

    case hideLiveActivity(id: String)

    case dismissLiveActivity(id: String)

    case showTemporaryNotification(NotchContentProtocol, duration: TimeInterval)

    case hideTemporaryNotification(id: String)

    case hide
}
