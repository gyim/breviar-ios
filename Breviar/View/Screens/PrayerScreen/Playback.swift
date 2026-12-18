//
//  Playback.swift
//  Breviar
//
//  Created by Akos Gyimesi on 2021. 03. 28..
//

import SwiftUI
import AVFoundation
import MediaPlayer
import WebKit

let playbackControlSize = CGFloat(40.0)
let minPlaybackSpeed: Float = 0.5

enum PlaybackState {
    case stopped
    case playing
    case paused
}

struct PlaybackProgress {
    let section: Int
    
    let sectionOffset: Int
    let sectionChars: Int
    
    let docOffset: Int
    let docChars: Int
    
    func percentage() -> Double {
        if docChars > 0 {
            return 100 * Double(docOffset) / Double(docChars)
        } else {
            return 0
        }
    }
}

struct PlaybackPosition {
    let section: Int
    let line: Int
    let lineOffset: Int
}

// Makes sure that only one speech synthesizer can speak in the app at a time.
//
// Since iOS 27.2 stopSpeaking is processed asynchronously, so stopping a
// synthesizer does not guarantee that it stays silent: one that is still
// starting up may begin speaking afterwards. Synthesizers that are no longer
// used are kept alive and stopped again whenever they produce speech, until
// they have been silent for a while.
final class SpeechSynthesizerGuard: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = SpeechSynthesizerGuard()

    private weak var activeSynthesizer: AVSpeechSynthesizer?
    private var lastActivity: [AVSpeechSynthesizer: Date] = [:]
    private var sweepTimer: Timer?

    func makeSynthesizer(delegate: AVSpeechSynthesizerDelegate) -> AVSpeechSynthesizer {
        if let synthesizer = activeSynthesizer {
            retire(synthesizer)
        }

        let synthesizer = AVSpeechSynthesizer()
        synthesizer.usesApplicationAudioSession = true
        synthesizer.delegate = delegate
        activeSynthesizer = synthesizer
        return synthesizer
    }

    func retire(_ synthesizer: AVSpeechSynthesizer) {
        if synthesizer === activeSynthesizer {
            activeSynthesizer = nil
        }
        synthesizer.delegate = self
        silence(synthesizer)

        if sweepTimer == nil {
            let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
                self?.sweep()
            }
            RunLoop.main.add(timer, forMode: .common)
            sweepTimer = timer
        }
    }

    private func silence(_ synthesizer: AVSpeechSynthesizer) {
        synthesizer.stopSpeaking(at: .immediate)
        lastActivity[synthesizer] = Date()
    }

    private func sweep() {
        for (synthesizer, date) in lastActivity {
            if synthesizer.isSpeaking {
                silence(synthesizer)
            } else if date.timeIntervalSinceNow < -10 {
                lastActivity[synthesizer] = nil
            }
        }

        if lastActivity.isEmpty {
            sweepTimer?.invalidate()
            sweepTimer = nil
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        silence(synthesizer)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didContinue utterance: AVSpeechUtterance) {
        silence(synthesizer)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString characterRange: NSRange, utterance: AVSpeechUtterance) {
        silence(synthesizer)
    }
}

class PlaybackController: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    var speechSynthesizer: AVSpeechSynthesizer?
    var ttsParser: TTSParser = TTSParser()

    var playCommandHandler: Any?
    var pauseCommandHandler: Any?
    var togglePlayPauseCommandHandler: Any?
    var previousTrackCommandHandler: Any?
    var nextTrackCommandHandler: Any?

    var interruptionObserver: NSObjectProtocol?
    var routeChangeObserver: NSObjectProtocol?
    
    @Published var language: String = "en-US"
    @Published var title: String = ""
    @Published var subtitle: String = ""
    @Published var htmlBody: String = ""
    
    var doc: TTSDocument = TTSDocument(sections: [])
    var progressForUtterance: [AVSpeechUtterance: PlaybackProgress] = [:]
    var positionForUtterance: [AVSpeechUtterance: PlaybackPosition] = [:]
    var lastUtterance: AVSpeechUtterance?
    var currentPosition: PlaybackPosition?
    var queuedSpeed: Float = 0
    var speedChangeWorkItem: DispatchWorkItem?
    var parseGeneration = 0
    var sectionStartDate: Date?
    
    override init() {
        let storedPlaybackSpeed = UserDefaults.standard.float(forKey: "speechRate")
        if storedPlaybackSpeed > 0 {
            playbackSpeed = max(storedPlaybackSpeed, minPlaybackSpeed)
        }
    }

    deinit {
        if let synthesizer = speechSynthesizer {
            SpeechSynthesizerGuard.shared.retire(synthesizer)
        }
    }
    
    @Published var playbackState: PlaybackState = .stopped {
        willSet {
            switch newValue {
            case .stopped:
                endSession()
            case .playing:
                if playbackState == .stopped {
                    beginSession()
                }
                if playbackState != .playing {
                    startPlayback()
                    
                    // Update now playing info for play state
                    if var nowPlayingInfo = MPNowPlayingInfoCenter.default().nowPlayingInfo {
                        nowPlayingInfo[MPNowPlayingInfoPropertyPlaybackRate] = NSNumber(value: playbackSpeed)
                        MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlayingInfo
                    }
                }
            case .paused:
                if playbackState == .stopped {
                    beginSession()
                }
                if playbackState == .playing {
                    pausePlayback()
                    
                    // Update now playing info for paused state
                    if var nowPlayingInfo = MPNowPlayingInfoCenter.default().nowPlayingInfo {
                        nowPlayingInfo[MPNowPlayingInfoPropertyPlaybackRate] = 0.0
                        MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlayingInfo
                    }
                }
            }
        }
    }

    @Published var playbackSpeed: Float = 1.0 {
        didSet {
            UserDefaults.standard.setValue(playbackSpeed, forKey: "speechRate")
            
            // Update now playing info with new playback speed
            if playbackState == .playing, var nowPlayingInfo = MPNowPlayingInfoCenter.default().nowPlayingInfo {
                nowPlayingInfo[MPNowPlayingInfoPropertyPlaybackRate] = NSNumber(value: playbackSpeed)
                MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlayingInfo
            }

            speedChangeWorkItem?.cancel()
            let workItem = DispatchWorkItem { [weak self] in
                if self?.playbackState == .playing {
                    self?.restartIfSpeedChanged()
                }
            }
            speedChangeWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: workItem)
        }
    }
    
    @Published var playbackProgress: PlaybackProgress? = nil
    
    private func beginSession() {
        if playbackState != .stopped {
            return
        }
        
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .spokenAudio, options: [.allowAirPlay, .allowBluetooth, .allowBluetoothA2DP])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            print("Cannot start audio session: \(error)")
        }
        UIApplication.shared.beginReceivingRemoteControlEvents()
        
        let commandCenter = MPRemoteCommandCenter.shared()
        
        // Enable all relevant commands for external devices
        commandCenter.playCommand.isEnabled = true
        commandCenter.pauseCommand.isEnabled = true
        commandCenter.togglePlayPauseCommand.isEnabled = true
        commandCenter.previousTrackCommand.isEnabled = true
        commandCenter.nextTrackCommand.isEnabled = true
        
        // Set up command handlers with strong reference to self to ensure handlers stay alive
        playCommandHandler = commandCenter.playCommand.addTarget() { [weak self] event in
            guard let self = self else { return .commandFailed }
            DispatchQueue.main.async {
                self.playbackState = .playing
            }
            return .success
        }
        
        pauseCommandHandler = commandCenter.pauseCommand.addTarget() { [weak self] event in
            guard let self = self else { return .commandFailed }
            DispatchQueue.main.async {
                self.playbackState = .paused
            }
            return .success
        }
        
        togglePlayPauseCommandHandler = commandCenter.togglePlayPauseCommand.addTarget() { [weak self] event in
            guard let self = self else { return .commandFailed }
            DispatchQueue.main.async {
                if self.playbackState == .playing {
                    self.playbackState = .paused
                } else {
                    self.playbackState = .playing
                }
            }
            return .success
        }
        
        previousTrackCommandHandler = commandCenter.previousTrackCommand.addTarget() { [weak self] event in
            guard let self = self else { return .commandFailed }
            DispatchQueue.main.async {
                self.prevSection()
            }
            return .success
        }
        
        nextTrackCommandHandler = commandCenter.nextTrackCommand.addTarget() { [weak self] event in
            guard let self = self else { return .commandFailed }
            DispatchQueue.main.async {
                self.nextSection()
            }
            return .success
        }

        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            self?.handleInterruption(notification)
        }

        routeChangeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            self?.handleRouteChange(notification)
        }

        progressForUtterance = [:]
    }
    
    private func endSession() {
        self.doc = TTSDocument(sections: [])
        self.playbackProgress = nil
        parseGeneration += 1
        speedChangeWorkItem?.cancel()

        // Stop playback
        if let synthesizer = speechSynthesizer {
            SpeechSynthesizerGuard.shared.retire(synthesizer)
        }
        speechSynthesizer = nil
        
        if playbackState == .stopped {
            return
        }
        
        // Clean up now playing info first
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        
        // Remove command handlers
        let commandCenter = MPRemoteCommandCenter.shared()
        if let target = playCommandHandler {
            commandCenter.playCommand.removeTarget(target)
            commandCenter.playCommand.isEnabled = false
        }
        if let target = pauseCommandHandler {
            commandCenter.pauseCommand.removeTarget(target)
            commandCenter.pauseCommand.isEnabled = false
        }
        if let target = togglePlayPauseCommandHandler {
            commandCenter.togglePlayPauseCommand.removeTarget(target)
            commandCenter.togglePlayPauseCommand.isEnabled = false
        }
        if let target = previousTrackCommandHandler {
            commandCenter.previousTrackCommand.removeTarget(target)
            commandCenter.previousTrackCommand.isEnabled = false
        }
        if let target = nextTrackCommandHandler {
            commandCenter.nextTrackCommand.removeTarget(target)
            commandCenter.nextTrackCommand.isEnabled = false
        }
        
        // Clear handler references
        playCommandHandler = nil
        pauseCommandHandler = nil
        togglePlayPauseCommandHandler = nil
        previousTrackCommandHandler = nil
        nextTrackCommandHandler = nil

        // Remove notification observers
        if let observer = interruptionObserver {
            NotificationCenter.default.removeObserver(observer)
            interruptionObserver = nil
        }
        if let observer = routeChangeObserver {
            NotificationCenter.default.removeObserver(observer)
            routeChangeObserver = nil
        }

        // Stop receiving remote control events
        UIApplication.shared.endReceivingRemoteControlEvents()
        
        // Stop audio session last
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            print("Cannot stop audio session: \(error)")
        }
    }
    
    private func startPlayback() {
        switch playbackState {
        case .stopped:
            if ScreenshotMode.isActive {
                // Show a prayer in progress without speaking
                playbackProgress = PlaybackProgress(section: 3, sectionOffset: 0, sectionChars: 0, docOffset: 35, docChars: 100)
                return
            }
            if self.doc.sections.count > 0 {
                startSpeech()
            } else {
                parseGeneration += 1
                let generation = parseGeneration
                self.ttsParser.parseHTML(self.htmlBody) { [weak self] doc, error in
                    guard let self = self, generation == self.parseGeneration else {
                        return
                    }
                    if let doc = doc {
                        self.doc = doc
                        // Paused playback starts speaking when it is resumed
                        if self.doc.sections.count > 0 && self.playbackState == .playing && self.speechSynthesizer == nil {
                            self.startSpeech()
                        }
                    } else {
                        print(error!)
                    }
                }
            }
        case .playing:
            break
        case .paused:
            if speechSynthesizer == nil {
                if self.doc.sections.count > 0 {
                    startSpeech()
                }
            } else if !restartIfSpeedChanged() {
                speechSynthesizer?.continueSpeaking()
            }
        }
    }
    
    private func startSpeech() {
        // Set up now playing info with more details for CarPlay/AirPlay
        var nowPlayingInfo: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyArtist: subtitle,
            MPNowPlayingInfoPropertyPlaybackRate: 1.0,
            MPNowPlayingInfoPropertyIsLiveStream: false,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
            MPNowPlayingInfoPropertyPlaybackQueueCount: self.doc.sections.count,
            MPNowPlayingInfoPropertyPlaybackQueueIndex: 0
        ]
        
        // Try to add album artwork if available
        if let image = UIImage(named: "PlaybackIcon") {
            let artwork = MPMediaItemArtwork(boundsSize: image.size) { size in
                return image
            }
            nowPlayingInfo[MPMediaItemPropertyArtwork] = artwork
        }
        
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlayingInfo
        
        if self.doc.sections.count > 0 {
            self.startSection(0)
        }
    }
    
    private func pausePlayback() {
        switch playbackState {
        case .stopped, .paused:
            break
        case .playing:
            speechSynthesizer?.pauseSpeaking(at: .immediate)
            
            // Update now playing info to reflect paused state
            if var nowPlayingInfo = MPNowPlayingInfoCenter.default().nowPlayingInfo {
                nowPlayingInfo[MPNowPlayingInfoPropertyPlaybackRate] = 0.0
                MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlayingInfo
            }
        }
    }
    
    // Since iOS 27.2, stopSpeaking reports every flushed utterance through
    // didFinish as well as didCancel, so a synthesizer that has been stopped
    // is discarded and its late callbacks are ignored.
    private func replaceSynthesizer() {
        if let oldSynthesizer = speechSynthesizer {
            SpeechSynthesizerGuard.shared.retire(oldSynthesizer)
        }

        speechSynthesizer = SpeechSynthesizerGuard.shared.makeSynthesizer(delegate: self)
        progressForUtterance = [:]
        positionForUtterance = [:]
    }

    // The rate of an utterance cannot be changed once it is queued, so a speed
    // change restarts speech from the current word.
    @discardableResult
    private func restartIfSpeedChanged() -> Bool {
        guard speechSynthesizer != nil, queuedSpeed != playbackSpeed, let position = currentPosition else {
            return false
        }
        speak(from: position)
        return true
    }

    private func startSection(_ sectionIndex: Int) {
        // Update now playing info to show current section
        if var nowPlayingInfo = MPNowPlayingInfoCenter.default().nowPlayingInfo {
            nowPlayingInfo[MPNowPlayingInfoPropertyPlaybackRate] = NSNumber(value: playbackSpeed)
            nowPlayingInfo[MPNowPlayingInfoPropertyPlaybackQueueIndex] = sectionIndex
            
            if sectionIndex < self.doc.sections.count {
                // If we have section content, display it in the now playing info
                let sectionTitle = self.doc.sections[sectionIndex].lines.first?.text ?? "Section \(sectionIndex + 1)"
                nowPlayingInfo[MPMediaItemPropertyTitle] = "\(self.title) - \(sectionTitle)"
            }
            
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlayingInfo
        }
        
        speak(from: PlaybackPosition(section: sectionIndex, line: 0, lineOffset: 0))
        self.sectionStartDate = Date()
    }

    private func speak(from start: PlaybackPosition) {
        let voice = AVSpeechSynthesisVoice(language: self.language)
        replaceSynthesizer()
        queuedSpeed = playbackSpeed
        currentPosition = start
        lastUtterance = nil

        var sectionOffset = 0
        let totalChars = self.doc.numChars()
        for i in 0..<self.doc.sections.count {
            let section = self.doc.sections[i]
            
            if i >= start.section {
                var sectionChars = 0
                
                for (j, line) in section.lines.enumerated() {
                    if i > start.section || j >= start.line {
                        let lineText = line.text as NSString
                        var lineOffset = 0
                        if i == start.section && j == start.line && start.lineOffset < lineText.length {
                            lineOffset = start.lineOffset
                        }

                        let utterance = AVSpeechUtterance(string: lineText.substring(from: lineOffset))
                        utterance.voice = voice
                        utterance.rate = playbackSpeed * AVSpeechUtteranceDefaultSpeechRate
                        let progress = PlaybackProgress(section: i, sectionOffset: sectionOffset, sectionChars: sectionChars + lineOffset, docOffset: sectionOffset + sectionChars + lineOffset, docChars: totalChars)
                        if lastUtterance == nil {
                            self.playbackProgress = progress
                        }

                        self.progressForUtterance[utterance] = progress
                        self.positionForUtterance[utterance] = PlaybackPosition(section: i, line: j, lineOffset: lineOffset)
                        self.speechSynthesizer?.speak(utterance)
                        lastUtterance = utterance
                    }
                    sectionChars += line.text.count
                }
            }
            
            sectionOffset += section.numChars()
        }
    }
    
    func prevSection() {
        if let playbackProgress = self.playbackProgress, let sectionStartDate = self.sectionStartDate {
            let sectionElapsed = sectionStartDate.timeIntervalSinceNow
            if playbackProgress.section > 0 && sectionElapsed > -2 {
                self.startSection(playbackProgress.section - 1)
            } else {
                self.startSection(playbackProgress.section)
            }
            resumeIfPaused()
        }
    }
    
    func nextSection() {
        if let playbackProgress = self.playbackProgress {
            if playbackProgress.section < self.doc.sections.count - 1 {
                self.startSection(playbackProgress.section + 1)
                resumeIfPaused()
            } else {
                self.playbackState = .stopped
            }
        }
    }

    // The new synthesizer starts speaking right away, so the state has to follow it
    private func resumeIfPaused() {
        if playbackState == .paused {
            playbackState = .playing
        }
    }

    private func handleInterruption(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
            return
        }

        switch type {
        case .began:
            if playbackState == .playing {
                playbackState = .paused
            }
        case .ended:
            guard let optionsValue = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt else {
                return
            }
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
            if options.contains(.shouldResume) && playbackState == .paused {
                playbackState = .playing
            }
        @unknown default:
            break
        }
    }

    private func handleRouteChange(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let reasonValue = userInfo[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: reasonValue) else {
            return
        }

        switch reason {
        case .oldDeviceUnavailable:
            if playbackState == .playing {
                playbackState = .paused
            }
        default:
            break
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString characterRange: NSRange, utterance: AVSpeechUtterance) {
        guard synthesizer === speechSynthesizer else { return }
        // Pausing a synthesizer that is still starting up has no effect
        if playbackState == .paused {
            synthesizer.pauseSpeaking(at: .immediate)
        }
        if let position = self.positionForUtterance[utterance] {
            self.currentPosition = PlaybackPosition(section: position.section, line: position.line, lineOffset: position.lineOffset + characterRange.lowerBound)
        }
        if let playbackProgress = self.playbackProgress, let newProgress = self.progressForUtterance[utterance] {
            self.playbackProgress = PlaybackProgress(
                section: newProgress.section,
                sectionOffset: newProgress.sectionOffset,
                sectionChars: newProgress.sectionChars + characterRange.lowerBound,
                docOffset: newProgress.docOffset + characterRange.lowerBound,
                docChars: newProgress.docChars
            )
            if playbackProgress.section != newProgress.section {
                self.sectionStartDate = Date()
            }
            //print("Playback progress: \(self.playbackProgress!)")
        }
    }
    
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        guard synthesizer === speechSynthesizer else { return }
        if utterance === lastUtterance {
            self.playbackState = .stopped
        }
    }
}

struct PlaybackScreen: View {
    @Binding var playbackSheetShown: Bool
    @EnvironmentObject var model: BreviarModel
    var prayer: Prayer?
    var shared = false
    
    @StateObject var playbackController: PlaybackController = PlaybackController()

    var body: some View {
        NavigationView {
            LoadingView(value: shared ? model.sharedTTSPrayerText : model.ttsPrayerText) { htmlBody in
                PlaybackView(playbackController: playbackController, prayer: prayer)
                    .navigationBarItems(
                        leading: Button(
                            action: { playbackSheetShown = false },
                            label: { Text(S.back.S) }
                        )
                    )
                    .onAppear() {
                        playbackController.language = shared ? (model.sharedLanguage?.locale.identifier ?? model.sharedPrayerLink?.parameters["j"] ?? "en-US") : (model.dataSourceOptions?.language.locale.identifier ?? "en-US")
                        playbackController.title = prayer?.name ?? "Prayer Name"
                        playbackController.subtitle = prayer?.celebration.title ?? "Celebration Title"
                        playbackController.htmlBody = htmlBody
                        playbackController.playbackState = .playing
                    }
            }
        }
        .onAppear() {
            model.loadTTSPrayer(prayer!, shared: shared)
        }
        .onDisappear() {
            playbackController.playbackState = .stopped
            model.unloadTTSPrayer(shared: shared)
        }
    }
}

struct PlaybackView: View {
    @ObservedObject var playbackController: PlaybackController
    var prayer: Prayer?
    
    var body: some View {
        VStack {
            PlaybackTitleView(prayer: prayer)
            PlaybackProgressView(playbackProgress: playbackController.playbackProgress)
            PlaybackControlsView(
                playbackState: $playbackController.playbackState,
                playbackProgress: $playbackController.playbackProgress,
                onPrevSection: playbackController.prevSection,
                onNextSection: playbackController.nextSection
            )
            PlaybackSpeedView(playbackSpeed: $playbackController.playbackSpeed)
        }
    }
}

struct PlaybackTitleView: View {
    @EnvironmentObject var model: BreviarModel
    var prayer: Prayer?
    
    var body: some View {
        VStack {
            Image("PlaybackIcon")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .padding(.vertical)
            Text(prayer?.name ?? "Prayer Name")
                .font(.largeTitle)
                .multilineTextAlignment(.center)
            Text(prayer?.celebration.title ?? "Celebration Title")
                .font(.title2)
                .multilineTextAlignment(.center)
                .padding(.vertical)
        }.padding()
    }
}

struct PlaybackProgressView: View {
    var playbackProgress: PlaybackProgress?

    var body: some View {
        if let progress = playbackProgress {
            ProgressView(value: progress.percentage(), total: 100.0)
        } else {
            ProgressView(value: 0, total: 100.0)
        }
    }
}

struct PlaybackControlsView: View {
    @Binding var playbackState: PlaybackState
    @Binding var playbackProgress: PlaybackProgress?
    var onPrevSection: () -> Void
    var onNextSection: () -> Void

    var body: some View {
        HStack {
            Button(
                action: onPrevSection,
                label: {
                    Image(systemName: "backward.fill")
                        .resizable()
                        .frame(width: playbackControlSize, height: playbackControlSize, alignment: .center)
                })
                .disabled(playbackProgress == nil)
                .frame(maxWidth:.infinity).padding()
            
            Button(
                action: {
                    if playbackState == .playing {
                        playbackState = .paused
                    } else {
                        playbackState = .playing
                    }
                },
                label: {
                    Image(systemName: playbackState == .playing ? "pause.fill" : "play.fill")
                        .resizable()
                        .frame(width: playbackControlSize, height: playbackControlSize, alignment: .center)
                })
                .frame(maxWidth:.infinity).padding()

            Button(
                action: onNextSection,
                label: {
                    Image(systemName: "forward.fill")
                        .resizable()
                        .frame(width: playbackControlSize, height: playbackControlSize, alignment: .center)
                })
                .disabled(playbackProgress == nil)
                .frame(maxWidth:.infinity).padding()
        }.padding()
    }
}

struct PlaybackSpeedView : View {
    @Binding var playbackSpeed: Float

    var body: some View {
        let minValue = minPlaybackSpeed
        let maxValue = AVSpeechUtteranceMaximumSpeechRate / AVSpeechUtteranceDefaultSpeechRate
        
        HStack {
            Text("0.5×").frame(minWidth: 50).padding()
            Slider(value: $playbackSpeed, in: minValue...maxValue) { changed in }
            Text("2×").frame(minWidth: 50).padding()
        }
        
    }
}

struct Playback_Previews: PreviewProvider {
    struct TextOptionsViewContainer: View {
        @StateObject var textOptions = TextOptions()
        
        var body: some View {
            TextOptionsView(textOptions: textOptions)
        }
    }
    
    static var previews: some View {
        let playbackController = PlaybackController()
        
        Group {
            PlaybackView(playbackController: playbackController, prayer: nil)
                .preferredColorScheme(.light)
                .previewLayout(.sizeThatFits)
            
            PlaybackView(playbackController: playbackController, prayer: nil)
                .preferredColorScheme(.dark)
                .previewLayout(.sizeThatFits)
        }
    }
}
