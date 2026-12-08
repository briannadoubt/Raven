import ArgumentParser
import Foundation

struct BuildCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "build",
        abstract: "Build a Raven project for production"
    )

    @Option(name: .shortAndLong, help: "The input SwiftUI project directory")
    var input: String?

    @Option(name: .shortAndLong, help: "The output directory for built files")
    var output: String?

    @Flag(name: .long, help: "Enable verbose logging")
    var verbose: Bool = false

    @Flag(name: .long, help: "Build in debug mode (default is release)")
    var debug: Bool = false

    @Flag(name: .long, help: "Optimize WASM binary with wasm-opt (requires binaryen)")
    var optimize: Bool = false

    @Flag(name: .long, help: "Use -Osize optimization for smallest binary size")
    var optimizeSize: Bool = false

    @Flag(name: .long, inversion: .prefixedNo, help: "Strip debug symbols with wasm-strip (requires wabt)")
    var stripDebug: Bool = true

    @Flag(name: .long, help: "Generate Brotli compressed bundle (.br)")
    var compress: Bool = false

    @Flag(name: .long, inversion: .prefixedNo, help: "Show detailed bundle size report")
    var reportSize: Bool = true

    func run() async throws {
        let startTime = Date()

        // Resolve paths
        let inputPath = resolveInputPath()
        let outputPath = resolveOutputPath()

        print("Building Raven project...")
        if verbose {
            print("  Input: \(inputPath)")
            print("  Output: \(outputPath)")
            print("  Configuration: \(debug ? "debug" : (optimizeSize ? "size" : "release"))")
            print("  Optimize: \(optimize)")
            print("  Strip debug: \(stripDebug)")
            print("  Compress: \(compress)")
        }

        // Determine number of steps (for progress output)
        // Base: validate, compile, copy wasm, copy assets, compile catalogs, prepare index, finalize.
        var stepCount = 7
        if stripDebug && !debug { stepCount += 1 }
        if optimize { stepCount += 1 }
        if compress { stepCount += 1 }
        if reportSize { stepCount += 1 }
        let totalSteps = stepCount

        // Step 1: Validate project structure
        print("\n[1/\(totalSteps)] Validating project structure...")
        try validateProjectStructure(at: inputPath)

        // Step 2: Compile Swift to WASM
        print("[2/\(totalSteps)] Compiling Swift to WASM...")
        let wasmPath = try await compileToWasm(projectPath: inputPath, outputPath: outputPath)

        // Step 3: Copy WASM to dist/
        var currentStep = 3
        print("[\(currentStep)/\(totalSteps)] Copying WASM binary...")
        let wasmOutputPath = (outputPath as NSString).appendingPathComponent("app.wasm")
        try copyWasmBinary(from: wasmPath.path, to: wasmOutputPath)

        // Step 4: Strip debug symbols (if requested)
        if stripDebug && !debug {
            currentStep += 1
            print("[\(currentStep)/\(totalSteps)] Stripping debug symbols...")
            try stripDebugSymbols(at: wasmOutputPath)
        }

        // Step 5: Optimize WASM (if requested)
        if optimize {
            currentStep += 1
            print("[\(currentStep)/\(totalSteps)] Optimizing WASM binary...")
            try await optimizeWasm(at: wasmOutputPath)
        }

        // Step 6: Copy Public/ assets to dist/
        currentStep += 1
        print("[\(currentStep)/\(totalSteps)] Copying assets...")
        try bundleAssets(from: inputPath, to: outputPath, productWasm: wasmPath.lastPathComponent)

        // Step 7: Compile asset catalogs (app + dependencies) into dist/
        currentStep += 1
        print("[\(currentStep)/\(totalSteps)] Compiling asset catalogs...")
        let assetResult = try compileAssetCatalogs(projectPath: inputPath, outputPath: outputPath)

        // Step 8: Ensure index.html exists and includes the asset manifest injection
        currentStep += 1
        print("[\(currentStep)/\(totalSteps)] Preparing index.html...")
        try ensureIndexHTML(outputPath: outputPath, projectPath: inputPath, assetInjectionScript: assetResult.injectionScript)

        // Step 8: Compress (if requested)
        if compress {
            currentStep += 1
            print("[\(currentStep)/\(totalSteps)] Compressing bundle...")
            try compressBundle(at: wasmOutputPath)
        }

        // Step 9: Generate bundle size report (if requested)
        if reportSize {
            currentStep += 1
            print("[\(currentStep)/\(totalSteps)] Analyzing bundle size...")
            try await analyzeBundleSize(at: wasmOutputPath)
        }

        // Final step: Show success message
        currentStep += 1
        print("[\(currentStep)/\(totalSteps)] Finalizing build...")

        let duration = Date().timeIntervalSince(startTime)

        // Get WASM file size
        let wasmSize = try? FileManager.default.attributesOfItem(atPath: wasmOutputPath)[.size] as? Int64
        printSuccessSummary(
            outputPath: outputPath,
            wasmSize: wasmSize ?? 0,
            duration: duration
        )
    }

    // MARK: - Build Steps

    private func validateProjectStructure(at path: String) throws {
        let fileManager = FileManager.default

        // Check if directory exists
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            throw BuildError.invalidInput("Input path is not a directory: \(path)")
        }

        // Check for Package.swift
        let packagePath = (path as NSString).appendingPathComponent("Package.swift")
        guard fileManager.fileExists(atPath: packagePath) else {
            throw BuildError.invalidProject("No Package.swift found. Is this a Swift package?")
        }

        if verbose {
            print("  ✓ Project structure is valid")
        }
    }

    private func compileToWasm(projectPath: String, outputPath: String) async throws -> URL {
        let sourceDir = URL(fileURLWithPath: projectPath)
        let outputDir = URL(fileURLWithPath: outputPath)

        // Determine optimization level based on flags
        let optimizationLevel: BuildConfig.OptimizationLevel
        if debug {
            optimizationLevel = .debug
        } else if optimizeSize {
            optimizationLevel = .size
        } else {
            optimizationLevel = .release
        }

        let config = BuildConfig(
            sourceDirectory: sourceDir,
            outputDirectory: outputDir,
            optimizationLevel: optimizationLevel,
            verbose: verbose,
            executableTargetName: try WasmCompiler.detectExecutableProduct(in: sourceDir)
        )

        let compiler = WasmCompiler(config: config)

        let wasmPath = try await compiler.compile()

        if verbose {
            let fileSize = try? FileManager.default.attributesOfItem(atPath: wasmPath.path)[.size] as? Int64
            if let size = fileSize {
                print("  ✓ Compilation complete (\(formatBytes(size)))")
            }
        }

        return wasmPath
    }

    private func copyWasmBinary(from source: String, to destination: String) throws {
        let fileManager = FileManager.default

        if fileManager.fileExists(atPath: destination) {
            try fileManager.removeItem(atPath: destination)
        }

        try fileManager.copyItem(atPath: source, toPath: destination)

        // Clean up temp file
        if source.contains(".temp.wasm") {
            try? fileManager.removeItem(atPath: source)
        }

        if verbose {
            print("  ✓ WASM binary copied to \(destination)")
        }
    }

    private func bundleAssets(from inputPath: String, to outputPath: String, productWasm: String) throws {
        let publicPath = resolvePublicDirectory(in: inputPath)
        let bundler = AssetBundler(verbose: verbose)

        // The dev server stages its binary beside static assets. Always ship the compiled release.
        let result = try bundler.bundleAssets(from: publicPath, to: outputPath, excludingRootFiles: ["app.wasm", productWasm])
        let files = FileManager.default
        let site = URL(fileURLWithPath: publicPath)
        if productWasm != "app.wasm",
           files.fileExists(atPath: site.appendingPathComponent("index.html").path),
           files.fileExists(atPath: site.appendingPathComponent(productWasm).path) {
            let dist = URL(fileURLWithPath: outputPath)
            let primary = dist.appendingPathComponent("app.wasm").path
            let alias = dist.appendingPathComponent(productWasm).path
            if !files.contentsEqual(atPath: primary, andPath: alias) {
                try copyWasmBinary(from: primary, to: alias)
            }
        }

        if result.filesCopied == 0 {
            if verbose {
                print("  ℹ No assets to copy")
            }
        } else if !verbose {
            print("  ✓ Copied \(result.filesCopied) asset(s) (\(formatBytes(result.totalBytes)))")
        }

        // Report any errors
        if !result.errors.isEmpty {
            print("  ⚠ \(result.errors.count) error(s) occurred while copying assets")
            if verbose {
                for error in result.errors {
                    print("    - \(error.localizedDescription)")
                }
            }
        }
    }

    private func compileAssetCatalogs(projectPath: String, outputPath: String) throws -> AssetCatalogCompiler.Result {
        let compiler = AssetCatalogCompiler(projectPath: projectPath, outputRoot: outputPath, verbose: verbose)
        return try compiler.compile()
    }

    private func ensureIndexHTML(outputPath: String, projectPath: String, assetInjectionScript: String) throws {
        let indexPath = (outputPath as NSString).appendingPathComponent("index.html")
        let fm = FileManager.default
        if fm.fileExists(atPath: indexPath) {
            // Custom HTML copied from Public/; inject script into file.
            let html = try String(contentsOfFile: indexPath, encoding: .utf8)
            let injected = HTMLInjector.injectAssetScriptIfNeeded(html: html, script: assetInjectionScript)
            try injected.write(toFile: indexPath, atomically: true, encoding: .utf8)
            return
        }

        // No custom HTML present; generate our own with injection.
        let projectName = extractProjectName(from: projectPath)
        let jsKitRuntime = WasmCompiler.findJavaScriptKitRuntime(in: projectPath)

        let config = HTMLConfig(
            projectName: projectName,
            title: projectName,
            wasmFile: "app.wasm",
            cssFiles: checkForStylesheet(in: projectPath) ? ["styles.css"] : [],
            metaTags: [
                "description": "Built with Raven - SwiftUI to DOM",
                "generator": "Raven 0.11.1"
            ],
            javaScriptKitRuntimeSource: jsKitRuntime,
            assetInjectionScript: assetInjectionScript
        )

        let generator = HTMLGenerator()
        try generator.writeToFile(config: config, path: indexPath)
    }

    /// Finds the public/ directory in the project (checks lowercase then uppercase).
    private func resolvePublicDirectory(in projectPath: String) -> String {
        let fileManager = FileManager.default

        let lowercasePath = (projectPath as NSString).appendingPathComponent("public")
        if fileManager.fileExists(atPath: lowercasePath) {
            return lowercasePath
        }

        let uppercasePath = (projectPath as NSString).appendingPathComponent("Public")
        if fileManager.fileExists(atPath: uppercasePath) {
            return uppercasePath
        }

        return uppercasePath
    }

    private func optimizeWasm(at wasmPath: String) async throws {
        // Use -Oz for size optimization if --optimize-size is set
        let level: WasmOptimizer.OptimizationLevel = optimizeSize ? .oz : .o3
        let optimizer = WasmOptimizer(verbose: verbose, optimizationLevel: level)

        let result = try await optimizer.optimize(wasmPath: wasmPath)

        if result.wasOptimized {
            if !verbose {
                print("  ✓ Optimized: \(formatBytes(result.originalSize)) → \(formatBytes(result.optimizedSize))")
                print("    Saved: \(formatBytes(result.savedBytes)) (\(String(format: "%.1f%%", result.reductionPercentage)))")
            }
        } else {
            print("  ℹ Optimization skipped (wasm-opt not available)")
            print("  ℹ Install with: brew install binaryen")
        }
    }

    private func stripDebugSymbols(at wasmPath: String) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["wasm-strip", wasmPath]

        let outputPipe = Pipe()
        let errorPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = errorPipe

        // Get original size
        let originalSize = try? FileManager.default.attributesOfItem(atPath: wasmPath)[.size] as? Int64

        do {
            try process.run()
            process.waitUntilExit()

            if process.terminationStatus == 0 {
                // Get new size after stripping
                if let original = originalSize,
                   let newSize = try? FileManager.default.attributesOfItem(atPath: wasmPath)[.size] as? Int64 {
                    let saved = original - newSize
                    let percent = (Double(saved) / Double(original)) * 100.0
                    if !verbose {
                        print("  ✓ Debug symbols stripped")
                        print("    Saved: \(formatBytes(saved)) (\(String(format: "%.1f%%", percent)))")
                    }
                } else if verbose {
                    print("  ✓ Debug symbols stripped")
                }
            } else {
                print("  ℹ Debug symbol stripping skipped (wasm-strip not available)")
                print("  ℹ Install with: brew install wabt")
            }
        } catch {
            print("  ℹ Debug symbol stripping skipped (wasm-strip not available)")
            print("  ℹ Install with: brew install wabt")
        }
    }

    private func compressBundle(at wasmPath: String) throws {
        let brotliPath = wasmPath + ".br"

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["brotli", "-f", "-q", "11", "-o", brotliPath, wasmPath]

        let outputPipe = Pipe()
        let errorPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = errorPipe

        let originalSize = try? FileManager.default.attributesOfItem(atPath: wasmPath)[.size] as? Int64

        do {
            try process.run()
            process.waitUntilExit()

            if process.terminationStatus == 0,
               let original = originalSize,
               let compressed = try? FileManager.default.attributesOfItem(atPath: brotliPath)[.size] as? Int64 {
                let ratio = (Double(compressed) / Double(original)) * 100.0
                if !verbose {
                    print("  ✓ Brotli compressed: \(formatBytes(compressed)) (\(String(format: "%.1f%%", ratio)))")
                }
            } else {
                print("  ℹ Compression skipped (brotli not available)")
                print("  ℹ Install with: brew install brotli")
            }
        } catch {
            print("  ℹ Compression skipped (brotli not available)")
            print("  ℹ Install with: brew install brotli")
        }
    }

    private func analyzeBundleSize(at wasmPath: String) async throws {
        let analyzer = BundleSizeAnalyzer(verbose: verbose)

        let report = try await analyzer.analyze(wasmPath: wasmPath)

        if !verbose {
            print("")
            print("═══════════════════════════════════════")
            print("           Bundle Size Report          ")
            print("═══════════════════════════════════════")
            print("")
            print("  Uncompressed: \(formatBytes(report.uncompressedSize))")

            if let brotli = report.brotliSize {
                let ratio = (Double(brotli) / Double(report.uncompressedSize)) * 100.0
                print("  Brotli:       \(formatBytes(brotli)) (\(String(format: "%.1f%%", ratio)))")
            }

            if let gzip = report.gzipSize {
                let ratio = (Double(gzip) / Double(report.uncompressedSize)) * 100.0
                print("  Gzip:         \(formatBytes(gzip)) (\(String(format: "%.1f%%", ratio)))")
            }

            print("")

            // Check against target
            let targetSize: Int64 = 500_000  // 500KB
            if report.uncompressedSize <= targetSize {
                let under = targetSize - report.uncompressedSize
                print("  ✓ Target met! Under by \(formatBytes(under))")
            } else {
                let over = report.uncompressedSize - targetSize
                print("  ⚠ Over target by \(formatBytes(over))")
                print("")
                print("  Consider:")
                print("    • Using --optimize-size flag")
                print("    • Enabling wasm-opt with --optimize")
                print("    • Analyzing with: twiggy top \(wasmPath)")
            }

            print("")
            print("═══════════════════════════════════════")
            print("")
        }
    }

    // MARK: - Helpers

    private func resolveInputPath() -> String {
        let path = input ?? "."
        let fileManager = FileManager.default

        if path.hasPrefix("/") {
            return path
        } else {
            return (fileManager.currentDirectoryPath as NSString).appendingPathComponent(path)
        }
    }

    private func resolveOutputPath() -> String {
        let path = output ?? "./dist"
        let fileManager = FileManager.default

        let resolvedPath = path.hasPrefix("/")
            ? path
            : (fileManager.currentDirectoryPath as NSString).appendingPathComponent(path)

        // Create output directory if it doesn't exist
        try? fileManager.createDirectory(
            atPath: resolvedPath,
            withIntermediateDirectories: true
        )

        return resolvedPath
    }

    private func extractProjectName(from path: String) -> String {
        // Try to extract from path
        let pathComponents = (path as NSString).pathComponents
        let lastComponent = pathComponents.last ?? "RavenApp"

        // Remove leading dot if present
        if lastComponent.hasPrefix(".") {
            return "RavenApp"
        }

        return lastComponent
    }

    private func checkForStylesheet(in projectPath: String) -> Bool {
        let fileManager = FileManager.default
        let publicPath = (projectPath as NSString).appendingPathComponent("Public")
        let stylesPath = (publicPath as NSString).appendingPathComponent("styles.css")
        return fileManager.fileExists(atPath: stylesPath)
    }

    private func printSuccessSummary(outputPath: String, wasmSize: Int64, duration: TimeInterval) {
        print("\n✓ Build complete!")
        print("\nOutput files:")
        print("  \(outputPath)/")

        // Check for compressed bundle
        let fileManager = FileManager.default
        let brotliPath = (outputPath as NSString).appendingPathComponent("app.wasm.br")
        let hasBrotli = fileManager.fileExists(atPath: brotliPath)

        print("  ├── index.html")
        if hasBrotli,
           let brotliSize = try? fileManager.attributesOfItem(atPath: brotliPath)[.size] as? Int64 {
            print("  ├── app.wasm (\(formatBytes(wasmSize)))")
            print("  └── app.wasm.br (\(formatBytes(brotliSize)))")
        } else {
            print("  └── app.wasm (\(formatBytes(wasmSize)))")
        }

        print("\nBuild configuration:")
        print("  Optimization: \(debug ? "debug" : (optimizeSize ? "size (-Osize)" : "release (-O)"))")
        if optimize {
            print("  wasm-opt: enabled")
        }
        if stripDebug && !debug {
            print("  Debug symbols: stripped")
        }
        if compress && fileManager.fileExists(atPath: brotliPath) {
            print("  Compression: Brotli")
        }

        print("\nBuild time: \(String(format: "%.2fs", duration))")
        print("\nTo serve the app, run:")
        print("  cd \(outputPath) && python3 -m http.server 8000")
    }

    private func formatBytes(_ bytes: Int64) -> String {
        let kb = Double(bytes) / 1024.0
        if kb < 1024 {
            return String(format: "%.1f KB", kb)
        }
        let mb = kb / 1024.0
        return String(format: "%.1f MB", mb)
    }
}

// MARK: - Errors

enum BuildError: Error, LocalizedError {
    case invalidInput(String)
    case invalidProject(String)
    case resourceNotFound(String)

    var errorDescription: String? {
        switch self {
        case .invalidInput(let message):
            return "Invalid input: \(message)"
        case .invalidProject(let message):
            return "Invalid project: \(message)"
        case .resourceNotFound(let message):
            return "Resource not found: \(message)"
        }
    }
}
