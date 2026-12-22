import UIKit
import SwiftUI
import ZTronObservation
import ZTronTheme

/// An `AutographViewController`, whatever its suggestions come from.
@MainActor internal protocol AutographSaving: AnyObject, Sendable {
    func save()
}

public final class AutographViewController<S: AnySuggestionModel & ObservableObject>: UIViewController, Component, AutographSaving {
    nonisolated(unsafe) public var id: String = "Autograph ViewController"
    
    /// The object behind `@InteractionsManaging`. The property wrapper itself would tie the delegate to the main actor, and `Component` doesn't allow that.
    nonisolated(unsafe) private let interactionsManager = InteractionsManaging(wrappedValue: nil, setupOr: .replace, detachOr: .fail)
    
    private let canvas: StrokeCanvasView
    
    public init(
        mediator: MSAMediator,
        fragmentModel: DrawingFragmentModel,
        suggestionsModel: S,
        theme: any ZTronTheme
    ) {
        self.canvas = StrokeCanvasView(model: fragmentModel)
        
        super.init(nibName: nil, bundle: nil)
        self.apply(theme: theme)
        self.interactionsManager.wrappedValue = AutographViewModel(owner: self, mediator: mediator)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    public override func loadView() {
        self.view = self.canvas
    }
    
    internal func apply(theme: any ZTronTheme) {
        self.canvas.backgroundColor = .fromTheme(theme.colorSet, color: \.visitedMaterial)
        self.canvas.strokeColor = .fromTheme(theme.colorSet, color: \.sunsetSky)
    }
    
    public func save() {
        
        UIGraphicsBeginImageContext(self.view.bounds.size)

        if let context = UIGraphicsGetCurrentContext() {
            self.view.layer.render(in: context)
            
            let image = UIGraphicsGetImageFromCurrentImageContext()
            UIGraphicsEndImageContext()
            
            if let image = image {
                UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
            }
        }
    }
    
    nonisolated public func getDelegate() -> (any ZTronObservation.InteractionsManager)? {
        return self.interactionsManager.wrappedValue
    }

    nonisolated public func setDelegate(_ interactionsManager: (any ZTronObservation.InteractionsManager)?) {
        guard let manager = interactionsManager as? any MSAInteractionsManager else {
            if interactionsManager != nil {
                fatalError("Expected interactions manager of type \(String(describing: MSAInteractionsManager.self))")
            } else {
                self.interactionsManager.wrappedValue = nil
                return
            }
        }
        
        self.interactionsManager.wrappedValue = manager
    }

}
