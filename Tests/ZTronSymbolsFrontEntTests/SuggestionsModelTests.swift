import Foundation
import Testing
import ZTronSymbolsClassifier
@testable import ZTronSymbolsFrontEnt

@MainActor struct SuggestionsModelTests {
    private static let trainingSet = UppercaseAlphabetTraining.trainingData

    private func letter(_ letter: Alphabet) -> Strokes {
        return Self.trainingSet[letter]![0]
    }

    @Test(arguments: [Alphabet.C, .L, .O, .W]) func suggestsTheLetterOnTheCanvas(letter: Alphabet) async throws {
        let screen = Screen(suggestions: SuggestionsModel<Alphabet>())
        screen.suggestions.train(with: Self.trainingSet)
        screen.draw(self.letter(letter))

        try await wait { !screen.suggestions.getSuggestions().isEmpty }
        #expect(screen.suggestions.getSuggestions().first?.identifier == letter)
        #expect(screen.suggestions.getSuggestions().count == Self.trainingSet.count)

        screen.page.sendClear()
        #expect(screen.suggestions.getSuggestions().isEmpty)
    }

    @Test func outdatedSuggestionsNeverAppear() async throws {
        let screen = Screen(suggestions: SuggestionsModel<Alphabet>())
        screen.suggestions.train(with: Self.trainingSet)
        screen.draw(self.letter(.W))
        // The classifier still works on the drawing when it is cleared.
        screen.page.sendClear()

        try await Task.sleep(nanoseconds: 500_000_000)
        #expect(screen.suggestions.getSuggestions().isEmpty)
    }

    /// The canvas trains its model whenever it appears, and samples that are there twice count twice.
    @Test func trainingTwiceChangesNothing() async throws {
        let once = Screen(suggestions: SuggestionsModel<Alphabet>()), twice = Screen(suggestions: SuggestionsModel<Alphabet>())
        once.suggestions.train(with: Self.trainingSet)
        twice.suggestions.train(with: Self.trainingSet)
        twice.suggestions.train(with: Self.trainingSet)

        let strokes = self.letter(.K).map { $0.map { CGPoint(x: $0.x * 0.9, y: $0.y * 0.7 + 0.1) } }
        once.draw(strokes)
        twice.draw(strokes)

        try await wait { !once.suggestions.getSuggestions().isEmpty && !twice.suggestions.getSuggestions().isEmpty }
        let scores = [once, twice].map { Dictionary(uniqueKeysWithValues: $0.suggestions.getSuggestions().map { ($0.identifier, $0.score) }) }
        #expect(scores[0] == scores[1])
    }

    @Test func anotherTrainingSetReplacesTheFirst() async throws {
        let screen = Screen(suggestions: SuggestionsModel<Alphabet>())
        screen.suggestions.train(with: Self.trainingSet)
        screen.suggestions.train(with: Self.trainingSet.filter { $0.key == .A || $0.key == .B })
        screen.draw(self.letter(.A))

        try await wait { !screen.suggestions.getSuggestions().isEmpty }
        #expect(Set(screen.suggestions.getSuggestions().map(\.identifier)) == [.A, .B])
    }

    // MARK: - Automatic acceptance

    private final class Answers {
        var accepted: [Alphabet] = []
        var ambiguous: [[Alphabet]] = []
        var hadPrecision: [Bool] = []
    }

    private func answers(of model: SuggestionsModel<Alphabet>) -> Answers {
        let answers = Answers()
        model.onSuggestionAccepted { [unowned model] score in
            answers.accepted.append(score.identifier)
            answers.hadPrecision.append(model.getEstimatedPrecision(for: score.identifier) != nil)
        }
        model.onDisambiguationNeeded { answers.ambiguous.append($0.map(\.identifier)) }
        return answers
    }

    /// The precisions take longer than the wait before the letter is accepted. Without them, letters that are rarely right would be accepted too.
    @Test func acceptanceWaitsForThePrecisions() async throws {
        let screen = Screen(suggestions: SuggestionsModel<Alphabet>(autoAssignToMostLikely: true, timeBeforeAutoassign: .milliseconds(1), autoacceptMinPrecision: 0.1))
        let answers = self.answers(of: screen.suggestions)
        screen.suggestions.train(with: Self.trainingSet)
        screen.draw(self.letter(.W))

        try await wait { !answers.accepted.isEmpty }
        #expect(answers.accepted == [.W])
        #expect(answers.hadPrecision == [true])
    }

    @Test func impreciseLettersAreNotAccepted() async throws {
        let screen = Screen(suggestions: SuggestionsModel<Alphabet>(autoAssignToMostLikely: true, timeBeforeAutoassign: .milliseconds(1), autoacceptMinPrecision: 1.1))
        let answers = self.answers(of: screen.suggestions)
        screen.suggestions.train(with: Self.trainingSet)
        screen.draw(self.letter(.W))

        try await wait { screen.suggestions.getEstimatedPrecision(for: .W) != nil }
        try await Task.sleep(nanoseconds: 200_000_000)
        #expect(answers.accepted.isEmpty && answers.ambiguous.isEmpty)
    }

    @Test func lettersWithSimilarScoresAreLeftToTheUser() async throws {
        let screen = Screen(suggestions: SuggestionsModel<Alphabet>(autoAssignToMostLikely: true, timeBeforeAutoassign: .milliseconds(1), autoAcceptMinSeparation: 100))
        let answers = self.answers(of: screen.suggestions)
        screen.suggestions.train(with: Self.trainingSet)
        screen.draw(self.letter(.W))

        try await wait { !answers.ambiguous.isEmpty }
        #expect(answers.accepted.isEmpty)
        #expect(answers.ambiguous.count == 1 && answers.ambiguous[0].count == 2 && answers.ambiguous[0][0] == .W)
    }

    /// Otherwise the canvas would be cleared under the finger.
    @Test func theNextStrokeStopsTheAcceptance() async throws {
        let model = SuggestionsModel<Alphabet>(autoAssignToMostLikely: true, timeBeforeAutoassign: .milliseconds(300))
        let screen = Screen(suggestions: model)
        let answers = self.answers(of: model)
        model.addTrainingPoint(example: self.letter(.A), class: .A)
        screen.draw(self.letter(.A))
        try await wait { !model.getSuggestions().isEmpty }

        screen.fragment.beginStroking()
        try await Task.sleep(nanoseconds: 800_000_000)
        #expect(answers.accepted.isEmpty)

        screen.fragment.addStroke([CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 1)])
        screen.fragment.endStroking()
        try await wait { !answers.accepted.isEmpty }
        #expect(answers.accepted == [.A])
    }

    @Test func otherModelsAreTrainedExampleByExample() {
        let spy = SuggestionsSpy()
        spy.train(with: [.A: [self.letter(.A), self.letter(.A)], .B: [self.letter(.B)]])
        #expect(spy.trainedExamplesCount == 3 && spy.estimatesCount == 1)
    }
}
