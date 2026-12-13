//
//  ProfileEditViewModel.swift
//  Auth
//
//  Created by 문종식 on 2026/11/22.
//

import Combine
import Domain
import Foundation

@MainActor
public final class ProfileEditViewModel: ObservableObject {
    struct State {
        var originalUser: User?
        var nickname = ""
        var selectedImageData: Data?
        var errorMessage: String?
        var isLoading = false
        var isNicknameConfirmationVisible = false

        var trimmedNickname: String { nickname.trimmingCharacters(in: .whitespacesAndNewlines) }
        var isNicknameChanged: Bool { trimmedNickname != originalUser?.nickname }
        var isSaving: Bool { isLoading && originalUser != nil }
        var isSubmitEnabled: Bool {
            originalUser != nil && (isNicknameChanged || selectedImageData != nil)
                && errorMessage == nil && !nickname.isEmpty && !isLoading
        }
    }

    enum Event {
        case message(String)
        case close
        case saved(User)
    }

    @Published private(set) var state = State()
    let events = PassthroughSubject<Event, Never>()
    private let userRepository: UserRepository
    private let uploadsRepository: UploadsRepository
    private var requestTask: Task<Void, Never>?
    private var didLoad = false
    private var uploadedImage: (data: Data, url: String)?

    public init(userRepository: UserRepository, uploadsRepository: UploadsRepository) {
        self.userRepository = userRepository
        self.uploadsRepository = uploadsRepository
    }

    deinit { requestTask?.cancel() }

    func load() {
        guard !didLoad else { return }
        didLoad = true
        state.isLoading = true
        requestTask = Task { [weak self] in
            guard let self else { return }
            do {
                let user = try await userRepository.getMe()
                try Task.checkCancellation()
                var loaded = State()
                loaded.originalUser = user
                loaded.nickname = user.nickname
                state = loaded
            } catch {
                guard !Task.isCancelled else { return }
                state.isLoading = false
                events.send(.message("프로필을 불러오지 못했어요."))
                events.send(.close)
            }
        }
    }

    func changeNickname(_ text: String) {
        guard state.originalUser != nil, !state.isSaving else { return }
        state.nickname = NicknamePolicy.limited(text)
        state.errorMessage = nil
    }

    func selectImage(_ data: Data) {
        guard state.originalUser != nil, !state.isSaving, !data.isEmpty else { return }
        state.selectedImageData = data
    }

    func submit() {
        guard state.isSubmitEnabled else { return }
        guard !state.trimmedNickname.isEmpty else {
            state.errorMessage = NicknameErrorCode.tooShort.message
            return
        }
        if state.isNicknameChanged { state.isNicknameConfirmationVisible = true }
        else { save() }
    }

    func confirmNicknameChange() {
        guard state.isNicknameConfirmationVisible else { return }
        state.isNicknameConfirmationVisible = false
        save()
    }

    func dismissNicknameConfirmation() { state.isNicknameConfirmationVisible = false }
    func cancelLoading() { if !state.isSaving { requestTask?.cancel() } }

    private func save() {
        guard state.isSubmitEnabled else { return }
        let snapshot = state
        let nickname = snapshot.isNicknameChanged ? snapshot.trimmedNickname : nil
        state.isLoading = true
        requestTask = Task { [weak self] in
            guard let self else { return }
            do {
                var imageURL: String?
                if let data = snapshot.selectedImageData {
                    if let cached = uploadedImage, cached.data == data {
                        imageURL = cached.url
                    } else {
                        let image = try await uploadsRepository.postUploadImage(
                            data: data, fileName: "profile_\(UUID().uuidString).jpg", contentType: "image/jpeg"
                        )
                        try Task.checkCancellation()
                        uploadedImage = (data, image.viewUrl)
                        imageURL = image.viewUrl
                    }
                }
                let user = try await userRepository.updateProfile(nickname: nickname, profileImage: imageURL)
                try Task.checkCancellation()
                // Keep saving locked until navigation completes, preventing a second submission.
                events.send(.saved(user))
            } catch {
                guard !Task.isCancelled else { return }
                state.isLoading = false
                if let failure = error as? ProfileUpdateFailure {
                    state.errorMessage = failure.code.message
                } else {
                    events.send(.message("프로필을 수정하지 못했어요. 다시 시도해주세요."))
                }
            }
        }
    }
}
