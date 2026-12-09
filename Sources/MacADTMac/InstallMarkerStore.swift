#if canImport(Darwin)
import Foundation
import MacADTKit

/// Writes and removes the install markers of `InstallMarker`, under
/// `InstallMarker.directory`.
///
/// Best-effort on purpose: the installation itself succeeded, and its exit code
/// must not change because a marker could not be written. The consumer then
/// sees the version as missing and retries, which costs a download, not a failed
/// deployment.
enum InstallMarkerStore {

    /// Leaves the marker of `marker.version`, after removing those of every other
    /// version of `packageKey`.
    static func write(
        _ marker: InstallMarker,
        packageKey: String,
        directory: String = InstallMarker.directory,
        logger: DeployLogging
    ) {
        removeAll(of: packageKey, except: marker.name, directory: directory, logger: logger)

        let bundle = URL(fileURLWithPath: directory).appendingPathComponent(marker.name)
        let contents = bundle.appendingPathComponent("Contents")
        let executable = contents.appendingPathComponent("MacOS")
            .appendingPathComponent(InstallMarker.executableName)
        do {
            try FileManager.default.createDirectory(
                at: executable.deletingLastPathComponent(), withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o755])
            let plist = try PropertyListSerialization.data(
                fromPropertyList: marker.infoPlist, format: .xml, options: 0)
            try plist.write(to: contents.appendingPathComponent("Info.plist"), options: .atomic)
            try Data(InstallMarker.executableContent.utf8).write(to: executable, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: executable.path)
            logger.notice("install marker written: \(marker.bundleIdentifier) \(marker.version)")
        } catch {
            logger.warning("install marker not written (\(bundle.path)): \(error.localizedDescription)")
        }
    }

    /// Removes every marker of `packageKey`: once uninstalled, no version of it is.
    static func removeAll(
        of packageKey: String,
        except kept: String? = nil,
        directory: String = InstallMarker.directory,
        logger: DeployLogging
    ) {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: directory) else { return }
        for name in names where name != kept && InstallMarker.isMarker(named: name, of: packageKey) {
            let path = URL(fileURLWithPath: directory).appendingPathComponent(name).path
            do {
                try FileManager.default.removeItem(atPath: path)
                logger.info("install marker removed: \(name)")
            } catch {
                logger.warning("install marker not removed (\(path)): \(error.localizedDescription)")
            }
        }
    }
}
#endif
