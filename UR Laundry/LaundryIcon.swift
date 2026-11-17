//
//  LaundryIcon.swift
//  UR Laundry
//
//  Custom icon slots for artwork exported from Figma.
//  Each case is the exact name an image must have in Assets.xcassets.
//  Until an image with that name exists, the app shows the SF Symbol fallback,
//  so the app looks the same as before and nothing breaks while art is missing.
//  See docs/ICONS.md.
//

import SwiftUI
import UIKit

/// One slot per custom icon. The raw value is the asset name in Assets.xcassets.
enum LaundryIcon: String, CaseIterable {
    case washer = "icon-washer"
    case dryer = "icon-dryer"
    case logo = "logo"
    case notificationsOff = "icon-notifications-off"

    /// SF Symbol shown while no custom artwork has been added for this slot.
    var fallbackSymbol: String {
        switch self {
        case .washer: return "washer"
        case .dryer: return "dryer"
        case .logo: return "washer"
        case .notificationsOff: return "bell.slash.fill"
        }
    }

    /// True once an image with this slot's name exists in the asset catalog.
    var hasCustomArt: Bool {
        UIImage(named: rawValue) != nil
    }
}

/// Draws a `LaundryIcon` at a square size: custom art if present, else the fallback.
struct LaundryIconView: View {
    let icon: LaundryIcon
    var size: CGFloat = 24

    var body: some View {
        if icon.hasCustomArt {
            Image(icon.rawValue)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
        } else {
            Image(systemName: icon.fallbackSymbol)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
        }
    }
}
