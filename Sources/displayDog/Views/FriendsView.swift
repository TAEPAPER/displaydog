import AppKit
import SwiftUI

struct FriendsView: View {
    @ObservedObject var model: FocusModel
    @ObservedObject var social: SocialModel

    @State private var codeInput: String = ""
    @State private var sendingTo: Friend? = nil

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider().background(.white.opacity(0.08))

            ScrollView {
                VStack(spacing: 18) {
                    myIdentityCard
                    addFriendRow

                    if !social.pendingIncoming.isEmpty {
                        incomingSection
                    }

                    friendsSection

                    if social.isMockMode {
                        debugSection
                    }
                }
                .padding(14)
            }
        }
        .frame(width: 320, height: 480)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.black.opacity(0.72))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.white.opacity(0.08), lineWidth: 1)
        )
        .sheet(item: $sendingTo) { friend in
            DogPickerView(model: model, social: social, friend: friend) {
                sendingTo = nil
            }
        }
        .alert("오류", isPresented: Binding(
            get: { social.lastError != nil },
            set: { if !$0 { social.dismissError() } }
        ), actions: {
            Button("확인") { social.dismissError() }
        }, message: {
            Text(social.lastError ?? "")
        })
    }

    private var header: some View {
        HStack {
            Image(systemName: "person.2.fill")
                .foregroundStyle(.white.opacity(0.85))
            Text("친구")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
            if !social.pendingIncoming.isEmpty {
                Text("\(social.pendingIncoming.count)")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(Color.red))
            }
            Spacer()
            Button(action: { social.friendsVisible = false }) {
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
    }

    private var myIdentityCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("내 친구 코드")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))

            HStack {
                Text(social.identity?.friendCode ?? "------")
                    .font(.system(size: 22, weight: .bold, design: .monospaced))
                    .foregroundStyle(.yellow)
                    .tracking(3)

                Spacer()

                Button(action: copyMyCode) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.75))
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(.white.opacity(0.12)))
                }
                .buttonStyle(.plain)
                .help("코드 복사")
                .disabled(social.identity == nil)
            }

            Text("이 코드를 친구에게 알려주세요")
                .font(.system(size: 9))
                .foregroundStyle(.white.opacity(0.4))
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.white.opacity(0.05))
        )
    }

    private var addFriendRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("친구 추가")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))

            HStack(spacing: 6) {
                TextField("ABC123", text: $codeInput)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(.white.opacity(0.08))
                    )
                    .onSubmit(submitCode)

                Button(action: submitCode) {
                    Text("추가")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(canSubmit ? .black : .white.opacity(0.35))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(
                            Capsule().fill(canSubmit ? Color.yellow : Color.white.opacity(0.08))
                        )
                }
                .buttonStyle(.plain)
                .disabled(!canSubmit)
            }
        }
    }

    private var incomingSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("놀러온 강아지")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))

            VStack(spacing: 6) {
                ForEach(social.pendingIncoming) { visit in
                    incomingRow(visit)
                }
            }
        }
    }

    private func incomingRow(_ visit: Visit) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "pawprint.fill")
                .foregroundStyle(.purple.opacity(0.9))
                .font(.system(size: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text("\(visit.fromDisplayName)의 \(visit.dog.name)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                Text(DogResources.breed(byId: visit.dog.breedId)?.name ?? visit.dog.breedId)
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.5))
            }
            Spacer()
            Button {
                Task { await social.decline(visit: visit) }
            } label: {
                Text("거절")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(.white.opacity(0.1)))
            }
            .buttonStyle(.plain)

            Button {
                Task { await social.accept(visit: visit) }
            } label: {
                Text("환영")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.yellow))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.purple.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.purple.opacity(0.4), lineWidth: 1)
        )
    }

    private var friendsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("내 친구 (\(social.friends.count))")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
                Spacer()
            }

            if social.friends.isEmpty {
                Text("아직 친구가 없습니다.\n위에서 친구 코드를 입력해 추가해보세요.")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.35))
                    .multilineTextAlignment(.leading)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 6) {
                    ForEach(social.friends) { friend in
                        friendRow(friend)
                    }
                }
            }

            if !social.visitingIncoming.isEmpty {
                Divider().background(.white.opacity(0.08)).padding(.vertical, 4)
                Text("우리집에서 노는 중")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
                VStack(spacing: 6) {
                    ForEach(social.visitingIncoming) { visit in
                        visitingRow(visit)
                    }
                }
            }
        }
    }

    private func friendRow(_ friend: Friend) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "person.crop.circle.fill")
                .foregroundStyle(.white.opacity(0.6))
                .font(.system(size: 18))
            VStack(alignment: .leading, spacing: 2) {
                Text(friend.displayName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                Text(friend.friendCode)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.4))
            }
            Spacer()
            Button {
                Task { await social.removeFriend(uid: friend.uid) }
            } label: {
                Image(systemName: "minus.circle")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.35))
            }
            .buttonStyle(.plain)
            .help("친구 삭제")

            Button {
                sendingTo = friend
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "pawprint.fill")
                        .font(.system(size: 9))
                    Text("보내기")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(.black)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.yellow))
            }
            .buttonStyle(.plain)
            .disabled(sendableDogs.isEmpty)
            .help(sendableDogs.isEmpty ? "보낼 강아지가 없습니다" : "강아지 보내기")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.white.opacity(0.04))
        )
    }

    private func visitingRow(_ visit: Visit) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "pawprint.circle.fill")
                .foregroundStyle(.purple.opacity(0.9))
                .font(.system(size: 14))
            VStack(alignment: .leading, spacing: 2) {
                Text("\(visit.fromDisplayName)의 \(visit.dog.name)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                Text("우리집 방문 중")
                    .font(.system(size: 9))
                    .foregroundStyle(.purple.opacity(0.85))
            }
            Spacer()
            Button {
                Task { await social.sendBack(visit: visit) }
            } label: {
                Text("돌려보내기")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.purple.opacity(0.7)))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.purple.opacity(0.10))
        )
    }

    private var debugSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Divider().background(.white.opacity(0.08))
            Text("디버그 (Mock 모드)")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.orange.opacity(0.7))

            Button {
                social.debugSimulateIncomingVisit()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "ladybug.fill")
                        .font(.system(size: 9))
                    Text("가짜 incoming 받기")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(.black)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.orange.opacity(0.85)))
            }
            .buttonStyle(.plain)
            .help("테스트 친구로부터 임의의 강아지가 pending으로 들어옵니다")
        }
    }

    private var sendableDogs: [DogEntity] {
        let away = Set(social.activeOutgoing.map { $0.dog.dogId })
        return model.dogs.filter { !away.contains($0.id) }
    }

    private var canSubmit: Bool {
        FriendCode.isValid(codeInput.trimmingCharacters(in: .whitespaces))
    }

    private func submitCode() {
        guard canSubmit else { return }
        let code = codeInput
        Task {
            await social.addFriend(byCode: code)
            await MainActor.run { codeInput = "" }
        }
    }

    private func copyMyCode() {
        guard let code = social.identity?.friendCode else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(code, forType: .string)
    }
}

/// Modal sheet shown when the user picks which dog to send to a friend.
struct DogPickerView: View {
    @ObservedObject var model: FocusModel
    @ObservedObject var social: SocialModel
    let friend: Friend
    let onDismiss: () -> Void

    var body: some View {
        let away = Set(social.activeOutgoing.map { $0.dog.dogId })
        let candidates = model.dogs.filter { !away.contains($0.id) }

        VStack(spacing: 0) {
            HStack {
                Text("\(friend.displayName)네에 보낼 강아지")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white.opacity(0.5))
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(.white.opacity(0.1)))
                }
                .buttonStyle(.plain)
            }
            .padding(14)

            Divider().background(.white.opacity(0.1))

            if candidates.isEmpty {
                Text("보낼 수 있는 강아지가 없습니다.")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.55))
                    .padding(30)
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(candidates) { dog in
                            row(for: dog)
                        }
                    }
                    .padding(12)
                }
            }
        }
        .frame(width: 300, height: 360)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.black.opacity(0.92))
        )
    }

    private func row(for dog: DogEntity) -> some View {
        let breed = DogResources.breed(byId: dog.breedId)
        let stage = dog.currentStage()
        let url = breed.flatMap { DogResources.gifURL(breed: $0, stage: stage) }

        return Button {
            Task {
                await social.sendDog(dog, toFriend: friend)
                await MainActor.run { onDismiss() }
            }
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    if let url = url {
                        AnimatedGIF(url: url)
                            .frame(width: 48, height: 48)
                    } else {
                        Circle().fill(.orange.opacity(0.5))
                            .frame(width: 48, height: 48)
                    }
                }
                .frame(width: 56, height: 56)
                .background(RoundedRectangle(cornerRadius: 10).fill(.white.opacity(0.05)))

                VStack(alignment: .leading, spacing: 2) {
                    Text(dog.name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("\(breed?.name ?? dog.breedId) · \(stage.label)")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.5))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white.opacity(0.4))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(.white.opacity(0.04))
            )
        }
        .buttonStyle(.plain)
    }
}
