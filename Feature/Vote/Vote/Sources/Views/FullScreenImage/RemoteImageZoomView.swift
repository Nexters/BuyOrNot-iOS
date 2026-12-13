//
//  RemoteImageZoomView.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import Kingfisher
import UIKit

final class RemoteImageZoomView: UIView {
    private let coordinator: RemoteImageZoomCoordinator
    private let zoomScrollView: UIScrollView
    private let dismissContainer = UIView()

    init(url: String, onSingleTap: @escaping () -> Void, onDismiss: @escaping () -> Void) {
        coordinator = RemoteImageZoomCoordinator(onSingleTap: onSingleTap, onDismiss: onDismiss)
        zoomScrollView = UIScrollView()
        super.init(frame: .zero)
        let scrollView = zoomScrollView
        scrollView.backgroundColor = .black
        scrollView.delegate = coordinator
        scrollView.minimumZoomScale = 1.0
        scrollView.maximumZoomScale = 4.0
        scrollView.zoomScale = 1.0
        scrollView.bouncesZoom = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.decelerationRate = .fast
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.isScrollEnabled = false

        let imageView = coordinator.imageView
        imageView.contentMode = .scaleAspectFit
        imageView.backgroundColor = .black
        imageView.isUserInteractionEnabled = true
        imageView.frame = scrollView.bounds

        scrollView.addSubview(imageView)
        coordinator.scrollView = scrollView

        let singleTap = UITapGestureRecognizer(target: coordinator, action: #selector(RemoteImageZoomCoordinator.handleSingleTap))
        singleTap.numberOfTapsRequired = 1

        let doubleTap = UITapGestureRecognizer(target: coordinator, action: #selector(RemoteImageZoomCoordinator.handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2

        singleTap.require(toFail: doubleTap)
        imageView.addGestureRecognizer(singleTap)
        imageView.addGestureRecognizer(doubleTap)

        let dismissPan = UIPanGestureRecognizer(target: coordinator, action: #selector(RemoteImageZoomCoordinator.handleDismissPan(_:)))
        dismissPan.maximumNumberOfTouches = 1
        dismissPan.delegate = coordinator
        dismissPan.cancelsTouchesInView = false
        scrollView.addGestureRecognizer(dismissPan)
        coordinator.dismissPanGesture = dismissPan

        coordinator.loadImage(from: url)

        dismissContainer.addSubview(scrollView)
        addSubview(dismissContainer)
        coordinator.dismissalView = dismissContainer
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        dismissContainer.bounds = CGRect(origin: .zero, size: bounds.size)
        dismissContainer.center = CGPoint(x: bounds.midX, y: bounds.midY)
        zoomScrollView.frame = dismissContainer.bounds
        coordinator.updateLayoutIfNeeded()
    }
}

private final class RemoteImageZoomCoordinator: NSObject, UIScrollViewDelegate {
        let imageView = UIImageView()
        var scrollView: UIScrollView?
        weak var dismissPanGesture: UIPanGestureRecognizer?
        weak var dismissalView: UIView?
        var currentURL: String?
        private var lastBoundsSize: CGSize = .zero
        private let onSingleTap: () -> Void
        private let onDismiss: () -> Void
        private var isDismissingByPan = false

        init(onSingleTap: @escaping () -> Void, onDismiss: @escaping () -> Void) {
            self.onSingleTap = onSingleTap
            self.onDismiss = onDismiss
        }

        func loadImage(from urlString: String) {
            currentURL = urlString
            imageView.image = nil

            guard let url = URL(string: urlString) else { return }
            KingfisherManager.shared.retrieveImage(
                with: url,
                options: [.callbackQueue(.mainAsync)]
            ) { [weak self] result in
                guard let self else { return }
                Task { @MainActor in
                    switch result {
                    case .success(let value):
                        self.imageView.image = value.image
                        self.resetZoomState()
                        self.updateImageFrame()
                        self.updateContentInsetForCentering()
                    case .failure:
                        self.imageView.image = UIImage(systemName: "photo")
                        self.imageView.tintColor = .gray
                        self.resetZoomState()
                        self.updateImageFrame()
                        self.updateContentInsetForCentering()
                    }
                }
            }
        }

        func resetZoomState() {
            guard let scrollView else { return }
            scrollView.setZoomScale(scrollView.minimumZoomScale, animated: false)
            scrollView.contentOffset = .zero
            scrollView.isScrollEnabled = false
            scrollView.contentInset = .zero
            dismissalView?.transform = .identity
        }

        func updateImageFrame() {
            guard let scrollView else { return }
            let bounds = scrollView.bounds.size
            guard bounds.width > 0, bounds.height > 0 else { return }

            guard let image = imageView.image else {
                imageView.frame = CGRect(origin: .zero, size: bounds)
                scrollView.contentSize = bounds
                return
            }

            let imageSize = image.size
            guard imageSize.width > 0, imageSize.height > 0 else { return }

            let widthRatio = bounds.width / imageSize.width
            let heightRatio = bounds.height / imageSize.height
            let fitScale = min(widthRatio, heightRatio)

            let fittedSize = CGSize(
                width: imageSize.width * fitScale,
                height: imageSize.height * fitScale
            )

            imageView.frame = CGRect(origin: .zero, size: fittedSize)
            scrollView.contentSize = fittedSize
        }

        func updateLayoutIfNeeded() {
            guard let scrollView else { return }
            let bounds = scrollView.bounds.size
            guard bounds.width > 0, bounds.height > 0 else { return }
            guard bounds != lastBoundsSize else { return }
            lastBoundsSize = bounds

            let previousZoom = scrollView.zoomScale
            scrollView.setZoomScale(scrollView.minimumZoomScale, animated: false)
            updateImageFrame()
            scrollView.setZoomScale(max(scrollView.minimumZoomScale, previousZoom), animated: false)
            updateContentInsetForCentering()
        }

        func updateContentInsetForCentering() {
            guard let scrollView else { return }
            let bounds = scrollView.bounds.size
            let contentSize = scrollView.contentSize

            let horizontalInset = max((bounds.width - contentSize.width) / 2, 0)
            let verticalInset = max((bounds.height - contentSize.height) / 2, 0)
            scrollView.contentInset = UIEdgeInsets(
                top: verticalInset,
                left: horizontalInset,
                bottom: verticalInset,
                right: horizontalInset
            )
        }

        @objc func handleSingleTap() {
            onSingleTap()
        }

        @objc func handleDoubleTap(_ recognizer: UITapGestureRecognizer) {
            guard let scrollView else { return }

            if scrollView.zoomScale > scrollView.minimumZoomScale {
                scrollView.setZoomScale(scrollView.minimumZoomScale, animated: true)
                return
            }

            let point = recognizer.location(in: imageView)
            let targetScale = min(scrollView.maximumZoomScale, 2.5)
            let zoomRect = zoomRect(for: targetScale, center: point, in: scrollView)
            scrollView.zoom(to: zoomRect, animated: true)
        }

        @objc func handleDismissPan(_ recognizer: UIPanGestureRecognizer) {
            guard let scrollView else { return }
            let referenceView = dismissalView?.superview ?? scrollView
            let translation = recognizer.translation(in: referenceView)
            let velocity = recognizer.velocity(in: referenceView)

            switch recognizer.state {
            case .began:
                isDismissingByPan = false
            case .changed:
                guard abs(translation.y) > abs(translation.x) else { return }
                isDismissingByPan = true
                let progress = min(abs(translation.y) / 420.0, 1.0)
                let scale = 1.0 - (progress * 0.08)
                dismissalView?.transform = CGAffineTransform(translationX: 0, y: translation.y)
                    .scaledBy(x: scale, y: scale)
            case .ended, .cancelled, .failed:
                guard isDismissingByPan else { return }
                let shouldDismiss = recognizer.state == .ended &&
                    (abs(translation.y) > 140 || abs(velocity.y) > 1200)
                if shouldDismiss {
                    onDismiss()
                } else {
                    UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseOut]) {
                        self.dismissalView?.transform = .identity
                    }
                }
                isDismissingByPan = false
            default:
                break
            }
        }

        func viewForZooming(in scrollView: UIScrollView) -> UIView? {
            imageView
        }

        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            updateContentInsetForCentering()
            scrollView.isScrollEnabled = scrollView.zoomScale > scrollView.minimumZoomScale + 0.01
        }

        func scrollViewDidEndZooming(_ scrollView: UIScrollView, with view: UIView?, atScale scale: CGFloat) {
            if scale <= scrollView.minimumZoomScale + 0.01 {
                scrollView.setZoomScale(scrollView.minimumZoomScale, animated: false)
                updateContentInsetForCentering()
                scrollView.setContentOffset(
                    CGPoint(x: -scrollView.contentInset.left, y: -scrollView.contentInset.top),
                    animated: false
                )
                scrollView.isScrollEnabled = false
            }
        }

        private func zoomRect(for scale: CGFloat, center: CGPoint, in scrollView: UIScrollView) -> CGRect {
            let size = CGSize(
                width: scrollView.bounds.size.width / scale,
                height: scrollView.bounds.size.height / scale
            )
            return CGRect(
                x: center.x - (size.width / 2),
                y: center.y - (size.height / 2),
                width: size.width,
                height: size.height
            )
        }
    }

extension RemoteImageZoomCoordinator: UIGestureRecognizerDelegate {
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === dismissPanGesture else { return true }
        guard let scrollView, let pan = gestureRecognizer as? UIPanGestureRecognizer,
              !scrollView.isZooming, !scrollView.isZoomBouncing,
              scrollView.zoomScale <= scrollView.minimumZoomScale + 0.01,
              pan.numberOfTouches == 1 else { return false }
        if let pinch = scrollView.pinchGestureRecognizer,
           pinch.state == .began || pinch.state == .changed {
            return false
        }
        let velocity = pan.velocity(in: scrollView)
        return abs(velocity.y) > abs(velocity.x)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        gestureRecognizer !== dismissPanGesture && otherGestureRecognizer !== dismissPanGesture
    }
}
