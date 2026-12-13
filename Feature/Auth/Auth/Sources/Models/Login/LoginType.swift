//
//  LoginType.swift
//  Auth
//
//  Created by 문종식 on 2/11/26.
//

public enum LoginType: CaseIterable, Hashable {
    case google
    case apple
    case kakao
}

extension LoginType {
    /// 버튼 타이틀
    var title: String {
        switch self {
        case .google:
            "구글 계정으로 시작하기"
        case .apple:
            "Apple로 시작하기"
        case .kakao:
            "카카오로 시작하기"
        }
    }
    
}
