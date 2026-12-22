import Testing
import ZTronSymbolsClassifier
@testable import ZTronSymbolsFrontEnt

struct TrainingDataTests {
    /// `train(with:)` takes the samples as they are, so they have to be sanitized already.
    @Test func samplesAreSanitized() {
        for (letter, examples) in UppercaseAlphabetTraining.trainingData {
            for strokes in examples {
                #expect((1...10).contains(strokes.count), "\(letter)")
                #expect(strokes.allSatisfy { (1...10).contains($0.count) }, "\(letter)")
                #expect(strokes.joined().allSatisfy { (0.0...1.0).contains($0.x) && (0.0...1.0).contains($0.y) }, "\(letter)")
            }
        }
    }

    /// Classifies every sample with a classifier that knows all the others. How the folds are dealt makes no difference, so the result is always the same.
    @Test func lettersAreRecognised() {
        let samples = UppercaseAlphabetTraining.trainingData.mapValues { $0.map { StrokeSample(strokes: $0) } }
        let samplesCount = samples.values.reduce(0) { $0 + $1.count }
        var recognisedCount = 0

        _ = Classifier<Alphabet>(samplelimit: Int.max - 1).kFoldCrossValidate(k: samplesCount, from: samples) { _, letter, prediction, _ in
            recognisedCount += letter == prediction ? 1 : 0
        }

        let share = Double(recognisedCount) / Double(samplesCount)
        print("Recognised \(recognisedCount) of \(samplesCount) samples")
        #expect(share > 0.7)
    }
}
