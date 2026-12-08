import Darwin
import DiskArbitration
import Foundation

/// A mounted volume observed through the system APIs. Its URL is useful to
/// Finder while its UUID and device name bind a request to the observed mount.
public struct FinderExternalVolume: Codable, Hashable, Sendable {
    public let root: URL
    let uuid: UUID
    let device: String

    init?(root: URL, uuid: UUID?, device: String?, isInternal: Bool?, isNetwork: Bool?, connection: String?) {
        guard root.isFileURL, root.path != "/", isInternal == false, isNetwork != true,
              let uuid, let device, !device.isEmpty, let connection,
              Self.physicalConnections.contains(connection) else { return nil }
        self.root = URL(fileURLWithPath: root.standardizedFileURL.path, isDirectory: true)
        self.uuid = uuid
        self.device = device
    }

    private static let physicalConnections: Set<String> = [
        "USB", "Thunderbolt", "PCI-Express", "FireWire", "Secure Digital", "SATA", "ATA", "SAS", "SCSI"
    ]

    public static func mounted() -> [Self] {
        guard let session = DASessionCreate(nil) else { return [] }
        return visibleRoots().compactMap { read($0, session: session) }
    }

    public static func areCurrent(_ captured: [Self]) -> Bool {
        guard !captured.isEmpty else { return true }
        guard let session = DASessionCreate(nil) else { return false }
        let visible = Set(visibleRoots().map { $0.standardizedFileURL.path })
        return Set(captured).allSatisfy { volume in
            visible.contains(volume.root.path) && read(volume.root, session: session) == volume
        }
    }

    /// Capture only the automatic roots used by this request. Manual roots
    /// already have their own scope and do not depend on the switch.
    public static func bindings(for targets: [URL], manualRoots: [URL], mounted: [Self]) -> [Self] {
        guard !mounted.isEmpty else { return [] }
        let used = Set(targets.compactMap { target -> Self? in
            guard let volume = mounted.lazy.filter({ FolderScope.contains(target, in: [$0.root]) })
                .max(by: { $0.root.path.count < $1.root.path.count }) else { return nil }
            let explicitOnVolume = manualRoots.contains {
                FolderScope.contains($0, in: [volume.root]) && FolderScope.contains(target, in: [$0])
            }
            return explicitOnVolume ? nil : volume
        })
        return mounted.filter { used.contains($0) }
    }

    func containsFileSystem(of descriptor: Int32) -> Bool {
        var info = statfs()
        guard fstatfs(descriptor, &info) == 0 else { return false }
        let source = withUnsafeBytes(of: &info.f_mntfromname) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
        return source == "/dev/\(device)"
    }

    private static func visibleRoots() -> [URL] {
        FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: nil, options: .skipHiddenVolumes) ?? []
    }

    private static func read(_ root: URL, session: DASession) -> Self? {
        guard root.path != "/", let disk = DADiskCreateFromVolumePath(nil, session, root as CFURL),
              let description = DADiskCopyDescription(disk),
              let info = description as? [String: Any],
              let mount = info[kDADiskDescriptionVolumePathKey as String] as? URL,
              mount.standardizedFileURL.path == root.standardizedFileURL.path else { return nil }
        let device = DADiskGetBSDName(disk).map { String(cString: $0) }
        var isInternal = info[kDADiskDescriptionDeviceInternalKey as String] as? Bool
        var connection = info[kDADiskDescriptionDeviceProtocolKey as String] as? String
        if (isInternal == nil || connection == nil), let whole = DADiskCopyWholeDisk(disk),
           let wholeInfo = DADiskCopyDescription(whole) as? [String: Any] {
            isInternal = isInternal ?? wholeInfo[kDADiskDescriptionDeviceInternalKey as String] as? Bool
            connection = connection ?? wholeInfo[kDADiskDescriptionDeviceProtocolKey as String] as? String
        }
        return Self(root: mount, uuid: volumeUUID(description), device: device, isInternal: isInternal,
                    isNetwork: info[kDADiskDescriptionVolumeNetworkKey as String] as? Bool, connection: connection)
    }

    private static func volumeUUID(_ description: CFDictionary) -> UUID? {
        let key = Unmanaged.passUnretained(kDADiskDescriptionVolumeUUIDKey).toOpaque()
        guard let pointer = CFDictionaryGetValue(description, key),
              CFGetTypeID(Unmanaged<AnyObject>.fromOpaque(pointer).takeUnretainedValue()) == CFUUIDGetTypeID() else { return nil }
        let value = Unmanaged<CFUUID>.fromOpaque(pointer).takeUnretainedValue()
        return UUID(uuidString: CFUUIDCreateString(nil, value) as String)
    }
}
