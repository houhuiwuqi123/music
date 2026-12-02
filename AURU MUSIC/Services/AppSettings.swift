import Combine
import Foundation
import UserNotifications

@MainActor
final class AppSettings: ObservableObject {
    enum Language: String, CaseIterable, Identifiable {
        case chinese = "zh"
        case english = "en"
        case arabic = "ar"

        var id: String { rawValue }
        var title: String {
            switch self {
            case .chinese: return "中文"
            case .english: return "English"
            case .arabic: return "العربية"
            }
        }
        var isRightToLeft: Bool { self == .arabic }
        var locale: Locale {
            switch self {
            case .chinese: return Locale(identifier: "zh-Hans")
            case .english: return Locale(identifier: "en")
            case .arabic: return Locale(identifier: "ar")
            }
        }
    }

    @Published var language: Language {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: L10n.languageKey) }
    }
    @Published var notificationsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(notificationsEnabled, forKey: "notifications-enabled")
            if notificationsEnabled { requestNotificationPermission() }
        }
    }
    @Published var showsNotificationSettingsPrompt = false

    init() {
        language = L10n.language
        notificationsEnabled = UserDefaults.standard.bool(forKey: "notifications-enabled")
        refreshNotificationAuthorization()
    }

    func text(_ key: String) -> String { L10n.text(key, language) }

    func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: L10n.text(key, language), arguments: arguments)
    }

    func refreshNotificationAuthorization() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] notificationSettings in
            guard notificationSettings.authorizationStatus == .denied else { return }
            Task { @MainActor [weak self] in self?.notificationsEnabled = false }
        }
    }

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] notificationSettings in
            switch notificationSettings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                break
            case .notDetermined:
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
                    guard !granted else { return }
                    Task { @MainActor [weak self] in self?.notificationsEnabled = false }
                }
            case .denied:
                Task { @MainActor [weak self] in
                    self?.notificationsEnabled = false
                    self?.showsNotificationSettingsPrompt = true
                }
            @unknown default:
                Task { @MainActor [weak self] in self?.notificationsEnabled = false }
            }
        }
    }

    func notifyImportCompleted(count: Int) {
        guard notificationsEnabled, count > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = text("importComplete")
        content.body = "\(count) \(text("itemsImported"))"
        content.sound = .default
        let request = UNNotificationRequest(identifier: "import-\(UUID().uuidString)", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
