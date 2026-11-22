//
//  NicknamePolicy.swift
//  Domain
//
//  Created by 문종식 on 2026/11/22.
//

public enum NicknamePolicy {
    public static let maximumLength = 10

    public static func limited(_ input: String) -> String {
        String(input.prefix(maximumLength))
    }
}

/// 형식·중복·금칙어·변경 주기는 서버에서 저장 시 검증합니다.
public enum NicknameErrorCode: String {
    case specialCharacter = "USER_007"
    case whitespace = "USER_008"
    case tooShort = "USER_009"
    case invalidComposition = "USER_010"
    case duplicate = "USER_011"
    case forbiddenWord = "USER_012"
    case cooldown = "USER_013"
    case tooLong = "USER_014"

    public var message: String {
        switch self {
        case .specialCharacter: "특수문자는 사용할 수 없어요."
        case .whitespace: "띄어쓰기는 사용할 수 없어요."
        case .tooShort: "최소 3자 이상 입력해주세요."
        case .invalidComposition: "한글, 영문, 숫자를 조합해 입력해주세요."
        case .duplicate: "이미 사용 중인 닉네임이에요."
        case .forbiddenWord: "사용할 수 없는 닉네임이에요."
        case .cooldown: "닉네임은 20일마다 1번 수정할 수 있어요."
        case .tooLong: "최대 10자까지 입력할 수 있어요."
        }
    }
}

public struct ProfileUpdateFailure: Error {
    public let code: NicknameErrorCode
    public init(code: NicknameErrorCode) { self.code = code }
}
