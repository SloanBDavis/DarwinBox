import Foundation
import libdarwinbox

struct CodeSignatureInfo {
    let path: String
    let isSigned: Bool
    let isValid: Bool
    let isTrusted: Bool
    let signingIdentifier: String?
    let teamID: String?
    let reason: String?

    var prettyDescription: String {
        [
            "Code Signature",
            "  path: \(path)",
            "  signed: \(isSigned)",
            "  valid: \(isValid)",
            "  trustedBySystem: \(isTrusted)",
            "  signingIdentifier: \(signingIdentifier ?? "(none)")",
            "  teamID: \(teamID ?? "(none)")",
            "  reason: \(reason ?? "(none)")",
        ].joined(separator: "\n")
    }
}

enum CodeSignVerifier {
    static func verify(binaryPath: String) throws -> CodeSignatureInfo {
        try binaryPath.withCString { binaryPathPointer in
            var result = db_codesign_result_t()
            let status = db_codesign_verify(binaryPathPointer, &result)

            defer {
                db_codesign_result_free(&result)
            }

            if status != 0 {
                let reason = result.error_message.map { String(cString: $0) } ?? "Unknown verification error"
                throw DarwinBoxError.codeSignCheckFailed(path: binaryPath, reason: reason)
            }

            return CodeSignatureInfo(
                path: binaryPath,
                isSigned: result.is_signed != 0,
                isValid: result.is_valid != 0,
                isTrusted: result.is_trusted != 0,
                signingIdentifier: result.signing_identifier.map { String(cString: $0) },
                teamID: result.team_id.map { String(cString: $0) },
                reason: result.error_message.map { String(cString: $0) }
            )
        }
    }
}
