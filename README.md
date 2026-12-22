# ZTronSymbolsFrontEnt

A canvas for SwiftUI that recognises the symbol you draw. It suggests the most likely symbols after every stroke and can accept the best one by itself. The recognition comes from [ZTronSymbolsClassifier](https://github.com/NiccoloBargioni/ZTronSymbolsClassifer).

It needs iOS 15 or later.

## Installation

Add the package to `Package.swift`, or in Xcode with File > Add Package Dependencies:

```swift
// The repository ends in "End", the package in "Ent".
.package(url: "https://github.com/NiccoloBargioni/ZTronSymbolsFrontEnd", branch: "main")
```

## Usage

`CanvaClassifierView` draws with three models that talk to each other through a mediator. They have to live as long as the screen:

```swift
/// Publishes nothing, so the screen isn't refreshed whenever the suggestions change.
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
```

The screen connects the models to the mediator when it appears, and disconnects them when it goes away:

```swift
.task {
    models.page.setDelegate(DrawingPageDelegate(mediator: models.mediator, owner: models.page))
    models.fragment.setDelegate(DrawingFragmentDelegate(mediator: models.mediator, owner: models.fragment))
    models.suggestions.setDelegate(SuggestionInteractionsManager(owner: models.suggestions, mediator: models.mediator))
}
.onDisappear {
    models.page.setDelegate(nil)
    models.fragment.setDelegate(nil)
    models.suggestions.setDelegate(nil)
}
```

It also needs a `ZTronThemeProvider` in the environment. [ClassifierDemoView.swift](Example/CanvaClassifier/ClassifierDemoView.swift) is a complete screen; open `Example/CanvaClassifier.xcodeproj` to run it.

### Your own symbols

`UppercaseAlphabetTraining.trainingData` knows the uppercase letters. For other symbols, use any `Hashable & Sendable` type instead of `Alphabet`, and pass a training set with a few drawings of each symbol. Call `sanitize()` on each drawing once when you record it: the training set is used as it is.

## Keeping it smooth

- **Keep the models in an object that publishes nothing**, as above. With a `@StateObject` for each model, the whole screen is evaluated again whenever the suggestions change.
- **Nothing outside of the canvas hears of a finger that moves.** The canvas draws the line by itself and redraws only the part that is new. `DrawingFragmentModel` gets the stroke once it is finished, and sends one notification.
- **Training, recognition and the estimate of the precisions run in the background.** A letter that is due to be accepted before the precisions are known waits for them.

## Tests

```
xcodebuild test -scheme ZTronSymbolsFrontEnt -destination 'platform=iOS Simulator,name=iPhone 17'
```
