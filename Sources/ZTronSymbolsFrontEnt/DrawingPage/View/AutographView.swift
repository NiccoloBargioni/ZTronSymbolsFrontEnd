import ZTronObservation
import UIKit
import SwiftUI
import ZTronTheme

public struct AutographView<S: AnySuggestionModel & ObservableObject>: UIViewControllerRepresentable {
    weak private var mediator: MSAMediator?
    weak private var model: DrawingFragmentModel?
    weak private var suggestionsModel: S?
    private var theme: any ZTronTheme
    
    public init(
        mediator: MSAMediator,
        fragmentModel: DrawingFragmentModel,
        suggestionsModel: S,
        theme: any ZTronTheme = ZTronThemeProvider.default()
    ) {
        self.mediator = mediator
        self.model = fragmentModel
        self.suggestionsModel = suggestionsModel
        self.theme = theme
    }
    
    public func makeUIViewController(context: Context) -> AutographViewController<S> {
        guard let mediator = self.mediator else { fatalError() }
        guard let fragmentModel = self.model else { fatalError() }
        guard let suggestionsModel = self.suggestionsModel else { fatalError() }
        
        return AutographViewController(
            mediator: mediator,
            fragmentModel: fragmentModel,
            suggestionsModel: suggestionsModel,
            theme: self.theme
        )
    }
    
    public func updateUIViewController(_ uiViewController: AutographViewController<S>, context: Context) {
        
    }
}
