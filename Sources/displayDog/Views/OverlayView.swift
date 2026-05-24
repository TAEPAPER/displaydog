import SwiftUI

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

/// Friend's dog visiting the local screen. Renders a purple owner badge so it
/// is visually distinct from the local user's dogs.
struct VisitorSpriteView: View {
    @ObservedObject var visitor: VisitorEntity

    var body: some View {
        let stage = visitor.currentStage()
        let breed = DogResources.breed(byId: visitor.visit.dog.breedId)
        let url = breed.flatMap { DogResources.gifURL(breed: $0, stage: stage) }

        ZStack {
            if let url = url {
                AnimatedGIF(url: url)
                    .frame(width: DOG_DISPLAY_SIZE, height: DOG_DISPLAY_SIZE)
                    .scaleEffect(x: visitor.facingRight ? 1 : -1, y: 1)
            } else {
                Circle()
                    .fill(Color.purple.opacity(0.5))
                    .frame(width: 60, height: 60)
            }

            VStack {
                HStack(spacing: 3) {
                    Image(systemName: "person.fill")
                        .font(.system(size: 7))
                    Text("\(visitor.visit.dog.name) · \(visitor.visit.fromDisplayName)네")
                        .font(.system(size: 10, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.purple.opacity(0.75)))
                .offset(y: -DOG_DISPLAY_SIZE / 2 + 14)
                Spacer()
            }
        }
        .frame(width: DOG_DISPLAY_SIZE, height: DOG_DISPLAY_SIZE)
        .position(visitor.position)
    }
}

struct OverlayView: View {
    @ObservedObject var model: FocusModel
    @ObservedObject var social: SocialModel

    var body: some View {
        let awayDogIds = Set(social.activeOutgoing.map { $0.dog.dogId })

        ZStack {
            ForEach(model.dogs.filter { $0.visible && !awayDogIds.contains($0.id) }) { dog in
                DogSpriteView(dog: dog, model: model)
            }
            ForEach(social.visitorEntities) { visitor in
                VisitorSpriteView(visitor: visitor)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.clear)
        .ignoresSafeArea()
    }
}
