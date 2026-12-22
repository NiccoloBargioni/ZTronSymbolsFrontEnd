import SwiftUI
import ZTronObservation
import ZTronSymbolsFrontEnt

/// The models live as long as the screen. The holder publishes nothing, so they don't refresh the whole screen when they change.
private final class ClassifierModels: ObservableObject {
    let mediator = MSAMediator()
    let page = DrawingPageModel()
    let fragment = DrawingFragmentModel()
    let suggestions = SuggestionsModel<Alphabet>(
        autoAssignToMostLikely: true,
        timeBeforeAutoassign: .milliseconds(500),
        autoacceptMinPrecision: 0.4,
        autoAcceptMinSeparation: 0.05
    )
}

struct ClassifierDemoView: View {
    @StateObject private var models = ClassifierModels()
    @State private var acceptedLetters: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            CanvaClassifierView(
                mediator: models.mediator,
                trainingSet: UppercaseAlphabetTraining.trainingData,
                pageModel: models.page,
                fragmentModel: models.fragment,
                suggestionsModel: models.suggestions
            ) { score in
                Text(score.identifier.rawValue)
                    .font(.largeTitle.weight(.black))
                    .frame(width: 44.0, height: 44.0)
            }
            .clearOnSuggestionAccepted()
            .onSuggestionAccepted { score in
                acceptedLetters += score.identifier.rawValue
            }
            .limitSuggestions(max: 3)

            Text(acceptedLetters.isEmpty ? "Draw an uppercase letter" : acceptedLetters)
                .font(.title2)
                .frame(maxWidth: .infinity)
                .padding()
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle("Canvas Classifier")
        .task {
            if models.page.getDelegate() == nil {
                models.page.setDelegate(DrawingPageDelegate(mediator: models.mediator, owner: models.page))
            }

            if models.fragment.getDelegate() == nil {
                models.fragment.setDelegate(DrawingFragmentDelegate(mediator: models.mediator, owner: models.fragment))
            }

            if models.suggestions.getDelegate() == nil {
                models.suggestions.setDelegate(SuggestionInteractionsManager(owner: models.suggestions, mediator: models.mediator))
            }
        }
        .onDisappear {
            models.page.setDelegate(nil)
            models.fragment.setDelegate(nil)
            models.suggestions.setDelegate(nil)
        }
    }
}
