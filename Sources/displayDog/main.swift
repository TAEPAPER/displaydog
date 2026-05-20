import SwiftUI
import AppKit
import Combine

// MARK: - Constants

let INTERVAL_PRESETS: [(label: String, seconds: TimeInterval)] = [
    ("10초", 10),
    ("1분", 60),
    ("10분", 600),
    ("30분", 1800),
    ("1시간", 3600),
    ("2시간", 7200),
]
let DEFAULT_INTERVAL: TimeInterval = 10
let INTERVAL_KEY = "intervalSeconds"
let DOGS_KEY = "dogs.v2"
let SELECTED_KEY = "selectedDog"
let ADOPTING_KEY = "adoptingBreedId"
let ADOPTION_PROGRESS_KEY = "adoptionProgressSeconds"
let DOG_DISPLAY_SIZE: CGFloat = 130
let BASELINE_PADDING: CGFloat = 8     // gap between feet and screen bottom

let DOG_NAMES = ["초코", "보리", "콩이", "두부", "뭉치", "구름", "모카", "감자",
                 "토토", "단비", "복실", "별이", "방울", "꼬미", "솜이", "달이",
                 "포포", "쫑이", "댕댕", "쿠키", "라떼", "꿀이", "탱고", "삐삐"]

// MARK: - Manifest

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

// MARK: - Resource Loading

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

// MARK: - Dog Entity

struct DogState: Codable {
    var id: UUID
    var breedId: String
    var name: String
    var adoptedAt: Date
    var personalSeconds: Double
    var visible: Bool
}

final class DogEntity: Identifiable, ObservableObject {
    let id: UUID
    let breedId: String
    let adoptedAt: Date
    @Published var name: String
    @Published var personalSeconds: Double
    @Published var visible: Bool

    @Published var position: CGPoint
    @Published var facingRight: Bool
    var velocity: CGFloat
    private var pauseUntil: TimeInterval = 0

    init(breed: Breed, name: String, bounds: CGRect) {
        self.id = UUID()
        self.breedId = breed.id
        self.name = name
        self.adoptedAt = Date()
        self.personalSeconds = 0
        self.visible = true
        let dir: CGFloat = Bool.random() ? 1 : -1
        let speed = CGFloat.random(in: 22...45)
        self.velocity = dir * speed
        self.facingRight = dir > 0
        let baseline = bounds.height - DOG_DISPLAY_SIZE * 0.453 - BASELINE_PADDING
        self.position = CGPoint(
            x: CGFloat.random(in: 100..<max(101, bounds.width - 100)),
            y: baseline
        )
    }

    init(state: DogState, bounds: CGRect) {
        self.id = state.id
        self.breedId = state.breedId
        self.name = state.name
        self.adoptedAt = state.adoptedAt
        self.personalSeconds = state.personalSeconds
        self.visible = state.visible
        let dir: CGFloat = Bool.random() ? 1 : -1
        let speed = CGFloat.random(in: 22...45)
        self.velocity = dir * speed
        self.facingRight = dir > 0
        let baseline = bounds.height - DOG_DISPLAY_SIZE * 0.453 - BASELINE_PADDING
        self.position = CGPoint(
            x: CGFloat.random(in: 100..<max(101, bounds.width - 100)),
            y: baseline
        )
    }

    func toState() -> DogState {
        DogState(id: id, breedId: breedId, name: name,
                 adoptedAt: adoptedAt, personalSeconds: personalSeconds, visible: visible)
    }

    func currentStage() -> GrowthStage {
        DogResources.stage(forSeconds: personalSeconds)
    }

    func update(dt: Double, now: TimeInterval, bounds: CGRect,
                isPlaying: Bool, isSelected: Bool) {
        if isPlaying && isSelected {
            personalSeconds += dt
        }

        let baseline = bounds.height - DOG_DISPLAY_SIZE * 0.453 - BASELINE_PADDING

        // Sometimes pause briefly
        if now < pauseUntil {
            position.y = baseline
            return
        }
        if Double.random(in: 0..<1) < 0.0025 {
            pauseUntil = now + Double.random(in: 0.6...2.2)
            return
        }

        var newX = position.x + velocity * CGFloat(dt)
        let margin: CGFloat = 60
        if newX < margin {
            newX = margin
            velocity = abs(velocity)
        }
        if newX > bounds.width - margin {
            newX = bounds.width - margin
            velocity = -abs(velocity)
        }
        if Double.random(in: 0..<1) < 0.0015 {
            velocity = -velocity
        }
        facingRight = velocity > 0
        position = CGPoint(x: newX, y: baseline)
    }
}

// MARK: - Focus Model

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
            // restart in-progress adoption from zero when interval length changes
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

    /// True if `breed` can be picked for a NEW adoption (no slot in progress, not owned).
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
        // Preserve in-progress adoption progress when zeroing the visible timer.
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
        // Restore in-progress adoption (validate breed exists & not already owned)
        if let savedId = UserDefaults.standard.string(forKey: ADOPTING_KEY),
           DogResources.breed(byId: savedId) != nil,
           !dogs.contains(where: { $0.breedId == savedId }) {
            adoptingBreedId = savedId
            let progress = UserDefaults.standard.double(forKey: ADOPTION_PROGRESS_KEY)
            adoptionStartedAt = -progress  // elapsed=0, so elapsed - startedAt = progress
        }
    }
}

// MARK: - Animated GIF View

final class FlexibleImageView: NSImageView {
    var currentURL: URL?

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)
    }
}

struct AnimatedGIF: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> FlexibleImageView {
        let v = FlexibleImageView()
        v.imageScaling = .scaleProportionallyUpOrDown
        v.imageAlignment = .alignBottom
        v.canDrawSubviewsIntoLayer = true
        v.animates = true
        v.wantsLayer = true
        v.layer?.magnificationFilter = .nearest
        v.layer?.minificationFilter = .nearest
        v.setContentHuggingPriority(.defaultLow, for: .horizontal)
        v.setContentHuggingPriority(.defaultLow, for: .vertical)
        v.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        v.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        v.currentURL = url
        v.image = NSImage(contentsOf: url)
        return v
    }

    func updateNSView(_ nsView: FlexibleImageView, context: Context) {
        // Reload only when URL actually changes (e.g. stage evolves).
        // Avoids resetting the GIF animation every redraw.
        guard nsView.currentURL != url else { return }
        nsView.currentURL = url
        nsView.animates = false
        nsView.image = nil
        nsView.image = NSImage(contentsOf: url)
        nsView.animates = true
    }
}

// MARK: - Overlay (dogs walking at bottom)

struct DogSpriteView: View {
    @ObservedObject var dog: DogEntity
    @ObservedObject var model: FocusModel

    var body: some View {
        let stage = dog.currentStage()
        let breed = DogResources.breed(byId: dog.breedId)
        let url = breed.flatMap { DogResources.gifURL(breed: $0, stage: stage) }
        let isSelected = model.selectedDogId == dog.id

        ZStack {
            if let url = url {
                AnimatedGIF(url: url)
                    .frame(width: DOG_DISPLAY_SIZE, height: DOG_DISPLAY_SIZE)
                    .scaleEffect(x: dog.facingRight ? 1 : -1, y: 1)
            } else {
                Circle()
                    .fill(Color.orange.opacity(0.7))
                    .frame(width: 60, height: 60)
            }

            if isSelected {
                VStack {
                    HStack(spacing: 4) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 8))
                        Text(dog.name)
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(.black.opacity(0.55)))
                    .offset(y: -DOG_DISPLAY_SIZE / 2 + 18)
                    Spacer()
                }
            }
        }
        .frame(width: DOG_DISPLAY_SIZE, height: DOG_DISPLAY_SIZE)
        .position(dog.position)
    }
}

struct OverlayView: View {
    @ObservedObject var model: FocusModel

    var body: some View {
        ZStack {
            ForEach(model.dogs.filter { $0.visible }) { dog in
                DogSpriteView(dog: dog, model: model)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.clear)
        .ignoresSafeArea()
    }
}

// MARK: - Control Panel

struct ControlView: View {
    @ObservedObject var model: FocusModel
    var onQuit: () -> Void

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 14) {
                Text(format(model.elapsed))
                    .font(.system(size: 40, weight: .ultraLight, design: .monospaced))
                    .foregroundStyle(.white)
                    .monospacedDigit()

                HStack(spacing: 18) {
                    Button(action: { model.resetSession() }) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(.white.opacity(0.7))
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(.white.opacity(0.12)))
                    }
                    .buttonStyle(.plain)

                    Button(action: { model.toggle() }) {
                        Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundStyle(.black)
                            .frame(width: 60, height: 60)
                            .background(Circle().fill(.white))
                            .shadow(color: .black.opacity(0.3), radius: 8, y: 3)
                    }
                    .buttonStyle(.plain)

                    Button(action: { model.dexVisible.toggle() }) {
                        Image(systemName: "pawprint.circle.fill")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(.white.opacity(model.dexVisible ? 0.95 : 0.55))
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(.white.opacity(model.dexVisible ? 0.22 : 0.10)))
                    }
                    .buttonStyle(.plain)
                }

                VStack(spacing: 6) {
                    HStack(spacing: 6) {
                        if let breedId = model.adoptingBreedId,
                           let breed = DogResources.breed(byId: breedId) {
                            Image(systemName: "hourglass")
                                .font(.system(size: 10))
                            Text("\(breed.name) 분양 중")
                                .font(.system(size: 12, weight: .semibold))
                        } else {
                            Image(systemName: "pawprint.fill")
                                .font(.system(size: 11))
                            Text("\(model.dogs.count)/\(DogResources.manifest.breeds.count) 분양 완료")
                                .font(.system(size: 12, weight: .medium))
                        }
                    }
                    .foregroundStyle(model.adoptingBreedId != nil ? .yellow : .white.opacity(0.85))

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(.white.opacity(0.15))
                            Capsule().fill(Color.yellow.opacity(model.adoptingBreedId != nil ? 0.9 : 0))
                                .frame(width: geo.size.width * model.adoptionProgress)
                        }
                    }
                    .frame(width: 180, height: 4)

                    Text(adoptionFooter())
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.55))
                }

                Divider().background(.white.opacity(0.1)).frame(width: 180)

                Menu {
                    ForEach(INTERVAL_PRESETS, id: \.seconds) { preset in
                        Button {
                            model.intervalSeconds = preset.seconds
                        } label: {
                            if model.intervalSeconds == preset.seconds {
                                Label(preset.label, systemImage: "checkmark")
                            } else {
                                Text(preset.label)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "clock")
                            .font(.system(size: 10))
                        Text("분양 주기: \(intervalLabel(model.intervalSeconds))")
                            .font(.system(size: 11, weight: .medium))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8, weight: .bold))
                    }
                    .foregroundStyle(.white.opacity(0.75))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(.white.opacity(0.1)))
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 18)
            .frame(width: 260)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(.black.opacity(0.62))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(.white.opacity(0.08), lineWidth: 1)
            )

            Button(action: onQuit) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white.opacity(0.6))
                    .frame(width: 20, height: 20)
                    .background(Circle().fill(.white.opacity(0.1)))
            }
            .buttonStyle(.plain)
            .padding(10)
        }
    }

    private func format(_ t: TimeInterval) -> String {
        let total = Int(t)
        return String(format: "%02d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
    }

    private func adoptionFooter() -> String {
        guard model.adoptingBreedId != nil else {
            return "도감에서 [분양받기] 선택"
        }
        let rem = Int(ceil(model.adoptionRemaining))
        if model.intervalSeconds >= 3600 {
            let h = rem / 3600, m = (rem % 3600) / 60, s = rem % 60
            return String(format: "남은 시간 %02d:%02d:%02d", h, m, s)
        } else if model.intervalSeconds >= 60 {
            return String(format: "남은 시간 %02d:%02d", rem / 60, rem % 60)
        } else {
            return "남은 시간 \(rem)s"
        }
    }
}

private func intervalLabel(_ s: TimeInterval) -> String {
    let n = Int(s)
    if n >= 3600 && n % 3600 == 0 { return "\(n / 3600)시간" }
    if n >= 60 && n % 60 == 0 { return "\(n / 60)분" }
    return "\(n)초"
}

// MARK: - Dex (강아지 도감)

/// One slot in the dex — either locked (no dog yet) or unlocked (has dog).
struct DexCellView: View {
    let breed: Breed
    let dog: DogEntity?
    @ObservedObject var model: FocusModel

    var body: some View {
        if let dog = dog {
            AdoptedCell(breed: breed, dog: dog, model: model)
        } else {
            LockedCell(breed: breed, model: model)
        }
    }
}

private struct LockedCell: View {
    let breed: Breed
    @ObservedObject var model: FocusModel

    var body: some View {
        let babyStage = DogResources.manifest.stages
            .min(by: { $0.thresholdSeconds < $1.thresholdSeconds })!
        let babyURL = DogResources.gifURL(breed: breed, stage: babyStage)

        let isThis = model.adoptingBreedId == breed.id
        let isOther = model.adoptingBreedId != nil && !isThis
        let canStart = model.canStartAdoption(breed: breed)
        let progress = isThis ? model.adoptionProgress : 0

        VStack(spacing: 5) {
            ZStack {
                if let url = babyURL {
                    AnimatedGIF(url: url)
                        .frame(width: 64, height: 64)
                        .brightness(-1.0)
                        .opacity(isThis ? 0.75 : 0.55)
                }
                if isThis {
                    Text(remainingLabel())
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(.yellow)
                        .shadow(color: .black.opacity(0.6), radius: 1)
                } else {
                    Image(systemName: "questionmark")
                        .font(.system(size: 18, weight: .heavy))
                        .foregroundStyle(.white.opacity(isOther ? 0.35 : 0.75))
                }
            }
            .frame(width: 84, height: 84)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isThis ? Color.yellow.opacity(0.10) : Color.white.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isThis ? Color.yellow.opacity(0.6) : Color.white.opacity(0.08),
                            lineWidth: 1)
            )

            // Per-cell progress bar (only while this slot is incubating)
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.12))
                Capsule().fill(Color.yellow)
                    .frame(width: 84 * progress)
            }
            .frame(width: 84, height: 3)
            .opacity(isThis ? 1 : 0)

            Text(breed.name)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(isThis ? 0.95 : 0.7))
                .lineLimit(1)
            Text(isThis ? "분양 중" : "미분양")
                .font(.system(size: 9))
                .foregroundStyle(isThis ? .yellow.opacity(0.85) : .white.opacity(0.35))

            if isThis {
                Button(action: { model.cancelAdoption() }) {
                    Text("취소")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white.opacity(0.75))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(.white.opacity(0.15)))
                }
                .buttonStyle(.plain)
            } else {
                Button(action: { model.startAdoption(breed: breed) }) {
                    Text("분양받기")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(canStart ? .black : .white.opacity(0.35))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(canStart ? Color.yellow : Color.white.opacity(0.08))
                        )
                }
                .buttonStyle(.plain)
                .disabled(!canStart)
                .help(isOther ? "다른 분양 진행 중" : "이 강아지 분양 시작")
            }
        }
        .padding(.vertical, 4)
    }

    private func remainingLabel() -> String {
        let rem = Int(ceil(model.adoptionRemaining))
        return String(format: "%02d:%02d", rem / 60, rem % 60)
    }
}

private struct AdoptedCell: View {
    let breed: Breed
    @ObservedObject var dog: DogEntity
    @ObservedObject var model: FocusModel

    var body: some View {
        let stage = dog.currentStage()
        let url = DogResources.gifURL(breed: breed, stage: stage)
        let isSelected = model.selectedDogId == dog.id

        VStack(spacing: 5) {
            ZStack {
                if let url = url {
                    AnimatedGIF(url: url)
                        .frame(width: 72, height: 72)
                        .opacity(dog.visible ? 1.0 : 0.35)
                }
                if !dog.visible {
                    Image(systemName: "eye.slash")
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
            .frame(width: 84, height: 84)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? Color.yellow.opacity(0.18) : Color.white.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isSelected ? Color.yellow.opacity(0.9) : Color.white.opacity(0.1),
                            lineWidth: isSelected ? 2 : 1)
            )
            .onTapGesture { model.setSelected(dog.id) }

            Text(dog.name)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)

            Text("\(breed.name) · \(stage.label)")
                .font(.system(size: 9))
                .foregroundStyle(.white.opacity(0.55))
                .lineLimit(1)

            HStack(spacing: 10) {
                Button(action: { model.toggleVisible(dog.id) }) {
                    Image(systemName: dog.visible ? "eye.fill" : "eye.slash.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(dog.visible ? 0.85 : 0.4))
                }
                .buttonStyle(.plain)
                .help(dog.visible ? "화면에서 숨기기" : "화면에 표시")

                Button(action: { model.setSelected(dog.id) }) {
                    Image(systemName: isSelected ? "star.fill" : "star")
                        .font(.system(size: 11))
                        .foregroundStyle(isSelected ? .yellow : .white.opacity(0.45))
                }
                .buttonStyle(.plain)
                .help(isSelected ? "키우는 중" : "이 강아지 키우기")
            }
        }
        .padding(.vertical, 4)
    }
}

struct DexView: View {
    @ObservedObject var model: FocusModel

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "pawprint.fill")
                    .foregroundStyle(.white.opacity(0.85))
                Text("강아지 도감")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                Spacer()
                if let breedId = model.adoptingBreedId,
                   let breed = DogResources.breed(byId: breedId) {
                    HStack(spacing: 3) {
                        Image(systemName: "hourglass")
                            .font(.system(size: 9))
                        Text("\(breed.name) 분양 중")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(.yellow)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(.yellow.opacity(0.12)))
                }
                Text("\(model.dogs.count)/\(DogResources.manifest.breeds.count)")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.55))
                Button(action: { model.dexVisible = false }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white.opacity(0.5))
                        .frame(width: 18, height: 18)
                        .background(Circle().fill(.white.opacity(0.1)))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider().background(.white.opacity(0.08))

            ScrollView {
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(DogResources.manifest.breeds) { breed in
                        let dog = model.dogs.first(where: { $0.breedId == breed.id })
                        DexCellView(breed: breed, dog: dog, model: model)
                    }
                }
                .padding(14)
            }
        }
        .frame(width: 340, height: 440)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.black.opacity(0.7))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.white.opacity(0.08), lineWidth: 1)
        )
    }
}

// MARK: - Windows

final class DraggableWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = FocusModel()
    var overlayWindow: NSWindow?
    var controlWindow: NSWindow?
    var dexWindow: NSWindow?
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenu()
        guard let screen = NSScreen.main else { return }

        // Overlay
        let overlay = NSWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        overlay.isOpaque = false
        overlay.backgroundColor = .clear
        overlay.hasShadow = false
        overlay.level = .floating
        overlay.ignoresMouseEvents = true
        overlay.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        overlay.contentView = NSHostingView(rootView: OverlayView(model: model))
        overlay.setFrame(screen.frame, display: true)
        overlay.orderFrontRegardless()
        self.overlayWindow = overlay

        // Control panel
        let panelSize = NSSize(width: 260, height: 260)
        let panelOrigin = NSPoint(
            x: screen.frame.midX - panelSize.width / 2,
            y: screen.frame.midY - panelSize.height / 2
        )
        let control = DraggableWindow(
            contentRect: NSRect(origin: panelOrigin, size: panelSize),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        control.isOpaque = false
        control.backgroundColor = .clear
        control.hasShadow = true
        control.level = .floating
        control.isMovableByWindowBackground = true
        control.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        control.contentView = NSHostingView(
            rootView: ControlView(model: model, onQuit: { NSApp.terminate(nil) })
        )
        control.makeKeyAndOrderFront(nil)
        self.controlWindow = control

        // Dex panel
        let dexSize = NSSize(width: 340, height: 420)
        let dexOrigin = NSPoint(
            x: screen.frame.maxX - dexSize.width - 40,
            y: screen.frame.midY - dexSize.height / 2
        )
        let dex = DraggableWindow(
            contentRect: NSRect(origin: dexOrigin, size: dexSize),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        dex.isOpaque = false
        dex.backgroundColor = .clear
        dex.hasShadow = true
        dex.level = .floating
        dex.isMovableByWindowBackground = true
        dex.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        dex.contentView = NSHostingView(rootView: DexView(model: model))
        dex.orderFront(nil)
        self.dexWindow = dex

        // Mirror dexVisible into window visibility
        model.$dexVisible
            .receive(on: DispatchQueue.main)
            .sink { [weak self] visible in
                if visible {
                    self?.dexWindow?.orderFront(nil)
                } else {
                    self?.dexWindow?.orderOut(nil)
                }
            }
            .store(in: &cancellables)

        NSApp.activate(ignoringOtherApps: true)
    }

    private func setupMenu() {
        let mainMenu = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(
            NSMenuItem(title: "displayDog 종료",
                       action: #selector(NSApplication.terminate(_:)),
                       keyEquivalent: "q")
        )
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)
        NSApp.mainMenu = mainMenu
    }
}

// MARK: - Entry

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
