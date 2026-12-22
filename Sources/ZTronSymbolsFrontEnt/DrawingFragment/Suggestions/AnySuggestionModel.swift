import ZTronObservation
import ZTronSymbolsClassifier

/// Finds out which symbols the drawing could be. Everything in here is called on the main thread, so long work belongs somewhere else.
public protocol AnySuggestionModel: Component {
    associatedtype H: Hashable
    
    /// Learns a drawing as the user made it, before `sanitize()`.
    func addTrainingPoint(example: Strokes, class: H) -> Void
    /// Learns drawings that went through `sanitize()` before, and estimates the precision of each symbol. Called every time the canvas appears.
    func train(with trainingSet: [H: [Strokes]]) -> Void
    /// - Parameter completion: To be called on the main thread once the suggestions for `test` are there, unless the drawing changed in the meantime.
    func updateSuggestions(for test: Strokes, completion: (@Sendable () -> Void)?) -> Void
    func estimatePrecisions(trainingSet: [H: [[Stroke]]]) -> Void
    
    /// The user started to draw a stroke, so the drawing is not finished.
    func onStrokeBegan() -> Void
    /// The user finished a stroke, and its suggestions are there.
    func onStrokeEnded() -> Void
    func getSuggestions() -> [Score<H>]
    func onSuggestionAccepted(_:((Score<H>) -> Void)?)

    func getEstimatedPrecision(for symbol: H) -> Double?
    func onDisambiguationNeeded(_: @escaping ([Score<H>]) -> Void)
}

public extension AnySuggestionModel {
    func train(with trainingSet: [H: [Strokes]]) -> Void {
        for (symbol, examples) in trainingSet {
            for example in examples {
                self.addTrainingPoint(example: example, class: symbol)
            }
        }
        
        self.estimatePrecisions(trainingSet: trainingSet)
    }
    
    func onStrokeBegan() -> Void {  }
}
