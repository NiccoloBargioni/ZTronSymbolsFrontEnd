import UIKit

/// Follows one finger from the moment it touches the view.
///
/// It begins at once, before the scroll view around the canvas can take the touch for itself.
internal final class StrokeGestureRecognizer: UIGestureRecognizer {
    private var finger: UITouch? = nil
    private var locations: [CGPoint] = []
    
    /// Where the finger was since the last call, in the view's coordinates. The screen can report several locations per frame.
    internal func takeLocations() -> [CGPoint] {
        defer { self.locations.removeAll(keepingCapacity: true) }
        return self.locations
    }
    
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        for touch in touches {
            if self.finger == nil {
                self.finger = touch
                self.locations = [touch.location(in: self.view)]
                self.state = .began
            } else {
                self.ignore(touch, for: event)
            }
        }
    }
    
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let finger = self.finger, touches.contains(finger) else { return }
        
        for touch in event.coalescedTouches(for: finger) ?? [finger] {
            self.locations.append(touch.location(in: self.view))
        }
        
        self.state = .changed
    }
    
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let finger = self.finger, touches.contains(finger) else { return }
        self.state = .ended
    }
    
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let finger = self.finger, touches.contains(finger) else { return }
        self.state = .cancelled
    }
    
    override func reset() {
        super.reset()
        self.finger = nil
        self.locations.removeAll()
    }
}
