import SwiftUI
import ZTronTheme

/// A canvas to draw on with a finger.
public struct DrawingFragment: View {
    private let fragmentModel: DrawingFragmentModel
    internal var didEndStroking: (() -> Void)?
    private var backgroundColor: Color
    
    private let theme: any ZTronTheme
    
    public init(model: DrawingFragmentModel, theme: any ZTronTheme = ZTronThemeProvider.default()) {
        self.fragmentModel = model
        self.theme = theme
        self.backgroundColor = Color(self.theme.erasedToAnyTheme(), value: \.visitedMaterial)
    }
    
    
    public var body: some View {
        // The colour takes all the space on offer, and the canvas gets the same. A UIKit view alone would leave its size to the version of iOS.
        self.backgroundColor
            .overlay(
                StrokeCanvas(
                    model: self.fragmentModel,
                    strokeColor: .fromTheme(self.theme.colorSet, color: \.sunsetSky),
                    didEndStroking: self.didEndStroking
                )
            )
    }
}


extension DrawingFragment {
    public func onStrokeDrawingEnded(_ action: @escaping () -> Void) -> Self {
        var copy = self
        copy.didEndStroking = action
        return copy
    }
    
    public func backgroundColor(_ color: Color) -> Self {
        var copy = self
        copy.backgroundColor = color
        return copy
    }
}

#Preview {
    DrawingFragment(model: .init())
}
