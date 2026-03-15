import Foundation

struct Manifest: Decodable {
    let version: String
    let binary: BinaryConfig
    let sandbox: SandboxConfig
}

struct BinaryConfig: Decodable {
    let path: String
}

struct SandboxConfig: Decodable {
    let filesystem: FilesystemRules
    let process: ProcessRules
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
            "  sandbox:",
            "    filesystem:",
            "      readable:",
        ]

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
