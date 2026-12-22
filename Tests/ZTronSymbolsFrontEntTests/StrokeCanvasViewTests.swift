import Combine
import Testing
import UIKit
@testable import ZTronSymbolsFrontEnt

@MainActor struct StrokeCanvasViewTests {
    private let screen = Screen(suggestions: SuggestionsSpy())
    private let canvas: StrokeCanvasView

    init() {
        self.canvas = StrokeCanvasView(model: self.screen.fragment)
        self.canvas.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
        self.canvas.strokeColor = .black
    }

    private func draw(_ gesture: [[CGPoint]]) {
        self.canvas.beginStroking()
        gesture.forEach { self.canvas.extendStroke(to: $0) }
        self.canvas.endStroking()
    }

    @Test func strokesAreMeasuredInCanvases() {
        self.draw([[CGPoint(x: 20, y: 10)], [CGPoint(x: 100, y: 50)]])
        #expect(self.screen.fragment.strokes == [[CGPoint(x: 0.1, y: 0.1), CGPoint(x: 0.5, y: 0.5)]])
    }

    @Test func eachChangeIsReportedOnce() {
        self.draw([[CGPoint(x: 20, y: 10)], [CGPoint(x: 30, y: 20), CGPoint(x: 40, y: 30)], [CGPoint(x: 50, y: 40)]])
        #expect(self.screen.suggestions.takeCalls() == [.strokeBegan, .update(strokesCount: 1), .strokeEnded])
        #expect(!self.screen.page.isUndoButtonDisabled)

        self.screen.page.sendUndoLastStroke()
        #expect(self.screen.suggestions.takeCalls() == [.update(strokesCount: 0)])
        #expect(self.screen.page.isUndoButtonDisabled)

        self.draw([[CGPoint(x: 20, y: 10), CGPoint(x: 30, y: 20)]])
        self.draw([[CGPoint(x: 20, y: 10), CGPoint(x: 30, y: 20)]])
        _ = self.screen.suggestions.takeCalls()
        self.screen.page.sendClear()
        #expect(self.screen.suggestions.takeCalls() == [.update(strokesCount: 0)])
        #expect(self.screen.fragment.strokes.isEmpty)
    }

    /// Whoever owns the models as `@StateObject`s is evaluated again when they publish, and the canvas is a small part of a large screen.
    @Test func drawingPublishesNothing() {
        var publishedCount = 0
        let fragmentObserver = self.screen.fragment.objectWillChange.sink { publishedCount += 1 }
        let pageObserver = self.screen.page.objectWillChange.sink { publishedCount += 1 }

        self.canvas.beginStroking()
        for x in 1..<150 { self.canvas.extendStroke(to: [CGPoint(x: Double(x), y: 50)]) }
        #expect(publishedCount == 0)

        self.canvas.endStroking()
        #expect(publishedCount == 1, "Only the undo button, which works from now on")
        withExtendedLifetime((fragmentObserver, pageObserver)) {  }
    }

    @Test func leavingTheCanvasEndsTheStroke() {
        self.draw([
            [CGPoint(x: 20, y: 10), CGPoint(x: 40, y: 50)],
            [CGPoint(x: 40, y: 120), CGPoint(x: 60, y: 130)],
            [CGPoint(x: 60, y: 50), CGPoint(x: 80, y: 10)]
        ])
        #expect(self.screen.fragment.strokes == [
            [CGPoint(x: 0.1, y: 0.1), CGPoint(x: 0.2, y: 0.5)],
            [CGPoint(x: 0.3, y: 0.5), CGPoint(x: 0.4, y: 0.1)]
        ])
        #expect(self.screen.suggestions.takeCalls() == [.strokeBegan, .update(strokesCount: 2), .strokeEnded])
    }

    @Test func tapsDrawNothing() {
        self.draw([[CGPoint(x: 20, y: 10)], [CGPoint(x: 20, y: 10)]])
        #expect(self.screen.fragment.strokes.isEmpty)
        #expect(self.screen.suggestions.takeCalls() == [.strokeBegan])
    }

    @Test func interruptedStrokesStayButAreNotFinished() {
        self.canvas.beginStroking()
        self.canvas.extendStroke(to: [CGPoint(x: 20, y: 10), CGPoint(x: 40, y: 50)])
        self.canvas.interruptStroking()
        #expect(self.screen.fragment.strokes.count == 1)
        #expect(self.screen.suggestions.takeCalls() == [.strokeBegan, .update(strokesCount: 1)])
    }

    @Test func clearingAlsoDropsTheStrokeInProgress() {
        self.draw([[CGPoint(x: 20, y: 10), CGPoint(x: 40, y: 50)]])
        self.canvas.beginStroking()
        self.canvas.extendStroke(to: [CGPoint(x: 100, y: 10), CGPoint(x: 120, y: 50)])
        self.screen.page.sendClear()
        self.canvas.extendStroke(to: [CGPoint(x: 160, y: 80), CGPoint(x: 180, y: 90)])
        self.canvas.endStroking()
        #expect(self.screen.fragment.strokes == [[CGPoint(x: 0.8, y: 0.8), CGPoint(x: 0.9, y: 0.9)]])
    }

    @Test func undoKeepsTheStrokeInProgress() {
        self.draw([[CGPoint(x: 20, y: 10), CGPoint(x: 40, y: 50)]])
        self.canvas.beginStroking()
        self.canvas.extendStroke(to: [CGPoint(x: 100, y: 10), CGPoint(x: 120, y: 50)])
        self.screen.page.sendUndoLastStroke()
        self.canvas.endStroking()
        #expect(self.screen.fragment.strokes == [[CGPoint(x: 0.5, y: 0.1), CGPoint(x: 0.6, y: 0.5)]])
    }

    @Test func anotherModelBringsItsOwnStrokes() {
        self.draw([[CGPoint(x: 20, y: 10), CGPoint(x: 40, y: 50)]])
        let other = DrawingFragmentModel()
        self.canvas.model = other
        self.draw([[CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 50)]])
        #expect(self.screen.fragment.strokes.count == 1)
        #expect(other.strokes == [[CGPoint(x: 0, y: 0), CGPoint(x: 0.5, y: 0.5)]])
    }

    // MARK: - Drawing

    private static let scale: CGFloat = 2

    /// What `draw(_:)` paints when only `rect` is redrawn, as rows of RGBA pixels.
    private func pixels(in rect: CGRect? = nil) -> [UInt32] {
        let size = self.canvas.bounds.size
        let width = Int(size.width * Self.scale), height = Int(size.height * Self.scale)
        var pixels = [UInt32](repeating: 0, count: width * height)

        pixels.withUnsafeMutableBytes { buffer in
            let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )!
            context.translateBy(x: 0, y: CGFloat(height))
            context.scaleBy(x: Self.scale, y: -Self.scale)

            UIGraphicsPushContext(context)
            context.clip(to: rect ?? self.canvas.bounds)
            self.canvas.draw(rect ?? self.canvas.bounds)
            UIGraphicsPopContext()
        }

        return pixels
    }

    /// Whether the two pictures look the same wherever `isCompared` says so. Core Graphics rounds the soft edges of a line a little
    /// differently when it draws fewer lines at once: by up to 6 of 255 levels here. A line or a corner that is missing makes a difference of 255.
    private func agree(_ lhs: [UInt32], _ rhs: [UInt32], where isCompared: (CGPoint) -> Bool) -> Bool {
        let width = Int(self.canvas.bounds.width * Self.scale)

        return lhs.indices.allSatisfy { index in
            guard lhs[index] != rhs[index] else { return true }
            let centre = CGPoint(x: (CGFloat(index % width) + 0.5) / Self.scale, y: (CGFloat(index / width) + 0.5) / Self.scale)
            return !isCompared(centre) || stride(from: 0, to: 32, by: 8).allSatisfy { shift in
                abs(Int(lhs[index] >> shift & 255) - Int(rhs[index] >> shift & 255)) <= 16
            }
        }
    }

    /// The whole pixels that a dirty rectangle touches, as UIKit redraws them.
    private func wholePixels(_ rect: CGRect) -> CGRect {
        let scaled = rect.applying(CGAffineTransform(scaleX: Self.scale, y: Self.scale)).integral
        return scaled.applying(CGAffineTransform(scaleX: 1 / Self.scale, y: 1 / Self.scale))
    }

    /// Redrawing only what a new point changed must leave the same picture as redrawing everything.
    @Test(arguments: 0..<12) func partialRedrawsAddUp(seed: Int) {
        var random = SeededGenerator(state: UInt64(seed) &* 7919 &+ 1)
        // Jumps in all directions, with sharp corners: their points reach further than anything else.
        let step = seed.isMultiple(of: 2) ? 14.0 : 60.0
        var finger = CGPoint(x: 100, y: 50)
        self.canvas.beginStroking()
        self.canvas.extendStroke(to: [finger])
        var before = self.pixels()

        for _ in 0..<14 {
            let next = CGPoint(
                x: min(199, max(0, finger.x + .random(in: -step...step, using: &random))),
                y: min(99, max(0, finger.y + .random(in: -step...step, using: &random)))
            )
            self.canvas.extendStroke(to: [next])
            let dirty = self.wholePixels(self.canvas.area(from: finger, to: next))
            let after = self.pixels()

            #expect(self.agree(before, after) { !dirty.contains($0) }, "The point changed something outside of the redrawn area")
            #expect(self.agree(self.pixels(in: dirty), after) { dirty.contains($0) }, "The redrawn area differs from the whole picture")
            before = after
            finger = next
        }

        // Finishing the stroke hands it to the model, and that alone must not change the picture either.
        self.canvas.endStroking()
        #expect(self.agree(self.pixels(), before) { _ in true })
        #expect(before.contains { $0 != 0 })
    }
}

private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        self.state &+= 0x9E3779B97F4A7C15
        var z = self.state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
