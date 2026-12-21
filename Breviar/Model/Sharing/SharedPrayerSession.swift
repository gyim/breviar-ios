import Foundation

/// Where the content settings of a shared prayer (language, calendar and its options) apply.
enum SharedContentScope: String {
    case shared, all
}

/// Where the appearance of a shared prayer (colors, font) applies.
enum SharedAppearanceScope: String {
    case none, shared, all
}

/// The most recently received shared prayer, its adoption choices and the backups needed to revert them.
final class SharedPrayerSession {
    static let willOpen = Notification.Name("SharedPrayerWillOpen")
    static let appearancePreference = "sharedPrayer.acceptAppearance"
    /// The shared prayer stays reachable from the main screen this long after leaving it.
    static let lifetimeAfterReturn: TimeInterval = 30 * 60
    /// Personal settings changed when the shared content is applied to all prayers.
    static let contentPreferenceKeys = ["j", "k", "ui_lang", "o0", "o1", "o2", "o3", "o4", "o5", "o6", "bibleLinkMode"]
    private static let key = "sharedPrayer.session"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private var state: [String: Any] { defaults.dictionary(forKey: Self.key) ?? [:] }

    private func change(_ update: (inout [String: Any]) -> Void) {
        var saved = state
        guard !saved.isEmpty else { return }
        update(&saved)
        defaults.set(saved, forKey: Self.key)
    }

    /// The link as it was received, including the sender's appearance.
    var received: SharedPrayerLink? {
        (state["received"] as? String).flatMap { SharedPrayerLink(query: $0, appearance: true) }
    }

    /// Shared again as it was received, so the same text and appearance spread from device to device.
    var receivedURL: URL? { received?.sharingURL }

    /// The current request: the received selection after inline navigation, never merged with local settings.
    var link: SharedPrayerLink? {
        (state["query"] as? String).flatMap { SharedPrayerLink(query: $0, appearance: true) }
    }

    var contentScope: SharedContentScope {
        get { (state["contentScope"] as? String).flatMap(SharedContentScope.init) ?? .shared }
        set { change { $0["contentScope"] = newValue.rawValue } }
    }

    var appearanceScope: SharedAppearanceScope {
        get { (state["appearanceScope"] as? String).flatMap(SharedAppearanceScope.init) ?? .none }
        set { change { $0["appearanceScope"] = newValue.rawValue } }
    }

    /// Text options of the shared reader while its appearance applies only to the shared prayer.
    var sharedAppearance: [String: Any]? {
        get { state["sharedAppearance"] as? [String: Any] }
        set { change { $0["sharedAppearance"] = newValue } }
    }

    var returnedAt: Date? { state["returnedAt"] as? Date }

    /// Opens a different link with default choices. Opening the same link again keeps its choices and
    /// backups, but returns from inline navigation to the received prayer.
    func open(_ link: SharedPrayerLink, appearanceScope: SharedAppearanceScope) {
        let query = link.url.query ?? ""
        if received == link {
            change { $0["query"] = query }
            return
        }
        defaults.set([
            "received": query, "query": query,
            "contentScope": SharedContentScope.shared.rawValue, "appearanceScope": appearanceScope.rawValue
        ], forKey: Self.key)
    }

    /// Takes the selection and content of a followed or rendered link. Appearance always stays the sender's.
    func update(_ link: SharedPrayerLink) {
        guard let received = received else { return }
        var values = link.parameters.filter { key, _ in
            SharedPrayerLink.selection.contains(key) || SharedPrayerLink.isContentSetting(key)
        }
        for (key, mask) in [("o0", SharedPrayerLink.content0), ("o2", SharedPrayerLink.content2)] {
            guard let value = values[key], let sender = received.parameters[key] else { continue }
            values[key] = String(((UInt64(value) ?? 0) & mask) | ((UInt64(sender) ?? 0) & ~mask))
        }
        for (key, value) in received.parameters where SharedPrayerLink.isSetting(key) && !SharedPrayerLink.isContentSetting(key) {
            values[key] = value
        }
        change { $0["query"] = SharedPrayerLink(validated: values).url.query }
    }

    func markShown() { change { $0["returnedAt"] = nil } }

    func markReturned(at date: Date) { change { $0["returnedAt"] = date } }

    func isExpired(now: Date) -> Bool {
        guard let returnedAt = returnedAt else { return false }
        return now.timeIntervalSince(returnedAt) >= Self.lifetimeAfterReturn
    }

    /// Keeps the first snapshot, so switching back and forth always returns to the original settings.
    func backupContent() { backup(Self.contentPreferenceKeys, as: "contentBackup") }

    /// Returns false if there was nothing to restore.
    @discardableResult
    func restoreContent() -> Bool { restore(Self.contentPreferenceKeys, from: "contentBackup") }

    func backupAppearance() { backup(ReaderAppearance.preferenceKeys, as: "appearanceBackup") }

    @discardableResult
    func restoreAppearance() -> Bool { restore(ReaderAppearance.preferenceKeys, from: "appearanceBackup") }

    func finish() { defaults.removeObject(forKey: Self.key) }

    private func snapshot(_ keys: [String]) -> [String: Any] {
        keys.reduce(into: [String: Any]()) { result, key in result[key] = defaults.object(forKey: key) }
    }

    private func write(_ values: [String: Any], _ keys: [String]) {
        for key in keys {
            if let value = values[key] { defaults.set(value, forKey: key) }
            else { defaults.removeObject(forKey: key) }
        }
    }

    private func backup(_ keys: [String], as name: String) {
        let values = snapshot(keys)
        change { if $0[name] == nil { $0[name] = values } }
    }

    private func restore(_ keys: [String], from name: String) -> Bool {
        guard let values = state[name] as? [String: Any] else { return false }
        write(values, keys)
        change { $0[name] = nil }
        return true
    }
}
