import SwiftUI
import UIKit
import CoreImage.CIFilterBuiltins

struct SharingAlert: ViewModifier {
    @ObservedObject var model: BreviarModel
    @ObservedObject var sharing: SharedPrayerModel
    let presenter: AppSheet?
    func body(content: Content) -> some View {
        content.alert(S.sharePrayer.S, isPresented: Binding(
            get: { sharing.error != nil && model.presentedSheet == presenter },
            set: { if !$0 { sharing.error = nil } }
        )) {
            Button(S.close.S, role: .cancel) { sharing.error = nil }
        } message: { Text(sharing.error ?? "") }
        // A separate view, so the sheet does not conflict with other presentations on iOS 15.
        .background(Color.clear.sheet(item: Binding(
            get: { model.presentedSheet == presenter ? sharing.incomingWebLink : nil },
            set: { sharing.incomingWebLink = $0 }
        )) { link in SafariView(url: link.url).ignoresSafeArea() })
    }
}

/// The most recently received shared prayer.
struct SharedPrayerScreen: View {
    @EnvironmentObject var sharing: SharedPrayerModel

    var body: some View {
        PrayerScreen(source: PrayerSource(
            prayer: sharing.prayer,
            text: sharing.text,
            ttsText: sharing.ttsText,
            ttsLanguage: sharing.ttsLanguage,
            textOptions: sharing.readerTextOptions,
            notice: sharing.textIsLocal && !sharing.offlineNoticeDismissed ? OfflineNotice.html : nil,
            externalLink: $sharing.externalLink,
            onAppear: { if case .idle = sharing.text { sharing.load() } },
            onDisappear: {}, // stays loaded, so that it opens quickly from the main screen
            reload: { sharing.load() },
            loadTTS: { sharing.loadTTS() },
            unloadTTS: { sharing.unloadTTS() },
            handleLink: handleLink,
            // Pass on the received link unchanged, whatever the local appearance.
            linkToShare: { sharing.receivedURL }
        ), shared: true)
    }

    private func handleLink(_ url: URL) {
        switch url {
        case OfflineNotice.downloadURL: sharing.load(policy: .forceRemote)
        case OfflineNotice.dismissURL: sharing.offlineNoticeDismissed = true
        default: sharing.handleLink(url)
        }
    }
}

/// Shown when the shared prayer text did not come from the server.
private enum OfflineNotice {
    static let downloadURL = URL(string: "breviar-notice:download")!
    static let dismissURL = URL(string: "breviar-notice:dismiss")!

    static var html: String {
        func escaped(_ text: String) -> String {
            text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
        }
        return "<div id=\"shared-notice\"><span class=\"notice-text\">\(escaped(S.sharedOfflineNotice.S)) "
            + "<a href=\"\(downloadURL.absoluteString)\">\(escaped(S.downloadOnlineText.S))</a></span>"
            + "<a class=\"notice-close\" href=\"\(dismissURL.absoluteString)\" aria-label=\"\(escaped(S.close.S))\">&#x2715;</a></div>"
    }
}

struct PrayerShareSheet: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false
    @State private var image: UIImage?

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    Text(S.sharePrayerMessage.S)
                    if let image = image {
                        Image(uiImage: image).interpolation(.none).resizable().scaledToFit()
                            .frame(maxWidth: 520).accessibilityLabel(S.sharePrayer.S)
                    } else { Text(S.sharePrayerUnavailable.S) }
                    NativePrayerShareButton(url: url).frame(height: 44)
                    Button(copied ? S.linkCopied.S : S.copyPrayerLink.S) {
                        UIPasteboard.general.url = url
                        copied = true
                    }
                }.padding()
            }
            .navigationTitle(S.sharePrayer.S).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(S.close.S) { dismiss() } } }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .onAppear { image = Self.qrCode(url) }
    }

    static func qrCode(_ url: URL) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(url.absoluteString.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scale = max(1, floor(768 / (output.extent.width + 8)))
        let scaled = output.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let code = CIContext().createCGImage(scaled, from: scaled.extent) else { return nil }
        let margin = 4 * scale
        let size = CGSize(width: CGFloat(code.width) + 2 * margin, height: CGFloat(code.height) + 2 * margin)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            context.cgContext.setFillColor(UIColor.white.cgColor)
            context.cgContext.fill(CGRect(origin: .zero, size: size))
            context.cgContext.interpolationQuality = .none
            UIImage(cgImage: code).draw(at: CGPoint(x: margin, y: margin))
        }
    }
}

/// The actual tapped button anchors the iPad popover in the correct window/scene.
private struct NativePrayerShareButton: UIViewRepresentable {
    let url: URL
    func makeCoordinator() -> Coordinator { Coordinator(url: url) }
    func makeUIView(context: Context) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(S.sharePrayerLink.S, for: .normal)
        button.addTarget(context.coordinator, action: #selector(Coordinator.share(_:)), for: .touchUpInside)
        return button
    }
    func updateUIView(_ view: UIButton, context: Context) { context.coordinator.url = url }

    final class Coordinator: NSObject {
        var url: URL
        init(url: URL) { self.url = url; super.init() }
        @objc func share(_ button: UIButton) { button.presentShareSheet(url: url) }
    }
}

private extension UIView {
    /// Presents the system share sheet, anchored to this view on iPad.
    @discardableResult
    func presentShareSheet(url: URL) -> UIActivityViewController? {
        var responder: UIResponder? = self
        while let current = responder {
            if let controller = current as? UIViewController {
                let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
                activity.popoverPresentationController?.sourceView = self
                activity.popoverPresentationController?.sourceRect = bounds
                controller.present(activity, animated: true)
                return activity
            }
            responder = current.next
        }
        return nil
    }
}

/// The long-press menu of a prayer on the main screen.
struct PrayerRowMenu: ViewModifier {
    @EnvironmentObject var sharing: SharedPrayerModel
    /// The link shown as a QR code by the presenter.
    @Binding var qrLink: IdentifiableURL?
    /// Provides the link to share, or nil if the prayer cannot be shared.
    let link: (@escaping (URL?) -> Void) -> Void
    var delete: (() -> Void)? = nil
    @State private var anchor = ShareAnchor()

    func body(content: Content) -> some View {
        content
            .background(ShareAnchorView(anchor: anchor))
            .contextMenu {
                Button(action: { withLink { anchor.share($0) } }) {
                    Label(S.sharePrayer.S, systemImage: "square.and.arrow.up")
                }
                Button(action: { withLink { qrLink = IdentifiableURL(url: $0) } }) {
                    Label(S.qrCode.S, systemImage: "qrcode")
                }
                if let delete = delete {
                    Button(role: .destructive, action: delete) {
                        Label(S.deleteSharedPrayer.S, systemImage: "trash")
                    }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: SharedPrayerSession.willOpen)) { _ in
                anchor.dismiss()
            }
    }

    private func withLink(_ action: @escaping (URL) -> Void) {
        link { url in
            if let url = url { action(url) } else { sharing.error = S.sharePrayerUnavailable.S }
        }
    }
}

/// The view that anchors the system share sheet of a row.
private final class ShareAnchor {
    weak var view: UIView?
    private weak var activity: UIActivityViewController?

    func share(_ url: URL) { activity = view?.presentShareSheet(url: url) }

    func dismiss() { activity?.dismiss(animated: true) }
}

private struct ShareAnchorView: UIViewRepresentable {
    let anchor: ShareAnchor

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        anchor.view = view
        return view
    }

    func updateUIView(_ view: UIView, context: Context) { anchor.view = view }
}

/// The choices of "Adopt settings" for the shared prayer. Applied by the presenter once the sheet is gone.
struct SharedSettingsChoice: Equatable {
    var content: SharedContentScope
    var appearance: SharedAppearanceScope
}

struct SharedSettingsSheet: View {
    let current: SharedSettingsChoice
    /// Only the settings of a loaded text can be applied to all prayers.
    let contentIsResolved: Bool
    @Binding var accepted: SharedSettingsChoice?
    @Environment(\.dismiss) private var dismiss
    @State private var content: SharedContentScope
    @State private var appearance: SharedAppearanceScope
    @State private var confirmationShown = false

    init(current: SharedSettingsChoice, contentIsResolved: Bool, accepted: Binding<SharedSettingsChoice?>) {
        self.current = current
        self.contentIsResolved = contentIsResolved
        self._accepted = accepted
        self._content = State(initialValue: current.content)
        self._appearance = State(initialValue: current.appearance)
    }

    var body: some View {
        let list = NavigationView {
            List {
                Section(header: SectionHeader(title: S.sharedTextSettings.S, subtitle: S.sharedTextSettingsSubtitle.S)) {
                    ChoiceRow(title: S.adoptForSharedPrayer.S, checked: content == .shared) { content = .shared }
                    ChoiceRow(title: S.adoptForAllPrayers.S, checked: content == .all) { content = .all }
                        .disabled(!contentIsResolved && current.content != .all)
                }
                Section(header: SectionHeader(title: S.sharedDisplaySettings.S, subtitle: S.sharedDisplaySettingsSubtitle.S)) {
                    ChoiceRow(title: S.dontAdopt.S, checked: appearance == .none) { appearance = .none }
                    ChoiceRow(title: S.adoptForSharedPrayer.S, checked: appearance == .shared) { appearance = .shared }
                    ChoiceRow(title: S.adoptForAllPrayers.S, checked: appearance == .all) { appearance = .all }
                }
            }
            .listStyle(InsetGroupedListStyle())
            .navigationTitle(S.adoptSettings.S)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(S.cancel.S) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(S.ok.S) {
                        let newlyAll = (content == .all && current.content != .all)
                            || (appearance == .all && current.appearance != .all)
                        if newlyAll { confirmationShown = true } else { accept() }
                    }
                }
            }
            .alert(S.confirmAdoptForAllPrayers.S, isPresented: $confirmationShown) {
                Button(S.yes.S) { accept() }
                Button(S.cancel.S, role: .cancel) {}
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())

        if #available(iOS 16.0, *) {
            list.presentationDetents([.medium, .large])
        } else {
            list
        }
    }

    private func accept() {
        let choice = SharedSettingsChoice(content: content, appearance: appearance)
        accepted = choice == current ? nil : choice
        dismiss()
    }

    private struct SectionHeader: View {
        let title: String
        let subtitle: String
        var body: some View {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(subtitle).textCase(nil).font(.footnote)
            }
        }
    }

    private struct ChoiceRow: View {
        let title: String
        let checked: Bool
        let action: () -> Void
        @Environment(\.isEnabled) private var isEnabled
        var body: some View {
            Button(action: action) {
                HStack {
                    Text(title).foregroundColor(isEnabled ? .primary : .secondary)
                    Spacer()
                    if checked { Image(systemName: "checkmark").foregroundColor(.accentColor) }
                }
            }
        }
    }
}
