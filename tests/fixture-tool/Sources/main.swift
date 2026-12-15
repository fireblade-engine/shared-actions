// The fixture tool: prints its usage for --help.
print(CommandLine.arguments.dropFirst().first == "--help" ? "usage: ftool [--help]" : "ftool")
