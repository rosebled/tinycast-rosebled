import Foundation

// Loaded by `/usr/bin/perl`, which may read MediaRemote where Tinycast may not; see NOTICE.md.

private typealias InfoCompletion = @convention(block) (NSDictionary?) -> Void
private typealias GetInfo = @convention(c) (DispatchQueue, @escaping InfoCompletion) -> Void
private typealias PlayingCompletion = @convention(block) (Bool) -> Void
private typealias GetIsPlaying = @convention(c) (DispatchQueue, @escaping PlayingCompletion) -> Void
private typealias ClientCompletion = @convention(block) (AnyObject?) -> Void
private typealias GetClient = @convention(c) (DispatchQueue, @escaping ClientCompletion) -> Void
private typealias ClientBundleIdentifier = @convention(c) (AnyObject) -> Unmanaged<CFString>?
private typealias SendCommand = @convention(c) (Int32, NSDictionary?) -> Bool

/// One value written by a MediaRemote callback and read once the wait is over.
private final class Slot<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: Value?

    var value: Value? { lock.withLock { stored } }

    func set(_ value: Value?) { lock.withLock { stored = value } }
}

private struct MediaRemote {
    let bundle: CFBundle
    let queue = DispatchQueue(label: "Tinycast.NowPlayingBridge")

    init?() {
        let url = URL(fileURLWithPath: "/System/Library/PrivateFrameworks/MediaRemote.framework")
        guard let bundle = CFBundleCreate(kCFAllocatorDefault, url as CFURL) else { return nil }
        self.bundle = bundle
    }

    func function<T>(_ name: String, as type: T.Type) -> T? {
        guard let pointer = CFBundleGetFunctionPointerForName(bundle, name as CFString) else {
            return nil
        }
        return unsafeBitCast(pointer, to: type)
    }

    /// The framework's own key, falling back to its symbol name, which is also its value today.
    func key(_ name: String) -> String {
        guard let pointer = CFBundleGetDataPointerForName(bundle, name as CFString) else {
            return name
        }
        let reference = pointer.assumingMemoryBound(to: Unmanaged<CFString>?.self).pointee
        return reference.map { $0.takeUnretainedValue() as String } ?? name
    }
}

private let timeout = DispatchTimeInterval.seconds(2)

private func wait(_ group: DispatchGroup) -> Bool {
    group.wait(timeout: .now() + timeout) == .success
}

private func write(_ text: String) {
    FileHandle.standardOutput.write(Data((text + "\n").utf8))
}

/// Prints the now playing item as one JSON object, or `null` when nothing is playing.
@_cdecl("tinycast_now_playing_get")
public func nowPlayingGet(_ interpreter: UnsafeMutableRawPointer?, _ cv: UnsafeMutableRawPointer?) {
    guard let remote = MediaRemote(),
        let getInfo = remote.function("MRMediaRemoteGetNowPlayingInfo", as: GetInfo.self),
        let getIsPlaying = remote.function(
            "MRMediaRemoteGetNowPlayingApplicationIsPlaying", as: GetIsPlaying.self)
    else {
        exit(3)
    }
    let info = Slot<NSDictionary>()
    let isPlaying = Slot<Bool>()
    let client = Slot<String>()
    let group = DispatchGroup()
    group.enter()
    getInfo(remote.queue) { result in
        info.set(result)
        group.leave()
    }
    group.enter()
    getIsPlaying(remote.queue) { playing in
        isPlaying.set(playing)
        group.leave()
    }
    if let getClient = remote.function("MRMediaRemoteGetNowPlayingClient", as: GetClient.self),
        let bundleIdentifier = remote.function(
            "MRNowPlayingClientGetBundleIdentifier", as: ClientBundleIdentifier.self)
    {
        group.enter()
        getClient(remote.queue) { found in
            if let found {
                let parent = Selector(("parentApplicationBundleIdentifier"))
                let parentID =
                    found.responds(to: parent)
                    ? found.perform(parent)?.takeUnretainedValue() as? String : nil
                client.set(parentID ?? bundleIdentifier(found)?.takeUnretainedValue() as String?)
            }
            group.leave()
        }
    }
    guard wait(group) else { exit(4) }
    guard let information = info.value,
        let title = information[remote.key("kMRMediaRemoteNowPlayingInfoTitle")] as? String,
        !title.isEmpty
    else {
        write("null")
        return
    }
    var payload: [String: Any] = ["title": title, "playing": isPlaying.value ?? false]
    if let artist = information[remote.key("kMRMediaRemoteNowPlayingInfoArtist")] as? String {
        payload["artist"] = artist
    }
    // A live stream reports an infinite duration, which JSON cannot carry.
    let numbers: [(String, String)] = [
        ("duration", "kMRMediaRemoteNowPlayingInfoDuration"),
        ("elapsed", "kMRMediaRemoteNowPlayingInfoElapsedTime"),
        ("rate", "kMRMediaRemoteNowPlayingInfoPlaybackRate"),
    ]
    for (name, key) in numbers {
        if let value = (information[remote.key(key)] as? NSNumber)?.doubleValue, value.isFinite {
            payload[name] = value
        }
    }
    if let stamp = information[remote.key("kMRMediaRemoteNowPlayingInfoTimestamp")] as? Date,
        stamp.timeIntervalSince1970.isFinite
    {
        payload["timestamp"] = stamp.timeIntervalSince1970
    }
    if let artwork = information[remote.key("kMRMediaRemoteNowPlayingInfoArtworkData")] as? Data {
        payload["artwork"] = artwork.base64EncodedString()
    }
    if let bundleIdentifier = client.value { payload["bundleIdentifier"] = bundleIdentifier }
    guard JSONSerialization.isValidJSONObject(payload),
        let data = try? JSONSerialization.data(withJSONObject: payload)
    else {
        exit(5)
    }
    write(String(decoding: data, as: UTF8.self))
}

/// Sends the MediaRemote command named by `TINYCAST_NOW_PLAYING_COMMAND` to the playing app.
@_cdecl("tinycast_now_playing_send")
public func nowPlayingSend(_ interpreter: UnsafeMutableRawPointer?, _ cv: UnsafeMutableRawPointer?) {
    guard let raw = ProcessInfo.processInfo.environment["TINYCAST_NOW_PLAYING_COMMAND"],
        let command = Int32(raw), [2, 4, 5].contains(command),
        let remote = MediaRemote(),
        let send = remote.function("MRMediaRemoteSendCommand", as: SendCommand.self)
    else {
        exit(3)
    }
    guard send(command, nil) else { exit(4) }
    // The command is asynchronous; one round trip lets it land before the process exits.
    if let getIsPlaying = remote.function(
        "MRMediaRemoteGetNowPlayingApplicationIsPlaying", as: GetIsPlaying.self)
    {
        let group = DispatchGroup()
        group.enter()
        getIsPlaying(remote.queue) { _ in group.leave() }
        _ = wait(group)
    }
    write("ok")
}
