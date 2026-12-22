import Foundation
import ZTronObservation

public class AutographViewModel<S: AnySuggestionModel & ObservableObject>: MSAInteractionsManager, @unchecked Sendable {
    weak private var mediator: MSAMediator? = nil
    weak private var owner: AutographViewController<S>? = nil
    
    public init(owner: AutographViewController<S>, mediator: MSAMediator) {
        self.owner = owner
        self.mediator = mediator
    }
    
    public func peerDiscovered(eventArgs: ZTronObservation.BroadcastArgs) {
        guard let owner = self.owner else { return }
        
        if let drawingPage = eventArgs.getSource() as? DrawingPageModel {
            self.mediator?.signalInterest(owner, to: drawingPage)
        }
    }
    
    public func peerDidAttach(eventArgs: ZTronObservation.BroadcastArgs) {
        
    }
    
    public func notify(args: ZTronObservation.BroadcastArgs) {
        guard let owner = self.owner else { return }
        
        if let drawingPage = args.getSource() as? DrawingPageModel {
            if drawingPage.lastAction == .save {
                let canvas: any AutographSaving = owner
                
                // Notifications arrive on the thread that sends them. On the main one, save before anything else can change the drawing.
                if Thread.isMainThread {
                    MainActor.assumeIsolated { canvas.save() }
                } else {
                    DispatchQueue.main.async { canvas.save() }
                }
            }
        }
    }
    
    public func willCheckout(args: ZTronObservation.BroadcastArgs) {
        
    }
    
    public func getOwner() -> (any ZTronObservation.Component)? {
        return self.owner
    }
    
    public func getMediator() -> (any ZTronObservation.Mediator)? {
        return self.mediator
    }
    
}
