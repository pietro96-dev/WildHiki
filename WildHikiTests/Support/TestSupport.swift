import Testing
import Foundation
@testable import WildHiki

final class Sandbox {
    let root: URL
    private var locked: [URL] = []

    init() {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("WildHikiTests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    var dataFile: URL { root.appendingPathComponent("randos.json") }
    var snapshotsDir: URL { root.appendingPathComponent("Sauvegardes", isDirectory: true) }
    var mediaDir: URL { root.appendingPathComponent("Medias", isDirectory: true) }
    var gpxDir: URL { root.appendingPathComponent("GPX", isDirectory: true) }

    @MainActor func makeStore() -> HikeStore { HikeStore(root: root) }

    func lock(_ url: URL) throws {
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: url.path)
        locked.append(url)
    }

    func unlock(_ url: URL) throws {
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        locked.removeAll { $0 == url }
    }

    func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    func corruptDataFile() throws { try write("ceci n'est pas du json", to: dataFile) }

    @MainActor
    func writeSnapshot(_ hikes: [Hike], day: String = "2020-01-01") throws {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        try FileManager.default.createDirectory(at: snapshotsDir, withIntermediateDirectories: true)
        try enc.encode(hikes).write(to: snapshotsDir.appendingPathComponent("randos-\(day).json"))
    }

    func names(in dir: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).sorted()
    }

    func cleanUp() {
        for url in locked {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        }
        try? FileManager.default.removeItem(at: root)
    }
}

func withSandbox<T>(_ body: (Sandbox) throws -> T) rethrows -> T {
    let sandbox = Sandbox()
    defer { sandbox.cleanUp() }
    return try body(sandbox)
}

func withSandbox<T>(_ body: (Sandbox) async throws -> T) async rethrows -> T {
    let sandbox = Sandbox()
    defer { sandbox.cleanUp() }
    return try await body(sandbox)
}

@MainActor
func makeHike(_ name: String) -> Hike {
    var h = Hike()
    h.name = name
    return h
}

extension Trait where Self == ConditionTrait {
    static var permissionsEnforced: Self {
        .enabled(if: geteuid() != 0, "Les droits d'accès ne sont pas appliqués en administrateur.")
    }
}
