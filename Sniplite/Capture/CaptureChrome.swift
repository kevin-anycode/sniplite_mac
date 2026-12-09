import AppKit
import SwiftUI

// MARK: - Toolbar

struct CaptureToolbarView: View {
    @ObservedObject var session: CaptureSession
    private var palette: BarPalette { BarPalette.current(theme: session.config.theme) }

    private let tools: [Tool] = [.rect, .ellipse, .line, .arrow, .pen, .marker, .mosaic, .text, .number, .spot, .lens]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tools, id: \.rawValue) { tool in
                BarIconButton(systemName: tool.symbol, palette: palette,
                              active: session.activeTool == tool,
                              help: toolHelp(tool)) {
                    session.selectTool(tool)
                }
            }
            separator
            BarIconButton(systemName: "arrow.uturn.backward", palette: palette,
                          enabled: session.canUndo, help: "\(LM.t("UNDO", "Undo"))  ⌘Z") {
                session.undo()
            }
            BarIconButton(systemName: "arrow.uturn.forward", palette: palette,
                          enabled: session.canRedo, help: "\(LM.t("REDO", "Redo"))  ⇧⌘Z") {
                session.redo()
            }
            separator
            if session.allowsScreenActions {
                BarIconButton(systemName: "arrow.down.to.line.compact", palette: palette,
                              help: "\(LM.t("LONG_CAPTURE", "Scrolling capture"))  ⌘L") {
                    session.startLongCapture()
                }
                BarIconButton(systemName: "photo.stack", palette: palette,
                              help: "\(LM.t("RECORD_GIF", "Record GIF"))  ⌃⇧G") {
                    session.showRecordingBar(gif: true)
                }
                BarIconButton(systemName: "record.circle", palette: palette,
                              help: "\(LM.t("RECORD", "Record"))  ⌃⇧R") {
                    session.showRecordingBar(gif: false)
                }
            }
            BarIconButton(systemName: "text.viewfinder", palette: palette,
                          help: "\(LM.t("RECOGNIZE_TEXT", "Recognize text"))  ⌘O") {
                session.recognizeText(copyOnly: false)
            }
            BarIconButton(systemName: "doc.on.doc", palette: palette,
                          help: "\(LM.t("COPY_TEXT", "Copy text"))  ⇧⌘C") {
                session.recognizeText(copyOnly: true)
            }
            BarIconButton(systemName: "pin", palette: palette,
                          help: "\(LM.t("PIN_TO_SCREEN", "Pin to screen"))  ⌘T") {
                session.pinSelection()
            }
            BarIconButton(systemName: "square.and.arrow.down", palette: palette,
                          help: "\(LM.t("SAVE", "Save"))  ⌘S") {
                session.saveSelection()
            }
            BarIconButton(systemName: "xmark", palette: palette,
                          help: "\(LM.t("CLOSE", "Close"))  Esc") {
                session.requestClose(source: .closeButton)
            }
            copyButton
        }
        .padding(.horizontal, 6)
        .frame(height: Metrics.toolbarHeight)
        .background(
            RoundedRectangle(cornerRadius: Metrics.barRadius)
                .fill(Color(nsColor: palette.background))
                .shadow(color: .black.opacity(0.18), radius: 5, y: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Metrics.barRadius)
                .stroke(Color(nsColor: palette.edge), lineWidth: 1)
        )
        .fixedSize()
    }

    private var separator: some View {
        Rectangle()
            .fill(Color(nsColor: palette.separator))
            .frame(width: 1, height: 22)
            .padding(.horizontal, 5)
    }

    private var copyButton: some View {
        Button(action: { session.copySelection() }) {
            Image(systemName: "checkmark")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(Color(nsColor: palette.ok))
                .frame(width: 32, height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color(nsColor: palette.on))
                )
        }
        .buttonStyle(.plain)
        .help("\(LM.t("COPY", "Copy"))  ↩ / ⌘C")
        .padding(.leading, 4)
    }

    private func toolHelp(_ tool: Tool) -> String {
        let key: String
        switch tool {
        case .rect: key = "⌘1"
        case .ellipse: key = "⌘2"
        case .line: key = "⌘3"
        case .arrow: key = "⌘4"
        case .pen: key = "⌘5"
        case .marker: key = "⌘6"
        case .mosaic: key = "⌘7"
        case .text: key = "⌘8"
        case .number: key = "⌘9"
        default: key = ""
        }
        return key.isEmpty ? tool.name : "\(tool.name)  \(key)"
    }
}

struct BarIconButton: View {
    let systemName: String
    let palette: BarPalette
    var active: Bool = false
    var enabled: Bool = true
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 16.5, weight: .regular))
                .foregroundColor(Color(nsColor: !enabled ? palette.iconOff : active ? palette.iconOn : palette.icon))
                .frame(width: 30, height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color(nsColor: active ? palette.on : hovering ? palette.hover : .clear))
                )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .onHover { hovering = $0 }
        .help(help)
    }
}

// MARK: - Property bar

struct CapturePropertyBarView: View {
    @ObservedObject var session: CaptureSession
    private var palette: BarPalette { BarPalette.current(theme: session.config.theme) }
    private var tool: Tool { session.effectiveTool }

    var body: some View {
        HStack(spacing: 0) {
            if tool == .lens {
                lensControls
            } else if !tool.sizePresets.isEmpty, tool.sizePresets != [0, 0, 0] {
                sizeControls
                separator
            }

            if tool.supportsColor, !session.config.paletteColors.isEmpty {
                colorControls
            }

            if tool.supportsFill {
                separator
                fillControls
            }
            if tool == .marker {
                separator
                opacityMenu
            }
            if tool.supportsStrokeStyle {
                separator
                strokeStyleControls
            }
            if session.selectedAnnotationID != nil {
                separator
                orderControls
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 36)
        .background(
            RoundedRectangle(cornerRadius: Metrics.barRadius)
                .fill(Color(nsColor: palette.background))
                .shadow(color: .black.opacity(0.14), radius: 4, y: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Metrics.barRadius)
                .stroke(Color(nsColor: palette.edge), lineWidth: 1)
        )
        .fixedSize()
    }

    private var separator: some View {
        Rectangle()
            .fill(Color(nsColor: palette.separator))
            .frame(width: 1, height: 20)
            .padding(.horizontal, 7)
    }

    private var sizeControls: some View {
        HStack(spacing: 7) {
            ForEach(Array(tool.sizePresets.enumerated()), id: \.offset) { index, value in
                Button(action: { session.setSizePreset(index: index) }) {
                    ZStack {
                        if session.effectiveTool == .text {
                            Text("A")
                                .font(.system(size: CGFloat(10 + index * 3), weight: .medium))
                                .foregroundColor(Color(nsColor: palette.icon))
                        } else {
                            Circle()
                                .fill(Color(nsColor: palette.icon))
                                .frame(width: CGFloat(4 + index * 4), height: CGFloat(4 + index * 4))
                        }
                        Circle()
                            .stroke(Color(nsColor: session.customSize == nil && session.sizeIndex == index ? palette.ring : .clear),
                                    lineWidth: 1.5)
                            .frame(width: 20, height: 20)
                    }
                    .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)
                .help(tool == .text ? "\(Int(value)) pt" : (index == 0 ? LM.t("THIN", "Thin") : index == 1 ? LM.t("MEDIUM", "Medium") : LM.t("THICK", "Thick")))
            }
            Slider(value: Binding(
                get: { Double(session.customSize ?? session.currentSize) },
                set: { session.setCustomSize(CGFloat($0)) }
            ), in: sliderRange)
            .frame(width: 70)
            .controlSize(.mini)
            .help(LM.t("FINE_SIZE", "Drag or scroll"))
        }
    }

    private var sliderRange: ClosedRange<Double> {
        switch tool {
        case .text: return 10...96
        case .number: return 8...40
        case .mosaic: return 3...30
        default: return 1...40
        }
    }

    private var lensControls: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13))
                .foregroundColor(Color(nsColor: palette.icon))
            Slider(value: Binding(get: { Double(session.lensZoom) },
                                  set: { session.setLensZoom(CGFloat($0)) }), in: 1.2...8)
                .frame(width: 110)
                .controlSize(.mini)
            Text(String(format: "%.1f×", session.lensZoom))
                .font(.system(size: 11))
                .foregroundColor(Color(nsColor: palette.note))
                .frame(width: 32, alignment: .leading)
        }
    }

    private var colorControls: some View {
        HStack(spacing: 5) {
            ForEach(Array(session.config.paletteColors.enumerated()), id: \.offset) { index, color in
                Button(action: { session.setColor(index: index) }) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color(nsColor: color))
                        .frame(width: 19, height: 19)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3)
                                .stroke(Color(nsColor: palette.swatch), lineWidth: 0.5)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(Color(nsColor: index == session.colorIndex ? palette.ring : .clear),
                                        lineWidth: 2)
                                .padding(-3)
                        )
                }
                .buttonStyle(.plain)
                .help(color.hexRGB)
                .contextMenu {
                    Button(LM.t("SWATCH", "Color")) { session.changeSwatch(index) }
                }
            }
            if !tool.supportsColor {
                EmptyView()
            }
        }
        .padding(.leading, 2)
    }

    private var fillControls: some View {
        HStack(spacing: 2) {
            Button(action: { session.setFill(false) }) {
                Image(systemName: "rectangle")
                    .font(.system(size: 14))
                    .foregroundColor(Color(nsColor: !session.fill ? palette.iconOn : palette.icon))
                    .frame(width: 26, height: 24)
                    .background(RoundedRectangle(cornerRadius: 3)
                        .fill(Color(nsColor: !session.fill ? palette.on : .clear)))
            }
            .buttonStyle(.plain)
            .help(LM.t("OUTLINE", "Outline"))
            Button(action: { session.setFill(true) }) {
                Image(systemName: "rectangle.fill")
                    .font(.system(size: 14))
                    .foregroundColor(Color(nsColor: session.fill ? palette.iconOn : palette.icon))
                    .frame(width: 26, height: 24)
                    .background(RoundedRectangle(cornerRadius: 3)
                        .fill(Color(nsColor: session.fill ? palette.on : .clear)))
            }
            .buttonStyle(.plain)
            .help(LM.t("FILL", "Fill"))
        }
    }

    private var opacityMenu: some View {
        Menu {
            ForEach([0.25, 0.4, 0.55, 0.75], id: \.self) { value in
                Button("\(Int(value * 100))%") { session.setMarkerOpacity(CGFloat(value)) }
            }
        } label: {
            Image(systemName: "circle.lefthalf.filled")
                .font(.system(size: 14))
                .foregroundColor(Color(nsColor: palette.icon))
                .frame(width: 26, height: 24)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .frame(width: 26)
        .help(LM.t("OPACITY", "Opacity"))
    }

    private var strokeStyleControls: some View {
        HStack(spacing: 2) {
            if tool == .arrow {
                Button(action: { session.setArrowStyle(0) }) {
                    Image(systemName: "arrow.up.right")
                        .foregroundColor(Color(nsColor: session.arrowStyle != 2 ? palette.iconOn : palette.icon))
                        .frame(width: 26, height: 24)
                        .background(RoundedRectangle(cornerRadius: 3)
                            .fill(Color(nsColor: session.arrowStyle != 2 ? palette.on : .clear)))
                }
                .buttonStyle(.plain)
                .help(LM.t("ARROW_END", "One arrow"))
                Button(action: { session.setArrowStyle(2) }) {
                    Image(systemName: "arrow.left.and.right")
                        .foregroundColor(Color(nsColor: session.arrowStyle == 2 ? palette.iconOn : palette.icon))
                        .frame(width: 26, height: 24)
                        .background(RoundedRectangle(cornerRadius: 3)
                            .fill(Color(nsColor: session.arrowStyle == 2 ? palette.on : .clear)))
                }
                .buttonStyle(.plain)
                .help(LM.t("ARROW_BOTH", "Two arrows"))
            } else {
                Button(action: { session.setLineStyle(0) }) {
                    Rectangle().fill(Color(nsColor: session.lineStyle == 0 ? palette.iconOn : palette.icon))
                        .frame(width: 18, height: 1.5)
                        .frame(width: 26, height: 24)
                        .background(RoundedRectangle(cornerRadius: 3)
                            .fill(Color(nsColor: session.lineStyle == 0 ? palette.on : .clear)))
                }
                .buttonStyle(.plain)
                .help(LM.t("SOLID", "Solid"))
                Button(action: { session.setLineStyle(1) }) {
                    HStack(spacing: 2) {
                        ForEach(0..<3, id: \.self) { _ in
                            Rectangle().fill(Color(nsColor: session.lineStyle == 1 ? palette.iconOn : palette.icon))
                                .frame(width: 4, height: 1.5)
                        }
                    }
                    .frame(width: 26, height: 24)
                    .background(RoundedRectangle(cornerRadius: 3)
                        .fill(Color(nsColor: session.lineStyle == 1 ? palette.on : .clear)))
                }
                .buttonStyle(.plain)
                .help(LM.t("DASHED", "Dashed"))
            }
        }
    }

    private var orderControls: some View {
        HStack(spacing: 2) {
            Button(action: { session.bringSelectionToFront() }) {
                Image(systemName: "square.2.layers.3d.top.filled")
                    .font(.system(size: 14))
                    .foregroundColor(Color(nsColor: palette.icon))
                    .frame(width: 26, height: 24)
            }
            .buttonStyle(.plain)
            .help(LM.t("BRING_FRONT", "Bring to front"))
            Button(action: { session.sendSelectionToBack() }) {
                Image(systemName: "square.2.layers.3d.bottom.filled")
                    .font(.system(size: 14))
                    .foregroundColor(Color(nsColor: palette.icon))
                    .frame(width: 26, height: 24)
            }
            .buttonStyle(.plain)
            .help(LM.t("SEND_BACK", "Send to back"))
        }
    }
}

// MARK: - Size input

private struct SizePreset: Identifiable {
    let name: String
    let width: Int
    let height: Int
    var id: String { name }
}

struct SizeInputView: View {
    let session: CaptureSession
    let onApply: (CGRect) -> Void
    let onCancel: () -> Void
    let scale: CGFloat
    let current: CGRect

    @State private var x: String
    @State private var y: String
    @State private var width: String
    @State private var height: String
    @State private var preset: String = ""

    init(session: CaptureSession, scale: CGFloat, current: CGRect,
         onApply: @escaping (CGRect) -> Void, onCancel: @escaping () -> Void) {
        self.session = session
        self.scale = scale
        self.current = current
        self.onApply = onApply
        self.onCancel = onCancel
        _x = State(initialValue: "\(Int((current.minX * scale).rounded()))")
        _y = State(initialValue: "\(Int((current.minY * scale).rounded()))")
        _width = State(initialValue: "\(Int((current.width * scale).rounded()))")
        _height = State(initialValue: "\(Int((current.height * scale).rounded()))")
    }

    private var presets: [SizePreset] {
        [
            SizePreset(name: "1920 × 1080", width: 1920, height: 1080),
            SizePreset(name: "1600 × 900", width: 1600, height: 900),
            SizePreset(name: "1366 × 768", width: 1366, height: 768),
            SizePreset(name: "1280 × 720", width: 1280, height: 720),
            SizePreset(name: "1024 × 768", width: 1024, height: 768),
            SizePreset(name: "800 × 600", width: 800, height: 600),
            SizePreset(name: "640 × 480", width: 640, height: 480),
            SizePreset(name: L.t("ACT_MONITOR_LABEL"),
                       width: Int(current.width * scale), height: Int(current.height * scale))
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(LM.t("RECT_INPUT", "Position and size"))
                .font(.headline)
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 8) {
                GridRow {
                    Text("X").gridCellAnchor(.leading)
                    TextField("", text: $x).textFieldStyle(.roundedBorder).frame(width: 74)
                    Text("Y").gridCellAnchor(.leading)
                    TextField("", text: $y).textFieldStyle(.roundedBorder).frame(width: 74)
                }
                GridRow {
                    Text(LM.t("WIDTH", "Width")).gridCellAnchor(.leading)
                    TextField("", text: $width).textFieldStyle(.roundedBorder).frame(width: 74)
                    Text(LM.t("HEIGHT", "Height")).gridCellAnchor(.leading)
                    TextField("", text: $height).textFieldStyle(.roundedBorder).frame(width: 74)
                }
                GridRow {
                    Text(LM.t("RECT_PRESETS", "Preset sizes")).gridCellAnchor(.leading)
                    Picker("", selection: $preset) {
                        Text("—").tag("")
                        ForEach(presets) { item in
                            Text(item.name).tag(item.name)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 158)
                    .onChange(of: preset) { _, value in
                        if let item = presets.first(where: { $0.name == value }) {
                            width = "\(item.width)"
                            height = "\(item.height)"
                        }
                    }
                }
            }
            HStack {
                Spacer()
                Button(LM.t("CANCEL", "Cancel"), action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Button(LM.t("APPLY", "Apply")) {
                    let px = Double(x) ?? 0
                    let py = Double(y) ?? 0
                    let pw = max(1, Double(width) ?? 0)
                    let ph = max(1, Double(height) ?? 0)
                    onApply(CGRect(x: px / scale, y: py / scale, width: pw / scale, height: ph / scale))
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(width: 330)
    }
}

@MainActor
final class SizeInputPanel {
    private var panel: NSPanel!
    private weak var parent: NSWindow?
    private let session: CaptureSession
    private let scene: CaptureScene
    var onDismiss: (() -> Void)?

    init(session: CaptureSession, selection: CGRect, scene: CaptureScene) {
        self.session = session
        self.scene = scene
        let scale = scene.scale(forOverlay: selection)
        let view = SizeInputView(session: session, scale: scale, current: selection,
                                 onApply: { [weak self] rect in
                                     self?.apply(rect)
                                 }, onCancel: { [weak self] in
                                     self?.dismiss()
                                 })
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(x: 0, y: 0, width: 330, height: 210)
        panel = NSPanel(contentRect: hosting.frame, styleMask: [.titled, .closable],
                        backing: .buffered, defer: false)
        panel.title = LM.t("RECT_INPUT", "Position and size")
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.level = .screenSaver + 1
        panel.contentView = hosting
    }

    func show(relativeTo view: NSView, at selectionRect: CGRect, parent: NSWindow) {
        self.parent = parent
        let size = panel.frame.size
        let screen = NSScreen.screens.first { $0.frame.intersects(selectionRect) } ?? NSScreen.main
        var topLeft = CGPoint(x: selectionRect.minX, y: selectionRect.minY - size.height - 10)
        if let frame = screen?.visibleFrame {
            if topLeft.y < frame.minY + 8 {
                topLeft.y = selectionRect.maxY + 10
            }
            topLeft.x = min(max(topLeft.x, frame.minX + 8), frame.maxX - size.width - 8)
            topLeft.y = min(max(topLeft.y, frame.minY + 8), frame.maxY - 8)
        }
        panel.setFrameTopLeftPoint(topLeft)
        parent.addChildWindow(panel, ordered: .above)
        panel.makeKeyAndOrderFront(nil)
    }

    private func apply(_ rect: CGRect) {
        session.applySizeInput(rect)
        dismiss()
    }

    func closePanel() {
        dismiss()
    }

    private func dismiss() {
        if let parent { parent.removeChildWindow(panel) }
        panel.orderOut(nil)
        parent?.makeKeyAndOrderFront(nil)
        parent?.makeFirstResponder(parent?.contentView)
        onDismiss?()
    }
}

// MARK: - Toast

@MainActor
enum Toast {
    private static var panel: NSPanel?

    static func show(_ text: String) {
        panel?.orderOut(nil)
        let font = NSFont.systemFont(ofSize: 13, weight: .medium)
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.white]
        let string = NSAttributedString(string: text, attributes: attributes)
        let textSize = string.size()
        let size = CGSize(width: textSize.width + 32, height: 34)
        let panel = NSPanel(contentRect: CGRect(origin: .zero, size: size),
                            styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.level = .screenSaver + 2
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        let container = NSView(frame: CGRect(origin: .zero, size: size))
        container.wantsLayer = true
        container.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.8).cgColor
        container.layer?.cornerRadius = 7
        let label = NSTextField(labelWithString: text)
        label.font = font
        label.textColor = .white
        label.frame = CGRect(x: 16, y: (size.height - textSize.height) / 2,
                            width: textSize.width, height: textSize.height)
        container.addSubview(label)
        panel.contentView = container
        if let screen = NSScreen.main {
            let origin = CGPoint(x: screen.visibleFrame.midX - size.width / 2,
                                 y: screen.visibleFrame.maxY - 96)
            panel.setFrameTopLeftPoint(origin)
        }
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            panel.animator().alphaValue = 1
        }
        Toast.panel = panel
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
            guard Toast.panel === panel else { return }
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.25
                panel.animator().alphaValue = 0
            }, completionHandler: {
                panel.orderOut(nil)
                if Toast.panel === panel { Toast.panel = nil }
            })
        }
    }
}
