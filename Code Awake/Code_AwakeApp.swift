//
//  Code_AwakeApp.swift
//  Code Awake
//
//  Created by Artem Svitelskyi on 15.05.2026.
//

import SwiftUI
import AppKit
import Sparkle

@main
struct Code_AwakeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var awakeController = AwakeController()
    @StateObject private var launchAtLoginController = LaunchAtLoginController()
    private let menuBarSymbolPointSize: CGFloat = 14
    private let updaterController: SPUStandardUpdaterController

    init() {
        let controller = SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
        controller.updater.automaticallyChecksForUpdates = true
        controller.updater.updateCheckInterval = 60 * 60 * 6
        updaterController = controller

        if !RuntimeEnvironment.isRunningTests() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                Self.checkForUpdatesOnLaunch(controller.updater)
            }
        }
    }

    var body: some Scene {
        MenuBarExtra {
            CodeAwakeMenuPanel(
                awakeController: awakeController,
                launchAtLoginController: launchAtLoginController,
                updateAction: checkForUpdatesManually,
                lockScreenAction: lockScreenNow,
                donateAction: openDonatePage,
                moreAppsAction: openProjectsPage,
                quitAction: {
                    awakeController.shutdown()
                    NSApp.terminate(nil)
                }
            )
        } label: {
            Image(nsImage: Self.makeStatusBarIcon(
                enabled: awakeController.isEnabled,
                size: menuBarSymbolPointSize
            ))
            .resizable()
            .frame(width: menuBarSymbolPointSize, height: menuBarSymbolPointSize)
        }
        .menuBarExtraStyle(.window)
        .commands {
            CommandGroup(replacing: .appInfo) { }
            CommandGroup(replacing: .newItem) { }
        }
    }

    private static func checkForUpdatesOnLaunch(_ updater: SPUUpdater) {
        updater.checkForUpdatesInBackground()
    }

    private func checkForUpdatesManually() {
        updaterController.checkForUpdates(nil)
    }

    private var menuTitle: String {
        "Keep Mac Awake"
    }

    private static func makeStatusBarIcon(enabled: Bool, size: CGFloat) -> NSImage {
        let symbolName = enabled ? "cup.and.saucer.fill" : "cup.and.saucer"
        let configuration = NSImage.SymbolConfiguration(pointSize: size, weight: .semibold)
        let icon = NSImage(
            systemSymbolName: symbolName,
            accessibilityDescription: "Keep Mac Awake"
        )?.withSymbolConfiguration(configuration) ?? NSImage(
            systemSymbolName: symbolName,
            accessibilityDescription: "Keep Mac Awake"
        ) ?? NSImage()

        icon.size = CGSize(width: size, height: size)
        icon.isTemplate = true
        return icon
    }

    private func openDonatePage() {
        guard let url = URL(string: "https://www.paypal.com/donate/?hosted_button_id=FF9ZWWCQR6X2W") else {
            return
        }

        NSWorkspace.shared.open(url)
    }

    private func openProjectsPage() {
        guard let url = URL(string: "https://artsvit.com/projects.html") else {
            return
        }

        NSWorkspace.shared.open(url)
    }

    private func lockScreenNow() {
        launchSystemTool("/usr/bin/open", arguments: ["-a", "ScreenSaverEngine"])
        launchSystemTool(
            "/System/Library/CoreServices/Menu Extras/User.menu/Contents/Resources/CGSession",
            arguments: ["-suspend"]
        )
    }

    private func launchSystemTool(_ path: String, arguments: [String]) {
        guard FileManager.default.isExecutableFile(atPath: path) else {
            return
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments

        try? process.run()
    }
}

private struct CodeAwakeMenuPanel: View {
    @ObservedObject var awakeController: AwakeController
    @ObservedObject var launchAtLoginController: LaunchAtLoginController
    @State private var lidConditions = ClosedLidConditions()
    @State private var updateIconRotation = 0.0

    let updateAction: () -> Void
    let lockScreenAction: () -> Void
    let donateAction: () -> Void
    let moreAppsAction: () -> Void
    let quitAction: () -> Void

    var body: some View {
        VStack(spacing: 7) {
            MenuToggleRow(
                isEnabled: awakeController.keepAwakeEnabled,
                title: "Keep Mac Awake",
                icon: awakeController.keepAwakeEnabled ? "cup.and.saucer.fill" : "cup.and.saucer",
                selectedDimDelayMinutes: awakeController.displayDimDelayMinutes,
                dimDelayOptions: AwakeController.displayDimDelayOptions,
                isDimDelayActive: awakeController.displayDimDelayMinutes > 0,
                isDimDelayAvailable: awakeController.keepAwakeEnabled,
                dimDelayAction: { selectedMinutes in
                    awakeController.setDisplayDimDelayMinutes(selectedMinutes)
                },
                tooltip: "Keep your Mac awake while this switch is on.",
                action: { awakeController.setKeepAwakeEnabled(!awakeController.keepAwakeEnabled) }
            )

            if let errorMessage = awakeController.errorMessage {
                MenuWarningBanner(errorMessage)
            }

            MenuLockSleepRow(
                isEnabled: awakeController.allowLockAndSleepEnabled,
                toggleAction: {
                    awakeController.setAllowLockAndSleepEnabled(!awakeController.allowLockAndSleepEnabled)
                },
                tooltip: "Allow macOS to lock the screen or sleep while Code Awake is active.",
                lockAction: lockScreenAction
            )

            MenuToggleRow(
                isEnabled: awakeController.allowClosedLidEnabled,
                title: "Allow Closed Lid",
                icon: "laptopcomputer",
                usesClosedLidIcon: true,
                tooltip: lidConditions.tooltip,
                action: {
                    awakeController.setAllowClosedLidEnabled(!awakeController.allowClosedLidEnabled)
                }
            )
            .task {
                while !Task.isCancelled {
                    lidConditions = .current()
                    do {
                        try await Task.sleep(for: .seconds(5))
                    } catch {
                        return
                    }
                }
            }
            .onHover { hovering in
                if hovering { lidConditions = .current() }
            }

            MenuTimerRow(
                title: "Auto Turn Off",
                icon: "timer",
                isKeepAwakeEnabled: awakeController.keepAwakeEnabled,
                selectedMinutes: awakeController.keepAwakeOffTimerMinutes,
                remainingSeconds: awakeController.keepAwakeRemainingSeconds,
                options: AwakeController.offTimerOptions,
                tooltip: "Choose when Code Awake should automatically turn off.",
                action: { selectedMinutes in
                    awakeController.setKeepAwakeOffTimerMinutes(selectedMinutes)
                }
            )

            Divider()
                .overlay(.white.opacity(0.10))

            MenuToggleRow(
                isEnabled: launchAtLoginController.isEnabled,
                title: "Launch at Login",
                icon: "arrow.up.forward.app",
                iconScale: 1.16,
                tooltip: "Start Code Awake automatically when you sign in.",
                action: { launchAtLoginController.setEnabled(!launchAtLoginController.isEnabled) }
            )

            if let errorMessage = launchAtLoginController.errorMessage {
                MenuErrorText(errorMessage)
            }

            MenuActionRow(
                title: "Check for Updates",
                icon: "arrow.triangle.2.circlepath",
                iconRotation: updateIconRotation,
                trailingText: appVersionLabel,
                tooltip: "Check now for a newer version of Code Awake.",
                action: checkForUpdates
            )
            MenuActionRow(
                title: "Buy Me a Coffee",
                hoverTitle: "Donate with PayPal",
                icon: "cup.and.heat.waves",
                tooltip: "Help keep Code Awake free and thoughtfully maintained.",
                action: donateAction
            )
            MenuActionRow(
                title: "More Apps",
                icon: "square.grid.2x2",
                tooltip: "Explore more projects by Artem Svitelskyi.",
                action: moreAppsAction
            )
            MenuActionRow(
                title: "Quit Code Awake",
                icon: "power",
                trailingText: "⌘Q",
                tooltip: "Quit Code Awake and stop keeping your Mac awake.",
                action: quitAction
            )
        }
        .padding(9)
        .frame(width: 302)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.08, green: 0.08, blue: 0.08),
                    Color(red: 0.13, green: 0.09, blue: 0.13)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    private func checkForUpdates() {
        withAnimation(.linear(duration: 0.7)) {
            updateIconRotation += 360
        }

        updateAction()
    }

    private var appVersionLabel: String {
        guard let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
              !version.isEmpty
        else {
            return ""
        }

        return "v\(version)"
    }
}

private struct MenuToggleRow: View {
    let isEnabled: Bool
    let title: String
    let icon: String
    var iconScale = 1.0
    var usesClosedLidIcon = false
    var selectedDimDelayMinutes: Int?
    var dimDelayOptions: [Int] = []
    var isDimDelayActive = false
    var isDimDelayAvailable = true
    var dimDelayAction: ((Int) -> Void)?
    var tooltip: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: 9) {
            Button(action: action) {
                HStack(spacing: 9) {
                    Group {
                        if usesClosedLidIcon {
                            ClosedLidMacBookIcon(isClosed: isEnabled, color: iconColor)
                        } else {
                            Image(systemName: icon)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(iconColor)
                                .scaleEffect(iconScale)
                                .frame(width: 24)
                        }
                    }

                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)

                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)
            .help(tooltip)

            if isDimDelayAvailable, let selectedDimDelayMinutes, let dimDelayAction {
                MenuDimDelayButton(
                    selectedMinutes: selectedDimDelayMinutes,
                    options: dimDelayOptions,
                    isActive: isDimDelayActive,
                    isAvailable: isDimDelayAvailable,
                    action: dimDelayAction
                )
            }

            Button(action: action) {
                AwakeSwitch(isEnabled: isEnabled)
            }
            .buttonStyle(.plain)
            .help(usesClosedLidIcon ? tooltip : "Turn \(title) \(isEnabled ? "off" : "on").")
        }
        .padding(.horizontal, 9)
        .frame(height: 36)
        .contentShape(Rectangle())
    }

    private var iconColor: Color {
        isEnabled ? Color(red: 1.0, green: 0.62, blue: 0.52) : .white.opacity(0.70)
    }
}

private struct ClosedLidMacBookIcon: View {
    let isClosed: Bool
    let color: Color

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 1.2, style: .continuous)
                .fill(color)
                .frame(width: 20, height: 2.2)
                .offset(y: 6)

            RoundedRectangle(cornerRadius: 1.4, style: .continuous)
                .stroke(color, lineWidth: 1.4)
                .frame(width: 18.6, height: 2.5)
                .scaleEffect(y: isClosed ? 1 : 0.2, anchor: .bottom)
                .offset(y: 3.5)
                .opacity(isClosed ? 1 : 0)

            RoundedRectangle(cornerRadius: 1.7, style: .continuous)
                .stroke(color, lineWidth: 1.7)
                .frame(width: 14, height: 11)
                .scaleEffect(
                    x: isClosed ? 1.28 : 1,
                    y: isClosed ? 0.01 : 1,
                    anchor: .bottom
                )
                .offset(y: isClosed ? 6 : -2)
                .opacity(isClosed ? 0 : 1)
        }
        .frame(width: 24, height: 20)
        .animation(.spring(response: 0.42, dampingFraction: 0.72), value: isClosed)
        .accessibilityLabel(isClosed ? "Closed MacBook" : "Open MacBook")
    }
}

private struct MenuLockSleepRow: View {
    let isEnabled: Bool
    let toggleAction: () -> Void
    let tooltip: String
    let lockAction: () -> Void

    var body: some View {
        HStack(spacing: 9) {
            Button(action: toggleAction) {
                HStack(spacing: 9) {
                    Image(systemName: "lock")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(iconColor)
                        .frame(width: 24)

                    Text("Allow Lock & Sleep")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)

                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)
            .help(tooltip)

            if isEnabled {
                Button(action: lockAction) {
                    Image(systemName: "lock")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white.opacity(0.92))
                        .frame(width: 24, height: 24)
                        .background(.white.opacity(0.12))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Lock your screen now.")
                .transition(.scale.combined(with: .opacity))
            }

            Button(action: toggleAction) {
                AwakeSwitch(isEnabled: isEnabled)
            }
            .buttonStyle(.plain)
            .help("Turn Allow Lock & Sleep \(isEnabled ? "off" : "on").")
        }
        .padding(.horizontal, 9)
        .frame(height: 36)
        .animation(.easeOut(duration: 0.16), value: isEnabled)
    }

    private var iconColor: Color {
        isEnabled ? Color(red: 1.0, green: 0.62, blue: 0.52) : .white.opacity(0.70)
    }
}

private struct MenuDimDelayButton: View {
    let selectedMinutes: Int
    let options: [Int]
    let isActive: Bool
    let isAvailable: Bool
    let action: (Int) -> Void

    var body: some View {
        Menu {
            Picker("Built-in display dim timer", selection: selection) {
                ForEach(options, id: \.self) { minutes in
                    Text(DisplayDimDelayFormatter.optionLabel(for: minutes))
                        .tag(minutes)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Image(systemName: "timer")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(iconColor)
                .frame(width: 24, height: 24)
                .background(.white.opacity(0.12))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .menuStyle(.button)
        .disabled(!isAvailable)
        .opacity(isAvailable ? 1 : 0.42)
        .help("Choose when to dim the built-in display while keeping your Mac awake.")
    }

    private var iconColor: Color {
        isActive ? Color(red: 1.0, green: 0.62, blue: 0.52) : .white.opacity(0.72)
    }

    private var selection: Binding<Int> {
        Binding(
            get: { selectedMinutes },
            set: action
        )
    }
}

private struct AwakeSwitch: View {
    let isEnabled: Bool
    @State private var isHovered = false

    private let switchAnimation = Animation.spring(
        response: 0.28,
        dampingFraction: 0.78,
        blendDuration: 0.08
    )

    var body: some View {
        ZStack {
            Capsule()
                .fill(Color.secondary.opacity(0.18))

            Capsule()
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.84, green: 0.49, blue: 0.92),
                            Color(red: 0.98, green: 0.78, blue: 0.58)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .opacity(isEnabled ? 1 : 0)

            HStack {
                if isEnabled {
                    Spacer(minLength: 0)
                }

                Circle()
                    .fill(.white)
                    .frame(width: 14, height: 14)
                    .scaleEffect(isHovered ? 1.06 : 1)
                    .shadow(color: .black.opacity(isEnabled ? 0.22 : 0.16), radius: isEnabled ? 3 : 2, x: 0, y: 1)

                if !isEnabled {
                    Spacer(minLength: 0)
                }
            }
            .padding(3)
        }
        .frame(width: 36, height: 20)
        .scaleEffect(isHovered ? 1.015 : 1)
        .contentShape(Capsule())
        .animation(switchAnimation, value: isEnabled)
        .animation(.easeOut(duration: 0.14), value: isHovered)
        .onHover { isHovered = $0 }
    }
}

private struct MenuActionRow: View {
    let title: String
    var hoverTitle: String?
    let icon: String
    var iconRotation = 0.0
    var trailingText = ""
    let tooltip: String
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.70))
                    .rotationEffect(.degrees(iconRotation))
                    .frame(width: 24)

                Text(isHovered ? hoverTitle ?? title : title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .animation(.easeOut(duration: 0.12), value: isHovered)

                Spacer()

                if !trailingText.isEmpty {
                    Text(trailingText)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.56))
                        .monospacedDigit()
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 9)
            .frame(height: 31)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(tooltip)
    }
}

private struct MenuTimerRow: View {
    let title: String
    let icon: String
    let isKeepAwakeEnabled: Bool
    let selectedMinutes: Int
    let remainingSeconds: Int
    let options: [Int]
    let tooltip: String
    let action: (Int) -> Void
    @State private var isTimerMenuExpanded = false

    private var hasActiveTimer: Bool {
        selectedMinutes > 0
    }

    var body: some View {
        Menu {
            Picker("Auto Turn Off", selection: selection) {
                if !options.contains(selectedMinutes) {
                    Text("Extended — \(optionLabel(for: selectedMinutes))")
                        .tag(selectedMinutes)
                }

                ForEach(options, id: \.self) { minutes in
                    Text(optionLabel(for: minutes))
                        .tag(minutes)
                }
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(hasActiveTimer ? Color(red: 1.0, green: 0.62, blue: 0.52) : .white.opacity(0.72))
                    .frame(width: 24)

                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)

                Spacer(minLength: 12)

                Text(statusLabel)
                    .font(.system(size: 13, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.86))
                    .lineLimit(1)

                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white.opacity(0.60))
                    .rotationEffect(.degrees(isTimerMenuExpanded ? 180 : 0))
                    .animation(.easeInOut(duration: 0.16), value: isTimerMenuExpanded)
            }
            .padding(.horizontal, 9)
            .frame(height: 32)
        }
        .buttonStyle(.plain)
        .menuStyle(.button)
        .fixedSize(horizontal: false, vertical: true)
        .background(TimerMenuOpenStateTracker(isExpanded: $isTimerMenuExpanded))
        .help(tooltip)
    }

    private var statusLabel: String {
        guard isKeepAwakeEnabled, remainingSeconds > 0 else {
            return shortLabel(for: selectedMinutes)
        }

        return countdownLabel(for: remainingSeconds)
    }

    private func optionLabel(for minutes: Int) -> String {
        AutoTurnOffFormatter.optionLabel(for: minutes)
    }

    private func shortLabel(for minutes: Int) -> String {
        AutoTurnOffFormatter.shortLabel(for: minutes)
    }

    private func countdownLabel(for seconds: Int) -> String {
        AutoTurnOffFormatter.countdownLabel(for: seconds)
    }

    private var selection: Binding<Int> {
        Binding(
            get: { selectedMinutes },
            set: action
        )
    }

}

private struct TimerMenuOpenStateTracker: NSViewRepresentable {
    @Binding var isExpanded: Bool

    func makeNSView(context: Context) -> NSView {
        NSView(frame: .zero)
    }

    func updateNSView(_ view: NSView, context: Context) {
        context.coordinator.isExpanded = $isExpanded
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(isExpanded: $isExpanded)
    }

    final class Coordinator {
        var isExpanded: Binding<Bool>
        private weak var activeMenu: NSMenu?
        private var beginObserver: NSObjectProtocol?
        private var endObserver: NSObjectProtocol?

        init(isExpanded: Binding<Bool>) {
            self.isExpanded = isExpanded

            beginObserver = NotificationCenter.default.addObserver(
                forName: NSMenu.didBeginTrackingNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self,
                      let menu = notification.object as? NSMenu,
                      Self.isAutoTurnOffMenu(menu)
                else {
                    return
                }

                self.activeMenu = menu
                self.isExpanded.wrappedValue = true
            }

            endObserver = NotificationCenter.default.addObserver(
                forName: NSMenu.didEndTrackingNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self,
                      let menu = notification.object as? NSMenu,
                      menu === self.activeMenu
                else {
                    return
                }

                self.activeMenu = nil
                self.isExpanded.wrappedValue = false
            }
        }

        deinit {
            if let beginObserver {
                NotificationCenter.default.removeObserver(beginObserver)
            }
            if let endObserver {
                NotificationCenter.default.removeObserver(endObserver)
            }
        }

        private static func isAutoTurnOffMenu(_ menu: NSMenu) -> Bool {
            let titles = Set(menu.items.map(\.title))
            return titles.contains("Infinity") && titles.contains("After 30 min")
        }
    }
}

private struct MenuErrorText: View {
    let message: String

    init(_ message: String) {
        self.message = message
    }

    var body: some View {
        Text(message)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(Color(red: 1.0, green: 0.65, blue: 0.56))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 9)
    }
}

private struct MenuWarningBanner: View {
    let message: String

    init(_ message: String) {
        self.message = message
    }

    var body: some View {
        HStack(alignment: .center, spacing: 7) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color(red: 1.0, green: 0.62, blue: 0.52))
                .symbolRenderingMode(.hierarchical)
                .frame(width: 22)

            Text(message)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.92))
                .lineLimit(1)
                .minimumScaleFactor(0.86)
        }
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .padding(.horizontal, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(red: 1.0, green: 0.62, blue: 0.52).opacity(0.14))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color(red: 1.0, green: 0.62, blue: 0.52).opacity(0.26), lineWidth: 1)
        )
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let hasCompletedWelcomeKey = "hasCompletedWelcome"
    private var welcomeWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !RuntimeEnvironment.isRunningTests() else {
            return
        }

        guard !UserDefaults.standard.bool(forKey: hasCompletedWelcomeKey) else {
            return
        }

        showWelcomeWindow()
    }

    private func showWelcomeWindow() {
        let welcomeView = WelcomeView { [weak self] in
            UserDefaults.standard.set(true, forKey: self?.hasCompletedWelcomeKey ?? "hasCompletedWelcome")
            self?.welcomeWindow?.close()
            self?.welcomeWindow = nil
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1040, height: 640),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        window.center()
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = true
        window.title = "Welcome to Code Awake"
        window.titlebarAppearsTransparent = true
        window.backgroundColor = NSColor(red: 0.07, green: 0.07, blue: 0.07, alpha: 1.0)

        let hostingView = NSHostingView(rootView: welcomeView.frame(maxWidth: .infinity, maxHeight: .infinity))
        hostingView.frame = NSRect(x: 0, y: 0, width: 1040, height: 640)
        hostingView.autoresizingMask = [.width, .height]
        window.contentView = hostingView
        window.makeKeyAndOrderFront(nil)

        welcomeWindow = window
        NSApp.activate(ignoringOtherApps: true)
    }
}
