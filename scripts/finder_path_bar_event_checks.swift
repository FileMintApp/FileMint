import AppKit

/// In-memory Apple event receiver. Never queries TCC, Finder or the filesystem.
func checkFinderPathBarEvents() throws {
    typealias Descriptor = NSAppleEventDescriptor
    func require(_ condition: Bool, _ message: String) throws {
        if !condition {
            throw NSError(domain: "FinderPathBarQA", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
        }
    }
    func propertyID(_ spec: Descriptor?) -> OSType? {
        guard spec?.descriptorType == typeObjectSpecifier,
              spec?.forKeyword(AEKeyword(keyAEDesiredClass))?.typeCodeValue == cProperty,
              spec?.forKeyword(AEKeyword(keyAEKeyForm))?.enumCodeValue == OSType(formPropertyID) else { return nil }
        return spec?.forKeyword(AEKeyword(keyAEKeyData))?.typeCodeValue
    }
    func isWindow(_ spec: Descriptor?, kind: DescType, form: Int, key: Int32) -> Bool {
        spec?.descriptorType == typeObjectSpecifier &&
            spec?.forKeyword(AEKeyword(keyAEDesiredClass))?.typeCodeValue == kind &&
            spec?.forKeyword(AEKeyword(keyAEKeyForm))?.enumCodeValue == OSType(form) &&
            spec?.forKeyword(AEKeyword(keyAEKeyData))?.int32Value == key &&
            spec?.forKeyword(AEKeyword(keyAEContainer))?.descriptorType == typeNull
    }

    let pid: pid_t = 462
    let directory = URL(fileURLWithPath: "/Volumes/QA Disk/Tests", isDirectory: true)
    let url = "file:///Volumes/QA%20Disk/Tests/"
    let browser: DescType = 0x62726f77 // brow
    let bar: AEKeyword = 0x70627669 // pbvi
    let container = AEKeyword(keyAEContainer)
    var authorization = OSStatus(errAEEventWouldRequireUserConsent)
    var requests: [Bool] = []
    var windowID: Int32 = 311
    var windowClass = browser
    var location = url
    var eventCount = 0, visibilityReads = 0
    var writes: [Bool] = []
    var visible = false, collapsed = false, malformed = false, ignoreWrites = false
    var loseWriteReply = false
    var replyError: Int32 = 0
    let connection = FinderPathBarService.Connection(address: Descriptor(processIdentifier: pid), permission: { ask in
        requests.append(ask)
        return ask ? noErr : authorization
    }, send: { event, options, timeout in
        eventCount += 1
        let address = event.attributeDescriptor(forKeyword: keyAddressAttr)
        try require(event.eventClass == kAECoreSuite && address?.descriptorType == typeKernelProcessID &&
                    address?.data == withUnsafeBytes(of: pid) { Data($0) } &&
                    options.contains([.waitForReply, .neverInteract, .dontRecord,
                                      .init(rawValue: UInt(kAEDoNotPromptForUserConsent))]) &&
                    timeout > 0 && timeout <= 2, "Unexpected Finder destination, consent or timeout")
        let reply = Descriptor(eventClass: kCoreEventClass, eventID: kAEAnswer, targetDescriptor: nil,
                               returnID: event.returnID, transactionID: event.transactionID)
        if replyError != 0 {
            reply.setParam(Descriptor(int32: replyError), forKeyword: keyErrorNumber)
            return reply
        }
        let spec = event.paramDescriptor(forKeyword: keyDirectObject)
        let key = propertyID(spec)
        let owner = spec?.forKeyword(container)
        if key == pID || key == pClass {
            try require(isWindow(owner, kind: cWindow, form: formAbsolutePosition, key: 1),
                        "Must resolve the actual front window")
        } else {
            if key == pURL { try require(propertyID(owner) == 0x66767467, "Expected URL of target") }
            try require(isWindow(key == pURL ? owner?.forKeyword(container) : owner,
                                 kind: browser, form: formUniqueID, key: 311),
                        "Unbound browser property request")
        }
        if event.eventID == kAESetData {
            let value = event.paramDescriptor(forKeyword: keyAEData)
            try require(key == bar && value?.descriptorType == typeBoolean, "Unexpected Finder mutation")
            guard let value else { throw FinderPathBarServiceError.unavailable }
            writes.append(value.booleanValue)
            if !ignoreWrites { visible = value.booleanValue }
            if loseWriteReply { throw NSError(domain: NSOSStatusErrorDomain, code: Int(errAETimeout)) }
        } else {
            try require(event.eventID == kAEGetData, "Unexpected Finder action")
            let result: Descriptor
            switch key {
            case pID: result = Descriptor(int32: windowID)
            case pClass: result = Descriptor(typeCode: windowClass)
            case pURL: result = Descriptor(string: location)
            case 0x77736864: result = Descriptor(boolean: collapsed) // wshd
            case bar:
                visibilityReads += 1
                result = malformed ? Descriptor(string: "false") : Descriptor(boolean: visible)
            default: throw FinderPathBarServiceError.unavailable
            }
            reply.setParam(result, forKeyword: keyDirectObject)
        }
        return reply
    })
    func toggle(_ validate: () -> Bool = { true }) throws -> Bool {
        try connection.toggle(in: directory, validate: validate)
    }
    func reject(_ expected: FinderPathBarServiceError, validate: () -> Bool = { true }) throws {
        let count = writes.count
        do {
            _ = try toggle(validate)
            try require(false, "Unexpected path bar success")
        } catch let error as FinderPathBarServiceError {
            try require(error == expected, "Unexpected path bar error")
        }
        try require(writes.count == count + (expected == .unconfirmed ? 1 : 0), "Unexpected path bar write")
    }

    try reject(.authorizedRetry)
    authorization = OSStatus(errAEEventNotPermitted)
    try reject(.denied)
    try require(eventCount == 0 && requests == [false, true, false], "Authorization replayed a stale click")
    authorization = noErr
    try require(try toggle(), "Hidden path bar was not shown")
    try require(try !toggle(), "Visible path bar was not hidden")
    visible = true // Changed by the native Finder menu.
    try require(try !toggle(), "External change was ignored")
    try require(writes == [true, false, false] && visibilityReads == 6, "Expected live reads and confirmations")
    try reject(.stale) { false }
    try reject(.stale) { windowID = 312; return true }
    windowID = 311
    try reject(.stale) { location = "file:///Volumes/QA%20Disk/Other/"; return true }
    location = url
    windowClass = 0x69776e64 // iwnd
    try reject(.stale)
    windowClass = browser
    collapsed = true
    try reject(.stale)
    collapsed = false
    malformed = true
    try reject(.unavailable)
    malformed = false
    replyError = Int32(errAENoSuchObject)
    try reject(.stale)
    replyError = Int32(errAEEventNotPermitted)
    try reject(.denied)
    replyError = 0
    ignoreWrites = true
    try reject(.unconfirmed)
    ignoreWrites = false
    loseWriteReply = true
    try reject(.unconfirmed)
    try require(visible, "A lost reply caused an additional toggle")
}
