//
//  CreateVoteReactor.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import AVFoundation
import Combine
import CombineReactor
import Core
import DesignSystem
import Domain
import Photos
import UIKit

public final class CreateVoteReactor: BaseReactor<CreateVoteAction, CreateVoteMutation, CreateVoteState> {
    private weak var delegate: CreateVoteDelegate?

    private let uploadsRepository: UploadsRepository
    private let feedRepository: FeedRepository
    private let pendingRepository: PendingVoteCreateInfoRepository
    private let analytics: AnalyticsTracking
    private var pendingInfo: PendingVoteCreateInfo?
    private var autoSave: AnyCancellable?
    private var lastTouchedField: String?
    private var externalNavigationPending = false
    private var didCompleteVoteCreate = false

    private var aiTask: Task<Void, Never>?
    private var aiRequestID: UUID?
    private var aiStartedAt: TimeInterval = 0
    private var writingMode: VoteWritingMode?
    private var aiFilledValues: [VoteWritingField: String] = [:]
    private var uploadedImages: [UUID: UploadedImage] = [:]
    private let titleLimitCount = 40
    private var didCheckPending = false

    public init(
        uploadsRepository: UploadsRepository,
        feedRepository: FeedRepository,
        pendingVoteCreateInfoRepository: PendingVoteCreateInfoRepository,
        userRepository: UserRepository,
        analytics: AnalyticsTracking,
        argument: Argument
    ) {
        self.uploadsRepository = uploadsRepository
        self.feedRepository = feedRepository
        pendingRepository = pendingVoteCreateInfoRepository
        self.analytics = analytics
        delegate = argument.delegate
        super.init(initialState: CreateVoteState())
        let draftPublisher: AnyPublisher<PendingVoteCreateInfo, Never> = state.map { state -> PendingVoteCreateInfo in
            PendingVoteCreateInfo(category: state.category, linkURL: state.linkURL, title: state.title, price: state.price, content: state.contents)
        }.eraseToAnyPublisher()
        autoSave = draftPublisher.removeDuplicates().dropFirst()
            .debounce(for: .milliseconds(500), scheduler: RunLoop.main)
            .sink { [weak self] in
                self?.pendingRepository.savePendingVoteCreateInfo($0)
            }
        analytics.track(name: "vote_create_started", properties: ["entry_source": "home", "is_logged_in": userRepository.getCachedUser() != nil])
    }

    deinit { aiTask?.cancel() }

    public override func mutate(action: CreateVoteAction) -> AnyPublisher<CreateVoteMutation, Never> {
        let mutation: CreateVoteMutation
        switch action {
        case .viewDidLoad:
            didCheckPending = true
            return Empty().eraseToAnyPublisher()
        case .prepareAlbum(let imageCount, let useAi):
            guard currentState.step == .album, currentState.aiWritingPhase == nil else { return Empty().eraseToAnyPublisher() }
            analytics.track(name: "vote_create_photos_confirmed", properties: ["image_count": imageCount, "use_ai": useAi])
            aiStartedAt = ProcessInfo.processInfo.systemUptime
            mutation = .prepareAlbum(imageCount: imageCount, useAi: useAi)
        case .albumPreparationFailed:
            if currentState.aiWritingPhase != nil {
                trackAiDraft(result: .failed, imageCount: currentState.aiImageCount)
            }
            mutation = .cancelAiWriting
        case .confirmAlbum(let photos, let useAi):
            guard currentState.step == .album, aiTask == nil, !photos.isEmpty else {
                return Empty().eraseToAnyPublisher()
            }
            let selected = Array(photos.prefix(currentState.maximumPhotoCount))
            if useAi {
                startAiDraft(photos: selected)
            } else {
                writingMode = .manual
            }
            mutation = .confirmAlbum(selected, useAi: useAi)
        case .leaveAlbum(let selectedCount):
            guard currentState.aiWritingPhase == nil else { return Empty().eraseToAnyPublisher() }
            if selectedCount > 0 {
                analytics.track(name: "vote_create_abandoned", properties: ["filled_fields": [VoteWritingField.images.rawValue], "step": "album"])
            }
            clearPending()
            mutation = .dismiss
        case .cancelAiWriting:
            guard currentState.aiWritingPhase != nil else { return Empty().eraseToAnyPublisher() }
            aiTask?.cancel()
            aiTask = nil
            aiRequestID = nil
            trackAiDraft(result: .cancelled, imageCount: currentState.aiImageCount)
            writingMode = nil
            aiFilledValues = [:]
            mutation = .cancelAiWriting
        case .aiDraftPhase(let requestID):
            guard aiRequestID == requestID else { return Empty().eraseToAnyPublisher() }
            mutation = .aiDraftPhase
        case .aiDraftFinished(let requestID, let draft):
            guard aiRequestID == requestID else { return Empty().eraseToAnyPublisher() }
            aiRequestID = nil
            aiTask = nil
            let usable = draft.flatMap { $0.title != nil || $0.content != nil ? $0 : nil }
            writingMode = usable == nil ? .aiFailed : .ai
            aiFilledValues = usable.map { draftValues($0) } ?? [:]
            trackAiDraft(result: draft == nil ? .failed : usable == nil ? .empty : .success, imageCount: currentState.photos.count)
            return [
                .finishAiDraft(usable),
                .snackBar(BNSnackBarItem(
                    text: usable == nil ? "AI 글 작성을 실패했어요. 내용을 입력해 주세요." : "AI로 글 작성을 완료했어요!",
                    icon: usable == nil ? nil : .completed,
                    color: usable == nil ? nil : ColorPalette.gray0
                ))
            ].publisher.eraseToAnyPublisher()
        case .changeTitle(let title):
            lastTouchedField = "title"
            mutation = .changeTitle(String(title.prefix(titleLimitCount)))
        case .changeContents(let text):
            lastTouchedField = "content"
            mutation = .changeContents(String(text.prefix(currentState.contentsLimitCount)))
        case .changeLink(let text):
            lastTouchedField = "link"
            mutation = .changeLink(text)
        case .changePrice(let text):
            guard text.isInt, let value = text.toInt else {
                return Just(.changePrice("")).eraseToAnyPublisher()
            }
            guard value <= Int32.max else {
                return Just(.changePrice(currentState.price)).eraseToAnyPublisher()
            }
            lastTouchedField = "price"
            mutation = .changePrice(value.toCurrency)
        case .selectCategory(let category):
            lastTouchedField = "category"
            mutation = .selectCategory(category)
        case .showCategory: mutation = .present(.category)
        case .addPhoto:
            guard currentState.isPhotoPickerEnabled else {
                return Empty().eraseToAnyPublisher()
            }
            mutation = .present(.photoSource)
        case .choosePhotoSource(let source):
            guard currentState.isPhotoPickerEnabled else {
                return Empty().eraseToAnyPublisher()
            }
            return VoteEffect.run { () -> [CreateVoteMutation] in
                let granted: Bool
                switch source {
                case .album:
                    var status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
                    if status == .notDetermined {
                        status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
                    }
                    granted = status == .authorized || status == .limited
                case .camera:
                    let status = AVCaptureDevice.authorizationStatus(for: .video)
                    if status == .notDetermined {
                        granted = await AVCaptureDevice.requestAccess(for: .video)
                    } else {
                        granted = status == .authorized
                    }
                }
                return [.present(granted ? (source == .album ? .album : .camera) : .permission(source))]
            }.prepend(.present(nil)).eraseToAnyPublisher()
        case .cameraUnavailable: mutation = .snackBar(BNSnackBarItem(text: "이 기기에서는 카메라를 사용할 수 없어요."))
        case .pickedPhoto(let result, let sourceData):
            guard currentState.isPhotoPickerEnabled else {
                return Empty().eraseToAnyPublisher()
            }
            guard !result.data.isEmpty, !sourceData.isEmpty else {
                return photoError()
            }
            lastTouchedField = "images"
            mutation = .addPhoto(CreateVotePhoto(data: result.data, sourceData: sourceData, transform: result.transform))
        case .editedPhoto(let index, let result):
            guard currentState.photos.indices.contains(index) else {
                return Empty().eraseToAnyPublisher()
            }
            guard !result.data.isEmpty else {
                return photoError()
            }
            lastTouchedField = "images"
            mutation = .replacePhoto(index, CreateVotePhoto(data: result.data, sourceData: currentState.photos[index].sourceData, transform: result.transform))
        case .editPhoto(let index):
            guard currentState.photos.indices.contains(index) else {
                return Empty().eraseToAnyPublisher()
            }
            mutation = .present(.editPhoto(index))
        case .removePhoto(let index): mutation = .removePhoto(index)
        case .dismissPresentation: mutation = .present(nil)
        case .cancel, .externalNavigationRequested:
            if case .externalNavigationRequested = action {
                externalNavigationPending = true
            }
            if currentState.aiWritingPhase != nil {
                return mutate(action: .cancelAiWriting)
            }
            if currentState.step == .album {
                return mutate(action: .leaveAlbum(selectedCount: currentState.photos.count))
            }
            if currentState.isWritingInProgress {
                mutation = .present(.cancel)
            } else {
                clearPending()
                mutation = .dismiss
            }
        case .confirmCancel:
            trackAbandoned()
            clearPending()
            mutation = .dismiss
        case .keepWriting:
            if externalNavigationPending {
                externalNavigationPending = false
                NotificationCenter.default.post(name: .cancelCreateVoteExternalNavigation, object: nil)
            }
            mutation = .present(nil)
        case .restorePending:
            guard let pendingInfo else {
                return Empty().eraseToAnyPublisher()
            }
            return [.restore(pendingInfo), .focusPrice].publisher.eraseToAnyPublisher()
        case .postVote:
            guard !currentState.isPosting, currentState.createButtonState == .enabled else { return Empty().eraseToAnyPublisher() }
            guard LinkValidator.isValid(currentState.linkURL) else {
                return [.snackBar(BNSnackBarItem(text: "링크 주소를 다시 확인해 주세요.")), .disablePost].publisher.eraseToAnyPublisher()
            }
            let snapshot = currentState
            return VoteEffect.run { [weak self] in
                await self?.post(snapshot) ?? []
            }.prepend(.posting(true)).eraseToAnyPublisher()
        case .keyboardVisible(let visible): mutation = .keyboardVisible(visible)
        }
        return Just(mutation).eraseToAnyPublisher()
    }

    public override func reduce(state: CreateVoteState, mutation: CreateVoteMutation) -> CreateVoteState {
        var state = state
        var validate = true
        switch mutation {
        case .prepareAlbum(let imageCount, let useAi):
            state.aiImageCount = imageCount
            state.aiWritingPhase = useAi ? .uploading : nil
        case .confirmAlbum(let photos, let useAi):
            state.photos = photos
            state.aiWritingPhase = useAi ? .uploading : nil
            state.step = useAi ? .album : .form
        case .aiDraftPhase:
            state.aiWritingPhase = .drafting
            validate = false
        case .cancelAiWriting:
            state.aiWritingPhase = nil
            state.photos = []
        case .finishAiDraft(let draft):
            if let draft {
                state.title = draft.title.map { String($0.prefix(titleLimitCount)) } ?? state.title
                state.contents = draft.content.map { String($0.prefix(state.contentsLimitCount)) } ?? state.contents
                state.category = draft.category ?? state.category
                if let price = draft.price, price > 0, price <= Int32.max {
                    state.price = Int(price).toCurrency
                }
            }
            state.aiWritingPhase = nil
            state.step = .form
        case .posting(let posting):
            state.isPosting = posting
        case .changeTitle(let text): state.title = text
        case .changeContents(let text):
            state.contents = text
            validate = false
        case .changeLink(let text): state.linkURL = text
        case .changePrice(let text): state.price = text
        case .selectCategory(let category):
            state.category = category
            state.presentation = nil
        case .addPhoto(let photo):
            state.photos.append(photo)
            state.presentation = nil
        case .replacePhoto(let index, let photo):
            if state.photos.indices.contains(index) {
                state.photos[index] = photo
            }
            state.presentation = nil
        case .removePhoto(let index):
            if state.photos.indices.contains(index) {
                state.photos.remove(at: index)
            }
        case .present(let presentation):
            state.presentation = presentation
            validate = false
        case .snackBar(let item):
            state.snackBarEvent.id += 1
            state.snackBarEvent.item = item
            validate = false
        case .restore(let info):
            state.category = info.category
            state.linkURL = info.linkURL
            state.price = info.price
            state.title = info.title
            state.contents = info.content
            state.presentation = nil
        case .disablePost:
            state.createButtonState = .disabled
            validate = false
        case .dismiss:
            state.presentation = nil
            state.dismissEventID += 1
            validate = false
        case .focusPrice:
            state.focusPriceEventID += 1
            validate = false
        case .keyboardVisible(let visible):
            state.isKeyboardVisible = visible
            validate = false
        }
        state.alert = alertConfig(for: state.presentation)
        if validate {
            let valid =
                !state.photos.isEmpty && state.category != nil && !state.price.isEmpty && !state.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            state.createButtonState = valid && !state.isPosting ? .enabled : .disabled
        }
        return state
    }
}

private extension CreateVoteReactor {
    func alertConfig(for presentation: CreateVotePresentation?) -> AlertConfig<CreateVoteAlertAction>? {
        switch presentation {
        case .permission(let source):
            return AlertConfig(
                title: source == .album ? "사진 접근 권한을 허용해주세요" : "카메라 접근 권한을 허용해주세요",
                message: source == .album ? "더 쉽고 편하게 사진을 올릴 수 있어요." : "사진 촬영을 위해 카메라 접근 권한이 필요해요.",
                buttons: [
                    AlertButtonConfig(text: "닫기", role: .secondary, action: .dismiss),
                    AlertButtonConfig(text: "접근 허용하기", role: .primary, action: .openSettings)
                ]
            )
        case .cancel:
            return AlertConfig(
                title: "다음에 등록할까요?",
                message: "지금까지 쓴 내용은 저장되지 않아요.",
                buttons: [
                    AlertButtonConfig(text: "나가기", role: .secondary, action: .confirmCancel),
                    AlertButtonConfig(text: "유지하기", role: .primary, action: .keepWriting)
                ]
            )
        case .restore:
            return AlertConfig(
                title: "이전에 작성하던 글이 있어요!",
                message: "[닫기] 선택 시 해당 내용은 복구할 수 없어요.",
                buttons: [
                    AlertButtonConfig(text: "닫기", role: .secondary, action: .dismiss),
                    AlertButtonConfig(text: "불러오기", role: .primary, action: .restorePending)
                ]
            )
        default:
            return nil
        }
    }

    struct UploadedImage {
        let imageInfo: ImageInfo
        let width: Int
        let height: Int
    }

    @MainActor
    func uploadOnce(_ photo: CreateVotePhoto) async throws -> UploadedImage {
        if let cached = uploadedImages[photo.id] { return cached }
        try Task.checkCancellation()
        let isPNG = photo.data.starts(with: [0x89, 0x50, 0x4E, 0x47])
        let image = UIImage(data: photo.data)
        let info = try await uploadsRepository.postUploadImage(
            data: photo.data,
            fileName: "feed_\(UUID().uuidString).\(isPNG ? "png" : "jpg")",
            contentType: isPNG ? "image/png" : "image/jpeg"
        )
        let uploaded = UploadedImage(imageInfo: info, width: image?.cgImage?.width ?? 0, height: image?.cgImage?.height ?? 0)
        uploadedImages[photo.id] = uploaded
        try Task.checkCancellation()
        return uploaded
    }

    func startAiDraft(photos: [CreateVotePhoto]) {
        let requestID = UUID()
        aiRequestID = requestID
        aiTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                var keys: [String] = []
                for photo in photos {
                    keys.append(try await uploadOnce(photo).imageInfo.s3ObjectKey)
                }
                try Task.checkCancellation()
                send(.aiDraftPhase(requestID))
                let draft = try await feedRepository.createAiDraft(s3ObjectKeys: keys)
                try Task.checkCancellation()
                send(.aiDraftFinished(requestID, draft))
            } catch {
                guard !Task.isCancelled else { return }
                send(.aiDraftFinished(requestID, nil))
            }
        }
    }

    func draftValues(_ draft: FeedAiDraft) -> [VoteWritingField: String] {
        var values: [VoteWritingField: String] = [:]
        if let title = draft.title { values[.title] = String(title.prefix(titleLimitCount)) }
        if let content = draft.content { values[.content] = String(content.prefix(currentState.contentsLimitCount)) }
        if let category = draft.category { values[.category] = category.rawValue }
        if let price = draft.price, price > 0, price <= Int32.max { values[.price] = String(price) }
        return values
    }

    func fieldValues(_ state: CreateVoteState) -> [VoteWritingField: String] {
        [.title: state.title, .content: state.contents, .category: state.category?.rawValue ?? "", .price: state.price.toInt.map(String.init) ?? ""]
    }

    func trackAiDraft(result: VoteAiDraftResult, imageCount: Int) {
        var properties: AnalyticsProperties = [
            "result": result.rawValue,
            "image_count": imageCount,
            "duration_ms": Int((ProcessInfo.processInfo.systemUptime - aiStartedAt) * 1000)
        ]
        if result == .success {
            properties["filled_fields"] = VoteWritingField.aiFields.filter { aiFilledValues[$0] != nil }.map(\.rawValue)
        }
        analytics.track(name: "ai_draft_completed", properties: properties)
    }

    func photoError() -> AnyPublisher<CreateVoteMutation, Never> {
        Just(.snackBar(BNSnackBarItem(text: "사진 데이터를 불러오지 못했어요. 다시 시도해 주세요."))).eraseToAnyPublisher()
    }

    func clearPending() {
        autoSave?.cancel()
        autoSave = nil
        pendingRepository.removePendingVoteCreateInfo()
    }

    @MainActor
    func post(_ state: CreateVoteState) async -> [CreateVoteMutation] {
        guard !state.photos.isEmpty, let category = state.category, let price = state.price.toInt else {
            return [.posting(false)]
        }
        guard
            state.photos.allSatisfy({
                !$0.data.isEmpty
            })
        else {
            return [.posting(false), .snackBar(BNSnackBarItem(text: "사진 데이터를 불러오지 못했어요. 다시 시도해 주세요."))]
        }
        do {
            var uploads: [UploadedImage] = []
            for photo in state.photos {
                uploads.append(try await uploadOnce(photo))
            }
            let info = VoteCreateInfo(
                category: category, price: price, link: state.linkURL, title: state.title, content: state.contents,
                images: uploads.map {
                    .init(s3ObjectKey: $0.imageInfo.s3ObjectKey, imageWidth: $0.width, imageHeight: $0.height)
                })
            let id = try await feedRepository.postVoteFeed(info: info)
            didCompleteVoteCreate = true
            var properties: AnalyticsProperties = ["item_id": id, "vote_title": state.title, "option_count": state.photos.count, "writing_mode": (writingMode ?? .manual).rawValue]
            if writingMode == .ai {
                let values = fieldValues(state)
                properties["ai_edited_fields"] = VoteWritingField.aiFields.filter { field in
                    aiFilledValues[field].map { $0 != values[field] } ?? false
                }.map(\.rawValue)
            }
            analytics.track(name: "vote_create_completed", properties: properties)
            clearPending()
            delegate?.didCreateVote(feedID: id)
            return [.posting(false), .dismiss]
        } catch {
            return [.posting(false), .snackBar(BNSnackBarItem(text: "업로드에 실패했습니다."))]
        }
    }

    func trackAbandoned() {
        guard !didCompleteVoteCreate else { return }
        let state = currentState
        var fields: [String] = []
        if !state.photos.isEmpty {
            fields.append("images")
        }
        if state.category != nil {
            fields.append("category")
        }
        if !state.price.isEmpty {
            fields.append("price")
        }
        if !state.linkURL.isEmpty {
            fields.append("link")
        }
        if !state.title.isEmpty {
            fields.append("title")
        }
        if !state.contents.isEmpty {
            fields.append("content")
        }
        guard !fields.isEmpty else { return }
        var properties: AnalyticsProperties = ["filled_fields": fields, "step": "form"]
        if let writingMode { properties["writing_mode"] = writingMode.rawValue }
        if let lastTouchedField {
            properties["last_step"] = lastTouchedField
        }
        analytics.track(name: "vote_create_abandoned", properties: properties)
    }
}

public extension CreateVoteReactor {
    struct Argument {
        let delegate: CreateVoteDelegate?

        public init(delegate: CreateVoteDelegate? = nil) {
            self.delegate = delegate
        }
    }
}
