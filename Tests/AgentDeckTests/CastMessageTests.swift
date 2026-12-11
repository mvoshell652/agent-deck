import Foundation
import Testing
@testable import AgentDeck

struct CastMessageTests {
    @Test func roundTripsThroughFraming() {
        let message = CastMessage(destination: "web-5", namespace: "urn:x-cast:com.google.cast.tp.connection", payload: #"{"type":"CONNECT"}"#)
        var buffer = message.framed
        #expect(CastMessage.takeFrames(from: &buffer) == [message])
        #expect(buffer.isEmpty)
    }

    @Test func waitsForTheRestOfAPartialFrame() {
        let message = CastMessage(namespace: "urn:x-cast:com.google.cast.tp.heartbeat", payload: #"{"type":"PING"}"#)
        let framed = message.framed
        var buffer = framed.prefix(10)
        #expect(CastMessage.takeFrames(from: &buffer).isEmpty)
        buffer.append(framed.dropFirst(10))
        #expect(CastMessage.takeFrames(from: &buffer) == [message])
    }

    @Test func encodesLongPayloadLengthsAsMultiByteVarints() {
        let payload = String(repeating: "x", count: 300)
        var buffer = CastMessage(namespace: "n", payload: payload).framed
        #expect(CastMessage.takeFrames(from: &buffer).first?.payload == payload)
    }
}
