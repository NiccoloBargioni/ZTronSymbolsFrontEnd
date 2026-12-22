import Foundation
import Testing
import ZTronObservation
import ZTronSymbolsClassifier
@testable import ZTronSymbolsFrontEnt

/// Writes down what the canvas tells it.
final class SuggestionsSpy: AnySuggestionModel, @unchecked Sendable {
    enum Call: Equatable {
        case strokeBegan
        case update(strokesCount: Int)
        case strokeEnded
    }

    let id: String = "suggestions spy"
    private(set) var calls: [Call] = []
    private(set) var trainedExamplesCount: Int = 0
    private(set) var estimatesCount: Int = 0
    private var delegate: (any MSAInteractionsManager)? = nil {
        willSet { self.delegate?.detach(or: .fail) }
        didSet { self.delegate?.setup(or: .replace) }
    }

    func getDelegate() -> (any InteractionsManager)? { return self.delegate }
    func setDelegate(_ interactionsManager: (any InteractionsManager)?) { self.delegate = interactionsManager as? any MSAInteractionsManager }
    static func == (lhs: SuggestionsSpy, rhs: SuggestionsSpy) -> Bool { return lhs === rhs }
    func hash(into hasher: inout Hasher) { hasher.combine(self.id) }

    func takeCalls() -> [Call] {
        defer { self.calls = [] }
        return self.calls
    }

    func addTrainingPoint(example: Strokes, class: Alphabet) { self.trainedExamplesCount += 1 }
    func estimatePrecisions(trainingSet: [Alphabet: [[Stroke]]]) { self.estimatesCount += 1 }
    func onStrokeBegan() { self.calls.append(.strokeBegan) }
    func onStrokeEnded() { self.calls.append(.strokeEnded) }
    func updateSuggestions(for test: Strokes, completion: (@Sendable () -> Void)?) {
        self.calls.append(.update(strokesCount: test.count))
        completion?()
    }
    func getSuggestions() -> [Score<Alphabet>] { return [] }
    func onSuggestionAccepted(_: ((Score<Alphabet>) -> Void)?) {  }
    func getEstimatedPrecision(for symbol: Alphabet) -> Double? { return nil }
    func onDisambiguationNeeded(_: @escaping ([Score<Alphabet>]) -> Void) {  }
}

/// The models of one screen, connected as a host connects them.
@MainActor final class Screen<S: AnySuggestionModel> {
    let mediator = MSAMediator()
    let page = DrawingPageModel()
    let fragment = DrawingFragmentModel()
    let suggestions: S

    init(suggestions: S) {
        self.suggestions = suggestions
        self.page.setDelegate(DrawingPageDelegate(mediator: self.mediator, owner: self.page))
        self.fragment.setDelegate(DrawingFragmentDelegate(mediator: self.mediator, owner: self.fragment))
        self.suggestions.setDelegate(SuggestionInteractionsManager(owner: self.suggestions, mediator: self.mediator))
    }

    func draw(_ strokes: Strokes) {
        for stroke in strokes {
            self.fragment.beginStroking()
            self.fragment.addStroke(stroke)
            self.fragment.endStroking()
        }
    }
}

/// The limit only decides how long a failure takes, so it leaves time for a busy computer.
@MainActor func wait(upTo seconds: Double = 40, until condition: () -> Bool, sourceLocation: SourceLocation = #_sourceLocation) async throws {
    let deadline = Date().addingTimeInterval(seconds)

    while !condition() {
        try #require(Date() < deadline, "It never happened", sourceLocation: sourceLocation)
        try await Task.sleep(nanoseconds: 5_000_000)
    }
}
