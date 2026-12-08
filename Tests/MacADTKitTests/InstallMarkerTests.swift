import XCTest
@testable import MacADTKit

/// The marker name and identifier are a contract with the consumer, which writes the
/// same values into the Intune detection: a divergence leaves every installation
/// undetected, reinstalled at each check-in.
final class InstallMarkerTests: XCTestCase {

    /// Same table as CoreUpdate's `test_the_marker_is_named_after_the_version`.
    func testTagMatchesTheConsumerRule() {
        XCTAssertEqual(InstallMarker.tag(for: "158.0.8127.108"), "v158-0-8127-108")
        XCTAssertEqual(InstallMarker.tag(for: "7.2.1 (88329)"), "v7-2-1-88329")
        XCTAssertEqual(InstallMarker.tag(for: "2024.1-beta.2"), "v2024-1-beta-2")
        XCTAssertEqual(InstallMarker.tag(for: "-1.0-"), "v1-0", "no leading or trailing hyphen")
    }

    func testVersionWithoutLetterOrDigitHasNoTag() {
        XCTAssertNil(InstallMarker.tag(for: ""))
        XCTAssertNil(InstallMarker.tag(for: " . "))
        XCTAssertNil(InstallMarker.tag(for: "é"), "only ASCII names a bundle identifier")
    }

    func testMarkerOfAVersion() throws {
        let marker = try XCTUnwrap(InstallMarker(packageKey: "google-chrome", version: "158.0.8127.108"))

        XCTAssertEqual(marker.name, "google-chrome.v158-0-8127-108.app")
        XCTAssertEqual(marker.bundleIdentifier, "com.galeax.macadt.installed.google-chrome.v158-0-8127-108")
        XCTAssertEqual(marker.infoPlist["CFBundleShortVersionString"] as? String, "158.0.8127.108")
        XCTAssertEqual(marker.infoPlist["CFBundleExecutable"] as? String, InstallMarker.executableName)
    }

    /// The key names a directory written as root: anything Veille would not derive is refused.
    func testUnusablePackageKeyLeavesNoMarker() {
        for key in ["", "Google-Chrome", "../etc", "chrome--beta", "-chrome", "chrome.beta", "chrome beta"] {
            XCTAssertNil(InstallMarker(packageKey: key, version: "1.0"), key)
        }
    }

    func testMarkersOfAKeyAreRecognisedWhateverTheirVersion() {
        XCTAssertTrue(InstallMarker.isMarker(named: "google-chrome.v143-0-7499-193.app", of: "google-chrome"))
        XCTAssertTrue(InstallMarker.isMarker(named: "google-chrome.v158-0-8127-108.app", of: "google-chrome"))
    }

    /// Removing the previous versions of one application must never take another's.
    func testMarkersOfAnotherKeyAreNotOnes() {
        XCTAssertFalse(InstallMarker.isMarker(named: "google-chrome-beta.v1.app", of: "google-chrome"))
        XCTAssertFalse(InstallMarker.isMarker(named: "google-chrome.v1.app", of: "google-chrome-beta"))
        XCTAssertFalse(InstallMarker.isMarker(named: "google-chrome.app", of: "google-chrome"))
        XCTAssertFalse(InstallMarker.isMarker(named: "google-chrome.v1.app.bak", of: "google-chrome"))
        XCTAssertFalse(InstallMarker.isMarker(named: "google-chrome.v.app", of: "google-chrome"))
    }
}
