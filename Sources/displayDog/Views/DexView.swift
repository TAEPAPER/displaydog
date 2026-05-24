import SwiftUI

struct DexCellView: View {
    let breed: Breed
    let dog: DogEntity?
    @ObservedObject var model: FocusModel
    @ObservedObject var social: SocialModel

    var body: some View {
        if let dog = dog {
            AdoptedCell(breed: breed, dog: dog, model: model, social: social)
        } else {
            LockedCell(breed: breed, model: model)
        }
    }
}

struct LockedCell: View {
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

struct AdoptedCell: View {
    let breed: Breed
    @ObservedObject var dog: DogEntity
    @ObservedObject var model: FocusModel
    @ObservedObject var social: SocialModel

    var body: some View {
        let stage = dog.currentStage()
        let url = DogResources.gifURL(breed: breed, stage: stage)
        let isSelected = model.selectedDogId == dog.id
        let awayVisit = social.activeVisit(forDogId: dog.id)
        let isAway = awayVisit != nil

        VStack(spacing: 5) {
            ZStack {
                if let url = url {
                    AnimatedGIF(url: url)
                        .frame(width: 72, height: 72)
                        .opacity(isAway ? 0.25 : (dog.visible ? 1.0 : 0.35))
                }
                if isAway {
                    Image(systemName: "person.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(.purple.opacity(0.85))
                } else if !dog.visible {
                    Image(systemName: "eye.slash")
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
            .frame(width: 84, height: 84)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isAway ? Color.purple.opacity(0.12) :
                          (isSelected ? Color.yellow.opacity(0.18) : Color.white.opacity(0.05)))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isAway ? Color.purple.opacity(0.8) :
                            (isSelected ? Color.yellow.opacity(0.9) : Color.white.opacity(0.1)),
                            lineWidth: (isSelected || isAway) ? 2 : 1)
            )
            .onTapGesture {
                guard !isAway else { return }
                model.setSelected(dog.id)
            }

            Text(dog.name)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)

            if let v = awayVisit {
                Text("\(v.toUid == "self" ? "" : "")놀러감")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.purple.opacity(0.95))
                    .lineLimit(1)

                Button {
                    Task { await social.recall(visit: v) }
                } label: {
                    Text("돌아오라고 하기")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.purple.opacity(0.7)))
                }
                .buttonStyle(.plain)
            } else {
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
        }
        .padding(.vertical, 4)
    }
}

struct DexView: View {
    @ObservedObject var model: FocusModel
    @ObservedObject var social: SocialModel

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
                        DexCellView(breed: breed, dog: dog, model: model, social: social)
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
