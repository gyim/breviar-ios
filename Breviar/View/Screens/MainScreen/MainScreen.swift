//
//  MainScreen.swift
//  Breviar
//
//  Created by Akos Gyimesi on 2021. 03. 06..
//

import SwiftUI

struct MainScreen: View {
    @EnvironmentObject var model: BreviarModel
    @EnvironmentObject var sharing: SharedPrayerModel
    @State var datePickerShown = false
    @State var activePrayerType: PrayerType? = nil
    
    func getTitle(day: Day) -> String {
        let today = Day(fromDate: Date())
        let dayDiff = abs(today.daysSinceEpoch - day.daysSinceEpoch)
        
        if dayDiff < 3 && !ScreenshotMode.isActive {
            let fmt = currentLiturgicalLanguage.dateFormatter(format: "EEEE")
            let dayName = fmt.string(from: day.date).capitalized
            
            if dayDiff == 0 {
                return "\(dayName) (\(S.today.S))"
            } else {
                return dayName
            }
        } else {
            if currentLiturgicalLanguage == .latin {
                // Use custom Latin date formatter
                let fmt = currentLiturgicalLanguage.dateFormatter(format: "d MMMM yyyy")
                return fmt.string(from: day.date)
            } else {
                let fmt = DateFormatter()
                fmt.locale = currentLiturgicalLanguage.locale
                fmt.dateStyle = .long
                return fmt.string(from: day.date)
            }
        }
    }
    
    var body: some View {
        let today = Day(fromDate: Date())
        NavigationView{
            MainScreenContent(activePrayerType: $activePrayerType)
                .background(LargeTitleLoopGuard())
                .navigationTitle(getTitle(day: model.day))
                .navigationBarItems(
                    leading: Button(
                        action: {
                            withAnimation {
                                datePickerShown = true
                            }
                        },
                        label: {Label("", systemImage: "calendar")})
                )
                .toolbar {
                    HStack(spacing: 0){
                        // Network status
                        NetworkStatusIndicator(status: model.networkStatus, onRetryOnline: {
                            model.retryOnline()
                        })

                        // Today button
                        TodayButton(today: today)

                        // Left button
                        Button(
                            action: {
                                withAnimation {
                                    model.loadDay(model.day.dayByAdding(days: -1))
                                }
                            },
                            label: {Label(S.previousDay.S,systemImage: "chevron.left")})
                        
                        Spacer(minLength: 28).fixedSize()

                        // Right button
                        Button(
                            action: {
                                withAnimation {
                                    model.loadDay(model.day.dayByAdding(days: 1))
                                }
                            },
                            label: {Label(S.nextDay.S, systemImage: "chevron.right")})
                    }
                }
                .sheet(isPresented: $datePickerShown) {
                    DatePicker() {
                        datePickerShown = false
                    }.environmentObject(model)
                }
                .onScreenshotAction { action in
                    if case .datePicker = action {
                        datePickerShown = true
                        ScreenshotMode.signalReadyAfterAnimation()
                    }
                }
                // Outside the day's list, so that reloading the day does not pop the shared prayer.
                .background(
                    NavigationLink(
                        destination: SharedPrayerScreen(),
                        isActive: $sharing.isActive,
                        label: { EmptyView() })
                    .hidden()
                )
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .modifier(WindowColorScheme(textOptions: sharing.isActive ? sharing.readerTextOptions : model.textOptions))
        .onReceive(NotificationCenter.default.publisher(for: SharedPrayerSession.willOpen)) { _ in
            datePickerShown = false
            activePrayerType = nil
        }
        .onReceive(model.$navigationTrigger) { trigger in
            if case .prayer(let targetPrayer) = trigger {
                // Reset any active navigation first
                activePrayerType = nil
                
                // Then set the new navigation after a brief delay
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    activePrayerType = targetPrayer.type
                    // Clear the trigger after navigation is set
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        model.navigationTrigger = nil
                    }
                }
            }
        }
    }
}

/// "Today" button for the main screen toolbar.
///
/// The button always stays in the view hierarchy and collapses its width to zero when the
/// current day is shown. Adding and removing it instead would change the identity of the
/// navigation bar items, which makes UIKit cross-fade the whole bar item group.
struct TodayButton: View {
    @EnvironmentObject var model: BreviarModel
    var today: Day
    @State private var expandedWidth: CGFloat? = nil

    private struct WidthKey: PreferenceKey {
        static var defaultValue: CGFloat = 0
        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
            value = max(value, nextValue())
        }
    }

    var body: some View {
        let expanded = (model.day != today)

        Button(
            action: {
                withAnimation {
                    model.loadDay(today)
                }
            },
            label: {Text(S.today.S)})
            .padding(.trailing)
            .fixedSize()
            .background(
                GeometryReader { geometry in
                    Color.clear.preference(key: WidthKey.self, value: geometry.size.width)
                }
            )
            .onPreferenceChange(WidthKey.self) { width in
                if width > 0 {
                    expandedWidth = width
                }
            }
            .frame(width: expanded ? expandedWidth : 0, alignment: .leading)
            .clipped()
            .disabled(!expanded)
            .accessibilityHidden(!expanded)
    }
}

struct MainScreenContent: View {
    @EnvironmentObject var model: BreviarModel
    @EnvironmentObject var sharing: SharedPrayerModel
    @Binding var activePrayerType: PrayerType?
    @State private var settingsActive = false
    @State private var aboutActive = false
    @State private var qrLink: IdentifiableURL? = nil
    
    var body: some View {
        LoadingView(value: model.dayState) { day in
            List{
                Section() {
                    ForEach(day.celebrations) { celebration in
                        CelebrationRow(celebration: celebration, checked: (model.selectedCelebration == celebration.id))
                            .onTapGesture {
                                withAnimation {
                                    model.selectedCelebration = celebration.id
                                }
                            }
                    }
                }

                if sharing.isAvailable {
                    Section(header: Text(S.prayers.S)) {
                        SharedPrayerRow(qrLink: $qrLink)
                    }
                    Section {
                        ForEach(model.getPrayersForSelectedCelebration()) { prayer in
                            PrayerLink(prayer: prayer, activePrayerType: $activePrayerType, qrLink: $qrLink)
                        }
                    }
                } else {
                    Section(header: Text(S.prayers.S)) {
                        ForEach(model.getPrayersForSelectedCelebration()) { prayer in
                            PrayerLink(prayer: prayer, activePrayerType: $activePrayerType, qrLink: $qrLink)
                        }
                    }
                }
                
                Section(
                    header: Text(S.settings.S),
                    footer: HStack{
                        Spacer()
                        NavigationLink(S.aboutBreviary.S, destination: AboutScreen(), isActive: $aboutActive)
                            .multilineTextAlignment(.center)
                        Spacer()
                    }
                ) {
                    NavigationLink(destination: SettingsScreen(), isActive: $settingsActive, label: { Label(S.settings.S, systemImage: "gearshape.fill") })
                }
            }
        }
        .id(model.day.id)
        .sheet(item: $qrLink) { link in PrayerShareSheet(url: link.url) }
        .onScreenshotAction { action in
            if case .settings = action {
                settingsActive = true
                ScreenshotMode.signalReadyAfterAnimation()
            }
        }
        .onAppear {
            // NOTE: due to a SwiftUI bug, this might be triggered even if we are on a different screen
            model.checkForLiturgicalDataReload()
            sharing.checkExpiry()
        }
        .onReceive(NotificationCenter.default.publisher(for: SharedPrayerSession.willOpen)) { _ in
            settingsActive = false
            aboutActive = false
            qrLink = nil
        }
    }
}

/// Works around a UIKit bug that freezes the app when returning to a screen with a collapsed
/// large title.
///
/// UIKit computes the space for the navigation bar from the scroll offset, and if the result is
/// exactly 0, it uses the full height of the bar instead. While returning, this expands and
/// collapses the large title in an endless layout loop. With the large title turned off, the full
/// height equals the collapsed height, so there is nothing to alternate between. This view turns
/// it off only if the list reaches that offset while returning, because restoring it is visible as
/// a slight flicker.
struct LargeTitleLoopGuard: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> GuardController { GuardController() }
    func updateUIViewController(_ controller: GuardController, context: Context) {}

    final class GuardController: UIViewController {
        private weak var modifiedItem: UINavigationItem?
        private var originalMode = UINavigationItem.LargeTitleDisplayMode.automatic
        private var offsetObservation: NSKeyValueObservation?
        private var topInset: CGFloat = 0
        private var pixel: CGFloat = 1

        override func loadView() {
            view = UIView()
            view.isUserInteractionEnabled = false
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            guard let window = view.window else { return }
            topInset = window.safeAreaInsets.top
            pixel = 1 / window.screen.scale
        }

        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            observeOffset()
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            observeOffset()
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            offsetObservation = nil
            guard let item = modifiedItem else { return }
            modifiedItem = nil
            if let scrollView = findScrollView(), isCritical(scrollView.contentOffset) {
                scrollView.contentOffset.y -= pixel
            }
            item.largeTitleDisplayMode = originalMode
        }

        /// The offset can also change while returning, because the height of the list changes.
        private func observeOffset() {
            guard topInset > 0, let scrollView = findScrollView() else { return }
            offsetObservation = scrollView.observe(\.contentOffset, options: .initial) { [weak self] scrollView, _ in
                self?.turnOffLargeTitleIfNeeded(scrollView)
            }
        }

        private func turnOffLargeTitleIfNeeded(_ scrollView: UIScrollView) {
            guard isCritical(scrollView.contentOffset), let item = screenController?.navigationItem,
                  item.largeTitleDisplayMode != .never else { return }
            if modifiedItem == nil {
                modifiedItem = item
                originalMode = item.largeTitleDisplayMode
            }
            item.largeTitleDisplayMode = .never
        }

        /// Whether the space for the navigation bar is 0 at this offset.
        private func isCritical(_ offset: CGPoint) -> Bool {
            abs(offset.y + topInset) < pixel / 2
        }

        /// The direct child of the navigation controller that contains this view.
        private var screenController: UIViewController? {
            var controller: UIViewController = self
            while let parent = controller.parent {
                if parent is UINavigationController { return controller }
                controller = parent
            }
            return nil
        }

        private func findScrollView() -> UIScrollView? {
            screenController.flatMap { Self.firstScrollView(in: $0.view) }
        }

        private static func firstScrollView(in view: UIView) -> UIScrollView? {
            if let scrollView = view as? UIScrollView { return scrollView }
            for subview in view.subviews {
                if let scrollView = firstScrollView(in: subview) { return scrollView }
            }
            return nil
        }
    }
}

/// Opens the most recently received shared prayer. Looks like the navigation rows around it.
struct SharedPrayerRow: View {
    @EnvironmentObject var sharing: SharedPrayerModel
    @Binding var qrLink: IdentifiableURL?

    var body: some View {
        Button(action: { sharing.isActive = true }) {
            HStack {
                Label(title: { Text(S.sharedPrayer.S).foregroundColor(.primary) },
                      icon: { Image(systemName: "qrcode").foregroundColor(.accentColor) })
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(Color(UIColor.tertiaryLabel))
            }
        }
        .modifier(PrayerRowMenu(qrLink: $qrLink, link: { $0(sharing.receivedURL) }, delete: { sharing.delete() }))
    }
}

struct CelebrationColorShape : Shape {
    var color: LiturgicalColor
    var width: CGFloat
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addRect(CGRect(x: rect.minX, y: rect.minY, width: width, height: rect.height))
        return path
    }
}

struct CelebrationColorView : View {
    var color: LiturgicalColor
    var width: CGFloat
    
    var body: some View {
        VStack(spacing: 0){
            CelebrationColorShape(color: color, width: width)
                .foregroundColor(uiLiturgicalColors[color.firstColor()])
            CelebrationColorShape(color: color, width: width)
                .foregroundColor(uiLiturgicalColors[color.secondColor()])
        }
    }
    
}

struct CelebrationRow : View {
    var celebration: Celebration
    var checked: Bool

    var body: some View {
        HStack{
            VStack{
                HStack{
                    if celebration.subtitle == "" {
                        Text(celebration.title).bold().padding(.vertical, 10)
                    } else {
                        Text(celebration.title).bold()
                    }
                    Spacer()
                }
                if celebration.subtitle != "" {
                    HStack{
                        Text(celebration.subtitle)
                            .font(.system(size: 14))
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                }
            }
            .padding(EdgeInsets(top: 0, leading: 15, bottom: 0, trailing: 0))
            .overlay(CelebrationColorView(color: celebration.liturgicalColor, width: 10))
            
            Image(systemName: "checkmark").resizable().frame(width: 20, height: 20)
                .foregroundColor(.accentColor)
                .padding(5)
                .opacity(checked ? 1 : 0)
        }
    }
}

struct PrayerLink: View {
    @EnvironmentObject var model: BreviarModel
    var prayer: Prayer
    @Binding var activePrayerType: PrayerType?
    @Binding var qrLink: IdentifiableURL?
    
    let prayerIcons: [PrayerType: String] = [
        .invitatory: "sparkles",
        .officeOfReadings: "text.book.closed",
        .morningPrayer: "sunrise",
        .midMorningPrayer: "sun.min",
        .midDayPrayer: "sun.max.fill",
        .midAfternoonPrayer: "sun.min.fill",
        .eveningPrayer: "sunset.fill",
        .compline: "moon.stars.fill",
    ]
    
    var body: some View {
        NavigationLink(
            destination: DayPrayerScreen(prayer: prayer),
            isActive: Binding(
                get: { activePrayerType == prayer.type },
                set: { newValue in
                    if newValue {
                        activePrayerType = prayer.type
                    } else if activePrayerType == prayer.type {
                        activePrayerType = nil
                    }
                }
            ),
            label: { Label(prayer.name, systemImage: prayerIcons[prayer.type]!) })
            .modifier(PrayerRowMenu(qrLink: $qrLink, link: { model.linkToShare(prayer, handler: $0) }))
    }
}

struct MainScreen_Previews: PreviewProvider {
    static var previews: some View {
        let model = BreviarModel.testModel()
        MainScreen().environmentObject(model).environmentObject(model.sharing)
    }
}
