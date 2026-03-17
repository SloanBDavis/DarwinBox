import Foundation
import libdarwinbox

enum SandboxProfileRenderer {
    static func render(for manifest: Manifest) throws -> String {
        try withCopiedCStringArray(manifest.sandbox.filesystem.readable) { readablePaths, readableCount in
            try withCopiedCStringArray(manifest.sandbox.filesystem.writable) { writablePaths, writableCount in
                guard let rawProfile = db_sandbox_profile_render(
                    readablePaths,
                    readableCount,
                    writablePaths,
                    writableCount,
                    manifest.sandbox.process.allowFork ? 1 : 0
                ) else {
                    throw DarwinBoxError.sandboxProfileGenerationFailed
                }

                defer {
                    db_sandbox_profile_free(rawProfile)
                }

                return String(cString: rawProfile)
            }
        }
    }

    private static func withCopiedCStringArray<Result>(
        _ strings: [String],
        _ body: (UnsafePointer<UnsafePointer<CChar>?>?, Int) throws -> Result
    ) throws -> Result {
        // The C API needs stable, NUL-terminated strings for the duration of the call.
        var storage: [UnsafeMutablePointer<CChar>?] = []
        storage.reserveCapacity(strings.count)

        for string in strings {
            guard let copy = strdup(string) else {
                storage.forEach { free($0) }
                throw DarwinBoxError.sandboxProfileGenerationFailed
            }

            storage.append(copy)
        }

        defer {
            storage.forEach { free($0) }
        }

        let pointers = storage.map { UnsafePointer($0) }

        return try pointers.withUnsafeBufferPointer { buffer in
            try body(buffer.baseAddress, buffer.count)
        }
    }
}
