import Foundation

enum SigningPolicy {
    static func verifyIfNeeded(for manifest: Manifest) throws {
        guard let signing = manifest.signing else {
            return
        }

        let codeSignature = try CodeSignVerifier.verify(binaryPath: manifest.binary.path)

        if signing.requireSigned && !codeSignature.isValid {
            throw DarwinBoxError.signingPolicyFailed(
                path: manifest.binary.path,
                reason: codeSignature.reason ?? "Binary is not validly signed"
            )
        }

        if (!signing.allowedIdentities.isEmpty || !signing.allowedTeamIDs.isEmpty) && !codeSignature.isValid {
            throw DarwinBoxError.signingPolicyFailed(
                path: manifest.binary.path,
                reason: codeSignature.reason ?? "Binary signature is invalid"
            )
        }

        if !signing.allowedIdentities.isEmpty {
            guard let signingIdentifier = codeSignature.signingIdentifier else {
                throw DarwinBoxError.signingPolicyFailed(
                    path: manifest.binary.path,
                    reason: "Binary does not have a signing identifier"
                )
            }

            guard signing.allowedIdentities.contains(signingIdentifier) else {
                throw DarwinBoxError.signingPolicyFailed(
                    path: manifest.binary.path,
                    reason: "Signing identifier \(signingIdentifier) is not allowed"
                )
            }
        }

        if !signing.allowedTeamIDs.isEmpty {
            guard let teamID = codeSignature.teamID else {
                throw DarwinBoxError.signingPolicyFailed(
                    path: manifest.binary.path,
                    reason: "Binary does not have a team ID"
                )
            }

            guard signing.allowedTeamIDs.contains(teamID) else {
                throw DarwinBoxError.signingPolicyFailed(
                    path: manifest.binary.path,
                    reason: "Team ID \(teamID) is not allowed"
                )
            }
        }
    }
}
