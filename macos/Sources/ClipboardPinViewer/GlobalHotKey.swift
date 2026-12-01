import Carbon

// Uses the RegisterEventHotKey lifecycle also used by soffes/HotKey (MIT).
// No event tap, keyboard monitoring, or Accessibility authorization is needed.
final class GlobalHotKey {
    private var reference: EventHotKeyRef?
    private var handler: EventHandlerRef?
    var onPress: (() -> Void)?

    init() throws {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        let installed = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let context, let event else { return OSStatus(eventNotHandledErr) }
            var identifier = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                          EventParamType(typeEventHotKeyID), nil,
                                          MemoryLayout<EventHotKeyID>.size, nil, &identifier)
            guard status == noErr, identifier.signature == 0x4350564D, identifier.id == 1 else {
                return OSStatus(eventNotHandledErr)
            }
            Unmanaged<GlobalHotKey>.fromOpaque(context).takeUnretainedValue().onPress?()
            return noErr
        }, 1, &type, pointer, &handler)
        guard installed == noErr else { throw HotKeyError(status: installed) }
        let identifier = EventHotKeyID(signature: 0x4350564D, id: 1)
        let registered = RegisterEventHotKey(UInt32(kVK_F1), 0, identifier,
                                              GetApplicationEventTarget(), 0, &reference)
        guard registered == noErr else {
            if let handler { RemoveEventHandler(handler) }
            handler = nil
            throw HotKeyError(status: registered)
        }
    }

    deinit {
        if let reference { UnregisterEventHotKey(reference) }
        if let handler { RemoveEventHandler(handler) }
    }
}

struct HotKeyError: Error { let status: OSStatus }
