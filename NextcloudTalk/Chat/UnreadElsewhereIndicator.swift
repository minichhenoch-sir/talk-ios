//
// SPDX-FileCopyrightText: 2026 Nextcloud GmbH and Nextcloud contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//

import UIKit

struct UnreadRoomInfo {
    let token: String
    let unreadMessages: Int
    let isArchived: Bool
    let isMuted: Bool
}

enum UnreadElsewhere {

    static let checkInterval: TimeInterval = 60

    /// The other conversations with unread messages, leaving out the open one and archived or muted ones.
    static func count(in rooms: [UnreadRoomInfo], excludingToken token: String) -> Int {
        return rooms.filter { $0.token != token && $0.unreadMessages > 0 && !$0.isArchived && !$0.isMuted }.count
    }

    static func label(for unreadConversations: Int) -> String? {
        guard unreadConversations > 0 else { return nil }
        return unreadConversations > 99 ? "99+" : "\(unreadConversations)"
    }
}

/// Shows next to the back button of a chat how many other conversations of the account have unread messages.
final class UnreadElsewhereIndicator: NSObject {

    private weak var viewController: UIViewController?
    private let accountId: String
    private let roomToken: String
    private var timer: Timer?

    private lazy var badgeButton: UIButton = {
        var configuration = UIButton.Configuration.filled()
        configuration.cornerStyle = .capsule
        // Inverted colors, so the capsule stands out on the themed navigation bar
        configuration.baseBackgroundColor = NCAppBranding.themeTextColor()
        configuration.baseForegroundColor = NCAppBranding.themeColor()
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 2, leading: 8, bottom: 2, trailing: 8)

        let button = UIButton(configuration: configuration)
        button.addAction(for: .touchUpInside) { [weak self] in
            self?.goBack()
        }
        return button
    }()

    private lazy var badgeItem = UIBarButtonItem(customView: badgeButton)

    init(viewController: UIViewController, accountId: String, roomToken: String) {
        self.viewController = viewController
        self.accountId = accountId
        self.roomToken = roomToken
        super.init()
    }

    func start() {
        guard timer == nil else { return }

        update()

        let timer = Timer(timeInterval: UnreadElsewhere.checkInterval, repeats: true) { [weak self] _ in
            NCRoomsManager.shared.updateRooms(updatingUserStatus: false, onlyLastModified: true) { _, _, _ in
                DispatchQueue.main.async {
                    self?.update()
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func update() {
        guard let viewController else { return }

        let rooms = NCDatabaseManager.sharedInstance().roomsForAccountId(accountId, withRealm: nil).map {
            UnreadRoomInfo(token: $0.token ?? "", unreadMessages: $0.unreadMessages, isArchived: $0.isArchived, isMuted: $0.notificationLevel == .never)
        }

        let count = UnreadElsewhere.count(in: rooms, excludingToken: roomToken)

        // The list stays visible next to the expanded split view, there is no back button then
        let hasBackButton: Bool
        if let splitViewController = viewController.splitViewController {
            hasBackButton = splitViewController.isCollapsed
        } else {
            hasBackButton = (viewController.navigationController?.viewControllers.count ?? 0) > 1
        }

        guard hasBackButton, let label = UnreadElsewhere.label(for: count) else {
            viewController.navigationItem.leftBarButtonItems = nil
            return
        }

        var configuration = badgeButton.configuration
        configuration?.title = label
        badgeButton.configuration = configuration
        badgeButton.accessibilityLabel = String.localizedStringWithFormat(NSLocalizedString("%ld conversations with unread messages", comment: "Accessibility label for unread counter on a tag filter"), count)

        viewController.navigationItem.leftItemsSupplementBackButton = true
        viewController.navigationItem.leftBarButtonItems = [badgeItem]
    }

    /// In the collapsed split view the chat has its own navigation controller, pushed onto the one of the list.
    private func goBack() {
        let navigationController = viewController?.navigationController
        let outerNavigationController = navigationController?.navigationController ?? navigationController
        outerNavigationController?.popViewController(animated: true)
    }
}
