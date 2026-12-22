import SwiftUI
import ZTronObservation
import ZTronSymbolsClassifier
import Combine
import ZTronTheme

public struct CanvaClassifierView<
    S: AnySuggestionModel & ObservableObject,
    V: View
>: View {
    @ObservedObject private var pageModel: DrawingPageModel
    @ObservedObject private var fragmentModel: DrawingFragmentModel
    @ObservedObject private var suggestionsModel: S
    private let mediator: MSAMediator
    
    @State private var suggestions: [Score<S.H>] = []
    private var viewForSuggestion: ((Score<S.H>) -> V)? = nil
    private var onSuggestionAcceptedAction: ((Score<S.H>) -> Void)? = nil
    private var limitSuggestions: Int? = nil
    
    private let trainingSet: [S.H: [Strokes]]
    private var shouldClearOnSuggestionAccepted: Bool = false

    private let precisions: [S.H: Double] = [:]
    
    @State private var suggestionsThatNeedDisambiguation: [Score<S.H>] = .init()
    @State private var showDisambiguationToast: Bool = false
    
    internal let sendClearPublisher: PassthroughSubject<Void, Never> = .init()
    @EnvironmentObject private var themeProvider: ZTronThemeProvider
    
    public init(
        mediator: MSAMediator,
        trainingSet: [S.H: [Strokes]],
        pageModel: DrawingPageModel,
        fragmentModel: DrawingFragmentModel,
        suggestionsModel: S,
        @ViewBuilder viewForSuggestion: @escaping (Score<S.H>) -> V
    ) {
        self._pageModel = ObservedObject(wrappedValue: pageModel)
        self._fragmentModel = ObservedObject(wrappedValue: fragmentModel)
        self._suggestionsModel = ObservedObject(wrappedValue: suggestionsModel)
        self.viewForSuggestion = viewForSuggestion
        self.trainingSet = trainingSet
        self.mediator = mediator
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AutographView(
                mediator: self.mediator,
                fragmentModel: self.fragmentModel,
                suggestionsModel: self.suggestionsModel,
                theme: self.themeProvider.getTheme()
            )
            .overlay(alignment: .bottom) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .center, spacing: 18) {
                        if self.suggestionsModel.getSuggestions().count > 0 {
                            ForEach(
                                self.suggestions
                                    .prefix(max(0, min(self.suggestions.count, self.limitSuggestions ?? self.suggestions.count))),
                                id: \.self
                            ) { suggestion in
                                Button {
                                    self.onSuggestionAcceptedAction?(suggestion)
                                } label: {
                                    if let viewForSuggestion = viewForSuggestion {
                                        viewForSuggestion(suggestion)
                                    } else {
                                        Text("\(String(describing: suggestion.id))")
                                    }
                                }
                                .tint(.primary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .onChange(of: self.suggestionsModel.getSuggestions()) { newSuggestionsSet in
                self.suggestions = newSuggestionsSet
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
                self.onSuggestionAcceptedAction?(score)
            }
            
            self.suggestionsModel.onDisambiguationNeeded { ambiguousSet in
                self.suggestionsThatNeedDisambiguation = ambiguousSet
            }
        }
        .task {
            for symbol in self.trainingSet.keys {
                for strokes in self.trainingSet[symbol]! {
                    self.suggestionsModel.addTrainingPoint(
                        example: strokes,
                        class: symbol
                    )
                }
            }
            
            self.suggestionsModel.estimatePrecisions(trainingSet: self.trainingSet)
        }
        .onChange(of: self.suggestionsThatNeedDisambiguation) { newSet in
            if newSet.count > 0 {
                UINotificationFeedbackGenerator.playWarning()
                
                DispatchQueue.main.async {
                    self.showDisambiguationToast = true
                }
            }
        }
        .confirmationDialog(
            "Select suggestion that best fits",
            isPresented: self.$showDisambiguationToast
        ) {
            ForEach(self.suggestionsThatNeedDisambiguation, id: \.identifier) { suggestion in
                Button("\(suggestion.identifier)") {
                    self.onSuggestionAcceptedAction?(suggestion)
                }
            }
        }
        .onReceive(self.sendClearPublisher.receive(on: RunLoop.main)) { _ in
            self.pageModel.sendClear()
        }
    }
    
    public func onSuggestionAccepted(_ action: @escaping (Score<S.H>) -> Void) -> Self {
        var copy = self
        copy.onSuggestionAcceptedAction = { (score: Score<S.H>) in 
            if self.shouldClearOnSuggestionAccepted {
                self.pageModel.sendClear()
            }
            
            action(score)
        }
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

extension Score: @retroactive Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(self.id)
    }
}

