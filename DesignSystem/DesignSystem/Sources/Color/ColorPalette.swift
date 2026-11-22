//
//  ColorPalette.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import UIKit

public enum ColorPalette {
    public static let google = color(named: "google")
    public static let apple = color(named: "apple")
    public static let kakao = color(named: "kakao")

    public static let black = color(named: "black")

    public static let gray0 = color(named: "gray0")
    public static let gray50 = color(named: "gray50")
    public static let gray100 = color(named: "gray100")
    public static let gray200 = color(named: "gray200")
    public static let gray300 = color(named: "gray300")
    public static let gray400 = color(named: "gray400")
    public static let gray500 = color(named: "gray500")
    public static let gray600 = color(named: "gray600")
    public static let gray700 = color(named: "gray700")
    public static let gray800 = color(named: "gray800")
    public static let gray900 = color(named: "gray900")
    public static let gray950 = color(named: "gray950")
    public static let gray1000 = color(named: "gray1000")

    public static let green100 = color(named: "green100")
    public static let green200 = color(named: "green200")

    public static let red100 = color(named: "red100")

    public static let blue100 = color(named: "blue100")
    
    public static let orange50 = color(named: "orange50")
    /// PC Web 댓글 공감 선택 색상.
    public static let commentLikeSelected = fromHex("#FF4B09")

    public static let orange100 = color(named: "orange100")

    public static func fromHex(_ hex: String) -> UIColor {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")
        let isValidLength = hexSanitized.count == 6 || hexSanitized.count == 8

        var rgb: UInt64 = 0
        guard isValidLength, Scanner(string: hexSanitized).scanHexInt64(&rgb) else {
            return .clear
        }

        let hasAlpha = hexSanitized.count == 8
        let red = CGFloat((rgb & (hasAlpha ? 0x00FF0000 : 0xFF0000)) >> 16) / 255.0
        let green = CGFloat((rgb & (hasAlpha ? 0x0000FF00 : 0x00FF00)) >> 8) / 255.0
        let blue = CGFloat(rgb & (hasAlpha ? 0x000000FF : 0x0000FF)) / 255.0
        let alpha = hasAlpha ? CGFloat((rgb & 0xFF000000) >> 24) / 255.0 : 1.0

        return UIColor(red: red, green: green, blue: blue, alpha: alpha)
    }

    private static func color(named name: String) -> UIColor {
        UIColor(named: name, in: .designSystem, compatibleWith: nil) ?? .clear
    }
}
