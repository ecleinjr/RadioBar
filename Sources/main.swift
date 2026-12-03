// RadioBar — a tiny menu bar radio player for macOS.
// Default station: WPRB 103.3 FM, Princeton NJ.

import AppKit
import AVFoundation
import MediaPlayer
import ServiceManagement

struct Station: Codable, Equatable {
    var name: String
    var url: String
}

let defaultStations: [Station] = [
    Station(name: "WPRB 103.3 FM — Princeton",            url: "https://wprb.streamguys1.com/listen.mp3"),
    Station(name: "WWFM 89.1 — Classical, Trenton",        url: "https://wwfm.streamguys1.com/live-mp3"),
    Station(name: "WRSU 88.7 — Rutgers",                   url: "https://wrsu-libstrm.radioca.st/stream"),
    Station(name: "WXPN 88.5 — Philadelphia",              url: "https://wxpnhi.xpn.org/xpnhi"),
    Station(name: "WHYY 90.9 — NPR Philadelphia",          url: "https://whyy.streamguys1.com/whyy-mp3"),
    Station(name: "WRTI 90.1 — Jazz",                      url: "https://wrti-live.streamguys1.com/jazz-mp3"),
    Station(name: "WRTI 90.1 — Classical",                 url: "https://wrti-live.streamguys1.com/classical-mp3"),
    Station(name: "WNYC 93.9 — NPR New York",              url: "https://fm939.wnyc.org/wnycfm"),
    Station(name: "WQXR 105.9 — Classical New York",       url: "https://stream.wqxr.org/wqxr"),
    Station(name: "WKCR 89.9 — Columbia University",       url: "https://wkcr.streamguys1.com/live"),
    Station(name: "WBGO 88.3 — Jazz, Newark",              url: "https://ais-sa8.cdnstream1.com/3629_128.mp3"),
    Station(name: "WFMU 91.1 — Freeform, Jersey City",     url: "https://stream0.wfmu.org/freeform-128k"),
]

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, AVPlayerItemMetadataOutputPushDelegate {
    private var statusItem: NSStatusItem!
    private let player = AVPlayer()
    private var statusObs: NSKeyValueObservation?
    private let defaults = UserDefaults.standard

    private var stations: [Station] = []
    private var current: Station!
    private var isPlaying = false
    private var nowPlayingTitle: String?

    // MARK: lifecycle
    func applicationDidFinishLaunching(_ note: Notification) {
        loadStations()
        player.volume = defaults.object(forKey: "volume") as? Float ?? 0.8
        player.isMuted = false
        player.automaticallyWaitsToMinimizeStalling = true

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.autosaveName = "RadioBarItem"
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        statusObs = player.observe(\.timeControlStatus, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async { self?.refreshIcon() }
        }
        NotificationCenter.default.addObserver(self, selector: #selector(streamFailed),
                                               name: .AVPlayerItemFailedToPlayToEndTime, object: nil)
        setupMediaKeys()
        refreshIcon()
    }

    // MARK: stations persistence
    private func loadStations() {
        if let data = defaults.data(forKey: "stations"),
           let saved = try? JSONDecoder().decode([Station].self, from: data), !saved.isEmpty {
            stations = saved
        } else {
            stations = defaultStations
        }
        let lastURL = defaults.string(forKey: "currentURL")
        current = stations.first { $0.url == lastURL } ?? stations[0]
    }

    private func saveStations() {
        if let data = try? JSONEncoder().encode(stations) { defaults.set(data, forKey: "stations") }
    }

    // MARK: playback
    private func play() {
        guard let url = URL(string: current.url) else { return }
        let item = AVPlayerItem(url: url)
        let meta = AVPlayerItemMetadataOutput(identifiers: nil)
        meta.setDelegate(self, queue: .main)
        item.add(meta)
        nowPlayingTitle = nil
        player.replaceCurrentItem(with: item)
        player.play()
        isPlaying = true
        updateNowPlayingInfo()
        refreshIcon()
    }

    private func stop() {
        player.pause()
        player.replaceCurrentItem(with: nil)   // drop the live buffer so resume is truly live
        isPlaying = false
        nowPlayingTitle = nil
        updateNowPlayingInfo()
        refreshIcon()
    }

    @objc private func togglePlay() { isPlaying ? stop() : play() }

    @objc private func toggleMute() {
        player.isMuted.toggle()
        refreshIcon()
    }

    @objc private func selectStation(_ sender: NSMenuItem) {
        guard let s = sender.representedObject as? Int, stations.indices.contains(s) else { return }
        current = stations[s]
        defaults.set(current.url, forKey: "currentURL")
        play()
    }

    @objc private func volumeChanged(_ sender: NSSlider) {
        player.volume = sender.floatValue
        defaults.set(player.volume, forKey: "volume")
        if player.isMuted && player.volume > 0 { player.isMuted = false; refreshIcon() }
    }

    @objc private func streamFailed() {
        DispatchQueue.main.async {
            self.isPlaying = false
            self.refreshIcon()
            let a = NSAlert()
            a.messageText = "Couldn't play \(self.current.name)"
            a.informativeText = "The stream may be offline, or you may not be connected to the internet."
            NSApp.activate(ignoringOtherApps: true)
            a.runModal()
        }
    }

    // ICY "now playing" metadata (shown when the station provides it)
    func metadataOutput(_ output: AVPlayerItemMetadataOutput,
                        didOutputTimedMetadataGroups groups: [AVTimedMetadataGroup],
                        from track: AVPlayerItemTrack?) {
        let title = groups.flatMap { $0.items }.compactMap { $0.stringValue }
            .first { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        nowPlayingTitle = title
        updateNowPlayingInfo()
        refreshIcon()
    }

    // MARK: station management
    @objc private func addStation() {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = "Add a Radio Station"
        a.informativeText = "Enter a name and a direct stream URL (e.g. .mp3, .aac, .m3u8)."
        let box = NSView(frame: NSRect(x: 0, y: 0, width: 320, height: 56))
        let name = NSTextField(frame: NSRect(x: 0, y: 30, width: 320, height: 24))
        name.placeholderString = "Station name"
        let url = NSTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 24))
        url.placeholderString = "https://…"
        box.addSubview(name); box.addSubview(url)
        a.accessoryView = box
        a.addButton(withTitle: "Add & Play")
        a.addButton(withTitle: "Cancel")
        a.window.initialFirstResponder = name
        guard a.runModal() == .alertFirstButtonReturn else { return }
        let n = name.stringValue.trimmingCharacters(in: .whitespaces)
        let u = url.stringValue.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty, let parsed = URL(string: u), parsed.scheme?.hasPrefix("http") == true else {
            let e = NSAlert(); e.messageText = "Please enter a name and a valid http(s) URL."; e.runModal(); return
        }
        stations.append(Station(name: n, url: u))
        saveStations()
        current = stations.last
        defaults.set(current.url, forKey: "currentURL")
        play()
    }

    @objc private func removeCurrentStation() {
        guard stations.count > 1, let idx = stations.firstIndex(of: current) else { return }
        let wasPlaying = isPlaying
        stations.remove(at: idx)
        saveStations()
        current = stations[0]
        defaults.set(current.url, forKey: "currentURL")
        wasPlaying ? play() : stop()
    }

    @objc private func resetStations() {
        stations = defaultStations
        defaults.removeObject(forKey: "stations")
        if !stations.contains(current) { current = stations[0]; if isPlaying { play() } }
    }

    @objc private func toggleLaunchAtLogin() {
        let svc = SMAppService.mainApp
        do {
            if svc.status == .enabled { try svc.unregister() } else { try svc.register() }
        } catch {
            let a = NSAlert(); a.messageText = "Couldn't change login item"
            a.informativeText = error.localizedDescription; a.runModal()
        }
    }

    // MARK: menu
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let header = NSMenuItem(title: current.name, action: nil, keyEquivalent: "")
        header.attributedTitle = NSAttributedString(string: current.name,
            attributes: [.font: NSFont.boldSystemFont(ofSize: 13)])
        menu.addItem(header)
        let status: String
        if !isPlaying { status = "Stopped" }
        else if player.timeControlStatus != .playing { status = "Connecting…" }
        else { status = nowPlayingTitle ?? (player.isMuted ? "Muted" : "Live") }
        let st = NSMenuItem(title: status, action: nil, keyEquivalent: "")
        st.isEnabled = false
        menu.addItem(st)
        menu.addItem(.separator())

        let playItem = NSMenuItem(title: isPlaying ? "Stop" : "Play", action: #selector(togglePlay), keyEquivalent: "p")
        playItem.image = NSImage(systemSymbolName: isPlaying ? "stop.fill" : "play.fill", accessibilityDescription: nil)
        playItem.target = self
        menu.addItem(playItem)

        let muteItem = NSMenuItem(title: player.isMuted ? "Unmute" : "Mute", action: #selector(toggleMute), keyEquivalent: "m")
        muteItem.image = NSImage(systemSymbolName: player.isMuted ? "speaker.wave.2.fill" : "speaker.slash.fill", accessibilityDescription: nil)
        muteItem.target = self
        menu.addItem(muteItem)

        // Volume slider
        let sliderView = NSView(frame: NSRect(x: 0, y: 0, width: 240, height: 28))
        let lo = NSImageView(frame: NSRect(x: 14, y: 6, width: 16, height: 16))
        lo.image = NSImage(systemSymbolName: "speaker.fill", accessibilityDescription: nil)
        lo.contentTintColor = .secondaryLabelColor
        let slider = NSSlider(value: Double(player.volume), minValue: 0, maxValue: 1,
                              target: self, action: #selector(volumeChanged(_:)))
        slider.frame = NSRect(x: 36, y: 4, width: 170, height: 20)
        slider.isContinuous = true
        let hi = NSImageView(frame: NSRect(x: 212, y: 6, width: 18, height: 16))
        hi.image = NSImage(systemSymbolName: "speaker.wave.3.fill", accessibilityDescription: nil)
        hi.contentTintColor = .secondaryLabelColor
        sliderView.addSubview(lo); sliderView.addSubview(slider); sliderView.addSubview(hi)
        let sliderItem = NSMenuItem(); sliderItem.view = sliderView
        menu.addItem(sliderItem)

        menu.addItem(.separator())
        let sh = NSMenuItem(title: "Stations", action: nil, keyEquivalent: "")
        sh.isEnabled = false
        menu.addItem(sh)
        for (i, s) in stations.enumerated() {
            let it = NSMenuItem(title: s.name, action: #selector(selectStation(_:)), keyEquivalent: i < 9 ? "\(i + 1)" : "")
            it.target = self
            it.representedObject = i
            it.state = (s == current) ? .on : .off
            menu.addItem(it)
        }
        menu.addItem(.separator())

        let manage = NSMenuItem(title: "Manage Stations", action: nil, keyEquivalent: "")
        let sub = NSMenu()
        let add = NSMenuItem(title: "Add Station…", action: #selector(addStation), keyEquivalent: ""); add.target = self
        let rm = NSMenuItem(title: "Remove “\(current.name)”", action: #selector(removeCurrentStation), keyEquivalent: ""); rm.target = self
        let reset = NSMenuItem(title: "Restore Default List", action: #selector(resetStations), keyEquivalent: ""); reset.target = self
        sub.addItem(add); sub.addItem(rm); sub.addItem(.separator()); sub.addItem(reset)
        manage.submenu = sub
        menu.addItem(manage)

        let login = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit RadioBar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    private func refreshIcon() {
        guard let button = statusItem?.button else { return }
        let symbol: String
        if player.isMuted && isPlaying { symbol = "speaker.slash.fill" }
        else if isPlaying { symbol = "dot.radiowaves.left.and.right" }
        else { symbol = "radio" }
        let img = NSImage(systemSymbolName: symbol, accessibilityDescription: "RadioBar")
        img?.isTemplate = true
        button.image = img
        button.appearsDisabled = !isPlaying
        button.toolTip = isPlaying ? "\(current.name)\(player.isMuted ? " (muted)" : "")" : "RadioBar — stopped"
        MPNowPlayingInfoCenter.default().playbackState = isPlaying ? .playing : .stopped
    }

    // MARK: media keys / Control Center
    private func setupMediaKeys() {
        let cc = MPRemoteCommandCenter.shared()
        cc.playCommand.addTarget { [weak self] _ in self?.play(); return .success }
        cc.pauseCommand.addTarget { [weak self] _ in self?.stop(); return .success }
        cc.stopCommand.addTarget { [weak self] _ in self?.stop(); return .success }
        cc.togglePlayPauseCommand.addTarget { [weak self] _ in self?.togglePlay(); return .success }
        cc.nextTrackCommand.addTarget { [weak self] _ in self?.step(1); return .success }
        cc.previousTrackCommand.addTarget { [weak self] _ in self?.step(-1); return .success }
    }

    private func step(_ d: Int) {
        let i = stations.firstIndex(of: current) ?? 0
        current = stations[(i + d + stations.count) % stations.count]
        defaults.set(current.url, forKey: "currentURL")
        play()
    }

    private func updateNowPlayingInfo() {
        guard isPlaying else { MPNowPlayingInfoCenter.default().nowPlayingInfo = nil; return }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: nowPlayingTitle ?? current.name,
            MPMediaItemPropertyArtist: nowPlayingTitle == nil ? "Live Radio" : current.name,
            MPNowPlayingInfoPropertyIsLiveStream: true,
        ]
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)   // menu bar only, no Dock icon
app.run()
