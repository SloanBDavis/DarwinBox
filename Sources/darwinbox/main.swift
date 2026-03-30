import Foundation

enum DarwinBoxCommand: String {
    case inspect
    case run
    case verify
}

struct DarwinBoxCLI {
    static func main(arguments: [String]) -> Int32 {
        let commandName = URL(fileURLWithPath: arguments.first ?? "darwinbox").lastPathComponent
        let args = Array(arguments.dropFirst())

        guard let firstArg = args.first else {
            printHelp(commandName: commandName)
            return EXIT_SUCCESS
        }

        guard let command = DarwinBoxCommand(rawValue: firstArg) else {
            fputs("Unknown command: \(firstArg)\n\n", stderr)
            printHelp(commandName: commandName)
            return EXIT_FAILURE
        }

        let commandArguments = Array(args.dropFirst())

        do {
            switch command {
            case .inspect:
                let manifestPath = try requireArgument(
                    for: "inspect",
                    named: "manifest-path",
                    from: commandArguments,
                    commandName: commandName
                )
                let manifest = try ManifestParser.parse(at: manifestPath)
                let sandboxProfile = try SandboxProfileRenderer.render(for: manifest)
                print(manifest.prettyDescription)
                print("")
                print("Sandbox Policy")
                print(sandboxProfile)
            case .run:
                let manifestPath = try requireArgument(
                    for: "run",
                    named: "manifest-path",
                    from: commandArguments,
                    commandName: commandName
                )
                let manifest = try ManifestParser.parse(at: manifestPath)
                try SigningPolicy.verifyIfNeeded(for: manifest)
                let sandboxProfile = try SandboxProfileRenderer.render(for: manifest)
                return try ProcessLauncher.run(
                    binaryPath: manifest.binary.path,
                    arguments: Array(commandArguments.dropFirst()),
                    sandboxProfile: sandboxProfile
                )
            case .verify:
                let binaryPath = try requireArgument(
                    for: "verify",
                    named: "binary-path",
                    from: commandArguments,
                    commandName: commandName
                )
                let codeSignature = try CodeSignVerifier.verify(binaryPath: binaryPath)
                print(codeSignature.prettyDescription)
                return codeSignature.isValid ? EXIT_SUCCESS : EXIT_FAILURE
            }
        } catch {
            fputs("\(error.localizedDescription)\n", stderr)
            return EXIT_FAILURE
        }

        return EXIT_SUCCESS
    }

    private static func printHelp(commandName: String) {
        let help = """
        DarwinBox

        A macOS-native sandbox runner for experimenting with restricted process launches.

        Usage:
          \(commandName) <command> [arguments]

        Commands:
          inspect    Parse a manifest and print its sandbox policy
          run        Launch a program inside a restricted environment
          verify     Check a binary before launch
        """

        print(help)
    }

    private static func requireArgument(
        for command: String,
        named argumentName: String,
        from arguments: [String],
        commandName: String
    ) throws -> String {
        guard let first = arguments.first else {
            throw DarwinBoxError.missingArgument(usage: "\(commandName) \(command) <\(argumentName)>")
        }

        return first
    }
}

exit(DarwinBoxCLI.main(arguments: CommandLine.arguments))
