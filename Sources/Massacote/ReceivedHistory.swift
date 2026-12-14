import Foundation

struct ReceivedEvent: Codable, Identifiable {
    let receivedAt: Date
    let delivery: Delivery

    var id: UUID { delivery.id }
}

enum ReceivedHistory {
    private static let directory = LocalQueue.appDataDirectory
        .appending(path: "History", directoryHint: .isDirectory)

    static func load() -> [ReceivedEvent] {
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil, options: .skipsHiddenFiles
        ) else { return [] }

        let decoder = JSONDecoder()
        return files.filter { $0.pathExtension == "json" }
            .compactMap { file -> ReceivedEvent? in
                guard let data = try? Data(contentsOf: file) else { return nil }
                return try? decoder.decode(ReceivedEvent.self, from: data)
            }
            .sorted { $0.receivedAt > $1.receivedAt }
    }

    static func save(_ entry: ReceivedEvent) throws {
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700]
        )
        let file = directory.appending(path: entry.id.uuidString + ".json")
        try JSONEncoder().encode(entry).write(to: file, options: .atomic)
    }
}
