import AppKit
import FileMintCore

enum FinderPathBarServiceError: Error {
    case denied, authorizedRetry, unavailable, stale, unconfirmed
}

enum FinderPathBarService {
    static func toggle(in directory: URL, window: FinderWindowIdentity,
                       validate: @escaping @Sendable () -> Bool) async throws -> Bool {
        // Permission determination may block until the user responds.
        let worker = Task.detached(priority: .userInitiated) {
            try Task.checkCancellation()
            guard let app = FinderWindowIdentity.foregroundFinder, app.processIdentifier == window.processID,
                  FinderWindowIdentity.capture() == window else { throw FinderPathBarServiceError.stale }
            let pid = window.processID
            let address = NSAppleEventDescriptor(processIdentifier: pid)
            func stillActive() -> Bool { app.isActive && !app.isTerminated && app.processIdentifier == pid }
            let connection = Connection(address: address, permission: { ask in
                guard stillActive() else { return OSStatus(procNotFound) }
                return AEDeterminePermissionToAutomateTarget(address.aeDesc, typeWildCard, typeWildCard, ask)
            }, send: { event, options, timeout in
                guard stillActive() else { throw FinderPathBarServiceError.stale }
                return try event.sendEvent(options: options, timeout: timeout)
            })
            return try connection.toggle(in: directory) {
                validate() && FinderWindowIdentity.capture() == window
            }
        }
        return try await withTaskCancellationHandler {
            try await worker.value
        } onCancel: {
            worker.cancel()
        }
    }

    struct Connection {
        typealias Descriptor = NSAppleEventDescriptor
        let address: Descriptor
        let permission: (Bool) -> OSStatus
        let send: (Descriptor, Descriptor.SendOptions, TimeInterval) throws -> Descriptor

        // Finder.sdef, Window classes. Only a browser exposes the writable path bar.
        private let browser: DescType = 0x62726f77 // brow
        private let target: AEKeyword = 0x66767467 // fvtg
        private let pathBar: AEKeyword = 0x70627669 // pbvi
        private let collapsed: AEKeyword = 0x77736864 // wshd

        func toggle(in directory: URL, validate: () -> Bool) throws -> Bool {
            try Task.checkCancellation()
            var status = permission(false)
            if status == errAEEventWouldRequireUserConsent {
                try Task.checkCancellation()
                status = permission(true)
                // We could not capture a window ID before the prompt. Even a
                // second window at the same path must not inherit this click.
                if status == noErr { throw FinderPathBarServiceError.authorizedRetry }
            }
            guard status == noErr else { throw failure(Int(status)) }

            // Start from window 1, not browser 1 behind a frontmost inspector.
            let front = try object(cWindow, by: formAbsolutePosition, key: Descriptor(int32: 1))
            let frontID = try property(pID, of: front)
            let id = try windowID(frontID)
            let window = try object(browser, by: formUniqueID, key: Descriptor(int32: id))
            let location = try property(pURL, of: property(target, of: window))
            let visibility = try property(pathBar, of: window)
            guard try read(property(pClass, of: front)).typeCodeValue == browser,
                  try !boolean(property(collapsed, of: window)),
                  try matches(location, directory) else { throw FinderPathBarServiceError.stale }
            let desired = try !boolean(visibility)
            guard validate(), try matches(location, directory), try windowID(frontID) == id else {
                throw FinderPathBarServiceError.stale
            }
            // Once setd is sent, even a failed reply can mean Finder already
            // applied the change. Never advise blindly toggling a second time.
            do {
                _ = try perform(visibility, setting: Descriptor(boolean: desired))
                let actual = try boolean(visibility)
                guard actual == desired else { throw FinderPathBarServiceError.unconfirmed }
                return actual
            } catch FinderPathBarServiceError.denied {
                throw FinderPathBarServiceError.denied
            } catch { throw FinderPathBarServiceError.unconfirmed }
        }

        private func windowID(_ property: Descriptor) throws -> Int32 {
            let value = try read(property)
            guard [typeSInt32, typeUInt32, typeSInt64].contains(value.descriptorType),
                  value.int32Value > 0 else { throw FinderPathBarServiceError.unavailable }
            return value.int32Value
        }

        private func matches(_ location: Descriptor, _ directory: URL) throws -> Bool {
            let value = try read(location)
            guard [typeUnicodeText, typeUTF8Text, typeUTF16ExternalRepresentation, typeChar].contains(value.descriptorType),
                  let url = value.stringValue else { return false }
            return FileToolsPolicy.finderPathBarTarget(url, matches: directory)
        }

        private func boolean(_ property: Descriptor) throws -> Bool {
            let value = try read(property)
            switch value.descriptorType {
            case typeTrue: return true
            case typeFalse: return false
            case typeBoolean where value.data.count == 1: return value.booleanValue
            default: throw FinderPathBarServiceError.unavailable
            }
        }

        private func read(_ property: Descriptor) throws -> Descriptor {
            guard let value = try perform(property) else { throw FinderPathBarServiceError.unavailable }
            return value
        }

        private func perform(_ property: Descriptor, setting value: Descriptor? = nil) throws -> Descriptor? {
            let event = Descriptor(eventClass: kAECoreSuite, eventID: value == nil ? kAEGetData : kAESetData,
                                   targetDescriptor: address, returnID: AEReturnID(kAutoGenerateReturnID),
                                   transactionID: AETransactionID(kAnyTransactionID))
            event.setParam(property, forKeyword: keyDirectObject)
            if let value { event.setParam(value, forKeyword: keyAEData) }
            // Suppress both Finder interaction and implicit TCC prompts after revocation.
            let options: Descriptor.SendOptions = [.waitForReply, .neverInteract, .dontRecord,
                .init(rawValue: UInt(kAEDoNotPromptForUserConsent))]
            try Task.checkCancellation()
            let reply: Descriptor
            do {
                reply = try send(event, options, 1)
            } catch let error as FinderPathBarServiceError {
                throw error
            } catch {
                throw failure((error as NSError).code)
            }
            if let status = reply.paramDescriptor(forKeyword: keyErrorNumber)?.int32Value, status != noErr {
                throw failure(Int(status))
            }
            return reply.paramDescriptor(forKeyword: keyDirectObject)
        }

        private func failure(_ code: Int) -> FinderPathBarServiceError {
            switch code {
            case errAEEventNotPermitted, errAEEventWouldRequireUserConsent: .denied
            case errAENoSuchObject: .stale
            default: .unavailable
            }
        }

        private func property(_ property: AEKeyword, of container: Descriptor) throws -> Descriptor {
            try object(cProperty, by: formPropertyID, key: Descriptor(typeCode: property), in: container)
        }

        private func object(_ kind: DescType, by form: Int, key: Descriptor,
                            in container: Descriptor = .null()) throws -> Descriptor {
            let record = Descriptor.record()
            record.setDescriptor(Descriptor(typeCode: kind), forKeyword: AEKeyword(keyAEDesiredClass))
            record.setDescriptor(Descriptor(enumCode: OSType(form)), forKeyword: AEKeyword(keyAEKeyForm))
            record.setDescriptor(key, forKeyword: AEKeyword(keyAEKeyData))
            record.setDescriptor(container, forKeyword: AEKeyword(keyAEContainer))
            guard let specifier = record.coerce(toDescriptorType: DescType(typeObjectSpecifier)) else {
                throw FinderPathBarServiceError.unavailable
            }
            return specifier
        }
    }
}
