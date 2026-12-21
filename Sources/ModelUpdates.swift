import Foundation
import SwiftUI

struct ModelOrigin: Codable, Hashable {
    var site: ModelSite
    var repository: String
    var revision: String
    var files: [String]
    var sourceURL: String? = nil
    static func validRepository(_ value: String) -> Bool {
        let parts = value.split(separator: "/", omittingEmptySubsequences: false)
        return parts.count == 2 && parts.allSatisfy { !$0.isEmpty && $0 != "." && $0 != ".." && $0.count <= 128 && $0.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "-_.".contains($0)) } }
    }
    static func read(_ model: LocalModel) -> ModelOrigin? {
        if let source = model.origin { return source }
        let folder = URL(fileURLWithPath: model.folder)
        if let (_, source) = receipt(above: folder) { return source }
        let parts = folder.pathComponents
        guard let repoIndex = parts.firstIndex(where: { $0.hasPrefix("models--") }), parts.count > repoIndex + 2, parts[repoIndex + 1] == "snapshots" else { return nil }
        let repo = String(parts[repoIndex].dropFirst(8)).replacingOccurrences(of: "--", with: "/")
        guard validRepository(repo) else { return nil }
        return .init(site: .huggingface, repository: repo, revision: parts[repoIndex + 2], files: [])
    }
    static func fromDownloads(_ model: LocalModel, jobs: [ModelDownload]) -> ModelOrigin? {
        let path = URL(fileURLWithPath: model.path).standardizedFileURL.resolvingSymlinksInPath()
        let identity = FileIdentity.read(path.path)
        let candidates = jobs.filter { job in
            guard job.site != .direct, validRepository(job.repository), DownloadPaths.safeRelative(job.folder) else { return false }
            return job.files.contains { file in
                guard DownloadPaths.safeRelative(file.path) else { return false }
                let fileURL = URL(fileURLWithPath: job.root).appendingPathComponent(job.folder).appendingPathComponent(file.path).standardizedFileURL.resolvingSymlinksInPath()
                return fileURL == path || (identity != nil && FileIdentity.read(fileURL.path) == identity)
            }
        }.map { ModelOrigin(site: $0.site, repository: $0.repository, revision: $0.revision, files: $0.files.map(\.path), sourceURL: $0.sourceURL) }
        let versions = Set(candidates.map { "\($0.site.rawValue)/\($0.repository)/\($0.revision)" })
        return versions.count == 1 ? candidates.first : nil
    }
    private static func receipt(above folder: URL) -> (URL, ModelOrigin)? {
        var current = folder
        for _ in 0..<8 {
            let file = current.appendingPathComponent("model-manager-source.json")
            if let size = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize, size < 1_000_000,
               let data = try? Data(contentsOf: file), let source = try? JSONDecoder().decode(ModelOrigin.self, from: data), validRepository(source.repository) { return (current, source) }
            if current.path == "/" { break }; current.deleteLastPathComponent()
        }
        return nil
    }
    static func sourceRoot(_ model: LocalModel) -> URL {
        let parts = URL(fileURLWithPath: model.folder).pathComponents
        if let index = parts.firstIndex(where: { $0.hasPrefix("models--") }), parts.count > index + 2, parts[index + 1] == "snapshots" { return URL(fileURLWithPath: NSString.path(withComponents: Array(parts.prefix(index + 3)))) }
        return receipt(above: URL(fileURLWithPath: model.folder))?.0 ?? URL(fileURLWithPath: model.folder)
    }
    static func displayName(folder: URL) -> String? {
        var originRoot: URL?, repository: String?
        if let (root, source) = receipt(above: folder) { originRoot = root; repository = source.repository }
        else {
            let parts = folder.pathComponents
            if let index = parts.firstIndex(where: { $0.hasPrefix("models--") }), parts.count > index + 2, parts[index + 1] == "snapshots" {
                repository = String(parts[index].dropFirst(8)).replacingOccurrences(of: "--", with: "/")
                originRoot = URL(fileURLWithPath: NSString.path(withComponents: Array(parts.prefix(index + 3))))
            }
        }
        guard let repository, validRepository(repository), let originRoot else { return nil }
        let name = repository.components(separatedBy: "/").last!
        return folder.path.hasPrefix(originRoot.path + "/") ? name + " · " + String(folder.path.dropFirst(originRoot.path.count + 1)) : name
    }
    static func address(_ source: ModelOrigin) -> String {
        if source.site == .github {
            if let address = source.sourceURL, let url = URL(string: address), url.scheme == "https", url.host == "github.com", url.user == nil, url.password == nil, url.pathComponents.dropFirst().prefix(2).joined(separator: "/").lowercased() == source.repository.lowercased() { return address }
            return "https://github.com/\(source.repository)"
        }
        return source.site == .modelscope ? "https://modelscope.cn/models/\(source.repository)" : "https://huggingface.co/\(source.repository)"
    }
    static func hubRoot(_ path: String) -> String? {
        let parts = URL(fileURLWithPath: path).pathComponents
        guard let index = parts.firstIndex(where: { $0.hasPrefix("models--") }), index > 1 else { return nil }
        return NSString.path(withComponents: Array(parts[..<index]))
    }
    static func replacement(_ model: LocalModel) -> String? {
        guard model.format.hasPrefix("Splash"), !model.format.hasPrefix("Splash 上游") else { return nil }
        switch model.repository ?? read(model)?.repository {
        case "incoai/Qwen3.8-27B-Splash": return "mlx-community/Qwen3.8-27B-4bit"
        case "incoai/Qwen3.6-35B-A3B-Splash": return "mlx-community/Qwen3.6-35B-A3B-4bit"
        default: return nil
        }
    }
    static func selectedFiles(model: LocalModel, listing: RemoteListing) -> Set<String> {
        if model.format.hasPrefix("GGUF") {
            let root = sourceRoot(model)
            let paths = [model.path, model.companion].compactMap { $0 }.map { path in
                path.hasPrefix(root.path + "/") ? String(path.dropFirst(root.path.count + 1)) : URL(fileURLWithPath: path).lastPathComponent
            }
            return Set(listing.files.map(\.path)).intersection(paths)
        }
        if let source = read(model), !source.files.isEmpty, source.repository == listing.repository {
            // Include newly added shards/configuration instead of keeping an old shard list.
            if model.format.hasPrefix("MLX") || model.format == "Safetensors" { return tensorFiles(model: model, listing: listing) }
            return Set(listing.files.map(\.path)).intersection(source.files)
        }
        return model.format.hasPrefix("MLX") || model.format == "Safetensors" ? tensorFiles(model: model, listing: listing) : ModelCatalog.suggested(listing)
    }
    private static func tensorFiles(model: LocalModel, listing: RemoteListing) -> Set<String> {
        let root = sourceRoot(model), folder = model.folder
        var scoped = listing
        if folder.hasPrefix(root.path + "/") {
            let prefix = String(folder.dropFirst(root.path.count + 1)) + "/"
            scoped.files = listing.files.filter { $0.path.hasPrefix(prefix) }
        }
        return ModelCatalog.suggested(scoped)
    }
}

@MainActor
final class ModelUpdateDraft: ObservableObject, Identifiable {
    let id = UUID()
    let model: LocalModel
    @Published var address: String
    @Published var token = ""
    @Published var listing: RemoteListing?
    @Published var selected = Set<String>()
    @Published var checking = false
    @Published var updating = false
    @Published var error: String?
    @Published var result: String?
    @Published var existingFiles = Set<String>()
    private var checkedAddress: String?
    var original: ModelOrigin? { ModelOrigin.read(model) }
    var replacement: String? { ModelOrigin.replacement(model) }
    var selectedFiles: [RemoteFile] { listing?.files.filter { selected.contains($0.path) } ?? [] }
    var requiredFiles: Set<String> { listing.map { ModelOrigin.selectedFiles(model: model, listing: $0) } ?? [] }
    var missingFiles: Set<String> { requiredFiles.subtracting(existingFiles) }
    var status: ModelUpdateStatus {
        guard let listing else { return .unchecked }
        guard let original else { return .unknown }
        guard original.site == listing.site, original.repository == listing.repository else { return .differentRepository }
        guard !original.revision.isEmpty else { return .unknown }
        guard sameRevision else { return .available }
        guard !requiredFiles.isEmpty else { return .unmatched }
        return missingFiles.isEmpty ? .current : .incomplete
    }
    var downloadTitle: String { sameRevision ? selectedFiles.isEmpty ? "无需下载" : "下载缺失文件" : status == .unknown ? "下载所选仓库版本" : "下载新版本" }
    var sameRevision: Bool {
        guard let original, let listing, listing.site == .huggingface else { return false }
        return original.repository == listing.repository && original.revision == listing.revision
    }
    init(model: LocalModel) {
        self.model = model
        address = ModelOrigin.replacement(model).map { "https://huggingface.co/" + $0 } ?? ModelOrigin.read(model).map(ModelOrigin.address) ?? ""
    }
    func check(store: AppStore? = nil) {
        guard !checking, !updating else { return }; checking = true; error = nil; listing = nil; selected = []; result = nil
        let input = address, credential = store?.downloads.accessTokens.credential(for: address, override: token) ?? token
        Task {
            defer { checking = false }
            do {
                let value = try await ModelCatalog.listing(input, token: credential)
                guard address == input else { return }
                guard value.site != .direct else { throw LaunchError.message("文件直链无法检查仓库版本，请填写 Hugging Face 或 ModelScope 仓库地址") }
                checkedAddress = input; listing = value
                existingFiles = []
                if sameRevision {
                    let root = ModelOrigin.sourceRoot(model)
                    for file in value.files where DownloadPaths.safeRelative(file.path) {
                        let url = root.appendingPathComponent(file.path).resolvingSymlinksInPath()
                        if let size = try? url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]), size.isRegularFile == true, file.bytes > 0, Int64(size.fileSize ?? 0) == file.bytes { existingFiles.insert(file.path) }
                    }
                }
                selected = requiredFiles.subtracting(existingFiles)
                if original == nil, let store { try store.rememberModelSource(model, listing: value) }
            } catch { self.error = error.localizedDescription }
        }
    }
    func download(store: AppStore) {
        guard let listing, !selectedFiles.isEmpty, !checking, !updating else { return }
        guard checkedAddress == address else { error = "仓库地址已变化，请重新检查版本"; return }
        guard !store.maintaining else { error = "请先暂停当前下载或等待清理完成"; return }
        guard !store.strata.uses(model.path) else { error = "此模型正在准备 Strata 配套组件，请等待操作完成。"; return }
        if sameRevision {
            do { try store.downloads.supplementModel(model, listing: listing, files: selectedFiles.filter { !existingFiles.contains($0.path) }, credential: token) }
            catch { self.error = error.localizedDescription; return }
            if let message = store.downloads.message { error = message; return }
            store.modelUpdate = nil; store.tab = .downloads; return
        }
        let destination = store.downloads.destination
        store.downloads.beginImport(); store.downloads.destination = destination
        store.downloads.address = address; store.downloads.token = token
        store.downloads.listing = listing; store.downloads.selected = selected
        store.downloads.createJob()
        if let message = store.downloads.message { error = message; return }
        store.modelUpdate = nil; store.tab = .downloads
    }
    func ollamaUpdate(store: AppStore) {
        guard !updating else { return }; updating = true; error = nil; result = nil
        Task {
            defer { updating = false }
            do {
                await store.services.refresh()
                let target = try await OllamaModelManagement.target(model, services: store.services)
                try await OllamaModelManagement.ensureUnloaded(target, services: store.services, action: "更新")
                try OllamaModelManagement.validate(target, services: store.services)
                var request = URLRequest(url: URL(string: "http://127.0.0.1:\(target.port)/api/pull")!)
                request.httpMethod = "POST"; request.timeoutInterval = 3600
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = try JSONSerialization.data(withJSONObject: ["model": target.name, "stream": false])
                let (data, response) = try await URLSession.shared.data(for: request)
                let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
                guard (response as? HTTPURLResponse)?.statusCode == 200, object["status"] as? String == "success", object["error"] == nil else { throw LaunchError.message(object["error"] as? String ?? "Ollama 未确认模型更新成功，请查看原服务") }
                guard store.services.identifies(engineID: "ollama", port: target.port), Set(store.services.listeners[target.port] ?? []) == Set(target.listeners) else { throw LaunchError.message("更新期间 Ollama 服务发生变化，请重新检查") }
                result = "此模型已同步到仓库最新版本。"; store.scan()
            } catch { self.error = error.localizedDescription }
        }
    }
}

enum SplashAssemblyCatalog {
    static var root: URL { Scanner.home.appendingPathComponent("Library/Application Support/Splash/models") }
    static func scan(root: URL = SplashAssemblyCatalog.root) -> [LocalModel] {
        let fm = FileManager.default
        var links: [URL] = []
        for owner in (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? [] {
            links += (try? fm.contentsOfDirectory(at: owner, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
        }
        // Revision/text/draft selections are intentionally hidden by Splash.
        links += (try? fm.contentsOfDirectory(at: root.appendingPathComponent(".selections"), includingPropertiesForKeys: nil)) ?? []
        var seen = Set<String>()
        return links.compactMap { selection in
            let folder = selection.resolvingSymlinksInPath(), recordURL = folder.appendingPathComponent("model.json")
            guard seen.insert(selection.path).inserted, folder.path.hasPrefix(root.resolvingSymlinksInPath().path + "/.resolved/"),
                  let size = try? recordURL.resourceValues(forKeys: [.fileSizeKey]).fileSize, size < 4_000_000,
                  let record = jsonFile(recordURL), record["version"] as? Int == 1,
                  let name = record["model"] as? String,
                  let target = (record["sources"] as? [String: [String: Any]])?["target"],
                  let repo = target["repo"] as? String, ModelOrigin.validRepository(repo) || SplashLocalModel.isLocalSource(repo),
                  let entries = record["files"] as? [String: [String: Any]], !entries.isEmpty else { return nil }
            var missing: [String] = [], bytes: Int64 = 0, counted = Set<String>()
            for (path, entry) in entries {
                guard DownloadPaths.safeRelative(path), let expected = (entry["bytes"] as? NSNumber)?.int64Value, expected >= 0,
                      let source = entry["path"] as? String, source.hasPrefix("/") else { missing.append(path); continue }
                let file = folder.appendingPathComponent(path)
                let actual = (try? file.resolvingSymlinksInPath().resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init)
                if actual != expected || file.resolvingSymlinksInPath().path != URL(fileURLWithPath: source).resolvingSymlinksInPath().path { missing.append(path) }
                let resolved = file.resolvingSymlinksInPath().path
                let identity = FileIdentity.read(resolved).map { "\($0.device):\($0.inode)" } ?? resolved
                if counted.insert(identity).inserted { bytes += actual ?? 0 }
            }
            guard let vision = record["vision_format"] as? String, ["none", "safetensors", "gguf"].contains(vision),
                  let format = record["target_format"] as? String, ["mlx-affine", "gguf"].contains(format) else { return nil }
            if SplashLocalModel.isLocalSource(repo) {
                // Prepared from a local directory (splash serve --model-dir): no Hub origin.
                let served = SplashLocalModel.servedName(record: record)
                return .init(id: "splash-local:\(selection.path)", name: served, format: "Splash 本地 \(format)", path: folder.path, kind: .language, bytes: bytes, complete: missing.isEmpty, verification: missing.isEmpty ? "本地组件文件齐全" : "缺少 \(missing.count) 项文件", repository: served, missingFiles: missing, removalPath: selection.path, splashSelection: selection.path, splashVision: vision)
            }
            return .init(id: "splash-upstream:\(selection.path)", name: name, format: "Splash 上游 \(record["target_format"] as? String ?? "")", path: folder.path, kind: .language, bytes: bytes, complete: missing.isEmpty, verification: missing.isEmpty ? "新版组件文件齐全" : "缺少 \(missing.count) 项文件", repository: name, missingFiles: missing, removalPath: selection.path, origin: .init(site: .huggingface, repository: repo, revision: target["revision"] as? String ?? "", files: []), splashSelection: selection.path, splashVision: vision)
        }
    }
}

/// Splash selections prepared with `splash serve --model-dir` record local paths, not Hub repositories.
enum SplashLocalModel {
    static func isLocalSource(_ value: String) -> Bool {
        guard value.hasPrefix("/"), !value.contains("/../") else { return false }
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: value, isDirectory: &isDirectory) && isDirectory.boolValue
    }
    static func targetDirectory(record: [String: Any]) -> String? {
        guard let repo = (record["sources"] as? [String: [String: Any]])?["target"]?["repo"] as? String, isLocalSource(repo) else { return nil }
        return repo
    }
    /// OWNER/REPO id that Splash reports over the API (it only names the model with --model-dir).
    static func servedName(record: [String: Any]) -> String {
        let files = (record["files"] as? [String: [String: Any]]) ?? [:]
        var base = files.keys.filter { $0.hasPrefix("target/") && $0.lowercased().hasSuffix(".gguf") }.sorted().first.map { URL(fileURLWithPath: $0).deletingPathExtension().lastPathComponent }
            ?? targetDirectory(record: record).map { URL(fileURLWithPath: $0).lastPathComponent } ?? "model"
        if let range = base.range(of: #"-[0-9]{5}-of-[0-9]{5}$"#, options: .regularExpression) { base.removeSubrange(range) }
        let cleaned = String(base.map { $0.isASCII && ($0.isLetter || $0.isNumber || "-_.".contains($0)) ? $0 : "-" }).trimmingCharacters(in: CharacterSet(charactersIn: "-."))
        return "local/" + String((cleaned.isEmpty ? "model" : cleaned).prefix(96))
    }
}
