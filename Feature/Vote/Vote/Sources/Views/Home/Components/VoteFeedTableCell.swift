//
//  VoteFeedTableCell.swift
//  Vote
//
//  Created by 문종식 on 10/12/26.
//

import SnapKit
import UIKit

final class VoteFeedTableCell: UITableViewCell {
    static let reuseIdentifier = "VoteFeedTableCell"
    let feedView = VoteFeedView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    private func setupUI() {
        backgroundColor = .clear
        selectionStyle = .none
        contentView.addSubview(feedView)
        feedView.snp.makeConstraints {
            $0.top.leading.trailing.equalToSuperview()
            // UITableView can assign a temporary height before sizing the full feed.
            $0.bottom.equalToSuperview().priority(999)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
