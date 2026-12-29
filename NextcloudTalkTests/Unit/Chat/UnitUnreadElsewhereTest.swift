//
// SPDX-FileCopyrightText: 2026 Nextcloud GmbH and Nextcloud contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//

import XCTest
@testable import NextcloudTalk

final class UnitUnreadElsewhereTest: XCTestCase {

    private func room(_ token: String, unread: Int, archived: Bool = false, muted: Bool = false) -> UnreadRoomInfo {
        return UnreadRoomInfo(token: token, unreadMessages: unread, isArchived: archived, isMuted: muted)
    }

    func testOpenConversationIsNotCounted() {
        let rooms = [room("open", unread: 4), room("a", unread: 1), room("b", unread: 0)]

        XCTAssertEqual(UnreadElsewhere.count(in: rooms, excludingToken: "open"), 1)
    }

    func testArchivedAndMutedConversationsAreNotCounted() {
        let rooms = [room("a", unread: 2, archived: true), room("b", unread: 2, muted: true), room("c", unread: 2)]

        XCTAssertEqual(UnreadElsewhere.count(in: rooms, excludingToken: "open"), 1)
    }

    func testLabelIsHiddenWithoutUnreadAndCappedAt99() {
        XCTAssertNil(UnreadElsewhere.label(for: 0))
        XCTAssertEqual(UnreadElsewhere.label(for: 7), "7")
        XCTAssertEqual(UnreadElsewhere.label(for: 99), "99")
        XCTAssertEqual(UnreadElsewhere.label(for: 100), "99+")
    }
}
