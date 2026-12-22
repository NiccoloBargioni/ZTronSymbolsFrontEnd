import SwiftUI

/// `StrokeCanvasView` for SwiftUI.
internal struct StrokeCanvas: UIViewRepresentable {
    let model: DrawingFragmentModel
    let strokeColor: UIColor
    let didEndStroking: (() -> Void)?
    
    func makeUIView(context: Context) -> StrokeCanvasView {
        return StrokeCanvasView(model: self.model)
    }
    
    func updateUIView(_ canvas: StrokeCanvasView, context: Context) {
        canvas.model = self.model
        canvas.strokeColor = self.strokeColor
        canvas.didEndStroking = self.didEndStroking
    }
}
