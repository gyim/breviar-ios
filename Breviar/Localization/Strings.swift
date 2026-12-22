//
//  Strings.swift
//  Breviar
//
//  Created by Akos Gyimesi on 2021. 05. 09..
//

import Foundation

struct S {
    // Loading screen
    static let loading = LS(en: "Loading...", sk: "Načítavam...", cz: "Načítávání...", hu: "Betöltés...", isl: "Hleð...")
    static let retryFromServer = LS(en: "Retry from server", sk: "Skúsiť znova načítať zo servera", cz: "Opakovat akci ze serveru", hu: "Újrapróbálás szerverről", isl: "Reyna aftur frá netþjóni")
    static let retryLocally = LS(en: "Try offline (locally)", sk: "Skúsiť offline (lokálne)", cz: "Zkusit offline (lokálně)", hu: "Újrapróbálás helyben", isl: "Reyna án nettengingar")

    // Offline mode
    static let offlineMode = LS(en: "Offline mode", sk: "Režim offline", cz: "Režim offline", hu: "Offline mód", isl: "Ónettengdur hamur")
    static let offlineExplanation = LS(en: "The texts are shown from the copy built into the app, so they may slightly differ from the texts on the breviary website.", sk: "Texty sa zobrazujú z kópie zabudovanej v aplikácii, preto sa môžu mierne líšiť od textov na stránke breviára.", cz: "Texty se zobrazují z kopie vestavěné v aplikaci, proto se mohou mírně lišit od textů na stránkách breviáře.", hu: "A szövegek az alkalmazásba beépített másolatból jelennek meg, ezért kissé eltérhetnek a zsolozsma honlapján olvasható szövegektől.", isl: "Textarnir eru sýndir úr afritinu sem fylgir forritinu og geta því verið lítillega frábrugðnir textunum á vef tíðabænanna.")
    static let offlineNoConnection = LS(en: "No internet connection.", sk: "Žiadne internetové pripojenie.", cz: "Není k dispozici připojení k internetu.", hu: "Nincs internetkapcsolat.", isl: "Engin nettenging.")
    static let offlineWifiRequired = LS(en: "Not connected to Wi-Fi.", sk: "Zariadenie nie je pripojené k sieti Wi-Fi.", cz: "Zařízení není připojeno k síti Wi-Fi.", hu: "Nincs Wi-Fi kapcsolat.", isl: "Ekki tengt við Wi-Fi.")
    static let offlineServerUnreachable = LS(en: "The server could not be reached.", sk: "Server je nedostupný.", cz: "Server je nedostupný.", hu: "A kiszolgáló nem érhető el.", isl: "Ekki náðist samband við netþjóninn.")
    static let loadFromInternet = LS(en: "Load from the internet", sk: "Načítať z internetu", cz: "Načíst z internetu", hu: "Betöltés az internetről", isl: "Sækja af netinu")
    static let downloadOverCellular = LS(en: "Download over cellular", sk: "Stiahnuť cez mobilné dáta", cz: "Stáhnout přes mobilní data", hu: "Letöltés mobilhálózaton", isl: "Sækja um farsímagögn")
    
    // Portable prayer sharing
    static let sharePrayer = LS(en: "Share prayer", sk: "Zdieľať modlitbu", cz: "Sdílet modlitbu", hu: "Ima megosztása", isl: "Deila bæn")
    static let sharePrayerMessage = LS(en: "Scan this QR code to open the same page. Prayers keep their selected date; daily overviews show the current day.", sk: "Naskenujte QR kód a otvorte rovnakú stránku. Modlitby zachovávajú zvolený dátum; denný prehľad zobrazuje aktuálny deň.", cz: "Naskenujte QR kód a otevřete stejnou stránku. Modlitby zachovávají zvolené datum; denní přehled zobrazuje aktuální den.", hu: "Olvassa be a QR-kódot ugyanazon oldal megnyitásához. Az imák megőrzik a kiválasztott dátumot; a napi áttekintés az aktuális napot mutatja.", isl: "Skannaðu QR-kóðann til að opna sömu síðu. Bænir halda valinni dagsetningu; daglegt yfirlit sýnir núverandi dag.")
    static let qrCode = LS(en: "QR code", sk: "QR kód", cz: "QR kód", hu: "QR-kód", isl: "QR-kóði")
    static let sharePrayerLink = LS(en: "Share link", sk: "Zdieľať odkaz", cz: "Sdílet odkaz", hu: "Hivatkozás megosztása", isl: "Deila tengli")
    static let copyPrayerLink = LS(en: "Copy link", sk: "Kopírovať odkaz", cz: "Kopírovat odkaz", hu: "Hivatkozás másolása", isl: "Afrita tengil")
    static let linkCopied = LS(en: "Link copied", sk: "Odkaz bol skopírovaný", cz: "Odkaz byl zkopírován", hu: "Hivatkozás másolva", isl: "Tengill afritaður")
    static let sharePrayerUnavailable = LS(en: "Sharing is not available for this page in this version of the app.", sk: "Túto stránku nemožno zdieľať v tejto verzii aplikácie.", cz: "Tuto stránku nelze sdílet v této verzi aplikace.", hu: "Ez az oldal ebben az alkalmazásverzióban nem osztható meg.", isl: "Ekki er hægt að deila þessari síðu í þessari útgáfu appsins.")
    static let applySharedAppearance = LS(en: "Apply appearance from shared prayers", sk: "Použiť aj vzhľad zo zdieľaných modlitieb", cz: "Použít také vzhled sdílených modliteb", hu: "A megosztott imák megjelenésének átvétele", isl: "Nota einnig útlit deildra bæna")
    static let sharedPrayer = LS(en: "Shared prayer", sk: "Zdieľaná modlitba", cz: "Sdílená modlitba", hu: "Megosztott ima", isl: "Deild bæn")
    static let deleteSharedPrayer = LS(en: "Delete", sk: "Odstrániť", cz: "Odstranit", hu: "Törlés", isl: "Eyða")
    static let sharedLinkInvalid = LS(en: "This link cannot be opened as a prayer.", sk: "Tento odkaz nemožno otvoriť ako modlitbu.", cz: "Tento odkaz nelze otevřít jako modlitbu.", hu: "Ez a hivatkozás nem nyitható meg imaként.", isl: "Ekki er hægt að opna þennan tengil sem bæn.")
    static let sharedSettingsUnsupported = LS(en: "These settings cannot be applied to all prayers in this version of the app.", sk: "Tieto nastavenia nemožno v tejto verzii aplikácie použiť pre všetky modlitby.", cz: "Toto nastavení nelze v této verzi aplikace použít pro všechny modlitby.", hu: "Ezek a beállítások ebben az alkalmazásverzióban nem alkalmazhatók az összes imára.", isl: "Ekki er hægt að nota þessar stillingar fyrir allar bænir í þessari útgáfu appsins.")
    static let adoptSettings = LS(en: "Adopt settings", sk: "Prevziať nastavenia", cz: "Převzít nastavení", hu: "Beállítások átvétele", isl: "Taka upp stillingar")
    static let playback = LS(en: "Playback", sk: "Prehrávanie", cz: "Přehrávání", hu: "Lejátszás", isl: "Spilun")
    static let sharedTextSettings = LS(en: "Text settings", sk: "Nastavenia textu", cz: "Nastavení textu", hu: "Szövegbeállítások", isl: "Textastillingar")
    static let sharedTextSettingsSubtitle = LS(en: "language, liturgical calendar and its settings", sk: "jazyk, liturgický kalendár a jeho nastavenia", cz: "jazyk, liturgický kalendář a jeho nastavení", hu: "nyelv, liturgikus naptár és beállításai", isl: "tungumál, helgisiðadagatal og stillingar þess")
    static let sharedDisplaySettings = LS(en: "Display settings", sk: "Nastavenia zobrazenia", cz: "Nastavení zobrazení", hu: "Megjelenítési beállítások", isl: "Skjástillingar")
    static let sharedDisplaySettingsSubtitle = LS(en: "color, font", sk: "farba, písmo", cz: "barva, písmo", hu: "szín, betűtípus", isl: "litur, leturgerð")
    static let adoptForSharedPrayer = LS(en: "Only for the shared prayer", sk: "Len pre zdieľanú modlitbu", cz: "Jen pro sdílenou modlitbu", hu: "Csak a megosztott imára", isl: "Aðeins fyrir deildu bænina")
    static let adoptForAllPrayers = LS(en: "Apply to all prayers", sk: "Použiť pre všetky modlitby", cz: "Použít pro všechny modlitby", hu: "Átvétel az összes imára", isl: "Nota fyrir allar bænir")
    static let dontAdopt = LS(en: "Don't adopt", sk: "Neprevziať", cz: "Nepřevzít", hu: "Ne vegye át", isl: "Ekki taka upp")
    static let confirmAdoptForAllPrayers = LS(en: "Apply the selected settings to all future prayers?", sk: "Použiť vybrané nastavenia pre všetky budúce modlitby?", cz: "Použít vybrané nastavení pro všechny budoucí modlitby?", hu: "Alkalmazzuk a kiválasztott beállításokat az összes jövőbeli imára?", isl: "Nota valdar stillingar fyrir allar bænir framvegis?")
    static let sharedOfflineNotice = LS(en: "The prayer text was generated from the local copy, which may differ from the online version.", sk: "Text modlitby bol vytvorený z miestnej kópie, ktorá sa môže líšiť od online verzie.", cz: "Text modlitby byl vytvořen z místní kopie, která se může lišit od online verze.", hu: "Az imaszöveg helyi másolatból lett generálva, ami eltérhet az online változattól.", isl: "Bænatextinn var búinn til úr staðbundnu afriti sem getur verið frábrugðið netútgáfunni.")
    static let downloadOnlineText = LS(en: "Download online text", sk: "Stiahnuť online text", cz: "Stáhnout online text", hu: "Online szöveg letöltése", isl: "Sækja texta af netinu")
    static let yes = LS(en: "Yes", sk: "Áno", cz: "Ano", hu: "Igen", isl: "Já")
    static let cancel = LS(en: "Cancel", sk: "Zrušiť", cz: "Zrušit", hu: "Mégsem", isl: "Hætta við")
    static let ok = LS(en: "OK", sk: "OK", cz: "OK", hu: "OK", isl: "Í lagi")

    // Prayers
    static let invitatory = LSLiturgical(sk: "Invitatórium", cz: "Uvedení do první modlitby dne", hu: "Imádságra hívás", isl: "Inngöngusöngur", lat: "Invitatorium")
    static let officeOfReadings = LSLiturgical(sk: "Posvätné čítanie", cz: "Modlitba se čtením", hu: "Olvasmányos imaóra", isl: "Óttusöngur hinn fyrri", lat: "Officium lectionis")
    static let morningPrayer = LSLiturgical(sk: "Ranné chvály", cz: "Ranní chvály", hu: "Reggeli dicséret", isl: "Efri óttusöngur", lat: "Laudes matutinæ")
    static let midMorningPrayer = LSLiturgical(sk: "Modlitba predpoludním", cz: "Modlitba dopoledne", hu: "Délelőtt", isl: "Miðdegisbæn fyrir hádegi", lat: "Tertia")
    static let midDayPrayer = LSLiturgical(sk: "Modlitba napoludnie", cz: "Modlitba v poledne", hu: "Délben", isl: "Miðdegisbæn", lat: "Sexta")
    static let midAfternoonPrayer = LSLiturgical(sk: "Modlitba popoludní", cz: "Modlitba odpoledne", hu: "Délután", isl: "Miðdegisbæn eftir hádegi", lat: "Nona")
    static let eveningPrayer = LSLiturgical(sk: "Vešpery", cz: "Nešpory", hu: "Esti dicséret", isl: "Aftansöngur", lat: "Vesperæ")
    static let compline = LSLiturgical(sk: "Kompletórium", cz: "Kompletář", hu: "Befejező imaóra", isl: "Náttsöngur", lat: "Completorium")
    
    // Main screen
    static let prayers = LS(en: "Prayers", sk: "Modlitby", cz: "Modlitby", hu: "Imák", isl: "Bænir")
    static let settings = LS(en: "Settings", sk: "Nastavenia", cz: "Nastavení", hu: "Beállítások", isl: "Stillingar")
    static let previousDay = LS(en: "Previous day", sk: "Predchádzajúci deň", cz: "Předchozí den", hu: "Előző nap", isl: "Fyrri dagur")
    static let nextDay = LS(en: "Next day", sk: "Ďalší deň", cz: "Další den", hu: "Következő nap", isl: "Næsti dagur")
    static let today = LSLiturgical(sk: "Dnes", cz: "Dnes", hu: "Ma", isl: "Í dag", lat: "Hodie")
    
    // Date picker
    static let back = LS(en: "Back", sk: "Späť", cz: "Zpátky", hu: "Vissza", isl: "Til baka")
    static let previousMonth = LS(en: "Previous month", sk: "Predchádzajúci mesiac", cz: "Předchozí měsíc", hu: "Előző hónap", isl: "Fyrri mánuður")
    static let nextMonth = LS(en: "Next month", sk: "Ďalší mesiac", cz: "Příští měsíc", hu: "Következő hónap", isl: "Næsti mánuður")
    
    // Prayer screen / text options
    static let textOptions = LS(en: "Text options", sk: "Možnosti textu", cz: "Možnosti textu", hu: "Szöveg beállításai", isl: "Textastillingar")
    static let font = LS(en: "Font", sk: "Písmo", cz: "Písmo", hu: "Betűtípus", isl: "Leturgerð")
    static let boldFont = LS(en: "Bold font", sk: "Tučné písmo", cz: "Tučné písmo", hu: "Félkövér betűtípus", isl: "Feitletur")
    static let automatic = LS(en: "Automatic", sk: "Automaticky", cz: "Automatický", hu: "Automatikus", isl: "Sjálfvirkt")
    static let light = LS(en: "Light", sk: "Svetlý", cz: "Světlý", hu: "Világos", isl: "Ljóst")
    static let dark = LS(en: "Dark", sk: "Tmavý", cz: "Tmavý", hu: "Sötét", isl: "Dökkt")
    static let startPlayback = LS(en: "Text reading", sk: "Čítanie textu", cz: "Čtení textu", hu: "Szöveg felolvasása", isl: "Lesa upp texta")
    
    // Settings
    static let generalSettings = LS(en: "General settings", sk: "Všeobecné nastavenia", cz: "Obecné nastavení", hu: "Általános beállítások", isl: "Almennar stillingar")
    static let liturgicalTexts = LS(en: "Liturgical texts", sk: "Liturgické texty", cz: "Liturgické texty", hu: "Liturgikus szövegek", isl: "Helgisiðatextar")
    static let language = LS(en: "Language", sk: "Jazyk", cz: "Jazyk", hu: "Nyelv", isl: "Tungumál")
    
    // About
    static let aboutBreviary = LS(en: "About Breviary", sk: "O aplikácii Breviár", cz: "O aplikaci Breviář", hu: "A Zsolozsma alkalmazásról", isl: "Um Tíðabænabók")
    static let webURL = LS(en: "https://breviar.sk", sk: "https://breviar.sk", cz: "https://breviar.cz", hu: "https://zsolozsma.katolikus.hu", isl: "https://breviar.sk")
    static let appName = LSLiturgical(sk: "Breviár", cz: "Breviář", hu: "Zsolozsma", isl: "Tíðabænabók", lat: "Breviarium")
    
    // Setup Wizard
    static let liturgicalCalendar = LS(en: "Liturgical calendar", sk: "Liturgický kalendár", cz: "Liturgický kalendář", hu: "Liturgikus naptár", isl: "Helgisiðadagatal")
    static let networkSettings = LS(en: "Network settings", sk: "Nastavenia siete", cz: "Nastavení sítě", hu: "Hálózati beállítások", isl: "Netstillingar")
    static let downloadLatestTexts = LS(en: "Download latest texts", sk: "Online použitie (texty zo servera)", cz: "Online použití (texty ze serveru)", hu: "Friss szövegek letöltése", isl: "Sækja nýjustu texta")
    static let always = LS(en: "Always", sk: "Vždy", cz: "Vždy", hu: "Mindig", isl: "Alltaf")
    static let onlyOnWifi = LS(en: "Only on Wi-Fi", sk: "Iba v sieti Wi-Fi", cz: "Pouze v síti Wi-Fi", hu: "Csak Wi-Fi hálózaton", isl: "Aðeins á Wi-Fi")
    static let never = LS(en: "Never", sk: "Nikdy", cz: "Nikdy", hu: "Soha", isl: "Aldrei")
    static let done = LS(en: "Done", sk: "Hotovo", cz: "Hotovo", hu: "Kész", isl: "Lokið")
    static let close = LS(en: "Close", sk: "Zavrieť", cz: "Zavřít", hu: "Bezár", isl: "Loka")
    
    // Prayer Screen Settings
    static let prayerScreenSettings = LS(en: "Prayer screen settings", sk: "Nastavenia obrazovky modlitby", cz: "Nastavení obrazovky modlitby", hu: "Ima képernyő beállításai", isl: "Stillingar bænaskjás")
    static let fullscreenMode = LS(en: "Fullscreen mode", sk: "Režim celej obrazovky", cz: "Režim celé obrazovky", hu: "Teljes képernyő", isl: "Allur skjár")
    static let oneTap = LS(en: "1 tap", sk: "1 klik", cz: "1 klik", hu: "1 klikk", isl: "1 snerting")
    static let doubleTap = LS(en: "Double tap", sk: "Dvojklik", cz: "Dvojklik", hu: "Dupla klikk", isl: "Tvísnerting")
    static let disabled = LS(en: "Disabled", sk: "Vypnuté", cz: "Vypnuto", hu: "Kikapcsolva", isl: "Slökkt")
    static let bibleReferences = LS(en: "Bible references", sk: "Biblické odkazy", cz: "Biblické odkazy", hu: "Bibliai hivatkozások", isl: "Biblíutenglar")
    
    // Errors
    static let errNetworkError = LS(en: "Network error", sk: "Chyba siete", cz: "Chyba sítě", hu: "Hálózati hiba", isl: "Netvilla")
    static let errServerError = LS(en: "Invalid server response", sk: "Neplatná odpoveď zo servera", cz: "Neplatná odpověď ze serveru", hu: "Hibás szerver válasz", isl: "Ógilt svar frá þjóni")
    static let errParseError = LS(en: "Error parsing server response", sk: "Chyba pri analýze odpovede servera", cz: "Chyba při analýze odpovědi serveru", hu: "Hiba történt a szerver válaszának feldolgozása során", isl: "Villa við að greina svar þjóns")
    static let errEmptyResponse = LS(en: "Empty server response", sk: "Prázdna odpoveď servera", cz: "Prázdná odpověď serveru", hu: "Üres szerver válasz", isl: "Tómt svar frá þjóni")
    static let errInternalError = LS(en: "Internal error", sk: "Vnútorná chyba", cz: "Interní chyba", hu: "Belső hiba", isl: "Innri villa")
}

let LanguageNames: [Language: String] = [
    .czech: "Čeština",
    .english: "English",
    .hungarian: "Magyar",
    .icelandic: "Íslenska",
    .latin: "Latina",
    .slovak: "Slovenčina",
]

// Language name "Latin" in each UI language
let LatinLanguageName = LS(en: "Latin", sk: "Latinčina", cz: "Latina", hu: "Latin", isl: "Latína")

let CalendarNames: [String: String] = [
    // Czech
    "cz": "obecný [pro Čechy a Moravu]",
    "czop": "dominikánský (OP)",
    "opraem": "pro premonstráty (OPraem)",
    "ofmcap": "pro kapucíny (OFMCap.)",
    "czsdb": "pro salesiánskou rodinu",
    "czofm": "pro františkány (OFM)",
    "czsj": "pro jezuity (SJ)",
    "czocd": "pro bosé karmelitány (OCD)",
    "czofmconv": "pro minority (OFMConv)",
    "czocarm": "pro karmelitány (O.Carm.)",

    // Hungarian
    "hu": "általános [Magyarország]",
    "huofm": "ferences zsolozsmája",
    "husvd": "verbiták zsolozsmája (SVD)",
    "husj": "jezsuiták zsolozsmája (SJ)",
    "husdb": "szalézi zsolozsma",
    "huschp": "piaristák zsolozsmája (SchP)",

    // Slovak
    "sk": "všeobecný [pre Slovensko]",
    "cssr": "pre redemptoristov (CSsR)",
    "svd": "pre verbistov (SVD)",
    "ofm": "pre františkánsku rodinu",
    "sdb": "pre saleziánsku rodinu",
    "op": "pre dominikánov (OP)",
    "sj": "pre jezuitov (SJ)",
    "cm": "pre lazaristov (CM)",
    "ocd": "pre bosých karmelitánov (OCD)",
    "csa": "pre kanonisky Notre Dame (CSA)",
    "osu": "pre uršulínky (OSU)",
    "skopraem": "pre premonštrátov (OPraem)",
    "schp": "pre piaristov (SchP)",
    
    // Icelandic
    "is": "almennur",
    
    // Latin
    "la": "universalis",
]
