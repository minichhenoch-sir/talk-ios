//
// SPDX-FileCopyrightText: 2026 Nextcloud GmbH and Nextcloud contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//

import XCTest
@testable import NextcloudTalk

final class UnitOtherAccountsUnreadTest: XCTestCase {

    private func room(unread: Int, archived: Bool = false, level: NCRoomNotificationLevel = .default) -> [String: Any] {
        return ["unreadMessages": NSNumber(value: unread), "isArchived": NSNumber(value: archived), "notificationLevel": NSNumber(value: level.rawValue)]
    }

    func testCountsConversationsNotMessages() {
        let rooms = [room(unread: 5), room(unread: 1), room(unread: 0)]

        XCTAssertEqual(OtherAccountsUnread.unreadConversations(in: rooms), 2)
    }

    func testLeavesOutArchivedAndMutedConversations() {
        let rooms = [
            room(unread: 3, archived: true),
            room(unread: 3, level: .never),
            room(unread: 3, level: .mention),
            room(unread: 3, level: .always)
        ]

        XCTAssertEqual(OtherAccountsUnread.unreadConversations(in: rooms), 2)
    }

    func testMissingFieldsCountAsReadAndNotArchived() {
        XCTAssertEqual(OtherAccountsUnread.unreadConversations(in: [[:]]), 0)
        XCTAssertEqual(OtherAccountsUnread.unreadConversations(in: [["unreadMessages": NSNumber(value: 2)]]), 1)
        XCTAssertEqual(OtherAccountsUnread.unreadConversations(in: []), 0)
    }

    func testChecksEachAccountAtMostOncePerMinute() {
        let now = Date()

        XCTAssertTrue(OtherAccountsUnread.isDue(lastCheck: nil, now: now))
        XCTAssertFalse(OtherAccountsUnread.isDue(lastCheck: now.addingTimeInterval(-59), now: now))
        XCTAssertTrue(OtherAccountsUnread.isDue(lastCheck: now.addingTimeInterval(-60), now: now))
    }
}
