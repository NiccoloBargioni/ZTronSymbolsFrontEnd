import ZTronObservation
import UIKit
import SwiftUI
import ZTronTheme

public struct AutographView<S: AnySuggestionModel & ObservableObject>: UIViewControllerRepresentable {
    private let mediator: MSAMediator
    private let model: DrawingFragmentModel
    private let suggestionsModel: S
    private let theme: any ZTronTheme
    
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
        return AutographViewController(
            mediator: self.mediator,
            fragmentModel: self.model,
            suggestionsModel: self.suggestionsModel,
            theme: self.theme
        )
    }
    
    public func updateUIViewController(_ uiViewController: AutographViewController<S>, context: Context) {
        uiViewController.apply(theme: self.theme)
    }
}
