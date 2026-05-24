import AppKit
import Foundation
import SwiftUI

final class FocusModel: ObservableObject {
    @Published var elapsed: TimeInterval = 0
    @Published var isPlaying: Bool = false
    @Published var dogs: [DogEntity] = []
    @Published var selectedDogId: UUID?
    @Published var dexVisible: Bool = true

    /// The breed currently being adopted (if any). Only one slot can incubate at a time.
    @Published var adoptingBreedId: String? = nil
    /// `elapsed` value at the moment the current adoption began. Negative means
    /// a partial progress was restored from disk.
    private var adoptionStartedAt: TimeInterval = 0

    @Published var intervalSeconds: TimeInterval {
        didSet {
            UserDefaults.standard.set(intervalSeconds, forKey: INTERVAL_KEY)
            if adoptingBreedId != nil { adoptionStartedAt = elapsed }
            persist()
        }
    }

    private var animTime: TimeInterval = 0
    private var lastTick: Date = Date()
    private var lastSave: TimeInterval = 0
    private var timer: Timer?

    var screenBounds: CGRect {
        NSScreen.main?.frame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
    }

    init() {
        let saved = UserDefaults.standard.double(forKey: INTERVAL_KEY)
        self.intervalSeconds = saved > 0 ? saved : DEFAULT_INTERVAL

        load()

        lastTick = Date()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    func canStartAdoption(breed: Breed) -> Bool {
        adoptingBreedId == nil && !dogs.contains(where: { $0.breedId == breed.id })
    }

    func startAdoption(breed: Breed) {
        guard canStartAdoption(breed: breed) else { return }
        adoptingBreedId = breed.id
        adoptionStartedAt = elapsed
        persist()
    }

    func cancelAdoption() {
        adoptingBreedId = nil
        persist()
    }

    func setSelected(_ id: UUID) {
        selectedDogId = id
        persist()
    }

    func toggleVisible(_ id: UUID) {
        if let dog = dogs.first(where: { $0.id == id }) {
            dog.visible.toggle()
            persist()
        }
    }

    func toggle() {
        isPlaying.toggle()
        if isPlaying { lastTick = Date() }
    }

    func resetSession() {
        isPlaying = false
        let preserved = adoptingBreedId == nil ? 0 : max(0, elapsed - adoptionStartedAt)
        elapsed = 0
        adoptionStartedAt = -preserved
        persist()
    }

    var adoptionProgress: Double {
        guard adoptingBreedId != nil else { return 0 }
        return min(1.0, max(0, (elapsed - adoptionStartedAt) / intervalSeconds))
    }

    var adoptionRemaining: TimeInterval {
        guard adoptingBreedId != nil else { return 0 }
        return max(0, intervalSeconds - (elapsed - adoptionStartedAt))
    }

    private func tick() {
        let now = Date()
        let dt = min(0.1, now.timeIntervalSince(lastTick))
        lastTick = now
        animTime += dt

        if isPlaying {
            elapsed += dt
            if let breedId = adoptingBreedId,
               elapsed - adoptionStartedAt >= intervalSeconds {
                if let breed = DogResources.breed(byId: breedId),
                   !dogs.contains(where: { $0.breedId == breedId }) {
                    let name = DOG_NAMES.randomElement()!
                    let dog = DogEntity(breed: breed, name: name, bounds: screenBounds)
                    dogs.append(dog)
                    if selectedDogId == nil { selectedDogId = dog.id }
                }
                adoptingBreedId = nil
                persist()
            }
        }

        let bounds = screenBounds
        for dog in dogs {
            dog.update(dt: dt, now: animTime, bounds: bounds,
                       isPlaying: isPlaying, isSelected: dog.id == selectedDogId)
        }

        if animTime - lastSave > 10 {
            persist()
            lastSave = animTime
        }
    }

    private func persist() {
        let states = dogs.map { $0.toState() }
        if let data = try? JSONEncoder().encode(states) {
            UserDefaults.standard.set(data, forKey: DOGS_KEY)
        }
        if let id = selectedDogId {
            UserDefaults.standard.set(id.uuidString, forKey: SELECTED_KEY)
        } else {
            UserDefaults.standard.removeObject(forKey: SELECTED_KEY)
        }
        if let breedId = adoptingBreedId {
            UserDefaults.standard.set(breedId, forKey: ADOPTING_KEY)
            let progress = max(0, elapsed - adoptionStartedAt)
            UserDefaults.standard.set(progress, forKey: ADOPTION_PROGRESS_KEY)
        } else {
            UserDefaults.standard.removeObject(forKey: ADOPTING_KEY)
            UserDefaults.standard.removeObject(forKey: ADOPTION_PROGRESS_KEY)
        }
    }

    private func load() {
        let bounds = screenBounds
        if let data = UserDefaults.standard.data(forKey: DOGS_KEY),
           let states = try? JSONDecoder().decode([DogState].self, from: data) {
            dogs = states.map { DogEntity(state: $0, bounds: bounds) }
        }
        if let s = UserDefaults.standard.string(forKey: SELECTED_KEY),
           let id = UUID(uuidString: s),
           dogs.contains(where: { $0.id == id }) {
            selectedDogId = id
        } else {
            selectedDogId = dogs.first?.id
        }
        if let savedId = UserDefaults.standard.string(forKey: ADOPTING_KEY),
           DogResources.breed(byId: savedId) != nil,
           !dogs.contains(where: { $0.breedId == savedId }) {
            adoptingBreedId = savedId
            let progress = UserDefaults.standard.double(forKey: ADOPTION_PROGRESS_KEY)
            adoptionStartedAt = -progress
        }
    }
}
