import Foundation

enum DarwinBoxCommand: String {
    case inspect
    case run
    case verify
}

struct DarwinBoxCLI {
    static func main(arguments: [String]) -> Int32 {
        let commandName = (arguments.first as NSString?)?.lastPathComponent ?? "darwinbox"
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

        switch command {
        case .inspect:
            print("`inspect` is not wired up yet.")
        case .run:
            print("`run` is not wired up yet.")
        case .verify:
            print("`verify` is not wired up yet.")
        }

        return EXIT_SUCCESS
    }

    private static func printHelp(commandName: String) {
        let help = """
        DarwinBox

        A macOS-native sandbox runner for experimenting with restricted process launches.

        Usage:
          \(commandName) <command>

        Commands:
          inspect    Parse a manifest and print the sandbox policy
          run        Launch a program inside a restricted environment
          verify     Check a binary before launch
        """

        print(help)
    }
}

exit(DarwinBoxCLI.main(arguments: CommandLine.arguments))
