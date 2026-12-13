//
//  UserRepository.swift
//  Domain
//
//  Created by 문종식 on 2/15/26.
//

public protocol UserRepository {
    func cacheUser(_ user: User)
    func clearCachedUser()
    func getMe() async throws -> User
    /// nil인 항목은 변경하지 않습니다.
    func updateProfile(nickname: String?, profileImage: String?) async throws -> User
    func getCachedUser() -> User?
    func postAppOpen() async throws
    func updateFCMToken(_ token: String) async throws
    func deleteAccount() async throws
    func blockUser(userId: Int) async throws
    func getBlockedUsers() async throws -> [BlockedUser]
    func unblockUser(userId: Int) async throws
}
