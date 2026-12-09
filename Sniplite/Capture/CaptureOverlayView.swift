import AppKit
import CoreGraphics

final class InlineTextView: NSTextView {
    var onEscape: (() -> Void)?

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            onEscape?()
            return
        }
        super.keyDown(with: event)
    }
}

final class CaptureOverlayView: NSView {
    unowned let session: CaptureSession
    private var tracking: NSTrackingArea?

    init(session: CaptureSession) {
        self.session = session
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override var canBecomeKeyView: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.acceptsMouseMovedEvents = true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero,
                                  options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: session.phase == .selecting ? .crosshair : .arrow)
    }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let union = session.scene.union
        NSColor.black.setFill()
        bounds.fill()

        for shot in session.scene.shots {
            context.saveGState()
            context.interpolationQuality = .high
            shot.image.drawFlipped(in: context, rect: shot.overlayRect)
            context.restoreGState()
        }

        var hole: CGRect?
        switch session.phase {
        case .selecting:
            if case .select = session.dragMode, let selection = session.selection, selection.width > 1, selection.height > 1 {
                hole = selection
            } else if let hover = session.hoverRegion {
                hole = hover.rect
            }
        case .editing:
            hole = session.selection
        case .closing:
            hole = nil
        }

        let dim: CGFloat = session.phase == .editing ? 0.22 : 0.34
        let path = CGMutablePath()
        path.addRect(CGRect(origin: .zero, size: union.size))
        if let hole, hole.width > 0, hole.height > 0 {
            path.addRect(hole)
        }
        context.saveGState()
        context.addPath(path)
        context.setFillColor(NSColor.black.withAlphaComponent(dim).cgColor)
        context.fillPath(using: .evenOdd)
        context.restoreGState()

        if session.phase == .editing, let selection = session.selection {
            if !session.suppressAnnotations {
                context.saveGState()
                context.translateBy(x: selection.minX, y: selection.minY)
                var all = session.annotations
                if let current = session.currentDrawing { all.append(current) }
                AnnotationRenderer.draw(base: session.baseImage, annotations: all,
                                        selectionSize: selection.size, scale: session.baseScale,
                                        in: context, selectedID: session.selectedAnnotationID,
                                        editingID: session.isEditingText ? session.selectedAnnotationID : nil)
                context.restoreGState()
            }
            drawSelection(selection, context: context)
        } else if session.phase == .selecting {
            if let selection = session.selection, selection.width > 1, selection.height > 1 {
                drawSelection(selection, context: context)
            } else if let hover = session.hoverRegion {
                drawHover(hover, context: context)
            }
            if let point = session.lastMouse {
                drawMagnifier(at: point, context: context)
            }
        }
    }

    private func drawSelection(_ rect: CGRect, context: CGContext) {
        // Outline
        context.saveGState()
        context.setStrokeColor(Palette.accent.cgColor)
        context.setLineWidth(1)
        context.stroke(rect.insetBy(dx: 0.5, dy: 0.5))
        context.restoreGState()

        // Size pill
        let label = session.sizeLabelRect()
        if label.width > 0 {
            drawPill(label, text: "\(formatPixels(rect.width)) × \(formatPixels(rect.height))   ▾", context: context)
        }

        if session.phase == .editing, !session.suppressAnnotations, !session.isEditingText {
            for (_, handle) in session.handles(for: rect) {
                let path = CGPath(rect: handle, transform: nil)
                context.addPath(path)
                context.setFillColor(NSColor.white.cgColor)
                context.fillPath()
                context.addPath(path)
                context.setStrokeColor(Palette.accent.cgColor)
                context.setLineWidth(1)
                context.strokePath()
            }
        }
    }

    private func drawHover(_ region: DetectedRegion, context: CGContext) {
        context.saveGState()
        context.setStrokeColor(Palette.accent.cgColor)
        context.setLineWidth(2)
        context.stroke(region.rect.insetBy(dx: 1, dy: 1))
        context.restoreGState()
        let text = "\(formatPixels(region.rect.width)) × \(formatPixels(region.rect.height))"
        var label = session.sizeLabelRect()
        if label == .zero || label.width == 0 {
            label = CGRect(x: region.rect.minX, y: region.rect.minY - 26,
                           width: 100, height: 22)
        } else {
            label.origin = CGPoint(x: region.rect.minX, y: region.rect.minY - label.height - 4)
        }
        drawPill(label, text: text, context: context)
        if !region.displayTitle.isEmpty {
            let titleFont = NSFont.systemFont(ofSize: 12)
            let attributes: [NSAttributedString.Key: Any] = [.font: titleFont, .foregroundColor: NSColor.white]
            let titleWidth = min(360, (region.displayTitle as NSString).size(withAttributes: attributes).width + 16)
            var titleRect = CGRect(x: label.maxX + 4, y: label.minY, width: titleWidth, height: label.height)
            if titleRect.maxX > session.scene.union.width - 2 {
                titleRect.origin.x = label.minX - titleRect.width - 4
            }
            drawPill(titleRect, text: region.displayTitle, context: context, alignLeft: true)
        }
    }

    private func drawPill(_ rect: CGRect, text: String, context: CGContext, alignLeft: Bool = false) {
        let path = CGPath(roundedRect: rect, cornerWidth: 3, cornerHeight: 3, transform: nil)
        context.addPath(path)
        context.setFillColor(NSColor.black.withAlphaComponent(0.78).cgColor)
        context.fillPath()
        let font = NSFont.systemFont(ofSize: 12, weight: .regular)
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.white]
        let string = NSAttributedString(string: text, attributes: attributes)
        let size = string.size()
        let point = CGPoint(x: alignLeft ? rect.minX + 8 : rect.midX - size.width / 2,
                            y: rect.midY - size.height / 2)
        string.draw(at: point)
    }

    // MARK: - Magnifier

    private func drawMagnifier(at point: CGPoint, context: CGContext) {
        guard let shot = session.scene.shot(atOverlay: point) else { return }
        let scale = shot.scale
        let pixelX = Int(((point.x - shot.overlayRect.minX) * scale).rounded(.down))
        let pixelY = Int(((point.y - shot.overlayRect.minY) * scale).rounded(.down))
        guard pixelX >= 0, pixelY >= 0, pixelX < shot.image.width, pixelY < shot.image.height else { return }

        let cols = Metrics.magnifierCols, rows = Metrics.magnifierRows
        let cell = Metrics.magnifierCell
        let size = CGSize(width: CGFloat(cols) * cell, height: CGFloat(rows) * cell)
        var origin = CGPoint(x: point.x + 26, y: point.y + 26)
        if origin.x + size.width > session.scene.union.width - 8 { origin.x = point.x - size.width - 26 }
        if origin.y + size.height + 44 > session.scene.union.height - 8 { origin.y = point.y - size.height - 44 - 26 }
        origin.x = max(8, origin.x)
        origin.y = max(8, origin.y)

        let sourceX = clamp(pixelX - cols / 2, 0, max(0, shot.image.width - cols))
        let sourceY = clamp(pixelY - rows / 2, 0, max(0, shot.image.height - rows))
        let sourceRect = CGRect(x: sourceX, y: sourceY, width: cols, height: rows)
        let imageRect = CGRect(origin: origin, size: size)

        context.saveGState()
        context.setFillColor(NSColor.black.cgColor)
        context.fill(imageRect.insetBy(dx: -1, dy: -1))
        if let crop = shot.image.cropped(to: sourceRect) {
            context.interpolationQuality = .none
            crop.drawFlipped(in: context, rect: imageRect)
        }
        context.restoreGState()

        // Grid
        context.saveGState()
        context.setStrokeColor(Palette.accent.withAlphaComponent(0.28).cgColor)
        context.setLineWidth(0.5)
        for col in 0...cols {
            let x = origin.x + CGFloat(col) * cell
            context.move(to: CGPoint(x: x, y: origin.y))
            context.addLine(to: CGPoint(x: x, y: origin.y + size.height))
        }
        for row in 0...rows {
            let y = origin.y + CGFloat(row) * cell
            context.move(to: CGPoint(x: origin.x, y: y))
            context.addLine(to: CGPoint(x: origin.x + size.width, y: y))
        }
        context.strokePath()
        context.restoreGState()

        // Centre cell and crosshair
        let centre = CGRect(x: origin.x + CGFloat(cols / 2) * cell,
                            y: origin.y + CGFloat(rows / 2) * cell,
                            width: cell, height: cell)
        context.saveGState()
        context.setStrokeColor(Palette.accent.cgColor)
        context.setLineWidth(1)
        context.stroke(centre)
        context.move(to: CGPoint(x: centre.minX - 4, y: centre.midY))
        context.addLine(to: CGPoint(x: centre.maxX + 4, y: centre.midY))
        context.move(to: CGPoint(x: centre.midX, y: centre.minY - 4))
        context.addLine(to: CGPoint(x: centre.midX, y: centre.maxY + 4))
        context.strokePath()
        context.restoreGState()

        // Border
        context.saveGState()
        context.setStrokeColor(NSColor.black.withAlphaComponent(0.9).cgColor)
        context.setLineWidth(1)
        context.stroke(imageRect.insetBy(dx: -1, dy: -1))
        context.restoreGState()

        // Readout
        let color = shot.image.pixelColor(at: CGPoint(x: pixelX, y: pixelY)) ?? .black
        let readout = CGRect(x: origin.x, y: origin.y + size.height + 1, width: size.width, height: 40)
        context.addPath(CGPath(roundedRect: readout, cornerWidth: 3, cornerHeight: 3, transform: nil))
        context.setFillColor(NSColor.black.withAlphaComponent(0.8).cgColor)
        context.fillPath()

        let coordText = "\(pixelX), \(pixelY)"
        let coordAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12),
            .foregroundColor: NSColor.white
        ]
        NSAttributedString(string: coordText, attributes: coordAttributes)
            .draw(at: CGPoint(x: readout.minX + 8, y: readout.minY + 5))

        let swatch = CGRect(x: readout.minX + 8, y: readout.minY + 22, width: 13, height: 13)
        color.setFill()
        swatch.fill()
        NSColor.white.withAlphaComponent(0.35).setStroke()
        NSBezierPath(rect: swatch).stroke()
        let rgbAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12),
            .foregroundColor: NSColor.white.withAlphaComponent(0.9)
        ]
        NSAttributedString(string: color.rgbText, attributes: rgbAttributes)
            .draw(at: CGPoint(x: readout.minX + 27, y: readout.minY + 22))
    }

    // MARK: - Mouse and keyboard

    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        session.mouseMoved(to: point)
    }

    override func mouseEntered(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        session.mouseMoved(to: point)
    }

    override func mouseExited(with event: NSEvent) {
        session.overlayView?.needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        let point = convert(event.locationInWindow, from: nil)
        session.mouseDown(at: point, clickCount: event.clickCount)
    }

    override func mouseDragged(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        session.mouseDragged(to: point)
    }

    override func mouseUp(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        session.mouseUp(at: point)
    }

    override func rightMouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        session.rightMouseDown(at: point)
    }

    override func otherMouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        session.middleMouseDown(at: point)
    }

    override func scrollWheel(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        session.scrollWheel(delta: event.scrollingDeltaY, at: point)
    }

    override func keyDown(with event: NSEvent) {
        if session.keyDown(event) { return }
        super.keyDown(with: event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if session.keyDown(event) { return true }
        return super.performKeyEquivalent(with: event)
    }
}
