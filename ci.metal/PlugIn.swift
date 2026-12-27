import Foundation
import PackagePlugin

@main
struct PlugIn: BuildToolPlugin {
	private static let xcrun: URL? = {
		let url = URL(filePath: "/usr/bin/xcrun")
		guard FileManager.default.isExecutableFile(atPath: url.path(percentEncoded: false)) else {
			return nil
		}
		let probe = Process()
		probe.executableURL = url
		probe.arguments = ["--find", "metal"]
		probe.standardOutput = FileHandle.nullDevice
		probe.standardError = FileHandle.nullDevice
		do {
			try probe.run()
			probe.waitUntilExit()
			return probe.terminationStatus == 0 ? url : nil
		} catch {
			return nil
		}
	}()

	func createBuildCommands(directory: URL, sources: Array<URL>) -> Array<Command> {
		guard !sources.isEmpty, let xcrun = Self.xcrun else { return .init() }
		let output = directory.appending(component: "ci").appendingPathExtension("metallib")
		let moduleCache = directory.appending(component: "ModuleCache")
		return [
			.buildCommand(
				displayName: "xcrun metal -fcikernel",
				executable: xcrun,
				arguments: [
					"metal",
					"-fmodules-cache-path=\(moduleCache.path(percentEncoded: false))",
					"-fcikernel",
					"-o",
					output.path(percentEncoded: false),
				] + sources.map { $0.path(percentEncoded: false) },
				environment: [:],
				inputFiles: sources,
				outputFiles: [output]
			)
		]
	}

	func createBuildCommands(context: PluginContext, target: Target) async throws -> Array<Command> {
		guard let target = target as? SourceModuleTarget else { return .init() }
		return createBuildCommands(
			directory: context.pluginWorkDirectoryURL,
			sources: target.sourceFiles(withSuffix: "ci.metal").map(\.url)
		)
	}
}

#if canImport(XcodeProjectPlugin)
import XcodeProjectPlugin

extension PlugIn: XcodeBuildToolPlugin {
	func createBuildCommands(context: XcodePluginContext, target: XcodeTarget) throws -> Array<Command> {
		createBuildCommands(
			directory: context.pluginWorkDirectoryURL,
			sources: target.inputFiles.map(\.url).filter {
				$0.lastPathComponent.hasSuffix(".ci.metal")
			}
		)
	}
}
#endif
