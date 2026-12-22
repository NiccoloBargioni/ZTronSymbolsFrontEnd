import Combine
import UIKit

/// Shows the strokes of a `DrawingFragmentModel`, and lets a finger add to them.
///
/// While the finger moves, this view works alone: it draws the new end of the line, and nothing around it hears of that.
/// The model gets the stroke once it is finished.
internal final class StrokeCanvasView: UIView {
    private static let lineWidth: CGFloat = 2.0
    /// How far a line can reach beyond its points: a sharp corner ends in a point up to ten line widths long, half of it on the outside. One more for the soft edge.
    private static let reach: CGFloat = 10.0 * lineWidth / 2.0 + 1.0
    
    internal var model: DrawingFragmentModel {
        didSet {
            guard self.model !== oldValue else { return }
            self.dropCurrentStroke()
            self.observeModel()
            self.setNeedsDisplay()
        }
    }
    
    internal var strokeColor: UIColor = .label {
        didSet {
            guard self.strokeColor != oldValue else { return }
            self.setNeedsDisplay()
        }
    }
    
    internal var didEndStroking: (() -> Void)? = nil
    
    /// The stroke that the finger draws right now, with coordinates between 0 and 1.
    private var currentStroke: [CGPoint] = []
    /// Whether the finger finished a stroke since it touched the canvas. It can do so by leaving the canvas.
    private var hasFinishedStrokes: Bool = false
    private var modelObserver: AnyCancellable? = nil
    
    internal init(model: DrawingFragmentModel) {
        self.model = model
        super.init(frame: .zero)
        
        self.isOpaque = false
        self.backgroundColor = .clear
        // The strokes stretch with the canvas.
        self.contentMode = .redraw
        self.addGestureRecognizer(StrokeGestureRecognizer(target: self, action: #selector(self.fingerDidMove(_:))))
        self.observeModel()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func observeModel() {
        self.modelObserver = self.model.didRemoveStrokes.sink { [weak self] removal in
            if removal == .all {
                self?.dropCurrentStroke()
            }
            
            self?.setNeedsDisplay()
        }
    }
    
    // MARK: - Finger
    
    @objc private func fingerDidMove(_ recognizer: StrokeGestureRecognizer) {
        switch recognizer.state {
        case .began:
            self.beginStroking()
            self.extendStroke(to: recognizer.takeLocations())
            
        case .changed:
            self.extendStroke(to: recognizer.takeLocations())
            
        case .ended:
            self.extendStroke(to: recognizer.takeLocations())
            self.endStroking()
            
        default:
            self.interruptStroking()
        }
    }
    
    internal func beginStroking() {
        self.dropCurrentStroke()
        self.model.beginStroking()
    }
    
    internal func extendStroke(to locations: [CGPoint]) {
        for location in locations {
            guard self.bounds.contains(location) else {
                // The stroke ends at the edge. If the finger comes back, it begins another one.
                self.finishStroke()
                continue
            }
            
            let point = CGPoint(x: location.x / self.bounds.width, y: location.y / self.bounds.height)
            guard point != self.currentStroke.last else { continue }
            
            if let previous = self.currentStroke.last {
                self.setNeedsDisplay(self.area(from: self.location(of: previous), to: location))
            }
            
            self.currentStroke.append(point)
        }
    }
    
    internal func endStroking() {
        self.finishStroke()
        
        // A tap leaves the drawing as it was.
        if self.hasFinishedStrokes {
            self.model.endStroking()
        }
        
        self.didEndStroking?()
    }
    
    /// The system took the touch away, for an alert for example. What was drawn stays, but the user did not say that it is finished.
    internal func interruptStroking() {
        self.finishStroke()
        
        if self.hasFinishedStrokes {
            self.model.interruptStroking()
        }
        
        self.didEndStroking?()
    }
    
    private func finishStroke() {
        // It takes two points to make a line.
        if self.currentStroke.count > 1 {
            self.model.addStroke(self.currentStroke)
            self.hasFinishedStrokes = true
        }
        
        self.currentStroke.removeAll()
    }
    
    private func dropCurrentStroke() {
        self.currentStroke.removeAll()
        self.hasFinishedStrokes = false
    }
    
    // MARK: - Drawing
    
    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        
        for stroke in self.model.strokes {
            self.addLines(of: stroke, near: rect, to: context)
        }
        
        self.addLines(of: self.currentStroke, near: rect, to: context)
        
        context.setStrokeColor(self.strokeColor.cgColor)
        context.setLineWidth(Self.lineWidth)
        context.strokePath()
    }
    
    /// Adds the lines of `stroke` that can be seen in `rect`. While a finger draws, that is a handful of them, however long the drawing is.
    private func addLines(of stroke: [CGPoint], near rect: CGRect, to context: CGContext) {
        guard var start = stroke.first.map(self.location(of:)) else { return }
        var isPenDown = false
        
        for point in stroke.dropFirst() {
            let end = self.location(of: point)
            
            // Of two lines that meet near `rect` both are near it, so the corner between them is always drawn.
            if self.area(from: start, to: end).intersects(rect) {
                if !isPenDown {
                    context.move(to: start)
                }
                
                context.addLine(to: end)
                isPenDown = true
            } else {
                isPenDown = false
            }
            
            start = end
        }
    }
    
    /// Everything that the line between two locations, and the corners at its ends, can cover.
    internal func area(from start: CGPoint, to end: CGPoint) -> CGRect {
        return CGRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: abs(end.x - start.x),
            height: abs(end.y - start.y)
        ).insetBy(dx: -Self.reach, dy: -Self.reach)
    }
    
    private func location(of point: CGPoint) -> CGPoint {
        return CGPoint(x: point.x * self.bounds.width, y: point.y * self.bounds.height)
    }
}
