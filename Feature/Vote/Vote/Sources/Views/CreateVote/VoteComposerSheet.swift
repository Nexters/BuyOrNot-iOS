//
//  VoteComposerSheet.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import DesignSystem
import Domain
import UIKit

enum VoteComposerSheet {
    private enum Layout {
        static let categoryHeightRatio: CGFloat = 0.5
        static let categoryHeightInset: CGFloat = 20.0
        static let categoryHandleSpacing: CGFloat = 16.0
    }

    private struct CategoryOption: OptionBottomSheetDisplayable {
        let category: FeedCategory
        var title: String { category.displayName }
    }

    static func category(
        selectedCategory: FeedCategory?, delegate: BNBottomSheetDelegate? = nil,
        onCategory: @escaping (FeedCategory) -> Void
    ) -> BNBottomSheetViewController {
        weak var sheet: BNBottomSheetViewController?
        let content = OptionBottomSheetView(
            title: "카테고리",
            selectedItem: selectedCategory.map { CategoryOption(category: $0) },
            items: FeedCategory.allCases.map { CategoryOption(category: $0) },
            didSelectItem: { option in
                sheet?.dismissSheet {
                    onCategory(option.category)
                }
            }
        )
        let controller = BNBottomSheetViewController(
            handleBottomSpacing: Layout.categoryHandleSpacing,
            heightRatio: Layout.categoryHeightRatio,
            contentView: content,
            heightInset: Layout.categoryHeightInset,
            delegate: delegate
        )
        sheet = controller
        return controller
    }

    static func photoSource(
        delegate: BNBottomSheetDelegate? = nil, onSource: @escaping (CreateVotePhotoSource) -> Void
    ) -> BNBottomSheetViewController {
        weak var sheet: BNBottomSheetViewController?
        let selection: (CreateVotePhotoSource) -> Void = { source in
            sheet?.dismissSheet {
                onSource(source)
            }
        }
        let items: [ActionBottomSheetItem<CreateVotePhotoSource>] = [
            .init(item: .camera, icon: .camera, text: "카메라로 직접 찍기", action: selection),
            .init(item: .album, icon: .photo_album, text: "앨범에서 사진 선택", action: selection)
        ]
        let content = ActionBottomSheetView(items: items)
        let controller = BNBottomSheetViewController(contentView: content, delegate: delegate)
        sheet = controller
        return controller
    }
}
