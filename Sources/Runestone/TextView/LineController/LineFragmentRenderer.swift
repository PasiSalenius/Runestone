import CoreText
import Foundation

protocol LineFragmentRendererDelegate: AnyObject {
    func string(in lineFragmentRenderer: LineFragmentRenderer) -> String?
}

final class LineFragmentRenderer {
    private enum HorizontalPosition {
        case character(Int)
        case endOfLine
    }

    weak var delegate: LineFragmentRendererDelegate?
    var lineFragment: LineFragment
    let invisibleCharacterConfiguration: InvisibleCharacterConfiguration
    var markedRange: NSRange?
    var markedTextBackgroundColor: MultiPlatformColor = .systemFill
    var markedTextBackgroundCornerRadius: CGFloat = 0
    var highlightedRangeFragments: [HighlightedRangeFragment] = []
    var selectedRange: NSRange?
    var selectionColor: MultiPlatformColor = .systemFill

    private var showInvisibleCharacters: Bool {
        invisibleCharacterConfiguration.showTabs
            || invisibleCharacterConfiguration.showSpaces
            || invisibleCharacterConfiguration.showLineBreaks
            || invisibleCharacterConfiguration.showSoftLineBreaks
    }

    init(lineFragment: LineFragment, invisibleCharacterConfiguration: InvisibleCharacterConfiguration) {
        self.lineFragment = lineFragment
        self.invisibleCharacterConfiguration = invisibleCharacterConfiguration
    }

    func draw(to context: CGContext, inCanvasOfSize canvasSize: CGSize) {
        drawHighlightedRanges(to: context, inCanvasOfSize: canvasSize)
        drawSelectionOverHighlightedRanges(to: context)
        drawMarkedRange(to: context)
        drawInvisibleCharacters()
        drawText(to: context)
    }
}

private extension LineFragmentRenderer {
    private func drawHighlightedRanges(to context: CGContext, inCanvasOfSize canvasSize: CGSize) {
        guard !highlightedRangeFragments.isEmpty else {
            return
        }
        context.saveGState()
        for highlightedRange in highlightedRangeFragments {
            let startX = CTLineGetOffsetForStringIndex(lineFragment.line, highlightedRange.range.lowerBound, nil)
            let endX: CGFloat
            if shouldHighlightLineEnding(for: highlightedRange) {
                endX = canvasSize.width
            } else {
                endX = CTLineGetOffsetForStringIndex(lineFragment.line, highlightedRange.range.upperBound, nil)
            }
            let cornerRadius = highlightedRange.cornerRadius
            let rect = CGRect(x: startX, y: 0, width: endX - startX, height: lineFragment.scaledSize.height)
            let roundedPath = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
            context.setFillColor(highlightedRange.color.cgColor)
            context.addPath(roundedPath)
            context.fillPath()
            // Draw non-rounded edges if needed.
            if !highlightedRange.containsStart {
                let startRect = CGRect(x: startX, y: 0, width: cornerRadius, height: rect.height)
                let startPath = CGPath(rect: startRect, transform: nil)
                context.addPath(startPath)
                context.fillPath()
            }
            if !highlightedRange.containsEnd {
                let endRect = CGRect(x: endX - cornerRadius, y: 0, width: cornerRadius, height: rect.height)
                let endPath = CGPath(rect: endRect, transform: nil)
                context.addPath(endPath)
                context.fillPath()
            }
            if let underlineColor = highlightedRange.underlineColor {
                drawDottedUnderline(to: context, color: underlineColor, from: startX, to: endX)
            }
        }
        context.restoreGState()
    }

    private func drawDottedUnderline(to context: CGContext, color: MultiPlatformColor, from startX: CGFloat, to endX: CGFloat) {
        let dotDiameter: CGFloat = 2
        let dotSpacing: CGFloat = 3.5
        let y = lineFragment.scaledSize.height - dotDiameter / 2
        context.saveGState()
        context.setStrokeColor(color.cgColor)
        context.setLineWidth(dotDiameter)
        context.setLineCap(.round)
        context.setLineDash(phase: 0, lengths: [0, dotSpacing])
        context.move(to: CGPoint(x: startX + dotDiameter / 2, y: y))
        context.addLine(to: CGPoint(x: endX - dotDiameter / 2, y: y))
        context.strokePath()
        context.restoreGState()
    }

    private func drawSelectionOverHighlightedRanges(to context: CGContext) {
        guard let selectedRange, !highlightedRangeFragments.isEmpty else {
            return
        }
        context.saveGState()
        for highlightedRange in highlightedRangeFragments {
            let intersection = NSIntersectionRange(selectedRange, highlightedRange.range)
            guard intersection.length > 0 else {
                continue
            }
            let startX = CTLineGetOffsetForStringIndex(lineFragment.line, intersection.lowerBound, nil)
            let endX = CTLineGetOffsetForStringIndex(lineFragment.line, intersection.upperBound, nil)
            let rect = CGRect(x: startX, y: 0, width: endX - startX, height: lineFragment.scaledSize.height)
            context.setFillColor(selectionColor.cgColor)
            context.fill(rect)
        }
        context.restoreGState()
    }

    private func drawMarkedRange(to context: CGContext) {
        if let markedRange = markedRange {
            context.saveGState()
            let startX = CTLineGetOffsetForStringIndex(lineFragment.line, markedRange.lowerBound, nil)
            let endX = CTLineGetOffsetForStringIndex(lineFragment.line, markedRange.upperBound, nil)
            let rect = CGRect(x: startX, y: 0, width: endX - startX, height: lineFragment.scaledSize.height)
            context.setFillColor(markedTextBackgroundColor.cgColor)
            if markedTextBackgroundCornerRadius > 0 {
                let cornerRadius = markedTextBackgroundCornerRadius
                let path = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
                context.addPath(path)
                context.fillPath()
            } else {
                context.fill(rect)
            }
            context.restoreGState()
        }
    }

    private func drawInvisibleCharacters() {
        if showInvisibleCharacters, let string = delegate?.string(in: self) {
            drawInvisibleCharacters(in: string)
        }
    }

    private func drawText(to context: CGContext) {
        context.saveGState()
        context.textMatrix = .identity
        context.translateBy(x: 0, y: lineFragment.scaledSize.height)
        context.scaleBy(x: 1, y: -1)
        let yPosition = lineFragment.descent + (lineFragment.scaledSize.height - lineFragment.baseSize.height) / 2
        context.textPosition = CGPoint(x: 0, y: yPosition)

        // Check if any highlighted ranges have custom text colors
        let hasCustomTextColors = highlightedRangeFragments.contains { $0.textColor != nil }

        if hasCustomTextColors {
            // Create modified attributed string with text color overrides
            let modifiedAttributedString = applyTextColorOverrides(to: lineFragment.attributedString)
            // Create new CTLine from modified attributed string
            let modifiedLine = CTLineCreateWithAttributedString(modifiedAttributedString)
            CTLineDraw(modifiedLine, context)
        } else {
            // Use existing line (fast path)
            CTLineDraw(lineFragment.line, context)
        }

        context.restoreGState()
    }

    private func applyTextColorOverrides(to attributedString: NSAttributedString) -> NSAttributedString {
        let mutableAttributedString = NSMutableAttributedString(attributedString: attributedString)

        // Sort fragments by priority (higher priority wins for overlapping ranges)
        let sortedFragments = highlightedRangeFragments.sorted { $0.range.location < $1.range.location }

        // Apply text color overrides for each fragment with custom text color
        for fragment in sortedFragments {
            guard let textColor = fragment.textColor else { continue }

            // Convert from line-local coordinates to attributed-string-local coordinates
            let fragmentLocalRange = fragment.range
                .capped(to: lineFragment.visibleRange)
                .local(to: lineFragment.visibleRange)

            // Add foreground color attribute for this range
            mutableAttributedString.addAttribute(
                .foregroundColor,
                value: textColor,
                range: fragmentLocalRange
            )
        }

        return mutableAttributedString
    }

    private func drawInvisibleCharacters(in string: String) {
        var indexInLineFragment = 0
        for substring in string {
            let indexInLine = lineFragment.visibleRange.location + indexInLineFragment
            indexInLineFragment += substring.utf16.count
            if invisibleCharacterConfiguration.showSpaces && substring == Symbol.Character.space {
                draw(invisibleCharacterConfiguration.spaceSymbol, at: .character(indexInLine))
            } else if invisibleCharacterConfiguration.showNonBreakingSpaces && substring == Symbol.Character.nonBreakingSpace {
                draw(invisibleCharacterConfiguration.nonBreakingSpaceSymbol, at: .character(indexInLine))
            } else if invisibleCharacterConfiguration.showTabs && substring == Symbol.Character.tab {
                draw(invisibleCharacterConfiguration.tabSymbol, at: .character(indexInLine))
            } else if invisibleCharacterConfiguration.showLineBreaks && isLineBreak(substring) {
                draw(invisibleCharacterConfiguration.lineBreakSymbol, at: .endOfLine)
            } else if invisibleCharacterConfiguration.showSoftLineBreaks && substring == Symbol.Character.lineSeparator {
                draw(invisibleCharacterConfiguration.softLineBreakSymbol, at: .endOfLine)
            }
        }
    }

    private func draw(_ symbol: String, at horizontalPosition: HorizontalPosition) {
        let attrs: [NSAttributedString.Key: Any] = [
            .foregroundColor: invisibleCharacterConfiguration.textColor,
            .font: invisibleCharacterConfiguration.font
        ]
        let size = symbol.size(withAttributes: attrs)
        let xPosition = xPosition(for: horizontalPosition)
        let yPosition = (lineFragment.scaledSize.height - size.height) / 2
        let rect = CGRect(x: xPosition, y: yPosition, width: size.width, height: size.height)
        symbol.draw(in: rect, withAttributes: attrs)
    }

    private func xPosition(for horizontalPosition: HorizontalPosition) -> CGFloat {
        switch horizontalPosition {
        case .character(let index):
            return CTLineGetOffsetForStringIndex(lineFragment.line, index, nil)
        case .endOfLine:
            return CGFloat(CTLineGetTypographicBounds(lineFragment.line, nil, nil, nil))
        }
    }

    private func shouldHighlightLineEnding(for highlightedRangeFragment: HighlightedRangeFragment) -> Bool {
        guard highlightedRangeFragment.range.upperBound == lineFragment.range.upperBound else {
            return false
        }
        guard let string = delegate?.string(in: self), let lastCharacter = string.last else {
            return false
        }
        return isLineBreak(lastCharacter)
    }

    private func isLineBreak(_ string: String.Element) -> Bool {
        string == Symbol.Character.lineFeed || string == Symbol.Character.carriageReturn || string == Symbol.Character.carriageReturnLineFeed
    }
}
