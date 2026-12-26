import Foundation
import Testing

import libsrt
@testable import SRTHaishinKit

@Suite struct SRTConnectionTests {
    /// libsrt 1.5.4 counts srt_startup() only while its garbage collector is stopped, so the
    /// first srt_cleanup() of any connection stopped it and closed every socket, also those of
    /// connections still in use: the go-live that replaced an unused SRT connection failed at
    /// once with invalidState (HQ-709).
    @Test func releasingAConnectionKeepsTheOthersSocket() async throws {
        var unused: SRTConnection? = SRTConnection()
        let connection = SRTConnection()
        #expect(await unused?.connected == false)
        unused = nil
        // Let the released connection's deinit run.
        try await Task.sleep(nanoseconds: 1_500_000_000)
        // Nobody listens on this port. A working socket sends its handshake until conntimeo and
        // fails with timeout; a socket libsrt already closed fails at once without sending.
        let started = Date()
        do {
            try await connection.connect(URL(string: "srt://127.0.0.1:10009?conntimeo=1500"))
            Issue.record("connected to a port nobody listens on")
        } catch SRTConnection.Error.failedToConnect(let reason) {
            #expect(reason == .timeout)
        } catch {
            Issue.record("the socket was closed before connecting: \(error) after \(Date().timeIntervalSince(started)) s")
        }
        await connection.close()
    }

    @Test func streamid_success() async throws {
        Task {
            let listener = SRTConnection()
            try await listener.connect(URL(string: "srt://:10000?streamid=test"))
        }
        Task {
            let connection = SRTConnection()
            try await Task.sleep(nanoseconds: UInt64(1 * 1_000_000_000))
            try await connection.connect(URL(string: "srt://127.0.0.1:10000?streamid=test"))
            await connection.close()
        }
    }

    @Test func streamid_failed() async throws {
        Task {
            let listener = SRTConnection()
            try await listener.connect(URL(string: "srt://:10001?streamid=test&passphrase=a546994dbf25a0823f0cbadff9cc5088k9e7c2027e8e40933a04ef574bc61cd4a"))
        }
        Task {
            let connection = SRTConnection()
            try await Task.sleep(nanoseconds: UInt64(1 * 1_000_000_000))
            await #expect(throws: SRTConnection.Error.self) {
                try await connection.connect(URL(string: "srt://127.0.0.1:10001?streamid=test2&passphrase=a546994dbf25a0823f0cbadff9cc5088k9e7c2027e8e40933a04ef574bc61cd4"))
            }
            await connection.close()
        }
    }
}
