//
//  VoteFeedMapper.swift
//  Vote
//
//  Created by 문종식 on 2026/10/05.
//

import Domain
import Foundation

struct VoteFeedMapper {
    let currentUserId: Int?

    func make(_ vote: Vote, isMine: Bool = false) -> VoteFeedData {
        let selectedVoteId: Int? = {
            switch vote.myVoteChoice {
            case .yes: return 0
            case .no: return 1
            case .none: return nil
            }
        }()
        let isMyFeed = isMine || vote.author.id == currentUserId

        return VoteFeedData(
            id: String(vote.feedId),
            userId: vote.author.id,
            userName: vote.author.nickname,
            userProfileImageURL: vote.author.profileImage,
            category: vote.category.displayName,
            timeAgo: timeAgoText(from: vote.createdAt),
            title: vote.title,
            content: vote.content,
            productImageURLs: vote.images.map(\.imageUrl),
            firstImageSize: vote.images.first.map { CGSize(width: $0.imageWidth, height: $0.imageHeight) },
            price: formatPrice(vote.price),
            link: vote.link,
            voteOptions: voteOptions(
                yesCount: vote.yesCount,
                noCount: vote.noCount,
                selectedOptionId: selectedVoteId,
                userProfileImageURL: vote.author.profileImage
            ),
            selectedVoteId: selectedVoteId,
            isPeriodDone: vote.voteStatus == .closed,
            isMine: isMyFeed,
            isVotingLocked: isMyFeed,
            canShowMenu: true,
            hasVoted: vote.hasVoted,
            commentCount: vote.commentCount,
            latestComment: vote.latestComment,
            voteClosedAt: vote.voteClosedAt
        )
    }

    private func voteOptions(
        yesCount: Int,
        noCount: Int,
        selectedOptionId: Int?,
        userProfileImageURL: String
    ) -> [VoteOption] {
        [
            .init(
                id: 0,
                text: "사! 가즈아!",
                voteCount: yesCount,
                imageURL: selectedOptionId == 0 ? userProfileImageURL : nil
            ),
            .init(
                id: 1,
                text: "애매하긴 해..",
                voteCount: noCount,
                imageURL: selectedOptionId == 1 ? userProfileImageURL : nil
            )
        ]
    }
    
    private func formatPrice(_ price: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        let formatted = formatter.string(from: NSNumber(value: price)) ?? "\(price)"
        return "₩ \(formatted)"
    }

    private func timeAgoText(from components: DateComponents) -> String {
        let calendar = Calendar.current
        guard let date = calendar.date(from: components) else {
            return ""
        }
        let now = Date()
        let diff = calendar.dateComponents([.minute, .hour, .day], from: date, to: now)

        if let day = diff.day, day >= 1 {
            return "\(day)일 전"
        } else if let hour = diff.hour, hour >= 1 {
            return "\(hour)시간 전"
        } else if let minute = diff.minute, minute >= 1 {
            return "\(minute)분 전"
        } else {
            return "방금 전"
        }
    }

    func applying(_ result: VoteResult, to item: VoteFeedData, selectedOptionId: Int, hadExistingVote: Bool? = nil) -> VoteFeedData {
        func update(_ item: VoteFeedData) -> VoteFeedData {
            let adjustedCounts = result.optimisticCounts(
                hadExistingVote: hadExistingVote ?? (item.hasVoted || (item.selectedVoteId != nil && !item.isSubmittingVote))
            )
            let selectedProfileImageURL = result.myProfileImage.isEmpty
                ? (item.voteOptions.first { $0.id == selectedOptionId }?.imageURL ?? item.userProfileImageURL)
                : result.myProfileImage
            let updatedOptions: [VoteOption] = [
                .init(
                    id: 0,
                    text: "사! 가즈아!",
                    voteCount: adjustedCounts.yes,
                    imageURL: selectedOptionId == 0 ? selectedProfileImageURL : nil
                ),
                .init(
                    id: 1,
                    text: "애매하긴 해..",
                    voteCount: adjustedCounts.no,
                    imageURL: selectedOptionId == 1 ? selectedProfileImageURL : nil
                )
            ]
            return VoteFeedData(
                id: item.id,
                userId: item.userId,
                userName: item.userName,
                userProfileImageURL: item.userProfileImageURL,
                category: item.category,
                timeAgo: item.timeAgo,
                title: item.title,
                content: item.content,
                productImageURLs: item.productImageURLs,
                firstImageSize: item.firstImageSize,
                price: item.price,
                link: item.link,
                voteOptions: updatedOptions,
                selectedVoteId: selectedOptionId,
                isPeriodDone: item.isPeriodDone,
                isMine: item.isMine,
                isVotingLocked: item.isVotingLocked,
                canShowMenu: item.canShowMenu,
                hasVoted: true,
                commentCount: item.commentCount,
                latestComment: item.latestComment,
                voteClosedAt: item.voteClosedAt
            )
        }

        return update(item)
    }
}
