import Foundation

struct Manifest: Decodable {
    let version: String
    let binary: BinaryConfig
    let signing: SigningConfig?
    let sandbox: SandboxConfig
}

struct BinaryConfig: Decodable {
    let path: String
}

struct SandboxConfig: Decodable {
    let filesystem: FilesystemRules
    let process: ProcessRules
}

struct SigningConfig: Decodable {
    let requireSigned: Bool
    let allowedTeamIDs: [String]
    let allowedIdentities: [String]

    private enum CodingKeys: String, CodingKey {
        case requireSigned
        case allowedTeamIDs
        case allowedIdentities
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        requireSigned = try container.decodeIfPresent(Bool.self, forKey: .requireSigned) ?? false
        allowedTeamIDs = try container.decodeIfPresent([String].self, forKey: .allowedTeamIDs) ?? []
        allowedIdentities = try container.decodeIfPresent([String].self, forKey: .allowedIdentities) ?? []
    }
}

struct FilesystemRules: Decodable {
    let readable: [String]
    let writable: [String]
}

struct ProcessRules: Decodable {
    let allowFork: Bool
}

extension Manifest {
    var prettyDescription: String {
        var lines = [
            "Manifest",
            "  version: \(version)",
            "  binary:",
            "    path: \(binary.path)",
        ]

        if let signing {
            lines.append("  signing:")
            lines.append("    requireSigned: \(signing.requireSigned)")
            lines.append("    allowedTeamIDs:")
            lines.append(contentsOf: formattedList(signing.allowedTeamIDs, indent: "      "))
            lines.append("    allowedIdentities:")
            lines.append(contentsOf: formattedList(signing.allowedIdentities, indent: "      "))
        }

        lines.append("  sandbox:")
        lines.append("    filesystem:")
        lines.append("      readable:")
        lines.append(contentsOf: formattedList(filesystem.readable, indent: "        "))
        lines.append("      writable:")
        lines.append(contentsOf: formattedList(filesystem.writable, indent: "        "))
        lines.append("    process:")
        lines.append("      allowFork: \(sandbox.process.allowFork)")

        return lines.joined(separator: "\n")
    }

    private var filesystem: FilesystemRules {
        sandbox.filesystem
    }

    private func formattedList(_ values: [String], indent: String) -> [String] {
        guard values.isEmpty == false else {
            return ["\(indent)(none)"]
        }

        return values.map { "\(indent)- \($0)" }
    }
}
