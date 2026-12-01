//
//  VoteAlbumViewModel.swift
//  Vote
//
//  Created by 문종식 on 2026/11/21.
//

import Combine
import Photos
import UIKit

/// 사진 접근·앨범·선택 순서와 로딩을 소유합니다. 화면은 이 상태만 렌더링합니다.
@MainActor
final class VoteAlbumViewModel: NSObject, PHPhotoLibraryChangeObserver {
    enum Photo: Equatable {
        case asset(PHAsset)
        case captured(CreateVotePhoto)

        var id: String {
            switch self {
            case .asset(let asset): asset.localIdentifier
            case .captured(let photo): photo.id.uuidString
            }
        }

        static func == (lhs: Photo, rhs: Photo) -> Bool {
            switch (lhs, rhs) {
            case let (.asset(lhs), .asset(rhs)):
                lhs.localIdentifier == rhs.localIdentifier && lhs.modificationDate == rhs.modificationDate
            case let (.captured(lhs), .captured(rhs)):
                lhs.id == rhs.id
            default:
                false
            }
        }
    }

    struct State {
        var access = PHAuthorizationStatus.notDetermined
        var photos: [Photo] = []
        var albums: [PHAssetCollection] = []
        var albumID: String?
        var selectedIDs: [String] = []
        var useAi = true
        var isLoading = false
    }

    @Published private(set) var state = State()
    @Published private(set) var message: String?
    let maximumCount: Int
    private var captured: [Photo] = []
    private var cache: [String: CreateVotePhoto] = [:]
    private var confirmationTask: Task<Void, Never>?
    private var confirmationID: UUID?
    private var activeImageRequest: PHImageRequestID?
    private var imageContinuation: CheckedContinuation<CreateVotePhoto, Error>?
    private var requestID: UUID?

    init(maximumCount: Int) {
        self.maximumCount = maximumCount
        super.init()
        PHPhotoLibrary.shared().register(self)
    }

    deinit {
        PHPhotoLibrary.shared().unregisterChangeObserver(self)
        confirmationTask?.cancel()
        if let activeImageRequest { PHImageManager.default().cancelImageRequest(activeImageRequest) }
    }

    nonisolated func photoLibraryDidChange(_ changeInstance: PHChange) {
        Task { @MainActor [weak self] in self?.reload() }
    }

    func refreshAccess() {
        Task {
            var status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
            if status == .notDetermined {
                status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
            }
            state.access = status
            reload()
        }
    }

    func reload() {
        state.access = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard state.access == .authorized || state.access == .limited else {
            state.photos = captured
            return
        }
        var albums: [PHAssetCollection] = []
        for type in [PHAssetCollectionType.smartAlbum, .album] {
            PHAssetCollection.fetchAssetCollections(with: type, subtype: .any, options: nil).enumerateObjects { album, _, _ in
                let options = PHFetchOptions()
                options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
                if PHAsset.fetchAssets(in: album, options: options).count > 0 { albums.append(album) }
            }
        }
        state.albums = albums
        if let albumID = state.albumID, !albums.contains(where: { $0.localIdentifier == albumID }) { state.albumID = nil }
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
        let assets: PHFetchResult<PHAsset>
        if let album = albums.first(where: { $0.localIdentifier == state.albumID }) {
            assets = PHAsset.fetchAssets(in: album, options: options)
        } else {
            assets = PHAsset.fetchAssets(with: options)
        }
        var photos = state.albumID == nil ? captured : []
        assets.enumerateObjects { asset, _, _ in photos.append(.asset(asset)) }
        // Switching albums retains selection. Revoked access or deleted assets remove only those selections.
        let selectedAssets = Set(PHAsset.fetchAssets(withLocalIdentifiers: state.selectedIDs, options: nil).objectsIDs)
        let capturedIDs = Set(captured.map(\.id))
        state.selectedIDs.removeAll { !selectedAssets.contains($0) && !capturedIDs.contains($0) }
        state.photos = photos
    }

    func selectAlbum(_ id: String?) {
        guard !state.isLoading else { return }
        state.albumID = id
        reload()
    }

    func toggle(_ photo: Photo) {
        guard !state.isLoading else { return }
        if let index = state.selectedIDs.firstIndex(of: photo.id) {
            state.selectedIDs.remove(at: index)
        } else if state.selectedIDs.count < maximumCount {
            state.selectedIDs.append(photo.id)
        } else {
            message = "최대 \(maximumCount)장까지 선택할 수 있어요"
        }
    }

    func setUseAi(_ enabled: Bool) { state.useAi = enabled }

    func addCapture(_ image: UIImage) {
        guard let photo = Self.photo(image) else { message = "사진 데이터를 불러오지 못했어요. 다시 시도해 주세요."; return }
        let item = Photo.captured(photo)
        captured.insert(item, at: 0)
        cache[item.id] = photo
        state.albumID = nil
        reload()
        toggle(item)
        // Like Android's camera flow, keep a captured photo in the library when access permits it.
        guard state.access == .authorized || state.access == .limited else { return }
        Task { [weak self] in
            var assetID: String?
            do {
                try await PHPhotoLibrary.shared().performChanges {
                    assetID = PHAssetChangeRequest.creationRequestForAsset(from: image).placeholderForCreatedAsset?.localIdentifier
                }
                guard let self, let assetID else { return }
                self.cache[assetID] = photo
                self.state.selectedIDs = self.state.selectedIDs.map { $0 == item.id ? assetID : $0 }
                self.captured.removeAll { $0.id == item.id }
                self.reload()
            } catch {
                // A failed save must not discard a photo that is ready to post.
            }
        }
    }

    func confirm(started: (Int, Bool) -> Void, failed: @escaping () -> Void, completion: @escaping ([CreateVotePhoto], Bool) -> Void) {
        guard !state.selectedIDs.isEmpty, !state.isLoading else { return }
        state.isLoading = true
        let token = UUID()
        confirmationID = token
        let selected = state.selectedIDs
        let useAi = state.useAi
        started(selected.count, useAi)
        confirmationTask = Task { [weak self] in
            guard let self else { return }
            do {
                var photos: [CreateVotePhoto] = []
                for id in selected {
                    try Task.checkCancellation()
                    photos.append(try await load(id))
                }
                try Task.checkCancellation()
                guard confirmationID == token else { return }
                confirmationID = nil
                state.isLoading = false
                completion(photos, useAi)
            } catch {
                guard confirmationID == token else { return }
                confirmationID = nil
                state.isLoading = false
                guard !Task.isCancelled else { return }
                failed()
                message = "사진 데이터를 불러오지 못했어요. 다시 시도해 주세요."
            }
        }
    }

    func cancelLoading() {
        confirmationTask?.cancel()
        confirmationTask = nil
        confirmationID = nil
        requestID = nil
        if let activeImageRequest { PHImageManager.default().cancelImageRequest(activeImageRequest) }
        activeImageRequest = nil
        imageContinuation?.resume(throwing: CancellationError())
        imageContinuation = nil
        state.isLoading = false
    }

    private func load(_ id: String) async throws -> CreateVotePhoto {
        if let photo = cache[id] { return photo }
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject else { throw PhotoError.unreadable }
        let photo: CreateVotePhoto = try await withCheckedThrowingContinuation { continuation in
            let options = PHImageRequestOptions()
            options.isNetworkAccessAllowed = true
            options.deliveryMode = .highQualityFormat
            let token = UUID()
            requestID = token
            imageContinuation = continuation
            activeImageRequest = PHImageManager.default().requestImageDataAndOrientation(for: asset, options: options) { [weak self] data, _, _, _ in
                let photo = data.flatMap { UIImage(data: $0) }.flatMap { Self.photo($0) }
                Task { @MainActor in
                    guard let self, self.requestID == token else { return }
                    self.requestID = nil
                    self.activeImageRequest = nil
                    let continuation = self.imageContinuation
                    self.imageContinuation = nil
                    if let photo {
                        continuation?.resume(returning: photo)
                    } else {
                        continuation?.resume(throwing: PhotoError.unreadable)
                    }
                }
            }
        }
        cache[id] = photo
        return photo
    }

    private nonisolated static func photo(_ image: UIImage) -> CreateVotePhoto? {
        // Normalize orientation before uploading, so transmitted dimensions match the actual pixels.
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let upright = UIGraphicsImageRenderer(size: image.size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: image.size)) }
        guard let data = upright.jpegData(compressionQuality: 0.9), !data.isEmpty else { return nil }
        return CreateVotePhoto(data: data, sourceData: data, transform: VoteImageTransform())
    }

    private enum PhotoError: Error { case unreadable }
}

private extension PHFetchResult where ObjectType == PHAsset {
    var objectsIDs: [String] {
        var ids: [String] = []
        enumerateObjects { asset, _, _ in ids.append(asset.localIdentifier) }
        return ids
    }
}
