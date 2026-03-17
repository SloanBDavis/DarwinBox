import Foundation
import libdarwinbox

enum ProcessLauncher {
    static func run(binaryPath: String, arguments: [String], sandboxProfile: String) throws -> Int32 {
        let argv = [binaryPath] + arguments

        return try binaryPath.withCString { binaryPathPointer in
            try sandboxProfile.withCString { sandboxProfilePointer in
                try withNullTerminatedCStringArray(argv) { argvPointer in
                    var result = db_launch_result_t()
                    var errorMessage: UnsafeMutablePointer<CChar>? = nil
                    let status = db_launch(
                        binaryPathPointer,
                        argvPointer,
                        sandboxProfilePointer,
                        &result,
                        &errorMessage
                    )

                    defer {
                        if let errorMessage {
                            db_launch_error_free(errorMessage)
                        }
                    }

                    if status != 0 {
                        let reason = errorMessage.map { String(cString: $0) } ?? "Unknown launch failure"
                        throw DarwinBoxError.launchFailed(reason: reason)
                    }

                    if result.was_signaled != 0 {
                        return Int32(128 + result.terminating_signal)
                    }

                    return Int32(result.exit_status)
                }
            }
        }
    }

    private static func withNullTerminatedCStringArray<Result>(
        _ strings: [String],
        _ body: (UnsafePointer<UnsafePointer<CChar>?>?) throws -> Result
    ) throws -> Result {
        var storage: [UnsafeMutablePointer<CChar>?] = []
        storage.reserveCapacity(strings.count)

        for string in strings {
            guard let copy = strdup(string) else {
                storage.forEach { free($0) }
                throw DarwinBoxError.launchFailed(reason: "Failed to prepare process arguments")
            }

            storage.append(copy)
        }

        defer {
            storage.forEach { free($0) }
        }

        var pointers = storage.map { UnsafePointer($0) }
        pointers.append(nil)

        return try pointers.withUnsafeBufferPointer { buffer in
            try body(buffer.baseAddress)
        }
    }
}
