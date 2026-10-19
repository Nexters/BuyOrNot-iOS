//
//  APIConstants.swift
//  Service
//
//  Created by 이조은 on 2/7/26.
//

import Foundation

public enum APIConstants {
    private enum BuildScheme {
        case debug
        case release
        var value: String {
            switch self {
            case .debug:
                "DEV_BASE_URL"
            case .release:
                "BASE_URL"
            }
        }
    }
    
    private static var buildScheme: BuildScheme {
        #if DEBUG
        .debug
        #else
        .release
        #endif
    }
    
    public static var baseURL: String? {
        let baseURL = Bundle.main.object(forInfoDictionaryKey: buildScheme.value)
        return baseURL as? String
    }

    public static var defaultHeaders: [String: String] {
        return [
            "Content-Type": "application/json",
            "Accept": "application/json"
        ]
    }
}
