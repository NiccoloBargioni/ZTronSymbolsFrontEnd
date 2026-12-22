import Foundation
import ZTronSymbolsClassifier
import ZTronObservation

/// Suggests symbols for the drawing and, if asked to, accepts the most likely one by itself.
///
/// Use it on the main thread. Training, classifying and estimating precisions run on other threads, and their results come back to the main thread.
public final class SuggestionsModel<H: Hashable & Sendable>: ObservableObject, AnySuggestionModel, @unchecked Sendable {
    public var id: String = "suggestions model"
    @Published private(set) internal var suggestions: [Score<H>] = .init()
    @InteractionsManaging(setupOr: .ignore, detachOr: .ignore) private var delegate: (any MSAInteractionsManager)? = nil
    
    private let classifier = Classifier<H>(samplelimit: Int.max - 1)
    /// Runs one thing at a time, so that a drawing is only classified once the training is done.
    private let classifierQueue = DispatchQueue(label: "ZTronSymbolsFrontEnt.classifier", qos: .userInitiated)
    /// How many drawings there were to classify so far. A result for any but the last one is out of date.
    private var requestsCount: Int = 0
    
    private var trainingSet: [H: [Strokes]] = [:]
    private var precisions: [H: Double] = [:]
    /// `nil` unless the precisions are being estimated.
    private var precisionsEstimate: Task<Void, Never>? = nil
    
    private let shouldAutoassignToMostLikely: Bool
    private let timeBeforeAutoassign: DispatchTimeInterval
    private var autoassignWorkItem: DispatchWorkItem? = nil
    /// Whether the time before autoassign is over, but the precisions are not there yet.
    private var isAutoassignOverdue: Bool = false
    private var onSuggestionAcceptedAction: ((Score<H>) -> Void)? = nil
    private let autoacceptMinPrecision: Double
    private let autoacceptMinSeparation: Double
    private var onDisambiguationNeededAction: (([Score<H>]) -> Void)?
    
    public init(
        autoAssignToMostLikely: Bool = false,
        timeBeforeAutoassign: DispatchTimeInterval = .seconds(2),
        autoacceptMinPrecision: Double = 0.0,
        autoAcceptMinSeparation: Double = 0.0
    ) {
        self.shouldAutoassignToMostLikely = autoAssignToMostLikely
        self.timeBeforeAutoassign = timeBeforeAutoassign
        self.autoacceptMinPrecision = autoacceptMinPrecision
        self.autoacceptMinSeparation = autoAcceptMinSeparation
    }
    
    deinit {
        self.precisionsEstimate?.cancel()
    }
    
    public func setDelegate(_ interactionsManager: (any ZTronObservation.InteractionsManager)?) {
        guard let interactionsManager = interactionsManager as? MSAInteractionsManager else {
            if interactionsManager == nil {
                self.delegate = nil
                return
            } else {
                fatalError("Expected interactions manager of type \(String(describing: MSAInteractionsManager.self))")
            }
        }
        
        self.delegate = interactionsManager
    }
    
    public func getDelegate() -> (any ZTronObservation.InteractionsManager)? {
        return self.delegate
    }
    
    public static func == (lhs: SuggestionsModel, rhs: SuggestionsModel) -> Bool {
        return lhs === rhs
    }
    
    public func hash(into hasher: inout Hasher) {
        hasher.combine(self.id)
    }

    public func updateSuggestions(
        for test: Strokes,
        completion: (@Sendable () -> Void)?
    ) {
        self.cancelAutoassign()
        self.requestsCount += 1
        
        guard test.count > 0 else {
            if !self.suggestions.isEmpty {
                self.suggestions = []
            }
            return
        }
        
        let request = self.requestsCount
        
        self.classifierQueue.async { [classifier, weak self] in
            let newSuggestions = classifier.classify(
                sampleType: StrokeSample.self,
                unknown: StrokeSample(strokes: test.sanitize())
            )
            
            DispatchQueue.main.async { [weak self] in
                guard let self = self, self.requestsCount == request else { return }
                self.suggestions = newSuggestions
                
                completion?()
            }
        }
    }
    
    /// Replaces what the model learned from an earlier training set. The same set again changes nothing.
    public final func train(with trainingSet: [H: [Strokes]]) {
        guard trainingSet != self.trainingSet else { return }
        
        let isFirst = self.trainingSet.isEmpty
        self.trainingSet = trainingSet
        
        self.classifierQueue.async { [classifier] in
            if !isFirst {
                classifier.removeAllSamples()
            }
            
            for (symbol, examples) in trainingSet {
                for example in examples {
                    // Not sanitized again: a second time would change them.
                    classifier.train(identifier: symbol, sample: StrokeSample(strokes: example))
                }
            }
        }
        
        self.estimatePrecisions(trainingSet: trainingSet)
    }
    
    public final func addTrainingPoint(example: Strokes, class: H) {
        self.classifier.train(identifier: `class`, sample: StrokeSample(strokes: example.sanitize()))
    }
    
    public final func getSuggestions() -> [Score<H>] {
        return self.suggestions
    }
    
    public final func onStrokeBegan() {
        self.cancelAutoassign()
    }
    
    public final func onStrokeEnded() {
        guard self.shouldAutoassignToMostLikely else { return }
        guard !self.suggestions.isEmpty else { return }
        
        self.cancelAutoassign()
        
        let autoassignWorkItem = DispatchWorkItem { [weak self] in
            self?.assignToMostLikely()
        }
        
        self.autoassignWorkItem = autoassignWorkItem
        
        DispatchQueue.main.asyncAfter(
            deadline: .now() + self.timeBeforeAutoassign,
            execute: autoassignWorkItem
        )
    }
    
    private final func cancelAutoassign() {
        self.autoassignWorkItem?.cancel()
        self.autoassignWorkItem = nil
        self.isAutoassignOverdue = false
    }
    
    private final func assignToMostLikely() {
        // Without the precisions, any guess would be accepted.
        guard self.precisionsEstimate == nil else {
            self.isAutoassignOverdue = true
            return
        }
        
        guard let mostLikelySymbol = self.suggestions.first else { return }
        
        guard let precisionOfMostLikelySymbol = self.precisions[mostLikelySymbol.identifier] else {
            self.onSuggestionAcceptedAction?(mostLikelySymbol)
            return
        }
        
        guard precisionOfMostLikelySymbol >= self.autoacceptMinPrecision else { return }
        
        if self.suggestions.count > 1 && abs(self.suggestions[0].score - self.suggestions[1].score) < self.autoacceptMinSeparation {
            self.onDisambiguationNeededAction?(Array(self.suggestions.prefix(2)))
        } else {
            self.onSuggestionAcceptedAction?(mostLikelySymbol)
        }
    }
    
    public func onSuggestionAccepted(_ action: ((Score<H>) -> Void)?) {
        self.onSuggestionAcceptedAction = action
    }

    /// Estimates the precisions in the background. Until they are there, no suggestion is accepted automatically.
    public func estimatePrecisions(trainingSet: [H: [[Stroke]]]) {
        self.precisionsEstimate?.cancel()
        
        self.precisionsEstimate = Task.detached(priority: .utility) { [classifier, weak self] in
            let trainingSetOfSamples = trainingSet.mapValues { examples in
                examples.map { StrokeSample(strokes: $0) }
            }
            
            guard let classifierMetrics = try? await classifier.kFoldCrossValidateInBackground(k: 10, from: trainingSetOfSamples) else { return }
            let updatedPrecisions = classifierMetrics.mapValues { $0.getMeanPrecision() }
            
            await MainActor.run { [weak self] in
                // Another estimate may have replaced this one while it waited for the main thread.
                guard let self = self, !Task.isCancelled else { return }
                self.precisions.merge(updatedPrecisions) { _, updated in updated }
                self.precisionsEstimate = nil
                
                if self.isAutoassignOverdue {
                    self.isAutoassignOverdue = false
                    self.assignToMostLikely()
                }
            }
        }
    }

    
    public func getEstimatedPrecision(for symbol: H) -> Double? {
        return self.precisions[symbol]
    }
    
    public func onDisambiguationNeeded(_ action: @escaping ([Score<H>]) -> Void) {
        self.onDisambiguationNeededAction = action
    }
}
