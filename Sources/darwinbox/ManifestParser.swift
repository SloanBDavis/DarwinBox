import Foundation

enum DarwinBoxError: LocalizedError {
    case missingArgument(usage: String)
    case readFailed(path: String, underlying: Error)
    case invalidManifest(path: String, reason: String)
    case sandboxProfileGenerationFailed
    case launchFailed(reason: String)
    case codeSignCheckFailed(path: String, reason: String)
    case signingPolicyFailed(path: String, reason: String)

    var errorDescription: String? {
        switch self {
        case let .missingArgument(usage):
            return "Missing required argument.\nUsage: \(usage)"
        case let .readFailed(path, underlying):
            return "Failed to read manifest at \(path): \(underlying.localizedDescription)"
        case let .invalidManifest(path, reason):
            return "Invalid manifest at \(path): \(reason)"
        case .sandboxProfileGenerationFailed:
            return "Failed to generate a sandbox profile from the manifest"
        case let .launchFailed(reason):
            return "Failed to launch process: \(reason)"
        case let .codeSignCheckFailed(path, reason):
            return "Failed to inspect code signature for \(path): \(reason)"
        case let .signingPolicyFailed(path, reason):
            return "Signing policy rejected \(path): \(reason)"
        }
    }
}

enum ManifestParser {
    static func parse(at path: String) throws -> Manifest {
        let fileURL = URL(fileURLWithPath: path)
        let data: Data

        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            throw DarwinBoxError.readFailed(path: path, underlying: error)
        }

        do {
            let manifest = try JSONDecoder().decode(Manifest.self, from: data)
            try validate(manifest, path: path)
            return manifest
        } catch let error as DarwinBoxError {
            throw error
        } catch let error as DecodingError {
            throw DarwinBoxError.invalidManifest(path: path, reason: describe(error))
        } catch {
            throw DarwinBoxError.invalidManifest(path: path, reason: error.localizedDescription)
        }
    }

    private static func validate(_ manifest: Manifest, path: String) throws {
        if manifest.version.isEmpty {
            throw DarwinBoxError.invalidManifest(path: path, reason: "`version` cannot be empty")
        }

        if manifest.binary.path.isEmpty {
            throw DarwinBoxError.invalidManifest(path: path, reason: "`binary.path` cannot be empty")
        }

        if let signing = manifest.signing {
            if signing.requireSigned == false &&
                signing.allowedTeamIDs.isEmpty &&
                signing.allowedIdentities.isEmpty {
                throw DarwinBoxError.invalidManifest(
                    path: path,
                    reason: "`signing` must specify `requireSigned`, `allowedTeamIDs`, or `allowedIdentities`"
                )
            }
        }
    }

    private static func describe(_ error: DecodingError) -> String {
        switch error {
        case let .keyNotFound(key, context):
            return "Missing key `\(key.stringValue)` at \(codingPath(context.codingPath))"
        case let .typeMismatch(type, context):
            return "Expected \(type) at \(codingPath(context.codingPath)): \(context.debugDescription)"
        case let .valueNotFound(type, context):
            return "Missing \(type) at \(codingPath(context.codingPath)): \(context.debugDescription)"
        case let .dataCorrupted(context):
            return "Malformed JSON near \(codingPath(context.codingPath)): \(context.debugDescription)"
        @unknown default:
            return "Manifest format could not be decoded"
        }
    }

    private static func codingPath(_ path: [CodingKey]) -> String {
        guard path.isEmpty == false else {
            return "root"
        }

        return path.map(\.stringValue).joined(separator: ".")
    }
}
