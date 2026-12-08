import Foundation

struct NotchScreenSelectionPreferences: Equatable {
    let displayLocation: NotchDisplayLocation
    let preferredDisplayUUID: String?
    let allowsAutomaticDisplaySwitching: Bool
}
