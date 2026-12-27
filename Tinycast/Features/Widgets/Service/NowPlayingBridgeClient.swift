import Foundation

/// Runs the bundled MediaRemote bridge under `/usr/bin/perl`, one call at a time, off main.
enum NowPlayingBridgeClient {
    enum Command: Int32 {
        case togglePlayPause = 2
        case next = 4
        case previous = 5
    }

    /// Loads the bridge and calls one of its two exported functions; anything else exits non-zero.
    private static let loader = """
        use DynaLoader;
        my ($library, $function) = @ARGV;
        exit 2 unless $function =~ /^tinycast_now_playing_(get|send)$/;
        my $handle = DynaLoader::dl_load_file($library, 0) or exit 2;
        my $symbol = DynaLoader::dl_find_symbol($handle, $function) or exit 2;
        DynaLoader::dl_install_xsub("main::run", $symbol);
        main::run();
        """

    private static let library: URL? = {
        let url = Bundle.main.bundleURL.appending(path: "Contents/Helpers/libNowPlayingBridge.dylib")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }()

    private static let queue = DispatchQueue(label: "Tinycast.NowPlaying.bridge", qos: .utility)
    private static let timeout: DispatchTimeInterval = .seconds(3)

    static func read() async -> NowPlayingSystemReading {
        guard let output = await run("tinycast_now_playing_get", environment: [:]) else {
            return .unreadable
        }
        return .parse(output, now: Date())
    }

    static func send(_ command: Command) async {
        _ = await run(
            "tinycast_now_playing_send",
            environment: ["TINYCAST_NOW_PLAYING_COMMAND": String(command.rawValue)])
    }

    private static func run(_ function: String, environment: [String: String]) async -> Data? {
        guard let library else { return nil }
        return await withCheckedContinuation { continuation in
            queue.async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
                process.arguments = ["-e", loader, library.path, function]
                process.environment = environment
                let output = Pipe()
                process.standardOutput = output
                process.standardError = FileHandle.nullDevice
                guard let exit = try? process.runObservingExit() else {
                    continuation.resume(returning: nil)
                    return
                }
                // `terminate()` is a no-op once Foundation has reaped the child, unlike a raw pid.
                let deadline = DispatchWorkItem { process.terminate() }
                DispatchQueue.global(qos: .utility).asyncAfter(
                    deadline: .now() + timeout, execute: deadline)
                // Read before waiting: artwork can outgrow the pipe's buffer and stall the exit.
                let data = (try? output.fileHandleForReading.readToEnd()) ?? Data()
                exit.wait()
                deadline.cancel()
                continuation.resume(returning: process.terminationStatus == 0 ? data : nil)
            }
        }
    }
}
