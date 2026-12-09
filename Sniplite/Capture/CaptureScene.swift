import AppKit
import CoreGraphics

struct ScreenShot {
    let screen: NSScreen
    let image: CGImage
    let frame: CGRect
    let overlayRect: CGRect
    let scale: CGFloat
}

final class CaptureScene {
    let union: CGRect
    let shots: [ScreenShot]
    private let primaryHeight: CGFloat

    init(shots: [ScreenShot], union: CGRect) {
        self.shots = shots
        self.union = union
        self.primaryHeight = NSScreen.screens.first(where: { $0.frame.origin == .zero })?.frame.height
            ?? NSScreen.main?.frame.height ?? 0
    }

    convenience init(images: [(NSScreen, CGImage)]) {
        let union = WindowGeometry.unionFrame()
        let shots = images.map { screen, image -> ScreenShot in
            ScreenShot(screen: screen, image: image, frame: screen.frame,
                       overlayRect: WindowGeometry.overlayRect(for: screen, union: union),
                       scale: CGFloat(image.width) / max(1, screen.frame.width))
        }
        self.init(shots: shots, union: union)
    }

    func shot(atOverlay point: CGPoint) -> ScreenShot? {
        shots.first { $0.overlayRect.contains(point) }
    }

    func shot(forOverlay rect: CGRect) -> ScreenShot? {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        return shot(atOverlay: center)
            ?? shots.max { lhs, rhs in lhs.overlayRect.intersection(rect).area < rhs.overlayRect.intersection(rect).area }
    }

    func scale(atOverlay point: CGPoint) -> CGFloat {
        shot(atOverlay: point)?.scale ?? NSScreen.main?.backingScaleFactor ?? 2
    }

    func scale(forOverlay rect: CGRect) -> CGFloat {
        shot(forOverlay: rect)?.scale ?? 2
    }

    func globalRect(fromOverlay rect: CGRect) -> CGRect {
        CGRect(x: rect.minX + union.minX,
               y: union.maxY - rect.maxY,
               width: rect.width, height: rect.height)
    }

    func overlayRect(fromGlobal rect: CGRect) -> CGRect {
        CGRect(x: rect.minX - union.minX,
               y: union.maxY - rect.maxY,
               width: rect.width, height: rect.height)
    }

    /// Convert a CGWindowList rect (top-left, primary display origin) to overlay coordinates.
    func overlayRect(fromWindowList rect: CGRect) -> CGRect {
        let top = primaryHeight - union.maxY
        return CGRect(x: rect.minX - union.minX, y: rect.minY - top, width: rect.width, height: rect.height)
    }

    /// The inverse of overlayRect(fromWindowList:), for CGEvent locations.
    func windowListPoint(fromOverlay point: CGPoint) -> CGPoint {
        let top = primaryHeight - union.maxY
        return CGPoint(x: point.x + union.minX, y: point.y + top)
    }

    func color(atOverlay point: CGPoint) -> NSColor? {
        guard let shot = shot(atOverlay: point) else { return nil }
        let localX = (point.x - shot.overlayRect.minX) * shot.scale
        let localY = (point.y - shot.overlayRect.minY) * shot.scale
        return shot.image.pixelColor(at: CGPoint(x: localX.rounded(.down), y: localY.rounded(.down)))
    }

    func crop(overlayRect rect: CGRect, scale outputScale: CGFloat? = nil) -> CGImage? {
        let clipped = rect.intersection(CGRect(origin: .zero, size: union.size))
        guard clipped.width >= 1, clipped.height >= 1 else { return nil }
        let targetScale = outputScale ?? scale(forOverlay: clipped)
        let pixelWidth = max(1, Int((clipped.width * targetScale).rounded()))
        let pixelHeight = max(1, Int((clipped.height * targetScale).rounded()))
        guard let context = CGContext(data: nil, width: pixelWidth, height: pixelHeight,
                                      bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        context.setFillColor(NSColor.black.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))
        context.translateBy(x: 0, y: CGFloat(pixelHeight))
        context.scaleBy(x: 1, y: -1)
        for shot in shots {
            let intersection = shot.overlayRect.intersection(clipped)
            if intersection.isEmpty { continue }
            let sourceRect = CGRect(
                x: (intersection.minX - shot.overlayRect.minX) * shot.scale,
                y: (intersection.minY - shot.overlayRect.minY) * shot.scale,
                width: intersection.width * shot.scale,
                height: intersection.height * shot.scale
            )
            guard let piece = shot.image.cropped(to: sourceRect) else { continue }
            let destination = CGRect(
                x: (intersection.minX - clipped.minX) * targetScale,
                y: (intersection.minY - clipped.minY) * targetScale,
                width: intersection.width * targetScale,
                height: intersection.height * targetScale
            )
            piece.drawFlipped(in: context, rect: destination)
        }
        return context.makeImage()
    }

    /// Crop exactly what a selection contains, at the display's native resolution.
    func cropNative(_ rect: CGRect) -> (image: CGImage, scale: CGFloat)? {
        let scale = scale(forOverlay: rect)
        guard let image = crop(overlayRect: rect, scale: scale) else { return nil }
        return (image, scale)
    }
}

private extension CGRect {
    var area: CGFloat { width * height }
}

struct DetectedRegion {
    let rect: CGRect          // overlay coordinates
    let title: String
    let appName: String
    let windowID: CGWindowID?
    let isElement: Bool
    let axElement: AXUIElement?

    var displayTitle: String {
        if !title.isEmpty { return title }
        return appName
    }
}

final class WindowDetector {
    private var lastPoint: CGPoint = .zero
    private var cycleIndex = 0
    private var cycleKey: String = ""

    func resetCycle() {
        cycleIndex = 0
        cycleKey = ""
    }

    func regions(at point: CGPoint, scene: CaptureScene, detect: String, ownPID: pid_t) -> [DetectedRegion] {
        var regions: [DetectedRegion] = []

        if detect == "elements", Permissions.hasAccessibility {
            regions.append(contentsOf: accessibilityRegions(at: scene.windowListPoint(fromOverlay: point), scene: scene))
        }

        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        if let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] {
            for info in list {
                guard let pid = info[kCGWindowOwnerPID as String] as? pid_t, pid != ownPID else { continue }
                let layer = info[kCGWindowLayer as String] as? Int ?? 0
                guard layer == 0 else { continue }
                let alpha = info[kCGWindowAlpha as String] as? Double ?? 1
                guard alpha > 0.01 else { continue }
                guard let boundsDict = info[kCGWindowBounds as String] as? [String: Any],
                      let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) else { continue }
                if bounds.width < 8 || bounds.height < 8 { continue }
                let overlay = scene.overlayRect(fromWindowList: bounds)
                guard overlay.contains(point) else { continue }
                let owner = info[kCGWindowOwnerName as String] as? String ?? ""
                if owner == "Window Server" || owner == "Dock" { continue }
                let title = info[kCGWindowName as String] as? String ?? ""
                let windowID = info[kCGWindowNumber as String] as? CGWindowID
                regions.append(DetectedRegion(rect: overlay, title: title, appName: owner,
                                              windowID: windowID, isElement: false, axElement: nil))
            }
        }

        // Prefer the smallest region under the pointer: a panel inside a window wins.
        regions.sort { $0.rect.width * $0.rect.height < $1.rect.width * $1.rect.height }
        return regions
    }

    /// Walk the pointer through the candidates when the wheel turns.
    func cycled(_ regions: [DetectedRegion], at point: CGPoint, step: Int) -> DetectedRegion? {
        guard !regions.isEmpty else { return nil }
        let key = "\(Int(point.x / 4)),\(Int(point.y / 4)),\(regions.count)"
        if key != cycleKey {
            cycleKey = key
            cycleIndex = 0
        } else {
            cycleIndex = (cycleIndex + step) % regions.count
            if cycleIndex < 0 { cycleIndex += regions.count }
        }
        return regions[cycleIndex % regions.count]
    }

    private func accessibilityRegions(at point: CGPoint, scene: CaptureScene) -> [DetectedRegion] {
        let system = AXUIElementCreateSystemWide()
        var element: AXUIElement?
        let result = AXUIElementCopyElementAtPosition(system, Float(point.x), Float(point.y), &element)
        guard result == .success, var current = element else { return [] }
        var regions: [DetectedRegion] = []
        for depth in 0..<3 {
            if let rect = frame(of: current) {
                let overlay = scene.overlayRect(fromWindowList: rect)
                if overlay.width >= 4, overlay.height >= 4 {
                    let title = attribute(current, kAXTitleAttribute) as? String
                        ?? attribute(current, kAXDescriptionAttribute) as? String ?? ""
                    let app = attribute(current, kAXRoleDescriptionAttribute) as? String ?? ""
                    regions.append(DetectedRegion(rect: overlay, title: title, appName: app,
                                                  windowID: nil, isElement: true, axElement: current))
                }
            }
            guard let rawParent = attribute(current, kAXParentAttribute),
                  CFGetTypeID(rawParent) == AXUIElementGetTypeID() else { break }
            current = rawParent as! AXUIElement
            _ = depth
        }
        return regions
    }

    private func frame(of element: AXUIElement) -> CGRect? {
        var position = CGPoint.zero
        var size = CGSize.zero
        guard let rawPosition = attribute(element, kAXPositionAttribute),
              let rawSize = attribute(element, kAXSizeAttribute),
              CFGetTypeID(rawPosition) == AXValueGetTypeID(),
              CFGetTypeID(rawSize) == AXValueGetTypeID() else { return nil }
        let positionValue = rawPosition as! AXValue
        let sizeValue = rawSize as! AXValue
        guard AXValueGetValue(positionValue, .cgPoint, &position),
              AXValueGetValue(sizeValue, .cgSize, &size) else { return nil }
        return CGRect(origin: position, size: size)
    }

    private func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, name as CFString, &value)
        return result == .success ? value : nil
    }
}
