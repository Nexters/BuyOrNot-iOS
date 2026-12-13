// swiftlint:disable:this file_name
// swiftlint:disable all
// swift-format-ignore-file
// swiftformat:disable all
// Generated using tuist — https://github.com/tuist/tuist

#if os(macOS)
  import AppKit
#elseif os(iOS)
  import UIKit
#elseif os(tvOS) || os(watchOS)
  import UIKit
#endif
#if canImport(SwiftUI)
  import SwiftUI
#endif

// swiftlint:disable superfluous_disable_command file_length implicit_return

// MARK: - Asset Catalogs

// swiftlint:disable identifier_name line_length nesting type_body_length type_name
public enum DesignSystemAsset: Sendable {
  public enum Chromatic {
  public static let black = DesignSystemColors(name: "black")
    public static let blue100 = DesignSystemColors(name: "blue100")
    public static let green100 = DesignSystemColors(name: "green100")
    public static let green200 = DesignSystemColors(name: "green200")
    public static let orange100 = DesignSystemColors(name: "orange100")
    public static let red100 = DesignSystemColors(name: "red100")
  }
  public enum Color {
  public static let apple = DesignSystemColors(name: "apple")
    public static let google = DesignSystemColors(name: "google")
    public static let kakao = DesignSystemColors(name: "kakao")
    public static let orange50 = DesignSystemColors(name: "orange50")
  }
  public enum Gray {
  public static let gray0 = DesignSystemColors(name: "gray0")
    public static let gray100 = DesignSystemColors(name: "gray100")
    public static let gray1000 = DesignSystemColors(name: "gray1000")
    public static let gray200 = DesignSystemColors(name: "gray200")
    public static let gray300 = DesignSystemColors(name: "gray300")
    public static let gray400 = DesignSystemColors(name: "gray400")
    public static let gray50 = DesignSystemColors(name: "gray50")
    public static let gray500 = DesignSystemColors(name: "gray500")
    public static let gray600 = DesignSystemColors(name: "gray600")
    public static let gray700 = DesignSystemColors(name: "gray700")
    public static let gray800 = DesignSystemColors(name: "gray800")
    public static let gray900 = DesignSystemColors(name: "gray900")
    public static let gray950 = DesignSystemColors(name: "gray950")
  }
  public enum Icon {
  public static let aiEdit = DesignSystemImages(name: "ai_edit")
    public static let arrowDown = DesignSystemImages(name: "arrow_down")
    public static let arrowRightArrowLeft = DesignSystemImages(name: "arrow_right_arrow_left")
    public static let arrowUp = DesignSystemImages(name: "arrow_up")
    public static let camera = DesignSystemImages(name: "camera")
    public static let chat = DesignSystemImages(name: "chat")
    public static let check = DesignSystemImages(name: "check")
    public static let clock = DesignSystemImages(name: "clock")
    public static let close = DesignSystemImages(name: "close")
    public static let closeCircleFilled = DesignSystemImages(name: "close_circle_filled")
    public static let combinedShape = DesignSystemImages(name: "combined_shape")
    public static let comment = DesignSystemImages(name: "comment")
    public static let commentEmpty = DesignSystemImages(name: "comment_empty")
    public static let completed = DesignSystemImages(name: "completed")
    public static let crop = DesignSystemImages(name: "crop")
    public static let crop34 = DesignSystemImages(name: "crop_3_4")
    public static let crop43 = DesignSystemImages(name: "crop_4_3")
    public static let cropFree = DesignSystemImages(name: "crop_free")
    public static let cropSquare = DesignSystemImages(name: "crop_square")
    public static let down = DesignSystemImages(name: "down")
    public static let extend = DesignSystemImages(name: "extend")
    public static let eyeFill = DesignSystemImages(name: "eye_fill")
    public static let eyeOffFill = DesignSystemImages(name: "eye_off_fill")
    public static let heartFill = DesignSystemImages(name: "heart_fill")
    public static let iconArrowUpFill = DesignSystemImages(name: "icon_arrow_up_fill")
    public static let `left` = DesignSystemImages(name: "left")
    public static let link = DesignSystemImages(name: "link")
    public static let list = DesignSystemImages(name: "list")
    public static let my = DesignSystemImages(name: "my")
    public static let notification = DesignSystemImages(name: "notification")
    public static let notificationFill = DesignSystemImages(name: "notification_fill")
    public static let pencilFill = DesignSystemImages(name: "pencil_fill")
    public static let photoAlbum = DesignSystemImages(name: "photo_album")
    public static let plus = DesignSystemImages(name: "plus")
    public static let product = DesignSystemImages(name: "product")
    public static let `right` = DesignSystemImages(name: "right")
    public static let rotateLeft = DesignSystemImages(name: "rotate_left")
    public static let share = DesignSystemImages(name: "share")
    public static let thinkingFace = DesignSystemImages(name: "thinking_face")
    public static let thumbs = DesignSystemImages(name: "thumbs")
    public static let vote = DesignSystemImages(name: "vote")
    public static let voteCheck = DesignSystemImages(name: "vote_check")
    public static let won = DesignSystemImages(name: "won")
  }
  public enum Image {
  public static let aiWriting = DesignSystemImages(name: "ai_writing")
    public static let appleLogo = DesignSystemImages(name: "apple_logo")
    public static let blockedEmptyImage = DesignSystemImages(name: "blocked_empty_image")
    public static let categoryEmptyImage = DesignSystemImages(name: "category_empty_image")
    public static let deleteAccount = DesignSystemImages(name: "delete_account")
    public static let emptyImage = DesignSystemImages(name: "empty_image")
    public static let errorImage = DesignSystemImages(name: "error_image")
    public static let feedBanner = DesignSystemImages(name: "feed_banner")
    public static let feedCreateNudge = DesignSystemImages(name: "feed_create_nudge")
    public static let googleLogo = DesignSystemImages(name: "google_logo")
    public static let kakaoLogo = DesignSystemImages(name: "kakao_logo")
    public static let loginBackground = DesignSystemImages(name: "login_background")
    public static let logo = DesignSystemImages(name: "logo")
    public static let notificationEmptyImage = DesignSystemImages(name: "notification_empty_image")
    public static let profilePlaceholder = DesignSystemImages(name: "profile_placeholder")
    public static let tobongLoading = DesignSystemImages(name: "tobong_loading")
  }
}
// swiftlint:enable identifier_name line_length nesting type_body_length type_name

// MARK: - Implementation Details

public final class DesignSystemColors: Sendable {
  public let name: String

  #if os(macOS)
  public typealias Color = NSColor
  #elseif os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
  public typealias Color = UIColor
  #endif

  @available(iOS 11.0, tvOS 11.0, watchOS 4.0, macOS 10.13, visionOS 1.0, *)
  public var color: Color {
    guard let color = Color(asset: self) else {
      fatalError("Unable to load color asset named \(name).")
    }
    return color
  }

  #if canImport(SwiftUI)
  @available(iOS 13.0, tvOS 13.0, watchOS 6.0, macOS 10.15, visionOS 1.0, *)
  public var swiftUIColor: SwiftUI.Color {
      return SwiftUI.Color(asset: self)
  }
  #endif

  fileprivate init(name: String) {
    self.name = name
  }
}

public extension DesignSystemColors.Color {
  @available(iOS 11.0, tvOS 11.0, watchOS 4.0, macOS 10.13, visionOS 1.0, *)
  convenience init?(asset: DesignSystemColors) {
    let bundle = Bundle.module
    #if os(iOS) || os(tvOS) || os(visionOS)
    self.init(named: asset.name, in: bundle, compatibleWith: nil)
    #elseif os(macOS)
    self.init(named: NSColor.Name(asset.name), bundle: bundle)
    #elseif os(watchOS)
    self.init(named: asset.name)
    #endif
  }
}

#if canImport(SwiftUI)
@available(iOS 13.0, tvOS 13.0, watchOS 6.0, macOS 10.15, visionOS 1.0, *)
public extension SwiftUI.Color {
  init(asset: DesignSystemColors) {
    let bundle = Bundle.module
    self.init(asset.name, bundle: bundle)
  }
}
#endif

public struct DesignSystemImages: Sendable {
  public let name: String

  #if os(macOS)
  public typealias Image = NSImage
  #elseif os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
  public typealias Image = UIImage
  #endif

  public var image: Image {
    let bundle = Bundle.module
    #if os(iOS) || os(tvOS) || os(visionOS)
    let image = Image(named: name, in: bundle, compatibleWith: nil)
    #elseif os(macOS)
    let image = bundle.image(forResource: NSImage.Name(name))
    #elseif os(watchOS)
    let image = Image(named: name)
    #endif
    guard let result = image else {
      fatalError("Unable to load image asset named \(name).")
    }
    return result
  }

  #if canImport(SwiftUI)
  @available(iOS 13.0, tvOS 13.0, watchOS 6.0, macOS 10.15, visionOS 1.0, *)
  public var swiftUIImage: SwiftUI.Image {
    SwiftUI.Image(asset: self)
  }
  #endif
}

#if canImport(SwiftUI)
@available(iOS 13.0, tvOS 13.0, watchOS 6.0, macOS 10.15, visionOS 1.0, *)
public extension SwiftUI.Image {
  init(asset: DesignSystemImages) {
    let bundle = Bundle.module
    self.init(asset.name, bundle: bundle)
  }

  init(asset: DesignSystemImages, label: Text) {
    let bundle = Bundle.module
    self.init(asset.name, bundle: bundle, label: label)
  }

  init(decorative asset: DesignSystemImages) {
    let bundle = Bundle.module
    self.init(decorative: asset.name, bundle: bundle)
  }
}
#endif

// swiftlint:enable all
// swiftformat:enable all
