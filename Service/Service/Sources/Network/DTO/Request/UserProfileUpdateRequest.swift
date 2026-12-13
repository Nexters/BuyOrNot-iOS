//
//  UserProfileUpdateRequest.swift
//  Service
//
//  Created by 문종식 on 2026/11/22.
//

struct UserProfileUpdateRequest: Encodable {
    let nickname: String?
    let profileImage: String?
}
