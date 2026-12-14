import Foundation
import Testing
@testable import ClaudeBuddy

struct HookServerParseTests {
    func parse(_ raw: String) -> HookServer.ParseResult { HookServer.parse(Data(raw.utf8)) }

    func post(_ headers: [String], body: String = "") -> String {
        (["POST /event HTTP/1.1", "Host: 127.0.0.1"] + headers).joined(separator: "\r\n") + "\r\n\r\n" + body
    }

    @Test func incompleteHeaders() {
        guard case .incomplete(let expectsContinue) = parse("POST /event HTTP/1.1\r\nContent-Le") else {
            Issue.record("expected incomplete"); return
        }
        #expect(!expectsContinue)
    }

    @Test func waitingForBodyWithExpectContinue() {
        guard case .incomplete(let expectsContinue) = parse(post(["Content-Length: 10", "Expect: 100-continue"])) else {
            Issue.record("expected incomplete"); return
        }
        #expect(expectsContinue)
    }

    @Test func waitingForBodyWithoutExpect() {
        guard case .incomplete(let expectsContinue) = parse(post(["Content-Length: 10"], body: "12345")) else {
            Issue.record("expected incomplete"); return
        }
        #expect(!expectsContinue)
    }

    @Test func contentLengthOverLimitIsTooLarge() {
        // Rejected from the headers alone, before the body is buffered.
        guard case .tooLarge = parse(post(["Content-Length: \(256 * 1024 + 1)"])) else {
            Issue.record("expected tooLarge"); return
        }
    }

    @Test(arguments: ["-1", "abc", "12abc", ""])
    func invalidContentLength(_ value: String) {
        guard case .invalid = parse(post(["Content-Length: \(value)"])) else {
            Issue.record("expected invalid for \"\(value)\""); return
        }
    }

    @Test func oversizedHeadersWithoutEnd() {
        let raw = "POST /event HTTP/1.1\r\nX-Junk: " + String(repeating: "a", count: 17 * 1024)
        guard case .tooLarge = parse(raw) else { Issue.record("expected tooLarge"); return }
    }

    @Test func oversizedHeadersWithEnd() {
        let raw = post(["X-Junk: " + String(repeating: "a", count: 17 * 1024)])
        guard case .invalid = parse(raw) else { Issue.record("expected invalid"); return }
    }

    @Test func malformedRequestLine() {
        guard case .invalid = parse("GARBAGE\r\n\r\n") else { Issue.record("expected invalid"); return }
    }

    @Test func completeRequestWithBody() {
        let body = #"{"hook_event_name":"Stop","session_id":"abc"}"#
        let raw = post(["Content-Type: application/json", "Content-Length: \(body.utf8.count)",
                        "X-ITerm-Session-Id: w0t1p0:ABC"], body: body)
        guard case .complete(let request) = parse(raw) else { Issue.record("expected complete"); return }
        #expect(request.method == "POST")
        #expect(request.path == "/event")
        #expect(request.headers["content-type"] == "application/json")
        #expect(request.headers["x-iterm-session-id"] == "w0t1p0:ABC")
        #expect(String(decoding: request.body, as: UTF8.self) == body)
    }

    @Test func bodyBeyondContentLengthIsIgnored() {
        guard case .complete(let request) = parse(post(["Content-Length: 2"], body: "okEXTRA")) else {
            Issue.record("expected complete"); return
        }
        #expect(request.body == Data("ok".utf8))
    }

    @Test func getWithoutContentLength() {
        guard case .complete(let request) = parse("GET /health HTTP/1.1\r\n\r\n") else {
            Issue.record("expected complete"); return
        }
        #expect(request.method == "GET")
        #expect(request.path == "/health")
        #expect(request.body.isEmpty)
    }

    /// Indices into a Data slice don't start at 0; parsing must not assume they do.
    @Test func parsesDataSlice() {
        let raw = Data(("xx" + post(["Content-Length: 2"], body: "ok")).utf8)
        guard case .complete(let request) = HookServer.parse(raw.dropFirst(2)) else {
            Issue.record("expected complete"); return
        }
        #expect(request.body == Data("ok".utf8))
    }
}
