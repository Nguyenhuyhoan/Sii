
//
//  MyAppsViewController.swift
//  AltStore
//

@preconcurrency import UIKit
@preconcurrency import Intents
import SideSign
import SwiftUI
import MobileCoreServices
import Combine
import CoreData
import UniformTypeIdentifiers
import SemanticVersion
import ObjectiveC

import Nuke

private let maximumCollapsedUpdatesCount = 2
private var hasAppliedStaticWhiteCardThemeKey: UInt8 = 0

private struct CSSTheme {
    static func dynamic(light: UIColor, dark: UIColor) -> UIColor {
        return UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        }
    }
    
    static func cg(_ color: UIColor, for traitCollection: UITraitCollection) -> CGColor {
        return color.resolvedColor(with: traitCollection).cgColor
    }
    
    static let pureWhite = UIColor.white
    
    static let white = dynamic(
        light: UIColor(white: 1.0, alpha: 0.78),
        dark: UIColor(red: 28/255, green: 34/255, blue: 56/255, alpha: 0.68)
    )
    static let light = dynamic(
        light: UIColor(red: 244/255, green: 248/255, blue: 255/255, alpha: 0.85),
        dark: UIColor(red: 40/255, green: 48/255, blue: 74/255, alpha: 0.80)
    )
    static let border = dynamic(
        light: UIColor(white: 1.0, alpha: 0.72),
        dark: UIColor(white: 1.0, alpha: 0.16)
    )
    static let iconGlassBorder = dynamic(
        light: UIColor(white: 1.0, alpha: 0.85),
        dark: UIColor(white: 1.0, alpha: 0.22)
    )
    static let blue = dynamic(
        light: UIColor(red: 0/255, green: 118/255, blue: 255/255, alpha: 1.0),
        dark: UIColor(red: 82/255, green: 170/255, blue: 255/255, alpha: 1.0)
    )
    static let sectionTitle = dynamic(
        light: UIColor(red: 18/255, green: 68/255, blue: 168/255, alpha: 1.0),
        dark: UIColor(red: 214/255, green: 232/255, blue: 255/255, alpha: 1.0)
    )
    static let pillSolidBlue = dynamic(
        light: UIColor(red: 10/255, green: 122/255, blue: 255/255, alpha: 0.94),
        dark: UIColor(red: 36/255, green: 132/255, blue: 255/255, alpha: 0.92)
    )
    static let pillBg = dynamic(
        light: UIColor(red: 236/255, green: 245/255, blue: 255/255, alpha: 0.65),
        dark: UIColor(red: 64/255, green: 156/255, blue: 255/255, alpha: 0.18)
    )
    static let pillBorder = dynamic(
        light: UIColor(red: 0/255, green: 122/255, blue: 255/255, alpha: 0.24),
        dark: UIColor(red: 82/255, green: 170/255, blue: 255/255, alpha: 0.34)
    )
    static let purple = dynamic(
        light: UIColor(red: 108/255, green: 64/255, blue: 204/255, alpha: 1.0),
        dark: UIColor(red: 180/255, green: 142/255, blue: 255/255, alpha: 1.0)
    )
    static let purplePillBg = dynamic(
        light: UIColor(red: 244/255, green: 238/255, blue: 255/255, alpha: 0.68),
        dark: UIColor(red: 168/255, green: 128/255, blue: 252/255, alpha: 0.18)
    )
    static let purplePillBorder = dynamic(
        light: UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 0.28),
        dark: UIColor(red: 180/255, green: 142/255, blue: 255/255, alpha: 0.36)
    )
    static let green = dynamic(
        light: UIColor(red: 36/255, green: 188/255, blue: 88/255, alpha: 1.0),
        dark: UIColor(red: 64/255, green: 224/255, blue: 114/255, alpha: 1.0)
    )
    static let red = dynamic(
        light: UIColor(red: 232/255, green: 56/255, blue: 76/255, alpha: 0.94),
        dark: UIColor(red: 255/255, green: 84/255, blue: 104/255, alpha: 0.92)
    )
    static let redBg = dynamic(
        light: UIColor(red: 255/255, green: 240/255, blue: 242/255, alpha: 0.85),
        dark: UIColor(red: 255/255, green: 88/255, blue: 104/255, alpha: 0.18)
    )
    static let magenta = dynamic(
        light: UIColor(red: 234/255, green: 42/255, blue: 110/255, alpha: 1.0),
        dark: UIColor(red: 255/255, green: 92/255, blue: 152/255, alpha: 1.0)
    )
    static let textPrimary = dynamic(
        light: UIColor(red: 14/255, green: 20/255, blue: 36/255, alpha: 1.0),
        dark: UIColor(red: 245/255, green: 248/255, blue: 255/255, alpha: 1.0)
    )
    static let textSecondary = dynamic(
        light: UIColor(red: 76/255, green: 88/255, blue: 112/255, alpha: 1.0),
        dark: UIColor(red: 176/255, green: 190/255, blue: 218/255, alpha: 1.0)
    )
    
    static let bgGradientStartColor = dynamic(
        light: UIColor(red: 240/255, green: 234/255, blue: 255/255, alpha: 1.0),
        dark: UIColor(red: 10/255, green: 13/255, blue: 24/255, alpha: 1.0)
    )
    static let bgGradientMidColor = dynamic(
        light: UIColor(red: 232/255, green: 244/255, blue: 255/255, alpha: 1.0),
        dark: UIColor(red: 13/255, green: 19/255, blue: 36/255, alpha: 1.0)
    )
    static let bgGradientEndColor = dynamic(
        light: UIColor(red: 242/255, green: 248/255, blue: 255/255, alpha: 1.0),
        dark: UIColor(red: 9/255, green: 15/255, blue: 29/255, alpha: 1.0)
    )
    
    static let heroStartColor = dynamic(
        light: UIColor(red: 10/255, green: 126/255, blue: 255/255, alpha: 0.84),
        dark: UIColor(red: 24/255, green: 108/255, blue: 236/255, alpha: 0.78)
    )
    static let heroMidColor = dynamic(
        light: UIColor(red: 66/255, green: 102/255, blue: 242/255, alpha: 0.82),
        dark: UIColor(red: 62/255, green: 76/255, blue: 214/255, alpha: 0.76)
    )
    static let heroEndColor = dynamic(
        light: UIColor(red: 124/255, green: 74/255, blue: 220/255, alpha: 0.84),
        dark: UIColor(red: 104/255, green: 56/255, blue: 198/255, alpha: 0.78)
    )
    static let heroActionBg = dynamic(
        light: UIColor(white: 1.0, alpha: 0.90),
        dark: UIColor(red: 22/255, green: 28/255, blue: 50/255, alpha: 0.80)
    )
    static let cardShadow = dynamic(
        light: UIColor(red: 30/255, green: 84/255, blue: 186/255, alpha: 1.0),
        dark: UIColor(red: 0/255, green: 0/255, blue: 8/255, alpha: 1.0)
    )
    static let tabBarGlassTint = dynamic(
        light: UIColor(white: 1.0, alpha: 0.42),
        dark: UIColor(red: 16/255, green: 20/255, blue: 36/255, alpha: 0.48)
    )
    static let tabBarGlassSeparator = dynamic(
        light: UIColor(white: 1.0, alpha: 0.65),
        dark: UIColor(white: 1.0, alpha: 0.14)
    )
    
    static let cornerRadius: CGFloat = 22.0
    static let heroCornerRadius: CGFloat = 24.0
}

private final class MyAppsGradientBackgroundView: UIView {
    private let baseGradientLayer = CAGradientLayer()
    private let topLeftOrbLayer = CAGradientLayer()
    private let midRightOrbLayer = CAGradientLayer()
    private let bottomLeftOrbLayer = CAGradientLayer()
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupGradient()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupGradient()
    }
    
    private func setupGradient() {
        baseGradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        baseGradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        baseGradientLayer.locations = [0.0, 0.52, 1.0]
        layer.addSublayer(baseGradientLayer)
        
        for orb in [topLeftOrbLayer, midRightOrbLayer, bottomLeftOrbLayer] {
            orb.type = .radial
            orb.startPoint = CGPoint(x: 0.5, y: 0.5)
            orb.endPoint = CGPoint(x: 1.0, y: 1.0)
            orb.locations = [0.0, 0.48, 1.0]
            layer.addSublayer(orb)
        }
        
        refreshGradient(for: self.traitCollection)
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        baseGradientLayer.frame = bounds
        
        let w = bounds.width
        let h = bounds.height
        let orb1Size = max(w * 0.95, 340)
        topLeftOrbLayer.frame = CGRect(x: -orb1Size * 0.28, y: -orb1Size * 0.16, width: orb1Size, height: orb1Size)
        
        let orb2Size = max(w * 0.92, 320)
        midRightOrbLayer.frame = CGRect(x: w - orb2Size * 0.62, y: h * 0.24, width: orb2Size, height: orb2Size)
        
        let orb3Size = max(w * 0.88, 300)
        bottomLeftOrbLayer.frame = CGRect(x: -orb3Size * 0.22, y: h * 0.62, width: orb3Size, height: orb3Size)
        CATransaction.commit()
    }
    
    func refreshGradient(for traits: UITraitCollection) {
        let isDark = traits.userInterfaceStyle == .dark
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        
        baseGradientLayer.colors = [
            CSSTheme.cg(CSSTheme.bgGradientStartColor, for: traits),
            CSSTheme.cg(CSSTheme.bgGradientMidColor, for: traits),
            CSSTheme.cg(CSSTheme.bgGradientEndColor, for: traits)
        ]
        
        if isDark {
            topLeftOrbLayer.colors = [
                UIColor(red: 112/255, green: 72/255, blue: 255/255, alpha: 0.34).cgColor,
                UIColor(red: 78/255, green: 52/255, blue: 210/255, alpha: 0.13).cgColor,
                UIColor.clear.cgColor
            ]
            midRightOrbLayer.colors = [
                UIColor(red: 20/255, green: 138/255, blue: 255/255, alpha: 0.30).cgColor,
                UIColor(red: 16/255, green: 102/255, blue: 216/255, alpha: 0.11).cgColor,
                UIColor.clear.cgColor
            ]
            bottomLeftOrbLayer.colors = [
                UIColor(red: 42/255, green: 196/255, blue: 222/255, alpha: 0.22).cgColor,
                UIColor(red: 28/255, green: 136/255, blue: 178/255, alpha: 0.08).cgColor,
                UIColor.clear.cgColor
            ]
        } else {
            topLeftOrbLayer.colors = [
                UIColor(red: 152/255, green: 126/255, blue: 255/255, alpha: 0.32).cgColor,
                UIColor(red: 184/255, green: 164/255, blue: 255/255, alpha: 0.13).cgColor,
                UIColor.clear.cgColor
            ]
            midRightOrbLayer.colors = [
                UIColor(red: 64/255, green: 186/255, blue: 255/255, alpha: 0.30).cgColor,
                UIColor(red: 122/255, green: 214/255, blue: 255/255, alpha: 0.12).cgColor,
                UIColor.clear.cgColor
            ]
            bottomLeftOrbLayer.colors = [
                UIColor(red: 236/255, green: 156/255, blue: 228/255, alpha: 0.24).cgColor,
                UIColor(red: 246/255, green: 194/255, blue: 240/255, alpha: 0.09).cgColor,
                UIColor.clear.cgColor
            ]
        }
        CATransaction.commit()
    }
    
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if self.traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            refreshGradient(for: self.traitCollection)
        }
    }
}

private final class LiquidGlassBackdropView: UIView {
    enum Style {
        case hero
        case card
        case pill
        case purplePill
        case floatingButton
        case footerPill
    }
    
    let style: Style
    var glassCornerRadius: CGFloat {
        didSet {
            if oldValue != glassCornerRadius {
                setNeedsLayout()
            }
        }
    }
    var usesCapsuleCorners: Bool {
        didSet {
            if oldValue != usesCapsuleCorners {
                setNeedsLayout()
            }
        }
    }
    
    private let blurView: UIVisualEffectView
    private let tintLayer = CAGradientLayer()
    private let causticLayer = CAGradientLayer()
    private let sheenLayer = CAGradientLayer()
    private let bottomBounceLayer = CAGradientLayer()
    private let rimGradientLayer = CAGradientLayer()
    private let rimMaskLayer = CAShapeLayer()
    
    private static func preferredBlurStyle(for style: Style) -> UIBlurEffect.Style {
        #if !os(tvOS)
        switch style {
        case .hero:
            return .systemThinMaterial
        case .card, .pill, .purplePill, .floatingButton, .footerPill:
            return .systemUltraThinMaterial
        }
        #else
        return .regular
        #endif
    }
    
    init(style: Style, cornerRadius: CGFloat, capsule: Bool = false) {
        self.style = style
        self.glassCornerRadius = cornerRadius
        self.usesCapsuleCorners = capsule
        self.blurView = UIVisualEffectView(effect: UIBlurEffect(style: Self.preferredBlurStyle(for: style)))
        super.init(frame: .zero)
        setupLayers()
    }
    
    required init?(coder: NSCoder) {
        self.style = .card
        self.glassCornerRadius = CSSTheme.cornerRadius
        self.usesCapsuleCorners = false
        self.blurView = UIVisualEffectView(effect: UIBlurEffect(style: Self.preferredBlurStyle(for: .card)))
        super.init(coder: coder)
        setupLayers()
    }
    
    private func setupLayers() {
        isUserInteractionEnabled = false
        backgroundColor = .clear
        clipsToBounds = true
        layer.cornerCurve = .continuous
        
        blurView.frame = bounds
        blurView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        blurView.isUserInteractionEnabled = false
        addSubview(blurView)
        
        tintLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        tintLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        layer.addSublayer(tintLayer)
        
        causticLayer.type = .radial
        causticLayer.startPoint = CGPoint(x: 0.5, y: 0.5)
        causticLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        causticLayer.locations = [0.0, 0.55, 1.0]
        layer.addSublayer(causticLayer)
        
        sheenLayer.startPoint = CGPoint(x: 0.25, y: 0.0)
        sheenLayer.endPoint = CGPoint(x: 0.5, y: 1.0)
        sheenLayer.locations = [0.0, 0.36, 0.72, 1.0]
        layer.addSublayer(sheenLayer)
        
        bottomBounceLayer.startPoint = CGPoint(x: 0.5, y: 1.0)
        bottomBounceLayer.endPoint = CGPoint(x: 0.5, y: 0.0)
        bottomBounceLayer.locations = [0.0, 0.42, 1.0]
        layer.addSublayer(bottomBounceLayer)
        
        rimGradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        rimGradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        rimGradientLayer.locations = [0.0, 0.24, 0.50, 0.76, 1.0]
        rimMaskLayer.fillColor = UIColor.clear.cgColor
        rimMaskLayer.strokeColor = UIColor.white.cgColor
        rimMaskLayer.lineWidth = (style == .card || style == .hero) ? 1.35 : 1.15
        rimGradientLayer.mask = rimMaskLayer
        layer.addSublayer(rimGradientLayer)
        
        refreshColors(for: self.traitCollection)
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        let radius = usesCapsuleCorners ? (bounds.height * 0.5) : glassCornerRadius
        
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.cornerRadius = radius
        tintLayer.frame = bounds
        
        if style == .hero {
            causticLayer.frame = CGRect(x: bounds.width * 0.28, y: -bounds.height * 0.55, width: bounds.width * 0.95, height: bounds.height * 1.65)
        } else {
            causticLayer.frame = CGRect(x: -bounds.width * 0.15, y: -bounds.height * 0.60, width: bounds.width * 0.75, height: bounds.height * 1.35)
        }
        
        sheenLayer.frame = CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height * 0.58)
        bottomBounceLayer.frame = CGRect(x: 0, y: bounds.height * 0.55, width: bounds.width, height: bounds.height * 0.45)
        rimGradientLayer.frame = bounds
        
        let inset = rimMaskLayer.lineWidth * 0.5
        let insetRect = bounds.insetBy(dx: inset, dy: inset)
        if insetRect.width > 0 && insetRect.height > 0 {
            rimMaskLayer.path = UIBezierPath(roundedRect: insetRect, cornerRadius: max(0, radius - inset)).cgPath
        }
        CATransaction.commit()
    }
    
    func refreshColors(for traits: UITraitCollection) {
        let isDark = traits.userInterfaceStyle == .dark
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        
        switch style {
        case .hero:
            tintLayer.locations = [0.0, 0.48, 1.0]
            tintLayer.colors = [
                CSSTheme.cg(CSSTheme.heroStartColor, for: traits),
                CSSTheme.cg(CSSTheme.heroMidColor, for: traits),
                CSSTheme.cg(CSSTheme.heroEndColor, for: traits)
            ]
            causticLayer.colors = [
                UIColor(red: 138/255, green: 232/255, blue: 255/255, alpha: isDark ? 0.24 : 0.34).cgColor,
                UIColor(red: 210/255, green: 196/255, blue: 255/255, alpha: isDark ? 0.08 : 0.12).cgColor,
                UIColor.clear.cgColor
            ]
            sheenLayer.colors = [
                UIColor.white.withAlphaComponent(isDark ? 0.24 : 0.34).cgColor,
                UIColor.white.withAlphaComponent(isDark ? 0.09 : 0.14).cgColor,
                UIColor.white.withAlphaComponent(0.02).cgColor,
                UIColor.clear.cgColor
            ]
            bottomBounceLayer.colors = [
                UIColor(red: 194/255, green: 226/255, blue: 255/255, alpha: isDark ? 0.16 : 0.22).cgColor,
                UIColor.white.withAlphaComponent(0.05).cgColor,
                UIColor.clear.cgColor
            ]
            rimGradientLayer.colors = [
                UIColor.white.withAlphaComponent(isDark ? 0.58 : 0.82).cgColor,
                UIColor(red: 186/255, green: 234/255, blue: 255/255, alpha: isDark ? 0.28 : 0.42).cgColor,
                UIColor.white.withAlphaComponent(isDark ? 0.12 : 0.20).cgColor,
                UIColor(red: 222/255, green: 198/255, blue: 255/255, alpha: isDark ? 0.26 : 0.38).cgColor,
                UIColor.white.withAlphaComponent(isDark ? 0.48 : 0.68).cgColor
            ]
            
        case .card:
            tintLayer.locations = [0.0, 0.55, 1.0]
            if isDark {
                tintLayer.colors = [
                    UIColor(red: 34/255, green: 42/255, blue: 70/255, alpha: 0.56).cgColor,
                    UIColor(red: 24/255, green: 30/255, blue: 52/255, alpha: 0.46).cgColor,
                    UIColor(red: 28/255, green: 34/255, blue: 58/255, alpha: 0.52).cgColor
                ]
                causticLayer.colors = [
                    UIColor(red: 112/255, green: 178/255, blue: 255/255, alpha: 0.11).cgColor,
                    UIColor(red: 156/255, green: 132/255, blue: 255/255, alpha: 0.04).cgColor,
                    UIColor.clear.cgColor
                ]
                sheenLayer.colors = [
                    UIColor.white.withAlphaComponent(0.14).cgColor,
                    UIColor.white.withAlphaComponent(0.05).cgColor,
                    UIColor.white.withAlphaComponent(0.01).cgColor,
                    UIColor.clear.cgColor
                ]
                bottomBounceLayer.colors = [
                    UIColor(red: 120/255, green: 176/255, blue: 255/255, alpha: 0.10).cgColor,
                    UIColor.white.withAlphaComponent(0.03).cgColor,
                    UIColor.clear.cgColor
                ]
                rimGradientLayer.colors = [
                    UIColor.white.withAlphaComponent(0.42).cgColor,
                    UIColor(red: 148/255, green: 204/255, blue: 255/255, alpha: 0.18).cgColor,
                    UIColor.white.withAlphaComponent(0.06).cgColor,
                    UIColor(red: 184/255, green: 156/255, blue: 255/255, alpha: 0.16).cgColor,
                    UIColor.white.withAlphaComponent(0.32).cgColor
                ]
            } else {
                tintLayer.colors = [
                    UIColor(red: 255/255, green: 255/255, blue: 255/255, alpha: 0.72).cgColor,
                    UIColor(red: 244/255, green: 249/255, blue: 255/255, alpha: 0.56).cgColor,
                    UIColor(red: 250/255, green: 246/255, blue: 255/255, alpha: 0.64).cgColor
                ]
                causticLayer.colors = [
                    UIColor.white.withAlphaComponent(0.45).cgColor,
                    UIColor(red: 214/255, green: 236/255, blue: 255/255, alpha: 0.16).cgColor,
                    UIColor.clear.cgColor
                ]
                sheenLayer.colors = [
                    UIColor.white.withAlphaComponent(0.54).cgColor,
                    UIColor.white.withAlphaComponent(0.20).cgColor,
                    UIColor.white.withAlphaComponent(0.03).cgColor,
                    UIColor.clear.cgColor
                ]
                bottomBounceLayer.colors = [
                    UIColor(red: 190/255, green: 220/255, blue: 255/255, alpha: 0.22).cgColor,
                    UIColor.white.withAlphaComponent(0.08).cgColor,
                    UIColor.clear.cgColor
                ]
                rimGradientLayer.colors = [
                    UIColor.white.withAlphaComponent(0.96).cgColor,
                    UIColor(red: 218/255, green: 236/255, blue: 255/255, alpha: 0.56).cgColor,
                    UIColor(red: 174/255, green: 204/255, blue: 246/255, alpha: 0.26).cgColor,
                    UIColor(red: 224/255, green: 214/255, blue: 255/255, alpha: 0.52).cgColor,
                    UIColor.white.withAlphaComponent(0.88).cgColor
                ]
            }
            
        case .pill:
            tintLayer.locations = [0.0, 1.0]
            if isDark {
                tintLayer.colors = [
                    UIColor(red: 46/255, green: 122/255, blue: 236/255, alpha: 0.26).cgColor,
                    UIColor(red: 30/255, green: 68/255, blue: 148/255, alpha: 0.20).cgColor
                ]
                causticLayer.colors = [UIColor.clear.cgColor, UIColor.clear.cgColor, UIColor.clear.cgColor]
                sheenLayer.colors = [
                    UIColor.white.withAlphaComponent(0.20).cgColor,
                    UIColor.white.withAlphaComponent(0.05).cgColor,
                    UIColor.clear.cgColor,
                    UIColor.clear.cgColor
                ]
                bottomBounceLayer.colors = [
                    UIColor(red: 100/255, green: 180/255, blue: 255/255, alpha: 0.14).cgColor,
                    UIColor.clear.cgColor,
                    UIColor.clear.cgColor
                ]
                rimGradientLayer.colors = [
                    UIColor.white.withAlphaComponent(0.45).cgColor,
                    UIColor(red: 106/255, green: 184/255, blue: 255/255, alpha: 0.28).cgColor,
                    UIColor.white.withAlphaComponent(0.10).cgColor,
                    UIColor(red: 106/255, green: 184/255, blue: 255/255, alpha: 0.24).cgColor,
                    UIColor.white.withAlphaComponent(0.36).cgColor
                ]
            } else {
                tintLayer.colors = [
                    UIColor(red: 244/255, green: 250/255, blue: 255/255, alpha: 0.76).cgColor,
                    UIColor(red: 222/255, green: 238/255, blue: 255/255, alpha: 0.62).cgColor
                ]
                causticLayer.colors = [UIColor.clear.cgColor, UIColor.clear.cgColor, UIColor.clear.cgColor]
                sheenLayer.colors = [
                    UIColor.white.withAlphaComponent(0.62).cgColor,
                    UIColor.white.withAlphaComponent(0.22).cgColor,
                    UIColor.clear.cgColor,
                    UIColor.clear.cgColor
                ]
                bottomBounceLayer.colors = [
                    UIColor(red: 156/255, green: 204/255, blue: 255/255, alpha: 0.22).cgColor,
                    UIColor.clear.cgColor,
                    UIColor.clear.cgColor
                ]
                rimGradientLayer.colors = [
                    UIColor.white.withAlphaComponent(0.95).cgColor,
                    UIColor(red: 112/255, green: 180/255, blue: 255/255, alpha: 0.42).cgColor,
                    UIColor(red: 82/255, green: 156/255, blue: 255/255, alpha: 0.24).cgColor,
                    UIColor(red: 132/255, green: 192/255, blue: 255/255, alpha: 0.40).cgColor,
                    UIColor.white.withAlphaComponent(0.86).cgColor
                ]
            }
            
        case .purplePill:
            tintLayer.locations = [0.0, 1.0]
            if isDark {
                tintLayer.colors = [
                    UIColor(red: 142/255, green: 94/255, blue: 244/255, alpha: 0.28).cgColor,
                    UIColor(red: 92/255, green: 56/255, blue: 178/255, alpha: 0.20).cgColor
                ]
                causticLayer.colors = [UIColor.clear.cgColor, UIColor.clear.cgColor, UIColor.clear.cgColor]
                sheenLayer.colors = [
                    UIColor.white.withAlphaComponent(0.20).cgColor,
                    UIColor.white.withAlphaComponent(0.05).cgColor,
                    UIColor.clear.cgColor,
                    UIColor.clear.cgColor
                ]
                bottomBounceLayer.colors = [
                    UIColor(red: 188/255, green: 146/255, blue: 255/255, alpha: 0.14).cgColor,
                    UIColor.clear.cgColor,
                    UIColor.clear.cgColor
                ]
                rimGradientLayer.colors = [
                    UIColor.white.withAlphaComponent(0.45).cgColor,
                    UIColor(red: 184/255, green: 146/255, blue: 255/255, alpha: 0.30).cgColor,
                    UIColor.white.withAlphaComponent(0.10).cgColor,
                    UIColor(red: 184/255, green: 146/255, blue: 255/255, alpha: 0.24).cgColor,
                    UIColor.white.withAlphaComponent(0.36).cgColor
                ]
            } else {
                tintLayer.colors = [
                    UIColor(red: 250/255, green: 246/255, blue: 255/255, alpha: 0.78).cgColor,
                    UIColor(red: 236/255, green: 224/255, blue: 255/255, alpha: 0.62).cgColor
                ]
                causticLayer.colors = [UIColor.clear.cgColor, UIColor.clear.cgColor, UIColor.clear.cgColor]
                sheenLayer.colors = [
                    UIColor.white.withAlphaComponent(0.62).cgColor,
                    UIColor.white.withAlphaComponent(0.22).cgColor,
                    UIColor.clear.cgColor,
                    UIColor.clear.cgColor
                ]
                bottomBounceLayer.colors = [
                    UIColor(red: 194/255, green: 164/255, blue: 255/255, alpha: 0.22).cgColor,
                    UIColor.clear.cgColor,
                    UIColor.clear.cgColor
                ]
                rimGradientLayer.colors = [
                    UIColor.white.withAlphaComponent(0.95).cgColor,
                    UIColor(red: 168/255, green: 132/255, blue: 248/255, alpha: 0.44).cgColor,
                    UIColor(red: 138/255, green: 102/255, blue: 232/255, alpha: 0.24).cgColor,
                    UIColor(red: 178/255, green: 144/255, blue: 252/255, alpha: 0.40).cgColor,
                    UIColor.white.withAlphaComponent(0.86).cgColor
                ]
            }
            
        case .floatingButton, .footerPill:
            tintLayer.locations = [0.0, 1.0]
            if isDark {
                tintLayer.colors = [
                    UIColor(red: 40/255, green: 48/255, blue: 78/255, alpha: 0.66).cgColor,
                    UIColor(red: 26/255, green: 32/255, blue: 56/255, alpha: 0.54).cgColor
                ]
                causticLayer.colors = [UIColor.clear.cgColor, UIColor.clear.cgColor, UIColor.clear.cgColor]
                sheenLayer.colors = [
                    UIColor.white.withAlphaComponent(0.20).cgColor,
                    UIColor.white.withAlphaComponent(0.06).cgColor,
                    UIColor.clear.cgColor,
                    UIColor.clear.cgColor
                ]
                bottomBounceLayer.colors = [
                    UIColor(red: 120/255, green: 184/255, blue: 255/255, alpha: 0.14).cgColor,
                    UIColor.clear.cgColor,
                    UIColor.clear.cgColor
                ]
                rimGradientLayer.colors = [
                    UIColor.white.withAlphaComponent(0.48).cgColor,
                    UIColor(red: 146/255, green: 204/255, blue: 255/255, alpha: 0.24).cgColor,
                    UIColor.white.withAlphaComponent(0.08).cgColor,
                    UIColor(red: 178/255, green: 154/255, blue: 255/255, alpha: 0.20).cgColor,
                    UIColor.white.withAlphaComponent(0.36).cgColor
                ]
            } else {
                tintLayer.colors = [
                    UIColor(white: 1.0, alpha: 0.78).cgColor,
                    UIColor(red: 238/255, green: 246/255, blue: 255/255, alpha: 0.62).cgColor
                ]
                causticLayer.colors = [UIColor.clear.cgColor, UIColor.clear.cgColor, UIColor.clear.cgColor]
                sheenLayer.colors = [
                    UIColor.white.withAlphaComponent(0.64).cgColor,
                    UIColor.white.withAlphaComponent(0.24).cgColor,
                    UIColor.clear.cgColor,
                    UIColor.clear.cgColor
                ]
                bottomBounceLayer.colors = [
                    UIColor(red: 178/255, green: 214/255, blue: 255/255, alpha: 0.22).cgColor,
                    UIColor.clear.cgColor,
                    UIColor.clear.cgColor
                ]
                rimGradientLayer.colors = [
                    UIColor.white.withAlphaComponent(0.96).cgColor,
                    UIColor(red: 184/255, green: 218/255, blue: 255/255, alpha: 0.50).cgColor,
                    UIColor(red: 142/255, green: 186/255, blue: 246/255, alpha: 0.26).cgColor,
                    UIColor(red: 204/255, green: 196/255, blue: 255/255, alpha: 0.46).cgColor,
                    UIColor.white.withAlphaComponent(0.88).cgColor
                ]
            }
        }
        CATransaction.commit()
    }
    
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            refreshColors(for: self.traitCollection)
        }
    }
}

private final class LiquidPillSheenView: UIView {
    private let sheenLayer = CAGradientLayer()
    private let rimLayer = CAGradientLayer()
    private let rimMaskLayer = CAShapeLayer()
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        clipsToBounds = true
        layer.cornerCurve = .continuous
        
        sheenLayer.startPoint = CGPoint(x: 0.5, y: 0.0)
        sheenLayer.endPoint = CGPoint(x: 0.5, y: 1.0)
        sheenLayer.locations = [0.0, 0.44, 0.58, 1.0]
        layer.addSublayer(sheenLayer)
        
        rimLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        rimLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        rimLayer.locations = [0.0, 0.34, 0.66, 1.0]
        rimMaskLayer.fillColor = UIColor.clear.cgColor
        rimMaskLayer.strokeColor = UIColor.white.cgColor
        rimMaskLayer.lineWidth = 1.15
        rimLayer.mask = rimMaskLayer
        layer.addSublayer(rimLayer)
        
        refreshColors()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    func refreshColors() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        sheenLayer.colors = [
            UIColor.white.withAlphaComponent(isDark ? 0.30 : 0.40).cgColor,
            UIColor.white.withAlphaComponent(isDark ? 0.08 : 0.12).cgColor,
            UIColor.clear.cgColor,
            UIColor.white.withAlphaComponent(isDark ? 0.10 : 0.16).cgColor
        ]
        rimLayer.colors = [
            UIColor.white.withAlphaComponent(isDark ? 0.56 : 0.78).cgColor,
            UIColor.white.withAlphaComponent(isDark ? 0.16 : 0.28).cgColor,
            UIColor.white.withAlphaComponent(isDark ? 0.14 : 0.24).cgColor,
            UIColor.white.withAlphaComponent(isDark ? 0.44 : 0.64).cgColor
        ]
        CATransaction.commit()
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        let radius = bounds.height * 0.5
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.cornerRadius = radius
        sheenLayer.frame = bounds
        rimLayer.frame = bounds
        let inset = rimMaskLayer.lineWidth * 0.5
        let insetRect = bounds.insetBy(dx: inset, dy: inset)
        if insetRect.width > 0 && insetRect.height > 0 {
            rimMaskLayer.path = UIBezierPath(roundedRect: insetRect, cornerRadius: max(0, radius - inset)).cgPath
        }
        CATransaction.commit()
    }
    
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            refreshColors()
        }
    }
}

private final class LiquidAccentBarView: UIView {
    override class var layerClass: AnyClass {
        return CAGradientLayer.self
    }
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupBar()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupBar()
    }
    
    private func setupBar() {
        guard let gradient = layer as? CAGradientLayer else { return }
        gradient.startPoint = CGPoint(x: 0.0, y: 0.5)
        gradient.endPoint = CGPoint(x: 1.0, y: 0.5)
        layer.cornerRadius = 1.5
        refreshColors(for: self.traitCollection)
    }
    
    func refreshColors(for traits: UITraitCollection) {
        guard let gradient = layer as? CAGradientLayer else { return }
        gradient.colors = [
            CSSTheme.cg(CSSTheme.blue, for: traits),
            CSSTheme.cg(CSSTheme.purple, for: traits)
        ]
    }
    
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            refreshColors(for: self.traitCollection)
        }
    }
}

extension MyAppsViewController
{
    private enum Section: Int, CaseIterable
    {
        case noUpdates
        case updates
        case activeApps
        case inactiveApps
    }
}

@objc(MyAppsViewController)
class MyAppsViewController: UICollectionViewController
{
    private let coordinator = NSFileCoordinator()
    private let operationQueue = OperationQueue()
    
    private lazy var dataSource = self.makeDataSource()
    private lazy var noUpdatesDataSource = self.makeNoUpdatesDataSource()
    private lazy var updatesDataSource = self.makeUpdatesDataSource()
    private lazy var activeAppsDataSource = self.makeActiveAppsDataSource()
    private lazy var inactiveAppsDataSource = self.makeInactiveAppsDataSource()
    private lazy var unsupportedUpdates = Set<StoreApp>()
    
    private var prototypeUpdateCell: UpdateCollectionViewCell!
    private var sideloadingProgressView: UIProgressView!
    
    private var isUpdateSectionCollapsed = true
    private var expandedAppUpdates = Set<String>()
    private var isRefreshingAllApps = false
    private var refreshGroup: RefreshGroup?
    private var sideloadingProgress: Progress?
    private var dropDestinationIndexPath: IndexPath?
    private var isCheckingForUpdates = false
    private var didChangeActiveApps = false
    private var previousInactiveAppsCount = 0
    private var statusDotView: UIView?
    
    private var heroContainerView: UIView?
    private var heroCardView: UIView?
    private var heroGlassView: LiquidGlassBackdropView?
    private var heroSideloadButton: UIButton?
    private var heroSideloadSpinner: UIActivityIndicatorView?
    private var heroLiveContainerButton: UIButton?
    private var heroDoctorButton: UIButton?
    private var floatingBackButton: UIButton?
    private let heroTopSpace: CGFloat = 146.0
    
    private var _imagePickerInstalledApp: InstalledApp?
    private var _viewDidAppear = false
    private var pendingImportURL: URL?
    
    private var minimuxerStatusCheckTask: Task<Void, Never>?
    
    private var cachedUpdateSizes = [String: CGSize]()
    private var lastAppIDsFetchDate: Date?
    private var isFetchingAppIDs = false
    private let appIDsFetchCooldown: TimeInterval = 15 * 60
    
    private var cachedTeamIdentifiers: [String] = []
    private var cachedCleanBundleIDs: [String: String] = [:]
    
    private var activeTeam: ALTTeam? {
        didSet {
            if oldValue?.identifier != activeTeam?.identifier {
                self.refreshCachedTeamIdentifiers()
            }
        }
    }
    
    private func refreshCachedTeamIdentifiers()
    {
        let context = DatabaseManager.shared.viewContext
        var identifiers = [String]()
        
        if let activeID = self.activeTeam?.identifier, !activeID.isEmpty {
            identifiers.append(activeID)
        }
        
        let allTeams = Team.all(in: context)
        for team in allTeams where !team.identifier.isEmpty {
            if !identifiers.contains(where: { $0.caseInsensitiveCompare(team.identifier) == .orderedSame }) {
                identifiers.append(team.identifier)
            }
        }
        
        self.cachedTeamIdentifiers = identifiers
        self.cachedCleanBundleIDs.removeAll(keepingCapacity: true)
    }
    
    private func resolveCurrentManagedTeam() -> Team?
    {
        let context = DatabaseManager.shared.viewContext
        if let activeTeam = self.activeTeam
        {
            if let team = Team.first(satisfying: NSPredicate(format: "%K == %@", #keyPath(Team.identifier), activeTeam.identifier), in: context)
            {
                return team
            }
        }
        return DatabaseManager.shared.activeTeam(in: context)
    }
    
    #if !os(tvOS)
    override var preferredStatusBarStyle: UIStatusBarStyle {
        return self.traitCollection.userInterfaceStyle == .dark ? .lightContent : .darkContent
    }
    #endif
    
    required init?(coder aDecoder: NSCoder)
    {
        super.init(coder: aDecoder)
        
        NotificationCenter.default.addObserver(self, selector: #selector(MyAppsViewController.didFetchSource(_:)), name: AppManager.didFetchSourceNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(MyAppsViewController.importApp(_:)), name: AppDelegate.importAppDeepLinkNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(MyAppsViewController.appIDsViewControllerDidDismiss(_:)), name: AppIDsViewController.didDismissNotification, object: nil)
    }
    
    deinit {
        minimuxerStatusCheckTask?.cancel()
        minimuxerStatusCheckTask = nil
    }
    
    override func viewDidLoad()
    {
        super.viewDidLoad()
        
        self.refreshCachedTeamIdentifiers()
        
        if self.navigationItem.leftBarButtonItems == nil {
            self.navigationItem.leftBarButtonItems = []
        }
        
        self.title = nil
        self.navigationItem.title = nil
        self.navigationController?.delegate = self
        self.navigationController?.setNavigationBarHidden(true, animated: false)
        #if !os(tvOS)
        self.navigationItem.largeTitleDisplayMode = .never
        self.navigationController?.interactivePopGestureRecognizer?.delegate = self
        self.navigationController?.interactivePopGestureRecognizer?.isEnabled = true
        #endif
        
        self.updatesDataSource.fetchedResultsController.delegate = self
        self.activeAppsDataSource.fetchedResultsController.delegate = self
        self.inactiveAppsDataSource.fetchedResultsController.delegate = self
        
        self.collectionView.dataSource = self.dataSource
        self.collectionView.prefetchDataSource = self.dataSource
        self.dataSource.contentView = self.collectionView
        #if !os(tvOS)
        self.collectionView.dragDelegate = self
        self.collectionView.dropDelegate = self
        self.collectionView.dragInteractionEnabled = false
        #endif
                
        self.prototypeUpdateCell = UpdateCollectionViewCell.instantiate(with: UpdateCollectionViewCell.nib)
        self.prototypeUpdateCell.contentView.translatesAutoresizingMaskIntoConstraints = false
        
        self.collectionView.register(UpdateCollectionViewCell.nib, forCellWithReuseIdentifier: "UpdateCell")
        self.collectionView.register(UpdatesCollectionHeaderView.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: "UpdatesHeader")
        self.collectionView.register(InstalledAppsCollectionHeaderView.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: "ActiveAppsHeader")
        self.collectionView.register(InstalledAppsCollectionHeaderView.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: "InactiveAppsHeader")
        
        #if !os(tvOS)
        let refreshControl = UIRefreshControl()
        refreshControl.tintColor = CSSTheme.blue
        refreshControl.addTarget(self, action: #selector(MyAppsViewController.checkForUpdates(_:)), for: .primaryActionTriggered)
        self.collectionView.refreshControl = refreshControl
        #endif
        
        #if !os(tvOS)
        self.sideloadingProgressView = UIProgressView(progressViewStyle: .bar)
        #else
        self.sideloadingProgressView = UIProgressView(progressViewStyle: .default)
        #endif
        self.sideloadingProgressView.translatesAutoresizingMaskIntoConstraints = false
        self.sideloadingProgressView.progressTintColor = CSSTheme.green
        self.sideloadingProgressView.trackTintColor = UIColor.white.withAlphaComponent(0.25)
        self.sideloadingProgressView.progress = 0
        self.sideloadingProgressView.isHidden = true
        
        self.applySmartWebCSSTheme()
        
        #if !os(tvOS)
        self.registerForPreviewing(with: self, sourceView: self.collectionView)
        #endif
        
        NotificationCenter.default.addObserver(self, selector: #selector(MyAppsViewController.didChangeAppIcon(_:)), name: UIApplication.didChangeAppIconNotification, object: nil)
        
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            let team = try? await AuthManager.shared.getAuthenticatedTeam()
            if self.activeTeam != team
            {
                self.activeTeam = team
                self.collectionView.collectionViewLayout.invalidateLayout()
                self.collectionView.reloadData()
            }
        }
    }
    
    override func viewWillAppear(_ animated: Bool)
    {
        super.viewWillAppear(animated)
        self.navigationController?.setNavigationBarHidden(true, animated: animated)
        self.refreshAppearanceForCurrentTraitCollection()
        
        self.startMinimuxerStatusMonitoring()
    }
    
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?)
    {
        super.traitCollectionDidChange(previousTraitCollection)
        guard self.traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) else { return }
        self.cachedUpdateSizes.removeAll()
        self.refreshAppearanceForCurrentTraitCollection()
    }
    
    override func viewIsAppearing(_ animated: Bool)
    {
        super.viewIsAppearing(animated)
        
        self.navigationController?.setNavigationBarHidden(true, animated: false)
        self.refreshCachedTeamIdentifiers()
        
        let shouldVerifyTeam: Bool = {
            guard self.activeTeam != nil else { return true }
            guard let lastFetch = self.lastAppIDsFetchDate else { return true }
            return Date().timeIntervalSince(lastFetch) >= self.appIDsFetchCooldown
        }()
        
        if shouldVerifyTeam
        {
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                let team = try? await AuthManager.shared.getAuthenticatedTeam()
                if self.activeTeam != team
                {
                    self.activeTeam = team
                    self.collectionView.collectionViewLayout.invalidateLayout()
                    self.collectionView.reloadData()
                }
            }
        }
        
        self.collectionView.collectionViewLayout.invalidateLayout()
        self.collectionView.reloadData()
        
        self.update()
        
        self.fetchAppIDs(force: false)
        
        self.previousInactiveAppsCount = self.inactiveAppsDataSource.itemCount
    }
    
    override func viewDidLayoutSubviews()
    {
        super.viewDidLayoutSubviews()
        if let heroContainer = self.heroContainerView {
            heroContainer.frame = CGRect(x: 0, y: -self.heroTopSpace, width: self.collectionView.bounds.width, height: self.heroTopSpace)
        }
    }
    
    override func viewDidAppear(_ animated: Bool)
    {
        super.viewDidAppear(animated)
        
        _viewDidAppear = true

        if let pendingURL = self.pendingImportURL {
            self.pendingImportURL = nil
            self.presentImportDialog(for: pendingURL)
        }
    }
    
    override func viewWillDisappear(_ animated: Bool)
    {
        super.viewWillDisappear(animated)
        
        self.stopMinimuxerStatusMonitoring()
    }
    
    private func startMinimuxerStatusMonitoring()
    {
        guard minimuxerStatusCheckTask == nil else { return }
        
        minimuxerStatusCheckTask = Task { [weak self] in
            let status = await isMinimuxerReady()
            guard !Task.isCancelled else { return }
            self?.updateStatusDot(isReady: status.isSuccess)
            
            for await result in minimuxerStatusPublisher.values {
                guard !Task.isCancelled, let self = self else { break }
                self.updateStatusDot(isReady: result.isSuccess)
            }
        }
    }
    
    private func stopMinimuxerStatusMonitoring()
    {
        minimuxerStatusCheckTask?.cancel()
        minimuxerStatusCheckTask = nil
    }
    
    private func updateStatusDot(isReady: Bool)
    {
        DispatchQueue.main.async { [weak self] in
            guard let self = self, let dot = self.statusDotView else { return }
            
            let targetColor: UIColor = isReady ? CSSTheme.green : CSSTheme.magenta
            let glowColor = CSSTheme.cg(targetColor, for: dot.traitCollection)
            
            if dot.alpha == 0.0 {
                dot.backgroundColor = targetColor
                dot.layer.shadowColor = glowColor
                UIView.animate(withDuration: 0.35, delay: 0.1, usingSpringWithDamping: 0.6, initialSpringVelocity: 0.8, options: [], animations: {
                    dot.transform = .identity
                    dot.alpha = 1.0
                }, completion: nil)
            } else if dot.backgroundColor != targetColor {
                dot.layer.shadowColor = glowColor
                UIView.animate(withDuration: 0.25, delay: 0.0, options: [.beginFromCurrentState, .curveEaseInOut]) {
                    dot.backgroundColor = targetColor
                    dot.transform = CGAffineTransform(scaleX: 1.3, y: 1.3)
                } completion: { _ in
                    UIView.animate(withDuration: 0.15, delay: 0.0, options: .curveEaseInOut) {
                        dot.transform = .identity
                    }
                }
            }
        }
    }
    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?)
    {
        let controller = segue.destination
        controller.title = nil
        controller.navigationItem.title = nil
        #if !os(tvOS)
        controller.navigationItem.largeTitleDisplayMode = .never
        #endif
        
        guard let identifier = segue.identifier else { return }
        
        switch identifier
        {
        case "showApp", "showUpdate":
            guard let cell = sender as? UICollectionViewCell, let indexPath = self.collectionView.indexPath(for: cell) else { return }
            
            let installedApp = self.dataSource.item(at: indexPath)
            
            let appViewController = segue.destination as! AppViewController
            appViewController.app = installedApp.storeApp
            
        case "showAppIDs":
            let navigationController = segue.destination as? UINavigationController
            let appIDsViewController = navigationController?.viewControllers.first as? AppIDsViewController
            appIDsViewController?.activeTeam = self.activeTeam ?? self.resolveCurrentManagedTeam()?.altTeam
            
        default: break
        }
    }
    
    override func shouldPerformSegue(withIdentifier identifier: String, sender: Any?) -> Bool
    {
        guard identifier == "showApp" else { return true }
        
        guard let cell = sender as? UICollectionViewCell, let indexPath = self.collectionView.indexPath(for: cell) else { return true }
        
        let installedApp = self.dataSource.item(at: indexPath)
        return !installedApp.isSideloaded
    }
    
    @IBAction func unwindToMyAppsViewController(_ segue: UIStoryboardSegue)
    {
    }
}

extension MyAppsViewController: UINavigationControllerDelegate, UIGestureRecognizerDelegate {
    func navigationController(_ navigationController: UINavigationController, willShow viewController: UIViewController, animated: Bool) {
        navigationController.setNavigationBarHidden(true, animated: false)
        viewController.title = nil
        viewController.navigationItem.title = nil
        #if !os(tvOS)
        viewController.navigationItem.largeTitleDisplayMode = .never
        #endif
        
        let isRoot = (viewController === navigationController.viewControllers.first)
        let isDiagnosticScreen = (viewController is SystemDiagnosticViewController)
        updateFloatingBackButton(in: navigationController, show: !isRoot && !isDiagnosticScreen)
    }
    
    private func updateFloatingBackButton(in nav: UINavigationController, show: Bool) {
        if self.floatingBackButton == nil {
            let btn = UIButton(type: .system)
            btn.translatesAutoresizingMaskIntoConstraints = false
            
            let config = UIImage.SymbolConfiguration(pointSize: 15.5, weight: .bold)
            btn.setImage(UIImage(systemName: "chevron.left", withConfiguration: config), for: .normal)
            btn.tintColor = CSSTheme.blue
            btn.backgroundColor = .clear
            btn.clipsToBounds = false
            
            btn.layer.cornerRadius = 19
            btn.layer.borderWidth = 0.0
            btn.layer.shadowOffset = CGSize(width: 0, height: 5)
            btn.layer.shadowRadius = 12
            
            _ = self.attachLiquidGlass(to: btn, style: .floatingButton, cornerRadius: 19, capsule: true)
            
            btn.addTarget(self, action: #selector(handleFloatingBackTap(_:)), for: .touchUpInside)
            nav.view.addSubview(btn)
            
            NSLayoutConstraint.activate([
                btn.leadingAnchor.constraint(equalTo: nav.view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
                btn.topAnchor.constraint(equalTo: nav.view.safeAreaLayoutGuide.topAnchor, constant: 6),
                btn.widthAnchor.constraint(equalToConstant: 38),
                btn.heightAnchor.constraint(equalToConstant: 38)
            ])
            
            self.floatingBackButton = btn
        }
        
        guard let btn = self.floatingBackButton else { return }
        let isDark = nav.traitCollection.userInterfaceStyle == .dark
        btn.layer.shadowColor = CSSTheme.cg(CSSTheme.cardShadow, for: nav.traitCollection)
        btn.layer.shadowOpacity = isDark ? 0.44 : 0.16
        (btn.viewWithTag(9981) as? LiquidGlassBackdropView)?.refreshColors(for: nav.traitCollection)
        nav.view.bringSubviewToFront(btn)
        
        UIView.animate(withDuration: 0.22) {
            btn.alpha = show ? 1.0 : 0.0
            btn.isHidden = !show
        }
    }
    
    @objc private func handleFloatingBackTap(_ sender: UIButton) {
        self.animateButtonBounce(sender)
        self.navigationController?.popViewController(animated: true)
    }
    
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        #if !os(tvOS)
        if gestureRecognizer === self.navigationController?.interactivePopGestureRecognizer {
            return (self.navigationController?.viewControllers.count ?? 0) > 1
        }
        #endif
        return true
    }
}

private extension MyAppsViewController {
    
    @discardableResult
    func attachLiquidGlass(to view: UIView, style: LiquidGlassBackdropView.Style, cornerRadius: CGFloat, capsule: Bool = false, tag: Int = 9981) -> LiquidGlassBackdropView {
        if let existing = view.viewWithTag(tag) as? LiquidGlassBackdropView {
            existing.glassCornerRadius = cornerRadius
            existing.usesCapsuleCorners = capsule
            existing.refreshColors(for: view.traitCollection)
            view.sendSubviewToBack(existing)
            return existing
        }
        
        let glass = LiquidGlassBackdropView(style: style, cornerRadius: cornerRadius, capsule: capsule)
        glass.tag = tag
        glass.translatesAutoresizingMaskIntoConstraints = false
        view.insertSubview(glass, at: 0)
        NSLayoutConstraint.activate([
            glass.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            glass.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            glass.topAnchor.constraint(equalTo: view.topAnchor),
            glass.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        glass.refreshColors(for: view.traitCollection)
        return glass
    }
    
    @discardableResult
    func attachLiquidPillSheen(to view: UIView, tag: Int = 9988) -> LiquidPillSheenView {
        if let existing = view.viewWithTag(tag) as? LiquidPillSheenView {
            existing.refreshColors()
            view.sendSubviewToBack(existing)
            return existing
        }
        
        let sheen = LiquidPillSheenView()
        sheen.tag = tag
        sheen.translatesAutoresizingMaskIntoConstraints = false
        view.insertSubview(sheen, at: 0)
        NSLayoutConstraint.activate([
            sheen.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sheen.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            sheen.topAnchor.constraint(equalTo: view.topAnchor),
            sheen.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        sheen.refreshColors()
        return sheen
    }
    
    func applySmartWebCSSTheme() {
        let bgView = MyAppsGradientBackgroundView(frame: UIScreen.main.bounds)
        bgView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        self.collectionView.backgroundView = bgView
        self.collectionView.backgroundColor = .clear
        
        self.collectionView.contentInset.top = self.heroTopSpace
        self.collectionView.contentInset.bottom = 44
        
        setupCSSHeroBanner()
        
        #if !os(tvOS)
        if let tabAppearance = self.tabBarController?.tabBar.standardAppearance {
            tabAppearance.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterial)
            tabAppearance.backgroundColor = CSSTheme.tabBarGlassTint
            tabAppearance.shadowColor = CSSTheme.tabBarGlassSeparator
            tabAppearance.stackedLayoutAppearance.normal.badgeBackgroundColor = CSSTheme.blue
            self.tabBarController?.tabBar.standardAppearance = tabAppearance
            if #available(iOS 15.0, *) {
                self.tabBarController?.tabBar.scrollEdgeAppearance = tabAppearance
            }
            self.navigationController?.tabBarItem.scrollEdgeAppearance = tabAppearance
        }
        #endif
        self.navigationController?.tabBarItem.title = "Ứng dụng"
    }
    
    func refreshHeroBannerColors() {
        let traits = self.traitCollection
        let isDark = traits.userInterfaceStyle == .dark
        
        if let heroCard = self.heroCardView {
            heroCard.layer.shadowColor = CSSTheme.cg(CSSTheme.cardShadow, for: traits)
            heroCard.layer.shadowOpacity = isDark ? 0.50 : 0.24
        }
        self.heroGlassView?.refreshColors(for: traits)
        
        if let addBtn = self.heroSideloadButton {
            addBtn.layer.borderWidth = 1.0
            addBtn.layer.borderColor = CSSTheme.pureWhite.withAlphaComponent(isDark ? 0.36 : 0.85).cgColor
            (addBtn.viewWithTag(9988) as? LiquidPillSheenView)?.refreshColors()
        }
        if let lcBtn = self.heroLiveContainerButton {
            (lcBtn.viewWithTag(9988) as? LiquidPillSheenView)?.refreshColors()
        }
        if let doctorBtn = self.heroDoctorButton {
            (doctorBtn.viewWithTag(9988) as? LiquidPillSheenView)?.refreshColors()
        }
    }
    
    func setupCSSHeroBanner() {
        let headerContainer = UIView(frame: CGRect(x: 0, y: -self.heroTopSpace, width: self.collectionView.bounds.width, height: self.heroTopSpace))
        headerContainer.backgroundColor = .clear
        headerContainer.autoresizingMask = [.flexibleWidth]
        self.heroContainerView = headerContainer
        
        let heroCard = UIView()
        heroCard.translatesAutoresizingMaskIntoConstraints = false
        heroCard.backgroundColor = .clear
        heroCard.layer.cornerRadius = CSSTheme.heroCornerRadius
        heroCard.layer.cornerCurve = .continuous
        heroCard.layer.masksToBounds = false
        heroCard.layer.shadowOffset = CGSize(width: 0, height: 10)
        heroCard.layer.shadowRadius = 22
        self.heroCardView = heroCard
        
        let heroGlass = self.attachLiquidGlass(to: heroCard, style: .hero, cornerRadius: CSSTheme.heroCornerRadius, capsule: false, tag: 9980)
        self.heroGlassView = heroGlass
        
        let titleStack = UIStackView()
        titleStack.translatesAutoresizingMaskIntoConstraints = false
        titleStack.axis = .horizontal
        titleStack.alignment = .center
        titleStack.spacing = 7
        
        let appIconView = UIImageView(image: UIImage(named: "AppIcon60x60") ?? UIImage(systemName: "square.stack.3d.up.fill"))
        appIconView.tintColor = CSSTheme.pureWhite
        appIconView.contentMode = .scaleAspectFill
        appIconView.layer.cornerRadius = 7.5
        appIconView.layer.cornerCurve = .continuous
        appIconView.layer.masksToBounds = true
        appIconView.layer.borderWidth = 1.1
        appIconView.layer.borderColor = CSSTheme.pureWhite.withAlphaComponent(0.72).cgColor
        appIconView.translatesAutoresizingMaskIntoConstraints = false
        
        let titleLabel = UILabel()
        titleLabel.text = "Ứng dụng của tôi"
        titleLabel.font = UIFont.systemFont(ofSize: 18.5, weight: .heavy)
        titleLabel.textColor = CSSTheme.pureWhite
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.75
        titleLabel.layer.shadowColor = UIColor.black.cgColor
        titleLabel.layer.shadowOffset = CGSize(width: 0, height: 2)
        titleLabel.layer.shadowRadius = 5
        titleLabel.layer.shadowOpacity = 0.24
        
        let dot = UIView()
        dot.translatesAutoresizingMaskIntoConstraints = false
        dot.layer.cornerRadius = 4.75
        dot.backgroundColor = CSSTheme.green
        dot.layer.borderWidth = 1.5
        dot.layer.borderColor = CSSTheme.pureWhite.cgColor
        dot.layer.masksToBounds = false
        dot.layer.shadowColor = CSSTheme.cg(CSSTheme.green, for: self.traitCollection)
        dot.layer.shadowOffset = .zero
        dot.layer.shadowRadius = 4.5
        dot.layer.shadowOpacity = 0.85
        dot.transform = CGAffineTransform(scaleX: 0.01, y: 0.01)
        dot.alpha = 0.0
        self.statusDotView = dot
        
        NSLayoutConstraint.activate([
            appIconView.widthAnchor.constraint(equalToConstant: 26),
            appIconView.heightAnchor.constraint(equalToConstant: 26),
            dot.widthAnchor.constraint(equalToConstant: 9.5),
            dot.heightAnchor.constraint(equalToConstant: 9.5)
        ])
        
        titleStack.addArrangedSubview(appIconView)
        titleStack.addArrangedSubview(titleLabel)
        titleStack.addArrangedSubview(dot)
        
        let subLabel = UILabel()
        subLabel.translatesAutoresizingMaskIntoConstraints = false
        subLabel.text = "Quản lý, cài đặt tệp .ipa & gia hạn ứng dụng dễ dàng"
        subLabel.font = UIFont.systemFont(ofSize: 12.2, weight: .medium)
        subLabel.textColor = CSSTheme.pureWhite.withAlphaComponent(0.92)
        subLabel.textAlignment = .center
        subLabel.numberOfLines = 1
        subLabel.adjustsFontSizeToFitWidth = true
        subLabel.minimumScaleFactor = 0.82
        subLabel.layer.shadowColor = UIColor.black.cgColor
        subLabel.layer.shadowOffset = CGSize(width: 0, height: 1)
        subLabel.layer.shadowRadius = 3
        subLabel.layer.shadowOpacity = 0.16
        
        let addBtn = UIButton(type: .system)
        addBtn.translatesAutoresizingMaskIntoConstraints = false
        let plusConfig = UIImage.SymbolConfiguration(pointSize: 11.5, weight: .bold)
        addBtn.setImage(UIImage(systemName: "plus.circle.fill", withConfiguration: plusConfig), for: .normal)
        addBtn.setTitle(" IPA", for: .normal)
        addBtn.titleLabel?.font = UIFont.systemFont(ofSize: 11.5, weight: .bold)
        addBtn.tintColor = CSSTheme.blue
        addBtn.setTitleColor(CSSTheme.blue, for: .normal)
        addBtn.backgroundColor = CSSTheme.heroActionBg
        addBtn.layer.cornerRadius = 15
        addBtn.layer.cornerCurve = .continuous
        addBtn.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 11)
        addBtn.layer.shadowColor = UIColor.black.cgColor
        addBtn.layer.shadowOffset = CGSize(width: 0, height: 3)
        addBtn.layer.shadowRadius = 7
        addBtn.layer.shadowOpacity = 0.16
        self.attachLiquidPillSheen(to: addBtn)
        addBtn.addTarget(self, action: #selector(handleHeroSideloadButtonTap(_:)), for: .touchUpInside)
        self.heroSideloadButton = addBtn
        
        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.color = CSSTheme.blue
        spinner.hidesWhenStopped = true
        addBtn.addSubview(spinner)
        self.heroSideloadSpinner = spinner
        
        let lcBtn = UIButton(type: .system)
        lcBtn.translatesAutoresizingMaskIntoConstraints = false
        let lcIconConfig = UIImage.SymbolConfiguration(pointSize: 13, weight: .bold)
        let lcIcon = UIImage(systemName: "escape", withConfiguration: lcIconConfig)
            ?? UIImage(systemName: "arrow.up.forward.app.fill", withConfiguration: lcIconConfig)
        lcBtn.setImage(lcIcon, for: .normal)
        lcBtn.setTitle(nil, for: .normal)
        lcBtn.tintColor = CSSTheme.pureWhite
        lcBtn.backgroundColor = CSSTheme.pureWhite.withAlphaComponent(0.18)
        lcBtn.layer.cornerRadius = 15
        lcBtn.layer.cornerCurve = .continuous
        lcBtn.layer.shadowColor = UIColor.black.cgColor
        lcBtn.layer.shadowOffset = CGSize(width: 0, height: 3)
        lcBtn.layer.shadowRadius = 6
        lcBtn.layer.shadowOpacity = 0.14
        self.attachLiquidPillSheen(to: lcBtn)
        lcBtn.accessibilityLabel = "Chuyển qua LiveContainer"
        lcBtn.addTarget(self, action: #selector(handleHeroLiveContainerTap(_:)), for: .touchUpInside)
        self.heroLiveContainerButton = lcBtn
        
        let doctorBtn = UIButton(type: .system)
        doctorBtn.translatesAutoresizingMaskIntoConstraints = false
        let docIconCfg = UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)
        doctorBtn.setImage(UIImage(systemName: "stethoscope", withConfiguration: docIconCfg), for: .normal)
        doctorBtn.setTitle("  Bác Sĩ Hệ Thống • Khám lỗi VPN, Pairing & Chứng chỉ", for: .normal)
        doctorBtn.titleLabel?.font = UIFont.systemFont(ofSize: 11.5, weight: .bold)
        doctorBtn.titleLabel?.adjustsFontSizeToFitWidth = true
        doctorBtn.titleLabel?.minimumScaleFactor = 0.78
        doctorBtn.tintColor = CSSTheme.pureWhite
        doctorBtn.setTitleColor(CSSTheme.pureWhite, for: .normal)
        doctorBtn.backgroundColor = CSSTheme.pureWhite.withAlphaComponent(0.18)
        doctorBtn.layer.cornerRadius = 15
        doctorBtn.layer.cornerCurve = .continuous
        doctorBtn.contentEdgeInsets = UIEdgeInsets(top: 5, left: 13, bottom: 5, right: 13)
        doctorBtn.layer.shadowColor = UIColor.black.cgColor
        doctorBtn.layer.shadowOffset = CGSize(width: 0, height: 3)
        doctorBtn.layer.shadowRadius = 7
        doctorBtn.layer.shadowOpacity = 0.12
        self.attachLiquidPillSheen(to: doctorBtn)
        doctorBtn.addTarget(self, action: #selector(openSystemDiagnostic(_:)), for: .touchUpInside)
        self.heroDoctorButton = doctorBtn
        
        self.refreshHeroBannerColors()
        
        self.sideloadingProgressView.progressTintColor = CSSTheme.pureWhite
        self.sideloadingProgressView.trackTintColor = CSSTheme.pureWhite.withAlphaComponent(0.22)
        self.sideloadingProgressView.layer.cornerRadius = 1.75
        self.sideloadingProgressView.clipsToBounds = true
        
        heroCard.addSubview(titleStack)
        heroCard.addSubview(subLabel)
        heroCard.addSubview(addBtn)
        heroCard.addSubview(lcBtn)
        heroCard.addSubview(doctorBtn)
        heroCard.addSubview(self.sideloadingProgressView)
        headerContainer.addSubview(heroCard)
        self.collectionView.addSubview(headerContainer)
        
        NSLayoutConstraint.activate([
            heroCard.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: 16),
            heroCard.trailingAnchor.constraint(equalTo: headerContainer.trailingAnchor, constant: -16),
            heroCard.topAnchor.constraint(equalTo: headerContainer.topAnchor, constant: 6),
            heroCard.bottomAnchor.constraint(equalTo: headerContainer.bottomAnchor, constant: -8),
            
            addBtn.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 12),
            addBtn.topAnchor.constraint(equalTo: heroCard.topAnchor, constant: 13),
            addBtn.heightAnchor.constraint(equalToConstant: 30),
            
            spinner.centerXAnchor.constraint(equalTo: addBtn.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: addBtn.centerYAnchor),
            
            lcBtn.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -12),
            lcBtn.centerYAnchor.constraint(equalTo: addBtn.centerYAnchor),
            lcBtn.widthAnchor.constraint(equalToConstant: 32),
            lcBtn.heightAnchor.constraint(equalToConstant: 30),
            
            titleStack.centerXAnchor.constraint(equalTo: heroCard.centerXAnchor),
            titleStack.centerYAnchor.constraint(equalTo: addBtn.centerYAnchor),
            titleStack.leadingAnchor.constraint(greaterThanOrEqualTo: addBtn.trailingAnchor, constant: 8),
            titleStack.trailingAnchor.constraint(lessThanOrEqualTo: lcBtn.leadingAnchor, constant: -8),
            
            subLabel.topAnchor.constraint(equalTo: addBtn.bottomAnchor, constant: 10),
            subLabel.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 14),
            subLabel.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -14),
            
            doctorBtn.topAnchor.constraint(equalTo: subLabel.bottomAnchor, constant: 11),
            doctorBtn.centerXAnchor.constraint(equalTo: heroCard.centerXAnchor),
            doctorBtn.leadingAnchor.constraint(greaterThanOrEqualTo: heroCard.leadingAnchor, constant: 12),
            doctorBtn.trailingAnchor.constraint(lessThanOrEqualTo: heroCard.trailingAnchor, constant: -12),
            doctorBtn.heightAnchor.constraint(equalToConstant: 30),
            
            self.sideloadingProgressView.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 16),
            self.sideloadingProgressView.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -16),
            self.sideloadingProgressView.bottomAnchor.constraint(equalTo: heroCard.bottomAnchor, constant: -5),
            self.sideloadingProgressView.heightAnchor.constraint(equalToConstant: 3.5)
        ])
        
        heroCard.alpha = 0
        heroCard.transform = CGAffineTransform(translationX: 0, y: -12).scaledBy(x: 0.98, y: 0.98)
        UIView.animate(withDuration: 0.55, delay: 0.04, usingSpringWithDamping: 0.84, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            heroCard.alpha = 1
            heroCard.transform = .identity
        }
    }
    
    func setSideloadingActivity(_ isIndicating: Bool) {
        self.navigationItem.leftBarButtonItem?.isIndicatingActivity = isIndicating
        guard let btn = self.heroSideloadButton, let spinner = self.heroSideloadSpinner else { return }
        if isIndicating {
            btn.setTitle("         ", for: .normal)
            btn.setImage(nil, for: .normal)
            spinner.startAnimating()
            btn.isUserInteractionEnabled = false
        } else {
            spinner.stopAnimating()
            let plusConfig = UIImage.SymbolConfiguration(pointSize: 11.5, weight: .bold)
            btn.setImage(UIImage(systemName: "plus.circle.fill", withConfiguration: plusConfig), for: .normal)
            btn.setTitle(" IPA", for: .normal)
            btn.isUserInteractionEnabled = true
        }
    }
    
    @objc func handleHeroSideloadButtonTap(_ sender: UIButton) {
        animateButtonBounce(sender)
        let barButton = self.navigationItem.leftBarButtonItem ?? UIBarButtonItem()
        self.sideloadApp(barButton)
    }
    
    @objc func openSystemDiagnostic(_ sender: UIButton) {
        animateButtonBounce(sender)
        let diagnosticVC = SystemDiagnosticViewController()
        if let nav = self.navigationController {
            nav.pushViewController(diagnosticVC, animated: true)
        } else {
            let nav = UINavigationController(rootViewController: diagnosticVC)
            nav.modalPresentationStyle = .pageSheet
            self.present(nav, animated: true)
        }
    }
    
    @objc func handleHeroLiveContainerTap(_ sender: UIButton) {
        animateButtonBounce(sender)
        
        let escapeSelector = NSSelectorFromString("escapeButtonTapped:")
        if self.responds(to: escapeSelector) {
            _ = self.perform(escapeSelector, with: sender)
            return
        }
        
        if let leftItems = self.navigationItem.leftBarButtonItems {
            for item in leftItems where item.action == escapeSelector {
                if let target = item.target as? NSObject, target.responds(to: escapeSelector) {
                    _ = target.perform(escapeSelector, with: item)
                    return
                }
            }
        }
        
        if let lcSharedUtilsClass = NSClassFromString("LCSharedUtils") as? NSObject.Type {
            let launchSelector = NSSelectorFromString("launchToGuestAppWithClassicMode:")
            if lcSharedUtilsClass.responds(to: launchSelector) {
                typealias LaunchFunc = @convention(c) (AnyClass, Selector, Int) -> Void
                let imp = lcSharedUtilsClass.method(for: launchSelector)
                let launch = unsafeBitCast(imp, to: LaunchFunc.self)
                launch(lcSharedUtilsClass, launchSelector, 0)
                return
            }
        }
        
        if let lcURL = URL(string: "livecontainer://") {
            UIApplication.shared.open(lcURL, options: [:]) { [weak self] success in
                if !success, let self = self {
                    ToastView(text: "Không tìm thấy LiveContainer", detailText: "Bản cài đặt này chưa được gộp hoặc chưa cài đặt LiveContainer.").show(in: self)
                }
            }
        }
    }
    
    func animateButtonBounce(_ sender: UIView) {
        UIView.animate(withDuration: 0.12, animations: {
            sender.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)
        }) { _ in
            UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.5, initialSpringVelocity: 0.5, options: .curveEaseOut) {
                sender.transform = .identity
            }
        }
    }
    
    private static let staticTranslationMap: [String: String] = [
        "Expires in": "Hết hạn sau",
        "Expired": "Đã hết hạn",
        "EXPIRED": "ĐÃ HẾT HẠN",
        "Revoked": "Đã thu hồi",
        "REVOKED": "ĐÃ THU HỒI",
        "ACTIVATE": "KÍCH HOẠT",
        "Activate": "Kích hoạt",
        "UPDATE": "CẬP NHẬT",
        "Update": "Cập nhật",
        "OPEN": "MỞ",
        "Open": "Mở",
        "MORE": "THÊM",
        "More": "Xem thêm",
        "LESS": "THU GỌN",
        "Less": "Thu gọn",
        "View App IDs": "Xem danh sách App ID"
    ]
    
    func translateDynamicAppText(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return text }
        
        if let mapped = Self.staticTranslationMap[trimmed] {
            return mapped
        }
        
        var result = trimmed
        result = result.replacingOccurrences(of: "DAYS", with: "NGÀY")
        result = result.replacingOccurrences(of: "DAY", with: "NGÀY")
        result = result.replacingOccurrences(of: "days", with: "ngày")
        result = result.replacingOccurrences(of: "day", with: "ngày")
        result = result.replacingOccurrences(of: "HRS", with: "GIỜ")
        result = result.replacingOccurrences(of: "HR", with: "GIỜ")
        result = result.replacingOccurrences(of: "hours", with: "giờ")
        result = result.replacingOccurrences(of: "hour", with: "giờ")
        result = result.replacingOccurrences(of: "MINS", with: "PHÚT")
        result = result.replacingOccurrences(of: "MIN", with: "PHÚT")
        result = result.replacingOccurrences(of: "minutes", with: "phút")
        result = result.replacingOccurrences(of: "minute", with: "phút")
        return result
    }
    
    func stylePillButton(_ pillButton: PillButton) {
        let titleText = (pillButton.title(for: .normal) ?? "").uppercased()
        let isWarning = titleText.contains("HẾT HẠN") || titleText.contains("THU HỒI") || titleText.contains("EXPIRED") || titleText.contains("REVOKED")
        let bgColor = isWarning ? CSSTheme.red : CSSTheme.pillSolidBlue
        
        pillButton.backgroundColor = bgColor
        pillButton.tintColor = bgColor
        pillButton.layer.backgroundColor = CSSTheme.cg(bgColor, for: pillButton.traitCollection)
        pillButton.layer.borderWidth = 0.0
        
        self.attachLiquidPillSheen(to: pillButton)
        
        pillButton.setTitleColor(CSSTheme.pureWhite, for: .normal)
        pillButton.setTitleColor(CSSTheme.pureWhite.withAlphaComponent(0.85), for: .highlighted)
        pillButton.setTitleColor(CSSTheme.pureWhite, for: .selected)
        pillButton.setTitleColor(CSSTheme.pureWhite.withAlphaComponent(0.75), for: .disabled)
        
        pillButton.titleLabel?.textColor = CSSTheme.pureWhite
        pillButton.titleLabel?.font = UIFont.systemFont(ofSize: 12.5, weight: .bold)
        pillButton.activityIndicatorView.color = CSSTheme.pureWhite
        
        for subview in pillButton.subviews {
            if let label = subview as? UILabel {
                label.textColor = CSSTheme.pureWhite
            }
        }
    }
    
    private static let upperAlphanumericSet = CharacterSet.uppercaseLetters.union(.decimalDigits)
    
    func cleanSignedBundleID(from rawSignedBundleID: String) -> String {
        let trimmed = rawSignedBundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return trimmed }
        
        if let cached = self.cachedCleanBundleIDs[trimmed] {
            return cached
        }
        
        let lowerTrimmed = trimmed.lowercased()
        
        // Sử dụng danh sách teamIdentifiers đã được cache trên bộ nhớ, KHÔNG gọi CoreData ở đây
        for teamID in self.cachedTeamIdentifiers where !teamID.isEmpty {
            let suffix = "." + teamID.lowercased()
            if lowerTrimmed.hasSuffix(suffix) {
                let cleaned = String(trimmed.dropLast(suffix.count))
                self.cachedCleanBundleIDs[trimmed] = cleaned
                return cleaned
            }
        }
        
        let parts = trimmed.components(separatedBy: ".")
        if parts.count > 2, let lastComponent = parts.last, lastComponent.count == 10 {
            let isUpperAlphanumeric = lastComponent.unicodeScalars.allSatisfy { Self.upperAlphanumericSet.contains($0) }
            let hasDigit = lastComponent.unicodeScalars.contains { CharacterSet.decimalDigits.contains($0) }
            if isUpperAlphanumeric && hasDigit {
                let cleaned = parts.dropLast().joined(separator: ".")
                self.cachedCleanBundleIDs[trimmed] = cleaned
                return cleaned
            }
        }
        
        self.cachedCleanBundleIDs[trimmed] = trimmed
        return trimmed
    }
    
    func cleanSignedBundleID(for installedApp: InstalledApp) -> String {
        let signedID = installedApp.resignedBundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        if !signedID.isEmpty {
            return cleanSignedBundleID(from: signedID)
        }
        return cleanSignedBundleID(from: installedApp.bundleIdentifier)
    }
    
    func applyAppSubtitleWithBundleID(on banner: AppBannerView, bundleID: String, primarySubtitle: String? = nil) {
        let displayBundleID = cleanSignedBundleID(from: bundleID)
        guard !displayBundleID.isEmpty else { return }
        
        let rawFirstLine: String
        if let primarySubtitle = primarySubtitle {
            rawFirstLine = primarySubtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            let existing = (banner.subtitleLabel.text ?? "")
                .components(separatedBy: .newlines)
                .first?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            rawFirstLine = existing
        }
        
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = 1.5
        paragraphStyle.lineBreakMode = .byTruncatingMiddle
        
        let attributed = NSMutableAttributedString()
        
        if !rawFirstLine.isEmpty && rawFirstLine.caseInsensitiveCompare(displayBundleID) != .orderedSame {
            attributed.append(NSAttributedString(string: rawFirstLine, attributes: [
                .font: UIFont.systemFont(ofSize: 12.0, weight: .medium),
                .foregroundColor: CSSTheme.textSecondary,
                .paragraphStyle: paragraphStyle
            ]))
            attributed.append(NSAttributedString(string: "\n", attributes: [
                .font: UIFont.systemFont(ofSize: 10.0)
            ]))
        }
        
        let bundleFont: UIFont
        if #available(iOS 13.0, *) {
            bundleFont = UIFont.monospacedSystemFont(ofSize: 11.0, weight: .semibold)
        } else {
            bundleFont = UIFont.systemFont(ofSize: 11.0, weight: .semibold)
        }
        
        attributed.append(NSAttributedString(string: displayBundleID, attributes: [
            .font: bundleFont,
            .foregroundColor: CSSTheme.blue.withAlphaComponent(0.88),
            .paragraphStyle: paragraphStyle
        ]))
        
        banner.subtitleLabel.numberOfLines = 2
        banner.subtitleLabel.adjustsFontSizeToFitWidth = true
        banner.subtitleLabel.minimumScaleFactor = 0.78
        banner.subtitleLabel.lineBreakMode = .byTruncatingMiddle
        banner.subtitleLabel.attributedText = attributed
    }
    
    func applyWhiteCardAndBlackTextOnce(in rootView: UIView, preservingSubtitleLabel: UILabel? = nil) {
        if (objc_getAssociatedObject(rootView, &hasAppliedStaticWhiteCardThemeKey) as? Bool) == true {
            return
        }
        applyWhiteCardAndBlackText(in: rootView, preservingSubtitleLabel: preservingSubtitleLabel)
        objc_setAssociatedObject(rootView, &hasAppliedStaticWhiteCardThemeKey, true, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }
    
    func applyWhiteCardAndBlackText(in rootView: UIView, preservingSubtitleLabel: UILabel? = nil) {
        for subview in rootView.subviews {
            if subview is LiquidGlassBackdropView || subview is LiquidPillSheenView {
                continue
            }
            
            if let effectView = subview as? UIVisualEffectView {
                effectView.effect = nil
                effectView.backgroundColor = .clear
                effectView.contentView.backgroundColor = .clear
                effectView.isHidden = true
                effectView.alpha = 0
                continue
            }
            
            if let pillButton = subview as? PillButton {
                stylePillButton(pillButton)
                continue
            }
            
            if let button = subview as? UIButton {
                button.tintColor = CSSTheme.blue
                button.setTitleColor(CSSTheme.blue, for: .normal)
                button.setTitleColor(CSSTheme.blue.withAlphaComponent(0.7), for: .highlighted)
                button.setTitleColor(CSSTheme.blue, for: .selected)
                button.titleLabel?.textColor = CSSTheme.blue
                button.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .bold)
                continue
            }
            
            if !(subview is UIControl) && !(subview is UIImageView) && !(subview is UILabel) && !(subview is UITextView) && !(subview is UIStackView) {
                if subview.backgroundColor != nil && subview.backgroundColor != .clear {
                    subview.backgroundColor = .clear
                }
            }
            
            if let label = subview as? UILabel {
                if label !== preservingSubtitleLabel {
                    label.textColor = CSSTheme.textPrimary
                }
            } else if let textView = subview as? UITextView {
                textView.textColor = CSSTheme.textSecondary
                textView.backgroundColor = .clear
            }
            
            applyWhiteCardAndBlackText(in: subview, preservingSubtitleLabel: preservingSubtitleLabel)
        }
    }
    
    func styleAppCardCell(_ cell: UICollectionViewCell) {
        let isAlreadyStaticStyled = (objc_getAssociatedObject(cell, &hasAppliedStaticWhiteCardThemeKey) as? Bool) == true
        let traits = cell.traitCollection
        let isDark = traits.userInterfaceStyle == .dark
        
        if !isAlreadyStaticStyled {
            cell.backgroundColor = .clear
            cell.contentView.backgroundColor = .clear
            cell.backgroundView = nil
            cell.selectedBackgroundView = nil
            
            cell.layer.masksToBounds = false
            cell.layer.shadowOffset = CGSize(width: 0, height: 8)
            cell.layer.shadowRadius = 16
        }
        
        cell.layer.shadowColor = CSSTheme.cg(CSSTheme.cardShadow, for: traits)
        cell.layer.shadowOpacity = isDark ? 0.44 : 0.11
        
        if let appCell = cell as? InstalledAppCollectionViewCell {
            let banner = appCell.bannerView!
            if !isAlreadyStaticStyled {
                applyWhiteCardAndBlackTextOnce(in: banner, preservingSubtitleLabel: banner.subtitleLabel)
                
                banner.backgroundColor = .clear
                banner.tintColor = CSSTheme.blue
                banner.layer.cornerRadius = CSSTheme.cornerRadius
                banner.layer.cornerCurve = .continuous
                banner.layer.masksToBounds = true
                banner.layer.borderWidth = 0.0
                
                self.attachLiquidGlass(to: banner, style: .card, cornerRadius: CSSTheme.cornerRadius, capsule: false, tag: 9980)
                
                banner.titleLabel.textColor = CSSTheme.textPrimary
                banner.titleLabel.font = UIFont.systemFont(ofSize: 15.5, weight: .bold)
                banner.buttonLabel.textColor = CSSTheme.textSecondary
                banner.buttonLabel.font = UIFont.systemFont(ofSize: 10.2, weight: .semibold)
                
                banner.iconImageView.backgroundColor = CSSTheme.light
                banner.iconImageView.layer.cornerRadius = 14.5
                banner.iconImageView.layer.cornerCurve = .continuous
                banner.iconImageView.layer.masksToBounds = true
                banner.iconImageView.layer.borderWidth = 1.0
                
                objc_setAssociatedObject(cell, &hasAppliedStaticWhiteCardThemeKey, true, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            }
            
            (banner.viewWithTag(9980) as? LiquidGlassBackdropView)?.refreshColors(for: traits)
            banner.iconImageView.layer.borderColor = CSSTheme.cg(CSSTheme.iconGlassBorder, for: traits)
            
            if let btnTitle = banner.button.title(for: .normal) {
                let translated = translateDynamicAppText(btnTitle)
                if translated != btnTitle {
                    banner.button.setTitle(translated, for: .normal)
                }
            }
            stylePillButton(banner.button)
            
            if (appCell.bundleIdentifier ?? "").isEmpty {
                banner.subtitleLabel.textColor = CSSTheme.textSecondary
                banner.subtitleLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .medium)
            }
            
        } else if let updateCell = cell as? UpdateCollectionViewCell {
            let banner = updateCell.bannerView!
            if !isAlreadyStaticStyled {
                applyWhiteCardAndBlackTextOnce(in: updateCell.contentView, preservingSubtitleLabel: banner.subtitleLabel)
                
                updateCell.contentView.backgroundColor = .clear
                updateCell.contentView.layer.cornerRadius = CSSTheme.cornerRadius
                updateCell.contentView.layer.cornerCurve = .continuous
                updateCell.contentView.layer.masksToBounds = true
                updateCell.contentView.layer.borderWidth = 0.0
                
                banner.backgroundColor = .clear
                banner.tintColor = CSSTheme.blue
                banner.layer.cornerRadius = CSSTheme.cornerRadius
                banner.layer.cornerCurve = .continuous
                banner.layer.masksToBounds = true
                banner.layer.borderWidth = 0.0
                
                self.attachLiquidGlass(to: updateCell.contentView, style: .card, cornerRadius: CSSTheme.cornerRadius, capsule: false, tag: 9980)
                
                banner.titleLabel.textColor = CSSTheme.textPrimary
                banner.titleLabel.font = UIFont.systemFont(ofSize: 15.5, weight: .bold)
                
                banner.iconImageView.backgroundColor = CSSTheme.light
                banner.iconImageView.layer.cornerRadius = 14.5
                banner.iconImageView.layer.cornerCurve = .continuous
                banner.iconImageView.layer.masksToBounds = true
                banner.iconImageView.layer.borderWidth = 1.0
                
                updateCell.versionDescriptionTextView.toggleButton.setTitleColor(CSSTheme.blue, for: .normal)
                
                objc_setAssociatedObject(cell, &hasAppliedStaticWhiteCardThemeKey, true, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            }
            
            (updateCell.contentView.viewWithTag(9980) as? LiquidGlassBackdropView)?.refreshColors(for: traits)
            banner.iconImageView.layer.borderColor = CSSTheme.cg(CSSTheme.iconGlassBorder, for: traits)
            
            for subview in updateCell.versionDescriptionTextView.subviews {
                if let innerTextView = subview as? UITextView {
                    innerTextView.textColor = CSSTheme.textSecondary
                    innerTextView.backgroundColor = .clear
                }
            }
            
            if let btnTitle = banner.button.title(for: .normal) {
                let translated = translateDynamicAppText(btnTitle)
                if translated != btnTitle {
                    banner.button.setTitle(translated, for: .normal)
                }
            }
            if let toggleTitle = updateCell.versionDescriptionTextView.toggleButton.title(for: .normal) {
                let translated = translateDynamicAppText(toggleTitle)
                if translated != toggleTitle {
                    updateCell.versionDescriptionTextView.toggleButton.setTitle(translated, for: .normal)
                }
            }
            stylePillButton(banner.button)
            
            if (updateCell.bundleIdentifier ?? "").isEmpty {
                banner.subtitleLabel.textColor = CSSTheme.textSecondary
                banner.subtitleLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .medium)
            }
        }
    }
    
    func styleSectionHeader(_ headerView: InstalledAppsCollectionHeaderView, showDoctorShortcut: Bool = false) {
        let traits = headerView.traitCollection
        let isDark = traits.userInterfaceStyle == .dark
        
        headerView.textLabel.textColor = CSSTheme.sectionTitle
        headerView.textLabel.font = UIFont.systemFont(ofSize: 15.0, weight: .heavy)
        headerView.textLabel.adjustsFontSizeToFitWidth = true
        headerView.textLabel.minimumScaleFactor = 0.8
        
        let underlineTag = 9991
        if let existingUnderline = headerView.viewWithTag(underlineTag) as? LiquidAccentBarView {
            existingUnderline.refreshColors(for: traits)
        } else {
            headerView.viewWithTag(underlineTag)?.removeFromSuperview()
            let underline = LiquidAccentBarView()
            underline.tag = underlineTag
            underline.translatesAutoresizingMaskIntoConstraints = false
            headerView.addSubview(underline)
            
            NSLayoutConstraint.activate([
                underline.leadingAnchor.constraint(equalTo: headerView.textLabel.leadingAnchor),
                underline.topAnchor.constraint(equalTo: headerView.textLabel.bottomAnchor, constant: 3),
                underline.widthAnchor.constraint(equalToConstant: 36),
                underline.heightAnchor.constraint(equalToConstant: 3)
            ])
        }
        
        let doctorHeaderTag = 9995
        if showDoctorShortcut {
            let docBtn: UIButton
            if let existing = headerView.viewWithTag(doctorHeaderTag) as? UIButton {
                docBtn = existing
            } else {
                let newBtn = UIButton(type: .system)
                newBtn.tag = doctorHeaderTag
                newBtn.translatesAutoresizingMaskIntoConstraints = false
                let iconCfg = UIImage.SymbolConfiguration(pointSize: 11.5, weight: .bold)
                newBtn.setImage(UIImage(systemName: "stethoscope", withConfiguration: iconCfg), for: .normal)
                newBtn.setTitle(" Bác Sĩ", for: .normal)
                newBtn.tintColor = CSSTheme.purple
                newBtn.setTitleColor(CSSTheme.purple, for: .normal)
                newBtn.titleLabel?.font = UIFont.systemFont(ofSize: 12.0, weight: .bold)
                newBtn.contentEdgeInsets = UIEdgeInsets(top: 0, left: 10, bottom: 0, right: 11)
                newBtn.backgroundColor = .clear
                newBtn.clipsToBounds = false
                newBtn.layer.cornerRadius = 13.5
                newBtn.layer.borderWidth = 0.0
                newBtn.layer.shadowOffset = CGSize(width: 0, height: 3)
                newBtn.layer.shadowRadius = 8
                newBtn.addTarget(self, action: #selector(openSystemDiagnostic(_:)), for: .touchUpInside)
                headerView.addSubview(newBtn)
                
                NSLayoutConstraint.activate([
                    newBtn.trailingAnchor.constraint(equalTo: headerView.button.leadingAnchor, constant: -8),
                    newBtn.centerYAnchor.constraint(equalTo: headerView.button.centerYAnchor),
                    newBtn.heightAnchor.constraint(equalTo: headerView.button.heightAnchor),
                    newBtn.leadingAnchor.constraint(greaterThanOrEqualTo: headerView.textLabel.trailingAnchor, constant: 8)
                ])
                docBtn = newBtn
            }
            docBtn.layer.shadowColor = CSSTheme.cg(CSSTheme.cardShadow, for: traits)
            docBtn.layer.shadowOpacity = isDark ? 0.36 : 0.10
            self.attachLiquidGlass(to: docBtn, style: .purplePill, cornerRadius: 13.5, capsule: true)
        } else {
            headerView.viewWithTag(doctorHeaderTag)?.removeFromSuperview()
        }
    }
    
    func styleCompactAppIDsFooter(_ footerView: InstalledAppsCollectionFooterView) {
        let traits = footerView.traitCollection
        let isDark = traits.userInterfaceStyle == .dark
        
        footerView.isHidden = false
        footerView.textLabel.textColor = CSSTheme.textSecondary
        footerView.textLabel.font = UIFont.systemFont(ofSize: 12.0, weight: .semibold)
        
        guard let btn = footerView.button else { return }
        btn.isHidden = false
        btn.tintColor = CSSTheme.blue
        btn.clipsToBounds = false
        btn.layer.shadowColor = CSSTheme.cg(CSSTheme.cardShadow, for: traits)
        btn.layer.shadowOffset = CGSize(width: 0, height: 4)
        btn.layer.shadowRadius = 10
        btn.layer.shadowOpacity = isDark ? 0.38 : 0.12
        
        let vietnameseTitle = "Xem danh sách App ID"
        if #available(iOS 15.0, *), var config = btn.configuration {
            var attrTitle = AttributedString(vietnameseTitle)
            attrTitle.font = UIFont.systemFont(ofSize: 11.8, weight: .bold)
            attrTitle.foregroundColor = CSSTheme.blue
            config.attributedTitle = attrTitle
            config.contentInsets = NSDirectionalEdgeInsets(top: 5, leading: 14, bottom: 5, trailing: 14)
            config.background.backgroundColor = .clear
            config.background.strokeColor = .clear
            config.background.strokeWidth = 0.0
            config.background.cornerRadius = 14
            btn.configuration = config
        } else {
            btn.setTitle(vietnameseTitle, for: .normal)
            btn.setTitleColor(CSSTheme.blue, for: .normal)
            btn.titleLabel?.font = UIFont.systemFont(ofSize: 11.8, weight: .bold)
            btn.contentEdgeInsets = UIEdgeInsets(top: 5, left: 14, bottom: 5, right: 14)
            btn.backgroundColor = .clear
            btn.layer.cornerRadius = 14
            btn.layer.borderWidth = 0.0
        }
        
        self.attachLiquidGlass(to: btn, style: .footerPill, cornerRadius: 14, capsule: true)
        
        let compactTag = 9992
        if btn.viewWithTag(compactTag) == nil {
            let marker = UIView(frame: .zero)
            marker.tag = compactTag
            marker.isHidden = true
            btn.addSubview(marker)
            
            for constraint in footerView.constraints {
                if (constraint.firstItem as? UIView) === btn || (constraint.secondItem as? UIView) === btn {
                    if constraint.firstAttribute == .leading || constraint.firstAttribute == .trailing || constraint.firstAttribute == .width {
                        constraint.priority = UILayoutPriority(250)
                    }
                }
            }
            for constraint in btn.constraints where constraint.firstAttribute == .height || constraint.firstAttribute == .width {
                constraint.priority = UILayoutPriority(250)
            }
            
            btn.translatesAutoresizingMaskIntoConstraints = false
            let centerX = btn.centerXAnchor.constraint(equalTo: footerView.centerXAnchor)
            centerX.priority = .required
            let heightConstraint = btn.heightAnchor.constraint(equalToConstant: 28)
            heightConstraint.priority = .required
            NSLayoutConstraint.activate([centerX, heightConstraint])
        }
    }
    
    func refreshAppearanceForCurrentTraitCollection() {
        #if !os(tvOS)
        self.setNeedsStatusBarAppearanceUpdate()
        #endif
        
        (self.collectionView.backgroundView as? MyAppsGradientBackgroundView)?.refreshGradient(for: self.traitCollection)
        self.refreshHeroBannerColors()
        
        if let nav = self.navigationController, let btn = self.floatingBackButton {
            let isDark = nav.traitCollection.userInterfaceStyle == .dark
            btn.layer.shadowColor = CSSTheme.cg(CSSTheme.cardShadow, for: nav.traitCollection)
            btn.layer.shadowOpacity = isDark ? 0.44 : 0.16
            (btn.viewWithTag(9981) as? LiquidGlassBackdropView)?.refreshColors(for: nav.traitCollection)
        }
        
        for cell in self.collectionView.visibleCells {
            self.styleAppCardCell(cell)
        }
        
        for header in self.collectionView.visibleSupplementaryViews(ofKind: UICollectionView.elementKindSectionHeader) {
            if let updatesHeader = header as? UpdatesCollectionHeaderView {
                let isDark = updatesHeader.traitCollection.userInterfaceStyle == .dark
                updatesHeader.button.layer.shadowColor = CSSTheme.cg(CSSTheme.cardShadow, for: updatesHeader.traitCollection)
                updatesHeader.button.layer.shadowOpacity = isDark ? 0.36 : 0.10
                (updatesHeader.button.viewWithTag(9981) as? LiquidGlassBackdropView)?.refreshColors(for: updatesHeader.traitCollection)
            } else if let appsHeader = header as? InstalledAppsCollectionHeaderView {
                let isDark = appsHeader.traitCollection.userInterfaceStyle == .dark
                (appsHeader.viewWithTag(9991) as? LiquidAccentBarView)?.refreshColors(for: appsHeader.traitCollection)
                if let btnGlass = appsHeader.button.viewWithTag(9981) as? LiquidGlassBackdropView {
                    appsHeader.button.layer.shadowColor = CSSTheme.cg(CSSTheme.cardShadow, for: appsHeader.traitCollection)
                    appsHeader.button.layer.shadowOpacity = isDark ? 0.36 : 0.10
                    btnGlass.refreshColors(for: appsHeader.traitCollection)
                }
                if let docBtn = appsHeader.viewWithTag(9995) {
                    docBtn.layer.shadowColor = CSSTheme.cg(CSSTheme.cardShadow, for: appsHeader.traitCollection)
                    docBtn.layer.shadowOpacity = isDark ? 0.36 : 0.10
                    (docBtn.viewWithTag(9981) as? LiquidGlassBackdropView)?.refreshColors(for: appsHeader.traitCollection)
                }
            }
        }
        
        for footer in self.collectionView.visibleSupplementaryViews(ofKind: UICollectionView.elementKindSectionFooter) {
            if let appsFooter = footer as? InstalledAppsCollectionFooterView {
                self.styleCompactAppIDsFooter(appsFooter)
            }
        }
    }
}

private extension MyAppsViewController
{
    func makeDataSource() -> CompositeCollectionViewPrefetchingDataSource<InstalledApp, UIImage>
    {
        let dataSource = CompositeCollectionViewPrefetchingDataSource<InstalledApp, UIImage>(dataSources: [self.noUpdatesDataSource, self.updatesDataSource, self.activeAppsDataSource, self.inactiveAppsDataSource])
        dataSource.proxy = self
        return dataSource
    }
    
    func makeNoUpdatesDataSource() -> DynamicCollectionViewDataSource<InstalledApp>
    {
        let dynamicDataSource = DynamicCollectionViewDataSource<InstalledApp>()
        dynamicDataSource.numberOfSectionsHandler = { 1 }
        dynamicDataSource.numberOfItemsHandler = { _ in 0 }
        dynamicDataSource.cellIdentifierHandler = { _ in "NoUpdatesCell" }
        dynamicDataSource.dynamicCellConfigurationHandler = { _, _ in }
        return dynamicDataSource
    }
    
    func makeUpdatesDataSource() -> FetchedResultsCollectionViewPrefetchingDataSource<InstalledApp, UIImage>
    {
        let fetchRequest = InstalledApp.supportedUpdatesFetchRequest()
        fetchRequest.sortDescriptors = [NSSortDescriptor(keyPath: \InstalledApp.storeApp?.latestSupportedVersion?.date, ascending: false),
                                        NSSortDescriptor(keyPath: \InstalledApp.name, ascending: true)]
        fetchRequest.returnsObjectsAsFaults = false
        
        let dataSource = FetchedResultsCollectionViewPrefetchingDataSource<InstalledApp, UIImage>(fetchRequest: fetchRequest, managedObjectContext: DatabaseManager.shared.viewContext)
        dataSource.liveFetchLimit = maximumCollapsedUpdatesCount
        dataSource.cellIdentifierHandler = { _ in "UpdateCell" }
        dataSource.cellConfigurationHandler = { [weak self] (cell, installedApp, indexPath) in
            guard let self = self else { return }
            guard let app = installedApp.storeApp, let latestSupportedVersion = app.latestSupportedVersion else { return }
            
            let cell = cell as! UpdateCollectionViewCell
            cell.layoutMargins.left = self.view.layoutMargins.left
            cell.layoutMargins.right = self.view.layoutMargins.right
            
            cell.tintColor = CSSTheme.blue
            cell.versionDescriptionTextView.maximumNumberOfLines = 3
            cell.versionDescriptionTextView.text = latestSupportedVersion.localizedDescription ?? "Không có mô tả chi tiết cho bản cập nhật này."
            
            let signedCleanID = self.cleanSignedBundleID(for: installedApp)
            if cell.bundleIdentifier != signedCleanID
            {
                cell.bundleIdentifier = signedCleanID
                cell.bannerView.iconImageView.image = nil
                cell.bannerView.iconImageView.isIndicatingActivity = true
            }
            
            cell.bannerView.button.isIndicatingActivity = false
            cell.bannerView.configure(for: app, action: .update)
            cell.bannerView.button.setTitle("CẬP NHẬT", for: .normal)
            
            var versionText = latestSupportedVersion.localizedVersion

            if app.bundleIdentifier == Bundle.Info.appbundleIdentifier,
               let version = SemanticVersion(latestSupportedVersion.version)
            {
                versionText = SemanticVersion(version.major, version.minor, version.patch, version.preRelease).description
            }
            
            let versionLine = String(format: "Phiên bản %@", versionText)
            self.applyAppSubtitleWithBundleID(on: cell.bannerView, bundleID: signedCleanID, primarySubtitle: versionLine)

            let appName: String
            
            if ReleaseTrackType.betaTracks.contains(latestSupportedVersion.channel)
            {
                appName = String(format: "%@ (Thử nghiệm)", app.name)
            }
            else
            {
                appName = app.name
            }
            
            let versionDate = Date().relativeDateString(since: latestSupportedVersion.date)
            cell.bannerView.accessibilityLabel = String(format: "Bản cập nhật %@ %@. Phát hành vào %@.", appName, latestSupportedVersion.localizedVersion, versionDate)
            
            cell.bannerView.button.removeTarget(self, action: nil, for: .primaryActionTriggered)
            cell.bannerView.button.addTarget(self, action: #selector(MyAppsViewController.updateApp(_:)), for: .primaryActionTriggered)
            cell.bannerView.button.accessibilityLabel = String(format: "Cập nhật %@", installedApp.name)
            
            if self.expandedAppUpdates.contains(app.bundleIdentifier)
            {
                cell.mode = .expanded
            }
            else
            {
                cell.mode = .collapsed
            }
            
            cell.versionDescriptionTextView.toggleButton.removeTarget(self, action: nil, for: .primaryActionTriggered)
            cell.versionDescriptionTextView.toggleButton.addTarget(self, action: #selector(MyAppsViewController.toggleUpdateCellMode(_:)), for: .primaryActionTriggered)

            self.styleAppCardCell(cell)
        }
        dataSource.prefetchHandler = { (installedApp, indexPath) in
            guard let iconURL = installedApp.storeApp?.iconURL else { return nil }
            return try await ImagePipeline.shared.image(for: iconURL)
        }
        dataSource.prefetchCompletionHandler = { (cell, image, indexPath, error) in
            let cell = cell as! UpdateCollectionViewCell
            cell.bannerView.iconImageView.isIndicatingActivity = false
            cell.bannerView.iconImageView.image = image
            
            if let error = error
            {
                debugLog("Error loading image: \(error)")
            }
        }
        
        return dataSource
    }
    
    func makeActiveAppsDataSource() -> FetchedResultsCollectionViewPrefetchingDataSource<InstalledApp, UIImage>
    {
        let fetchRequest = InstalledApp.activeAppsFetchRequest()
        fetchRequest.relationshipKeyPathsForPrefetching = [#keyPath(InstalledApp.storeApp)]
        fetchRequest.sortDescriptors = [NSSortDescriptor(keyPath: \InstalledApp.expirationDate, ascending: true),
                                        NSSortDescriptor(keyPath: \InstalledApp.refreshedDate, ascending: false),
                                        NSSortDescriptor(keyPath: \InstalledApp.name, ascending: true)]
        fetchRequest.returnsObjectsAsFaults = false
        
        let dataSource = FetchedResultsCollectionViewPrefetchingDataSource<InstalledApp, UIImage>(fetchRequest: fetchRequest, managedObjectContext: DatabaseManager.shared.viewContext)
        dataSource.cellIdentifierHandler = { _ in "AppCell" }
        dataSource.cellConfigurationHandler = { [weak self] (cell, installedApp, indexPath) in
            guard let self = self else { return }
            
            let cell = cell as! InstalledAppCollectionViewCell
            cell.layoutMargins.left = self.view.layoutMargins.left
            cell.layoutMargins.right = self.view.layoutMargins.right
            cell.tintColor = CSSTheme.blue
            
            cell.deactivateBadge?.isHidden = false
            
            if let dropIndexPath = self.dropDestinationIndexPath, dropIndexPath.section == Section.activeApps.rawValue && dropIndexPath.item == indexPath.item
            {
                cell.bannerView.alpha = 0.4
                
                cell.deactivateBadge?.alpha = 1.0
                cell.deactivateBadge?.transform = .identity
            }
            else
            {
                cell.bannerView.alpha = 1.0
                
                cell.deactivateBadge?.alpha = 0.0
                cell.deactivateBadge?.transform = CGAffineTransform.identity.scaledBy(x: 0.33, y: 0.33)
            }
            
            cell.bannerView.button.configure(for: installedApp)
            let rawButtonTitle = cell.bannerView.button.title(for: .normal) ?? ""
            let translatedButtonTitle = self.translateDynamicAppText(rawButtonTitle)
            cell.bannerView.button.isIndicatingActivity = false
            cell.bannerView.configure(for: installedApp, action: .custom(translatedButtonTitle))
            
            let signedCleanID = self.cleanSignedBundleID(for: installedApp)
            if cell.bundleIdentifier != signedCleanID
            {
                cell.bundleIdentifier = signedCleanID
                cell.bannerView.iconImageView.image = nil
                cell.bannerView.iconImageView.isIndicatingActivity = true
            }
            
            let defaultDeveloperSubtitle = cell.bannerView.subtitleLabel.text
            self.applyAppSubtitleWithBundleID(on: cell.bannerView, bundleID: signedCleanID, primarySubtitle: defaultDeveloperSubtitle)
            
            let currentDate = Date()
            let isExpired = currentDate > installedApp.expirationDate
            cell.bannerView.buttonLabel.isHidden = isExpired || installedApp.certificateStatus == .revoked
            cell.bannerView.buttonLabel.text = "Hết hạn sau"
            
            cell.bannerView.button.removeTarget(self, action: nil, for: .primaryActionTriggered)
            cell.bannerView.button.addTarget(self, action: #selector(MyAppsViewController.refreshApp(_:)), for: .primaryActionTriggered)
            
            cell.bannerView.button.accessibilityLabel = String(format: "Làm mới %@", installedApp.name)
            
            if let storeApp = installedApp.storeApp, storeApp.isPledgeRequired, !storeApp.isPledged
            {
                cell.bannerView.button.isEnabled = false
                cell.bannerView.button.alpha = 0.5
            }
            else
            {
                cell.bannerView.button.isEnabled = true
                cell.bannerView.button.alpha = 1.0
            }
            
            if let progress = AppManager.shared.refreshProgress(for: installedApp), progress.fractionCompleted < 1.0
            {
                cell.bannerView.button.progress = progress
            }
            else
            {
                cell.bannerView.button.progress = nil
            }
            
            self.styleAppCardCell(cell)
        }
        dataSource.prefetchHandler = { (item, indexPath) in
            return try await item.loadIcon()
        }
        dataSource.prefetchCompletionHandler = { (cell, image, indexPath, error) in
            let cell = cell as! InstalledAppCollectionViewCell
            cell.bannerView.iconImageView.image = image
            cell.bannerView.iconImageView.isIndicatingActivity = false
        }
        
        return dataSource
    }
    
    func makeInactiveAppsDataSource() -> FetchedResultsCollectionViewPrefetchingDataSource<InstalledApp, UIImage>
    {
        let fetchRequest = InstalledApp.fetchRequest() as NSFetchRequest<InstalledApp>
        fetchRequest.relationshipKeyPathsForPrefetching = [#keyPath(InstalledApp.storeApp)]
        fetchRequest.predicate = NSPredicate(format: "%K == NO", #keyPath(InstalledApp.isActive))
        fetchRequest.sortDescriptors = [NSSortDescriptor(keyPath: \InstalledApp.expirationDate, ascending: true),
                                        NSSortDescriptor(keyPath: \InstalledApp.refreshedDate, ascending: false),
                                        NSSortDescriptor(keyPath: \InstalledApp.name, ascending: true)]
        fetchRequest.returnsObjectsAsFaults = false
        
        let dataSource = FetchedResultsCollectionViewPrefetchingDataSource<InstalledApp, UIImage>(fetchRequest: fetchRequest, managedObjectContext: DatabaseManager.shared.viewContext)
        dataSource.cellIdentifierHandler = { _ in "AppCell" }
        dataSource.cellConfigurationHandler = { [weak self] (cell, installedApp, indexPath) in
            guard let self = self else { return }
            
            let cell = cell as! InstalledAppCollectionViewCell
            cell.layoutMargins.left = self.view.layoutMargins.left
            cell.layoutMargins.right = self.view.layoutMargins.right
            cell.tintColor = CSSTheme.blue
            
            let signedCleanID = self.cleanSignedBundleID(for: installedApp)
            if cell.bundleIdentifier != signedCleanID
            {
                cell.bundleIdentifier = signedCleanID
                cell.bannerView.iconImageView.image = nil
                cell.bannerView.iconImageView.isIndicatingActivity = true
            }
            cell.bannerView.buttonLabel.isHidden = true
            cell.bannerView.alpha = 1.0
            
            cell.deactivateBadge?.isHidden = true
            cell.deactivateBadge?.alpha = 0.0
            cell.deactivateBadge?.transform = CGAffineTransform.identity.scaledBy(x: 0.5, y: 0.5)
            
            cell.bannerView.button.isIndicatingActivity = false
            cell.bannerView.configure(for: installedApp, action: .custom("KÍCH HOẠT"))
            
            let defaultDeveloperSubtitle = cell.bannerView.subtitleLabel.text
            self.applyAppSubtitleWithBundleID(on: cell.bannerView, bundleID: signedCleanID, primarySubtitle: defaultDeveloperSubtitle)
            
            cell.bannerView.button.tintColor = CSSTheme.blue
            cell.bannerView.button.removeTarget(self, action: nil, for: .primaryActionTriggered)
            cell.bannerView.button.addTarget(self, action: #selector(MyAppsViewController.activateApp(_:)), for: .primaryActionTriggered)
            cell.bannerView.button.accessibilityLabel = String(format: "Kích hoạt %@", installedApp.name)
            
            if let storeApp = installedApp.storeApp, storeApp.isPledgeRequired, !storeApp.isPledged
            {
                cell.bannerView.button.isEnabled = false
                cell.bannerView.button.alpha = 0.5
            }
            else
            {
                cell.bannerView.button.isEnabled = true
                cell.bannerView.button.alpha = 1.0
            }
            
            if let progress = AppManager.shared.refreshProgress(for: installedApp), progress.fractionCompleted < 1.0
            {
                cell.bannerView.button.progress = progress
            }
            else
            {
                cell.bannerView.button.progress = nil
            }
            
            self.styleAppCardCell(cell)
        }
        dataSource.prefetchHandler = { (item, indexPath) in
            return try await item.loadIcon()
        }
        dataSource.prefetchCompletionHandler = { (cell, image, indexPath, error) in
            let cell = cell as! InstalledAppCollectionViewCell
            cell.bannerView.iconImageView.image = image
            cell.bannerView.iconImageView.isIndicatingActivity = false
        }
        
        return dataSource
    }
    
    func updateDataSource()
    {
        do
        {
            if self.updatesDataSource.fetchedResultsController.fetchedObjects == nil
            {
                try self.updatesDataSource.fetchedResultsController.performFetch()
            }
        }
        catch
        {
            debugLog("[SideStore] Failed to fetch updates: \(error)")
        }
    }
}

private extension MyAppsViewController
{
    func update()
    {
        self.updateUnsupportedUpdates()
        
        if self.updatesDataSource.itemCount > 0
        {
            self.navigationController?.tabBarItem.badgeValue = String(describing: self.updatesDataSource.itemCount)
            UIApplication.shared.applicationIconBadgeNumber = Int(self.updatesDataSource.itemCount)
        }
        else
        {
            self.navigationController?.tabBarItem.badgeValue = nil
            UIApplication.shared.applicationIconBadgeNumber = 0
        }
    }
    
    func updateUnsupportedUpdates()
    {
        let predicate = NSPredicate(format: "%K == YES AND %K != nil", #keyPath(InstalledApp.isActive), #keyPath(InstalledApp.storeApp))
        let activeSourceApps = InstalledApp.all(satisfying: predicate, in: DatabaseManager.shared.viewContext)
                    
        let unsupportedUpdates = activeSourceApps.compactMap { (installedApp) -> StoreApp? in
            guard let storeApp = installedApp.storeApp, let appVersion = storeApp.latestAvailableVersion, !appVersion.isSupported else { return nil }
            return storeApp
        }
        
        self.unsupportedUpdates = Set(unsupportedUpdates)
    }
    
    func fetchAppIDs(force: Bool = false)
    {
        guard !self.isFetchingAppIDs else { return }
        
        if !force, let lastFetch = self.lastAppIDsFetchDate, Date().timeIntervalSince(lastFetch) < self.appIDsFetchCooldown
        {
            return
        }
        
        self.isFetchingAppIDs = true
        
        AppManager.shared.syncAppIDs { [weak self] (result) in
            do
            {
                _ = try result.get()
                Task { @MainActor [weak self] in
                    guard let self = self else { return }
                    self.isFetchingAppIDs = false
                    self.lastAppIDsFetchDate = Date()
                    
                    if self.activeTeam == nil
                    {
                        self.activeTeam = try? await AuthManager.shared.getAuthenticatedTeam()
                    }
                    self.refreshCachedTeamIdentifiers()
                    self.collectionView.collectionViewLayout.invalidateLayout()
                    self.collectionView.reloadData()
                }
            }
            catch
            {
                Task { @MainActor [weak self] in
                    self?.isFetchingAppIDs = false
                }
                debugLog("Failed to fetch App IDs. \(error)")
            }
        }
    }
    
    @objc private func appIDsViewControllerDidDismiss(_ notification: Notification)
    {
        DispatchQueue.main.async {
            self.refreshCachedTeamIdentifiers()
            self.collectionView.collectionViewLayout.invalidateLayout()
            self.collectionView.reloadData()
            self.fetchAppIDs(force: true)
        }
    }
    
    func refresh(_ installedApps: [InstalledApp], completionHandler: @escaping ([String : Result<InstalledApp, Error>]) -> Void)
    {
        let group = AppManager.shared.refresh(installedApps, presentingViewController: self, group: self.isRefreshingAllApps ? self.refreshGroup : nil)
        group.completionHandler = { (results) in
            DispatchQueue.main.async {
                let failures = results.compactMapValues { (result) -> Error? in
                    switch result
                    {
                    case .failure(let error) where error is CancellationError: return nil
                    case .failure(let error): return error
                    case .success: return nil
                    }
                }
                
                guard !failures.isEmpty else { return }
                
                if let failure = failures.first, results.count == 1
                {
                    ToastView(error: failure.value).show(in: self)
                }
                else
                {
                    let localizedText: String
                    
                    if failures.count == 1
                    {
                        localizedText = "Không thể làm mới 1 ứng dụng."
                    }
                    else
                    {
                        localizedText = String(format: "Không thể làm mới %@ ứng dụng.", NSNumber(value: failures.count))
                    }
                    
                    let error = failures.first?.value as NSError?
                    let detailText = error?.localizedFailure ?? error?.localizedFailureReason ?? error?.localizedDescription
                    
                    let toastView = ToastView(text: localizedText, detailText: detailText, opensLog: true)
                    toastView.preferredDuration = 4.0
                    toastView.show(in: self)
                }
            }
            
            self.refreshGroup = nil
            completionHandler(results)
        }
        
        self.refreshGroup = group
        
        if self.isRefreshingAllApps
        {
            self.reconfigureVisibleCells()
        }
    }
}

private extension MyAppsViewController
{
    @IBAction func toggleAppUpdates(_ sender: UIButton)
    {
        let visibleCells = self.collectionView.visibleCells
        
        self.collectionView.performBatchUpdates({
            
            self.isUpdateSectionCollapsed.toggle()
            
            UIView.animate(withDuration: 0.3, animations: {
                if self.isUpdateSectionCollapsed
                {
                    self.updatesDataSource.liveFetchLimit = maximumCollapsedUpdatesCount
                    self.expandedAppUpdates.removeAll()
                    
                    for case let cell as UpdateCollectionViewCell in visibleCells
                    {
                        cell.mode = .collapsed
                    }
                    
                    self.cachedUpdateSizes.removeAll()
                    
                    sender.titleLabel?.transform = .identity
                }
                else
                {
                    self.updatesDataSource.liveFetchLimit = 0
                    
                    sender.titleLabel?.transform = CGAffineTransform.identity.rotated(by: .pi)
                }
            })
            
            self.collectionView.collectionViewLayout.invalidateLayout()
            
        }, completion: nil)
    }
    
    @IBAction func toggleUpdateCellMode(_ sender: UIButton)
    {
        let point = self.collectionView.convert(sender.center, from: sender.superview)
        guard let indexPath = self.collectionView.indexPathForItem(at: point) else { return }
        
        let installedApp = self.dataSource.item(at: indexPath)
        
        let cell = self.collectionView.cellForItem(at: indexPath) as? UpdateCollectionViewCell
        
        if self.expandedAppUpdates.contains(installedApp.bundleIdentifier)
        {
            self.expandedAppUpdates.remove(installedApp.bundleIdentifier)
            cell?.mode = .collapsed
        }
        else
        {
            self.expandedAppUpdates.insert(installedApp.bundleIdentifier)
            cell?.mode = .expanded
        }
        
        self.cachedUpdateSizes[installedApp.bundleIdentifier] = nil
        
        UIView.animate(withDuration: 0.25) {
            self.collectionView.performBatchUpdates({
                self.collectionView.collectionViewLayout.invalidateLayout()
            }, completion: nil)
        }
    }
    
    @IBAction func refreshApp(_ sender: UIButton)
    {
        let point = self.collectionView.convert(sender.center, from: sender.superview)
        guard let indexPath = self.collectionView.indexPathForItem(at: point) else { return }
        
        let installedApp = self.dataSource.item(at: indexPath)
        self.refresh(installedApp)
    }
    
    @IBAction func refreshAllApps(_ sender: UIBarButtonItem)
    {
        Task { @MainActor in
            let installedApps = InstalledApp.fetchAppsForRefreshingAll(in: DatabaseManager.shared.viewContext)
            guard !installedApps.isEmpty else {
                let error: Error
                
                if let altstoreApp = InstalledApp.fetchAltStore(in: DatabaseManager.shared.viewContext),
                   let storeApp = altstoreApp.storeApp, storeApp.isPledgeRequired && !storeApp.isPledged
                {
                    error = OperationError.pledgeInactive(appName: altstoreApp.name)
                }
                else
                {
                    error = OperationError.noInstalledApps
                }
                
                let toastView = ToastView(error: error)
                toastView.show(in: self)
                return
            }
            
            self.isRefreshingAllApps = true
            if let activeAppsHeader = self.collectionView.supplementaryView(forElementKind: UICollectionView.elementKindSectionHeader, at: IndexPath(item: 0, section: Section.activeApps.rawValue)) as? InstalledAppsCollectionHeaderView {
                activeAppsHeader.button.isIndicatingActivity = true
                activeAppsHeader.button.accessibilityLabel = "Đang làm mới"
            }
            self.reconfigureVisibleCells()
            
            self.refresh(installedApps) { (result) in
                DispatchQueue.main.async {
                    self.isRefreshingAllApps = false
                    if let activeAppsHeader = self.collectionView.supplementaryView(forElementKind: UICollectionView.elementKindSectionHeader, at: IndexPath(item: 0, section: Section.activeApps.rawValue)) as? InstalledAppsCollectionHeaderView {
                        activeAppsHeader.button.isIndicatingActivity = false
                        activeAppsHeader.button.accessibilityLabel = nil
                    }
                    self.reconfigureVisibleCells()
                }
            }
            
            #if !os(tvOS)
            let interaction = INInteraction.refreshAllApps()
            do {
                try await interaction.donate()
            } catch {
                debugLog("Donate intent failed \(interaction.intent). \(error)")
            }
            #endif
        }
    }
    
    @IBAction func updateApp(_ sender: UIButton)
    {
        let point = self.collectionView.convert(sender.center, from: sender.superview)
        guard let indexPath = self.collectionView.indexPathForItem(at: point) else { return }
        
        let installedApp = self.dataSource.item(at: indexPath)
        
        let previousProgress = AppManager.shared.installationProgress(for: installedApp)
        guard previousProgress == nil else {
            previousProgress?.cancel()
            return
        }
        
        let progress = AppManager.shared.update(installedApp, presentingViewController: self) { (result) in
            DispatchQueue.main.async {
                switch result
                {
                case .failure(let error) where error is CancellationError:
                    self.collectionView.reloadItems(at: [indexPath])
                    
                case .failure(let error):
                    ToastView(error: error, opensLog: true).show(in: self)
                    
                    self.collectionView.reloadItems(at: [indexPath])
                    
                case .success:
                    debugLog("Updated app: \(installedApp.bundleIdentifier)")
                }
                
                self.update()
            }
        }
        
        if let pillButton = sender as? PillButton
        {
            pillButton.progress = progress
            self.stylePillButton(pillButton)
        }
    }
    
    @IBAction func sideloadApp(_ sender: UIBarButtonItem)
    {
        InstallAppDialog.presentSourceSelection(
            from: self,
            barButtonItem: sender,
            onChooseFiles: { [weak self] in
                #if !os(tvOS)
                self?.presentDocumentPicker()
                #else
                self?.presentTVWebTransfer()
                #endif
            },
            onConfirm: { [weak self] url in
                self?.sideloadApp(at: url) { _ in }
            }
        )
    }
    
    #if !os(tvOS)
    private func presentDocumentPicker()
    {
        let supportedTypes = UTType.types(tag: "ipa", tagClass: .filenameExtension, conformingTo: nil)
        
        let documentPickerViewController = UIDocumentPickerViewController(forOpeningContentTypes: supportedTypes, asCopy: true)
        documentPickerViewController.delegate = self
        self.present(documentPickerViewController, animated: true, completion: nil)
    }
    #else
    private func presentTVWebTransfer()
    {
        TVWebFileTransferManager.shared.startImport(
            acceptedExtensions: ["ipa"],
            title: "Cài đặt tệp IPA",
            presentingVC: self
        ) { [weak self] fileURL in
            guard let fileURL = fileURL, let self else { return }
            InstallAppDialog.present(ipaURL: fileURL, from: self) { [weak self] in
                self?.sideloadApp(at: fileURL) { result in
                    debugLog("Sideloaded app at \(fileURL) with result: \(result)")
                }
            }
        }
    }
    #endif
    
    func sideloadApp(at url: URL, completion: @escaping (Result<Void, Error>) -> Void)
    {
        self.pendingImportURL = nil
        self.setSideloadingActivity(true)
        
        let group = AppManager.shared.install(.url(url), presentingViewController: self) { [weak self] result in
            Task { @MainActor in
                self?.setSideloadingActivity(false)
                self?.sideloadingProgressView.observedProgress = nil
                self?.sideloadingProgressView.setHidden(true, animated: true)
                
                switch result {
                case .success(let installedApp):
                    completion(.success(()))
                    installedApp.managedObjectContext?.perform {
                        debugLog("Successfully installed app: \(installedApp.bundleIdentifier)")
                    }
                    self?.fetchAppIDs(force: true)
                case .failure(let error):
                    if error is CancellationError {
                        completion(.failure(OperationError.cancelled))
                    } else {
                        if let self {
                            ToastView(error: error, opensLog: true).show(in: self)
                        }
                        completion(.failure(error))
                    }
                }
            }
        }
        
        self.sideloadingProgress = group.progress
        self.sideloadingProgressView.progress = 0
        self.sideloadingProgressView.isHidden = false
        self.sideloadingProgressView.observedProgress = group.progress
    }
    
    @IBAction func activateApp(_ sender: UIButton)
    {
        let point = self.collectionView.convert(sender.center, from: sender.superview)
        guard let indexPath = self.collectionView.indexPathForItem(at: point) else { return }
        
        let installedApp = self.dataSource.item(at: indexPath)
        self.activate(installedApp)
    }
    
    @IBAction func deactivateApp(_ sender: UIButton)
    {
        let point = self.collectionView.convert(sender.center, from: sender.superview)
        guard let indexPath = self.collectionView.indexPathForItem(at: point) else { return }
        
        let installedApp = self.dataSource.item(at: indexPath)
        self.deactivate(installedApp)
    }
    
    @objc func presentInactiveAppsAlert()
    {
        var message: String
        
        if UserDefaults.standard.activeAppLimitIncludesExtensions
        {
            message = "Tài khoản ID Apple miễn phí chỉ được phép kích hoạt tối đa 3 ứng dụng và tiện ích mở rộng (App Extensions) cùng lúc. Các ứng dụng không hoạt động sẽ không tính vào giới hạn này, nhưng bạn cần kích hoạt lại chúng khi muốn mở."
        }
        else
        {
            message = "Tài khoản ID Apple miễn phí chỉ được phép kích hoạt tối đa 3 ứng dụng cùng lúc. Các ứng dụng không hoạt động sẽ được tự động sao lưu dữ liệu và tạm gỡ khỏi màn hình chính để nhường chỗ, và sẽ được cài đặt lại nguyên vẹn dữ liệu khi bạn kích hoạt lại."
            
            if UserDefaults.standard.isAppLimitDisabled
            {
                message += "\n\n"
                message += "Nếu bạn đang bật tính năng mở khóa giới hạn 3 ứng dụng (MacDirtyCow / SparseRestore), bạn có thể kích hoạt tối đa lên đến 10 ứng dụng và tiện ích mở rộng."
            }
        }
                
        let alertController = UIAlertController(title: "Ứng dụng không hoạt động là gì?", message: message, preferredStyle: .alert)
        alertController.addAction(.ok)
        self.present(alertController, animated: true, completion: nil)
    }
    
    func updateCell(at indexPath: IndexPath)
    {
        guard let cell = collectionView.cellForItem(at: indexPath) as? InstalledAppCollectionViewCell else { return }
        
        let installedApp = self.dataSource.item(at: indexPath)
        self.dataSource.cellConfigurationHandler(cell, installedApp, indexPath)
        
        cell.bannerView.iconImageView.isIndicatingActivity = false
    }
    
    func reconfigureVisibleCells()
    {
        for indexPath in self.collectionView.indexPathsForVisibleItems
        {
            guard let section = Section(rawValue: indexPath.section) else { continue }
            switch section
            {
            case .activeApps, .inactiveApps:
                self.updateCell(at: indexPath)
            default:
                break
            }
        }
    }
    
    @objc func showHiddenUpdatesAlert(_ sender: UIButton)
    {
        guard !self.unsupportedUpdates.isEmpty else { return }
        
        let sortedHiddenUpdates = self.unsupportedUpdates.sorted(by: { $0.name.localizedStandardCompare($1.name) == .orderedAscending })
        
        let title = sortedHiddenUpdates.count == 1 ? "Có 1 bản cập nhật không tương thích" : String(format: "Có %@ bản cập nhật không tương thích", sortedHiddenUpdates.count as NSNumber)
        var message = String(format: "Các bản cập nhật dưới đây không hỗ trợ phiên bản iOS %@. Vui lòng cập nhật thiết bị lên phiên bản iOS phù hợp để cài đặt chúng.", ProcessInfo.processInfo.operatingSystemVersion.stringValue)
        message += "\n"
        
        for storeApp in sortedHiddenUpdates
        {
            var title = storeApp.name
            if let appVersion = storeApp.latestAvailableVersion
            {
                title += " " + appVersion.localizedVersion
                
                var osVersion: String? = nil
                if let minOSVersion = appVersion.minOSVersion, !ProcessInfo.processInfo.isOperatingSystemAtLeast(minOSVersion)
                {
                    osVersion = String(format: "Yêu cầu iOS %@ trở lên", minOSVersion.stringValue)
                }
                else if let maxOSVersion = appVersion.maxOSVersion, ProcessInfo.processInfo.operatingSystemVersion > maxOSVersion
                {
                    osVersion = String(format: "Yêu cầu iOS %@ trở xuống", maxOSVersion.stringValue)
                }
                
                if let osVersion
                {
                    title += " (" + osVersion + ")"
                }
            }
            
            message += "\n• " + title
        }
        
        let alertController = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alertController.addAction(.ok)
        
        self.present(alertController, animated: true)
    }
}

private extension MyAppsViewController
{
    func open(_ installedApp: InstalledApp)
    {
        UIApplication.shared.open(installedApp.openAppURL) { success in
            guard !success else { return }
            
            ToastView(error: OperationError.openAppFailed(name: installedApp.name), opensLog: true).show(in: self)
        }
    }
    
    func refresh(_ installedApp: InstalledApp)
    {
        Task { @MainActor in
            let previousProgress = AppManager.shared.refreshProgress(for: installedApp)
            guard previousProgress == nil else { return }
            
            self.refresh([installedApp]) { (results) in
                if results.values.contains(where: { $0.error != nil })
                {
                    DispatchQueue.main.async {
                        self.reconfigureVisibleCells()
                    }
                }
                
                debugLog("Finished refreshing with results: \(results.map { ($0, $1.error?.localizedDescription ?? "success") })")
            }
        }
    }
    
    func resign(_ installedApp: InstalledApp, alternateIconMode: AlternateIconMode = .preserve)
    {
        Task { @MainActor in
            let previousProgress = AppManager.shared.refreshProgress(for: installedApp)
            guard previousProgress == nil else { return }
            
            AppManager.shared.resign(installedApp, alternateIconMode: alternateIconMode, presentingViewController: self) { (result) in
                switch result
                {
                case .failure(let error) where error is CancellationError:
                    debugLog("Resign app cancelled by user.")
                    DispatchQueue.main.async {
                        self.reconfigureVisibleCells()
                    }
                case .failure(let error):
                    debugLog("Failed to resign app: \(error)")
                    DispatchQueue.main.async {
                        ToastView(error: error, opensLog: true).show(in: self)
                        self.reconfigureVisibleCells()
                    }
                case .success(let app):
                    debugLog("Successfully resigned app: \(app.name)")
                }
            }
        }
    }
    
    func reinstallFromCache(_ installedApp: InstalledApp)
    {
        InstallAppDialog.present(installedApp: installedApp, from: self) { [weak self] in
            guard let self else { return }
            Task { @MainActor in
                let previousProgress = AppManager.shared.installationProgress(for: installedApp)
                guard previousProgress == nil else {
                    previousProgress?.cancel()
                    return
                }
                
                AppManager.shared.reinstall(installedApp, presentingViewController: self) { [weak self] (result) in
                    Task { @MainActor in
                        switch result
                        {
                        case .failure(let error) where error is CancellationError:
                            debugLog("Reinstall from cache cancelled.")
                            self?.reconfigureVisibleCells()
                        case .failure(let error):
                            debugLog("Failed to reinstall from cache: \(error)")
                            if let self {
                                ToastView(error: error, opensLog: true).show(in: self)
                            }
                            self?.reconfigureVisibleCells()
                        case .success(let app):
                            debugLog("Successfully reinstalled app from cache: \(app.name)")
                            self?.reconfigureVisibleCells()
                        }
                    }
                }
                self.reconfigureVisibleCells()
            }
        }
    }
    
    func reinstallFromSource(_ storeApp: StoreApp)
    {
        InstallAppDialog.present(storeApp: storeApp, from: self) { [weak self] in
            guard let self else { return }
            Task { @MainActor in
                let previousProgress = AppManager.shared.installationProgress(for: storeApp)
                guard previousProgress == nil else {
                    previousProgress?.cancel()
                    return
                }
                
                _ = AppManager.shared.install(.app(storeApp), presentingViewController: self) { [weak self] (result) in
                    Task { @MainActor in
                        switch result
                        {
                        case .failure(let error) where error is CancellationError:
                            debugLog("Reinstall from source cancelled.")
                            self?.reconfigureVisibleCells()
                        case .failure(let error):
                            debugLog("Failed to reinstall from source: \(error)")
                            if let self {
                                ToastView(error: error, opensLog: true).show(in: self)
                            }
                            self?.reconfigureVisibleCells()
                        case .success(let app):
                            debugLog("Successfully reinstalled app from source: \(app.name)")
                            self?.reconfigureVisibleCells()
                        }
                    }
                }
                self.reconfigureVisibleCells()
            }
        }
    }
    
    func activate(_ installedApp: InstalledApp)
    {
        Task { @MainActor in
            func finish(_ result: Result<InstalledApp, Error>)
            {
                do
                {
                    let app = try result.get()
                    app.managedObjectContext?.perform {
                        app.isActive = true
                        try? app.managedObjectContext?.save()
                    }
                }
                catch is CancellationError
                {
                }
                catch
                {
                    debugLog("Failed to activate app: \(error)")
                    
                    DispatchQueue.main.async {
                        ToastView(error: error, opensLog: true).show(in: self)
                    }
                }
            }
                    
            if !UserDefaults.standard.isAppLimitDisabled && UserDefaults.standard.activeAppsLimit != nil
            {
                self.promptToDeactivateApp(for: installedApp) { result in
                    installedApp.managedObjectContext?.perform {
                        switch result
                        {
                        case .failure(let error):
                            finish(.failure(error))
                            
                        case .success:
                            AppManager.shared.activate(installedApp, presentingViewController: self, completionHandler: finish(_:))
                        }
                    }
                }
            }
            else
            {
                AppManager.shared.activate(installedApp, presentingViewController: self, completionHandler: finish(_:))
            }
        }
    }

    private func promptToDeactivateApp(for installedApp: InstalledApp, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let deactivationCandidates = AppManager.shared.appsToDeactivate(for: installedApp) else {
            return completion(.success(()))
        }

        let title: String
        let message: String

        if UserDefaults.standard.activeAppLimitIncludesExtensions {
            if installedApp.appExtensions.isEmpty {
                title = "Không thể kích hoạt quá 3 ứng dụng"
                message = "Tài khoản ID Apple miễn phí bị giới hạn tối đa 3 ứng dụng và tiện ích mở rộng hoạt động cùng lúc. Vui lòng chọn một ứng dụng bên dưới để tạm ngưng kích hoạt."
            } else {
                title = "Vượt quá giới hạn 3 ứng dụng & tiện ích"
                let extCount = installedApp.appExtensions.count
                message = String(format: "Tài khoản ID Apple miễn phí chỉ cho phép tối đa 3 ứng dụng và tiện ích mở rộng hoạt động, trong khi \"%@\" bao gồm thêm %@ tiện ích mở rộng. Vui lòng chọn ứng dụng để tạm ngưng kích hoạt.", installedApp.name, NSNumber(value: extCount))
            }
        } else {
            title = "Không thể kích hoạt quá 3 ứng dụng"
            message = "Tài khoản ID Apple miễn phí bị giới hạn tối đa 3 ứng dụng hoạt động cùng lúc. Vui lòng chọn một ứng dụng bên dưới để tạm ngưng kích hoạt."
        }

        let alertController = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alertController.addAction(UIAlertAction(title: "Hủy", style: .cancel) { _ in
            completion(.failure(OperationError.cancelled))
        })

        for activeApp in deactivationCandidates {
            alertController.addAction(UIAlertAction(title: activeApp.name, style: .default) { [weak self] _ in
                guard let self else { return }
                activeApp.isActive = false

                AppManager.shared.deactivate(activeApp, presentingViewController: self) { result in
                    switch result {
                    case .failure(let error):
                        activeApp.managedObjectContext?.perform {
                            activeApp.isActive = true
                            completion(.failure(error))
                        }
                    case .success:
                        self.promptToDeactivateApp(for: installedApp, completion: completion)
                    }
                }
            })
        }

        self.present(alertController, animated: true)
    }

    func deactivate(_ installedApp: InstalledApp, completionHandler: ((Result<InstalledApp, Error>) -> Void)? = nil)
    {
        guard installedApp.isActive else { return }
        
        Task { @MainActor in
            AppManager.shared.deactivate(installedApp, presentingViewController: self) { (result) in
                do
                {
                    let app = try result.get()
                    try? app.managedObjectContext?.save()
                    
                    debugLog("Finished deactivating app: \(app.bundleIdentifier)")
                }
                catch is CancellationError
                {
                }
                catch
                {
                    debugLog("Failed to deactivate app: \(error)")
                    
                    DispatchQueue.main.async {
                        ToastView(error: error, opensLog: true).show(in: self)
                    }
                }
                
                completionHandler?(result)
            }
        }
    }
    
    func deleteApp(_ installedApp: InstalledApp, completionHandler: ((Result<InstalledApp, Error>) -> Void)? = nil)
    {
        guard installedApp.isActive else { return }
        
        let appName = installedApp.name
        let title = String(format: "Xóa ứng dụng “%@”?", appName)
        
        let message = String(format: "Thao tác này sẽ gỡ “%@” khỏi SideStore và xóa toàn bộ dữ liệu sao lưu của ứng dụng này.", appName)
        
        let contentVC = DeleteAppAlertViewController()
        
        let alertController = UIAlertController(
            title: title,
            message: message,
            preferredStyle: .alert
        )
        
        alertController.setValue(contentVC, forKey: "contentViewController")
        
        let cancelAction = UIAlertAction(title: "Hủy", style: .cancel, handler: nil)
        
        let actionTitleForState: (Bool) -> String = { isChecked in
            isChecked ? "Xóa hoàn toàn" : "Gỡ khỏi danh sách"
        }
        
        let confirmAction = UIAlertAction(title: actionTitleForState(contentVC.isChecked), style: .destructive) { [weak self] _ in
            guard let self else { return }
            let deleteFromDevice = contentVC.isChecked
            
            Task { @MainActor in
                if deleteFromDevice {
                    AppManager.shared.deleteApp(installedApp, presentingViewController: self) { (result) in
                        do
                        {
                            let app = try result.get()
                            try? app.managedObjectContext?.save()
                            
                            debugLog("Finished deleting app: \(app.bundleIdentifier)")
                        }
                        catch is CancellationError
                        {
                        }
                        catch
                        {
                            debugLog("Failed to delete app: \(error)")
                            
                            DispatchQueue.main.async {
                                ToastView(error: error, opensLog: true).show(in: self)
                            }
                        }
                        
                        completionHandler?(result)
                    }
                } else {
                    AppManager.shared.removeApp(installedApp, presentingViewController: self) { (result) in
                        switch result
                        {
                        case .success:
                            debugLog("Finished removing app: \(installedApp.bundleIdentifier)")
                            completionHandler?(.success(installedApp))
                        case .failure(let error):
                            debugLog("Failed to remove app: \(error)")
                            
                            DispatchQueue.main.async {
                                ToastView(error: error, opensLog: true).show(in: self)
                            }
                            completionHandler?(.failure(error))
                        }
                    }
                }
            }
        }
        
        contentVC.onToggle = { [weak confirmAction] isChecked in
            confirmAction?.setValue(actionTitleForState(isChecked), forKey: "title")
        }
        
        alertController.addAction(cancelAction)
        alertController.addAction(confirmAction)
        
        self.present(alertController, animated: true, completion: nil)
    }
    
    func remove(_ installedApp: InstalledApp)
    {
        let title = String(format: "Gỡ “%@” khỏi SideStore?", installedApp.name)
        let message: String
        
        if UserDefaults.standard.isLegacyDeactivationSupported
        {
            message = "Bạn cũng cần xóa biểu tượng ứng dụng trên Màn hình chính để gỡ cài đặt hoàn toàn."
        }
        else
        {
            message = "Thao tác này cũng sẽ xóa toàn bộ dữ liệu sao lưu của ứng dụng này."
        }

        let alertController = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alertController.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        alertController.addAction(UIAlertAction(title: "Gỡ bỏ", style: .destructive, handler: { (action) in
            AppManager.shared.removeDeactivatedApp(installedApp) { (result) in
                switch result
                {
                case .success: break
                case .failure(let error):
                    DispatchQueue.main.async {
                        ToastView(error: error, opensLog: true).show(in: self)
                    }
                }
            }
        }))
        
        self.present(alertController, animated: true, completion: nil)
    }
    
    func backup(_ installedApp: InstalledApp)
    {
        debugLog("[UI] User clicked 'Back Up' for app: \(installedApp.bundleIdentifier)")
        Task { @MainActor in
            let title = "Bắt đầu sao lưu?"
            let message = "Thao tác này sẽ ghi đè lên bản sao lưu trước đó. Vui lòng giữ SideStore luôn mở cho đến khi quá trình sao lưu hoàn tất."

            let alertController = UIAlertController(title: title, message: message, preferredStyle: .actionSheet)
            alertController.addAction(UIAlertAction(title: "Hủy", style: .cancel))
            
            let actionTitle = String(format: "Sao lưu %@", installedApp.name)
            alertController.addAction(UIAlertAction(title: actionTitle, style: .default, handler: { (action) in
                debugLog("[UI] User confirmed backup dialog for app: \(installedApp.bundleIdentifier). Triggering AppManager.shared.backup.")
                AppManager.shared.backup(installedApp, presentingViewController: self) { (result) in
                    do
                    {
                        let app = try result.get()
                        try? app.managedObjectContext?.save()
                        
                        debugLog("Finished backing up app: \(app.bundleIdentifier)")
                    }
                    catch
                    {
                        debugLog("Failed to back up app: \(error)")
                        
                        DispatchQueue.main.async {
                            ToastView(error: error, opensLog: true).show(in: self)

                            self.reconfigureVisibleCells()
                        }
                    }
                }
                
                DispatchQueue.main.async {
                    self.reconfigureVisibleCells()
                }
            }))
            
            if let popoverController = alertController.popoverPresentationController {
                popoverController.sourceView = self.view
                popoverController.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 0, height: 0)
            }
            
            self.present(alertController, animated: true, completion: nil)
        }
    }
    
    func importBackup(for installedApp: InstalledApp, isZip: Bool = false){
        ImportExport.importBackup(presentingViewController: self, for: installedApp, isZip: isZip) { result in
            var toast: ToastView
            switch(result){
            case .failure(let error):
                toast = ToastView(error: error, opensLog: false)
                break
            case .success:
                toast = ToastView(text: "Đã nhập bản sao lưu cho \(installedApp.name)",
                                  detailText: "Sử dụng tùy chọn 'Khôi phục bản sao lưu' để nạp dữ liệu vừa nhập vào ứng dụng.")
            }
            DispatchQueue.main.async {
                toast.show(in: self)
            }
        }
    }
    
    private func getPreviousBackupURL(_ installedApp: InstalledApp) -> URL
    {
        let backupURL = FileManager.default.backupDirectoryURL(for: installedApp)!
        let backupBakURL = ImportExport.getPreviousBackupURL(backupURL)
        return backupBakURL
    }
    
    func restorePreviousBackup(for installedApp: InstalledApp){
        let backupURL = FileManager.default.backupDirectoryURL(for: installedApp)!
        let backupBakURL = ImportExport.getPreviousBackupURL(backupURL)
        
        if(FileManager.default.fileExists(atPath: backupURL.path)){
            try! FileManager.default.removeItem(at: backupURL)
        }
        
        try! FileManager.default.copyItem(at: backupBakURL, to: backupURL)
        
        restore(installedApp)
    }
    
    func restore(_ installedApp: InstalledApp)
    {
        Task { @MainActor in
            let message = String(format: "Thao tác này sẽ thay thế toàn bộ dữ liệu hiện tại trong ứng dụng %@.", installedApp.name)
            let alertController = UIAlertController(title: "Bạn có chắc chắn muốn khôi phục bản sao lưu này không?", message: message, preferredStyle: .actionSheet)
            alertController.addAction(UIAlertAction(title: "Hủy", style: .cancel))
            alertController.addAction(UIAlertAction(title: "Khôi phục bản sao lưu", style: .destructive, handler: { (action) in
                AppManager.shared.restore(installedApp, presentingViewController: self) { (result) in
                    do
                    {
                        let app = try result.get()
                        try? app.managedObjectContext?.save()
                        
                        debugLog("Finished restoring app: \(app.bundleIdentifier)")
                    }
                    catch
                    {
                        debugLog("Failed to restore app: \(error)")
                        
                        DispatchQueue.main.async {
                            ToastView(error: error, opensLog: true).show(in: self)
                        }
                    }
                }
                
                DispatchQueue.main.async {
                    self.collectionView.reloadSections([Section.activeApps.rawValue])
                }
            }))
            
            if let popoverController = alertController.popoverPresentationController {
                popoverController.sourceView = self.view
                popoverController.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 0, height: 0)
            }
            
            self.present(alertController, animated: true, completion: nil)
        }
    }
    
    func exportBackup(for installedApp: InstalledApp, asZip: Bool = false)
    {
        guard let backupURL = FileManager.default.backupDirectoryURL(for: installedApp) else { return }
        
        #if !os(tvOS)
        let exportURL: URL
        if asZip {
            let zipURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(installedApp.name) Backup.zip")
            do {
                try FileManager.default.zipDirectory(at: backupURL, to: zipURL)
                exportURL = zipURL
            } catch {
                ToastView(error: error, opensLog: true).show(in: self)
                return
            }
        } else {
            exportURL = backupURL
        }
        
        let documentPicker = UIDocumentPickerViewController(forExporting: [exportURL], asCopy: true)
        self.present(documentPicker, animated: true, completion: nil)
        #else
        TVWebFileTransferManager.shared.startExport(fileURL: backupURL, title: "Xuất bản sao lưu ứng dụng", presentingVC: self)
        #endif
    }
    
    func deleteBackup(for installedApp: InstalledApp)
    {
        let alertController = UIAlertController(
            title: String(format: "Xóa bản sao lưu của “%@”?", installedApp.name),
            message: "Bạn có chắc chắn muốn xóa bản sao lưu của ứng dụng này không? Hành động này không thể hoàn tác.",
            preferredStyle: .alert
        )
        alertController.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        alertController.addAction(UIAlertAction(title: "Xóa bản sao lưu", style: .destructive) { [weak self] _ in
            guard let self = self else { return }
            do
            {
                try FileManager.default.deleteBackup(for: installedApp)
                self.collectionView.reloadData()
            }
            catch
            {
                debugLog("Failed to delete backup for \(installedApp.bundleIdentifier): \(error)")
                ToastView(error: error, opensLog: true).show(in: self)
            }
        })
        self.present(alertController, animated: true)
    }
    
    func showAppInfo(_ installedApp: InstalledApp)
    {
        let appInfoView = AppInfoView(installedApp: installedApp)
        let hostingController = UIHostingController(rootView: appInfoView)
        hostingController.overrideUserInterfaceStyle = self.traitCollection.userInterfaceStyle
        self.present(hostingController, animated: true, completion: nil)
    }
    
    func chooseIcon(for installedApp: InstalledApp)
    {
        #if !os(tvOS)
        self._imagePickerInstalledApp = installedApp
        
        let imagePicker = UIImagePickerController()
        imagePicker.delegate = self
        imagePicker.allowsEditing = true
        self.present(imagePicker, animated: true, completion: nil)
        #else
        TVWebFileTransferManager.shared.startImport(
            acceptedExtensions: ["png", "jpg", "jpeg"],
            title: "Tải lên biểu tượng ứng dụng tùy chỉnh",
            presentingVC: self
        ) { [weak self] fileURL in
            guard let self = self, let fileURL = fileURL else { return }
            if let data = try? Data(contentsOf: fileURL), let image = UIImage(data: data) {
                DispatchQueue.main.async {
                    self.changeIcon(for: installedApp, to: image)
                }
            }
        }
        #endif
    }
    
    func changeIcon(for installedApp: InstalledApp, to image: UIImage?)
    {
        self.activeAppsDataSource.prefetchItemCache.removeObject(forKey: installedApp)
        self.inactiveAppsDataSource.prefetchItemCache.removeObject(forKey: installedApp)
        
        if let image = image
        {
            guard let icon = image.resizing(toFill: CGSize(width: 256, height: 256)),
                  let iconData = icon.pngData()
            else { return }
            
            let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("Staged_\(installedApp.bundleIdentifier)_Icon.png")
            do
            {
                try iconData.write(to: tempURL, options: .atomic)
                self.resign(installedApp, alternateIconMode: .set(tempURL))
            }
            catch
            {
                debugLog("Failed to write temporary icon file: \(error)")
                ToastView(error: error, opensLog: true).show(in: self)
                return
            }
        }
        else
        {
            self.resign(installedApp, alternateIconMode: .remove)
        }
    }

    func enableJIT(for installedApp: InstalledApp) {
        AppManager.shared.enableJIT(for: installedApp) { result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    break
                case .failure(let error):
                    ToastView(error: error, opensLog: true).show(in: self)
                    AppManager.shared.log(error, operation: .enableJIT, app: installedApp)
                }
            }
        }
    }
}

private extension MyAppsViewController
{
    @objc func didFetchSource(_ notification: Notification)
    {
        DispatchQueue.main.async {
            self.update()
        }
    }
    
    @objc func importApp(_ notification: Notification)
    {
        self.loadViewIfNeeded()
        
        guard let url = notification.userInfo?[AppDelegate.importAppDeepLinkURLKey] as? URL else { return }
        
        guard self.view.window != nil && self._viewDidAppear else {
            self.pendingImportURL = url
            return
        }
        
        self.presentImportDialog(for: url)
    }
    
    private func presentImportDialog(for url: URL)
    {
        InstallAppDialog.present(
            ipaURL: url,
            from: self,
            onConfirm: { [weak self] in
                self?.sideloadApp(at: url) { _ in }
            },
            onCancel: {}
        )
    }
    
    #if !os(tvOS)
    @objc func checkForUpdates(_ sender: UIRefreshControl)
    {
        self.performCheckForUpdates {
            sender.endRefreshing()
        }
    }
    #else
    @objc func checkForUpdates()
    {
        self.performCheckForUpdates(completion: nil)
    }
    #endif
    
    private func performCheckForUpdates(completion: (() -> Void)? = nil)
    {
        guard !self.isCheckingForUpdates else { return }
        self.isCheckingForUpdates = true
        
        Task.detached {
            do
            {
                async let result = try await AppManager.shared.fetchSources()
                                
                for await _ in NotificationCenter.default.notifications(named: AppManager.didFetchSourceNotification).map({ $0.name })
                {
                    break
                }
                
                do
                {
                    do
                    {
                        let (_, context) = try await result
                        
                        try await context.performAsync {
                            try context.save()
                        }
                    }
                    catch let error as AppManager.FetchSourcesError
                    {
                        debugLog("\(error)")
                        try await error.managedObjectContext?.performAsync {
                            try error.managedObjectContext?.save()
                        }
                        
                        throw error
                    }
                }
                catch let mergeError as MergeError
                {
                    guard let sourceID = mergeError.sourceID else { throw mergeError }
                    
                    let sanitizedError = (mergeError as NSError).sanitizedForSerialization()
                    await DatabaseManager.shared.persistentContainer.performBackgroundTask { context in
                        do
                        {
                            guard let source = Source.first(satisfying: NSPredicate(format: "%K == %@", #keyPath(Source.identifier), sourceID), in: context) else { return }
                            
                            source.error = sanitizedError
                            try context.save()
                        }
                        catch
                        {
                            debugLog("[SideStore] Failed to assign error \(sanitizedError.localizedErrorCode) to source \(sourceID). \(error)")
                        }
                    }
                    
                    throw mergeError
                }
            }
            catch let error as NSError
            {
                debugLog("\(error)")
                await MainActor.run {
                    let toastView = ToastView(error: error.withLocalizedTitle("Không thể kiểm tra cập nhật"))
                    toastView.addTarget(nil, action: #selector(TabBarController.presentSources), for: .touchUpInside)
                    toastView.show(in: self)
                }
            }
            
            await MainActor.run {
                self.isCheckingForUpdates = false
                self.update()
                completion?()
            }
        }
    }
    
    @objc func didChangeAppIcon(_ notification: Notification)
    {
        guard let altStoreApp = InstalledApp.fetchAltStore(in: DatabaseManager.shared.viewContext) else { return }
        
        self.activeAppsDataSource.prefetchItemCache.removeObject(forKey: altStoreApp)
        self.inactiveAppsDataSource.prefetchItemCache.removeObject(forKey: altStoreApp)
        
        if let indexPath = self.activeAppsDataSource.fetchedResultsController.indexPath(forObject: altStoreApp)
        {
            let indexPath = IndexPath(item: indexPath.item, section: Section.activeApps.rawValue)
            
            self.collectionView.reconfigureItems(at: [indexPath])
        }
        
        if let indexPath = self.inactiveAppsDataSource.fetchedResultsController.indexPath(forObject: altStoreApp)
        {
            let indexPath = IndexPath(item: indexPath.item, section: Section.inactiveApps.rawValue)
            
            self.collectionView.reconfigureItems(at: [indexPath])
        }
    }
}

extension MyAppsViewController
{
    override func collectionView(_ collectionView: UICollectionView, viewForSupplementaryElementOfKind kind: String, at indexPath: IndexPath) -> UICollectionReusableView
    {
        let section = Section(rawValue: indexPath.section)!
        
        switch section
        {
        case .noUpdates: return UICollectionReusableView()
        case .updates:
            let headerView = collectionView.dequeueReusableSupplementaryView(ofKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: "UpdatesHeader", for: indexPath) as! UpdatesCollectionHeaderView
            
            UIView.performWithoutAnimation {
                let isDark = headerView.traitCollection.userInterfaceStyle == .dark
                headerView.button.backgroundColor = .clear
                headerView.button.layer.backgroundColor = UIColor.clear.cgColor
                headerView.button.layer.borderWidth = 0.0
                headerView.button.clipsToBounds = false
                headerView.button.layer.shadowColor = CSSTheme.cg(CSSTheme.cardShadow, for: headerView.traitCollection)
                headerView.button.layer.shadowOffset = CGSize(width: 0, height: 3)
                headerView.button.layer.shadowRadius = 8
                headerView.button.layer.shadowOpacity = isDark ? 0.36 : 0.10
                self.attachLiquidGlass(to: headerView.button, style: .pill, cornerRadius: 14, capsule: true)
                
                headerView.button.setTitle("▾", for: .normal)
                headerView.button.titleLabel?.font = UIFont.boldSystemFont(ofSize: 24)
                headerView.button.setTitleColor(CSSTheme.blue, for: .normal)
                headerView.button.removeTarget(self, action: nil, for: .primaryActionTriggered)
                headerView.button.addTarget(self, action: #selector(MyAppsViewController.toggleAppUpdates), for: .primaryActionTriggered)
                
                if self.isUpdateSectionCollapsed
                {
                    headerView.button.titleLabel?.transform = .identity
                }
                else
                {
                    headerView.button.titleLabel?.transform = CGAffineTransform.identity.rotated(by: .pi)
                }
                
                headerView.isHidden = (self.updatesDataSource.fetchedResultsController.fetchedObjects?.count ?? 0 <= maximumCollapsedUpdatesCount)
                
                headerView.button.layoutIfNeeded()
            }
            
            return headerView
            
        case .activeApps where kind == UICollectionView.elementKindSectionHeader:
            let headerView = collectionView.dequeueReusableSupplementaryView(ofKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: "ActiveAppsHeader", for: indexPath) as! InstalledAppsCollectionHeaderView
            
            UIView.performWithoutAnimation {
                let isDark = headerView.traitCollection.userInterfaceStyle == .dark
                headerView.layoutMargins.left = self.view.layoutMargins.left
                headerView.layoutMargins.right = self.view.layoutMargins.right
                
                if UserDefaults.standard.activeAppsLimit == nil || UserDefaults.standard.isAppLimitDisabled
                {
                    headerView.textLabel.text = "ĐÃ CÀI ĐẶT"
                }
                else
                {
                    headerView.textLabel.text = "ĐANG HOẠT ĐỘNG"
                }
                
                headerView.button.isIndicatingActivity = false
                headerView.button.activityIndicatorView.color = CSSTheme.blue
                headerView.button.setTitle("  Làm mới tất cả  ", for: .normal)
                headerView.button.setTitleColor(CSSTheme.blue, for: .normal)
                headerView.button.titleLabel?.font = UIFont.systemFont(ofSize: 12.2, weight: .bold)
                headerView.button.backgroundColor = .clear
                headerView.button.layer.backgroundColor = UIColor.clear.cgColor
                headerView.button.layer.cornerRadius = 13.5
                headerView.button.layer.borderWidth = 0.0
                headerView.button.clipsToBounds = false
                headerView.button.layer.shadowColor = CSSTheme.cg(CSSTheme.cardShadow, for: headerView.traitCollection)
                headerView.button.layer.shadowOffset = CGSize(width: 0, height: 3)
                headerView.button.layer.shadowRadius = 8
                headerView.button.layer.shadowOpacity = isDark ? 0.36 : 0.10
                self.attachLiquidGlass(to: headerView.button, style: .pill, cornerRadius: 13.5, capsule: true)
                headerView.button.removeTarget(self, action: nil, for: .primaryActionTriggered)
                headerView.button.addTarget(self, action: #selector(MyAppsViewController.refreshAllApps(_:)), for: .primaryActionTriggered)
                
                self.styleSectionHeader(headerView, showDoctorShortcut: true)
                
                headerView.button.layoutIfNeeded()
                
                if self.isRefreshingAllApps
                {
                    headerView.button.isIndicatingActivity = true
                    headerView.button.accessibilityLabel = "Đang làm mới"
                    headerView.button.accessibilityTraits.remove(.notEnabled)
                }
                else
                {
                    headerView.button.isIndicatingActivity = false
                    headerView.button.accessibilityLabel = nil
                }
            }
            
            return headerView
            
        case .inactiveApps where kind == UICollectionView.elementKindSectionHeader:
            let headerView = collectionView.dequeueReusableSupplementaryView(ofKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: "InactiveAppsHeader", for: indexPath) as! InstalledAppsCollectionHeaderView
            
            UIView.performWithoutAnimation {
                headerView.layoutMargins.left = self.view.layoutMargins.left
                headerView.layoutMargins.right = self.view.layoutMargins.right
                
                headerView.textLabel.text = "KHÔNG HOẠT ĐỘNG"
                self.styleSectionHeader(headerView, showDoctorShortcut: false)
                
                headerView.button.viewWithTag(9981)?.removeFromSuperview()
                headerView.button.setTitle(nil, for: .normal)
                let helpIconCfg = UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
                headerView.button.setImage(UIImage(systemName: "questionmark.circle.fill", withConfiguration: helpIconCfg), for: .normal)
                headerView.button.tintColor = CSSTheme.purple
                headerView.button.backgroundColor = .clear
                headerView.button.layer.backgroundColor = UIColor.clear.cgColor
                headerView.button.layer.borderWidth = 0
                headerView.button.layer.shadowOpacity = 0
                headerView.button.removeTarget(self, action: nil, for: .primaryActionTriggered)
                headerView.button.addTarget(self, action: #selector(MyAppsViewController.presentInactiveAppsAlert), for: .primaryActionTriggered)
                
                headerView.isHidden = (self.inactiveAppsDataSource.itemCount == 0)
            }
            
            return headerView
            
        case .activeApps, .inactiveApps:
            let footerView = collectionView.dequeueReusableSupplementaryView(ofKind: UICollectionView.elementKindSectionFooter, withReuseIdentifier: "InstalledAppsFooter", for: indexPath) as! InstalledAppsCollectionFooterView
            
            self.styleCompactAppIDsFooter(footerView)
            
            let managedTeam = self.resolveCurrentManagedTeam()
            guard let teamType = self.activeTeam?.type ?? managedTeam?.type else {
                footerView.textLabel.isHidden = true
                return footerView
            }
            
            switch teamType
            {
            case .free:
                if let managedTeam = managedTeam
                {
                    let registeredAppIDs = managedTeam.appIDs.count
                    let maximumAppIDCount = 10
                    let remainingAppIDs = max(0, maximumAppIDCount - registeredAppIDs)
                    
                    footerView.textLabel.text = String(format: "Còn lại %@ App ID khả dụng", NSNumber(value: remainingAppIDs))
                    footerView.textLabel.isHidden = false
                }
                else
                {
                    footerView.textLabel.isHidden = true
                }
                
            case .individual, .organization, .unknown:
                footerView.textLabel.isHidden = true
            @unknown default:
                footerView.textLabel.isHidden = true
            }
            
            return footerView
        }
    }
    
    override func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath)
    {
        if let cell = collectionView.cellForItem(at: indexPath) {
            UIView.animate(withDuration: 0.12, animations: {
                cell.transform = CGAffineTransform(scaleX: 0.97, y: 0.97)
            }) { _ in
                UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.5, initialSpringVelocity: 0.5, options: .curveEaseOut) {
                    cell.transform = .identity
                }
            }
        }
        
        let section = Section.allCases[indexPath.section]
        switch section
        {
        case .updates:
            guard let cell = collectionView.cellForItem(at: indexPath) else { break }
            self.performSegue(withIdentifier: "showUpdate", sender: cell)
            
        default: break
        }
    }
}

extension MyAppsViewController
{
    private func contextMenu(for installedApp: InstalledApp) -> UIMenu
    {
        var actions = [UIMenuElement]()
        
        let openAction = UIAction(title: "Mở ứng dụng", image: UIImage(systemName: "arrow.up.forward.app")) { (action) in
            self.open(installedApp)
        }
        
        let openMenu = UIMenu(title: "", options: .displayInline, children: [openAction])
        
        let refreshAction = UIAction(title: "Làm mới (Gia hạn)", image: UIImage(systemName: "arrow.clockwise")) { (action) in
            self.refresh(installedApp)
        }
        
        let resignAction = UIAction(title: "Ký lại chứng chỉ", image: UIImage(systemName: "signature")) { (action) in
            self.resign(installedApp)
        }
        
        let reinstallFromCacheAction = UIAction(title: "Từ bộ nhớ đệm (Cache)", image: UIImage(systemName: "signature")) { (action) in
            self.reinstallFromCache(installedApp)
        }
        
        var reinstallSubmenuActions: [UIMenuElement] = [reinstallFromCacheAction]
        if let storeApp = installedApp.storeApp
        {
            let reinstallFromSourceAction = UIAction(title: "Tải lại từ Nguồn", image: UIImage(systemName: "icloud.and.arrow.down")) { [weak self] (action) in
                self?.reinstallFromSource(storeApp)
            }
            reinstallSubmenuActions.append(reinstallFromSourceAction)
        }
        let reinstallMenu = UIMenu(title: "Cài đặt lại", image: UIImage(systemName: "arrow.triangle.2.circlepath"), children: reinstallSubmenuActions)
        
        let activateAction = UIAction(title: "Kích hoạt", image: UIImage(systemName: "checkmark.circle")) { (action) in
            self.activate(installedApp)
        }
        
        let deactivateAction = UIAction(title: "Hủy kích hoạt", image: UIImage(systemName: "xmark.circle"), attributes: .destructive) { (action) in
            self.deactivate(installedApp)
        }
        
        let deleteAppAction = UIAction(title: "Xóa ứng dụng", image: UIImage(systemName: "trash"), attributes: .destructive) { (action) in
            self.deleteApp(installedApp)
        }
        
        let removeAction = UIAction(title: "Gỡ khỏi danh sách", image: UIImage(systemName: "trash"), attributes: .destructive) { (action) in
            self.remove(installedApp)
        }
        
        let jitAction = UIAction(title: "Bật tăng tốc JIT", image: UIImage(systemName: "bolt")) { (action) in
            self.enableJIT(for: installedApp)
        }
        
        let backupAction = UIAction(title: "Tạo bản sao lưu", image: UIImage(systemName: "doc.on.doc")) { (action) in
            self.backup(installedApp)
        }
        
        let exportRawBackupAction = UIAction(title: "Xuất thư mục gốc (Raw)", image: UIImage(systemName: "folder")) { (action) in
            self.exportBackup(for: installedApp, asZip: false)
        }
        
        let exportZipBackupAction = UIAction(title: "Xuất tệp nén (ZIP)", image: UIImage(systemName: "doc.zipper") ?? UIImage(systemName: "archivebox")) { (action) in
            self.exportBackup(for: installedApp, asZip: true)
        }
        
        let exportBackupMenu = UIMenu(title: "Xuất bản sao lưu", image: UIImage(systemName: "arrow.up.doc"), children: [exportRawBackupAction, exportZipBackupAction])
        
        let importRawBackupAction = UIAction(title: "Nhập thư mục gốc (Raw)", image: UIImage(systemName: "folder")) { (action) in
            self.importBackup(for: installedApp, isZip: false)
        }
        
        let importZipBackupAction = UIAction(title: "Nhập tệp nén (ZIP)", image: UIImage(systemName: "doc.zipper") ?? UIImage(systemName: "archivebox")) { (action) in
            self.importBackup(for: installedApp, isZip: true)
        }
        
        let importBackupMenu = UIMenu(title: "Nhập bản sao lưu", image: UIImage(systemName: "arrow.down.doc"), children: [importRawBackupAction, importZipBackupAction])
        
        let restoreBackupAction = UIAction(title: "Khôi phục bản sao lưu", image: UIImage(systemName: "arrow.down.doc")) { (action) in
            self.restore(installedApp)
        }

        let restorePreviousBackupAction = UIAction(title: "Khôi phục bản sao lưu liền trước", image: UIImage(systemName: "arrow.down.doc")) { (action) in
            self.restorePreviousBackup(for: installedApp)
        }
        
        let deleteBackupAction = UIAction(title: "Xóa bản sao lưu", image: UIImage(systemName: "trash"), attributes: .destructive) { (action) in
            self.deleteBackup(for: installedApp)
        }
        
        let chooseIconAction = UIAction(title: "Chọn từ Thư viện ảnh", image: UIImage(systemName: "photo")) { (action) in
            self.chooseIcon(for: installedApp)
        }
        
        let removeIconAction = UIAction(title: "Khôi phục biểu tượng gốc", image: UIImage(systemName: "trash"), attributes: [.destructive]) { (action) in
            self.changeIcon(for: installedApp, to: nil)
        }
        
        let infoAction = UIAction(title: "Thông tin chi tiết", image: UIImage(systemName: "info.circle")) { [weak self] (action) in
            self?.showAppInfo(installedApp)
        }
        
        var changeIconActions = [chooseIconAction]
        if installedApp.hasAlternateIcon
        {
            changeIconActions.append(removeIconAction)
        }
        
        let changeIconMenu = UIMenu(title: "Đổi biểu tượng (Icon)", image: UIImage(systemName: "photo"), children: changeIconActions)
        
        var backupSubmenuActions = [UIMenuElement]()
        
        if installedApp.isActive
        {
            backupSubmenuActions.append(backupAction)
        }
        else if UTType(installedApp.installedAppUTI) != nil, !UserDefaults.standard.isLegacyDeactivationSupported
        {
            backupSubmenuActions.append(backupAction)
        }
                
        if let backupDirectoryURL = FileManager.default.backupDirectoryURL(for: installedApp)
        {
            var backupExists = false
            var outError: NSError? = nil
            
            self.coordinator.coordinate(readingItemAt: backupDirectoryURL, options: [.withoutChanges], error: &outError) { (backupDirectoryURL) in

                #if DEBUG && targetEnvironment(simulator)
                backupExists = true
                #else
                backupExists = FileManager.default.fileExists(atPath: backupDirectoryURL.path)
                #endif
            }
            
            if backupExists
            {
                backupSubmenuActions.append(exportBackupMenu)
                
                if installedApp.isActive
                {
                    backupSubmenuActions.append(restoreBackupAction)
                }
                
                backupSubmenuActions.append(deleteBackupAction)
            }
            else if let error = outError
            {
                debugLog("Unable to check if backup exists: \(error)")
            }
        }
        
        if installedApp.isActive
        {
            backupSubmenuActions.append(importBackupMenu)
        }
        
        if FileManager.default.fileExists(atPath: getPreviousBackupURL(installedApp).path){
            backupSubmenuActions.append(restorePreviousBackupAction)
        }
        
        let backupMenu = UIMenu(title: "Sao lưu & Khôi phục", image: UIImage(systemName: "archivebox"), children: backupSubmenuActions)
        
        let setProfileAction = UIAction(title: "Đổi hồ sơ cấu hình (Profile)", image: UIImage(systemName: "doc.badge.gearshape")) { [weak self] _ in
            self?.presentSetProfileAlert(for: installedApp)
        }
        
        let resetProfileAction = UIAction(title: "Đặt lại hồ sơ mặc định", image: UIImage(systemName: "arrow.counterclockwise")) { [weak self] _ in
            self?.resetProfile(for: installedApp)
        }
        
        var profileSubmenuActions: [UIMenuElement] = [setProfileAction]
        if ProfileManager.shared.getAssignedProfile(for: installedApp.bundleIdentifier) != nil || installedApp.certificateSerialNumber != nil {
            profileSubmenuActions.append(resetProfileAction)
        }
        let profileMenu = UIMenu(title: "Hồ sơ cấu hình (Profile)", image: UIImage(systemName: "doc.plaintext"), children: profileSubmenuActions)
        
        if installedApp.resignedBundleIdentifier.isAltStoreAppID
        {
            actions = [refreshAction, resignAction, reinstallMenu, profileMenu, changeIconMenu]
        }
        else
        {
            if installedApp.isActive
            {
                actions.append(openMenu)
                actions.append(refreshAction)
                actions.append(resignAction)
                actions.append(reinstallMenu)
                actions.append(profileMenu)
            }
            else
            {
                actions.append(activateAction)
                actions.append(resignAction)
                actions.append(reinstallMenu)
                actions.append(profileMenu)
            }
            
            if installedApp.isActive
            {
                actions.append(jitAction)
            }
            
            actions.append(changeIconMenu)
            
            if !backupSubmenuActions.isEmpty
            {
                actions.append(backupMenu)
            }
            
            if installedApp.isActive
            {
                if installedApp.bundleIdentifier != StoreApp.altstoreAppID
                {
                    actions.append(deactivateAction)
                    actions.append(deleteAppAction)
                }
            }
            
            #if DEBUG && targetEnvironment(simulator)
            if installedApp.bundleIdentifier != StoreApp.altstoreAppID
            {
                actions.append(removeAction)
            }
            #else
            
            if (UserDefaults.standard.legacySideloadedApps ?? []).contains(installedApp.bundleIdentifier)
            {
                actions.append(removeAction)
            }
            else if !UserDefaults.standard.isLegacyDeactivationSupported && !installedApp.isActive
            {
                actions.append(removeAction)
            }
            
            #endif
        }
        
        actions.append(infoAction)
        
        let orderedActions = [
            openMenu,
            refreshAction,
            resignAction,
            reinstallMenu,
            profileMenu,
            activateAction,
            jitAction,
            changeIconMenu,
            backupMenu,
            infoAction,
            deactivateAction,
            deleteAppAction,
            removeAction,
        ]
        
        actions = orderedActions.filter{ action in actions.contains(action)}
        
        var title: String?
                
        if let storeApp = installedApp.storeApp, storeApp.isPledgeRequired, !storeApp.isPledged
        {
            let error = OperationError.pledgeInactive(appName: installedApp.name)
            title = error.localizedDescription
            
            let allowedActions: Set<UIMenuElement> = [
                openMenu,
                deactivateAction,
                removeAction,
                backupMenu,
                infoAction
            ]
            
            for action in actions where !allowedActions.contains(action)
            {
                if let action = action as? UIAction
                {
                    action.attributes = .disabled
                }
                else if let menu = action as? UIMenu
                {
                    for case let action as UIAction in menu.children
                    {
                        action.attributes = .disabled
                    }
                }
            }
        }
        
        let menu = UIMenu(title: title ?? "", children: actions)
        return menu
    }
    
    #if !os(tvOS)
    override func collectionView(_ collectionView: UICollectionView, contextMenuConfigurationForItemAt indexPath: IndexPath, point: CGPoint) -> UIContextMenuConfiguration?
    {
        guard !self.isRefreshingAllApps else { return nil }
        
        let section = Section(rawValue: indexPath.section)!
        switch section
        {
        case .updates, .noUpdates: return nil
        case .activeApps, .inactiveApps:
            let installedApp = self.dataSource.item(at: indexPath)
            guard !AppManager.shared.isActivelyManagingApp(withBundleID: installedApp.bundleIdentifier) else { return nil }
            
            return UIContextMenuConfiguration(identifier: indexPath as NSIndexPath, previewProvider: nil) { (suggestedActions) -> UIMenu? in
                let menu = self.contextMenu(for: installedApp)
                return menu
            }
        }
    }
    
    override func collectionView(_ collectionView: UICollectionView, previewForHighlightingContextMenuWithConfiguration configuration: UIContextMenuConfiguration) -> UITargetedPreview?
    {
        guard let indexPath = configuration.identifier as? NSIndexPath else { return nil }
        guard let cell = collectionView.cellForItem(at: indexPath as IndexPath) as? InstalledAppCollectionViewCell else { return nil }
        
        let parameters = UIPreviewParameters()
        parameters.backgroundColor = .clear
        parameters.visiblePath = UIBezierPath(roundedRect: cell.bannerView.bounds, cornerRadius: cell.bannerView.layer.cornerRadius)
        
        let preview = UITargetedPreview(view: cell.bannerView, parameters: parameters)
        return preview
    }
    
    override func collectionView(_ collectionView: UICollectionView, previewForDismissingContextMenuWithConfiguration configuration: UIContextMenuConfiguration) -> UITargetedPreview?
    {
        return self.collectionView(collectionView, previewForHighlightingContextMenuWithConfiguration: configuration)
    }
    #endif
}

extension MyAppsViewController: UICollectionViewDelegateFlowLayout
{
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize
    {
        let section = Section.allCases[indexPath.section]
        switch section
        {
        case .noUpdates:
            return .zero
            
        case .updates:
            let item = self.dataSource.item(at: indexPath)
            
            if let previousHeight = self.cachedUpdateSizes[item.bundleIdentifier]
            {
                return previousHeight
            }
            
            self.prototypeUpdateCell.frame.size.width = collectionView.bounds.width
            
            self.dataSource.cellConfigurationHandler(self.prototypeUpdateCell, item, indexPath)
            
            let size = self.prototypeUpdateCell.systemLayoutSizeFitting(CGSize(width: collectionView.frame.width, height: UIView.layoutFittingCompressedSize.height),
                                                                        withHorizontalFittingPriority: .required,
                                                                        verticalFittingPriority: .fittingSizeLevel)
            
            self.cachedUpdateSizes[item.bundleIdentifier] = size
            return size
            
        case .activeApps, .inactiveApps:
            return CGSize(width: collectionView.bounds.width, height: 92)
        }
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, referenceSizeForHeaderInSection section: Int) -> CGSize
    {
        let section = Section.allCases[section]
        switch section
        {
        case .noUpdates: return .zero
        case .updates:
            let height: CGFloat = (self.updatesDataSource.fetchedResultsController.fetchedObjects?.count ?? 0 > maximumCollapsedUpdatesCount) ? 32 : 0
            return CGSize(width: collectionView.bounds.width, height: height)
            
        case .activeApps: return CGSize(width: collectionView.bounds.width, height: 38)
        case .inactiveApps where self.inactiveAppsDataSource.itemCount == 0: return .zero
        case .inactiveApps: return CGSize(width: collectionView.bounds.width, height: 38)
        }
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, referenceSizeForFooterInSection section: Int) -> CGSize
    {
        let section = Section.allCases[section]
        
        func appIDsFooterSize() -> CGSize
        {
            guard self.activeTeam != nil || !self.cachedTeamIdentifiers.isEmpty else { return .zero }
            return CGSize(width: collectionView.bounds.width, height: 54.0)
        }
        
        switch section
        {
        case .noUpdates: return .zero
        case .updates: return .zero
            
        case .activeApps where self.inactiveAppsDataSource.itemCount == 0: return appIDsFooterSize()
        case .activeApps: return .zero
            
        case .inactiveApps where self.inactiveAppsDataSource.itemCount == 0: return .zero
        case .inactiveApps: return appIDsFooterSize()
        }
    }
    
    func collectionView(_ myCV: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, insetForSectionAt section: Int) -> UIEdgeInsets
    {
        let section = Section.allCases[section]
        switch section
        {
        case .noUpdates: return .zero
        case .updates where self.updatesDataSource.itemCount == 0: return .zero
        default: return UIEdgeInsets(top: 10, left: 0, bottom: 22, right: 0)
        }
    }
}

#if !os(tvOS)
extension MyAppsViewController: UICollectionViewDragDelegate
{
    func collectionView(_ collectionView: UICollectionView, itemsForBeginning session: UIDragSession, at indexPath: IndexPath) -> [UIDragItem]
    {
        return []
    }
    
    func collectionView(_ collectionView: UICollectionView, dragPreviewParametersForItemAt indexPath: IndexPath) -> UIDragPreviewParameters?
    {
        guard let cell = collectionView.cellForItem(at: indexPath as IndexPath) as? InstalledAppCollectionViewCell else { return nil }
        
        let parameters = UIDragPreviewParameters()
        parameters.backgroundColor = .clear
        parameters.visiblePath = UIBezierPath(roundedRect: cell.bannerView.frame, cornerRadius: cell.bannerView.layer.cornerRadius)
        
        return parameters
    }
    
    func collectionView(_ collectionView: UICollectionView, dragSessionDidEnd session: UIDragSession)
    {
        let previousDestinationIndexPath = self.dropDestinationIndexPath
        self.dropDestinationIndexPath = nil
        
        if let indexPath = previousDestinationIndexPath
        {
            self.updateCell(at: indexPath)
        }
    }
}

extension MyAppsViewController: UICollectionViewDropDelegate
{
    func collectionView(_ collectionView: UICollectionView, canHandle session: UIDropSession) -> Bool
    {
        return session.localDragSession != nil
    }
    
    func collectionView(_ collectionView: UICollectionView, dropSessionDidUpdate session: UIDropSession, withDestinationIndexPath destinationIndexPath: IndexPath?) -> UICollectionViewDropProposal
    {
        guard
            !UserDefaults.standard.isAppLimitDisabled,
            let activeAppsLimit = UserDefaults.standard.activeAppsLimit,
            let installedApp = session.items.first?.localObject as? InstalledApp
        else { return UICollectionViewDropProposal(operation: .cancel) }
        
        guard
            let activeAppsHeaderAttributes = collectionView.layoutAttributesForSupplementaryElement(ofKind: UICollectionView.elementKindSectionHeader, at: IndexPath(item: 0, section: Section.activeApps.rawValue)),
            let inactiveAppsHeaderAttributes = collectionView.layoutAttributesForSupplementaryElement(ofKind: UICollectionView.elementKindSectionHeader, at: IndexPath(item: 0, section: Section.inactiveApps.rawValue))
        else { return UICollectionViewDropProposal(operation: .cancel) }
        
        var dropDestinationIndexPath: IndexPath? = nil
        
        defer
        {
            if dropDestinationIndexPath != self.dropDestinationIndexPath
            {
                let previousIndexPath = self.dropDestinationIndexPath
                self.dropDestinationIndexPath = dropDestinationIndexPath
                
                let indexPaths = [previousIndexPath, dropDestinationIndexPath].compactMap { $0 }
                
                let propertyAnimator = UIViewPropertyAnimator(springTimingParameters: UISpringTimingParameters()) {
                    for indexPath in indexPaths
                    {
                        self.updateCell(at: indexPath)
                    }
                }
                propertyAnimator.startAnimation()
            }
        }
        
        let point = session.location(in: collectionView)
        
        if installedApp.isActive
        {
            if point.y > inactiveAppsHeaderAttributes.frame.minY
            {
                return UICollectionViewDropProposal(operation: .copy, intent: .insertAtDestinationIndexPath)
            }
            else if point.y > activeAppsHeaderAttributes.frame.minY
            {
                return UICollectionViewDropProposal(operation: .move, intent: .insertAtDestinationIndexPath)
            }
            else
            {
                return UICollectionViewDropProposal(operation: .cancel)
            }
        }
        else
        {
            guard point.y > activeAppsHeaderAttributes.frame.minY else {
                return UICollectionViewDropProposal(operation: .cancel)
            }
            
            guard point.y < inactiveAppsHeaderAttributes.frame.minY else {
                return UICollectionViewDropProposal(operation: .move, intent: .insertAtDestinationIndexPath)
            }
            
            let activeAppsCount = (self.activeAppsDataSource.fetchedResultsController.fetchedObjects ?? []).map { $0.requiredActiveSlots }.reduce(0, +)
            let availableActiveApps = max(activeAppsLimit - activeAppsCount, 0)
            
            if installedApp.requiredActiveSlots <= availableActiveApps
            {
                return UICollectionViewDropProposal(operation: .copy, intent: .insertAtDestinationIndexPath)
            }
            else
            {
                guard let indexPath = collectionView.indexPathForItem(at: point), indexPath.section == Section.activeApps.rawValue else {
                    return UICollectionViewDropProposal(operation: .cancel)
                }
                
                let installedApp = self.dataSource.item(at: indexPath)
                guard installedApp.bundleIdentifier != StoreApp.altstoreAppID else {
                    return UICollectionViewDropProposal(operation: .forbidden, intent: .insertIntoDestinationIndexPath)
                }
                
                dropDestinationIndexPath = indexPath
                return UICollectionViewDropProposal(operation: .move, intent: .insertIntoDestinationIndexPath)
            }
        }
    }
    
    func collectionView(_ collectionView: UICollectionView, performDropWith coordinator: UICollectionViewDropCoordinator)
    {
        guard let installedApp = coordinator.session.items.first?.localObject as? InstalledApp else { return }
        guard let destinationIndexPath = coordinator.destinationIndexPath else { return }
        
        if installedApp.isActive
        {
            guard destinationIndexPath.section == Section.inactiveApps.rawValue else { return }
            self.deactivate(installedApp)
        }
        else
        {
            guard destinationIndexPath.section == Section.activeApps.rawValue else { return }
            
            switch coordinator.proposal.intent
            {
            case .insertIntoDestinationIndexPath:
                installedApp.isActive = true
                
                let previousInstalledApp = self.dataSource.item(at: destinationIndexPath)
                self.deactivate(previousInstalledApp) { (result) in
                    installedApp.managedObjectContext?.perform {
                        switch result
                        {
                        case .failure: installedApp.isActive = false
                        case .success: self.activate(installedApp)
                        }
                    }
                }
                
            case .insertAtDestinationIndexPath:
                self.activate(installedApp)
                
            case .unspecified: break
            @unknown default: break
            }
        }
    }
}
#endif

extension MyAppsViewController: NSFetchedResultsControllerDelegate
{
    func controllerWillChangeContent(_ controller: NSFetchedResultsController<NSFetchRequestResult>)
    {
        guard let dataSource = self.dataSource(for: controller) else { return }
        
        if self.collectionView.window != nil
        {
            switch dataSource
            {
            case self.activeAppsDataSource: self.didChangeActiveApps = false
            case self.updatesDataSource where !_viewDidAppear:
                self.collectionView.performBatchUpdates(nil, completion: nil)
                
            default: break
            }
        }
        
        dataSource.controllerWillChangeContent(controller)
    }
    
    func controller(_ controller: NSFetchedResultsController<NSFetchRequestResult>, didChange sectionInfo: NSFetchedResultsSectionInfo, atSectionIndex sectionIndex: Int, for type: NSFetchedResultsChangeType)
    {
        guard let dataSource = self.dataSource(for: controller) else { return }
        
        dataSource.controller(controller, didChange: sectionInfo, atSectionIndex: sectionIndex, for: type)
    }
    
    func controller(_ controller: NSFetchedResultsController<NSFetchRequestResult>, didChange anObject: Any, at indexPath: IndexPath?, for type: NSFetchedResultsChangeType, newIndexPath: IndexPath?)
    {
        guard let dataSource = self.dataSource(for: controller) else { return }
        
        switch dataSource
        {
        case self.activeAppsDataSource where type == .insert || type == .delete:
            self.didChangeActiveApps = true
            
        default: break
        }
        
        dataSource.controller(controller, didChange: anObject, at: indexPath, for: type, newIndexPath: newIndexPath)
    }
    
    func controllerDidChangeContent(_ controller: NSFetchedResultsController<NSFetchRequestResult>)
    {
        guard let dataSource = self.dataSource(for: controller) else { return }
        
        if self.collectionView.window != nil
        {
            switch dataSource
            {
            case self.activeAppsDataSource, self.inactiveAppsDataSource:
                DispatchQueue.main.async {
                    let inactiveAppsCount = self.inactiveAppsDataSource.itemCount
                    if (inactiveAppsCount == 0) != (self.previousInactiveAppsCount == 0)
                    {
                        self.previousInactiveAppsCount = inactiveAppsCount
                        if let headerView = self.collectionView.supplementaryView(forElementKind: UICollectionView.elementKindSectionHeader, at: IndexPath(item: 0, section: Section.inactiveApps.rawValue)) {
                            headerView.isHidden = (inactiveAppsCount == 0)
                        }
                        self.collectionView.collectionViewLayout.invalidateLayout()
                    }
                    else
                    {
                        self.previousInactiveAppsCount = inactiveAppsCount
                    }
                    
                    if dataSource == self.activeAppsDataSource && self.didChangeActiveApps {
                        self.update()
                    }
                }
                
            case self.updatesDataSource:
                let previousUpdateCount = self.collectionView.numberOfItems(inSection: Section.updates.rawValue)
                let updateCount = Int(self.updatesDataSource.itemCount)
                
                if previousUpdateCount > 0 && updateCount == 0
                {
                    self.updateUnsupportedUpdates()
                }
            
            default: break
            }
        }
        
        dataSource.controllerDidChangeContent(controller)
    }
    
    private func dataSource(for controller: NSFetchedResultsController<NSFetchRequestResult>) -> FetchedResultsCollectionViewPrefetchingDataSource<InstalledApp, UIImage>?
    {
        switch controller
        {
        case self.updatesDataSource.fetchedResultsController: return self.updatesDataSource
        case self.activeAppsDataSource.fetchedResultsController: return self.activeAppsDataSource
        case self.inactiveAppsDataSource.fetchedResultsController: return self.inactiveAppsDataSource
        default: return nil
        }
    }
}

#if !os(tvOS)
extension MyAppsViewController: UIDocumentPickerDelegate
{
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL])
    {
        guard let fileURL = urls.first else { return }
        
        InstallAppDialog.present(ipaURL: fileURL, from: self) { [weak self] in
            self?.sideloadApp(at: fileURL) { (result) in
                debugLog("Sideloaded app at \(fileURL) with result: \(result)")
            }
        }
    }
}
#endif

extension MyAppsViewController: UIViewControllerPreviewingDelegate
{
    @available(iOS, deprecated: 13.0)
    func previewingContext(_ previewingContext: UIViewControllerPreviewing, viewControllerForLocation location: CGPoint) -> UIViewController?
    {
        guard
            let indexPath = self.collectionView.indexPathForItem(at: location),
            let cell = self.collectionView.cellForItem(at: indexPath)
        else { return nil }
        
        let section = Section.allCases[indexPath.section]
        switch section
        {
        case .updates:
            previewingContext.sourceRect = cell.frame
            
            let app = self.dataSource.item(at: indexPath)
            guard let storeApp = app.storeApp else { return nil}
            
            let appViewController = AppViewController.makeAppViewController(app: storeApp)
            return appViewController
            
        default: return nil
        }
    }
    
    @available(iOS, deprecated: 13.0)
    func previewingContext(_ previewingContext: UIViewControllerPreviewing, commit viewControllerToCommit: UIViewController)
    {
        let point = CGPoint(x: previewingContext.sourceRect.midX, y: previewingContext.sourceRect.midY)
        guard let indexPath = self.collectionView.indexPathForItem(at: point), let cell = self.collectionView.cellForItem(at: indexPath) else { return }
        
        self.performSegue(withIdentifier: "showUpdate", sender: cell)
    }
}

#if !os(tvOS)
extension MyAppsViewController: UIImagePickerControllerDelegate
{
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any])
    {
        defer {
            picker.dismiss(animated: true, completion: nil)
            self._imagePickerInstalledApp = nil
        }
        
        guard let image = info[.editedImage] as? UIImage, let installedApp = self._imagePickerInstalledApp else { return }
        self.changeIcon(for: installedApp, to: image)
    }
    
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController)
    {
        picker.dismiss(animated: true, completion: nil)
        self._imagePickerInstalledApp = nil
    }
}
#endif

extension MyAppsViewController {
    private func presentSetProfileAlert(for installedApp: InstalledApp) {
        let picker = SelectProfileViewController(installedApp: installedApp)
        picker.onSelectProfile = { [weak self] profile in
            self?.setProfile(profile, for: installedApp)
        }
        picker.present(from: self)
    }

    private func setProfile(_ profile: ALTProvisioningProfile, for installedApp: InstalledApp) {
        ProfileManager.shared.setAssignedProfile(profile, for: installedApp.bundleIdentifier)
        let matchingCert = ProfileManager.shared.getMatchingCertificate(for: profile)
        let context = DatabaseManager.shared.viewContext
        context.performAndWait {
            installedApp.certificateSerialNumber = matchingCert?.serialNumber
            try? context.save()
        }
        self.resign(installedApp)
    }

    private func resetProfile(for installedApp: InstalledApp) {
        ProfileManager.shared.setAssignedProfile(nil, for: installedApp.bundleIdentifier)
        let context = DatabaseManager.shared.viewContext
        context.performAndWait {
            installedApp.certificateSerialNumber = nil
            try? context.save()
        }
        self.resign(installedApp)
    }
}
