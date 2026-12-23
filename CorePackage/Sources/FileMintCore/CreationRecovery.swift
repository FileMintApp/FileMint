import Darwin
import Foundation

public enum SavedFolderAccess: Sendable, Equatable {
    case none, restored, needsRenewal, unreadable
}

public enum CreationRecovery: Sendable, Equatable {
    case unavailable, changed, outsideScope, authorize, renew, denied, grantStore
    case readOnly, space, conflict, invalidName, write
    case publication(PublicationFailure)

    public static func issue(for error: Error, access: SavedFolderAccess = .none) -> Self? {
        if let issue = PublicationFailure.issue(for: error) { return .publication(issue) }
        if let fileError = error as? FileMintError {
            switch fileError {
            case .destinationIsNotDirectory: return .unavailable
            case .destinationChanged: return .changed
            case .outsideFinderScope: return .outsideScope
            case .fileAlreadyExists: return .conflict
            case .writeFailed: return .write
            // Preserve the original, specific recovery location and instructions.
            case .replacementChanged, .replacementRecoveryRequired, .templateNotFound: return nil
            }
        }
        let failure = error as NSError
        if failure.domain == NSPOSIXErrorDomain {
            switch failure.code {
            case Int(ENOENT), Int(ENOTDIR), Int(ENODEV), Int(ENXIO), Int(ELOOP), Int(ESTALE): return .unavailable
            case Int(EROFS): return .readOnly
            case Int(EDQUOT), Int(ENOSPC): return .space
            case Int(ENAMETOOLONG): return .invalidName
            case Int(EEXIST), Int(EISDIR): return .conflict
            case Int(EPERM), Int(EACCES): break
            default: return .write
            }
        } else if failure.domain == NSCocoaErrorDomain {
            switch failure.code {
            case NSFileNoSuchFileError, NSFileReadNoSuchFileError: return .unavailable
            case NSFileWriteOutOfSpaceError: return .space
            case NSFileWriteVolumeReadOnlyError: return .readOnly
            case NSFileWriteFileExistsError: return .conflict
            case NSFileWriteInvalidFileNameError: return .invalidName
            case NSFileReadNoPermissionError, NSFileWriteNoPermissionError: break
            default: return .write
            }
        } else { return nil }
        return permissionFailure(access: access)
    }

    public static func permissionFailure(access: SavedFolderAccess) -> Self {
        switch access {
        case .none: return .authorize
        case .needsRenewal: return .renew
        case .restored: return .denied
        case .unreadable: return .grantStore
        }
    }

    public var offersLocationChange: Bool {
        switch self {
        case .invalidName, .conflict: false
        default: true
        }
    }

    public func message(_ language: AppLanguage) -> String {
        let zh = language.resolved() == .chinese
        switch self {
        case .unavailable:
            return zh ? "找不到可用的保存文件夹。请重新连接磁盘、确认文件夹仍存在，或选择其他位置。" : "The save folder is unavailable. Reconnect the disk, check that the folder still exists or choose another location."
        case .changed:
            return zh ? "保存文件夹已变化。请核对位置，重新选择文件夹后再创建。" : "The save folder changed. Check its location and choose the folder again before creating."
        case .outsideScope:
            return zh ? "此位置已不在 Finder 菜单范围内。请检查「Finder 与文件夹」，或手动选择保存位置。" : "This location is outside the Finder menu folders. Check Finder & Folders or choose a save location manually."
        case .authorize:
            return zh ? "没有写入权限。请授权此文件夹，或改选可写的保存位置。" : "Write access was denied. Authorize this folder or choose another writable location."
        case .renew:
            return zh ? "无法恢复已保存的授权。请重新授权此文件夹，或在「文件访问」中检查原授权。" : "Saved access could not be restored. Authorize this folder again or review the saved grant in File Access."
        case .denied:
            return zh ? "已恢复授权，但系统仍拒绝写入。请检查文件夹的「共享与权限」和系统隐私设置，或选择其他位置。" : "Access was restored, but macOS denied the write. Check Sharing & Permissions and system privacy settings, or choose a different folder."
        case .grantStore:
            return zh ? "无法读取或保存文件夹授权。请检查「文件访问」及可用磁盘空间，或改选其他保存位置。" : "Folder access could not be read or saved. Check File Access and free disk space, or choose another location."
        case .readOnly:
            return zh ? "该磁盘为只读。请选择可写的磁盘或文件夹。" : "The volume is read-only. Choose a folder on a writable disk."
        case .space:
            return zh ? "磁盘可用空间或配额不足。请释放空间后重试，或选择其他磁盘。" : "The disk is full or over quota. Free space and try again, or choose another disk."
        case .conflict:
            return zh ? "已有同名项目。请更改名称后再试。" : "That name is taken. Choose a different name and try again."
        case .invalidName:
            return zh ? "文件名或路径过长或无效。请缩短名称，或选择层级较少的位置。" : "The filename or path is invalid or too long. Shorten the name or choose a shallower location."
        case .publication(let failure): return failure.message(language)
        case .write:
            return zh ? "写入失败。请检查磁盘连接和可用空间，确认目标位置后重试，或改选其他文件夹。" : "The write failed. Check the disk connection and free space, then retry or choose another folder."
        }
    }
}

public enum FirstFileStep: Equatable, Sendable {
    case enableFinder, authorizeFolder, createFile, created

    public static func next(extensionEnabled: Bool, writableGrant: Bool, created: Bool) -> Self {
        if created { return .created }
        if !extensionEnabled { return .enableFinder }
        return writableGrant ? .createFile : .authorizeFolder
    }
}
