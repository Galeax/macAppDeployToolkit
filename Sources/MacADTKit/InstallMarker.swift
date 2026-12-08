import Foundation

/// The marker an installation leaves: a bundle that does nothing, one per installed
/// version, which the consumer (CoreUpdate) has Intune detect instead of the
/// application.
///
/// WHY: Intune refuses to update a PKG application while it runs
/// ("App running, update deferred"), before the package is even installed. A
/// running application would therefore never reach macadt-deploy, whose whole
/// point is to close it. Intune only runs that check for an update; a marker
/// named after the version is absent for every new version, which Intune then
/// installs. Version and name must match what CoreUpdate writes into the
/// detection (`main.services.macadt.install_marker_tag`).
public struct InstallMarker: Equatable, Sendable {

    public static let directory = "/Library/Application Support/MacADT/Installed"
    public static let bundleIdentifierPrefix = "com.galeax.macadt.installed."

    /// `<packageKey>.<tag>.app`
    public let name: String
    public let bundleIdentifier: String
    public let version: String

    /// `nil` for a key that cannot name a file run as root, or a version without
    /// a single letter or digit: no marker is left then, and the consumer detects
    /// the application itself.
    public init?(packageKey: String, version: String) {
        guard InstallMarker.isUsablePackageKey(packageKey),
              let tag = InstallMarker.tag(for: version) else { return nil }
        name = "\(packageKey).\(tag).app"
        bundleIdentifier = "\(InstallMarker.bundleIdentifierPrefix)\(packageKey).\(tag)"
        self.version = version
    }

    /// "158.0.8127.108" → "v158-0-8127-108": every run of characters other than
    /// ASCII letters and digits becomes one hyphen.
    public static func tag(for version: String) -> String? {
        var tag = ""
        var pendingSeparator = false
        for scalar in version.unicodeScalars {
            if scalar.isASCII && (CharacterSet.alphanumerics.contains(scalar)) {
                if pendingSeparator && !tag.isEmpty { tag.append("-") }
                pendingSeparator = false
                tag.unicodeScalars.append(scalar)
            } else {
                pendingSeparator = true
            }
        }
        return tag.isEmpty ? nil : "v" + tag
    }

    /// The package key as Veille derives it: lowercase letters and digits, single
    /// hyphens between them.
    public static func isUsablePackageKey(_ key: String) -> Bool {
        guard !key.isEmpty, !key.hasPrefix("-"), !key.hasSuffix("-"), !key.contains("--") else { return false }
        return key.unicodeScalars.allSatisfy {
            ("a"..."z").contains($0) || ("0"..."9").contains($0) || $0 == "-"
        }
    }

    /// Is `fileName` a marker of `packageKey`, whatever its version? The tag never
    /// holds a dot, the key never holds one: `chrome.v1.app` is not a marker of
    /// `chrome-beta`, nor `chrome-beta.v1.app` one of `chrome`.
    public static func isMarker(named fileName: String, of packageKey: String) -> Bool {
        let prefix = "\(packageKey).v"
        guard fileName.hasPrefix(prefix), fileName.hasSuffix(".app") else { return false }
        let tag = fileName.dropFirst(prefix.count).dropLast(".app".count)
        return !tag.isEmpty && !tag.contains(".")
    }

    /// Info.plist of the marker bundle. `LSUIElement` keeps it out of the Dock if
    /// anyone ever opens it.
    public var infoPlist: [String: Any] {
        [
            "CFBundleIdentifier": bundleIdentifier,
            "CFBundleName": name,
            "CFBundleShortVersionString": version,
            "CFBundleVersion": version,
            "CFBundleExecutable": InstallMarker.executableName,
            "CFBundlePackageType": "APPL",
            "LSUIElement": true,
        ]
    }

    /// macOS indexes a bundle — and Intune finds it — only if its executable exists.
    public static let executableName = "marker"
    public static let executableContent = "#!/bin/sh\nexit 0\n"
}
