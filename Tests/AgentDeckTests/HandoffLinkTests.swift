import Foundation
import Testing
@testable import AgentDeck

struct HandoffLinkTests {
    @Test func remoteControlSessionsGetADirectLink() {
        #expect(HandoffLink.url(bridgeSessionID: "session_016Q").absoluteString == "https://claude.ai/code/session_016Q")
    }

    @Test func cseIDsAreConvertedLikeClaudeCodeDoes() {
        #expect(HandoffLink.url(bridgeSessionID: "cse_016Q").absoluteString == "https://claude.ai/code/session_016Q")
    }

    @Test func unknownSessionsFallBackToTheCodeTab() {
        #expect(HandoffLink.url(bridgeSessionID: nil) == HandoffLink.codeTab)
    }
}
