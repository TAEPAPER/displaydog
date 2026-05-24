import SwiftUI

struct ControlView: View {
    @ObservedObject var model: FocusModel
    @ObservedObject var social: SocialModel
    var onQuit: () -> Void

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 14) {
                Text(format(model.elapsed))
                    .font(.system(size: 40, weight: .ultraLight, design: .monospaced))
                    .foregroundStyle(.white)
                    .monospacedDigit()

                HStack(spacing: 14) {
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

                    ZStack(alignment: .topTrailing) {
                        Button(action: { social.friendsVisible.toggle() }) {
                            Image(systemName: "person.2.fill")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(.white.opacity(social.friendsVisible ? 0.95 : 0.55))
                                .frame(width: 34, height: 34)
                                .background(Circle().fill(.white.opacity(social.friendsVisible ? 0.22 : 0.10)))
                        }
                        .buttonStyle(.plain)
                        .help("친구")

                        if !social.pendingIncoming.isEmpty {
                            Circle()
                                .fill(Color.red)
                                .frame(width: 9, height: 9)
                                .overlay(Circle().stroke(.black, lineWidth: 1.5))
                                .offset(x: 2, y: -2)
                        }
                    }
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

func intervalLabel(_ s: TimeInterval) -> String {
    let n = Int(s)
    if n >= 3600 && n % 3600 == 0 { return "\(n / 3600)시간" }
    if n >= 60 && n % 60 == 0 { return "\(n / 60)분" }
    return "\(n)초"
}
