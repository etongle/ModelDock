import Foundation

/// Fixture checks for Splash selections prepared from a local directory (`splash serve --model-dir`).
enum SplashLocalChecks {
    static func run() throws {
        let fm = FileManager.default
        let root = URL(fileURLWithPath: argumentValue("--check-dir") ?? "/private/tmp/splash-local-checks").appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: root) }
        let source = root.appendingPathComponent("models/qwen-local"), target = source.appendingPathComponent("UD-Q4_K_M"), draft = source.appendingPathComponent("draft-DFlash2")
        for folder in [target, draft] { try fm.createDirectory(at: folder, withIntermediateDirectories: true) }
        let shards = (1...2).map { target.appendingPathComponent(String(format: "Fixture-35B-A3B-UD-Q4_K_M-%05d-of-00002.gguf", $0)) }
        for shard in shards { try Data("GGUF fixture \(shard.lastPathComponent)".utf8).write(to: shard) }
        let projector = source.appendingPathComponent("mmproj-BF16.gguf"); try Data("GGUF projector".utf8).write(to: projector)
        try ConnectionFiles.json(["architectures": ["DFlash2DraftModel"], "dflash_config": [:]]).write(to: draft.appendingPathComponent("config.json"))
        try Data("DRAFT".utf8).write(to: draft.appendingPathComponent("model.safetensors"))

        let store = root.appendingPathComponent("splash/models"), assembly = store.appendingPathComponent(".resolved/" + String(repeating: "a", count: 64))
        var files: [String: [String: Any]] = [:]
        let parts: [(String, URL)] = shards.map { ("target/" + $0.lastPathComponent, $0) } + [("vision/mmproj.gguf", projector), ("draft/config.json", draft.appendingPathComponent("config.json")), ("draft/model.safetensors", draft.appendingPathComponent("model.safetensors"))]
        for (name, path) in parts {
            let link = assembly.appendingPathComponent(name)
            try fm.createDirectory(at: link.deletingLastPathComponent(), withIntermediateDirectories: true); try fm.createSymbolicLink(at: link, withDestinationURL: path)
            files[name] = ["path": path.path, "bytes": try path.resourceValues(forKeys: [.fileSizeKey]).fileSize!]
        }
        try ConnectionFiles.json(["version": 1, "model": target.path, "target_format": "gguf", "vision_format": "gguf", "sources": ["target": ["repo": target.path, "revision": NSNull()], "draft": ["repo": draft.path, "revision": NSNull()]], "files": files]).write(to: assembly.appendingPathComponent("model.json"))
        let selection = store.appendingPathComponent(".selections/" + String(repeating: "b", count: 64))
        try fm.createDirectory(at: selection.deletingLastPathComponent(), withIntermediateDirectories: true); try fm.createSymbolicLink(at: selection, withDestinationURL: assembly)

        let scanned = SplashAssemblyCatalog.scan(root: store)
        try ConnectionChecks.require(scanned.count == 1 && scanned[0].id.hasPrefix("splash-local:") && scanned[0].complete && scanned[0].splashVision == "gguf", "Local Splash selection not recognized")
        try ConnectionChecks.require(scanned[0].name == "local/Fixture-35B-A3B-UD-Q4_K_M", "Served name not derived from the GGUF set: \(scanned[0].name)")
        let raw = LocalModel(id: "gguf:" + shards[0].path, name: "Fixture-35B-A3B", format: "GGUF UD-Q4_K_M", path: shards[0].path, kind: .language, bytes: 2, complete: true, verification: "", missingFiles: [], removalPath: shards[0].path)
        let merged = ModelIdentity.coalesce([raw] + scanned)
        try ConnectionChecks.require(merged.count == 1 && merged[0].id == raw.id && merged[0].splashRegistrations?.count == 1, "Local selection was not merged into its GGUF weights")
        var other = raw; other.id += "-other"; other.path = projector.path
        try ConnectionChecks.require(ModelIdentity.coalesce([other] + scanned).count == 2, "Unrelated GGUF merged with a local selection")

        guard let splash = Scanner.engines().first(where: { $0.kind == .splash }), SplashRuntime.current(splash).map({ !$0.supportsPacked }) == true else {
            print("SPLASH LOCAL CHECKS PASSED (scan/merge only; no new Splash installed, launch plan skipped)"); return
        }
        try ConnectionChecks.require(merged[0].compatible(with: splash), "Merged local model not launchable in Splash")
        let plan = try LaunchBuilder.plan(engine: splash, model: merged[0], port: 18192, context: 262144, inputMode: .automatic)
        func value(_ flag: String) -> String? { plan.arguments.firstIndex(of: flag).flatMap { $0 + 1 < plan.arguments.count ? plan.arguments[$0 + 1] : nil } }
        try ConnectionChecks.require(value("--model-dir") == target.path && value("--mmproj") == projector.path && value("--draft-model") == draft.path && value("--model") == "local/Fixture-35B-A3B-UD-Q4_K_M" && !plan.arguments.contains("--revision") && !plan.arguments.contains("--language-only"), "Launch plan wrong: \(plan.arguments)")
        let text = try LaunchBuilder.plan(engine: splash, model: merged[0], port: 18192, inputMode: .text)
        try ConnectionChecks.require(text.arguments.contains("--language-only") && !text.arguments.contains("--mmproj"), "Text-only plan still loads the projector")
        print("SPLASH LOCAL CHECKS PASSED: " + plan.arguments.dropFirst(2).joined(separator: " "))
    }
}
