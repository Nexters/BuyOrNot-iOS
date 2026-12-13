//
//  PolicyMenu.swift
//  MyPage
//
//  Created by 문종식 on 2/7/26.
//

import Core
import Foundation

public enum PolicyMenu: Hashable, CaseIterable {
    case privacy
    case service
    
    var title: String {
        switch self {
        case .privacy:
            "개인정보처리방침"
        case .service:
            "서비스 약관"
        }
    }

    var url: URL? {
        let key: Constants.ConstantsKey = switch self {
        case .privacy: .privacyPolicyURL
        case .service: .serviceTermsURL
        }
        return URL(string: Constants.getValue(with: key))
    }
}
