import Foundation

struct Breed: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let folder: String
}

struct GrowthStage: Codable, Identifiable, Hashable {
    let id: String
    let label: String
    let thresholdSeconds: Double
}

struct BreedsManifest: Codable {
    let breeds: [Breed]
    let stages: [GrowthStage]
}

enum DogResources {
    static let manifest: BreedsManifest = {
        let candidates = [
            Bundle.module.url(forResource: "breeds", withExtension: "json", subdirectory: "Resources"),
            Bundle.module.url(forResource: "breeds", withExtension: "json"),
            Bundle.module.bundleURL.appendingPathComponent("Resources/breeds.json") as URL?,
        ]
        guard let url = candidates.compactMap({ $0 })
                .first(where: { FileManager.default.fileExists(atPath: $0.path) }) else {
            fatalError("breeds.json not found in bundle")
        }
        let data = try! Data(contentsOf: url)
        return try! JSONDecoder().decode(BreedsManifest.self, from: data)
    }()

    static func breed(byId id: String) -> Breed? {
        manifest.breeds.first(where: { $0.id == id })
    }

    static func gifURL(breed: Breed, stage: GrowthStage) -> URL? {
        let candidates = [
            Bundle.module.url(forResource: "walk_\(stage.id)",
                              withExtension: "gif",
                              subdirectory: "Resources/dogs/\(breed.folder)"),
            Bundle.module.url(forResource: "walk_\(stage.id)",
                              withExtension: "gif",
                              subdirectory: "dogs/\(breed.folder)"),
            Bundle.module.bundleURL
                .appendingPathComponent("Resources/dogs/\(breed.folder)/walk_\(stage.id).gif")
                as URL?,
        ]
        return candidates.compactMap { $0 }
            .first(where: { FileManager.default.fileExists(atPath: $0.path) })
    }

    static func stage(forSeconds seconds: Double) -> GrowthStage {
        let sorted = manifest.stages.sorted { $0.thresholdSeconds < $1.thresholdSeconds }
        return sorted.last(where: { seconds >= $0.thresholdSeconds }) ?? sorted.first!
    }
}
