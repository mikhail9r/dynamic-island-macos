import SwiftUI

struct OnboardingNotchFirstStepView: View {
    @StateValue private var imageAppear = false
    
    var body: some View {
        ZStack {
            AnimateImage(name: "welcome")
                .frame(width: 180, height: 60)
                .id(imageAppear)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                imageAppear = true
            }
        }
    }
}
