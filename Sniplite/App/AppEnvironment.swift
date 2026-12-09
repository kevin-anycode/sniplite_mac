import AppKit
import Combine

enum SettingsTab: Int, CaseIterable {
    case general
    case capture
    case hotkeys
    case recording
    case ocr
    case advanced
}

@MainActor
final class AppEnvironment: NSObject, ObservableObject, CaptureSessionDelegate {
    static let shared = AppEnvironment()

    @Published var config: Config {
        didSet {
            guard ready else { return }
            handleConfigChange(oldValue)
        }
    }
    @Published var settingsTab: SettingsTab = .general

    let pins = PinManager.shared
    private(set) var activeSession: CaptureSession?
    private var captureBusy = false
    private var previousApp: NSRunningApplication?
    private var suppressReactivate = false
    private var statusItem: NSStatusItem?
    private var settingsWindow: SettingsWindowController?
    private var saveWork: DispatchWorkItem?
    private var ready = false
    private var launchCapture = false
    private var hotkeysSuspended = false
    private var activationObserver: NSObjectProtocol?

    private override init() {
        self.config = Config.load()
        super.init()
    }

    func start() {
        ready = true
        L.language = config.language
        PinManager.shared.keepOnTop = config.pinsOnTop
        PinManager.shared.pinTextEnabled = config.pinText
        if config.launchAtLogin != LaunchAtLogin.isEnabled, LaunchAtLogin.isAvailable {
            _ = LaunchAtLogin.set(config.launchAtLogin)
        }
        PinManager.shared.onChanged = { [weak self] in self?.rebuildMenu() }
        HotkeyManager.shared.onAction = { [weak self] action in self?.perform(action) }
        HotkeyManager.shared.register(config.activeHotkeys)
        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.updateHotkeyAvailability() }
        }
        updateHotkeyAvailability()
        setupStatusItem()
        if config.openCaptureOnLaunch {
            launchCapture = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
                self?.startCapture(.normal)
            }
        }
    }

    // MARK: - Config

    private func handleConfigChange(_ old: Config) {
        if old.language != config.language { L.language = config.language }
        if old.hotkeys != config.hotkeys, !hotkeysSuspended { HotkeyManager.shared.register(config.activeHotkeys) }
        if old.blockFullscreen != config.blockFullscreen || old.blockedApps != config.blockedApps {
            updateHotkeyAvailability()
        }
        if old.pinsOnTop != config.pinsOnTop { PinManager.shared.setKeepOnTop(config.pinsOnTop) }
        if old.pinText != config.pinText { PinManager.shared.pinTextEnabled = config.pinText }
        if old.showMenuIcon != config.showMenuIcon { statusItem?.isVisible = config.showMenuIcon }
        if old.launchAtLogin != config.launchAtLogin, config.launchAtLogin != LaunchAtLogin.isEnabled {
            _ = LaunchAtLogin.set(config.launchAtLogin)
        }
        if old.language != config.language || old.showMenuIcon != config.showMenuIcon { rebuildMenu() }
        scheduleSave()
    }

    private func scheduleSave() {
        saveWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.config.save() }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    func saveConfig() {
        saveWork?.cancel()
        config.save()
    }

    func recordSavedImage(_ url: URL) {
        config.lastSaveDir = url.deletingLastPathComponent().path
        saveConfig()
    }

    // MARK: - Menu bar

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "viewfinder", accessibilityDescription: "sniplite")
        item.button?.image?.isTemplate = true
        item.button?.toolTip = "sniplite"
        statusItem = item
        item.isVisible = config.showMenuIcon
        rebuildMenu()
    }

    func rebuildMenu() {
        guard let item = statusItem else { return }
        if !config.showMenuIcon {
            item.menu = nil
            return
        }
        let menu = NSMenu()
        menu.autoenablesItems = false

        func add(_ title: String, _ action: Selector, _ shortcut: KeyCombo? = nil, enabled: Bool = true,
                 state: Bool? = nil) {
            let item = NSMenuItem(title: shortcut.map { "\(title)   \($0.display)" } ?? title,
                                  action: action, keyEquivalent: "")
            item.target = self
            item.isEnabled = enabled
            if let state { item.state = state ? .on : .off }
            menu.addItem(item)
        }

        add(L.t("H_CAPTURE"), #selector(menuCapture), config.hotkey(.capture))
        if let combo = config.hotkey(.captureCopy) {
            add(LM.t("CAPTURE_AND_COPY", "Capture and copy"), #selector(menuCaptureCopy), combo)
        } else {
            add(LM.t("CAPTURE_AND_COPY", "Capture and copy"), #selector(menuCaptureCopy))
        }
        add(L.t("H_QUICK"), #selector(menuQuick), config.hotkey(.quick))
        menu.addItem(.separator())
        add(L.t("H_PIN"), #selector(menuPin), config.hotkey(.pin))
        add(L.t("H_TOGGLE"), #selector(menuTogglePins), config.hotkey(.togglePins),
            state: !pins.pinsHidden)
        add(LM.t("PIN_MENU_CLOSE_ALL", "Close all pins"), #selector(menuClosePins), enabled: pins.count > 0)
        menu.addItem(.separator())
        add(L.t("H_OCR"), #selector(menuOCR), config.hotkey(.ocr))
        add(L.t("H_OCRCOPY"), #selector(menuOCRCopy), config.hotkey(.ocrCopy))
        add(L.t("H_PICK"), #selector(menuPick), config.hotkey(.pick))
        add(L.t("H_RECORD"), #selector(menuRecord), config.hotkey(.record))
        menu.addItem(.separator())
        add(L.t("H_WINDOW"), #selector(menuWindow), config.hotkey(.window))
        add(L.t("H_LONG"), #selector(menuLong), config.hotkey(.long))
        menu.addItem(.separator())
        add(LM.t("SETTINGS", "Settings…"), #selector(menuSettings))
        add(LM.t("ABOUT", "About sniplite"), #selector(menuAbout))
        menu.addItem(.separator())
        add(LM.t("QUIT", "Quit sniplite"), #selector(menuQuit))
        item.menu = menu
    }

    // MARK: - Capture

    func startCapture(_ mode: CaptureMode) {
        guard !captureBusy, activeSession == nil, !RecordingController.shared.isBusy else { return }
        guard ensureScreenPermission() else { return }
        captureBusy = true
        suppressReactivate = false
        previousApp = NSWorkspace.shared.frontmostApplication
        Task {
            do {
                let images = try await ScreenCaptureService.shared.captureAllScreens()
                await MainActor.run {
                    self.presentCapture(images: images, mode: mode)
                }
            } catch {
                await MainActor.run {
                    self.captureBusy = false
                    self.showError(error.localizedDescription)
                }
            }
        }
    }

    private func presentCapture(images: [(NSScreen, CGImage)], mode: CaptureMode) {
        let scene = CaptureScene(images: images)
        let session = CaptureSession(scene: scene, mode: mode, config: config, delegate: self)
        activeSession = session
        session.present()
    }

    func startQuickCapture() {
        menuQuick()
    }

    func editImage(_ image: CGImage, scale: CGFloat, appName: String, pin: PinWindowController?) {
        guard !captureBusy, activeSession == nil, !RecordingController.shared.isBusy else { return }
        captureBusy = true
        previousApp = NSWorkspace.shared.frontmostApplication
        suppressReactivate = true
        Task {
            let images = (try? await ScreenCaptureService.shared.captureAllScreens()) ?? []
            await MainActor.run {
                let scene: CaptureScene
                if images.isEmpty {
                    let frame = NSScreen.main?.frame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
                    scene = CaptureScene(shots: [], union: frame)
                } else {
                    scene = CaptureScene(images: images)
                }
                let session = CaptureSession(scene: scene, mode: .normal, config: self.config,
                                             delegate: self, fixedImage: image,
                                             fixedScale: scale, fixedAppName: appName)
                session.onEditedImage = { [weak pin] image in
                    pin?.updateImage(image)
                }
                session.onApplyToPin = { [weak pin] image in
                    pin?.updateImage(image)
                }
                self.activeSession = session
                session.present()
            }
        }
    }

    // MARK: - Quick actions

    @objc func menuCapture() { startCapture(.normal) }
    @objc func menuCaptureCopy() { startCapture(.copy) }
    @objc func menuQuick() { quickCapture() }
    @objc func menuPin() { pinClipboard() }
    @objc func menuTogglePins() { pins.toggleVisibility() }
    @objc func menuClosePins() { pins.closeAll() }
    @objc func menuOCR() { startCapture(.ocr) }
    @objc func menuOCRCopy() { startCapture(.ocrCopy) }
    @objc func menuPick() { pickColor() }
    @objc func menuRecord() { startCapture(.recordAuto) }
    @objc func menuWindow() { saveActiveWindow() }
    @objc func menuLong() { startCapture(.long) }
    @objc func menuSettings() { showSettings(tab: .general) }
    @objc func menuAbout() { showAbout() }
    @objc func menuUpdates() {
        NSWorkspace.shared.open(URL(string: "https://github.com/MrTangLuyao/sniplite/releases")!)
    }
    @objc func menuQuit() { NSApp.terminate(nil) }

    func perform(_ action: HotkeyAction) {
        switch action {
        case .capture: startCapture(.normal)
        case .captureCopy: startCapture(.copy)
        case .quick: quickCapture()
        case .pin: pinClipboard()
        case .togglePins: pins.toggleVisibility()
        case .pick: pickColor()
        case .record: startCapture(.recordAuto)
        case .ocr: startCapture(.ocr)
        case .ocrCopy: startCapture(.ocrCopy)
        case .window: saveActiveWindow()
        case .long: startCapture(.long)
        }
    }

    private func quickCapture() {
        guard !captureBusy, activeSession == nil, !RecordingController.shared.isBusy else { return }
        guard ensureScreenPermission() else { return }
        let point = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? NSScreen.main else { return }
        captureBusy = true
        let app = NSWorkspace.shared.frontmostApplication?.localizedName
        Task {
            do {
                let image = try await ScreenCaptureService.shared.captureScreen(screen)
                await MainActor.run {
                    self.captureBusy = false
                    let name = self.config.makeFileName(app: app)
                    if let url = FileExport.savePNG(image, to: self.config.resolvedSaveDirectory, name: name) {
                        self.recordSavedImage(url)
                        Toast.show("\(LM.t("SAVED", "Saved"))  \(url.lastPathComponent)")
                    }
                }
            } catch {
                await MainActor.run {
                    self.captureBusy = false
                    self.showError(error.localizedDescription)
                }
            }
        }
    }

    private func saveActiveWindow() {
        guard !captureBusy, activeSession == nil, !RecordingController.shared.isBusy else { return }
        guard ensureScreenPermission() else { return }
        captureBusy = true
        Task {
            do {
                let (image, app) = try await ScreenCaptureService.shared.captureActiveWindow()
                await MainActor.run {
                    self.captureBusy = false
                    let name = self.config.makeFileName(app: app?.localizedName)
                    if let url = FileExport.savePNG(image, to: self.config.resolvedSaveDirectory, name: name) {
                        self.recordSavedImage(url)
                        Toast.show("\(LM.t("SAVED", "Saved"))  \(url.lastPathComponent)")
                    }
                }
            } catch {
                await MainActor.run {
                    self.captureBusy = false
                    self.showError(error.localizedDescription)
                }
            }
        }
    }

    private func pinClipboard() {
        if let image = NSPasteboard.general.image {
            pins.pin(image: image, scale: 1,
                     appName: "sniplite", at: NSEvent.mouseLocation)
            return
        }
        if let text = NSPasteboard.general.text, pins.pinText(text, at: NSEvent.mouseLocation) {
            return
        }
        Toast.show(LM.t("NO_PIN_IMAGE", "There is no image on the clipboard."))
    }

    private func pickColor() {
        guard !RecordingController.shared.isBusy else { return }
        suppressReactivate = false
        ColorPickerController.shared.start(config: config)
    }

    // MARK: - Settings / about

    func showSettings(tab: SettingsTab = .general) {
        settingsTab = tab
        if settingsWindow == nil {
            settingsWindow = SettingsWindowController(environment: self)
        }
        settingsWindow?.showWindow(nil)
        settingsWindow?.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func showAbout() {
        let alert = NSAlert()
        alert.messageText = "sniplite"
        alert.informativeText = "\(LM.tf("VERSION", "Version %@", "1.0.0"))\n\n\(LM.t("ABOUT_TEXT", "A tiny, fast screenshot and pin tool."))"
        alert.addButton(withTitle: LM.t("OK", "OK"))
        alert.addButton(withTitle: LM.t("GITHUB", "View on GitHub"))
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertSecondButtonReturn {
            NSWorkspace.shared.open(URL(string: "https://github.com/MrTangLuyao/sniplite")!)
        }
    }

    func ensureScreenPermission() -> Bool {
        if Permissions.hasScreenRecording { return true }
        Permissions.requestScreenRecording()
        showScreenPermissionAlert()
        return false
    }

    func showScreenPermissionAlert() {
        let alert = NSAlert()
        alert.messageText = LM.t("SCREEN_PERMISSION_TITLE", "Screen Recording permission needed")
        alert.informativeText = LM.t("SCREEN_PERMISSION_BODY", "Allow sniplite in System Settings → Privacy & Security → Screen Recording, then restart it.")
        alert.addButton(withTitle: LM.t("OPEN_SETTINGS", "Open System Settings"))
        alert.addButton(withTitle: LM.t("CANCEL", "Cancel"))
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            Permissions.openScreenRecordingSettings()
        }
    }

    func showError(_ message: String) {
        let alert = NSAlert()
        alert.messageText = LM.t("FAILED", "Something went wrong")
        alert.informativeText = message
        alert.addButton(withTitle: LM.t("OK", "OK"))
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    // MARK: - CaptureSessionDelegate

    func captureSession(_ session: CaptureSession, didRequestPin image: CGImage, scale: CGFloat, appName: String) {
        pins.pin(image: image, scale: scale, appName: appName, at: NSEvent.mouseLocation)
    }

    func captureSession(_ session: CaptureSession, recognize image: CGImage, scale: CGFloat, copyOnly: Bool) {
        let languages = config.ocrLanguages
        let markdown = config.ocrTableMarkdown
        let selection = session.selection.map { session.scene.globalRect(fromOverlay: $0) }
        suppressReactivate = !copyOnly
        Task {
            let result = await OCRService.shared.recognize(image: image, languages: languages)
            await MainActor.run {
                if copyOnly {
                    if result.hasText {
                        NSPasteboard.general.writeText(result.text)
                        Toast.show(LM.t("COPIED", "Copied"))
                    } else {
                        Toast.show(LM.t("OCR_EMPTY", "No text was found."))
                    }
                } else if result.hasText {
                    OCRPanelController.show(result: result, near: selection, markdown: markdown)
                } else {
                    Toast.show(LM.t("OCR_EMPTY", "No text was found."))
                }
            }
        }
    }

    func captureSession(_ session: CaptureSession, startLong rect: CGRect, scene: CaptureScene) {
        suppressReactivate = false
        let controller = LongCaptureController(scene: scene, selection: rect, config: config,
                                               appName: session.sourceAppName)
        controller.onFinish = { [weak self] image, scale, name in
            ImageResultWindowController.show(image: image, scale: scale, name: name)
            self?.suppressReactivate = true
            self?.longCaptureController = nil
        }
        controller.onCancel = { [weak self] in
            self?.longCaptureController = nil
        }
        longCaptureController = controller
        controller.start()
    }

    func captureSession(_ session: CaptureSession, startRecording rect: CGRect, scene: CaptureScene,
                        gif: Bool, autoStart: Bool) {
        suppressReactivate = false
        RecordingController.shared.begin(scene: scene, rect: rect, gif: gif, config: config,
                                         appName: session.sourceAppName, autoStart: autoStart)
    }

    func captureSession(_ session: CaptureSession, didSaveImageAt url: URL) {
        recordSavedImage(url)
    }

    func captureSession(_ session: CaptureSession, didChangePalette palette: [String]) {
        config.palette = palette
    }

    func captureSessionDidClose(_ session: CaptureSession) {
        if activeSession === session { activeSession = nil }
        captureBusy = false
        if config.quitAfterCapture, launchCapture {
            NSApp.terminate(nil)
            return
        }
        if !suppressReactivate, let previousApp, previousApp.processIdentifier != getpid() {
            previousApp.activate(options: [.activateIgnoringOtherApps])
        }
        suppressReactivate = false
    }

    private var longCaptureController: LongCaptureController?
    // MARK: - Command line

    func handleCLI(_ arguments: [String]) {
        guard let command = arguments.first else { return }
        switch command.lowercased() {
        case "help", "--help", "-h":
            print("""
            sniplite — a tiny, fast screenshot and pin tool

            Usage:
              sniplite                      Run in the menu bar
              sniplite settings             Open Settings
              sniplite pick                 Open the color picker
              sniplite capture --once       Capture the screen under the pointer to the save folder
              sniplite capture --rect X,Y,W,H
                                            Capture X,Y,W,H in pixels of the main screen

            Capture and pin hotkeys are configurable in Settings → Shortcuts.
            """)
            NSApp.terminate(nil)
        case "settings":
            showSettings(tab: .general)
        default:
            print("Unknown command: \(command). Try `sniplite help`.")
            NSApp.terminate(nil)
        }
    }

    private func cliCapture(rect: CGRect?) {
        guard ensureScreenPermission() else { return }
        let screen = NSScreen.main ?? NSScreen.screens.first
        guard let screen else { NSApp.terminate(nil); return }
        let scale = screen.backingScaleFactor
        Task {
            do {
                let full = try await ScreenCaptureService.shared.captureScreen(screen)
                var image = full
                if let rect {
                    let pixelRect = CGRect(x: rect.minX * scale, y: rect.minY * scale,
                                           width: rect.width * scale, height: rect.height * scale)
                    if let cropped = full.cropped(to: pixelRect) { image = cropped }
                }
                await MainActor.run {
                    let name = self.config.makeFileName(app: NSWorkspace.shared.frontmostApplication?.localizedName)
                    if let url = FileExport.savePNG(image, to: self.config.resolvedSaveDirectory, name: name) {
                        print(url.path)
                    }
                    NSApp.terminate(nil)
                }
            } catch {
                await MainActor.run {
                    print("Capture failed: \(error.localizedDescription)")
                    NSApp.terminate(nil)
                }
            }
        }
    }

    private func updateHotkeyAvailability() {
        guard ready else { return }
        let app = NSWorkspace.shared.frontmostApplication
        var shouldSuspend = false
        if let app, app.processIdentifier != getpid() {
            if config.blockFullscreen, isFullscreen(app) { shouldSuspend = true }
            if !shouldSuspend, isBlocked(app) { shouldSuspend = true }
        }
        if shouldSuspend != hotkeysSuspended {
            hotkeysSuspended = shouldSuspend
            if shouldSuspend {
                HotkeyManager.shared.register([:])
            } else {
                HotkeyManager.shared.register(config.activeHotkeys)
            }
        }
    }

    private func isFullscreen(_ app: NSRunningApplication) -> Bool {
        guard let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return false }
        for info in windows {
            guard let pid = info[kCGWindowOwnerPID as String] as? pid_t, pid == app.processIdentifier else { continue }
            let layer = info[kCGWindowLayer as String] as? Int ?? 0
            guard layer == 0 else { continue }
            guard let boundsDict = info[kCGWindowBounds as String] as? [String: Any],
                  let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) else { continue }
            for screen in NSScreen.screens {
                let frame = screen.frame
                if abs(bounds.minX - frame.minX) < 3, abs(bounds.minY - (NSScreen.screens.first?.frame.height ?? 0) + frame.maxY) < 6,
                   abs(bounds.width - frame.width) < 3, abs(bounds.height - frame.height) < 3 {
                    return true
                }
            }
        }
        return false
    }

    private func isBlocked(_ app: NSRunningApplication) -> Bool {
        let names = [app.localizedName, app.bundleIdentifier, app.executableURL?.lastPathComponent]
            .compactMap { $0?.lowercased() }
        return config.blockedApps.contains { blocked in
            let needle = blocked.lowercased()
            return names.contains { $0 == needle || $0.contains(needle) }
        }
    }

    @objc private func activeAppChanged() { updateHotkeyAvailability() }



}
