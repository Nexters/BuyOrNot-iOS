//
//  UserEndpoint.swift
//  Service
//
//  Created by 문종식 on 2/15/26.
//

enum UserEndpoint: Endpoint {
    case updateProfile(UserProfileUpdateRequest)
    case getMe
    case deleteMe
    case postAppOpen
    case patchFcmToken(UpdateFCMTokenRequest)
    case blockUser(Int)
    case getBlockedUsers
    case unblockUser(Int)

    var path: String {
        let prefix = "/users"
        let path = switch self {
        case .updateProfile:
            "/me/profile"
        case .getMe, .deleteMe:
            "/me"
        case .postAppOpen:
            "/app-open"
        case .patchFcmToken:
            "/fcm"
        case .blockUser(let userId), .unblockUser(let userId):
            "/blocks/\(userId)"
        case .getBlockedUsers:
            "/blocks"
        }
        return version.path + prefix + path
    }

    var method: HTTPMethod {
        switch self {
        case .getMe, .getBlockedUsers:
                .get
        case .deleteMe, .unblockUser:
                .delete
        case .postAppOpen, .blockUser:
                .post
        case .patchFcmToken, .updateProfile:
                .patch
        }
    }
    
    var body: Encodable? {
        switch self {
        case .updateProfile(let body):
            return body
        case .patchFcmToken(let body):
            return body
        default:
            return nil
        }
    }
}

struct UpdateFCMTokenRequest: Encodable {
    let fcmToken: String
}
