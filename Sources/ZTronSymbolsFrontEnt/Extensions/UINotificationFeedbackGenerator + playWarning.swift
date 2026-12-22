import UIKit

extension UINotificationFeedbackGenerator {
    static func playWarning() -> Void {
        let warningFeedback = UINotificationFeedbackGenerator()
        warningFeedback.prepare()
        warningFeedback.notificationOccurred(.warning)
    }
}
