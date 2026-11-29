import SwiftUI
import AppKit
import UserNotifications

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        UNUserNotificationCenter.current().delegate = self
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}

@main
struct RoryCalhounApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage("isEnabled") private var isEnabled = false
    @AppStorage("standsToday") private var standsToday = 0

    var body: some Scene {
        MenuBarExtra {
            PopoverView(isEnabled: $isEnabled, standsToday: $standsToday)
        } label: {
            HStack(spacing: 4) {
                menuBarIcon
                if standsToday > 0 {
                    Text("\(standsToday)")
                }
            }
        }
        .menuBarExtraStyle(.window)
    }

    @ViewBuilder
    private var menuBarIcon: some View {
        let assetName = isEnabled ? "roryStanding" : "rorySitting"
        if let resized = resizedMenuBarImage(named: assetName, targetHeight: 18) {
            Image(nsImage: resized)
                .renderingMode(.original)
        } else {
            Image(systemName: isEnabled ? "dog.fill" : "pawprint.fill")
        }
    }

    private func resizedMenuBarImage(named name: String, targetHeight: CGFloat) -> NSImage? {
        guard let original = NSImage(named: name), original.size.height > 0 else {
            return nil
        }
        let aspectRatio = original.size.width / original.size.height
        let newSize = NSSize(width: max(12, targetHeight * aspectRatio), height: targetHeight)
        let resized = NSImage(size: newSize)
        resized.lockFocus()
        original.draw(
            in: NSRect(origin: .zero, size: newSize),
            from: NSRect(origin: .zero, size: original.size),
            operation: .copy,
            fraction: 1.0
        )
        resized.unlockFocus()
        resized.isTemplate = false
        return resized
    }
}

struct PopoverView: View {
    @Binding var isEnabled: Bool
    @Binding var standsToday: Int

    @AppStorage("intervalMinutes") private var intervalMinutes = 45
    @AppStorage("lastStandDate") private var lastStandDate = ""

    @State private var permissionDenied = false
    @State private var statusMessage = "Sitting like a common house pet."

    private let intervals = [30, 45, 60, 90]

    private let burnsQuotes = [
        "Look at him standing there on his hind legs, like a little Rory Calhoun!",
        "You know, the person who's always standing and walking! Stand up!",
        "Smithers, release the hounds... and tell this user to stretch their legs!",
        "Excellent. Now rise to your hind legs before your posture resembles mine.",
        "I haven't seen posture that slumped since the Panic of 1893. Up you go!",
        "A-hoo! Up on your hind legs! Show me that Rory Calhoun spirit!",
        "Stop slouching like Homer Simpson in Sector 7G. Time for a walk."
    ]

    var body: some View {
        VStack(spacing: 16) {
            // Header
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color.yellow.opacity(0.25))
                        .frame(width: 48, height: 48)

                    let assetName = isEnabled ? "roryStanding" : "rorySitting"
                    if let nsImage = NSImage(named: assetName) {
                        Image(nsImage: nsImage)
                            .renderingMode(.original)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 36, height: 36)
                    } else {
                        Image(systemName: isEnabled ? "dog.fill" : "pawprint.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(isEnabled ? .orange : .secondary)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Rory Calhoun")
                        .font(.headline)
                    Text(statusMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            Divider()

            // Daily Counter
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("HIND-LEG STANDS")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                    Text("\(standsToday)")
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                }

                Spacer()

                Button {
                    recordStand()
                } label: {
                    Label("I Stood Up!", systemImage: "checkmark.circle.fill")
                        .font(.subheadline.bold())
                }
                .buttonStyle(.borderedProminent)
                .tint(.yellow)
                .foregroundStyle(.black)
            }
            .padding(12)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))

            // Controls
            VStack(spacing: 10) {
                Toggle(isOn: $isEnabled) {
                    Label("Stand Reminders", systemImage: "bell.badge.fill")
                        .font(.subheadline.weight(.medium))
                }
                .toggleStyle(.switch)
                .tint(.orange)
                .onChange(of: isEnabled) { _, newValue in
                    if newValue {
                        enableReminders()
                    } else {
                        disableReminders()
                    }
                }

                HStack {
                    Text("Remind every")
                        .font(.subheadline)
                    Spacer()
                    Picker("", selection: $intervalMinutes) {
                        ForEach(intervals, id: \.self) { mins in
                            Text("\(mins) min").tag(mins)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 95)
                    .onChange(of: intervalMinutes) { _, _ in
                        if isEnabled {
                            scheduleNotificationQueue()
                        }
                    }
                }
            }

            if permissionDenied {
                Text("Notifications are blocked. Enable RoryCalhoun in System Settings > Notifications.")
                    .font(.caption2)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }

            Divider()

            // Footer Actions
            HStack {
                Button("Test (5s)") {
                    sendTestNotification()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer()

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(width: 330)
        .onAppear {
            resetCounterIfNewDay()
            if isEnabled {
                statusMessage = "\"Look at him standing there on his hind legs!\""
            }
        }
    }

    // MARK: - Notification Logic

    private func enableReminders() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
            DispatchQueue.main.async {
                if granted {
                    permissionDenied = false
                    statusMessage = "\"Look at him standing there on his hind legs!\""
                    scheduleNotificationQueue()
                } else {
                    permissionDenied = true
                    isEnabled = false
                }
            }
        }
    }

    private func disableReminders() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        statusMessage = "Sitting like a common house pet."
    }

    private func scheduleNotificationQueue() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()

        for index in 1...16 {
            let content = UNMutableNotificationContent()
            content.title = "Rory Calhoun Alert"
            content.body = burnsQuotes.randomElement() ?? burnsQuotes[0]
            content.sound = .default

            let trigger = UNTimeIntervalNotificationTrigger(
                timeInterval: TimeInterval(intervalMinutes * 60 * index),
                repeats: false
            )

            let request = UNNotificationRequest(
                identifier: "rory_calhoun_\(index)",
                content: content,
                trigger: trigger
            )
            center.add(request)
        }
    }

    private func sendTestNotification() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else {
                DispatchQueue.main.async { permissionDenied = true }
                return
            }
            let content = UNMutableNotificationContent()
            content.title = "Rory Calhoun Alert"
            content.body = "Look at him standing there on his hind legs, like a little Rory Calhoun!"
            content.sound = .default

            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
            let request = UNNotificationRequest(identifier: "rory_test", content: content, trigger: trigger)
            UNUserNotificationCenter.current().add(request)
        }
    }

    private func recordStand() {
        resetCounterIfNewDay()
        standsToday += 1
        statusMessage = "Excellent! You're practically walking now."
        if isEnabled {
            scheduleNotificationQueue()
        }
    }

    private func resetCounterIfNewDay() {
        let today = DateFormatter.localizedString(from: Date(), dateStyle: .short, timeStyle: .none)
        if lastStandDate != today {
            standsToday = 0
            lastStandDate = today
        }
    }
}
