import SwiftUI
import ZTronObservation
import ZTronSymbolsClassifier
import ZTronTheme

/// A canvas that suggests which symbol the user drew.
///
/// It needs a `ZTronThemeProvider` in the environment, and models that outlive it. Keep the models in an object that publishes nothing: with a `@StateObject`
/// for each of them, the view that owns them is evaluated again whenever the suggestions change, together with everything else in it.
public struct CanvaClassifierView<
    S: AnySuggestionModel & ObservableObject,
    V: View
>: View {
    @ObservedObject private var pageModel: DrawingPageModel
    @ObservedObject private var suggestionsModel: S
    private let fragmentModel: DrawingFragmentModel
    private let mediator: MSAMediator
    
    private var viewForSuggestion: ((Score<S.H>) -> V)
    private var onSuggestionAcceptedAction: ((Score<S.H>) -> Void)? = nil
    private var limitSuggestions: Int? = nil
    
    private let trainingSet: [S.H: [Strokes]]
    private var shouldClearOnSuggestionAccepted: Bool = false
    
    @State private var suggestionsThatNeedDisambiguation: [Score<S.H>] = .init()
    @State private var showDisambiguationToast: Bool = false
    
    @EnvironmentObject private var themeProvider: ZTronThemeProvider
    
    /// - Parameter trainingSet: Drawings of each symbol that went through `sanitize()` once, like `UppercaseAlphabetTraining.trainingData`.
    public init(
        mediator: MSAMediator,
        trainingSet: [S.H: [Strokes]],
        pageModel: DrawingPageModel,
        fragmentModel: DrawingFragmentModel,
        suggestionsModel: S,
        @ViewBuilder viewForSuggestion: @escaping (Score<S.H>) -> V
    ) {
        self._pageModel = ObservedObject(wrappedValue: pageModel)
        self._suggestionsModel = ObservedObject(wrappedValue: suggestionsModel)
        self.fragmentModel = fragmentModel
        self.viewForSuggestion = viewForSuggestion
        self.trainingSet = trainingSet
        self.mediator = mediator
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The colour takes all the space on offer, and the canvas gets the same. A view controller alone would leave its size to the version of iOS.
            Color.clear
                .overlay(
                    AutographView(
                        mediator: self.mediator,
                        fragmentModel: self.fragmentModel,
                        suggestionsModel: self.suggestionsModel,
                        theme: self.themeProvider.getTheme()
                    )
                )
                .overlay(alignment: .bottom) {
                    self.suggestions
                }
            
            HStack(alignment: .center, spacing: 0) {
                Button {
                    self.pageModel.sendClear()
                } label: {
                    Image(systemName: "eraser.fill")
                        .font(.system(size: 18, weight: .medium))
                        .padding()
                }
                
                Button {
                    self.pageModel.sendUndoLastStroke()
                } label: {
                    Image(systemName: "arrow.uturn.left")
                        .font(.system(size: 18, weight: .medium))
                        .padding()
                }
                .disabled(self.pageModel.isUndoButtonDisabled)
            }
            .tint(.primary)
        }
        .task {
            self.suggestionsModel.onSuggestionAccepted { score in
                self.accept(score)
            }
            
            self.suggestionsModel.onDisambiguationNeeded { ambiguousSet in
                self.disambiguate(ambiguousSet)
            }
            
            self.suggestionsModel.train(with: self.trainingSet)
        }
        .confirmationDialog(
            "Select suggestion that best fits",
            isPresented: self.$showDisambiguationToast
        ) {
            ForEach(self.suggestionsThatNeedDisambiguation, id: \.identifier) { suggestion in
                Button(String(describing: suggestion.identifier)) {
                    self.accept(suggestion)
                }
            }
        }
    }
    
    private var suggestions: some View {
        let suggestions = self.suggestionsModel.getSuggestions()
        
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .center, spacing: 18) {
                // Identified by symbol: the scores differ after each stroke, and new identities would mean new views.
                ForEach(
                    suggestions.prefix(max(0, self.limitSuggestions ?? suggestions.count)),
                    id: \.identifier
                ) { suggestion in
                    Button {
                        self.accept(suggestion)
                    } label: {
                        self.viewForSuggestion(suggestion)
                    }
                    .tint(.primary)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
    
    private func accept(_ suggestion: Score<S.H>) {
        if self.shouldClearOnSuggestionAccepted {
            self.pageModel.sendClear()
        }
        
        self.onSuggestionAcceptedAction?(suggestion)
    }
    
    private func disambiguate(_ ambiguousSet: [Score<S.H>]) {
        guard !ambiguousSet.isEmpty else { return }
        
        self.suggestionsThatNeedDisambiguation = ambiguousSet
        UINotificationFeedbackGenerator.playWarning()
        
        DispatchQueue.main.async {
            self.showDisambiguationToast = true
        }
    }
    
    public func onSuggestionAccepted(_ action: @escaping (Score<S.H>) -> Void) -> Self {
        var copy = self
        copy.onSuggestionAcceptedAction = action
        return copy
    }
    
    public func clearOnSuggestionAccepted(_ shouldClear: Bool = true) -> Self {
        var copy = self
        copy.shouldClearOnSuggestionAccepted = shouldClear
        return copy
    }
    
    public func limitSuggestions(max: Int?) -> Self {
        var copy = self
        copy.limitSuggestions = max
        return copy
    }
    
}


extension Score: @retroactive Identifiable {
    public var id: ID {
        return self.identifier
    }
}
