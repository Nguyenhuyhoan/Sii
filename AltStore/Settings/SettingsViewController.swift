
//
//  SettingsViewController.swift
//  AltStore
//

@preconcurrency import UIKit
import SwiftUI
#if !os(tvOS)
import MessageUI
#endif
import Intents
#if !os(tvOS)
import IntentsUI
#endif

import SemanticVersion
import SideSign
import UniformTypeIdentifiers
@preconcurrency import Minimuxer
import MinimuxerCommon
import Combine

private enum SettingsAppearanceMode: Int, CaseIterable {
    case system = 0
    case light = 1
    case dark = 2

    private static let defaultsKey = "com.sidestore.settings.appearanceMode"

    static var current: SettingsAppearanceMode {
        get {
            let raw = UserDefaults.standard.integer(forKey: defaultsKey)
            return SettingsAppearanceMode(rawValue: raw) ?? .system
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: defaultsKey)
            if Thread.isMainThread {
                MainActor.assumeIsolated {
                    applyToAllWindows(newValue, animated: true)
                }
            } else {
                Task { @MainActor in
                    applyToAllWindows(newValue, animated: true)
                }
            }
        }
    }

    var title: String {
        switch self {
        case .system: return "Tự động"
        case .light: return "Sáng"
        case .dark: return "Tối"
        }
    }

    var badgeText: String {
        switch self {
        case .system: return "Theo hệ thống"
        case .light: return "Luôn Sáng"
        case .dark: return "Luôn Tối"
        }
    }

    var symbolName: String {
        switch self {
        case .system: return "iphone.gen3"
        case .light: return "sun.max.fill"
        case .dark: return "moon.stars.fill"
        }
    }

    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: return .unspecified
        case .light: return .light
        case .dark: return .dark
        }
    }

    var swiftUIColorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    @MainActor
    static func applyToAllWindows(_ mode: SettingsAppearanceMode = Self.current, animated: Bool = false) {
        let style = mode.interfaceStyle
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }

        for window in windows {
            if animated {
                UIView.transition(with: window, duration: 0.28, options: [.transitionCrossDissolve, .allowAnimatedContent]) {
                    window.overrideUserInterfaceStyle = style
                }
            } else {
                window.overrideUserInterfaceStyle = style
            }
        }
    }
}

private struct CSSTheme {
    private static func dynamicColor(light: UIColor, dark: UIColor) -> UIColor {
        return UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        }
    }

    static let alwaysWhite = UIColor.white

    static let white = dynamicColor(
        light: .white,
        dark: UIColor(red: 27/255, green: 31/255, blue: 48/255, alpha: 1.0)
    )

    static let pureBlack = dynamicColor(
        light: UIColor(red: 15/255, green: 20/255, blue: 32/255, alpha: 1.0),
        dark: UIColor(red: 243/255, green: 246/255, blue: 252/255, alpha: 1.0)
    )

    static let mutedText = dynamicColor(
        light: UIColor(red: 82/255, green: 92/255, blue: 112/255, alpha: 1.0),
        dark: UIColor(red: 175/255, green: 186/255, blue: 210/255, alpha: 1.0)
    )

    static let light = dynamicColor(
        light: UIColor(red: 245/255, green: 248/255, blue: 255/255, alpha: 1.0),
        dark: UIColor(red: 36/255, green: 42/255, blue: 62/255, alpha: 1.0)
    )

    static let border = dynamicColor(
        light: UIColor(red: 220/255, green: 226/255, blue: 236/255, alpha: 1.0),
        dark: UIColor(white: 1.0, alpha: 0.11)
    )

    static let innerBorder = dynamicColor(
        light: UIColor(red: 222/255, green: 229/255, blue: 240/255, alpha: 1.0),
        dark: UIColor(white: 1.0, alpha: 0.09)
    )

    static let blue = dynamicColor(
        light: UIColor(red: 0/255, green: 122/255, blue: 255/255, alpha: 1.0),
        dark: UIColor(red: 64/255, green: 156/255, blue: 255/255, alpha: 1.0)
    )
    static let purple = dynamicColor(
        light: UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 1.0),
        dark: UIColor(red: 162/255, green: 120/255, blue: 248/255, alpha: 1.0)
    )
    static let indigo = dynamicColor(
        light: UIColor(red: 88/255, green: 86/255, blue: 214/255, alpha: 1.0),
        dark: UIColor(red: 130/255, green: 128/255, blue: 255/255, alpha: 1.0)
    )
    static let teal = dynamicColor(
        light: UIColor(red: 20/255, green: 155/255, blue: 178/255, alpha: 1.0),
        dark: UIColor(red: 52/255, green: 205/255, blue: 228/255, alpha: 1.0)
    )
    static let orange = dynamicColor(
        light: UIColor(red: 245/255, green: 122/255, blue: 16/255, alpha: 1.0),
        dark: UIColor(red: 255/255, green: 154/255, blue: 56/255, alpha: 1.0)
    )
    static let green = dynamicColor(
        light: UIColor(red: 36/255, green: 162/255, blue: 68/255, alpha: 1.0),
        dark: UIColor(red: 56/255, green: 212/255, blue: 96/255, alpha: 1.0)
    )
    static let red = dynamicColor(
        light: UIColor(red: 220/255, green: 53/255, blue: 69/255, alpha: 1.0),
        dark: UIColor(red: 255/255, green: 88/255, blue: 104/255, alpha: 1.0)
    )
    static let magenta = dynamicColor(
        light: UIColor(red: 228/255, green: 30/255, blue: 99/255, alpha: 1.0),
        dark: UIColor(red: 255/255, green: 82/255, blue: 142/255, alpha: 1.0)
    )
    static let dark = pureBlack

    static let bgGradientStartColor = dynamicColor(
        light: UIColor(red: 243/255, green: 226/255, blue: 255/255, alpha: 1.0),
        dark: UIColor(red: 17/255, green: 19/255, blue: 31/255, alpha: 1.0)
    )
    static let bgGradientEndColor = dynamicColor(
        light: UIColor(red: 224/255, green: 246/255, blue: 255/255, alpha: 1.0),
        dark: UIColor(red: 12/255, green: 23/255, blue: 38/255, alpha: 1.0)
    )

    static let heroStartColor = dynamicColor(
        light: UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 0.95),
        dark: UIColor(red: 22/255, green: 106/255, blue: 228/255, alpha: 0.92)
    )
    static let heroEndColor = dynamicColor(
        light: UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 0.92),
        dark: UIColor(red: 98/255, green: 54/255, blue: 184/255, alpha: 0.90)
    )

    static let cardShadowColor = dynamicColor(
        light: UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 1.0),
        dark: UIColor.black
    )

    static func cg(_ color: UIColor, for traits: UITraitCollection) -> CGColor {
        return color.resolvedColor(with: traits).cgColor
    }

    static let cornerRadius: CGFloat = 18.0
    static let innerCornerRadius: CGFloat = 14.0

    static let suiPrimary = SwiftUI.Color(uiColor: blue)
    static let suiSecondary = SwiftUI.Color(uiColor: purple)
    static let suiGreen = SwiftUI.Color(uiColor: green)
    static let suiRed = SwiftUI.Color(uiColor: red)
    static let suiPureBlack = SwiftUI.Color(uiColor: pureBlack)
    static let suiMutedText = SwiftUI.Color(uiColor: mutedText)
    static let suiCardBackground = SwiftUI.Color(uiColor: white)
    static let suiInnerRowBackground = SwiftUI.Color(uiColor: light)
    static let suiBorder = SwiftUI.Color(uiColor: border)
    static let suiInnerBorder = SwiftUI.Color(uiColor: innerBorder)

    static var suiPageGradient: LinearGradient {
        LinearGradient(
            colors: [
                SwiftUI.Color(uiColor: bgGradientStartColor),
                SwiftUI.Color(uiColor: bgGradientEndColor)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

private final class CSSGradientBackgroundView: UIView {
    override class var layerClass: AnyClass {
        return CAGradientLayer.self
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupGradient()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupGradient()
    }

    func refreshGradientColors() {
        guard let gradientLayer = self.layer as? CAGradientLayer else { return }
        gradientLayer.colors = [
            CSSTheme.cg(CSSTheme.bgGradientStartColor, for: traitCollection),
            CSSTheme.cg(CSSTheme.bgGradientEndColor, for: traitCollection)
        ]
    }

    private func setupGradient() {
        guard let gradientLayer = self.layer as? CAGradientLayer else { return }
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        refreshGradientColors()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true {
            refreshGradientColors()
        }
    }
}

private final class AppearanceSelectorTableViewCell: UITableViewCell {
    static let reuseIdentifier = "AppearanceSelectorTableViewCell"

    var onSelectMode: ((SettingsAppearanceMode) -> Void)?
    var onToggleExpanded: (() -> Void)?

    let cardView = UIView()
    private let iconBadge = UIView()
    private let iconView = UIImageView()
    private let descriptionLabel = UILabel()
    private let modeBadgeLabel = UILabel()
    private let toggleButton = UIButton(type: .system)
    private let buttonsStack = UIStackView()
    private let bottomSeparator = UIView()
    private var optionButtons: [SettingsAppearanceMode: UIButton] = [:]
    private var isExpandedState: Bool = false

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }

    private func setupUI() {
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = CSSTheme.white
        cardView.layer.cornerCurve = .continuous
        cardView.clipsToBounds = true
        contentView.addSubview(cardView)

        iconBadge.translatesAutoresizingMaskIntoConstraints = false
        iconBadge.backgroundColor = CSSTheme.indigo.withAlphaComponent(0.16)
        iconBadge.layer.cornerRadius = 7.5
        iconBadge.layer.borderWidth = 1.0

        iconView.translatesAutoresizingMaskIntoConstraints = false
        let symCfg = UIImage.SymbolConfiguration(pointSize: 13.5, weight: .bold)
        iconView.image = UIImage(systemName: "circle.lefthalf.filled", withConfiguration: symCfg)
        iconView.tintColor = CSSTheme.indigo
        iconBadge.addSubview(iconView)

        descriptionLabel.translatesAutoresizingMaskIntoConstraints = false
        descriptionLabel.text = "Giao diện"
        descriptionLabel.font = UIFont.systemFont(ofSize: 15.5, weight: .bold)
        descriptionLabel.textColor = CSSTheme.pureBlack

        modeBadgeLabel.translatesAutoresizingMaskIntoConstraints = false
        modeBadgeLabel.font = UIFont.systemFont(ofSize: 11, weight: .bold)
        modeBadgeLabel.layer.cornerRadius = 10
        modeBadgeLabel.layer.borderWidth = 1.0
        modeBadgeLabel.clipsToBounds = true

        toggleButton.translatesAutoresizingMaskIntoConstraints = false
        toggleButton.titleLabel?.font = UIFont.systemFont(ofSize: 11.5, weight: .bold)
        toggleButton.tintColor = CSSTheme.alwaysWhite
        toggleButton.setTitleColor(CSSTheme.alwaysWhite, for: .normal)
        toggleButton.layer.cornerRadius = 12
        toggleButton.layer.shadowOffset = CGSize(width: 0, height: 2)
        toggleButton.layer.shadowRadius = 4
        toggleButton.layer.shadowOpacity = 0.25
        toggleButton.addTarget(self, action: #selector(toggleTapped), for: .touchUpInside)

        let spacer = UIView()
        spacer.translatesAutoresizingMaskIntoConstraints = false

        let topRow = UIStackView(arrangedSubviews: [iconBadge, descriptionLabel, spacer, modeBadgeLabel, toggleButton])
        topRow.translatesAutoresizingMaskIntoConstraints = false
        topRow.axis = .horizontal
        topRow.alignment = .center
        topRow.spacing = 10
        topRow.setCustomSpacing(12, after: iconBadge)
        topRow.setCustomSpacing(8, after: modeBadgeLabel)

        buttonsStack.translatesAutoresizingMaskIntoConstraints = false
        buttonsStack.axis = .horizontal
        buttonsStack.distribution = .fillEqually
        buttonsStack.spacing = 8

        for mode in SettingsAppearanceMode.allCases {
            let btn = UIButton(type: .system)
            btn.tag = mode.rawValue
            btn.translatesAutoresizingMaskIntoConstraints = false
            btn.layer.cornerRadius = 12.5
            btn.layer.cornerCurve = .continuous
            btn.layer.borderWidth = 1.15
            btn.titleLabel?.font = UIFont.systemFont(ofSize: 13.5, weight: .bold)
            btn.addTarget(self, action: #selector(modeButtonTapped(_:)), for: .touchUpInside)
            optionButtons[mode] = btn
            buttonsStack.addArrangedSubview(btn)
        }

        bottomSeparator.translatesAutoresizingMaskIntoConstraints = false
        bottomSeparator.backgroundColor = CSSTheme.border

        cardView.addSubview(topRow)
        cardView.addSubview(buttonsStack)
        cardView.addSubview(bottomSeparator)

        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            iconBadge.widthAnchor.constraint(equalToConstant: 28),
            iconBadge.heightAnchor.constraint(equalToConstant: 28),
            iconView.centerXAnchor.constraint(equalTo: iconBadge.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconBadge.centerYAnchor),

            modeBadgeLabel.heightAnchor.constraint(equalToConstant: 21),
            toggleButton.heightAnchor.constraint(equalToConstant: 24),

            topRow.topAnchor.constraint(equalTo: cardView.topAnchor),
            topRow.heightAnchor.constraint(equalToConstant: 50),
            topRow.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            topRow.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),

            buttonsStack.topAnchor.constraint(equalTo: topRow.bottomAnchor, constant: 2),
            buttonsStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 14),
            buttonsStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -14),
            buttonsStack.heightAnchor.constraint(equalToConstant: 40),

            bottomSeparator.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 56),
            bottomSeparator.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),
            bottomSeparator.bottomAnchor.constraint(equalTo: cardView.bottomAnchor),
            bottomSeparator.heightAnchor.constraint(equalToConstant: 1.0)
        ])

        refreshAppearance(selected: SettingsAppearanceMode.current, isExpanded: false, isFirstRow: true, isLastRow: false)
    }

    @objc private func toggleTapped() {
        #if !os(tvOS)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
        onToggleExpanded?()
    }

    @objc private func modeButtonTapped(_ sender: UIButton) {
        guard let mode = SettingsAppearanceMode(rawValue: sender.tag) else { return }
        #if !os(tvOS)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
        UIView.animate(withDuration: 0.16, delay: 0, options: [.curveEaseOut]) {
            sender.transform = CGAffineTransform(scaleX: 0.96, y: 0.96)
        } completion: { _ in
            UIView.animate(withDuration: 0.22, delay: 0, usingSpringWithDamping: 0.65, initialSpringVelocity: 0.5) {
                sender.transform = .identity
            }
        }
        refreshAppearance(
            selected: mode,
            isExpanded: isExpandedState,
            isFirstRow: cardView.layer.maskedCorners.contains(.layerMinXMinYCorner),
            isLastRow: bottomSeparator.isHidden
        )
        onSelectMode?(mode)
    }

    func refreshAppearance(selected: SettingsAppearanceMode, isExpanded: Bool, isFirstRow: Bool = true, isLastRow: Bool = false) {
        self.isExpandedState = isExpanded

        cardView.backgroundColor = CSSTheme.white
        cardView.layer.backgroundColor = CSSTheme.cg(CSSTheme.white, for: traitCollection)

        var corners: CACornerMask = []
        if isFirstRow && isLastRow {
            corners = [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        } else if isFirstRow {
            corners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        } else if isLastRow {
            corners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        }
        cardView.layer.cornerRadius = corners.isEmpty ? 0 : CSSTheme.cornerRadius
        cardView.layer.maskedCorners = corners
        bottomSeparator.backgroundColor = CSSTheme.border
        bottomSeparator.isHidden = isLastRow

        iconBadge.backgroundColor = CSSTheme.indigo.withAlphaComponent(0.16)
        iconBadge.layer.borderColor = CSSTheme.cg(CSSTheme.indigo.withAlphaComponent(0.32), for: traitCollection)
        iconView.tintColor = CSSTheme.indigo
        descriptionLabel.textColor = CSSTheme.pureBlack

        modeBadgeLabel.text = "  \(selected.badgeText)  "
        modeBadgeLabel.textColor = CSSTheme.purple
        modeBadgeLabel.backgroundColor = CSSTheme.purple.withAlphaComponent(0.14)
        modeBadgeLabel.layer.borderColor = CSSTheme.cg(CSSTheme.purple.withAlphaComponent(0.30), for: traitCollection)

        let eyeSymbol = isExpanded ? "eye.slash.fill" : "eye.fill"
        let eyeConfig = UIImage.SymbolConfiguration(pointSize: 10.5, weight: .bold)
        toggleButton.setImage(UIImage(systemName: eyeSymbol, withConfiguration: eyeConfig), for: .normal)
        toggleButton.setTitle(isExpanded ? "  Ẩn ▲  " : "  Hiện ▼  ", for: .normal)
        toggleButton.backgroundColor = isExpanded ? CSSTheme.purple : CSSTheme.blue
        toggleButton.layer.shadowColor = CSSTheme.cg(isExpanded ? CSSTheme.purple : CSSTheme.blue, for: traitCollection)

        buttonsStack.alpha = isExpanded ? 1.0 : 0.0
        buttonsStack.isUserInteractionEnabled = isExpanded

        for (mode, btn) in optionButtons {
            let isSelected = (mode == selected)
            let symConfig = UIImage.SymbolConfiguration(pointSize: 12.5, weight: .bold)
            let image = UIImage(systemName: mode.symbolName, withConfiguration: symConfig)
            btn.setImage(image, for: .normal)
            btn.setTitle("  \(mode.title)", for: .normal)

            let activeTint: UIColor = {
                switch mode {
                case .system: return CSSTheme.blue
                case .light: return CSSTheme.orange
                case .dark: return CSSTheme.purple
                }
            }()

            if isSelected {
                btn.backgroundColor = activeTint
                btn.tintColor = CSSTheme.alwaysWhite
                btn.setTitleColor(CSSTheme.alwaysWhite, for: .normal)
                btn.layer.borderColor = CSSTheme.cg(activeTint, for: traitCollection)
                btn.layer.shadowColor = CSSTheme.cg(activeTint, for: traitCollection)
                btn.layer.shadowOffset = CGSize(width: 0, height: 3)
                btn.layer.shadowRadius = 6
                btn.layer.shadowOpacity = 0.32
            } else {
                btn.backgroundColor = CSSTheme.light
                btn.tintColor = activeTint
                btn.setTitleColor(CSSTheme.pureBlack, for: .normal)
                btn.layer.borderColor = CSSTheme.cg(CSSTheme.innerBorder, for: traitCollection)
                btn.layer.shadowOpacity = 0.0
            }
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true {
            refreshAppearance(
                selected: SettingsAppearanceMode.current,
                isExpanded: isExpandedState,
                isFirstRow: cardView.layer.maskedCorners.contains(.layerMinXMinYCorner),
                isLastRow: bottomSeparator.isHidden
            )
        }
    }
}

private enum SettingsAnisetteDefaultsHelper {
    static var currentServerURL: String {
        let defaults = UserDefaults.standard
        if defaults.textServer,
           let textInput = defaults.textInputAnisetteURL?.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines),
           !textInput.isEmpty {
            return textInput
        }
        if let custom = defaults.customAnisetteURL?.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines),
           !custom.isEmpty {
            return custom
        }
        let menuURL = defaults.menuAnisetteURL.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        if !menuURL.isEmpty {
            return menuURL
        }
        return AppConstants.Anisette.Servers.defaultServerURL
    }

    static func selectServerFromList(_ url: String) {
        let trimmed = url.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let defaults = UserDefaults.standard
        defaults.useOnDeviceAnisette = false
        defaults.textServer = false
        defaults.customAnisetteURL = nil
        defaults.menuAnisetteURL = trimmed
        defaults.textInputAnisetteURL = trimmed
        defaults.synchronize()
    }

    static func setCustomServerURL(_ url: String) {
        let trimmed = url.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let defaults = UserDefaults.standard
        defaults.useOnDeviceAnisette = false
        defaults.textServer = false
        defaults.customAnisetteURL = trimmed
        defaults.menuAnisetteURL = trimmed
        defaults.textInputAnisetteURL = trimmed
        defaults.synchronize()
    }
}

private struct SettingsBounceButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some SwiftUI.View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(.spring(response: 0.26, dampingFraction: 0.68), value: configuration.isPressed)
    }
}

private struct SettingsSkySectionCard<Content: SwiftUI.View>: SwiftUI.View {
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    let icon: String
    let color: SwiftUI.Color
    var statusOK: Bool? = nil
    var trailingView: AnyView? = nil
    var footerText: String? = nil
    @ViewBuilder let content: Content

    var body: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                            .fill(color.opacity(0.16))
                            .frame(width: 22, height: 22)
                        SwiftUI.Image(systemName: icon)
                            .font(.system(size: 11.5, weight: .heavy))
                            .foregroundColor(color)
                    }

                    SwiftUI.Text(title.uppercased())
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .foregroundColor(CSSTheme.suiPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    if let statusOK = statusOK {
                        SwiftUI.Image(systemName: statusOK ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(statusOK ? CSSTheme.suiGreen : CSSTheme.suiRed)
                            .animation(.spring(), value: statusOK)
                    }

                    Spacer(minLength: 4)

                    if let trailingView = trailingView {
                        trailingView
                    }
                }

                RoundedRectangle(cornerRadius: 1.75)
                    .fill(
                        LinearGradient(
                            colors: [CSSTheme.suiPrimary, CSSTheme.suiSecondary],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: 38, height: 3.5)
            }
            .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 10) {
                content
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CSSTheme.suiCardBackground)
            .clipShape(RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous)
                    .stroke(CSSTheme.suiBorder, lineWidth: 1.1)
            )
            .shadow(
                color: colorScheme == .dark ? SwiftUI.Color.black.opacity(0.32) : CSSTheme.suiPrimary.opacity(0.09),
                radius: 14,
                x: 0,
                y: 6
            )

            if let footerText = footerText {
                SwiftUI.Text(footerText)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(CSSTheme.suiMutedText)
                    .padding(.horizontal, 6)
                    .padding(.top, 2)
            }
        }
    }
}

private enum SettingsAnisetteFilterMode: String, CaseIterable {
    case all = "Tất cả"
    case goodOnly = "Máy chủ tốt"
}

@MainActor
private final class SettingsAnisetteViewModel: ObservableObject {
    @Published var isAnisetteOK: Bool = true
    @Published var selectedAnisetteServerURL: String = SettingsAnisetteDefaultsHelper.currentServerURL
    @Published var currentServerHost: String = ""
    @Published var anisetteDetail: String = ""
    @Published var servers: [AnisetteServerItem] = []
    @Published var goodRecords: [String: GoodAnisetteServerRecord] = [:]
    @Published var isLoading: Bool = false
    @Published var lastSyncDate: Date? = GoodAnisetteRegistryManager.shared.lastRemoteFetchDate
    @Published var nowDate: Date = Date()
    @Published var feedbackBanner: (message: String, isSuccess: Bool)? = nil

    private var baseServers: [AnisetteServerItem] = []
    private var lastCustomPrefix: String = "Máy chủ tùy chỉnh"
    private var cancellables = Set<AnyCancellable>()
    private var feedbackHideTask: Task<Void, Never>?

    init() {
        UserDefaults.standard.useOnDeviceAnisette = false
        UserDefaults.standard.disableAnisetteRotation = true
        goodRecords = GoodAnisetteRegistryManager.shared.allMergedGoodRecords()
        lastSyncDate = GoodAnisetteRegistryManager.shared.lastRemoteFetchDate
        updateInstantStatus()

        NotificationCenter.default.publisher(for: .goodAnisetteRegistryDidUpdate)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.syncFromGoodRegistryAndResort()
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .anisetteActiveServerDidChange)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateInstantStatus()
                self?.syncFromGoodRegistryAndResort()
            }
            .store(in: &cancellables)

        Timer.publish(every: 30.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] tickDate in
                self?.nowDate = tickDate
                self?.updateInstantStatus()
            }
            .store(in: &cancellables)
    }

    var currentGoodRecord: GoodAnisetteServerRecord? {
        goodRecord(for: selectedAnisetteServerURL)
    }

    var goodServersCount: Int {
        servers.reduce(into: 0) { count, srv in
            if goodRecord(for: srv.address) != nil {
                count += 1
            }
        }
    }

    var bestGoodServer: AnisetteServerItem? {
        servers.first { goodRecord(for: $0.address) != nil }
    }

    var lastSyncSummaryText: String {
        if isLoading {
            return "Đang đồng bộ danh sách máy chủ tốt..."
        }
        guard let syncDate = lastSyncDate else {
            return "Dùng dữ liệu đã lưu trên máy"
        }
        let elapsed = Int(nowDate.timeIntervalSince(syncDate))
        if elapsed < 60 {
            return "Đã đồng bộ vừa xong"
        }
        if elapsed < 3600 {
            return "Đồng bộ \(max(1, elapsed / 60)) phút trước"
        }
        return "Đồng bộ \(elapsed / 3600) tiếng trước"
    }

    func goodRecord(for address: String) -> GoodAnisetteServerRecord? {
        let key = GoodAnisetteRegistryManager.normalizeServerKey(address)
        guard !key.isEmpty else { return nil }
        return goodRecords[key]
    }

    func isSelectedServer(_ address: String) -> Bool {
        let currentKey = GoodAnisetteRegistryManager.normalizeServerKey(selectedAnisetteServerURL)
        let targetKey = GoodAnisetteRegistryManager.normalizeServerKey(address)
        return !currentKey.isEmpty && currentKey == targetKey
    }

    func isBestGoodServer(_ server: AnisetteServerItem) -> Bool {
        guard let best = bestGoodServer else { return false }
        return GoodAnisetteRegistryManager.normalizeServerKey(best.address)
            == GoodAnisetteRegistryManager.normalizeServerKey(server.address)
    }

    func statusText(for serverAddress: String) -> String {
        let rec = goodRecord(for: serverAddress)
        return GoodAnisetteRegistryManager.formatVietnameseStatus(for: rec, now: nowDate)
    }

    func updateInstantStatus() {
        if UserDefaults.standard.useOnDeviceAnisette {
            UserDefaults.standard.useOnDeviceAnisette = false
        }
        if !UserDefaults.standard.disableAnisetteRotation {
            UserDefaults.standard.disableAnisetteRotation = true
        }

        let selectedURL = SettingsAnisetteDefaultsHelper.currentServerURL
        selectedAnisetteServerURL = selectedURL
        let serverHost = URL(string: selectedURL)?.host ?? selectedURL
        currentServerHost = serverHost

        let rec = goodRecord(for: selectedURL)
        isAnisetteOK = (rec != nil)
        anisetteDetail = GoodAnisetteRegistryManager.formatVietnameseStatus(for: rec, now: nowDate)
    }

    func selectAnisetteServerURL(_ urlString: String, isCustom: Bool = false, displayName: String? = nil) {
        let trimmed = urlString.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if isCustom {
            SettingsAnisetteDefaultsHelper.setCustomServerURL(trimmed)
        } else {
            SettingsAnisetteDefaultsHelper.selectServerFromList(trimmed)
        }
        UserDefaults.standard.useOnDeviceAnisette = false

        SideSign.AnisetteDataManager.shared.clearCache()
        Task {
            await AnisetteServersManager.shared.promoteWorkingServerAsCurrent(trimmed)
            await AnisetteProvider.invalidateHotCache()
        }
        NotificationCenter.default.post(
            name: .anisetteActiveServerDidChange,
            object: nil,
            userInfo: ["address": trimmed, "name": displayName ?? (URL(string: trimmed)?.host ?? trimmed)]
        )

        #if !os(tvOS)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif

        updateInstantStatus()
        reapplyMergeAndSort()

        let label = displayName ?? (URL(string: trimmed)?.host ?? trimmed)
        showFeedback("Đã chuyển sang máy chủ: \(label)", isSuccess: true)
    }

    func selectBestGoodServer() {
        guard let best = bestGoodServer else {
            showFeedback("Chưa có máy chủ tốt nào trong danh sách.", isSuccess: false)
            return
        }
        selectAnisetteServerURL(best.address, isCustom: false, displayName: best.name)
    }

    func normalizeAndValidateCustomURL(_ rawInput: String) -> String? {
        var cleaned = rawInput.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        if !cleaned.lowercased().hasPrefix("http://") && !cleaned.lowercased().hasPrefix("https://") {
            cleaned = "https://\(cleaned)"
        }
        while cleaned.hasSuffix("/") {
            cleaned.removeLast()
        }
        guard let url = URL(string: cleaned),
              let host = url.host,
              !host.isEmpty,
              (host.contains(".") || host.lowercased() == "localhost") else {
            return nil
        }
        return cleaned
    }

    func loadCachedAndSync(customPrefix: String) async {
        lastCustomPrefix = customPrefix
        goodRecords = GoodAnisetteRegistryManager.shared.allMergedGoodRecords()
        lastSyncDate = GoodAnisetteRegistryManager.shared.lastRemoteFetchDate
        let local = await AnisetteServersManager.shared.loadLocalServers().filter { !$0.isHidden }
        baseServers = local
        reapplyMergeAndSort()
        updateInstantStatus()

        await refreshAllFromRemote(customPrefix: customPrefix, showToast: false)
    }

    func refreshAllFromRemote(customPrefix: String, showToast: Bool = true) async {
        guard !isLoading else { return }
        lastCustomPrefix = customPrefix
        isLoading = true
        defer { isLoading = false }

        async let registryTask = GoodAnisetteRegistryManager.shared.refreshFromRawRemote()
        async let serversTask: [AnisetteServerItem]? = try? await AnisetteServersManager.shared.syncWithRemote()

        let (mergedGood, syncedServers) = await (registryTask, serversTask)
        goodRecords = mergedGood
        lastSyncDate = GoodAnisetteRegistryManager.shared.lastRemoteFetchDate ?? Date()
        nowDate = Date()

        if let synced = syncedServers {
            baseServers = synced.filter { !$0.isHidden }
        } else {
            baseServers = await AnisetteServersManager.shared.loadLocalServers().filter { !$0.isHidden }
        }

        reapplyMergeAndSort()
        updateInstantStatus()

        if showToast {
            showFeedback("Đã cập nhật \(goodServersCount) máy chủ tốt từ maychutot.txt", isSuccess: true)
        }
    }

    func reloadCurrentSelection(customPrefix: String) async {
        lastCustomPrefix = customPrefix
        goodRecords = GoodAnisetteRegistryManager.shared.allMergedGoodRecords()
        baseServers = await AnisetteServersManager.shared.loadLocalServers().filter { !$0.isHidden }
        reapplyMergeAndSort()
        updateInstantStatus()
    }

    func cancelBackgroundTasks() {
        feedbackHideTask?.cancel()
        feedbackHideTask = nil
    }

    private func syncFromGoodRegistryAndResort() {
        goodRecords = GoodAnisetteRegistryManager.shared.allMergedGoodRecords()
        lastSyncDate = GoodAnisetteRegistryManager.shared.lastRemoteFetchDate
        nowDate = Date()
        reapplyMergeAndSort()
        updateInstantStatus()
    }

    private func showFeedback(_ message: String, isSuccess: Bool) {
        feedbackHideTask?.cancel()
        feedbackBanner = (message, isSuccess)
        feedbackHideTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard let self, !Task.isCancelled else { return }
            self.feedbackBanner = nil
        }
    }

    private func reapplyMergeAndSort() {
        servers = mergeAndSortServers(baseServers, customPrefix: lastCustomPrefix)
    }

    private func isBetterGoodServer(
        lhsRec: GoodAnisetteServerRecord,
        than rhsRec: GoodAnisetteServerRecord
    ) -> Bool {
        if lhsRec.isLocallyVerifiedInSession != rhsRec.isLocallyVerifiedInSession {
            return lhsRec.isLocallyVerifiedInSession
        }

        return lhsRec.checkedAt > rhsRec.checkedAt
    }

    private func mergeAndSortServers(_ items: [AnisetteServerItem], customPrefix: String) -> [AnisetteServerItem] {
        var combined: [AnisetteServerItem] = []
        var seenKeys = Set<String>()

        func appendIfNew(_ item: AnisetteServerItem) {
            let key = GoodAnisetteRegistryManager.normalizeServerKey(item.address)
            guard !key.isEmpty, !seenKeys.contains(key) else { return }
            seenKeys.insert(key)
            combined.append(item)
        }

        let seedItems: [AnisetteServerItem] = items.isEmpty
            ? [
                AnisetteServerItem(
                    name: "SideStore (New)",
                    address: AppConstants.Anisette.Servers.defaultServerURL,
                    isHidden: false
                )
            ]
            : items

        for item in seedItems {
            appendIfNew(item)
        }

        let sortedGoodExtras = goodRecords.values.sorted { lhs, rhs in
            if lhs.isLocallyVerifiedInSession != rhs.isLocallyVerifiedInSession {
                return lhs.isLocallyVerifiedInSession
            }
            return lhs.checkedAt > rhs.checkedAt
        }
        for rec in sortedGoodExtras {
            let host = URL(string: rec.address)?.host ?? rec.address
            appendIfNew(AnisetteServerItem(name: host, address: rec.address, isHidden: false))
        }

        let current = SettingsAnisetteDefaultsHelper.currentServerURL.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        if !current.isEmpty {
            let currentKey = GoodAnisetteRegistryManager.normalizeServerKey(current)
            if !seenKeys.contains(currentKey) {
                let host = URL(string: current)?.host ?? current
                appendIfNew(AnisetteServerItem(name: "\(customPrefix) (\(host))", address: current, isHidden: false))
            }
        }

        let indexed = combined.enumerated().map { (index: $0.offset, item: $0.element) }
        let sorted = indexed.sorted { lhs, rhs in
            let lKey = GoodAnisetteRegistryManager.normalizeServerKey(lhs.item.address)
            let rKey = GoodAnisetteRegistryManager.normalizeServerKey(rhs.item.address)
            let lRec = goodRecords[lKey]
            let rRec = goodRecords[rKey]

            switch (lRec, rRec) {
            case (let lr?, let rr?):
                if isBetterGoodServer(lhsRec: lr, than: rr) {
                    return true
                }
                if isBetterGoodServer(lhsRec: rr, than: lr) {
                    return false
                }
                return lhs.index < rhs.index
            case (.some, .none):
                return true
            case (.none, .some):
                return false
            case (.none, .none):
                return lhs.index < rhs.index
            }
        }

        return sorted.map { $0.item }
    }
}

private struct SettingsAnisetteSheetView: SwiftUI.View {
    @StateObject private var vm = SettingsAnisetteViewModel()
    @State private var customServerInput: String = ""
    @State private var customInputError: String? = nil
    @State private var filterMode: SettingsAnisetteFilterMode = .all
    @Environment(\.dismiss) private var dismiss
    var onDismiss: (() -> Void)? = nil

    private let customServerPrefix = "Máy chủ tùy chỉnh"

    private var suiOrange: SwiftUI.Color {
        SwiftUI.Color(uiColor: CSSTheme.orange)
    }

    private var filteredServers: [AnisetteServerItem] {
        switch filterMode {
        case .all:
            return vm.servers
        case .goodOnly:
            return vm.servers.filter { vm.goodRecord(for: $0.address) != nil }
        }
    }

    var body: some SwiftUI.View {
        NavigationView {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    statusSummaryCard

                    if let banner = vm.feedbackBanner {
                        HStack(spacing: 8) {
                            SwiftUI.Image(systemName: banner.isSuccess ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(banner.isSuccess ? CSSTheme.suiGreen : suiOrange)
                            SwiftUI.Text(banner.message)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(CSSTheme.suiPureBlack)
                            Spacer()
                        }
                        .padding(11)
                        .background((banner.isSuccess ? CSSTheme.suiGreen : suiOrange).opacity(0.14))
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .stroke((banner.isSuccess ? CSSTheme.suiGreen : suiOrange).opacity(0.35), lineWidth: 1)
                        )
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    SettingsSkySectionCard(
                        title: "CHỌN MÁY CHỦ ANISETTE",
                        icon: "server.rack",
                        color: CSSTheme.suiSecondary,
                        trailingView: AnyView(refreshHeaderButton)
                    ) {
                        quickActionsBar

                        if filteredServers.isEmpty {
                            VStack(spacing: 8) {
                                SwiftUI.Image(systemName: "tray")
                                    .font(.system(size: 24, weight: .semibold))
                                    .foregroundColor(CSSTheme.suiMutedText)
                                SwiftUI.Text("Chưa có máy chủ tốt nào được ghi nhận")
                                    .font(.system(size: 13.5, weight: .bold))
                                    .foregroundColor(CSSTheme.suiPureBlack)
                                SwiftUI.Button {
                                    filterMode = .all
                                } label: {
                                    SwiftUI.Text("Hiển thị tất cả máy chủ")
                                        .font(.system(size: 12.5, weight: .bold))
                                        .foregroundColor(CSSTheme.suiPrimary)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(CSSTheme.suiPrimary.opacity(0.14))
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(SettingsBounceButtonStyle())
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(CSSTheme.suiInnerRowBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        } else {
                            VStack(spacing: 8) {
                                ForEach(filteredServers) { server in
                                    serverRowView(for: server)
                                }
                            }
                        }

                        Divider().padding(.vertical, 2)

                        customServerInputSection
                    }
                }
                .padding(16)
                .animation(.easeInOut(duration: 0.2), value: vm.feedbackBanner?.message)
            }
            .background(CSSTheme.suiPageGradient.ignoresSafeArea())
            .navigationTitle("Máy Chủ Anisette")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 6) {
                        SwiftUI.Image(systemName: "server.rack")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(CSSTheme.suiPrimary)
                        SwiftUI.Text("Máy Chủ Anisette")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(CSSTheme.suiPrimary)
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    SwiftUI.Button("Xong") {
                        vm.cancelBackgroundTasks()
                        onDismiss?()
                        dismiss()
                    }
                    .font(.headline)
                    .foregroundColor(CSSTheme.suiPrimary)
                }
            }
            .task {
                vm.updateInstantStatus()
                await vm.loadCachedAndSync(customPrefix: customServerPrefix)
            }
        }
        .preferredColorScheme(SettingsAppearanceMode.current.swiftUIColorScheme)
        .onDisappear {
            vm.cancelBackgroundTasks()
            onDismiss?()
        }
    }

    private var statusSummaryCard: some SwiftUI.View {
        let isGood = (vm.currentGoodRecord != nil)
        let accent = isGood ? CSSTheme.suiGreen : suiOrange

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(accent.opacity(0.16))
                        .frame(width: 48, height: 48)
                    SwiftUI.Image(systemName: isGood ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                        .font(.system(size: 23, weight: .bold))
                        .foregroundColor(accent)
                }

                VStack(alignment: .leading, spacing: 3) {
                    SwiftUI.Text(isGood ? "Máy Chủ Anisette Tốt" : "Máy Chủ Chưa Có Dữ Liệu")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(CSSTheme.suiPureBlack)
                        .lineLimit(1)

                    SwiftUI.Text(vm.currentServerHost)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(CSSTheme.suiPrimary)
                        .lineLimit(1)

                    SwiftUI.Text(vm.anisetteDetail)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(isGood ? CSSTheme.suiGreen : CSSTheme.suiMutedText)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(vm.goodServersCount > 0 ? CSSTheme.suiGreen : CSSTheme.suiMutedText)
                        .frame(width: 7, height: 7)
                    SwiftUI.Text("\(vm.goodServersCount)/\(vm.servers.count) máy chủ tốt")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(CSSTheme.suiPureBlack)
                }

                Spacer()

                SwiftUI.Text(vm.lastSyncSummaryText)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(CSSTheme.suiMutedText)
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(CSSTheme.suiInnerRowBackground)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .padding(14)
        .background(CSSTheme.suiCardBackground)
        .clipShape(RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CSSTheme.cornerRadius, style: .continuous)
                .stroke(isGood ? CSSTheme.suiGreen.opacity(0.35) : CSSTheme.suiBorder, lineWidth: 1.1)
        )
        .shadow(color: CSSTheme.suiPrimary.opacity(0.08), radius: 10, x: 0, y: 5)
    }

    private var refreshHeaderButton: some SwiftUI.View {
        SwiftUI.Button {
            Task {
                await vm.refreshAllFromRemote(customPrefix: customServerPrefix, showToast: true)
            }
        } label: {
            if vm.isLoading {
                ProgressView()
                    .tint(CSSTheme.suiPrimary)
                    .scaleEffect(0.85)
            } else {
                HStack(spacing: 4) {
                    SwiftUI.Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11.5, weight: .bold))
                    SwiftUI.Text("Cập nhật")
                        .font(.system(size: 11.5, weight: .bold))
                }
                .foregroundColor(CSSTheme.suiPrimary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4.5)
                .background(CSSTheme.suiPrimary.opacity(0.13))
                .clipShape(Capsule())
            }
        }
        .disabled(vm.isLoading)
        .buttonStyle(SettingsBounceButtonStyle())
    }

    private var quickActionsBar: some SwiftUI.View {
        VStack(spacing: 8) {
            if let best = vm.bestGoodServer {
                let alreadyOnBest = vm.isSelectedServer(best.address)
                if !alreadyOnBest {
                    SwiftUI.Button {
                        vm.selectBestGoodServer()
                    } label: {
                        HStack(spacing: 8) {
                            SwiftUI.Image(systemName: "bolt.shield.fill")
                                .font(.system(size: 15, weight: .bold))
                            VStack(alignment: .leading, spacing: 1) {
                                SwiftUI.Text("Chọn nhanh máy chủ tốt nhất")
                                    .font(.system(size: 13.5, weight: .heavy))
                                SwiftUI.Text(best.name)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .opacity(0.92)
                                    .lineLimit(1)
                            }
                            Spacer()
                            SwiftUI.Image(systemName: "chevron.right.circle.fill")
                                .font(.system(size: 16, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            LinearGradient(
                                colors: [CSSTheme.suiGreen, CSSTheme.suiPrimary],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .shadow(color: CSSTheme.suiGreen.opacity(0.30), radius: 5, x: 0, y: 3)
                    }
                    .buttonStyle(SettingsBounceButtonStyle())
                }
            }

            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    filterChip(mode: .all, count: vm.servers.count)
                    filterChip(mode: .goodOnly, count: vm.goodServersCount)
                }

                Spacer(minLength: 4)
            }
        }
    }

    private func filterChip(mode: SettingsAnisetteFilterMode, count: Int) -> some SwiftUI.View {
        let active = (filterMode == mode)
        return SwiftUI.Button {
            filterMode = mode
        } label: {
            SwiftUI.Text("\(mode.rawValue) (\(count))")
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(active ? .white : CSSTheme.suiPureBlack)
                .padding(.horizontal, 9.5)
                .padding(.vertical, 6)
                .background(active ? CSSTheme.suiPrimary : CSSTheme.suiInnerRowBackground)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(active ? CSSTheme.suiPrimary : CSSTheme.suiInnerBorder, lineWidth: 1)
                )
        }
        .buttonStyle(SettingsBounceButtonStyle())
    }

    private func serverRowView(for server: AnisetteServerItem) -> some SwiftUI.View {
        let goodRecord = vm.goodRecord(for: server.address)
        let isGood = (goodRecord != nil)
        let isSelected = vm.isSelectedServer(server.address)
        let isBest = vm.isBestGoodServer(server)
        let statusLineText = vm.statusText(for: server.address)

        return SwiftUI.Button {
            vm.selectAnisetteServerURL(server.address, isCustom: false, displayName: server.name)
            Task { await vm.reloadCurrentSelection(customPrefix: customServerPrefix) }
        } label: {
            HStack(alignment: .center, spacing: 11) {
                SwiftUI.Image(systemName: isSelected ? "checkmark.circle.fill" : (isGood ? "checkmark.shield.fill" : "globe"))
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(
                        isSelected
                        ? CSSTheme.suiPrimary
                        : (isGood ? CSSTheme.suiGreen : CSSTheme.suiSecondary.opacity(0.75))
                    )

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        SwiftUI.Text(server.name)
                            .font(.system(size: 14.8, weight: .bold))
                            .foregroundColor(CSSTheme.suiPureBlack)
                            .lineLimit(1)

                        if goodRecord?.isLocallyVerifiedInSession == true {
                            SwiftUI.Text("Vừa kiểm tra")
                                .font(.system(size: 10, weight: .heavy))
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2)
                                .background(CSSTheme.suiGreen.opacity(0.18))
                                .foregroundColor(CSSTheme.suiGreen)
                                .clipShape(Capsule())
                        } else if isBest {
                            SwiftUI.Text("Tốt nhất")
                                .font(.system(size: 10, weight: .heavy))
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2)
                                .background(CSSTheme.suiGreen.opacity(0.18))
                                .foregroundColor(CSSTheme.suiGreen)
                                .clipShape(Capsule())
                        }
                    }

                    SwiftUI.Text(server.address)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(CSSTheme.suiMutedText)
                        .lineLimit(1)

                    HStack(spacing: 4) {
                        SwiftUI.Image(systemName: isGood ? "checkmark.seal.fill" : "clock.badge.questionmark")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(isGood ? CSSTheme.suiGreen : CSSTheme.suiMutedText.opacity(0.85))
                        SwiftUI.Text(statusLineText)
                            .font(.system(size: 11.5, weight: isGood ? .semibold : .medium))
                            .foregroundColor(isGood ? CSSTheme.suiGreen : CSSTheme.suiMutedText)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 1)
                }

                Spacer(minLength: 4)

                if isSelected {
                    SwiftUI.Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(CSSTheme.suiGreen)
                }
            }
            .padding(12)
            .background(CSSTheme.suiInnerRowBackground)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(
                        isSelected
                        ? CSSTheme.suiPrimary.opacity(0.80)
                        : (isGood ? CSSTheme.suiGreen.opacity(0.45) : CSSTheme.suiInnerBorder),
                        lineWidth: isSelected ? 1.6 : 1.1
                    )
            )
        }
        .buttonStyle(SettingsBounceButtonStyle())
    }

    private var customServerInputSection: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                SwiftUI.Image(systemName: "link.badge.plus")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(CSSTheme.suiPrimary)
                SwiftUI.Text("Hoặc nhập URL máy chủ tùy chỉnh:")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(CSSTheme.suiPureBlack)
            }

            HStack(spacing: 8) {
                TextField(AppConstants.Anisette.Servers.defaultServerURL, text: $customServerInput)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(CSSTheme.suiPureBlack)
                    .keyboardType(.URL)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                    .padding(10)
                    .background(CSSTheme.suiInnerRowBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(customInputError != nil ? CSSTheme.suiRed.opacity(0.65) : CSSTheme.suiInnerBorder, lineWidth: 1)
                    )
                    .onChange(of: customServerInput) { _ in
                        if customInputError != nil {
                            customInputError = nil
                        }
                    }

                SwiftUI.Button {
                    guard let normalized = vm.normalizeAndValidateCustomURL(customServerInput) else {
                        customInputError = "URL không hợp lệ (ví dụ: https://ani.example.com)"
                        return
                    }
                    customInputError = nil
                    vm.selectAnisetteServerURL(normalized, isCustom: true)
                    Task { await vm.reloadCurrentSelection(customPrefix: customServerPrefix) }
                    customServerInput = ""
                } label: {
                    HStack(spacing: 4) {
                        SwiftUI.Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13.5, weight: .bold))
                        SwiftUI.Text("Lưu")
                            .font(.system(size: 14.5, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(CSSTheme.suiPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: CSSTheme.suiPrimary.opacity(0.35), radius: 5, x: 0, y: 3)
                }
                .buttonStyle(SettingsBounceButtonStyle())
            }

            if let errorText = customInputError {
                SwiftUI.Text(errorText)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(CSSTheme.suiRed)
            }
        }
    }
}

@MainActor
private final class SettingsPairingKeepAliveManager {
    static let shared = SettingsPairingKeepAliveManager()
    private var bgTask: UIBackgroundTaskIdentifier = .invalid
    private var isKeepAliveActive: Bool = false
    private var lifecycleCancellables = Set<AnyCancellable>()

    private init() {
        NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self = self, self.isKeepAliveActive else { return }
                self.refreshBackgroundTaskToken()
            }
            .store(in: &lifecycleCancellables)

        NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self = self, self.isKeepAliveActive else { return }
                self.refreshBackgroundTaskToken()
            }
            .store(in: &lifecycleCancellables)
    }

    func setKeepAlive(_ active: Bool) {
        guard isKeepAliveActive != active else { return }
        isKeepAliveActive = active
        if active {
            refreshBackgroundTaskToken()
        } else {
            endCurrentToken()
        }
    }

    private func refreshBackgroundTaskToken() {
        let oldTask = bgTask
        bgTask = UIApplication.shared.beginBackgroundTask(withName: "com.sidestore.settings.wirelessPairing.keepAlive") { [weak self] in
            Task { @MainActor in
                self?.endCurrentToken()
            }
        }
        if oldTask != .invalid {
            UIApplication.shared.endBackgroundTask(oldTask)
        }
    }

    private func endCurrentToken() {
        guard bgTask != .invalid else { return }
        let taskToEnd = bgTask
        bgTask = .invalid
        UIApplication.shared.endBackgroundTask(taskToEnd)
    }
}

private struct SettingsGuideStepRow: SwiftUI.View {
    let num: String
    var title: String? = nil
    let text: LocalizedStringKey

    var body: some SwiftUI.View {
        HStack(alignment: .top, spacing: 11) {
            SwiftUI.Text(num)
                .font(.system(size: 13, weight: .heavy))
                .foregroundColor(.white)
                .frame(width: 26, height: 26)
                .background(
                    Circle().fill(
                        LinearGradient(
                            colors: [CSSTheme.suiPrimary, CSSTheme.suiSecondary],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                )
                .shadow(color: CSSTheme.suiPrimary.opacity(0.25), radius: 3, x: 0, y: 2)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 4) {
                if let title = title {
                    SwiftUI.Text(title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(CSSTheme.suiPureBlack)
                }
                SwiftUI.Text(text)
                    .font(.system(size: 13.8, weight: .regular))
                    .foregroundColor(CSSTheme.suiPureBlack)
                    .lineSpacing(2.5)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(11)
        .background(CSSTheme.suiInnerRowBackground)
        .clipShape(RoundedRectangle(cornerRadius: CSSTheme.innerCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CSSTheme.innerCornerRadius, style: .continuous)
                .stroke(CSSTheme.suiInnerBorder, lineWidth: 1)
        )
    }
}

private struct SettingsPairingSheetView: SwiftUI.View {
    @StateObject private var wirelessVM = WirelessPairViewModel()
    @StateObject private var pairingMgmtVM = PairingFileManagementViewModel()

    @State private var statusBannerMessage: String? = nil
    @State private var isStatusBannerSuccess: Bool = false
    @State private var isExportSheetPresented = false
    @State private var exportFileURL: URL? = nil
    @State private var didPressInstallPairing = false
    @State private var showDeleteConfirmAlert = false

    @Environment(\.dismiss) private var dismiss
    var onDismiss: (() -> Void)? = nil

    private var installedPairingURLForExport: URL? {
        if let url = wirelessVM.shareSheetURL, FileManager.default.fileExists(atPath: url.path) {
            return url
        }
        return nil
    }

    var body: some SwiftUI.View {
        NavigationView {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    if let banner = statusBannerMessage {
                        HStack(spacing: 10) {
                            SwiftUI.Image(systemName: isStatusBannerSuccess ? "checkmark.seal.fill" : "info.circle.fill")
                                .foregroundColor(isStatusBannerSuccess ? CSSTheme.suiGreen : CSSTheme.suiPrimary)
                            SwiftUI.Text(banner)
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundColor(CSSTheme.suiPureBlack)
                            Spacer()
                        }
                        .padding(12)
                        .background((isStatusBannerSuccess ? CSSTheme.suiGreen : CSSTheme.suiPrimary).opacity(0.14))
                        .clipShape(RoundedRectangle(cornerRadius: CSSTheme.innerCornerRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: CSSTheme.innerCornerRadius, style: .continuous)
                                .stroke(CSSTheme.suiBorder, lineWidth: 1)
                        )
                    }

                    ios27DirectPairingCard
                    pcPairingGuideCard
                }
                .padding(16)
            }
            .background(CSSTheme.suiPageGradient.ignoresSafeArea())
            .navigationTitle("Pairing & Thiết Bị Ghép Nối")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 6) {
                        SwiftUI.Image(systemName: "iphone.radiowaves.left.and.right")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(CSSTheme.suiPrimary)
                        SwiftUI.Text("Pairing & Thiết Bị Ghép Nối")
                            .font(.system(size: 16.5, weight: .bold))
                            .foregroundColor(CSSTheme.suiPrimary)
                            .lineLimit(1)
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    SwiftUI.Button("Xong") {
                        if wirelessVM.isAdvertising {
                            wirelessVM.togglePairing()
                        }
                        SettingsPairingKeepAliveManager.shared.setKeepAlive(false)
                        onDismiss?()
                        dismiss()
                    }
                    .font(.headline)
                    .foregroundColor(CSSTheme.suiPrimary)
                }
            }
            .onDisappear {
                if wirelessVM.isAdvertising {
                    wirelessVM.togglePairing()
                }
                SettingsPairingKeepAliveManager.shared.setKeepAlive(false)
                onDismiss?()
            }
            .alert("Xoá tệp Pairing?", isPresented: $showDeleteConfirmAlert) {
                SwiftUI.Button("Xoá", role: .destructive) {
                    PairingFileManager.shared.resetAllPairingFiles()
                    isStatusBannerSuccess = false
                    statusBannerMessage = "Đã xoá toàn bộ tệp Pairing khỏi ứng dụng."
                }
                SwiftUI.Button("Huỷ", role: .cancel) {}
            } message: {
                SwiftUI.Text("Tệp Pairing hiện tại sẽ bị xoá hoàn toàn khỏi ứng dụng. Bạn sẽ cần ghép nối lại hoặc nhập tệp mới để cài đặt và gia hạn ứng dụng.")
            }
            #if !os(tvOS)
            .fileImporter(
                isPresented: $pairingMgmtVM.showFileImporter,
                allowedContentTypes: pairingMgmtVM.allowedPairingTypes
            ) { result in
                pairingMgmtVM.handleImportResult(result)
                Task { @MainActor in
                    let proto = PairingFileManager.shared.persistedActiveProtocol
                        ?? PairingFileManager.shared.preferredProtocol
                        ?? .rppairing
                    try? await minimuxerSwitchPairingProtocol(to: proto)
                    if case .success = result {
                        isStatusBannerSuccess = true
                        statusBannerMessage = "Đã nạp và kích hoạt tệp Pairing thành công!"
                    }
                }
            }
            #endif
            .sheet(isPresented: Binding(
                get: { wirelessVM.pinCode != nil && !isExportSheetPresented },
                set: { if !$0 { wirelessVM.pinCode = nil } }
            )) {
                if let pin = wirelessVM.pinCode {
                    if #available(iOS 16.0, tvOS 16.0, *) {
                        WirelessPairPinDialog(pin: pin) { wirelessVM.pinCode = nil }
                            .presentationDetents([.fraction(0.45), .medium])
                            .presentationDragIndicator(.visible)
                    } else {
                        WirelessPairPinDialog(pin: pin) { wirelessVM.pinCode = nil }
                    }
                }
            }
            .sheet(isPresented: $isExportSheetPresented) {
                if let fileURL = exportFileURL {
                    ActivityViewController(activityItems: [fileURL])
                }
            }
            .onChange(of: wirelessVM.isAdvertising) { advertising in
                SettingsPairingKeepAliveManager.shared.setKeepAlive(advertising)
            }
            .onChange(of: wirelessVM.pairedDevice != nil) { isPaired in
                if isPaired, let pairedURL = wirelessVM.shareSheetURL {
                    wirelessVM.pinCode = nil
                    wirelessVM.isShareSheetPresented = false
                    SettingsPairingKeepAliveManager.shared.setKeepAlive(false)

                    PairingFileManager.shared.resetAllPairingFiles()
                    try? PairingFileManager.shared.importPairingFile(from: pairedURL, preferred: .rppairing)
                    Task { @MainActor in
                        try? await minimuxerSwitchPairingProtocol(to: .rppairing)
                        isStatusBannerSuccess = true
                        statusBannerMessage = "Đã ghép nối và kích hoạt tệp Pairing thành công!"
                    }
                }
            }
        }
        .preferredColorScheme(SettingsAppearanceMode.current.swiftUIColorScheme)
    }

    private var ios27DirectPairingCard: some SwiftUI.View {
        SettingsSkySectionCard(
            title: "PHẦN 1: GHÉP NỐI TRỰC TIẾP TRÊN IOS 27",
            icon: "iphone.radiowaves.left.and.right",
            color: CSSTheme.suiPrimary
        ) {
            VStack(alignment: .leading, spacing: 10) {
                SettingsGuideStepRow(
                    num: "1",
                    title: "Bắt đầu phát tín hiệu ghép nối",
                    text: LocalizedStringKey("Nhấn vào nút **\"Bắt đầu ghép nối trên iPhone\"** ở bên dưới để ứng dụng phát tín hiệu.")
                )

                SettingsGuideStepRow(
                    num: "2",
                    title: "Mở Chế độ nhà phát triển trong Cài đặt",
                    text: LocalizedStringKey("Thoát ra màn hình chính (không vuốt tắt ứng dụng), mở **Cài đặt (Settings)** ➔ **Quyền riêng tư & Bảo mật** ➔ kéo xuống cuối chọn **Chế độ nhà phát triển (Developer Mode)**.")
                )

                SettingsGuideStepRow(
                    num: "3",
                    title: "Nhập mã PIN 6 chữ số (Tự động nạp & kích hoạt)",
                    text: LocalizedStringKey("Trong Chế độ nhà phát triển, xoá thiết bị ghép đôi cũ (nếu có), sau đó chạm vào **Pair with SideStore** và nhập mật khẩu màn hình. Xem **mã 6 chữ số** hiện từ ứng dụng này, nhập vào Cài đặt và nhấn **Ghép đôi**. Ứng dụng sẽ **tự động nạp và kích hoạt Pairing ngay lập tức**!")
                )

                SettingsGuideStepRow(
                    num: "4",
                    title: "Xuất tệp Pairing lưu dự phòng (Khuyên dùng)",
                    text: LocalizedStringKey("Sau khi ghép nối xong, hãy nhấn nút **“Xuất tệp Pairing (Lưu dự phòng)”** (màu xanh lá) ➔ chọn **Lưu vào Tệp (Save to Files)** để cất giữ dự phòng khi cài lại ứng dụng.")
                )
            }

            Divider().padding(.vertical, 2)

            VStack(spacing: 10) {
                if let pin = wirelessVM.pinCode {
                    VStack(spacing: 6) {
                        SwiftUI.Text("MÃ PIN GHÉP NỐI 6 CHỮ SỐ")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(CSSTheme.suiPrimary)
                        SwiftUI.Text(pin)
                            .font(.system(size: 30, weight: .heavy, design: .monospaced))
                            .tracking(6)
                            .foregroundColor(CSSTheme.suiPureBlack)
                            .padding(.vertical, 6)
                            .padding(.horizontal, 18)
                            .background(RoundedRectangle(cornerRadius: 10).fill(CSSTheme.suiPrimary.opacity(0.15)))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 4)
                }

                if let errorMsg = wirelessVM.errorMessage {
                    SwiftUI.Text(errorMsg)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(CSSTheme.suiRed)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                SwiftUI.Button {
                    didPressInstallPairing = true
                    wirelessVM.togglePairing()
                    SettingsPairingKeepAliveManager.shared.setKeepAlive(wirelessVM.isAdvertising)
                } label: {
                    HStack(spacing: 8) {
                        SwiftUI.Image(systemName: wirelessVM.isAdvertising ? "stop.circle.fill" : "antenna.radiowaves.left.and.right")
                            .font(.system(size: 17, weight: .bold))
                        SwiftUI.Text(wirelessVM.isAdvertising
                                     ? "Dừng ghép nối"
                                     : "Bắt đầu ghép nối trên iPhone")
                            .font(.system(size: 15.5, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(wirelessVM.isAdvertising ? CSSTheme.suiRed : CSSTheme.suiPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .shadow(color: (wirelessVM.isAdvertising ? CSSTheme.suiRed : CSSTheme.suiPrimary).opacity(0.35), radius: 6, x: 0, y: 4)
                }
                .buttonStyle(SettingsBounceButtonStyle())

                if didPressInstallPairing || installedPairingURLForExport != nil {
                    SwiftUI.Button {
                        if let pairedURL = installedPairingURLForExport {
                            wirelessVM.pinCode = nil
                            exportFileURL = pairedURL
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                isExportSheetPresented = true
                            }
                        } else {
                            isStatusBannerSuccess = false
                            statusBannerMessage = "Vui lòng hoàn tất Bước 2 & Bước 3 (nhập mã 6 chữ số trong Cài đặt ➔ Chế độ nhà phát triển) trước khi xuất tệp dự phòng."
                        }
                    } label: {
                        HStack(spacing: 8) {
                            SwiftUI.Image(systemName: "square.and.arrow.up.fill")
                                .font(.system(size: 17, weight: .bold))
                            SwiftUI.Text("Xuất tệp Pairing (Lưu dự phòng)")
                                .font(.system(size: 15.5, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(installedPairingURLForExport != nil ? CSSTheme.suiGreen : CSSTheme.suiGreen.opacity(0.65))
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .shadow(color: CSSTheme.suiGreen.opacity(0.35), radius: 6, x: 0, y: 4)
                    }
                    .buttonStyle(SettingsBounceButtonStyle())
                    .transition(.scale.combined(with: .opacity))
                }

                SwiftUI.Button {
                    pairingMgmtVM.promptImport(for: .rppairing)
                } label: {
                    HStack(spacing: 8) {
                        SwiftUI.Image(systemName: "square.and.arrow.down.fill")
                            .font(.system(size: 17, weight: .bold))
                        SwiftUI.Text("Nhập tệp Pairing có sẵn (Từ Tệp)")
                            .font(.system(size: 15.5, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(CSSTheme.suiSecondary)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .shadow(color: CSSTheme.suiSecondary.opacity(0.35), radius: 6, x: 0, y: 4)
                }
                .buttonStyle(SettingsBounceButtonStyle())

                SwiftUI.Button {
                    showDeleteConfirmAlert = true
                } label: {
                    HStack(spacing: 8) {
                        SwiftUI.Image(systemName: "trash.fill")
                            .font(.system(size: 17, weight: .bold))
                        SwiftUI.Text("Xoá tệp Pairing hiện tại")
                            .font(.system(size: 15.5, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(CSSTheme.suiRed)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .shadow(color: CSSTheme.suiRed.opacity(0.35), radius: 6, x: 0, y: 4)
                }
                .buttonStyle(SettingsBounceButtonStyle())
            }
            .padding(12)
            .background(CSSTheme.suiInnerRowBackground)
            .clipShape(RoundedRectangle(cornerRadius: CSSTheme.innerCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CSSTheme.innerCornerRadius, style: .continuous)
                    .stroke(CSSTheme.suiInnerBorder, lineWidth: 1)
            )
        }
    }

    private var pcPairingGuideCard: some SwiftUI.View {
        SettingsSkySectionCard(
            title: "PHẦN 2: GHÉP NỐI QUA MÁY TÍNH DƯỚI IOS 27",
            icon: "laptopcomputer.and.iphone",
            color: CSSTheme.suiSecondary
        ) {
            HStack(alignment: .top, spacing: 8) {
                SwiftUI.Image(systemName: "info.circle.fill")
                    .foregroundColor(CSSTheme.suiPrimary)
                    .font(.system(size: 16, weight: .bold))
                    .padding(.top, 1)
                SwiftUI.Text(LocalizedStringKey("**Chuẩn bị bắt buộc:**\n• **Trên Windows:** Cài đặt **iTunes** & **iCloud** bản tải trực tiếp từ trang chủ Apple (**không** dùng bản Microsoft Store).\n• **Kết nối cáp:** Cắm cáp iPhone vào máy tính, **luôn mở khóa màn hình iPhone**, nhấn **Tin cậy (Trust)** và nhập mật khẩu màn hình khi được hỏi.\n• **Lưu ý quan trọng:** Mỗi khi đổi mật khẩu màn hình hoặc đặt lại cài đặt, tệp Pairing cũ sẽ hết hạn và cần tạo lại."))
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundColor(CSSTheme.suiPureBlack)
                    .lineSpacing(2)
            }
            .padding(12)
            .background(CSSTheme.suiPrimary.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(CSSTheme.suiPrimary.opacity(0.30), lineWidth: 1)
            )

            VStack(alignment: .leading, spacing: 10) {
                SettingsGuideStepRow(
                    num: "1",
                    title: "Cách 1: Dùng idevice_pair (Khuyên dùng chính thức)",
                    text: LocalizedStringKey("• Tải và mở ứng dụng **idevice_pair** (Windows / macOS / Linux), chọn iPhone của bạn ở menu trên cùng.\n• Giữ màn hình iPhone mở khóa ở Màn hình chính ➔ nhấn nút **Generate** để tạo tệp.\n• **Nạp tự động:** Ở mục **App Management** bên dưới, nhấn nút **Install** cạnh **SideStore** (hoặc **LiveContainer**) để chép thẳng tệp Pairing vào ứng dụng.\n• **Lưu tệp dự phòng:** Nhấn **Export** để lưu tệp `.mobiledevicepairing` ra máy tính, gửi sang iPhone (qua AirDrop / Zalo / iCloud Drive) ➔ **Lưu vào Tệp** ➔ nhấn nút **“Nhập tệp Pairing”** bên dưới.")
                )

                SettingsGuideStepRow(
                    num: "2",
                    title: "Cách 2: Dùng iloader (Tự động cài đặt & nạp Pairing)",
                    text: LocalizedStringKey("• Tải và mở công cụ **iloader** trên máy tính, kết nối cáp với iPhone đã nhấn **Tin cậy (Trust)**.\n• Chọn mục **Manage / Install Pairing File** trong giao diện **iloader**, công cụ sẽ tự động tạo và chép thẳng tệp Pairing vào thư mục của **SideStore / LiveContainer** mà không cần thao tác thủ công.")
                )

                SettingsGuideStepRow(
                    num: "3",
                    title: "Cách 3: Dùng jitterbugpair (Công cụ dòng lệnh CLI)",
                    text: LocalizedStringKey("• Tải và giải nén **jitterbugpair** (Windows / macOS / Linux).\n• Mở khóa màn hình iPhone ➔ chạy **`jitterbugpair.exe`** (Windows) hoặc mở Terminal chạy **`./jitterbugpair`** (macOS/Linux).\n• Công cụ sẽ xuất ra tệp **`<UDID>.mobiledevicepairing`** nằm cùng thư mục. Hãy gửi tệp đó sang iPhone ➔ chọn **Lưu vào Tệp (Save to Files)** ➔ nhấn nút **“Nhập tệp Pairing”** bên dưới.")
                )
            }

            VStack(spacing: 10) {
                SwiftUI.Button {
                    pairingMgmtVM.promptImport(for: .rppairing)
                } label: {
                    HStack(spacing: 8) {
                        SwiftUI.Image(systemName: "folder.fill.badge.plus")
                            .font(.system(size: 17, weight: .bold))
                        SwiftUI.Text("Nhập tệp Pairing")
                            .font(.system(size: 15, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(CSSTheme.suiPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .shadow(color: CSSTheme.suiPrimary.opacity(0.35), radius: 6, x: 0, y: 4)
                }
                .buttonStyle(SettingsBounceButtonStyle())

                SwiftUI.Button {
                    showDeleteConfirmAlert = true
                } label: {
                    HStack(spacing: 8) {
                        SwiftUI.Image(systemName: "trash.fill")
                            .font(.system(size: 17, weight: .bold))
                        SwiftUI.Text("Xoá tệp Pairing hiện tại")
                            .font(.system(size: 15, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(CSSTheme.suiRed)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .shadow(color: CSSTheme.suiRed.opacity(0.35), radius: 6, x: 0, y: 4)
                }
                .buttonStyle(SettingsBounceButtonStyle())
            }
            .padding(.top, 4)
        }
    }
}

extension SettingsViewController
{
    fileprivate enum Section: Int, CaseIterable
    {
        case signIn
        case account
        case patreon
        case display
        case appRefresh
        case instructions
        case techyThings
        case credits
        case betaTesting
        case advancedSettings
        case diagnostics
    }

    fileprivate enum AppRefreshRow: Int, CaseIterable
    {
        case backgroundRefresh
        case noIdleTimeout
        case addToSiri
        case disableAppLimit

        static var allCases: [AppRefreshRow] {
            return []
        }
    }

    fileprivate enum CreditsRow: Int, CaseIterable
    {
        case developer
        case operations
        case designer
        case softwareLicenses
    }

    fileprivate enum TechyThingsRow: Int, CaseIterable
    {
        case healthCheck
        case errorLog
        case storageExplorer
        case clearCache

        static var allCases: [TechyThingsRow] {
            return [.errorLog, .clearCache]
        }
    }

    fileprivate enum AdvancedSettingsRow: Int, CaseIterable
    {
        case sendFeedback
        case refreshAttempts
        case refreshSideJITServer
        case pairingFileManagement
        case anisetteServers
        case connectionConfig
        case networkDiscovery
        case developerServices
        case profileManagement
        case certificateManagement
        case backupAndRestore
        case userCustomizations

        static var allCases: [AdvancedSettingsRow] {
            return [
                .anisetteServers,
                .pairingFileManagement,
                .refreshAttempts,
                .refreshSideJITServer,
                .certificateManagement,
                .userCustomizations
            ]
        }
    }

    fileprivate enum BetaTestingRow: Int, CaseIterable {
        case betaUpdates
        case betaTrack

        static var allCases: [BetaTestingRow] {
            return []
        }
    }

    fileprivate enum DiagnosticsRow: Int, CaseIterable
    {
        case developerOptions
        case experimentalFeatures

        static var allCases: [DiagnosticsRow] {
            return []
        }
    }

    fileprivate enum UnifiedSettingsItem: CaseIterable
    {
        case appearance
        case anisetteServers
        case pairingAndDevices
        case refreshAttempts
        case refreshSideJITServer
        case certificateManagement
        case userCustomizations
        case errorLog
        case clearCache

        static var activeItems: [UnifiedSettingsItem] {
            return [
                .appearance,
                .anisetteServers,
                .pairingAndDevices,
                .refreshAttempts,
                .refreshSideJITServer,
                .certificateManagement,
                .userCustomizations,
                .errorLog,
                .clearCache
            ]
        }

        var iconSpec: (symbol: String, color: UIColor, showChevron: Bool) {
            switch self {
            case .appearance:
                return ("circle.lefthalf.filled", CSSTheme.indigo, false)
            case .anisetteServers:
                return ("server.rack", CSSTheme.blue, true)
            case .pairingAndDevices:
                return ("iphone.radiowaves.left.and.right", CSSTheme.purple, true)
            case .refreshAttempts:
                return ("clock.arrow.circlepath", CSSTheme.green, true)
            case .refreshSideJITServer:
                return ("bolt.horizontal.circle.fill", CSSTheme.orange, true)
            case .certificateManagement:
                return ("checkmark.shield.fill", CSSTheme.purple, true)
            case .userCustomizations:
                return ("paintbrush.pointed.fill", CSSTheme.indigo, true)
            case .errorLog:
                return ("doc.text.magnifyingglass", CSSTheme.teal, true)
            case .clearCache:
                return ("trash.fill", CSSTheme.magenta, false)
            }
        }

        var originalIndexPath: IndexPath {
            switch self {
            case .appearance:
                return IndexPath(row: 0, section: Section.display.rawValue)
            case .anisetteServers:
                return IndexPath(row: AdvancedSettingsRow.anisetteServers.rawValue, section: Section.advancedSettings.rawValue)
            case .pairingAndDevices:
                return IndexPath(row: AdvancedSettingsRow.pairingFileManagement.rawValue, section: Section.advancedSettings.rawValue)
            case .refreshAttempts:
                return IndexPath(row: AdvancedSettingsRow.refreshAttempts.rawValue, section: Section.advancedSettings.rawValue)
            case .refreshSideJITServer:
                return IndexPath(row: AdvancedSettingsRow.refreshSideJITServer.rawValue, section: Section.advancedSettings.rawValue)
            case .certificateManagement:
                return IndexPath(row: AdvancedSettingsRow.certificateManagement.rawValue, section: Section.advancedSettings.rawValue)
            case .userCustomizations:
                return IndexPath(row: AdvancedSettingsRow.userCustomizations.rawValue, section: Section.advancedSettings.rawValue)
            case .errorLog:
                return IndexPath(row: TechyThingsRow.errorLog.rawValue, section: Section.techyThings.rawValue)
            case .clearCache:
                return IndexPath(row: TechyThingsRow.clearCache.rawValue, section: Section.techyThings.rawValue)
            }
        }
    }
}

final class SettingsViewController: UITableViewController
{
    private var activeTeam: ALTTeam?
    private var accountStatus: AccountVerificationRow.Status = .completed
    private var accountVerificationTask: Task<Void, Never>?

    private var isAccountDetailsExpanded: Bool = false
    private var isAppearanceExpanded: Bool = false

    private var prototypeHeaderFooterView: SettingsHeaderFooterView!
    private var heroGradientLayer: CAGradientLayer?
    private weak var footerThanksCard: UIView?

    private var floatingBackButton: UIButton?

    private static var inlineBadgeImageCache: [String: UIImage] = [:]

    @IBOutlet private var betaTrackLabel: UILabel!
    @IBOutlet private var betaTrackPopupButton: UIButton!

    private var debugGestureCounter = 0
    private weak var debugGestureTimer: Timer?

    @IBOutlet private var accountNameLabel: UILabel!
    @IBOutlet private var accountEmailLabel: UILabel!
    @IBOutlet private var accountTypeLabel: UILabel!

    @IBOutlet private var backgroundRefreshSwitch: UISwitch!
    @IBOutlet private var noIdleTimeoutSwitch: UISwitch!
    @IBOutlet private var disableAppLimitSwitch: UISwitch!
    @IBOutlet private var betaUpdatesSwitch: UISwitch!
    @IBOutlet private var verboseOperationsLoggingSwitch: UISwitch!
    @IBOutlet private var altSignVerboseLoggingSwitch: UISwitch!
    @IBOutlet private var minimuxerVerboseLoggingSwitch: UISwitch!
    @IBOutlet private var rotateLogsOnStartupSwitch: UISwitch!
    @IBOutlet private var disableResponseCachingSwitch: UISwitch!

    @IBOutlet private var mastodonButton: UIButton!
    @IBOutlet private var threadsButton: UIButton!
    @IBOutlet private var twitterButton: UIButton!
    @IBOutlet private var githubButton: UIButton!

    @IBOutlet private var versionLabel: UILabel!
    @IBOutlet private var recreateDatabaseSwitch: UISwitch!

    #if !os(tvOS)
    override var preferredStatusBarStyle: UIStatusBarStyle {
        return self.traitCollection.userInterfaceStyle == .dark ? .lightContent : .darkContent
    }
    #endif

    private static var exportDBInProgress = false
    private static var deleteDBInProgress = false

    required init?(coder aDecoder: NSCoder)
    {
        super.init(coder: aDecoder)
        NotificationCenter.default.addObserver(self, selector: #selector(SettingsViewController.openPatreonSettings(_:)), name: AppDelegate.openPatreonSettingsDeepLinkNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(SettingsViewController.openErrorLog(_:)), name: ToastView.openErrorLogNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(SettingsViewController.handleAnisetteRegistryOrServerUpdated(_:)), name: .goodAnisetteRegistryDidUpdate, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(SettingsViewController.handleAnisetteRegistryOrServerUpdated(_:)), name: .anisetteActiveServerDidChange, object: nil)
    }

    deinit
    {
        NotificationCenter.default.removeObserver(self)
    }

    private func forceDisableRemovedSettings() {
        UserDefaults.standard.useOnDeviceAnisette = false
        UserDefaults.standard.disableAnisetteRotation = true
        UserDefaults.standard.isBackgroundRefreshEnabled = false
        UserDefaults.standard.isIdleTimeoutDisableEnabled = false
        UserDefaults.standard.isAppLimitDisabled = true
        UserDefaults.standard.isBetaUpdatesEnabled = false
        UserDefaults.standard.isDebugModeEnabled = false

        self.backgroundRefreshSwitch?.isOn = false
        self.noIdleTimeoutSwitch?.isOn = false
        self.disableAppLimitSwitch?.isOn = true
        self.betaUpdatesSwitch?.isOn = false
    }

    override func viewDidLoad()
    {
        super.viewDidLoad()

        let nib = UINib(nibName: "SettingsHeaderFooterView", bundle: nil)
        self.prototypeHeaderFooterView = nib.instantiate(withOwner: nil, options: nil)[0] as? SettingsHeaderFooterView
        self.tableView.register(nib, forHeaderFooterViewReuseIdentifier: "HeaderFooterView")
        self.tableView.register(AppearanceSelectorTableViewCell.self, forCellReuseIdentifier: AppearanceSelectorTableViewCell.reuseIdentifier)

        SettingsAppearanceMode.applyToAllWindows(SettingsAppearanceMode.current, animated: false)
        self.overrideUserInterfaceStyle = SettingsAppearanceMode.current.interfaceStyle
        self.tableView.overrideUserInterfaceStyle = SettingsAppearanceMode.current.interfaceStyle

        self.forceDisableRemovedSettings()

        self.title = nil
        self.navigationItem.title = nil
        self.navigationController?.delegate = self
        self.navigationController?.setNavigationBarHidden(true, animated: false)
        #if !os(tvOS)
        self.navigationItem.largeTitleDisplayMode = .never
        self.navigationController?.interactivePopGestureRecognizer?.delegate = self
        self.navigationController?.interactivePopGestureRecognizer?.isEnabled = true
        #endif

        self.versionLabel.attributedText = getVersionAttributedString()
        self.versionLabel.isUserInteractionEnabled = true
        self.versionLabel.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(copyVersionLabelTapped)))
        self.versionLabel.numberOfLines = 0
        self.versionLabel.lineBreakMode = .byWordWrapping
        self.versionLabel.setNeedsUpdateConstraints()

        self.tableView.contentInset.top = 0
        self.tableView.contentInset.bottom = 50
        if #available(iOS 15.0, tvOS 15.0, *) {
            self.tableView.sectionHeaderTopPadding = 0
        }

        self.applySmartWebCSSTheme()

        if GoodAnisetteRegistryManager.shared.lastRemoteFetchDate == nil {
            Task {
                await GoodAnisetteRegistryManager.shared.refreshFromRawRemote()
            }
        }

        self.update()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let heroHeader = self.tableView.tableHeaderView,
           let heroCard = heroHeader.subviews.first {
            self.heroGradientLayer?.frame = heroCard.bounds
        }
        self.enforceUniformCardBackgroundOnAccountRows()
    }

    override func viewWillAppear(_ animated: Bool)
    {
        super.viewWillAppear(animated)
        SettingsAppearanceMode.applyToAllWindows(SettingsAppearanceMode.current, animated: false)
        self.navigationController?.setNavigationBarHidden(true, animated: animated)
        self.forceDisableRemovedSettings()
        self.update()
        self.restoreVisibleCellsCardBackground()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        SettingsAppearanceMode.applyToAllWindows(SettingsAppearanceMode.current, animated: false)
        self.restoreVisibleCellsCardBackground()
    }

    override func viewWillDisappear(_ animated: Bool)
    {
        super.viewWillDisappear(animated)
        self.accountVerificationTask?.cancel()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true {
            Self.inlineBadgeImageCache.removeAll()
            self.refreshDynamicCGColorsAndReload()
        }
    }

    override func shouldPerformSegue(withIdentifier identifier: String, sender: Any?) -> Bool {
        if identifier == "anisetteServers" || identifier == "pairingFileManagement" {
            return false
        }
        return super.shouldPerformSegue(withIdentifier: identifier, sender: sender)
    }

    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        let controller = segue.destination
        controller.title = nil
        controller.navigationItem.title = nil
        #if !os(tvOS)
        controller.navigationItem.largeTitleDisplayMode = .never
        #endif

        if segue.identifier == "anisetteServers" || segue.identifier == "developerServices" || segue.identifier == "profileManagement" || segue.identifier == "certificateManagement" || segue.identifier == "diagnostics" {
            self.show(controller, sender: nil)
        } else {
            super.prepare(for: segue, sender: sender)
        }
    }
}

extension SettingsViewController: UINavigationControllerDelegate {
    func navigationController(_ navigationController: UINavigationController, willShow viewController: UIViewController, animated: Bool) {
        navigationController.setNavigationBarHidden(true, animated: false)
        viewController.title = nil
        viewController.navigationItem.title = nil
        #if !os(tvOS)
        viewController.navigationItem.largeTitleDisplayMode = .never
        #endif

        let isRoot = (viewController === navigationController.viewControllers.first)
        updateFloatingBackButton(in: navigationController, show: !isRoot)
    }

    private func updateFloatingBackButton(in nav: UINavigationController, show: Bool) {
        if !show && self.floatingBackButton == nil {
            return
        }

        if self.floatingBackButton == nil {
            let btn = UIButton(type: .system)
            btn.translatesAutoresizingMaskIntoConstraints = false

            let config = UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)
            btn.setImage(UIImage(systemName: "chevron.left", withConfiguration: config), for: .normal)
            btn.tintColor = CSSTheme.blue
            btn.backgroundColor = CSSTheme.white.withAlphaComponent(0.95)

            btn.layer.cornerRadius = 17
            btn.layer.borderWidth = 1.1
            btn.layer.borderColor = CSSTheme.cg(CSSTheme.border, for: traitCollection)
            btn.layer.shadowColor = UIColor.black.cgColor
            btn.layer.shadowOffset = CGSize(width: 0, height: 2)
            btn.layer.shadowRadius = 6
            btn.layer.shadowOpacity = 0.18

            btn.addTarget(self, action: #selector(handleFloatingBackTap), for: .touchUpInside)
            nav.view.addSubview(btn)

            NSLayoutConstraint.activate([
                btn.leadingAnchor.constraint(equalTo: nav.view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
                btn.topAnchor.constraint(equalTo: nav.view.safeAreaLayoutGuide.topAnchor, constant: 6),
                btn.widthAnchor.constraint(equalToConstant: 34),
                btn.heightAnchor.constraint(equalToConstant: 34)
            ])

            self.floatingBackButton = btn
        }

        guard let btn = self.floatingBackButton else { return }
        btn.backgroundColor = CSSTheme.white.withAlphaComponent(0.95)
        btn.layer.borderColor = CSSTheme.cg(CSSTheme.border, for: traitCollection)
        nav.view.bringSubviewToFront(btn)

        UIView.animate(withDuration: 0.2) {
            btn.alpha = show ? 1.0 : 0.0
            btn.isHidden = !show
        }
    }

    @objc private func handleFloatingBackTap() {
        self.navigationController?.popViewController(animated: true)
    }
}

private extension SettingsViewController {

    private func applyAppearanceModeSelection(_ mode: SettingsAppearanceMode) {
        SettingsAppearanceMode.current = mode
        let style = mode.interfaceStyle
        self.overrideUserInterfaceStyle = style
        self.tableView.overrideUserInterfaceStyle = style
        self.navigationController?.overrideUserInterfaceStyle = style
        self.tabBarController?.overrideUserInterfaceStyle = style

        Self.inlineBadgeImageCache.removeAll()
        #if !os(tvOS)
        self.setNeedsStatusBarAppearanceUpdate()
        #endif
        self.refreshDynamicCGColorsAndReload()
    }

    private func refreshDynamicCGColorsAndReload() {
        guard self.isViewLoaded, self.prototypeHeaderFooterView != nil else { return }
        (self.tableView.backgroundView as? CSSGradientBackgroundView)?.refreshGradientColors()

        self.heroGradientLayer?.colors = [
            CSSTheme.cg(CSSTheme.heroStartColor, for: traitCollection),
            CSSTheme.cg(CSSTheme.heroEndColor, for: traitCollection)
        ]

        if let thanksCard = self.footerThanksCard {
            let isDark = (traitCollection.userInterfaceStyle == .dark)
            thanksCard.backgroundColor = CSSTheme.white
            thanksCard.layer.borderColor = CSSTheme.cg(CSSTheme.border, for: traitCollection)
            thanksCard.layer.shadowColor = CSSTheme.cg(CSSTheme.cardShadowColor, for: traitCollection)
            thanksCard.layer.shadowOpacity = isDark ? 0.30 : 0.08
            for case let btn as UIButton in (thanksCard.subviews.compactMap { $0 as? UIStackView }.first?.arrangedSubviews ?? []) {
                if let c = btn.tintColor {
                    btn.backgroundColor = c.withAlphaComponent(0.12)
                    btn.layer.borderColor = CSSTheme.cg(c.withAlphaComponent(0.30), for: traitCollection)
                }
            }
        }

        if let footerLabel = self.tableView.tableFooterView?.viewWithTag(7771) as? UILabel {
            footerLabel.attributedText = getVersionAttributedString()
        }
        self.versionLabel?.attributedText = getVersionAttributedString()

        if let backBtn = self.floatingBackButton {
            backBtn.backgroundColor = CSSTheme.white.withAlphaComponent(0.95)
            backBtn.layer.borderColor = CSSTheme.cg(CSSTheme.border, for: traitCollection)
        }

        self.tableView.reloadData()
        self.restoreVisibleCellsCardBackground()
    }

    private func applySmartWebCSSTheme() {
        let bgView = CSSGradientBackgroundView(frame: UIScreen.main.bounds)
        bgView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        self.tableView.backgroundView = bgView
        self.tableView.backgroundColor = .clear
        self.tableView.separatorStyle = .none

        setupCSSHeroBanner()

        setupVersionTableFooterView()

        #if !os(tvOS)
        if let tabAppearance = self.tabBarController?.tabBar.standardAppearance {
            tabAppearance.stackedLayoutAppearance.normal.badgeBackgroundColor = CSSTheme.blue
            self.navigationController?.tabBarItem.scrollEdgeAppearance = tabAppearance
        }
        #endif

        let switches = [
            self.backgroundRefreshSwitch, self.noIdleTimeoutSwitch, self.disableAppLimitSwitch,
            self.betaUpdatesSwitch, self.verboseOperationsLoggingSwitch, self.altSignVerboseLoggingSwitch,
            self.minimuxerVerboseLoggingSwitch, self.rotateLogsOnStartupSwitch,
            self.disableResponseCachingSwitch, self.recreateDatabaseSwitch
        ]

        for sw in switches {
            guard let sw = sw else { continue }
            sw.onTintColor = CSSTheme.blue
            sw.thumbTintColor = CSSTheme.alwaysWhite
            sw.layer.shadowColor = CSSTheme.cg(CSSTheme.blue, for: traitCollection)
            sw.layer.shadowOffset = CGSize(width: 0, height: 3)
            sw.layer.shadowRadius = 6
            sw.layer.shadowOpacity = 0.28
        }
    }

    private func loadSideStoreAppIcon() -> UIImage? {
        if let icons = Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any],
           let primary = icons["CFBundlePrimaryIcon"] as? [String: Any],
           let files = primary["CFBundleIconFiles"] as? [String],
           let lastIcon = files.last,
           let image = UIImage(named: lastIcon) {
            return image
        }
        if let image = UIImage(named: "AppIcon60x60") ?? UIImage(named: "AppIcon") {
            return image
        }
        return nil
    }

    private func setupCSSHeroBanner() {
        let headerContainer = UIView(frame: CGRect(x: 0, y: 0, width: self.tableView.bounds.width, height: 112))
        headerContainer.backgroundColor = .clear

        let heroCard = UIView()
        heroCard.translatesAutoresizingMaskIntoConstraints = false
        heroCard.layer.cornerRadius = CSSTheme.cornerRadius
        heroCard.layer.masksToBounds = false
        heroCard.layer.shadowColor = CSSTheme.cg(CSSTheme.blue, for: traitCollection)
        heroCard.layer.shadowOffset = CGSize(width: 0, height: 7)
        heroCard.layer.shadowRadius = 16
        heroCard.layer.shadowOpacity = 0.28

        let gradient = CAGradientLayer()
        gradient.colors = [
            CSSTheme.cg(CSSTheme.heroStartColor, for: traitCollection),
            CSSTheme.cg(CSSTheme.heroEndColor, for: traitCollection)
        ]
        gradient.startPoint = CGPoint(x: 0, y: 0)
        gradient.endPoint = CGPoint(x: 1, y: 1)
        gradient.cornerRadius = CSSTheme.cornerRadius
        gradient.borderWidth = 1.2
        gradient.borderColor = UIColor.white.withAlphaComponent(0.30).cgColor
        heroCard.layer.insertSublayer(gradient, at: 0)
        self.heroGradientLayer = gradient

        let iconBadge = UIView()
        iconBadge.translatesAutoresizingMaskIntoConstraints = false
        iconBadge.backgroundColor = UIColor.white.withAlphaComponent(0.20)
        iconBadge.layer.cornerRadius = 11
        iconBadge.layer.borderWidth = 1.0
        iconBadge.layer.borderColor = UIColor.white.withAlphaComponent(0.45).cgColor

        let iconImageView = UIImageView()
        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        iconImageView.contentMode = .scaleAspectFit
        if let appIcon = loadSideStoreAppIcon() {
            iconImageView.image = appIcon
            iconImageView.layer.cornerRadius = 8
            iconImageView.clipsToBounds = true
        } else {
            let symConfig = UIImage.SymbolConfiguration(pointSize: 18, weight: .bold)
            iconImageView.image = UIImage(systemName: "cube.box.fill", withConfiguration: symConfig)
            iconImageView.tintColor = .white
        }
        iconBadge.addSubview(iconImageView)

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "Cài đặt"
        titleLabel.font = UIFont.systemFont(ofSize: 25, weight: .heavy)
        titleLabel.textColor = CSSTheme.alwaysWhite
        titleLabel.layer.shadowColor = UIColor.black.cgColor
        titleLabel.layer.shadowOffset = CGSize(width: 0, height: 2)
        titleLabel.layer.shadowRadius = 4
        titleLabel.layer.shadowOpacity = 0.28

        let verifiedIcon = UIImageView()
        verifiedIcon.translatesAutoresizingMaskIntoConstraints = false
        let verifiedConfig = UIImage.SymbolConfiguration(pointSize: 16, weight: .bold)
        verifiedIcon.image = UIImage(systemName: "checkmark.seal.fill", withConfiguration: verifiedConfig)
        verifiedIcon.tintColor = UIColor(red: 140/255, green: 255/255, blue: 195/255, alpha: 1.0)

        let titleStack = UIStackView(arrangedSubviews: [iconBadge, titleLabel, verifiedIcon])
        titleStack.translatesAutoresizingMaskIntoConstraints = false
        titleStack.axis = .horizontal
        titleStack.alignment = .center
        titleStack.spacing = 9

        let subLabel = UILabel()
        subLabel.translatesAutoresizingMaskIntoConstraints = false
        subLabel.text = "✨ Tùy chỉnh & quản lý trải nghiệm cài đặt ứng dụng của bạn"
        subLabel.font = UIFont.systemFont(ofSize: 13, weight: .semibold)
        subLabel.textColor = CSSTheme.alwaysWhite.withAlphaComponent(0.95)
        subLabel.textAlignment = .center
        subLabel.numberOfLines = 2

        heroCard.addSubview(titleStack)
        heroCard.addSubview(subLabel)
        headerContainer.addSubview(heroCard)

        NSLayoutConstraint.activate([
            heroCard.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: 16),
            heroCard.trailingAnchor.constraint(equalTo: headerContainer.trailingAnchor, constant: -16),
            heroCard.topAnchor.constraint(equalTo: headerContainer.topAnchor, constant: 4),
            heroCard.bottomAnchor.constraint(equalTo: headerContainer.bottomAnchor, constant: -8),

            iconBadge.widthAnchor.constraint(equalToConstant: 34),
            iconBadge.heightAnchor.constraint(equalToConstant: 34),

            iconImageView.centerXAnchor.constraint(equalTo: iconBadge.centerXAnchor),
            iconImageView.centerYAnchor.constraint(equalTo: iconBadge.centerYAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 26),
            iconImageView.heightAnchor.constraint(equalToConstant: 26),

            titleStack.centerXAnchor.constraint(equalTo: heroCard.centerXAnchor),
            titleStack.topAnchor.constraint(equalTo: heroCard.topAnchor, constant: 14),

            subLabel.topAnchor.constraint(equalTo: titleStack.bottomAnchor, constant: 6),
            subLabel.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 14),
            subLabel.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -14)
        ])

        heroCard.alpha = 0
        heroCard.transform = CGAffineTransform(translationX: 0, y: -10)
        UIView.animate(withDuration: 0.5, delay: 0.05, usingSpringWithDamping: 0.85, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            heroCard.alpha = 1
            heroCard.transform = .identity
        }

        self.tableView.tableHeaderView = headerContainer
    }

    private func createCompactCreditChip(title: String, iconName: String, color: UIColor, action: Selector) -> UIButton {
        let btn = UIButton(type: .system)
        btn.translatesAutoresizingMaskIntoConstraints = false

        let config = UIImage.SymbolConfiguration(pointSize: 10.5, weight: .bold)
        let icon = UIImage(systemName: iconName, withConfiguration: config)
        btn.setImage(icon, for: .normal)
        btn.setTitle("  \(title)  ", for: .normal)
        btn.tintColor = color
        btn.setTitleColor(color, for: .normal)
        btn.titleLabel?.font = UIFont.systemFont(ofSize: 11.5, weight: .bold)
        btn.backgroundColor = color.withAlphaComponent(0.12)
        btn.layer.cornerRadius = 12
        btn.layer.borderWidth = 1.0
        btn.layer.borderColor = CSSTheme.cg(color.withAlphaComponent(0.30), for: traitCollection)
        btn.addTarget(self, action: action, for: .touchUpInside)
        NSLayoutConstraint.activate([
            btn.heightAnchor.constraint(equalToConstant: 25)
        ])
        return btn
    }

    private func setupVersionTableFooterView() {
        let footerContainer = UIView(frame: CGRect(x: 0, y: 0, width: self.tableView.bounds.width, height: 196))
        footerContainer.backgroundColor = .clear

        let thanksCard = UIView()
        thanksCard.translatesAutoresizingMaskIntoConstraints = false
        thanksCard.backgroundColor = CSSTheme.white
        thanksCard.layer.cornerRadius = CSSTheme.cornerRadius
        thanksCard.layer.borderWidth = 1.1
        thanksCard.layer.borderColor = CSSTheme.cg(CSSTheme.border, for: traitCollection)
        thanksCard.layer.shadowColor = CSSTheme.cg(CSSTheme.cardShadowColor, for: traitCollection)
        thanksCard.layer.shadowOffset = CGSize(width: 0, height: 4)
        thanksCard.layer.shadowRadius = 10
        thanksCard.layer.shadowOpacity = (traitCollection.userInterfaceStyle == .dark) ? 0.30 : 0.08
        self.footerThanksCard = thanksCard

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "❤️ LỜI CẢM ƠN & TRI ÂN"
        titleLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .heavy)
        titleLabel.textColor = CSSTheme.blue
        titleLabel.textAlignment = .center

        let bodyLabel = UILabel()
        bodyLabel.translatesAutoresizingMaskIntoConstraints = false
        bodyLabel.numberOfLines = 0
        bodyLabel.textAlignment = .center

        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineSpacing = 3.5

        let bodyText = """
        Tri ân đội ngũ phát triển & cộng đồng mã nguồn mở:
        SideStore Team (@sidestoreio) • Giao diện: @lit_ritt
        Nền tảng AltStore: Riley Testut & Cộng đồng
        """
        bodyLabel.attributedText = NSAttributedString(
            string: bodyText,
            attributes: [
                .font: UIFont.systemFont(ofSize: 11.5, weight: .semibold),
                .foregroundColor: CSSTheme.pureBlack,
                .paragraphStyle: paragraph
            ]
        )

        let btnSideStore = createCompactCreditChip(title: "@sidestoreio", iconName: "sparkles", color: CSSTheme.blue, action: #selector(openSideStoreTwitterChip))
        let btnLitRitt = createCompactCreditChip(title: "@lit_ritt", iconName: "paintbrush.fill", color: CSSTheme.purple, action: #selector(openLitRittTwitterChip))
        let btnGitHub = createCompactCreditChip(title: "GitHub", iconName: "chevron.left.forwardslash.chevron.right", color: CSSTheme.pureBlack, action: #selector(followAltStoreGitHub))

        let chipStack = UIStackView(arrangedSubviews: [btnSideStore, btnLitRitt, btnGitHub])
        chipStack.translatesAutoresizingMaskIntoConstraints = false
        chipStack.axis = .horizontal
        chipStack.spacing = 8
        chipStack.alignment = .center
        chipStack.distribution = .equalSpacing

        thanksCard.addSubview(titleLabel)
        thanksCard.addSubview(bodyLabel)
        thanksCard.addSubview(chipStack)

        let vLabel = UILabel()
        vLabel.tag = 7771
        vLabel.translatesAutoresizingMaskIntoConstraints = false
        vLabel.attributedText = getVersionAttributedString()
        vLabel.numberOfLines = 0
        vLabel.textAlignment = .center
        vLabel.isUserInteractionEnabled = true
        vLabel.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(copyVersionLabelTapped)))

        footerContainer.addSubview(thanksCard)
        footerContainer.addSubview(vLabel)

        NSLayoutConstraint.activate([
            thanksCard.topAnchor.constraint(equalTo: footerContainer.topAnchor, constant: 6),
            thanksCard.leadingAnchor.constraint(equalTo: footerContainer.leadingAnchor, constant: 16),
            thanksCard.trailingAnchor.constraint(equalTo: footerContainer.trailingAnchor, constant: -16),

            titleLabel.topAnchor.constraint(equalTo: thanksCard.topAnchor, constant: 11),
            titleLabel.leadingAnchor.constraint(equalTo: thanksCard.leadingAnchor, constant: 12),
            titleLabel.trailingAnchor.constraint(equalTo: thanksCard.trailingAnchor, constant: -12),

            bodyLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            bodyLabel.leadingAnchor.constraint(equalTo: thanksCard.leadingAnchor, constant: 12),
            bodyLabel.trailingAnchor.constraint(equalTo: thanksCard.trailingAnchor, constant: -12),

            chipStack.topAnchor.constraint(equalTo: bodyLabel.bottomAnchor, constant: 9),
            chipStack.centerXAnchor.constraint(equalTo: thanksCard.centerXAnchor),
            chipStack.bottomAnchor.constraint(equalTo: thanksCard.bottomAnchor, constant: -11),

            vLabel.topAnchor.constraint(equalTo: thanksCard.bottomAnchor, constant: 12),
            vLabel.leadingAnchor.constraint(equalTo: footerContainer.leadingAnchor, constant: 16),
            vLabel.trailingAnchor.constraint(equalTo: footerContainer.trailingAnchor, constant: -16)
        ])

        self.tableView.tableFooterView = footerContainer
    }

    @objc private func openSideStoreTwitterChip() {
        self.openTwitter(username: "sidestoreio")
    }

    @objc private func openLitRittTwitterChip() {
        self.openTwitter(username: "lit_ritt")
    }

    private func iconSpecForRow(section: Section, row: Int) -> (symbol: String, color: UIColor, showChevron: Bool)? {
        switch section {
        case .signIn:
            return ("applelogo", CSSTheme.blue, true)
        case .account:
            switch row {
            case 0: return ("person.fill", CSSTheme.blue, false)
            case 1: return ("envelope.fill", CSSTheme.purple, false)
            case 2: return ("checkmark.seal.fill", CSSTheme.green, false)
            default: return nil
            }
        case .advancedSettings:
            let items = UnifiedSettingsItem.activeItems
            guard items.indices.contains(row) else { return nil }
            return items[row].iconSpec
        default:
            return nil
        }
    }

    private func renderInlineBadgeImage(symbol: String, color: UIColor) -> UIImage {
        let resolvedColor = color.resolvedColor(with: traitCollection)
        let styleTag = (traitCollection.userInterfaceStyle == .dark) ? "dark" : "light"
        let key = "\(symbol)_\(styleTag)_\(resolvedColor.description)"
        if let cached = Self.inlineBadgeImageCache[key] {
            return cached
        }
        let size = CGSize(width: 28, height: 28)
        let format = UIGraphicsImageRendererFormat.default()
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let image = renderer.image { _ in
            let rect = CGRect(origin: .zero, size: size)
            let bgPath = UIBezierPath(roundedRect: rect, cornerRadius: 7.5)
            resolvedColor.withAlphaComponent(0.16).setFill()
            bgPath.fill()

            let borderPath = UIBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), cornerRadius: 7.5)
            resolvedColor.withAlphaComponent(0.32).setStroke()
            borderPath.lineWidth = 1.0
            borderPath.stroke()

            let config = UIImage.SymbolConfiguration(pointSize: 13.5, weight: .bold)
            if let symImg = UIImage(systemName: symbol, withConfiguration: config)?.withTintColor(resolvedColor, renderingMode: .alwaysOriginal) {
                let symOrigin = CGPoint(
                    x: (size.width - symImg.size.width) / 2.0,
                    y: (size.height - symImg.size.height) / 2.0
                )
                symImg.draw(at: symOrigin)
            }
        }
        Self.inlineBadgeImageCache[key] = image
        return image
    }

    private func attachChevronInsideCard(cell: UITableViewCell, targetCardView: UIView, section: Section, row: Int) {
        let badgeTag = 8889
        let chevronTag = 8890
        let anisettePillTag = 8891
        cell.contentView.viewWithTag(badgeTag)?.removeFromSuperview()
        cell.contentView.viewWithTag(chevronTag)?.removeFromSuperview()
        cell.contentView.viewWithTag(anisettePillTag)?.removeFromSuperview()
        targetCardView.viewWithTag(chevronTag)?.removeFromSuperview()
        targetCardView.viewWithTag(anisettePillTag)?.removeFromSuperview()

        cell.accessoryType = .none
        cell.accessoryView = nil

        guard let spec = iconSpecForRow(section: section, row: row), spec.showChevron else { return }

        let chevronView = UIImageView()
        chevronView.tag = chevronTag
        chevronView.translatesAutoresizingMaskIntoConstraints = false
        let chevConfig = UIImage.SymbolConfiguration(pointSize: 13, weight: .bold)
        chevronView.image = UIImage(systemName: "chevron.right", withConfiguration: chevConfig)
        chevronView.tintColor = spec.color.withAlphaComponent(0.82)
        cell.contentView.addSubview(chevronView)

        NSLayoutConstraint.activate([
            chevronView.trailingAnchor.constraint(equalTo: targetCardView.trailingAnchor, constant: -18),
            chevronView.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor)
        ])

        if section == .advancedSettings {
            let activeItems = UnifiedSettingsItem.activeItems
            if activeItems.indices.contains(row), activeItems[row] == .anisetteServers {
                let currentURL = SettingsAnisetteDefaultsHelper.currentServerURL
                let currentRecord = GoodAnisetteRegistryManager.shared.record(forServerAddress: currentURL)
                let goodCount = GoodAnisetteRegistryManager.shared.allMergedGoodRecords().count

                let pillText: String
                let pillColor: UIColor
                if currentRecord != nil {
                    pillText = "✓ Máy chủ tốt"
                    pillColor = CSSTheme.green
                } else if goodCount > 0 {
                    pillText = "\(goodCount) tốt"
                    pillColor = CSSTheme.blue
                } else {
                    pillText = "Chưa có dữ liệu từ người dùng"
                    pillColor = CSSTheme.mutedText
                }

                let pillContainer = UIView()
                pillContainer.tag = anisettePillTag
                pillContainer.translatesAutoresizingMaskIntoConstraints = false
                pillContainer.isUserInteractionEnabled = false
                pillContainer.backgroundColor = pillColor.withAlphaComponent(0.14)
                pillContainer.layer.cornerRadius = 10.5
                pillContainer.layer.borderWidth = 1.0
                pillContainer.layer.borderColor = CSSTheme.cg(pillColor.withAlphaComponent(0.32), for: traitCollection)

                let pillLabel = UILabel()
                pillLabel.tag = anisettePillTag
                pillLabel.translatesAutoresizingMaskIntoConstraints = false
                pillLabel.text = pillText
                pillLabel.font = UIFont.systemFont(ofSize: 11, weight: .bold)
                pillLabel.textColor = pillColor
                pillLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
                pillContainer.addSubview(pillLabel)

                cell.contentView.addSubview(pillContainer)

                NSLayoutConstraint.activate([
                    pillContainer.trailingAnchor.constraint(equalTo: chevronView.leadingAnchor, constant: -8),
                    pillContainer.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
                    pillContainer.heightAnchor.constraint(equalToConstant: 21),

                    pillLabel.leadingAnchor.constraint(equalTo: pillContainer.leadingAnchor, constant: 8),
                    pillLabel.trailingAnchor.constraint(equalTo: pillContainer.trailingAnchor, constant: -8),
                    pillLabel.centerYAnchor.constraint(equalTo: pillContainer.centerYAnchor)
                ])
            }
        }
    }

    private func resolveTargetCardView(for cell: UITableViewCell) -> UIView {
        if let cardView = cell.subviews.first(where: {
            $0 !== cell.contentView &&
            $0 !== cell.selectedBackgroundView &&
            $0 !== cell.backgroundView &&
            !($0 is UIControl)
        }) {
            return cardView
        }
        return cell.contentView
    }

    private func clearIntermediateBackgrounds(in view: UIView, keeping targetCardView: UIView) {
        for sub in view.subviews {
            if sub === targetCardView || sub is UIButton || sub is UISwitch || sub.tag == 8888 || sub.tag == 8889 || sub.tag == 8890 || sub.tag == 8891 {
                continue
            }
            sub.backgroundColor = .clear
            clearIntermediateBackgrounds(in: sub, keeping: targetCardView)
        }
    }

    private func enforceUniformCardBackgroundOnAccountRows() {
        guard self.isViewLoaded else { return }
        let modeStyle = SettingsAppearanceMode.current.interfaceStyle
        for row in 0..<3 {
            let indexPath = IndexPath(row: row, section: Section.account.rawValue)
            guard let cell = self.tableView.cellForRow(at: indexPath) else { continue }
            cell.overrideUserInterfaceStyle = modeStyle
            cell.backgroundColor = .clear
            cell.contentView.backgroundColor = .clear
            cell.backgroundView = nil
            if #available(iOS 14.0, tvOS 14.0, *) {
                var bgConfig = UIBackgroundConfiguration.clear()
                bgConfig.backgroundColor = .clear
                cell.backgroundConfiguration = bgConfig
            }
            let targetCardView = resolveTargetCardView(for: cell)
            targetCardView.overrideUserInterfaceStyle = modeStyle
            targetCardView.backgroundColor = CSSTheme.white
            targetCardView.layer.backgroundColor = CSSTheme.cg(CSSTheme.white, for: traitCollection)
            clearIntermediateBackgrounds(in: cell.contentView, keeping: targetCardView)
        }
    }

    private func styleInnerCardOfCell(_ cell: UITableViewCell, at indexPath: IndexPath, totalRows: Int) {
        if let appearanceCell = cell as? AppearanceSelectorTableViewCell {
            appearanceCell.overrideUserInterfaceStyle = SettingsAppearanceMode.current.interfaceStyle
            appearanceCell.refreshAppearance(
                selected: SettingsAppearanceMode.current,
                isExpanded: self.isAppearanceExpanded,
                isFirstRow: indexPath.row == 0,
                isLastRow: indexPath.row == totalRows - 1
            )
            return
        }

        let modeStyle = SettingsAppearanceMode.current.interfaceStyle
        cell.overrideUserInterfaceStyle = modeStyle
        cell.selectionStyle = .none
        cell.backgroundView = nil
        cell.selectedBackgroundView = UIView()
        cell.selectedBackgroundView?.backgroundColor = .clear
        if #available(iOS 14.0, tvOS 14.0, *) {
            var bgConfig = UIBackgroundConfiguration.clear()
            bgConfig.backgroundColor = .clear
            cell.backgroundConfiguration = bgConfig
        }

        cell.backgroundColor = .clear
        cell.contentView.backgroundColor = .clear

        let targetCardView = resolveTargetCardView(for: cell)
        targetCardView.overrideUserInterfaceStyle = modeStyle
        targetCardView.backgroundColor = CSSTheme.white
        targetCardView.layer.backgroundColor = CSSTheme.cg(CSSTheme.white, for: traitCollection)

        clearIntermediateBackgrounds(in: cell.contentView, keeping: targetCardView)

        let section = Section.allCases[indexPath.section]

        let effectiveTotalRows = (section == .account) ? 3 : totalRows

        var corners: CACornerMask = []
        if effectiveTotalRows == 1 {
            corners = [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        } else if indexPath.row == 0 {
            corners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        } else if indexPath.row == effectiveTotalRows - 1 {
            corners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        }

        targetCardView.layer.cornerRadius = corners.isEmpty ? 0 : CSSTheme.cornerRadius
        targetCardView.layer.maskedCorners = corners
        targetCardView.layer.masksToBounds = true

        cell.layer.masksToBounds = (section == .account && indexPath.row < 3)
        if effectiveTotalRows > 1 {
            cell.layer.shadowOpacity = 0.0
        } else {
            let isDark = (traitCollection.userInterfaceStyle == .dark)
            cell.layer.shadowColor = CSSTheme.cg(CSSTheme.cardShadowColor, for: traitCollection)
            cell.layer.shadowOffset = CGSize(width: 0, height: 5)
            cell.layer.shadowRadius = 10
            cell.layer.shadowOpacity = isDark ? 0.28 : 0.07
        }

        self.attachChevronInsideCard(cell: cell, targetCardView: targetCardView, section: section, row: indexPath.row)

        let sepTag = 8888
        cell.contentView.viewWithTag(sepTag)?.removeFromSuperview()
        if indexPath.row < effectiveTotalRows - 1 {
            let sep = UIView()
            sep.tag = sepTag
            sep.backgroundColor = CSSTheme.border
            sep.translatesAutoresizingMaskIntoConstraints = false
            cell.contentView.addSubview(sep)
            NSLayoutConstraint.activate([
                sep.leadingAnchor.constraint(equalTo: targetCardView.leadingAnchor, constant: 52),
                sep.trailingAnchor.constraint(equalTo: targetCardView.trailingAnchor, constant: -16),
                sep.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor),
                sep.heightAnchor.constraint(equalToConstant: 1.0)
            ])
        }

        translateAndStyleLabelsInside(view: cell.contentView, section: section, row: indexPath.row)
    }

    private func restoreVisibleCellsCardBackground() {
        for cell in self.tableView.visibleCells {
            guard let indexPath = self.tableView.indexPath(for: cell) else { continue }
            let section = Section.allCases[indexPath.section]
            if section == .account && indexPath.row == 3 { continue }
            let totalRows = self.tableView(self.tableView, numberOfRowsInSection: indexPath.section)
            cell.setHighlighted(false, animated: false)
            cell.setSelected(false, animated: false)
            self.styleInnerCardOfCell(cell, at: indexPath, totalRows: totalRows)
        }
        self.enforceUniformCardBackgroundOnAccountRows()
    }

    private func translateStaticText(_ text: String) -> String {
        let cleaned = text
            .replacingOccurrences(of: "\u{FFFC}", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let dictionary: [String: String] = [
            "Sign in with Apple ID": "Đăng nhập bằng ID Apple",
            "Sign In with Apple ID": "Đăng nhập bằng ID Apple",
            "Sign In": "Đăng nhập",
            "Name": "Họ tên",
            "Email": "Email",
            "Type": "Loại tài khoản",
            "Account Type": "Loại tài khoản",
            "Free Developer Account": "Nhà phát triển Miễn phí",
            "Tài khoản Nhà phát triển Miễn phí": "Nhà phát triển Miễn phí",
            "Regular Account": "Tài khoản Miễn phí",
            "Developer Account": "Nhà phát triển",
            "Paid Developer Account": "Nhà phát triển Trả phí",
            "Tài khoản Nhà phát triển Trả phí": "Nhà phát triển Trả phí",
            "Individual": "Cá nhân",
            "Organization": "Tổ chức",
            "Unknown": "Không xác định",

            "Error Log": "Nhật ký lỗi hệ thống",
            "View Error Log": "Xem nhật ký lỗi hệ thống",
            "Clear Cache": "Xóa bộ nhớ đệm (Cache)",

            "Anisette Servers": "Máy chủ Anisette",
            "Anisette Server": "Máy chủ Anisette",
            "Pairing File Management": "Pairing & Thiết bị ghép nối",
            "Manage Pairing File": "Pairing & Thiết bị ghép nối",
            "Reset Pairing File": "Pairing & Thiết bị ghép nối",
            "Pairing File": "Pairing & Thiết bị ghép nối",
            "Pairing & Thiết bị ghép nối": "Pairing & Thiết bị ghép nối",
            "View Refresh Attempts": "Lịch sử làm mới ứng dụng",
            "Refresh Attempts": "Lịch sử làm mới ứng dụng",
            "Refresh SideJITServer": "Cấu hình máy chủ SideJITServer",
            "SideJITServer": "Cấu hình máy chủ SideJITServer",
            "Certificate Management": "Quản lý chứng chỉ (Certificate)",
            "Certificates Management": "Quản lý chứng chỉ (Certificate)",
            "User Customizations": "Tùy chỉnh giao diện & người dùng"
        ]

        return dictionary[cleaned] ?? cleaned
    }

    private func translateAndStyleLabelsInside(view: UIView, section: Section, row: Int) {
        let activeItems = UnifiedSettingsItem.activeItems
        let isClearCacheRow = (section == .advancedSettings && activeItems.indices.contains(row) && activeItems[row] == .clearCache)
        let isPairingRow = (section == .advancedSettings && activeItems.indices.contains(row) && activeItems[row] == .pairingAndDevices)
        let rowIconSpec = iconSpecForRow(section: section, row: row)

        for subview in view.subviews {
            if subview.tag == 8891 {
                continue
            }
            if let label = subview as? UILabel {
                if subview.superview is UIButton {
                    continue
                }
                label.backgroundColor = .clear

                if label == self.accountNameLabel || label == self.accountEmailLabel || label == self.accountTypeLabel {
                    if label == self.accountTypeLabel, let typeText = label.text {
                        label.text = translateStaticText(typeText)
                    }
                    label.textColor = (label == self.accountNameLabel) ? CSSTheme.blue : CSSTheme.purple
                    label.font = UIFont.systemFont(ofSize: 14.5, weight: .bold)
                    label.textAlignment = .right
                    label.adjustsFontSizeToFitWidth = true
                    label.minimumScaleFactor = 0.8
                } else {
                    let rawText = label.attributedText?.string ?? label.text ?? ""
                    let cleanText = isPairingRow ? "Pairing & Thiết bị ghép nối" : translateStaticText(rawText)
                    guard !cleanText.isEmpty else { continue }

                    let font: UIFont
                    let textColor: UIColor

                    if section == .signIn {
                        textColor = CSSTheme.blue
                        font = UIFont.systemFont(ofSize: 16, weight: .bold)
                    } else if isClearCacheRow {
                        textColor = CSSTheme.magenta
                        font = UIFont.systemFont(ofSize: 15.5, weight: .bold)
                    } else if label.textColor == .systemRed && !isPairingRow {
                        textColor = CSSTheme.magenta
                        font = UIFont.systemFont(ofSize: 15.5, weight: .semibold)
                    } else {
                        textColor = CSSTheme.pureBlack
                        font = UIFont.systemFont(ofSize: 15.5, weight: .bold)
                    }

                    label.textAlignment = .left

                    if let spec = rowIconSpec {
                        let badgeImg = renderInlineBadgeImage(symbol: spec.symbol, color: spec.color)
                        let attachment = NSTextAttachment()
                        attachment.image = badgeImg
                        let yOffset = (font.capHeight - 28.0) / 2.0
                        attachment.bounds = CGRect(x: 0, y: yOffset, width: 28, height: 28)

                        let fullAttr = NSMutableAttributedString(attachment: attachment)
                        fullAttr.append(NSAttributedString(
                            string: "   " + cleanText,
                            attributes: [
                                .font: font,
                                .foregroundColor: textColor
                            ]
                        ))
                        label.attributedText = fullAttr
                    } else {
                        label.text = cleanText
                        label.font = font
                        label.textColor = textColor
                    }
                }
            }
            translateAndStyleLabelsInside(view: subview, section: section, row: row)
        }
    }

    @objc private func toggleAccountDetailsVisibility(_ sender: UIButton) {
        self.isAccountDetailsExpanded.toggle()

        UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.85, initialSpringVelocity: 0.5, options: .curveEaseInOut) {
            self.tableView.beginUpdates()
            self.tableView.endUpdates()

            if let headerView = self.tableView.headerView(forSection: Section.account.rawValue) as? SettingsHeaderFooterView {
                self.prepare(headerView, for: .account, isHeader: true)
            }

            for row in 0..<3 {
                let idx = IndexPath(row: row, section: Section.account.rawValue)
                if let cell = self.tableView.cellForRow(at: idx) {
                    cell.alpha = self.isAccountDetailsExpanded ? 1.0 : 0.0
                    cell.isHidden = !self.isAccountDetailsExpanded
                    self.styleInnerCardOfCell(cell, at: idx, totalRows: 3)
                }
            }
            self.enforceUniformCardBackgroundOnAccountRows()
        } completion: { [weak self] _ in
            self?.restoreVisibleCellsCardBackground()
        }
    }

    private func toggleAppearanceVisibility() {
        self.isAppearanceExpanded.toggle()

        guard let row = UnifiedSettingsItem.activeItems.firstIndex(of: .appearance) else { return }
        let idx = IndexPath(row: row, section: Section.advancedSettings.rawValue)
        let totalRows = self.tableView(self.tableView, numberOfRowsInSection: Section.advancedSettings.rawValue)

        UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.85, initialSpringVelocity: 0.5, options: .curveEaseInOut) {
            self.tableView.beginUpdates()
            self.tableView.endUpdates()

            if let appearanceCell = self.tableView.cellForRow(at: idx) as? AppearanceSelectorTableViewCell {
                appearanceCell.refreshAppearance(
                    selected: SettingsAppearanceMode.current,
                    isExpanded: self.isAppearanceExpanded,
                    isFirstRow: idx.row == 0,
                    isLastRow: idx.row == totalRows - 1
                )
                appearanceCell.layoutIfNeeded()
            }
        } completion: { [weak self] _ in
            self?.restoreVisibleCellsCardBackground()
        }
    }
}

private extension SettingsViewController
{
    private func getVersionAttributedString() -> NSAttributedString {
        var appVersion = Bundle.Info.activeBundleVersion
        appVersion = appVersion.replacingOccurrences(of: "Version ", with: "Phiên bản ")
        let iosVersion = "iOS \(UIDevice.current.systemVersion) (Bản dựng \(ProcessInfo.processInfo.operatingSystemBuild))"

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = .center
        paragraphStyle.lineSpacing = 4

        let fullString = NSMutableAttributedString()

        let appVersionAttr = NSAttributedString(
            string: "📦 " + appVersion,
            attributes: [
                .font: UIFont.systemFont(ofSize: 13.5, weight: .bold),
                .foregroundColor: CSSTheme.blue,
                .paragraphStyle: paragraphStyle
            ]
        )

        let iosVersionAttr = NSAttributedString(
            string: "\n" + iosVersion,
            attributes: [
                .font: UIFont.systemFont(ofSize: 11.5, weight: .semibold),
                .foregroundColor: CSSTheme.purple,
                .paragraphStyle: paragraphStyle
            ]
        )

        fullString.append(appVersionAttr)
        fullString.append(iosVersionAttr)
        return fullString
    }

    @objc private func copyVersionLabelTapped() {
        let appVersion = Bundle.Info.activeBundleVersion
        let iosVersion = "iOS \(UIDevice.current.systemVersion) (\(ProcessInfo.processInfo.operatingSystemBuild))"
        let fullText = "\(appVersion)\n\(iosVersion)"
        #if !os(tvOS)
        UIPasteboard.general.string = fullText.hasPrefix("Version ") ? String(fullText.dropFirst("Version ".count)) : fullText
        #endif

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = .center
        let attributed = NSMutableAttributedString(
            string: "Đã sao chép phiên bản! ",
            attributes: [
                .font: UIFont.systemFont(ofSize: 14, weight: .bold),
                .foregroundColor: CSSTheme.blue,
                .paragraphStyle: paragraphStyle
            ]
        )
        attributed.append(NSAttributedString(string: "✓", attributes: [
            .font: UIFont.systemFont(ofSize: 14, weight: .bold),
            .foregroundColor: CSSTheme.green
        ]))

        self.versionLabel?.attributedText = attributed
        if let footerLabel = self.tableView.tableFooterView?.viewWithTag(7771) as? UILabel {
            footerLabel.attributedText = attributed
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            guard let self = self else { return }
            let normalAttr = self.getVersionAttributedString()
            self.versionLabel?.attributedText = normalAttr
            if let footerLabel = self.tableView.tableFooterView?.viewWithTag(7771) as? UILabel {
                footerLabel.attributedText = normalAttr
            }
        }
    }

    private func update()
    {
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            let currentActiveTeam = try? await AuthManager.shared.getAuthenticatedTeam()
            let appleID = AuthManager.shared.currentAppleID
            verboseLog("[SettingsVC] update() called. activeTeam: \(currentActiveTeam?.identifier ?? "nil"), account: \(appleID ?? "nil")")

            if let team = currentActiveTeam, AuthManager.shared.isAuthenticated
            {
                self.accountNameLabel.text = team.name
                self.accountEmailLabel.text = appleID
                self.accountTypeLabel.text = self.translateStaticText(team.type.localizedDescription)

                self.activeTeam = team
                self.startAccountVerification(for: team)
            }
            else
            {
                self.activeTeam = nil
                self.accountVerificationTask?.cancel()
                self.accountVerificationTask = nil
                self.accountStatus = .completed
                self.updateAccountCardRowStyles()
            }
            self.tableView.reloadData()
            self.restoreVisibleCellsCardBackground()
        }

        self.forceDisableRemovedSettings()

        self.disableResponseCachingSwitch?.isOn = UserDefaults.standard.responseCachingDisabled
        self.verboseOperationsLoggingSwitch?.isOn = UserDefaults.standard.isVerboseOperationsLoggingEnabled
        self.altSignVerboseLoggingSwitch?.isOn = UserDefaults.standard.isAltSignVerboseLoggingEnabled
        self.minimuxerVerboseLoggingSwitch?.isOn = UserDefaults.standard.isMinimuxerVerboseLoggingEnabled
        self.rotateLogsOnStartupSwitch?.isOn = UserDefaults.standard.isRotateLogsOnStartupEnabled
        self.recreateDatabaseSwitch?.isOn = UserDefaults.standard.recreateDatabaseOnNextStart

        if self.isViewLoaded
        {
            self.tableView.reloadData()
            self.restoreVisibleCellsCardBackground()
        }
    }

    private func startAccountVerification(for team: ALTTeam)
    {
        self.accountVerificationTask?.cancel()
        self.accountVerificationTask = Task { @MainActor [weak self] in
            guard let self = self else { return }
            if !UserDefaults.standard.isDeviceRegistered {
                self.accountStatus = .checking
                self.tableView.reloadData()
                self.updateAccountCardRowStyles()
            }
            let status = await AccountVerificationRow.verifyStatus(for: team)
            if !Task.isCancelled {
                self.accountStatus = status
                self.tableView.reloadData()
                self.updateAccountCardRowStyles()
            }
        }
    }

    private func updateAccountCardRowStyles()
    {
        guard self.isViewLoaded else { return }
        for row in 0..<3 {
            let indexPath = IndexPath(row: row, section: Section.account.rawValue)
            if let cell = self.tableView.cellForRow(at: indexPath) as? InsetGroupTableViewCell {
                if row == 0 {
                    cell.style = .top
                } else if row == 1 {
                    cell.style = .middle
                } else if row == 2 {
                    cell.style = .bottom
                }
                self.styleInnerCardOfCell(cell, at: indexPath, totalRows: 3)
            }
        }
        self.enforceUniformCardBackgroundOnAccountRows()
    }

    private func resolvePendingAccountActions()
    {
        guard let team = self.activeTeam else { return }
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            await AccountVerificationRow.resolvePendingActions(for: self.accountStatus, team: team, presentingViewController: self)
            self.startAccountVerification(for: team)
        }
    }

    private func setSectionHeaderTitle(_ label: UILabel, iconName: String, title: String) {
        let attachment = NSTextAttachment()
        let config = UIImage.SymbolConfiguration(pointSize: 13.5, weight: .heavy)
        let resolvedBlue = CSSTheme.blue.resolvedColor(with: traitCollection)
        attachment.image = UIImage(systemName: iconName, withConfiguration: config)?.withTintColor(resolvedBlue, renderingMode: .alwaysOriginal)

        let attr = NSMutableAttributedString(attachment: attachment)
        attr.append(NSAttributedString(
            string: "  " + title,
            attributes: [
                .font: UIFont.systemFont(ofSize: 14.5, weight: .heavy),
                .foregroundColor: CSSTheme.blue
            ]
        ))
        label.attributedText = attr
    }

    private func prepare(_ settingsHeaderFooterView: SettingsHeaderFooterView, for section: Section, isHeader: Bool)
    {
        settingsHeaderFooterView.primaryLabel.isHidden = !isHeader
        settingsHeaderFooterView.secondaryLabel.isHidden = isHeader
        settingsHeaderFooterView.button.isHidden = true

        settingsHeaderFooterView.primaryLabel.textColor = CSSTheme.blue
        settingsHeaderFooterView.primaryLabel.font = UIFont.systemFont(ofSize: 14.5, weight: .heavy)
        settingsHeaderFooterView.secondaryLabel.textColor = CSSTheme.mutedText
        settingsHeaderFooterView.secondaryLabel.font = UIFont.systemFont(ofSize: 13, weight: .medium)

        let toggleAccountTag = 9992
        let modeBadgeTag = 9993
        settingsHeaderFooterView.contentView.viewWithTag(toggleAccountTag)?.removeFromSuperview()
        settingsHeaderFooterView.contentView.viewWithTag(modeBadgeTag)?.removeFromSuperview()

        let underlineTag = 9991
        settingsHeaderFooterView.contentView.viewWithTag(underlineTag)?.removeFromSuperview()
        if isHeader {
            let underline = UIView()
            underline.tag = underlineTag
            underline.backgroundColor = CSSTheme.blue
            underline.layer.cornerRadius = 1.75
            underline.translatesAutoresizingMaskIntoConstraints = false
            settingsHeaderFooterView.contentView.addSubview(underline)
            NSLayoutConstraint.activate([
                underline.leadingAnchor.constraint(equalTo: settingsHeaderFooterView.primaryLabel.leadingAnchor),
                underline.topAnchor.constraint(equalTo: settingsHeaderFooterView.primaryLabel.bottomAnchor, constant: 2),
                underline.widthAnchor.constraint(equalToConstant: 38),
                underline.heightAnchor.constraint(equalToConstant: 3.5)
            ])
        }

        settingsHeaderFooterView.layoutMargins.bottom = isHeader ? 6 : 8

        switch section
        {
        case .signIn:
            if isHeader {
                setSectionHeaderTitle(settingsHeaderFooterView.primaryLabel, iconName: "person.crop.circle.fill", title: "TÀI KHOẢN APPLE ID")
            } else {
                settingsHeaderFooterView.secondaryLabel.text = "Đăng nhập bằng ID Apple của bạn để tải xuống và làm mới ứng dụng từ SideStore."
            }

        case .account:
            setSectionHeaderTitle(settingsHeaderFooterView.primaryLabel, iconName: "person.text.rectangle.fill", title: "TÀI KHOẢN")

            let toggleBtn = UIButton(type: .system)
            toggleBtn.tag = toggleAccountTag
            toggleBtn.translatesAutoresizingMaskIntoConstraints = false
            let eyeSymbol = self.isAccountDetailsExpanded ? "eye.slash.fill" : "eye.fill"
            let eyeConfig = UIImage.SymbolConfiguration(pointSize: 10.5, weight: .bold)
            toggleBtn.setImage(UIImage(systemName: eyeSymbol, withConfiguration: eyeConfig), for: .normal)
            let toggleTitle = self.isAccountDetailsExpanded ? "  Ẩn ▲  " : "  Hiện ▼  "
            toggleBtn.setTitle(toggleTitle, for: .normal)
            toggleBtn.tintColor = CSSTheme.alwaysWhite
            toggleBtn.setTitleColor(CSSTheme.alwaysWhite, for: .normal)
            toggleBtn.titleLabel?.font = UIFont.systemFont(ofSize: 11.5, weight: .bold)
            toggleBtn.backgroundColor = self.isAccountDetailsExpanded ? CSSTheme.purple : CSSTheme.blue
            toggleBtn.layer.cornerRadius = 12
            toggleBtn.layer.shadowColor = CSSTheme.cg(CSSTheme.blue, for: traitCollection)
            toggleBtn.layer.shadowOffset = CGSize(width: 0, height: 2)
            toggleBtn.layer.shadowRadius = 4
            toggleBtn.layer.shadowOpacity = 0.25
            toggleBtn.addTarget(self, action: #selector(toggleAccountDetailsVisibility(_:)), for: .touchUpInside)

            settingsHeaderFooterView.contentView.addSubview(toggleBtn)

            let signOutBtn = settingsHeaderFooterView.button!
            signOutBtn.removeTarget(nil, action: nil, for: .allEvents)
            signOutBtn.setTitle("  ĐĂNG XUẤT  ", for: .normal)
            signOutBtn.setTitleColor(CSSTheme.alwaysWhite, for: .normal)
            signOutBtn.titleLabel?.font = UIFont.systemFont(ofSize: 11, weight: .bold)
            signOutBtn.backgroundColor = CSSTheme.magenta
            signOutBtn.layer.cornerRadius = 12
            signOutBtn.layer.shadowColor = CSSTheme.cg(CSSTheme.magenta, for: traitCollection)
            signOutBtn.layer.shadowOffset = CGSize(width: 0, height: 2)
            signOutBtn.layer.shadowRadius = 5
            signOutBtn.layer.shadowOpacity = 0.3
            signOutBtn.addTarget(self, action: #selector(SettingsViewController.signOut(_:)), for: .primaryActionTriggered)
            signOutBtn.isHidden = false

            NSLayoutConstraint.activate([
                toggleBtn.leadingAnchor.constraint(equalTo: settingsHeaderFooterView.primaryLabel.trailingAnchor, constant: 10),
                toggleBtn.centerYAnchor.constraint(equalTo: settingsHeaderFooterView.primaryLabel.centerYAnchor),
                toggleBtn.heightAnchor.constraint(equalToConstant: 24)
            ])

        case .advancedSettings:
            if isHeader {
                setSectionHeaderTitle(settingsHeaderFooterView.primaryLabel, iconName: "slider.horizontal.below.square.filled.and.square", title: "TRUNG TÂM CÀI ĐẶT & HỆ THỐNG")
            } else {
                settingsHeaderFooterView.secondaryLabel.text = ""
            }

        case .display, .patreon, .appRefresh, .instructions, .techyThings, .credits, .betaTesting, .diagnostics:
            break
        }
    }

    private func preferredHeight(for settingsHeaderFooterView: SettingsHeaderFooterView, in section: Section, isHeader: Bool) -> CGFloat
    {
        let widthConstraint = settingsHeaderFooterView.contentView.widthAnchor.constraint(equalToConstant: tableView.bounds.width)
        NSLayoutConstraint.activate([widthConstraint])
        defer { NSLayoutConstraint.deactivate([widthConstraint]) }

        self.prepare(settingsHeaderFooterView, for: section, isHeader: isHeader)

        let size = settingsHeaderFooterView.contentView.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        if section == .account && isHeader {
            return max(34, size.height)
        }
        return size.height + (isHeader ? 4 : 0)
    }

    private func isSectionHidden(_ section: Section) -> Bool
    {
        switch section {
        case .signIn, .account, .advancedSettings:
            return false
        case .display, .patreon, .appRefresh, .instructions, .techyThings, .credits, .betaTesting, .diagnostics:
            return true
        }
    }
}

private extension SettingsViewController
{
    private func signIn()
    {
        debugLog("[SettingsVC] signIn() invoked by user action")
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            do {
                let result = try await AuthManager.shared.signIn(presentingViewController: self)
                debugLog("[SettingsVC] signIn() authentication succeeded for team: \(result.team.name) (\(result.team.identifier))")
            } catch is CancellationError {
                debugLog("[SettingsVC] signIn() authentication cancelled by user")
            } catch {
                debugLog("[SettingsVC] signIn() authentication failed with error: \(error)")
                let toastView = ToastView(error: error)
                toastView.show(in: self.view)
            }

            debugLog("[SettingsVC] signIn() calling update()...")
            self.update()
        }
    }

    @objc private func signOut(_ sender: UIBarButtonItem)
    {
        debugLog("[SettingsVC] signOut() invoked by user action")
        let contentVC = SignOutAlertViewController()

        let alertController = UIAlertController(
            title: "Đăng xuất tài khoản",
            message: "Bạn có chắc chắn muốn đăng xuất không? Bạn sẽ không thể cài đặt hoặc làm mới ứng dụng sau khi đăng xuất.",
            preferredStyle: .alert
        )

        alertController.setValue(contentVC, forKey: "contentViewController")

        let cancelAction = UIAlertAction(title: "Hủy", style: .cancel, handler: nil)

        let signOutAction = UIAlertAction(title: "Đăng xuất", style: .destructive) { [weak self] _ in
            let keepCert = contentVC.isChecked
            let keepAnisette = contentVC.isKeepAnisetteChecked
            let keepAnisetteHeaders = contentVC.isKeepAnisetteHeadersChecked
            let keepSideSignHeaders = contentVC.isKeepSideSignHeadersChecked
            Task { @MainActor [weak self] in
                await AuthManager.shared.signOut(
                    keepCertificate: keepCert,
                    keepAnisetteData: keepAnisette,
                    keepAnisetteHeaders: keepAnisetteHeaders,
                    keepSideSignHeaders: keepSideSignHeaders
                )
                self?.update()
            }
        }

        alertController.addAction(cancelAction)
        alertController.addAction(signOutAction)

        self.present(alertController, animated: true, completion: nil)
    }

    @IBAction private func toggleDisableAppLimit(_ sender: UISwitch) {
        sender.setOn(true, animated: false)
        UserDefaults.standard.isAppLimitDisabled = true
    }

    @IBAction private func toggleIsBackgroundRefreshEnabled(_ sender: UISwitch) {
        sender.setOn(false, animated: false)
        UserDefaults.standard.isBackgroundRefreshEnabled = false
    }

    @IBAction private func toggleNoIdleTimeoutEnabled(_ sender: UISwitch) {
        sender.setOn(false, animated: false)
        UserDefaults.standard.isIdleTimeoutDisableEnabled = false
    }

    @IBAction private func toggleVerboseOperationsLogging(_ sender: UISwitch) {
        UserDefaults.standard.isVerboseOperationsLoggingEnabled = sender.isOn
    }

    @IBAction private func toggleAltSignVerboseLogging(_ sender: UISwitch) {
        UserDefaults.standard.isAltSignVerboseLoggingEnabled = sender.isOn
        AltSign.setLogging(sender.isOn)
    }

    @IBAction private func toggleMinimuxerVerboseLogging(_ sender: UISwitch) {
        UserDefaults.standard.isMinimuxerVerboseLoggingEnabled = sender.isOn
        minimuxerSetLogging(sender.isOn)
    }

    @IBAction private func toggleRotateLogsOnStartup(_ sender: UISwitch) {
        UserDefaults.standard.isRotateLogsOnStartupEnabled = sender.isOn
        let suffixFormat: SuffixFormat = sender.isOn ? .timestamp : .none
        let appDelegate = UIApplication.shared.delegate as! AppDelegate
        appDelegate.consoleLog.updateConfiguration(baseName: "console", suffixFormat: suffixFormat, policy: .immediate)
    }

    @IBAction private func toggleRecreateDatabaseSwitch(_ sender: UISwitch) {
        UserDefaults.standard.recreateDatabaseOnNextStart = sender.isOn
        guard sender.isOn else { return }

        DispatchQueue.global().async {
            for time in (1...3).reversed() {
                DispatchQueue.main.async {
                    guard UserDefaults.standard.recreateDatabaseOnNextStart else { return }
                    let toast = ToastView(text: "Đã lên lịch xóa Cơ sở dữ liệu ở lần mở tới", detailText: "Ứng dụng sẽ đóng sau \(time) giây...")
                    toast.tintColor = CSSTheme.purple
                    toast.preferredDuration = 1
                    toast.show(in: self)
                }
                sleep(1)
            }

            DispatchQueue.main.async {
                guard UserDefaults.standard.recreateDatabaseOnNextStart else { return }
                exit(0)
            }
        }
    }

    @IBAction private func toggleEnableBetaUpdates(_ sender: UISwitch) {
        sender.setOn(false, animated: false)
        UserDefaults.standard.isBetaUpdatesEnabled = false
    }

    @IBAction private func toggleDisableResponseCaching(_ sender: UISwitch) {
        UserDefaults.standard.responseCachingDisabled = sender.isOn
    }

    private func clearCache()
    {
        let makeCacheTitle: (String) -> String = { sizeString in
            String(format: "Dung lượng đệm: %@", sizeString)
        }
        let alertController = UIAlertController(title: makeCacheTitle("Đang tính toán…"),
                                                message: "Thao tác này sẽ xóa toàn bộ tệp tạm thời cũng như bản sao lưu của các ứng dụng đã gỡ cài đặt.",
                                                preferredStyle: .actionSheet)
        alertController.addAction(UIAlertAction(title: "Hủy", style: .cancel) { [weak self] _ in
            self?.tableView.indexPathForSelectedRow.map { self?.tableView.deselectRow(at: $0, animated: true) }
            self?.restoreVisibleCellsCardBackground()
        })
        alertController.addAction(UIAlertAction(title: "Xóa bộ nhớ đệm", style: .destructive) { [weak self] _ in
            AppManager.shared.clearAppCache { result in
                DispatchQueue.main.async {
                    self?.tableView.indexPathForSelectedRow.map { self?.tableView.deselectRow(at: $0, animated: true) }
                    self?.restoreVisibleCellsCardBackground()
                    switch result {
                    case .success: break
                    case .failure(let error):
                        let alertController = UIAlertController(title: "Không thể xóa bộ nhớ đệm", message: error.localizedDescription, preferredStyle: .alert)
                        alertController.addAction(.ok)
                        self?.present(alertController, animated: true)
                    }
                }
            }
        })

        if let popoverController = alertController.popoverPresentationController {
            popoverController.sourceView = self.view
            popoverController.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 0, height: 0)
        }

        self.present(alertController, animated: true)

        CacheManager.shared.formattedCacheSize { [weak alertController] sizeString in
            DispatchQueue.main.async {
                alertController?.title = makeCacheTitle(sizeString)
            }
        }
    }

    @IBAction private func handleDebugModeGesture(_ gestureRecognizer: UISwipeGestureRecognizer)
    {
        UserDefaults.standard.isDebugModeEnabled = false
    }

    private func openTwitter(username: String)
    {
        let twitterAppURL = URL(string: "twitter://user?screen_name=" + username)!
        UIApplication.shared.open(twitterAppURL, options: [:]) { (success) in
            if success {
                if let selectedIndexPath = self.tableView.indexPathForSelectedRow {
                    self.tableView.deselectRow(at: selectedIndexPath, animated: true)
                }
            } else {
                let safariURL = URL(string: "https://twitter.com/" + username)!
                self.openWebURL(safariURL, preferredTintColor: CSSTheme.blue)
            }
        }
    }

    private func openMastodon(username: String)
    {
        let components = username.split(separator: "@")
        guard components.count == 2 else { return }
        let server = String(components[1])
        let username = "@" + String(components[0])
        guard let serverURL = URL(string: "https://" + server) else { return }
        let mastodonURL = serverURL.appendingPathComponent(username)
        UIApplication.shared.open(mastodonURL, options: [:])
    }

    private func openThreads(username: String)
    {
        let safariURL = URL(string: "https://www.threads.net/@" + username)!
        UIApplication.shared.open(safariURL, options: [:])
    }

    @IBAction private func followAltStoreMastodon() { self.openMastodon(username: "@sidestoreio@fosstodon.org") }
    @IBAction private func followAltStoreThreads() { self.openThreads(username: "sidestore.io") }
    @IBAction private func followAltStoreTwitter() { self.openTwitter(username: "sidestoreio") }
    @objc @IBAction private func followAltStoreGitHub() { UIApplication.shared.open(AppConstants.URLs.sideStoreGitHub, options: [:]) }

    private func presentAnisetteSheet() {
        let sheetView = SettingsAnisetteSheetView(onDismiss: { [weak self] in
            DispatchQueue.main.async {
                self?.restoreVisibleCellsCardBackground()
            }
        })
        let hostingController = UIHostingController(rootView: sheetView)
        hostingController.overrideUserInterfaceStyle = SettingsAppearanceMode.current.interfaceStyle
        hostingController.presentationController?.delegate = self
        self.present(hostingController, animated: true) { [weak self] in
            self?.restoreVisibleCellsCardBackground()
        }
    }

    private func presentPairingSheet() {
        let sheetView = SettingsPairingSheetView(onDismiss: { [weak self] in
            DispatchQueue.main.async {
                self?.restoreVisibleCellsCardBackground()
            }
        })
        let hostingController = UIHostingController(rootView: sheetView)
        hostingController.overrideUserInterfaceStyle = SettingsAppearanceMode.current.interfaceStyle
        hostingController.presentationController?.delegate = self
        self.present(hostingController, animated: true) { [weak self] in
            self?.restoreVisibleCellsCardBackground()
        }
    }
}

extension SettingsViewController: UIAdaptivePresentationControllerDelegate {
    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        self.restoreVisibleCellsCardBackground()
    }
}

private extension SettingsViewController
{
    @objc private func openPatreonSettings(_ notification: Notification)
    {
    }

    @objc private func openErrorLog(_: Notification) {
        guard self.presentedViewController == nil else { return }
        self.navigationController?.popViewController(animated: false)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            self.performSegue(withIdentifier: "showErrorLog", sender: nil)
        }
    }

    @objc private func handleAnisetteRegistryOrServerUpdated(_ notification: Notification) {
        guard self.isViewLoaded else { return }
        self.restoreVisibleCellsCardBackground()
    }
}

extension SettingsViewController
{
    override func numberOfSections(in tableView: UITableView) -> Int
    {
        return Section.allCases.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String?
    {
        return nil
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String?
    {
        return nil
    }

    override func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool
    {
        return false
    }

    override func tableView(_ tableView: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool
    {
        return false
    }

    override func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat
    {
        let section = Section.allCases[indexPath.section]
        if isSectionHidden(section) {
            return 0.0
        }

        if section == .account {
            if indexPath.row < 3 && !self.isAccountDetailsExpanded {
                return 0.0
            }
            if indexPath.row < 3 {
                return 48.0
            }
            if indexPath.row == 3 {
                return AccountVerificationRow.preferredHeight
            }
        }

        if section == .advancedSettings {
            let activeItems = UnifiedSettingsItem.activeItems
            guard activeItems.indices.contains(indexPath.row) else { return 0.0 }
            if activeItems[indexPath.row] == .appearance {
                return self.isAppearanceExpanded ? 104.0 : 50.0
            }
            let baseHeight = super.tableView(tableView, heightForRowAt: activeItems[indexPath.row].originalIndexPath)
            return max(baseHeight, 50.0)
        }

        return max(super.tableView(tableView, heightForRowAt: indexPath), 50.0)
    }

    override func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath)
    {
        let section = Section.allCases[indexPath.section]
        let totalRows = self.tableView(tableView, numberOfRowsInSection: indexPath.section)

        if let appearanceCell = cell as? AppearanceSelectorTableViewCell {
            appearanceCell.overrideUserInterfaceStyle = SettingsAppearanceMode.current.interfaceStyle
            appearanceCell.refreshAppearance(
                selected: SettingsAppearanceMode.current,
                isExpanded: self.isAppearanceExpanded,
                isFirstRow: indexPath.row == 0,
                isLastRow: indexPath.row == totalRows - 1
            )
            return
        }

        if section == .account {
            if indexPath.row < 3 {
                cell.clipsToBounds = true
                cell.isHidden = !self.isAccountDetailsExpanded
                cell.alpha = self.isAccountDetailsExpanded ? 1.0 : 0.0
            }

            if let insetCell = cell as? InsetGroupTableViewCell {
                if indexPath.row == 0 {
                    insetCell.style = .top
                } else if indexPath.row == 1 {
                    insetCell.style = .middle
                } else if indexPath.row == 2 {
                    insetCell.style = .bottom
                }
            } else if indexPath.row == 3, let actionCell = cell as? AccountVerificationRow {
                actionCell.style = .single
                actionCell.backgroundColor = .clear
                actionCell.contentView.backgroundColor = .clear
                if #available(iOS 14.0, tvOS 14.0, *) {
                    actionCell.backgroundConfiguration = .clear()
                }
                return
            }
        }

        self.styleInnerCardOfCell(cell, at: indexPath, totalRows: totalRows)

        if section == .account && indexPath.row < 3 {
            DispatchQueue.main.async { [weak self, weak cell] in
                guard let self = self, let cell = cell else { return }
                self.styleInnerCardOfCell(cell, at: indexPath, totalRows: 3)
            }
        }
    }

    override func tableView(_ tableView: UITableView, indentationLevelForRowAt indexPath: IndexPath) -> Int
    {
        let section = Section.allCases[indexPath.section]
        if section == .display || (section == .account && indexPath.row == 3) {
            return 0
        }
        if section == .advancedSettings {
            let activeItems = UnifiedSettingsItem.activeItems
            guard activeItems.indices.contains(indexPath.row) else { return 0 }
            if activeItems[indexPath.row] == .appearance {
                return 0
            }
            return super.tableView(tableView, indentationLevelForRowAt: activeItems[indexPath.row].originalIndexPath)
        }
        return super.tableView(tableView, indentationLevelForRowAt: indexPath)
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int
    {
        let section = Section.allCases[section]
        switch section
        {
        case _ where isSectionHidden(section): return 0
        case .signIn: return (self.activeTeam == nil) ? 1 : 0
        case .account: return (self.activeTeam == nil) ? 0 : (self.accountStatus == .completed ? 3 : 4)
        case .advancedSettings: return UnifiedSettingsItem.activeItems.count
        default: return 0
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell
    {
        let section = Section.allCases[indexPath.section]

        if section == .account && indexPath.row == 3 {
            let cell = tableView.dequeueReusableCell(withIdentifier: AccountVerificationRow.reuseIdentifier) as? AccountVerificationRow
                ?? AccountVerificationRow()
            cell.configure(with: self.accountStatus)
            cell.style = .single
            return cell
        }

        if section == .advancedSettings {
            let activeItems = UnifiedSettingsItem.activeItems
            if activeItems[indexPath.row] == .appearance {
                let cell = tableView.dequeueReusableCell(withIdentifier: AppearanceSelectorTableViewCell.reuseIdentifier) as? AppearanceSelectorTableViewCell
                    ?? AppearanceSelectorTableViewCell(style: .default, reuseIdentifier: AppearanceSelectorTableViewCell.reuseIdentifier)
                cell.overrideUserInterfaceStyle = SettingsAppearanceMode.current.interfaceStyle
                cell.refreshAppearance(
                    selected: SettingsAppearanceMode.current,
                    isExpanded: self.isAppearanceExpanded,
                    isFirstRow: indexPath.row == 0,
                    isLastRow: indexPath.row == activeItems.count - 1
                )
                cell.onSelectMode = { [weak self] mode in
                    self?.applyAppearanceModeSelection(mode)
                }
                cell.onToggleExpanded = { [weak self] in
                    self?.toggleAppearanceVisibility()
                }
                return cell
            }
        }

        let effectiveIndexPath: IndexPath
        if section == .advancedSettings {
            let activeItems = UnifiedSettingsItem.activeItems
            effectiveIndexPath = activeItems[indexPath.row].originalIndexPath
        } else {
            effectiveIndexPath = indexPath
        }

        let cell = super.tableView(tableView, cellForRowAt: effectiveIndexPath)
        cell.overrideUserInterfaceStyle = SettingsAppearanceMode.current.interfaceStyle
        cell.selectionStyle = .none

        if section == .account, let insetCell = cell as? InsetGroupTableViewCell {
            if indexPath.row == 0 {
                insetCell.style = .top
            } else if indexPath.row == 1 {
                insetCell.style = .middle
            } else if indexPath.row == 2 {
                insetCell.style = .bottom
            }
            let targetCardView = self.resolveTargetCardView(for: insetCell)
            targetCardView.backgroundColor = CSSTheme.white
        }

        if section == .advancedSettings,
           let insetCell = cell as? InsetGroupTableViewCell {
            let total = self.tableView(tableView, numberOfRowsInSection: indexPath.section)
            if total == 1 {
                insetCell.style = .single
            } else if indexPath.row == 0 {
                insetCell.style = .top
            } else if indexPath.row == total - 1 {
                insetCell.style = .bottom
            } else {
                insetCell.style = .middle
            }
            let targetCardView = self.resolveTargetCardView(for: insetCell)
            targetCardView.backgroundColor = CSSTheme.white
        }

        return cell
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView?
    {
        let section = Section.allCases[section]
        switch section
        {
        case _ where isSectionHidden(section): return nil
        case .signIn where self.activeTeam != nil: return nil
        case .account where self.activeTeam == nil: return nil
        case .signIn, .account, .display, .advancedSettings:
            let headerView = tableView.dequeueReusableHeaderFooterView(withIdentifier: "HeaderFooterView") as! SettingsHeaderFooterView
            self.prepare(headerView, for: section, isHeader: true)
            return headerView

        case .patreon, .appRefresh, .instructions, .techyThings, .credits, .betaTesting, .diagnostics:
            return nil
        }
    }

    override func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView?
    {
        let section = Section.allCases[section]
        switch section
        {
        case _ where isSectionHidden(section): return nil
        case .signIn where self.activeTeam != nil: return nil
        case .signIn, .display, .advancedSettings:
            let footerView = tableView.dequeueReusableHeaderFooterView(withIdentifier: "HeaderFooterView") as! SettingsHeaderFooterView
            self.prepare(footerView, for: section, isHeader: false)
            return footerView

        case .account, .patreon, .appRefresh, .credits, .techyThings, .instructions, .betaTesting, .diagnostics:
            return nil
        }
    }

    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat
    {
        let section = Section.allCases[section]
        switch section
        {
        case _ where isSectionHidden(section): return 0.01
        case .signIn where self.activeTeam != nil: return 0.01
        case .account where self.activeTeam == nil: return 0.01
        case .signIn, .account, .display, .advancedSettings:
            return self.preferredHeight(for: self.prototypeHeaderFooterView, in: section, isHeader: true)
        case .patreon, .appRefresh, .instructions, .techyThings, .credits, .betaTesting, .diagnostics:
            return 0.01
        }
    }

    override func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat
    {
        let section = Section.allCases[section]
        switch section
        {
        case _ where isSectionHidden(section): return 0.01
        case .signIn where self.activeTeam != nil: return 0.01
        case .display: return 12.0
        case .signIn, .advancedSettings:
            return self.preferredHeight(for: self.prototypeHeaderFooterView, in: section, isHeader: false)
        case .account, .patreon, .appRefresh, .credits, .techyThings, .instructions, .betaTesting, .diagnostics:
            return 0.01
        }
    }
}

extension SettingsViewController
{
    override func tableView(_ tableView: UITableView, didHighlightRowAt indexPath: IndexPath)
    {
        let section = Section.allCases[indexPath.section]
        guard section != .display else { return }

        if let cell = tableView.cellForRow(at: indexPath) {
            if !(section == .account && indexPath.row == 3) {
                let totalRows = self.tableView(tableView, numberOfRowsInSection: indexPath.section)
                self.styleInnerCardOfCell(cell, at: indexPath, totalRows: totalRows)
            }
        }
    }

    override func tableView(_ tableView: UITableView, didUnhighlightRowAt indexPath: IndexPath)
    {
        let section = Section.allCases[indexPath.section]
        guard section != .display else { return }

        if let cell = tableView.cellForRow(at: indexPath) {
            if !(section == .account && indexPath.row == 3) {
                let totalRows = self.tableView(tableView, numberOfRowsInSection: indexPath.section)
                DispatchQueue.main.async { [weak self] in
                    self?.styleInnerCardOfCell(cell, at: indexPath, totalRows: totalRows)
                }
            }
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath)
    {
        tableView.deselectRow(at: indexPath, animated: false)
        let section = Section.allCases[indexPath.section]
        if section == .display {
            return
        }

        if section == .advancedSettings {
            let activeItems = UnifiedSettingsItem.activeItems
            if activeItems.indices.contains(indexPath.row), activeItems[indexPath.row] == .appearance {
                #if !os(tvOS)
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                #endif
                self.toggleAppearanceVisibility()
                return
            }
        }

        self.restoreVisibleCellsCardBackground()

        if let cell = tableView.cellForRow(at: indexPath) {
            UIView.animate(withDuration: 0.12, animations: {
                cell.transform = CGAffineTransform(translationX: 5, y: -2).scaledBy(x: 0.98, y: 0.98)
            }) { [weak self] _ in
                self?.restoreVisibleCellsCardBackground()
                UIView.animate(withDuration: 0.35, delay: 0, usingSpringWithDamping: 0.5, initialSpringVelocity: 0.5, options: .curveEaseOut, animations: {
                    cell.transform = .identity
                }, completion: { [weak self] _ in
                    self?.restoreVisibleCellsCardBackground()
                })
            }
        }

        verboseLog("[SettingsVC] didSelectRowAt: section \(section) (index \(indexPath.section)), row \(indexPath.row)")
        switch section
        {
        case .signIn:
            self.signIn()

        case .account:
            if indexPath.row == 3 {
                self.resolvePendingAccountActions()
            }

        case .display:
            break

        case .advancedSettings:
            let activeItems = UnifiedSettingsItem.activeItems
            guard activeItems.indices.contains(indexPath.row) else { break }
            let item = activeItems[indexPath.row]

            switch item {
            case .appearance:
                self.toggleAppearanceVisibility()

            case .anisetteServers:
                self.presentAnisetteSheet()

            case .pairingAndDevices:
                self.presentPairingSheet()

            case .refreshAttempts, .errorLog:
                break

            case .refreshSideJITServer:
                let vc = UIHostingController(rootView: SideJITServerConfigView())
                vc.title = nil
                vc.overrideUserInterfaceStyle = SettingsAppearanceMode.current.interfaceStyle
                self.navigationController?.pushViewController(vc, animated: true)

            case .certificateManagement:
                let vc = UIHostingController(rootView: CertificatesView(presentingViewController: self))
                vc.title = nil
                vc.overrideUserInterfaceStyle = SettingsAppearanceMode.current.interfaceStyle
                self.prepare(for: UIStoryboardSegue(identifier: "certificateManagement", source: self, destination: vc), sender: nil)

            case .userCustomizations:
                let vc = UIHostingController(rootView: UserCustomizationsView())
                vc.title = nil
                vc.overrideUserInterfaceStyle = SettingsAppearanceMode.current.interfaceStyle
                self.prepare(for: UIStoryboardSegue(identifier: "diagnostics", source: self, destination: vc), sender: nil)

            case .clearCache:
                self.clearCache()
            }

        case .patreon, .appRefresh, .instructions, .techyThings, .credits, .betaTesting, .diagnostics:
            break
        }
    }
}

#if !os(tvOS)
extension SettingsViewController: MFMailComposeViewControllerDelegate
{
    func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?)
    {
        if let error = error {
            let toastView = ToastView(error: error)
            toastView.show(in: self)
        }
        controller.dismiss(animated: true, completion: nil)
    }
}
#endif

extension SettingsViewController: UIGestureRecognizerDelegate
{
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        #if !os(tvOS)
        if gestureRecognizer === self.navigationController?.interactivePopGestureRecognizer {
            return (self.navigationController?.viewControllers.count ?? 0) > 1
        }
        #endif
        return true
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool
    {
        return true
    }
}

#if !os(tvOS)
extension SettingsViewController: INUIAddVoiceShortcutViewControllerDelegate
{
    func addVoiceShortcutViewController(_ controller: INUIAddVoiceShortcutViewController, didFinishWith voiceShortcut: INVoiceShortcut?, error: Error?)
    {
        if let indexPath = self.tableView.indexPathForSelectedRow {
            self.tableView.deselectRow(at: indexPath, animated: true)
        }
        controller.dismiss(animated: true, completion: nil)
        guard let error = error else { return }
        let toastView = ToastView(error: error)
        toastView.show(in: self)
    }

    func addVoiceShortcutViewControllerDidCancel(_ controller: INUIAddVoiceShortcutViewController)
    {
        if let indexPath = self.tableView.indexPathForSelectedRow {
            self.tableView.deselectRow(at: indexPath, animated: true)
        }
        controller.dismiss(animated: true, completion: nil)
    }
}
#endif
