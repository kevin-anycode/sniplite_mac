import AppKit
import ScreenCaptureKit
import CoreGraphics

enum CaptureError: LocalizedError {
    case noPermission
    case noDisplays
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .noPermission: return "Screen Recording permission is required."
        case .noDisplays: return "No display could be captured."
        case .failed(let message): return message
        }
    }
}

final class ScreenCaptureService {
    static let shared = ScreenCaptureService()

    private func shareableContent() async throws -> SCShareableContent {
        try await SCShareableContent.current
    }

    private func screen(for display: SCDisplay) -> NSScreen? {
        NSScreen.screens.first { screen in
            let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            return number?.uint32Value == display.displayID
        }
    }

    private func ownApplication(in content: SCShareableContent) -> [SCRunningApplication] {
        content.applications.filter { $0.processID == getpid() }
    }

    private func ownWindows(in content: SCShareableContent) -> [SCWindow] {
        content.windows.filter { $0.owningApplication?.processID == getpid() }
    }

    private func filter(for display: SCDisplay, content: SCShareableContent) -> SCContentFilter {
        SCContentFilter(display: display,
                        excludingApplications: ownApplication(in: content),
                        exceptingWindows: ownWindows(in: content))
    }

    func captureAllScreens() async throws -> [(NSScreen, CGImage)] {
        let content: SCShareableContent
        do {
            content = try await shareableContent()
        } catch {
            throw CaptureError.failed(error.localizedDescription)
        }
        guard !content.displays.isEmpty else { throw CaptureError.noDisplays }

        var results: [(NSScreen, CGImage)] = []
        for display in content.displays {
            guard let nsScreen = screen(for: display) else { continue }
            let configuration = SCStreamConfiguration()
            configuration.width = display.width
            configuration.height = display.height
            configuration.showsCursor = false
            configuration.capturesAudio = false
            configuration.queueDepth = 1
            if #available(macOS 14.0, *) {
                configuration.captureResolution = .best
            }
            do {
                let image = try await SCScreenshotManager.captureImage(
                    contentFilter: filter(for: display, content: content),
                    configuration: configuration)
                results.append((nsScreen, image))
            } catch {
                NSLog("sniplite: display %u capture failed: %@", display.displayID, error.localizedDescription)
            }
        }
        if results.isEmpty { throw CaptureError.failed("The screen could not be captured.") }
        return results.sorted { $0.0.frame.minX < $1.0.frame.minX }
    }

    /// Capture one screen at its native resolution, optionally cropped to a rect in
    /// that screen's AppKit coordinates (bottom-left origin).
    func captureScreen(_ screen: NSScreen, rect: CGRect? = nil) async throws -> CGImage {
        let content: SCShareableContent
        do {
            content = try await shareableContent()
        } catch {
            throw CaptureError.failed(error.localizedDescription)
        }
        guard let display = content.displays.first(where: { display in
            let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            return number?.uint32Value == display.displayID
        }) else { throw CaptureError.noDisplays }

        let scale = screen.backingScaleFactor
        let configuration = SCStreamConfiguration()
        configuration.showsCursor = false
        configuration.capturesAudio = false
        if let rect, rect.width >= 1, rect.height >= 1 {
            // sourceRect is in the display's point space, origin at its top-left.
            configuration.sourceRect = CGRect(x: rect.minX, y: screen.frame.height - rect.maxY,
                                              width: rect.width, height: rect.height)
            configuration.width = Int((rect.width * scale).rounded())
            configuration.height = Int((rect.height * scale).rounded())
        } else {
            configuration.width = display.width
            configuration.height = display.height
        }
        if #available(macOS 14.0, *) {
            configuration.captureResolution = .best
        }
        do {
            return try await SCScreenshotManager.captureImage(
                contentFilter: filter(for: display, content: content),
                configuration: configuration)
        } catch {
            // Fall back to a full-display capture and crop it ourselves.
            guard let rect else { throw CaptureError.failed(error.localizedDescription) }
            let full = try await captureScreen(screen)
            let pixelRect = CGRect(x: rect.minX * scale,
                                   y: (screen.frame.height - rect.maxY) * scale,
                                   width: rect.width * scale, height: rect.height * scale)
            guard let cropped = full.cropped(to: pixelRect) else {
                throw CaptureError.failed(error.localizedDescription)
            }
            return cropped
        }
    }

    /// Capture the frontmost window at its native size, without drawing our own UI.
    func captureActiveWindow() async throws -> (CGImage, NSRunningApplication?) {
        let content = try await shareableContent()
        var app = NSWorkspace.shared.frontmostApplication
        if app?.processIdentifier == getpid() {
            // Invoked from the menu bar: find the frontmost window that is not ours.
            if let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] {
                for info in list {
                    guard let pid = info[kCGWindowOwnerPID as String] as? pid_t, pid != getpid() else { continue }
                    let layer = info[kCGWindowLayer as String] as? Int ?? 0
                    guard layer == 0 else { continue }
                    if let bounds = info[kCGWindowBounds as String] as? [String: Any],
                       let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary), rect.width > 40, rect.height > 40,
                       let owner = NSRunningApplication(processIdentifier: pid) {
                        app = owner
                        break
                    }
                }
            }
        }
        guard let app else { throw CaptureError.noDisplays }
        let windows = content.windows.filter {
            $0.owningApplication?.processID == app.processIdentifier &&
            $0.windowLayer == 0 && $0.frame.width > 20 && $0.frame.height > 20
        }
        guard let window = windows.max(by: { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }) else { throw CaptureError.noDisplays }
        let configuration = SCStreamConfiguration()
        let scale = NSScreen.screens.first?.backingScaleFactor ?? 2
        configuration.width = Int(window.frame.width * scale)
        configuration.height = Int(window.frame.height * scale)
        configuration.showsCursor = false
        configuration.capturesAudio = false
        let filter = SCContentFilter(desktopIndependentWindow: window)
        let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
        return (image, app)
    }
}
