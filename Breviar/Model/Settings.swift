//
//  Settings.swift
//  Breviar
//
//  Created by Akos Gyimesi on 2021. 04. 16..
//

import SwiftUI
import UIKit
import WidgetKit

// MARK: - Data source options

enum DataSourceWizardContext {
    case initialSetup
    case settingsModification
}

enum DataSourceWizardState {
    case chooseLanguage
    case chooseCalendar
    case chooseDataSourceType
}

enum DataSourceType: String {
    case alwaysCGI = "alwaysCGI"
    case alwaysNetwork = "alwaysNetwork"
    case networkOnWifi = "networkOnWifi"
    
    var localizedDescription: String {
        switch self {
        case .alwaysCGI:
            return S.never.S
        case .alwaysNetwork:
            return S.always.S
        case .networkOnWifi:
            return S.onlyOnWifi.S
        }
    }
}

struct DataSourceOptions {
    var dataSourceType: DataSourceType
    var language: Language
    var uiLanguage: Language
    var calendar: String
    
    static var savedOptions: DataSourceOptions? {
        let userDefaults = UserDefaults.standard
        
        if let languageS = userDefaults.string(forKey: "j"),
           let language = Language(rawValue: languageS),
           let uiLanguageS = userDefaults.string(forKey: "ui_lang"),
           let uiLanguage = Language(rawValue: uiLanguageS),
           let calendar = userDefaults.string(forKey: "k"),
           let dataSourceTypeS = userDefaults.string(forKey: "ds"),
           let dataSourceType = DataSourceType(rawValue: dataSourceTypeS) {
            
            var validatedCalendar = calendar
            
            // Verify the saved calendar is valid for the current language
            if !language.availableCalendars.contains(calendar) {
                // Invalid calendar for this language, use default
                validatedCalendar = language.defaultCalendar
                
                // Save the corrected settings
                var correctedOptions = DataSourceOptions(dataSourceType: dataSourceType, language: language, uiLanguage: uiLanguage, calendar: validatedCalendar)
                correctedOptions.save()
            }
            
            return DataSourceOptions(dataSourceType: dataSourceType, language: language, uiLanguage: uiLanguage, calendar: validatedCalendar)
        } else {
            return nil
        }
    }
    
    func save() {
        let userDefaults = UserDefaults.standard

        userDefaults.setValue(language.rawValue, forKey: "j")
        userDefaults.setValue(calendar, forKey: "k")
        userDefaults.setValue(dataSourceType.rawValue, forKey: "ds")
        userDefaults.setValue(uiLanguage.rawValue, forKey: "ui_lang")

        WidgetDataWriter.shared.writeLanguageSettings(
            language: language,
            uiLanguage: uiLanguage,
            calendar: calendar
        )
        WidgetCenter.shared.reloadAllTimelines()
    }
}

// MARK: - Bible reference links

enum BibleLinkMode: String, CaseIterable {
    case off = "off"
    case website = "website"
    case bibleCom = "bibleCom"

    static let userDefaultsKey = "bibleLinkMode"

    // Bits of the CGI option "o0" that control Bible references
    static let referencesFlag = 2
    static let bibleComFlag = 4096

    var localizedDescription: String {
        switch self {
        case .off:
            return S.disabled.S
        case .website:
            return currentLiturgicalLanguage.bibleWebsiteHost ?? S.disabled.S
        case .bibleCom:
            return "bible.com"
        }
    }

    // Force parameters that make the CGI generate the matching links
    var cgiOptions: [String: String] {
        switch self {
        case .off:
            return ["of0r": "0"]
        case .website:
            return ["of0r": "1", "of0bc": "0"]
        case .bibleCom:
            return ["of0r": "1", "of0bc": "1"]
        }
    }

    // What the user chose, regardless of whether the current language supports it. Installations
    // that predate this setting are migrated from the CGI option bits they used before.
    static var preference: BibleLinkMode {
        return storedMode() ?? migratedMode(for: currentLanguage())
    }

    // The mode in effect for the selected breviary language
    static var current: BibleLinkMode {
        let language = currentLanguage()
        let mode = preference
        return language.availableBibleLinkModes.contains(mode) ? mode : language.defaultBibleLinkMode
    }

    static func save(_ mode: BibleLinkMode) {
        UserDefaults.standard.setValue(mode.rawValue, forKey: userDefaultsKey)
    }

    // Freezes the migrated value, so that it cannot drift once "o0" is rewritten
    static func savePreferenceIfMissing() {
        if storedMode() == nil {
            save(preference)
        }
    }

    private static func currentLanguage() -> Language {
        return DataSourceOptions.savedOptions?.language ?? currentLiturgicalLanguage
    }

    private static func storedMode() -> BibleLinkMode? {
        guard let s = UserDefaults.standard.string(forKey: userDefaultsKey) else { return nil }
        return BibleLinkMode(rawValue: s)
    }

    private static func migratedMode(for language: Language) -> BibleLinkMode {
        guard let o0 = UserDefaults.standard.object(forKey: "o0") as? Int else {
            return language.defaultBibleLinkMode
        }
        if o0 & referencesFlag == 0 {
            return .off
        }
        return o0 & bibleComFlag != 0 ? .bibleCom : .website
    }
}

extension Language {
    // Host of the national Bible website the CGI links to, or nil if it has none for this
    // language. Mirrors bible_references_default[] in breviar-cgi/source/bible.h: Czech has no
    // URL configured there, and the Latin one (vatican.va) no longer resolves.
    var bibleWebsiteHost: String? {
        switch self {
        case .slovak:
            return "dkc.kbs.sk"
        case .hungarian:
            return "szentiras.eu"
        default:
            return nil
        }
    }

    // Icelandic has no book abbreviations in the CGI, so bible.com references cannot be built
    var supportsBibleCom: Bool {
        return self != .icelandic
    }

    var availableBibleLinkModes: [BibleLinkMode] {
        var modes: [BibleLinkMode] = [.off]
        if bibleWebsiteHost != nil {
            modes.append(.website)
        }
        if supportsBibleCom {
            modes.append(.bibleCom)
        }
        return modes
    }

    var defaultBibleLinkMode: BibleLinkMode {
        if bibleWebsiteHost != nil {
            return .website
        }
        return supportsBibleCom ? .bibleCom : .off
    }
}

// MARK: - Fullscreen mode options

enum FullscreenMode: String, CaseIterable {
    case singleTap = "singleTap"
    case doubleTap = "doubleTap"
    case disabled = "disabled"
    
    var localizedDescription: String {
        switch self {
        case .singleTap:
            return S.oneTap.S
        case .doubleTap:
            return S.doubleTap.S
        case .disabled:
            return S.disabled.S
        }
    }
}

class PrayerScreenSettings: ObservableObject {
    @Published var fullscreenMode = FullscreenMode.singleTap {
        didSet {
            UserDefaults.standard.setValue(fullscreenMode.rawValue, forKey: "prayerScreenSettings.fullscreenMode")
        }
    }
    
    // Only explicit user choices are stored: a language that does not support the chosen mode
    // falls back to its default without overwriting the preference
    @Published private(set) var bibleLinkMode = BibleLinkMode.current

    func setBibleLinkMode(_ mode: BibleLinkMode) {
        BibleLinkMode.save(mode)
        self.bibleLinkMode = mode
    }

    func refreshBibleLinkMode() {
        self.bibleLinkMode = BibleLinkMode.current
    }

    init() {
        if let fullscreenModeString = UserDefaults.standard.string(forKey: "prayerScreenSettings.fullscreenMode"),
           let fullscreenMode = FullscreenMode(rawValue: fullscreenModeString) {
            self.fullscreenMode = fullscreenMode
        }

        BibleLinkMode.savePreferenceIfMissing()
    }
}

// MARK: - Text options

/// How the prayer text is displayed. The creator decides where changes are saved.
class TextOptions: ObservableObject {
    static let notificationName = NSNotification.Name.init(rawValue: "BreviarTextOptionsChanged")
    /// Receives `snapshot` after each change.
    private var save: (([String: Any]) -> Void)?
    
    @Published var fontName = fontNames[0] {
        didSet { changed() }
    }
    
    @Published var fontSize = 100.0 {
        didSet {
            // A native slider edit supersedes a size received in a QR link.
            extraParameters.removeValue(forKey: "ff")
            extraParameters.removeValue(forKey: "s")
            changed()
        }
    }
    
    /// Applied to the window by `WindowColorScheme` while these options are on screen.
    @Published var colorScheme = ColorScheme.automatic {
        didSet { changed() }
    }
    
    @Published var isBold = false {
        didSet { changed() }
    }
    
    // Palettes and spacing have no native controls yet, but must survive adoption and later sharing.
    @Published var extraParameters: [String: String] = [:] {
        didSet { changed() }
    }

    private func changed() {
        save?(snapshot)
        NotificationCenter.default.post(name: TextOptions.notificationName, object: self)
    }

    var isDark: Bool {
        switch colorScheme {
        case .light: return false
        case .dark: return true
        // The screen follows the system, the window may still have the scheme shown before.
        case .automatic: return UIScreen.main.traitCollection.userInterfaceStyle == .dark
        }
    }

    func rendererOptions(_ local: [String: String]) -> [String: String] {
        ReaderAppearance.options(local: local, extra: extraParameters, font: fontName.portableFamily,
                                 scale: fontSize, bold: isBold, dark: isDark)
    }

    /// Takes over the appearance of a received link. What the link does not specify is kept.
    /// `settings` are the recipient's renderer settings, which complete partial options.
    func adopt(_ link: SharedPrayerLink, settings: [String: String]) {
        let received = link.resolvingFont { FontName.resolve($0)?.systemName }
        let source = received.parameters
        let resolved = received.resolving(local: rendererOptions(settings), appearance: true).parameters

        var extra = extraParameters.merging(source.filter { SharedPrayerLink.appearanceKeys.contains($0.key) }) { _, new in new }
        if let family = source["f"], let font = FontName.resolve(family) { fontName = font }
        if source["ff"] != nil || source["s"] != nil {
            if let scale = ReaderAppearance.scale(in: resolved) { fontSize = scale }
            // Point size has priority over named size, including when one was retained locally.
            for key in ["ff", "s"] { extra[key] = resolved[key] }
        }
        if source["o0"] != nil || source["of0fn"] != nil,
           let normal = ReaderAppearance.normalFont(in: resolved) { isBold = !normal }
        if source["c"] != nil || source["o2"] != nil || source["of2nr"] != nil,
           let dark = ReaderAppearance.nightMode(in: resolved) { colorScheme = dark ? .dark : .light }
        extraParameters = extra
    }

    /// The values of `ReaderAppearance.preferenceKeys`.
    var snapshot: [String: Any] {
        [
            "textOptions.fontName": fontName.systemName, "textOptions.fontSize": fontSize,
            "textOptions.isBold": isBold, "colorScheme": colorScheme.rawValue, ReaderAppearance.storageKey: extraParameters
        ]
    }

    /// The options of ordinary prayers, kept in the user defaults.
    static func personal() -> TextOptions {
        let userDefaults = UserDefaults.standard
        var values = ReaderAppearance.preferenceKeys.reduce(into: [String: Any]()) { $0[$1] = userDefaults.object(forKey: $1) }
        // Launch arguments (used for the App Store screenshots) are strings, which only these accessors convert.
        values["textOptions.fontSize"] = userDefaults.double(forKey: "textOptions.fontSize")
        values["textOptions.isBold"] = userDefaults.bool(forKey: "textOptions.isBold")
        return TextOptions(values: values, save: savePersonal)
    }

    static func savePersonal(_ values: [String: Any]) {
        for (key, value) in values { UserDefaults.standard.set(value, forKey: key) }
    }

    init(values: [String: Any], save: @escaping ([String: Any]) -> Void) {
        if let fontSystemName = values["textOptions.fontName"] as? String {
            self.fontName = FontName.resolve(fontSystemName) ?? fontNames[0]
        }
        
        let fontSize = (values["textOptions.fontSize"] as? NSNumber)?.doubleValue ?? 0
        if fontSize > 0 {
            self.fontSize = fontSize
        }
        
        self.isBold = (values["textOptions.isBold"] as? NSNumber)?.boolValue ?? false
        
        if let colorSchemeName = values["colorScheme"] as? String,
           let colorScheme = ColorScheme(rawValue: colorSchemeName) {
            self.colorScheme = colorScheme
        }

        // Observers of published properties also run here: setting the font size would drop a received
        // size, and nothing must be saved before all values are read.
        self.extraParameters = values[ReaderAppearance.storageKey] as? [String: String] ?? [:]
        self.save = save
    }
}

struct FontName : Identifiable {
    var name: String
    var systemName: String
    /// Only needed when the display name is not the CSS family that browsers and Android know.
    var cssFamily: String? = nil
    
    var id : String {
        return name
    }

    /// Shared links carry a CSS family name, not an iOS PostScript name.
    var portableFamily: String { cssFamily ?? name }

    static func resolve(_ family: String) -> FontName? {
        if family.isEmpty { return fontNames[0] }
        let generic: Set<String> = ["serif", "sans-serif", "monospace", "cursive", "fantasy", "system-ui"]
        if generic.contains(family.lowercased()) {
            return FontName(name: family, systemName: family.lowercased())
        }
        if let known = fontNames.first(where: {
            $0.systemName.caseInsensitiveCompare(family) == .orderedSame || $0.name.caseInsensitiveCompare(family) == .orderedSame
                || $0.portableFamily.caseInsensitiveCompare(family) == .orderedSame
        }) { return known }
        if let known = fontNames.first(where: {
            UIFont(name: $0.systemName, size: 16)?.familyName.caseInsensitiveCompare(family) == .orderedSame
        }) { return known }
        if let font = UIFont(name: family, size: 16) {
            return FontName(name: font.familyName, systemName: font.fontName)
        }
        if let installed = UIFont.familyNames.first(where: { $0.caseInsensitiveCompare(family) == .orderedSame }),
           let name = UIFont.fontNames(forFamilyName: installed).first {
            return FontName(name: installed, systemName: name)
        }
        return nil
    }
}

let fontNames = [
    FontName(name: "Georgia", systemName: "Georgia"),
    FontName(name: "Helvetica", systemName: "HelveticaNeue"),
    // No portable family for the light weight; Apple browsers still resolve the PostScript name.
    FontName(name: "Helvetica Light", systemName: "HelveticaNeue-Light", cssFamily: "HelveticaNeue-Light"),
    FontName(name: "Times", systemName: "TimesNewRomanPSMT", cssFamily: "Times New Roman"),
    FontName(name: "Baskerville", systemName: "Baskerville"),
    FontName(name: "Didot", systemName: "Didot"),
    FontName(name: "Gill Sans", systemName: "GillSans"),
    FontName(name: "Hoefler Text", systemName: "HoeflerText-Regular"),
    FontName(name: "Palatino", systemName: "Palatino-Roman"),
    FontName(name: "Trebuchet MS", systemName: "TrebuchetMS"),
    FontName(name: "Verdana", systemName: "Verdana"),
]

// MARK: - Settings entries

enum SettingsEntryType {
    case flagSet
    case stringChoice
}

struct SettingsEntry: Identifiable {
    var name: String
    var label: String
    var type: SettingsEntryType
    var defaultValue: Int
    var options: [SettingsEntryOption]
    var visible: Bool
    
    var id: String {
        return name
    }
    
    func getUserSettings() -> Int {
        if let value = UserDefaults.standard.object(forKey: self.name) as? NSNumber {
            return value.intValue
        } else {
            return self.normalizedDefaultValue()
        }
    }
    
    func setUserSettings(_ value: Int) {
        UserDefaults.standard.set(value, forKey: self.name)
    }
    
    func clearUserSettings() {
        UserDefaults.standard.removeObject(forKey: self.name)
    }
    
    func normalizedDefaultValue() -> Int {
        switch type {
        case .flagSet:
            return self.defaultValue
        case .stringChoice:
            // Set either default value or first option value
            var v = self.defaultValue
            if self.options.count > 0 {
                v = self.options[0].value
                for option in self.options {
                    if option.value == self.defaultValue {
                        v = self.defaultValue
                    }
                }
            }
            return v
        }
    }
}

struct SettingsEntryOption: Identifiable {
    var label: String
    var value: Int
    
    var id: String {
        return String(value)
    }
}

// MARK: - Handling user defaults

class FlagSetOptionState : ObservableObject {
    let entry: SettingsEntry
    let option: SettingsEntryOption
    
    init(entry: SettingsEntry, option: SettingsEntryOption) {
        self.entry = entry
        self.option = option
        
        self.value = (entry.getUserSettings() & option.value != 0)
    }
    
    @Published var value: Bool {
        didSet {
            var v = self.entry.getUserSettings()
            if value {
                v |= option.value
            } else {
                v &= ~option.value
            }
            self.entry.setUserSettings(v)
        }
    }
}

class StringChoiceState : ObservableObject {
    let entry: SettingsEntry
    
    init(entry: SettingsEntry) {
        self.entry = entry
        self.value = entry.getUserSettings()
    }
    
    @Published var value: Int {
        didSet {
            self.entry.setUserSettings(value)
        }
    }
}
