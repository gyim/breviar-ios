import SwiftUI

/// What the shared prayer needs from the app model, which stays in charge of its own state.
protocol SharedPrayerHost: AnyObject {
    var textOptions: TextOptions { get set }
    var day: Day { get }
    /// Saves the content settings of a shared prayer as the personal settings.
    func applyContentSettings(language: Language, calendar: String, words: [String: String])
    /// Restores the personal content settings with `restore`, then reloads what depends on them.
    func restoreContentSettings(_ restore: () -> Bool)
    func sharedPrayerWillShow()
    func sharedPrayerDidClose()
}

/// The most recently received shared prayer: its reader, the adoption choices and its lifetime.
final class SharedPrayerModel: NSObject, ObservableObject {
    /// A shared prayer was received recently: the main screen offers it until it expires.
    @Published private(set) var isAvailable = false
    /// The shared prayer is pushed on the main navigation stack.
    @Published var isActive = false {
        didSet { if oldValue != isActive { activeChanged() } }
    }
    @Published private(set) var link: SharedPrayerLink? = nil
    @Published private(set) var receivedURL: URL? = nil
    @Published private(set) var text: LoadingState<String> = .idle
    @Published private(set) var ttsText: LoadingState<String> = .idle
    @Published private(set) var resolvedLink: SharedPrayerLink? = nil
    @Published private(set) var contentScope: SharedContentScope = .shared
    @Published private(set) var appearanceScope: SharedAppearanceScope = .none
    /// The reader's own text options while the shared appearance applies only to the shared prayer.
    @Published private(set) var transientTextOptions: TextOptions? = nil
    @Published private(set) var textIsLocal = false
    @Published var offlineNoticeDismissed = false
    @Published var externalLink: IdentifiableURL? = nil
    @Published var error: String? = nil
    /// Website pages that are not prayers open in the in-app browser instead of an error.
    @Published var incomingWebLink: IdentifiableURL? = nil

    private let dataSource: BreviarDataSource
    private weak var host: SharedPrayerHost?
    private let session = SharedPrayerSession()
    private var loadID = 0
    private var ttsLoadID = 0
    private var pushPending = false
    private var textPolicy: DataSourcePolicy = .automatic
    private var expiryTimer: Timer?

    init(dataSource: BreviarDataSource) {
        self.dataSource = dataSource
        super.init()
    }

    /// After a restart the main screen offers the shared prayer, as if the user had just left it.
    func start(host: SharedPrayerHost) {
        self.host = host
        NotificationCenter.default.addObserver(self, selector: #selector(checkExpiry), name: UIApplication.didBecomeActiveNotification, object: nil)
        guard session.received != nil else { return }
        if session.returnedAt == nil { session.markReturned(at: Date()) }
        if session.isExpired(now: Date()) {
            session.finish()
            return
        }
        loadState()
        isAvailable = true
        scheduleExpiry()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    /// The reader is shown or about to be pushed.
    var isShown: Bool { isActive || pushPending }

    var prayer: Prayer {
        let type = PrayerType(rawValue: link?.parameters["p"] ?? "") ?? .morningPrayer
        let celebration = Celebration(id: "", title: S.sharedPrayer.S, subtitle: "", liturgicalColor: .green)
        return Prayer(day: host?.day ?? Day(fromDate: Date()), celebration: celebration, type: type, customName: S.sharedPrayer.S)
    }

    /// The locale that reads the text aloud, also for languages the app does not support otherwise.
    var ttsLanguage: String {
        link?.language?.locale.identifier ?? link?.parameters["j"] ?? "en-US"
    }

    /// The text options used by the shared reader.
    var readerTextOptions: TextOptions {
        let personal = host?.textOptions ?? .personal()
        return appearanceScope == .shared ? (transientTextOptions ?? personal) : personal
    }

    // MARK: - Receiving links

    func receive(_ url: URL) {
        // Invalid appearance values must not prevent reading the prayer itself.
        guard let link = SharedPrayerLink(url: url, appearance: true) ?? SharedPrayerLink(url: url) else {
            if url.host?.lowercased() == SharedPrayerLink.host {
                NotificationCenter.default.post(name: SharedPrayerSession.willOpen, object: nil)
                incomingWebLink = IdentifiableURL(url: url)
            } else {
                error = S.sharedLinkInvalid.S
            }
            return
        }
        open(link)
    }

    /// The last received link wins. Receiving the same link again keeps its choices, but shows the
    /// received prayer even if the reader has followed other links since.
    func open(_ link: SharedPrayerLink) {
        error = nil
        NotificationCenter.default.post(name: SharedPrayerSession.willOpen, object: nil)
        let appearance = UserDefaults.standard.bool(forKey: SharedPrayerSession.appearancePreference)
        session.open(link, appearanceScope: appearance ? .shared : .none)
        resetReader()
        loadState()
        isAvailable = true
        host?.sharedPrayerWillShow()
        if !isActive {
            // Other screens are popped on willOpen; push once their animation has started.
            pushPending = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                self.pushPending = false
                self.isActive = true
            }
        }
        load()
    }

    /// Drops the loaded texts and cancels the pending loads.
    private func resetReader() {
        loadID += 1
        ttsLoadID += 1
        text = .idle
        ttsText = .idle
        resolvedLink = nil
        textIsLocal = false
        textPolicy = .automatic
        offlineNoticeDismissed = false
        externalLink = nil
    }

    private func loadState() {
        link = session.link
        receivedURL = session.receivedURL
        contentScope = session.contentScope
        appearanceScope = session.appearanceScope
        if appearanceScope == .shared, let received = session.received {
            if let values = session.sharedAppearance {
                transientTextOptions = sharedTextOptions(values)
            } else {
                transientTextOptions = makeTransientTextOptions(received)
            }
        } else {
            transientTextOptions = nil
        }
    }

    // MARK: - Appearance

    /// Text options that are saved with the shared prayer instead of the personal settings.
    private func sharedTextOptions(_ values: [String: Any]) -> TextOptions {
        TextOptions(values: values) { [weak self] in self?.session.sharedAppearance = $0 }
    }

    private func makeTransientTextOptions(_ received: SharedPrayerLink) -> TextOptions {
        let options = sharedTextOptions((host?.textOptions ?? .personal()).snapshot)
        options.adopt(received, settings: dataSource.readerSettings())
        return options
    }

    // MARK: - Lifetime

    private func activeChanged() {
        if isActive {
            expiryTimer?.invalidate()
            session.markShown()
        } else {
            if isAvailable {
                session.markReturned(at: Date())
                scheduleExpiry()
            }
            if !pushPending { host?.sharedPrayerDidClose() }
        }
    }

    private func scheduleExpiry() {
        expiryTimer?.invalidate()
        expiryTimer = nil
        guard isAvailable, !isActive, let returnedAt = session.returnedAt else { return }
        let remaining = returnedAt.addingTimeInterval(SharedPrayerSession.lifetimeAfterReturn).timeIntervalSinceNow
        expiryTimer = Timer.scheduledTimer(withTimeInterval: max(remaining, 0), repeats: false) { [weak self] _ in
            self?.checkExpiry()
        }
    }

    /// Timers do not run while the app is suspended, so the time is also checked when it becomes active.
    @objc func checkExpiry() {
        guard isAvailable, !isShown else { return }
        if session.isExpired(now: Date()) {
            remove()
        } else {
            scheduleExpiry()
        }
    }

    /// Removes the shared prayer from the main screen before it expires.
    func delete() {
        guard isAvailable, !isShown else { return }
        remove()
    }

    /// Choices that apply to all prayers stay; nothing else was written to the personal settings.
    private func remove() {
        expiryTimer?.invalidate()
        expiryTimer = nil
        session.finish()
        resetReader()
        withAnimation {
            isAvailable = false
        }
        link = nil
        receivedURL = nil
        transientTextOptions = nil
        contentScope = .shared
        appearanceScope = .none
    }

    // MARK: - Loading

    /// The request for the shared prayer with the current choices, without touching the session.
    private func request() -> SharedPrayerLink? {
        guard let current = link else { return nil }
        let appearance = appearanceScope != .none
        // Parsing without appearance drops the sender's appearance and its bits of o0/o2.
        let base = appearance ? current : (current.url.query.flatMap { SharedPrayerLink(query: $0) } ?? current)
        let request = base.request(local: dataSource.readerSettings(), appearance: appearance)
        return SharedPrayerLink(validated: readerTextOptions.rendererOptions(request))
    }

    /// Once the text came from the server, reloads and navigation keep using the server.
    private var followUpPolicy: DataSourcePolicy {
        textIsLocal ? .automatic : textPolicy
    }

    /// The text is preferably downloaded, so that every device shows the same text.
    func load(policy: DataSourcePolicy? = nil) {
        guard let link = request() else { return }
        let policy = policy ?? followUpPolicy
        loadID += 1
        let loadID = self.loadID
        text = .loading
        resolvedLink = nil
        dataSource.getSharedPrayerText(link, tts: false, policy: policy) { [weak self] text, error, local in
            guard let self = self, loadID == self.loadID else { return }
            if let text = text, error == nil {
                self.textIsLocal = local
                self.textPolicy = policy
                self.text = .loaded(text)
                self.resolvedLink = SharedPrayerLink.rendered(in: text)
                if let resolved = self.resolvedLink { self.updateLink(resolved) }
            } else {
                self.text = .failed(error ?? DataSourceError.emptyResponse, { [weak self] policy in self?.load(policy: policy) })
            }
        }
    }

    /// Reads the same text that is shown.
    func loadTTS(policy: DataSourcePolicy = .automatic) {
        guard let link = request() else { return }
        ttsText = .loading
        ttsLoadID += 1
        let loadID = ttsLoadID
        let source = textIsLocal ? DataSourcePolicy.forceLocal : textPolicy
        dataSource.getSharedPrayerText(link, tts: true, policy: policy == .automatic ? source : policy) { [weak self] text, error, _ in
            guard let self = self, loadID == self.ttsLoadID else { return }
            if let text = text, error == nil { self.ttsText = .loaded(text) }
            else { self.ttsText = .failed(error ?? DataSourceError.emptyResponse, { [weak self] policy in self?.loadTTS(policy: policy) }) }
        }
    }

    func unloadTTS() {
        ttsLoadID += 1
        ttsText = .idle
    }

    private func updateLink(_ link: SharedPrayerLink) {
        session.update(link)
        self.link = session.link
    }

    func handleLink(_ url: URL) {
        if let link = SharedPrayerLink.following(url, relativeTo: link, rendererHost: NetworkConstants.serverHost) {
            updateLink(link)
            resolvedLink = nil
            load()
        } else if ["https", "http"].contains(url.scheme?.lowercased() ?? "") {
            if url.host == "bible.com" || url.host?.hasSuffix(".bible.com") == true { UIApplication.shared.open(url) }
            else { externalLink = IdentifiableURL(url: url) }
        }
    }

    // MARK: - Adopting settings

    /// Applies the choices of the settings dialog. Choices that applied to all prayers are reverted
    /// from the backup taken when they were first applied.
    func applyChoices(content: SharedContentScope, appearance: SharedAppearanceScope) {
        guard let received = session.received, let host = host else { return }
        var changed = false
        if content != contentScope {
            switch content {
            case .all:
                if let resolved = resolvedLink, applyContentToAllPrayers(resolved) {
                    contentScope = .all
                    changed = true
                } else {
                    error = S.sharedSettingsUnsupported.S
                }
            case .shared:
                host.restoreContentSettings { session.restoreContent() }
                contentScope = .shared
                changed = true
            }
            session.contentScope = contentScope
        }
        if appearance != appearanceScope {
            let previous = appearanceScope
            let shown = transientTextOptions
            if previous == .all && session.restoreAppearance() { host.textOptions = .personal() }
            switch appearance {
            case .none:
                transientTextOptions = nil
            case .shared:
                transientTextOptions = makeTransientTextOptions(received)
            case .all:
                session.backupAppearance()
                if previous == .shared, let shown = shown {
                    // Adopt what the reader shows, including edits made on the shared screen.
                    TextOptions.savePersonal(shown.snapshot)
                    host.textOptions = .personal()
                } else {
                    host.textOptions.adopt(received, settings: dataSource.readerSettings())
                }
                transientTextOptions = nil
            }
            appearanceScope = appearance
            session.appearanceScope = appearance
            changed = true
        }
        if changed { load() }
    }

    /// A resolved backend response supplies effective words, not guesses about force flags/defaults.
    private func applyContentToAllPrayers(_ link: SharedPrayerLink) -> Bool {
        guard let host = host, let language = link.language else { return false }
        let calendar = link.parameters["k"].flatMap { $0.isEmpty ? nil : $0 }
            ?? (link.isCzechDominican ? "czop" : language.defaultCalendar)
        var personal: [String: String] = [:]
        for index in 0...6 {
            let key = "o\(index)"
            personal[key] = String((UserDefaults.standard.object(forKey: key) as? NSNumber)?.uint64Value ?? (key == "o2" ? CGIDataSource.defaultDisplayOptions : 0))
        }
        // Visual bits of o0/o2 stay personal: appearance has its own choice.
        guard language.availableCalendars.contains(calendar), let settings = link.settingsToKeep(local: personal) else { return false }
        session.backupContent()
        host.applyContentSettings(language: language, calendar: calendar, words: settings.filter { SharedPrayerLink.isWord($0.key) })
        return true
    }
}

private extension SharedPrayerLink {
    /// The CGI has a language code of its own for the Czech Dominican texts.
    var isCzechDominican: Bool { parameters["j"] == "c2" }

    var language: Language? {
        isCzechDominican ? .czech : Language(rawValue: parameters["j"] ?? "")
    }
}
