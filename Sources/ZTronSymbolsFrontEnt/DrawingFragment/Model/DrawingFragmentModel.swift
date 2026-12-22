import Combine
import Foundation
import ZTronObservation
import ZTronSymbolsClassifier

/// The drawing on the canvas. Use it on the main thread.
///
/// Nothing in here is `@Published`, on purpose. A view that owns this model as a `@StateObject` is evaluated again, with everything in it,
/// whenever the model publishes, and a finger moves up to 120 times a second. The canvas keeps the stroke that is being drawn to itself, and hands it
/// over once it is finished. The other components learn about it from the mediator, with one notification per change.
public final class DrawingFragmentModel: ObservableObject, Component, @unchecked Sendable {
    public var id: String = "Drawing Fragment Model"
    @InteractionsManaging(setupOr: .replace, detachOr: .fail) private var delegate: (any MSAInteractionsManager)? = nil
    
    /// The finished strokes, with coordinates between 0 and 1.
    private(set) internal var strokes: [[CGPoint]] = .init()
    private(set) internal var lastAction: FragmentLastAction = .ready
    
    /// Tells the canvas to draw what is left of `strokes`.
    internal let didRemoveStrokes: PassthroughSubject<StrokeRemoval, Never> = .init()

    public init() {
    
    }
    
    public func getDelegate() -> (any ZTronObservation.InteractionsManager)? {
        return self.delegate
    }
    
    public func setDelegate(_ interactionsManager: (any ZTronObservation.InteractionsManager)?) {
        guard let manager = interactionsManager as? any MSAInteractionsManager else {
            if interactionsManager != nil {
                fatalError("Expected interactions manager of type \(String(describing: MSAInteractionsManager.self))")
            } else {
                self.delegate = nil
                return
            }
        }
        
        self.delegate = manager
    }
    
    public static func == (lhs: DrawingFragmentModel, rhs: DrawingFragmentModel) -> Bool {
        return lhs.id == rhs.id
    }
    
    public func hash(into hasher: inout Hasher) {
        hasher.combine(self.id)
    }
    
    public final func clear() -> Void {
        self.strokes.removeAll()
        self.didRemoveStrokes.send(.all)
        self.report(.countChanged)
    }
    
    
    public final func undoLastStroke() -> Void {
        guard !self.strokes.isEmpty else { return }
        
        self.strokes.removeLast()
        self.didRemoveStrokes.send(.last)
        self.report(.countChanged)
    }
    
    /// A finger touched the canvas.
    internal final func beginStroking() -> Void {
        self.report(.stroking)
    }
    
    /// Adds a finished stroke. A finger that leaves the canvas and comes back draws several of them, and `endStroking()` reports them together.
    internal final func addStroke(_ stroke: [CGPoint]) -> Void {
        self.strokes.append(stroke)
    }
    
    /// The finger that drew the last strokes left the screen.
    internal final func endStroking() -> Void {
        self.report(.strokingEnded)
    }
    
    /// Something other than the user ended the last strokes.
    internal final func interruptStroking() -> Void {
        self.report(.countChanged)
    }
    
    private final func report(_ action: FragmentLastAction) -> Void {
        self.lastAction = action
        self.pushNotification()
    }
}

internal enum FragmentLastAction {
    case ready
    case stroking
    case strokingEnded
    case countChanged
}

internal enum StrokeRemoval {
    case all
    case last
}
