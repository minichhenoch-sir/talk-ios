//
// SPDX-FileCopyrightText: 2026 Nextcloud GmbH and Nextcloud contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//

import Foundation

extension Notification.Name {
    static let OtherAccountsUnreadDidChange = Notification.Name(rawValue: "OtherAccountsUnreadDidChange")
}

enum OtherAccountsUnread {

    static let checkInterval: TimeInterval = 60

    /// The number of conversations with unread messages, leaving out archived and muted ones.
    static func unreadConversations(in rooms: [[String: Any]]) -> Int {
        return rooms.filter { room in
            let unreadMessages = (room["unreadMessages"] as? NSNumber)?.intValue ?? 0
            let isArchived = (room["isArchived"] as? NSNumber)?.boolValue ?? false
            let notificationLevel = (room["notificationLevel"] as? NSNumber)?.intValue ?? NCRoomNotificationLevel.default.rawValue

            return unreadMessages > 0 && !isArchived && notificationLevel != NCRoomNotificationLevel.never.rawValue
        }.count
    }

    static func isDue(lastCheck: Date?, now: Date) -> Bool {
        guard let lastCheck else { return true }
        return now.timeIntervalSince(lastCheck) >= checkInterval
    }
}

/// Counts the unread conversations of the inactive accounts while the conversation list is visible.
final class OtherAccountsUnreadMonitor {

    static let shared = OtherAccountsUnreadMonitor()

    private var unreadConversations: [String: Int] = [:]
    private var lastChecks: [String: Date] = [:]
    private var timer: Timer?

    init() {
        NotificationCenter.default.addObserver(self, selector: #selector(activeAccountDidChange), name: .NCSettingsControllerDidChangeActiveAccount, object: nil)
    }

    /// The account that was active until now has no count yet, so all accounts are asked again.
    @objc private func activeAccountDidChange() {
        DispatchQueue.main.async {
            self.lastChecks.removeAll()

            if self.timer != nil {
                self.refresh()
            }
        }
    }

    func start() {
        guard timer == nil else { return }

        refresh()

        let timer = Timer(timeInterval: OtherAccountsUnread.checkInterval, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func unreadConversations(forAccountId accountId: String) -> Int {
        return unreadConversations[accountId] ?? 0
    }

    /// Asks every inactive account for its conversations, each one on its own so that a slow server does not hold up the others.
    func refresh() {
        let inactiveAccounts = NCDatabaseManager.sharedInstance().inactiveAccounts()
        let inactiveAccountIds = Set(inactiveAccounts.map(\.accountId))

        // The active account and removed accounts are not counted
        let removedIds = unreadConversations.keys.filter { !inactiveAccountIds.contains($0) }
        if !removedIds.isEmpty {
            removedIds.forEach {
                unreadConversations.removeValue(forKey: $0)
                lastChecks.removeValue(forKey: $0)
            }
            NotificationCenter.default.post(name: .OtherAccountsUnreadDidChange, object: self)
        }

        let now = Date()

        for account in inactiveAccounts where OtherAccountsUnread.isDue(lastCheck: lastChecks[account.accountId], now: now) {
            let accountId = account.accountId
            lastChecks[accountId] = now

            NCAPIController.sharedInstance().getRooms(forAccount: account, updateStatus: false, modifiedSince: 0) { [weak self] rooms, error in
                guard let rooms, error == nil else { return }

                let count = OtherAccountsUnread.unreadConversations(in: rooms)

                DispatchQueue.main.async {
                    guard let self,
                          NCDatabaseManager.sharedInstance().inactiveAccounts().contains(where: { $0.accountId == accountId }),
                          self.unreadConversations[accountId] != count
                    else { return }

                    self.unreadConversations[accountId] = count
                    NotificationCenter.default.post(name: .OtherAccountsUnreadDidChange, object: self)
                }
            }
        }
    }
}
