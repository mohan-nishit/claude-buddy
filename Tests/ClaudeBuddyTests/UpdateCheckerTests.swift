import Foundation
import Testing
@testable import ClaudeBuddy

struct UpdateCheckerTests {
    func v(_ text: String) -> ReleaseVersion { ReleaseVersion(text)! }

    @Test(arguments: [
        ("0.1.0", "0.2.0"), ("0.9.0", "0.10.0"), ("1.2", "1.2.1"), ("v1.2.3", "1.3"),
        ("1.3.0-beta.1", "1.3.0"), ("1.3.0-beta.2", "1.3.0-beta.10"), ("1.3.0-alpha", "1.3.0-beta"),
    ])
    func older(_ pair: (String, String)) {
        #expect(v(pair.0) < v(pair.1))
        #expect(!(v(pair.1) < v(pair.0)))
    }

    @Test func missingNumbersCountAsZero() {
        #expect(v("1.2") == v("1.2.0"))
        #expect(v("v2") == v("2.0.0"))
        #expect(!(v("1.2.0") < v("1.2")))
    }

    @Test(arguments: ["", "v", "1..2", "1.x", "-1.0", "latest", "1.2.-3"])
    func unparseable(_ text: String) {
        #expect(ReleaseVersion(text) == nil)
    }

    @Test func keepsPrereleaseInDescription() {
        #expect(v("v1.3.0-rc.1").description == "1.3.0-rc.1")
        #expect(v("V2.0").description == "2.0")
    }

    @Test func readsLatestRelease() throws {
        let json = #"{"tag_name": "v1.4.0", "html_url": "https://github.com/o/r/releases/tag/v1.4.0", "draft": false}"#
        let release = try #require(UpdateChecker.release(from: Data(json.utf8)))
        #expect(release.tag == "v1.4.0")
        #expect(release.version == v("1.4"))
        #expect(release.page.absoluteString == "https://github.com/o/r/releases/tag/v1.4.0")
    }

    @Test(arguments: [
        #"{"tag_name": "nightly", "html_url": "https://github.com/o/r/releases/tag/nightly"}"#,
        #"{"tag_name": "v1.0", "html_url": "http://github.com/o/r"}"#,
        #"{"tag_name": "v1.0", "html_url": "https://example.com/o/r"}"#,
        #"{"html_url": "https://github.com/o/r"}"#,
        #"{"message": "Not Found"}"#,
        "[]", "",
    ])
    func rejectsUnexpectedResponses(_ json: String) {
        #expect(UpdateChecker.release(from: Data(json.utf8)) == nil)
    }
}
