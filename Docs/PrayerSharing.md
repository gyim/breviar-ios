# QR prayer sharing (iOS)

The prayer reader's QR button creates a black-on-white QR code on-device using
Core Image, with a four-module quiet zone and no interpolation. The same sheet
provides Copy link and the native iOS share menu, anchored to the tapped button
on iPad. The URL itself is not displayed. The sheet follows the app's color
scheme; it must not use `.preferredColorScheme`, which leaks into the window
after dismissal and would switch the reader (and Automatic sharing) to light. No camera permission, QR service or URL shortener is needed. Scanning
is done by the system Camera (or another scanner), which opens the HTTPS link.

## Link and renderer contract

The public format is `https://breviar.sk/cgi-bin/l.cgi?...`, compatible with
Android and browsers. Only that exact host/path is accepted for incoming public
links. Credentials, ports, unsupported query types, invalid accepted values and
queries of 2000 bytes or more are rejected. Only parameters the recipient uses
are checked for duplicate/invalid values. Generated links always include prayer
selection, language, calendar, Commons and all reader options, including fonts,
font size/weight, day/night mode, both palettes, margins and line spacing.
Like Android and the web, links put `qt, d, m, r, p, j, k` first, the remaining
parameters alphabetically, and end with the format marker `sh=1`
(`SharedPrayerLink.sharingURL`). The marker is metadata: incoming links are
accepted with or without it. Native device preferences, UI language, network
policy and pinch zoom are never shared.

The whole website runs on `l.cgi`, so the association file (below) claims only
links carrying `sh`; ordinary website links stay in the browser. A breviar.sk
link that still reaches the app but is not a readable prayer page opens in the
in-app browser (`incomingWebLink`) instead of showing an error.

**Settings → Prayer screen settings → Apply appearance from shared prayers** is
off by default. It only sets the default of the display choice of a newly received
link (off: Don't adopt, on: Only for the shared prayer); the received link always
keeps the sender's appearance, so the choice can be changed later. With Don't
adopt, the request is re-parsed without appearance: visual values and the visual
bits of o0/o2 are dropped before the CGI request is built. Missing settings retain
current values. The content masks for words 0 and 2 match Android's
`PrayerLink`; update both clients together when those words gain content flags.

The native font, scale, bold setting and actual light/dark appearance are
included when sharing, even if changed since the last render. Automatic shares
the theme currently displayed (Android has only explicit day/night). Fonts are
sent as CSS family names (`FontName.portableFamily`, e.g. `Times New Roman`), not
iOS PostScript names, because the web CGI writes `f` verbatim into
`font-family` and Android matches installed family names; `f` cannot carry a
fallback list (no commas allowed). Helvetica Light has no portable family and
keeps its PostScript name, which only Apple browsers resolve. Incoming family
names map back to the native font list. `ff` is an absolute CSS point size on
every platform (iOS 100 % = 16 pt, the breviar.css body size; Android's default
is 12 pt); imported sizes are clamped to the native slider range. iOS font scale
maps to CGI point size using the 16 pt body size from `breviar.css`; outgoing
point sizes round to whole points, as required by the CGI format. Local font
resolution accepts the existing native choices, installed fonts/families and
CSS generic families. Unavailable fonts leave the current font unchanged; font
files and sender CSS are never downloaded. This uses UIKit font metadata, not
font-file enumeration/parsing. Palettes/spacing without native controls are
stored and rendered, so applying them to all prayers and subsequent sharing retain them. Native
fullscreen, playback and network controls continue to use local preferences.

Sharing requires the core renderer's hidden metadata element:

```html
<span id="breviar-request" hidden
      data-query="qt=pdt&amp;d=13&amp;m=11&amp;r=2026&amp;p=mrch&amp;j=sk&amp;..."></span>
```

The query must contain the backend-resolved selection and effective option
words. Dated prayers must have explicit dates, and `qt=plo` must carry `r=`.
Daily overviews (`qt=pdnes` without `p=`) remain relative to today. The client
never substitutes the phone's date or reconstructs options from an older URL.
An old backend without metadata cannot create a QR code. Incoming links can
still be read; content cannot be applied to all prayers until a resolved response is available.

The marker lives in the HTML body and survives the existing `getHTMLBody`
extraction. No new C++/Objective-C bridge API is needed. Bundle the current
`breviar.css`, `breviar-invert-colors.css`, `breviar-normal-font.css` and
`breviar-rounded-corners.css` from the
updated core; custom palettes require their `--prayer-*` CSS variables. This patch deliberately
does **not** change the `breviar-cgi` submodule pin or any shared C++ files: the
backend date/metadata fixes are being integrated separately. When updating that
submodule, also register all translation units required by its current iOS
build instructions; this repository's older C++ source list is not updated by
this frontend patch.

## Shared reader

`SharedPrayerModel` (`Breviar/Model/Sharing/`) owns the shared reader: its state,
loading, the adoption choices and the lifetime. `BreviarModel` creates it as
`sharing` and acts as its `SharedPrayerHost`, applying or restoring personal
content settings and deferring the initial setup, so its own state stays
private. Views observe it as a separate environment object, as SwiftUI does not
propagate changes of a nested `ObservableObject`.

An incoming link is pushed on the main navigation stack, like other prayers
opened through a link, and reuses the prayer WebView, text controls and TTS. Its
toolbar has the QR button, text options and an ellipsis menu with **Adopt
settings** and **Playback**; the system back button returns to the main screen.
While a shared prayer is available, the main screen shows a **Shared prayer**
row (QR icon) in its own group at the top of the Prayers section, so the reader
can be reopened after visiting other screens. The navigation link is hidden
outside the day's list, so reloading the day does not pop the reader.

Only the last link is kept (`sharedPrayer.session`). Receiving a different link
replaces it and drops its backups; receiving the same link again keeps its
choices and backups, but returns to the received prayer. The row disappears 30 minutes after the user left the reader
(`SharedPrayerSession.lifetimeAfterReturn`), measured with the wall clock, so a
locked phone counts; it never expires while the reader is shown. After a restart
the row is offered as if the user had just left the reader. The app does not
reopen the reader by itself.

The QR button of the shared reader always shares the received link
(`receivedURL`, normalised with `sh=1`), whatever the local appearance or inline
navigation, so the same text and look can be passed on from device to device.

The text is loaded with the automatic policy, so the server is preferred when the
network settings allow it. When the text comes from the built-in CGI, a dismissible
notice at the top of the page (inside the WebView, so it scrolls away) offers
**Download online text**, which retries with `.forceRemote`. Once a text came
from the server, reloads, inline navigation and TTS use the same source.

### Adopt settings

The dialog has two independent choices:

- Text settings (language, calendar and its options): Only for the shared prayer
  (default) or Apply to all prayers.
- Display settings (colors, font): Don't adopt, Only for the shared prayer, or
  Apply to all prayers.

Choosing Apply to all prayers asks for confirmation. Applying content to all
prayers saves the resolved language, calendar and option words (visual bits of
o0/o2 stay personal); the UI language follows the breviary language except for
Latin. Before the first such change, the personal values (`j, k, ui_lang,
o0…o6, bibleLinkMode`, or the `ReaderAppearance.preferenceKeys`) are backed up in
the session. Choosing Only for the shared prayer / Don't adopt again restores the
backup, including values that were absent. Expiry and replacement never revert
anything. A language or calendar that the native settings model does not
support can still be read, but cannot be applied to all prayers.

Appearance for the shared prayer only uses a separate `TextOptions` instance,
which saves its edits in the session (`sharedAppearance`) instead of the personal
settings. `WindowColorScheme` on the main screen applies the color scheme of the
shared reader to the window while it is shown, and the personal scheme otherwise.
The CGI celebration field `ds` never overwrites iOS's unrelated `ds`
data-source preference.

If the initial setup is still needed when a link arrives, the setup cover is
dismissed while the reader is shown and presented when the user returns. The
existing `breviar://today/...` and dated custom URLs remain supported and pop
the shared reader.

## Universal Links: deployment needed

The app entitlement adds `applinks:breviar.sk`. In Xcode enable Associated
Domains for the app ID and update provisioning/signing as needed. Publish
`https://breviar.sk/.well-known/apple-app-site-association` as JSON with HTTP 200,
valid HTTPS, no authentication and **no redirects**:

```json
{
  "applinks": {
    "details": [{
      "appIDs": ["REPLACE_WITH_ACTUAL_APPLICATION_IDENTIFIER"],
      "components": [{"/": "/cgi-bin/l.cgi", "?": {"sh": "?*"}}]
    }]
  }
}
```

Obtain the identifier from the signed app's `application-identifier` entitlement
(`codesign -d --entitlements :- /path/to/Breviar.app`). It is the actual App ID
prefix plus bundle ID, not an assumed Team ID; include every distributed app
variant that should accept the links. Merge with any existing association file.
Devices read the file through Apple's CDN, not from the site. Check
`curl -sD- https://app-site-association.cdn-apple.com/a/v1/breviar.sk`: it must
return the JSON. An `Apple-Failure-Reason` header such as `SWCERR00101 Bad HTTP
Response: 403 Forbidden` means the site's firewall/bot protection (Cloudflare)
blocks Apple's crawler even though browsers and curl get HTTP 200; links then
open in Safari. Exempt `/.well-known/apple-app-site-association` from it.
Install a newly provisioned build, then tap a link in Notes/Messages or scan a QR;
typing a URL into Safari's address bar is not a Universal Links test. Apple's
association CDN may cache changes.

References:
- https://developer.apple.com/documentation/xcode/supporting-associated-domains
- https://developer.apple.com/documentation/coreimage/cifilter-swift.class/qrcodegenerator()

## Verification

`Tools/PrayerSharingTests/run.sh` compiles/runs the Foundation-only URL and
session checks with `swiftc` (Linux or macOS; set `SWIFTC` if needed). It covers
canonical metadata, full outgoing appearance, both import policies, fixed/relative
dates, masks and UInt64 values, ignored/invalid visual parameters, local font
fallback, native scale/weight/theme mapping, palette CSS, partial inline
navigation, session choices and recreation, repeated and replacing links,
backups and their restoration, the lifetime after leaving the reader, and keeping content without overwriting the `ds` preference.
The Xcode project registers all new Swift sources in the app target, not the
widget target.

From the repository root:

```sh
Tools/PrayerSharingTests/run.sh
swift Tools/PrayerSharingTests/validate-project.swift
```

The portable tests and Swift syntax parsing have been run on Linux. They do not
replace an Xcode type-check/build or exercise UIKit, SwiftUI presentation, Core
Image rendering or the installed app's Universal Links. An Apple SDK/device
build is still required. Check on iPhone and iPad:

1. Build with the updated CGI and signing profile. Show QR in light/dark mode,
   scan in both directions between Android and iOS, copy and share the URL.
2. A dated prayer still opens on its original date; a daily overview stays today.
   Check Christmas `qt=plo`, a Commons choice and Ordinarium `qt=pst&st=2`.
3. Receive a link while running, while another prayer or Settings is open, after
   force quit and on first launch with no configured data source (the prayer is
   shown first, setup after going back). Also receive a link with text options,
   TTS, the date picker or the share sheet open. Existing custom URL schemes must
   still navigate normally.
4. Back from the shared reader: the Shared prayer row is first in its own group;
   visit Settings and reopen it. Receive a second, different link: only one row.
   The row disappears 30 minutes after leaving the reader (also with the phone
   locked) but not while the reader is shown.
5. Adopt settings: defaults follow the Settings toggle; Apply to all prayers asks
   for confirmation. Content for all prayers changes the main screen calendar,
   appearance for all prayers changes ordinary prayers. Reopen the dialog and
   choose Only for the shared prayer / Don't adopt: the previous language,
   calendar, options, font, size and theme (including Automatic) return.
   Appearance only for the shared prayer must not leak into ordinary prayers.
6. With Never or Wi-Fi only on cellular, the offline notice appears and scrolls
   away; X hides it; Download online text loads from the server. The QR code of
   the shared reader equals the received link after changing font or theme.
7. Rapidly receive two different links while a local/remote load is pending;
   only the last shared request may update the reader.
