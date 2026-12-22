import Foundation
import ZTronObservation

public final class SuggestionInteractionsManager: MSAInteractionsManager, @unchecked Sendable {
    weak private var owner: (any AnySuggestionModel)?
    weak private var mediator: MSAMediator?
    
    public init(owner: any AnySuggestionModel, mediator: MSAMediator) {
        self.owner = owner
        self.mediator = mediator
    }
    
    public func peerDiscovered(eventArgs: ZTronObservation.BroadcastArgs) {
        guard let owner = self.owner else { return }
        
        if let fragmentModel = eventArgs.getSource() as? DrawingFragmentModel {
            mediator?.signalInterest(owner, to: fragmentModel)
        }
    }
    
    public func peerDidAttach(eventArgs: ZTronObservation.BroadcastArgs) {
        
    }
    
    public func notify(args: ZTronObservation.BroadcastArgs) {
        if let fragmentModel = args.getSource() as? DrawingFragmentModel {
            self.updateIfNeeded(from: fragmentModel)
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
    
    private final func updateIfNeeded(from fragmentModel: DrawingFragmentModel) -> Void {
        guard let owner = self.owner else { return }
        
        switch fragmentModel.lastAction {
        case .ready:
            break
            
        case .stroking:
            owner.onStrokeBegan()
            
        case .strokingEnded:
            owner.updateSuggestions(for: fragmentModel.strokes) { [weak self, weak fragmentModel] in
                // The next stroke may have begun in the meantime.
                guard fragmentModel?.lastAction == .strokingEnded else { return }
                self?.owner?.onStrokeEnded()
            }
            
        case .countChanged:
            owner.updateSuggestions(for: fragmentModel.strokes, completion: nil)
        }
    }
}
