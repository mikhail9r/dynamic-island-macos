import SwiftUI

struct NotchAnimations {

    let hideContent: Animation

    let showContent: Animation

    let expandLiveActivity: Animation

    let collapseLiveActivity: Animation

    let updateContent: Animation

    let stretchReset: Animation

    let focusDismissBounce: Animation

    let strokeVisibility: Animation

    let notchVisibility: Animation

    let transitionDelay: TimeInterval

    let queuePacingDelay: TimeInterval

    static let animations: Self = {

        let expandResponse: Double = 0.38
        let expandDamping: Double = 0.85

        let collapseResponse: Double = 0.42
        let collapseDamping: Double = 0.86

        let contentResponse: Double = 0.4
        let contentDamping: Double = 0.85

        let gestureResponse: Double = 0.36
        let gestureDamping: Double = 0.8
        
        let blendDuration: Double = 0.3
        let transitionDelay: Double = 0.3
        let queuePacingDelay: Double = 0.3
        
        return Self(
            hideContent: .spring(response: collapseResponse, dampingFraction: collapseDamping, blendDuration: blendDuration),
            showContent: .spring(response: contentResponse, dampingFraction: contentDamping, blendDuration: blendDuration),
            
            expandLiveActivity: .spring(response: expandResponse, dampingFraction: expandDamping, blendDuration: blendDuration),
            collapseLiveActivity: .spring(response: collapseResponse, dampingFraction: collapseDamping, blendDuration: blendDuration),
            
            updateContent: .spring(response: contentResponse, dampingFraction: contentDamping),
            stretchReset: .spring(response: gestureResponse, dampingFraction: gestureDamping),
            focusDismissBounce: .spring(response: gestureResponse, dampingFraction: gestureDamping),
            strokeVisibility: .spring(response: contentResponse, dampingFraction: contentDamping),
            notchVisibility: .spring(response: contentResponse, dampingFraction: contentDamping),
            
            transitionDelay: transitionDelay,
            queuePacingDelay: queuePacingDelay
        )
    }()
}
