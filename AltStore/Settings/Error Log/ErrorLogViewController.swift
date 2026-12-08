
//
//  ErrorLogViewController.swift
//  AltStore
//

@preconcurrency import UIKit
import CoreData
import Nuke
import SwiftUI

private struct ErrorLogCSSTheme {
    static let white = UIColor.white
    static let cardBackground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 27/255, green: 31/255, blue: 48/255, alpha: 1.0)
            : UIColor.white
    }
    static let floatingPillBg = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 27/255, green: 31/255, blue: 48/255, alpha: 0.95)
            : UIColor.white.withAlphaComponent(0.95)
    }
    static let fallbackBg = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 17/255, green: 19/255, blue: 31/255, alpha: 1.0)
            : UIColor(red: 235/255, green: 238/255, blue: 255/255, alpha: 1.0)
    }
    static let pureBlack = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 243/255, green: 246/255, blue: 252/255, alpha: 1.0)
            : UIColor(red: 15/255, green: 20/255, blue: 32/255, alpha: 1.0)
    }
    static let subText = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 175/255, green: 186/255, blue: 210/255, alpha: 1.0)
            : UIColor(red: 82/255, green: 92/255, blue: 112/255, alpha: 1.0)
    }
    static let light = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 36/255, green: 42/255, blue: 62/255, alpha: 1.0)
            : UIColor(red: 245/255, green: 248/255, blue: 255/255, alpha: 1.0)
    }
    static let border = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.11)
            : UIColor(red: 220/255, green: 226/255, blue: 236/255, alpha: 1.0)
    }
    static let innerBorder = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.09)
            : UIColor(red: 222/255, green: 229/255, blue: 240/255, alpha: 1.0)
    }
    static let blue = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 64/255, green: 156/255, blue: 255/255, alpha: 1.0)
            : UIColor(red: 0/255, green: 122/255, blue: 255/255, alpha: 1.0)
    }
    static let purple = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 162/255, green: 120/255, blue: 248/255, alpha: 1.0)
            : UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 1.0)
    }
    static let green = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 56/255, green: 212/255, blue: 96/255, alpha: 1.0)
            : UIColor(red: 36/255, green: 162/255, blue: 68/255, alpha: 1.0)
    }
    static let magenta = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 255/255, green: 82/255, blue: 142/255, alpha: 1.0)
            : UIColor(red: 228/255, green: 30/255, blue: 99/255, alpha: 1.0)
    }
    static let danger = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 255/255, green: 88/255, blue: 104/255, alpha: 1.0)
            : UIColor(red: 220/255, green: 53/255, blue: 69/255, alpha: 1.0)
    }
    static let dark = pureBlack

    static let bgGradientStartColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 17/255, green: 19/255, blue: 31/255, alpha: 1.0)
            : UIColor(red: 243/255, green: 226/255, blue: 255/255, alpha: 1.0)
    }
    static let bgGradientEndColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 12/255, green: 23/255, blue: 38/255, alpha: 1.0)
            : UIColor(red: 224/255, green: 246/255, blue: 255/255, alpha: 1.0)
    }

    static let heroStartColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 22/255, green: 106/255, blue: 228/255, alpha: 0.92)
            : UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 0.95)
    }
    static let heroEndColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 98/255, green: 54/255, blue: 184/255, alpha: 0.90)
            : UIColor(red: 111/255, green: 66/255, blue: 193/255, alpha: 0.92)
    }

    static let cardShadowColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor.black
            : UIColor(red: 0/255, green: 123/255, blue: 255/255, alpha: 1.0)
    }

    static func cardShadowOpacity(for trait: UITraitCollection) -> Float {
        return trait.userInterfaceStyle == .dark ? 0.30 : 0.09
    }

    static var heroStart: CGColor { heroStartColor.cgColor }
    static var heroEnd: CGColor { heroEndColor.cgColor }

    static let cornerRadius: CGFloat = 18.0
    static let innerCornerRadius: CGFloat = 14.0
    static let cardHorizontalInset: CGFloat = 16.0
    static let cardInnerPadding: CGFloat = 16.0
}

private final class ErrorLogGradientBackgroundView: UIView {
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

    private func setupGradient() {
        self.isUserInteractionEnabled = false
        guard let gradientLayer = self.layer as? CAGradientLayer else { return }
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        updateGradientColors()
    }

    func updateGradientColors() {
        guard let gradientLayer = self.layer as? CAGradientLayer else { return }
        gradientLayer.colors = [
            ErrorLogCSSTheme.bgGradientStartColor.resolvedColor(with: traitCollection).cgColor,
            ErrorLogCSSTheme.bgGradientEndColor.resolvedColor(with: traitCollection).cgColor
        ]
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateGradientColors()
        }
    }
}

private final class ErrorLogAccentUnderlineView: UIView {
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

    private func setupGradient() {
        guard let gradientLayer = self.layer as? CAGradientLayer else { return }
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.5)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 0.5)
        layer.cornerRadius = 1.75
        clipsToBounds = true
        updateColors()
    }

    private func updateColors() {
        guard let gradientLayer = self.layer as? CAGradientLayer else { return }
        gradientLayer.colors = [
            ErrorLogCSSTheme.blue.resolvedColor(with: traitCollection).cgColor,
            ErrorLogCSSTheme.purple.resolvedColor(with: traitCollection).cgColor
        ]
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateColors()
        }
    }
}

final class ErrorLogViewController: UITableViewController
{
    private lazy var dataSource = self.makeDataSource()
    private var expandedErrorIDs = Set<NSManagedObjectID>()

    private var heroGradientLayer: CAGradientLayer?
    private weak var heroClipView: UIView?
    private var floatingClearAllButton: UIButton?

    private var isScrolling = false {
        didSet {
            guard self.isScrolling != oldValue else { return }
            self.updateButtonInteractivity()
        }
    }

    private lazy var timeFormatter: DateFormatter = {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "vi_VN")
        dateFormatter.dateStyle = .none
        dateFormatter.timeStyle = .short
        return dateFormatter
    }()

    @IBOutlet private var exportLogButton: UIBarButtonItem?
    @IBOutlet private var clearLogButton: UIBarButtonItem!

    private var _exportedLogURL: URL?

    #if !os(tvOS)
    override var preferredStatusBarStyle: UIStatusBarStyle {
        return self.traitCollection.userInterfaceStyle == .dark ? .lightContent : .darkContent
    }
    #endif

    override func viewDidLoad()
    {
        super.viewDidLoad()
        
        self.title = nil
        self.navigationItem.title = nil
        #if !os(tvOS)
        self.navigationItem.largeTitleDisplayMode = .never
        #endif
        
        self.tableView.cellLayoutMarginsFollowReadableWidth = false
        self.tableView.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 0,
            leading: ErrorLogCSSTheme.cardHorizontalInset,
            bottom: 0,
            trailing: ErrorLogCSSTheme.cardHorizontalInset
        )
        
        self.tableView.dataSource = self.dataSource
        self.dataSource.contentView = self.tableView
        self.tableView.prefetchDataSource = self.dataSource
        
        self.exportLogButton?.activityIndicatorView.color = .white
        
        if #unavailable(iOS 15)
        {
            self.navigationItem.rightBarButtonItems = [self.clearLogButton]
        }
        
        self.tableView.contentInset.top = 0
        self.tableView.contentInset.bottom = 50
        if #available(iOS 15.0, tvOS 15.0, *) {
            self.tableView.sectionHeaderTopPadding = 0
        }
        
        self.applySmartWebCSSTheme()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        self.navigationController?.setNavigationBarHidden(true, animated: animated)
        
        DatabaseManager.shared.viewContext.refreshAllObjects()
        try? self.dataSource.fetchedResultsController.performFetch()
        self.tableView.reloadData()
        
        self.enforceBrightGradientBackground()
        self.setupFloatingClearAllButton()
        self.updateFloatingClearAllButtonState()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        self.floatingClearAllButton?.removeFromSuperview()
        self.floatingClearAllButton = nil
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let clipView = self.heroClipView {
            self.heroGradientLayer?.frame = clipView.bounds
        }
        self.enforceBrightGradientBackground()
        self.updateFloatingClearAllButtonState()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        guard self.traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) else { return }
        #if !os(tvOS)
        self.setNeedsStatusBarAppearanceUpdate()
        #endif
        self.enforceBrightGradientBackground()
        if let placeholder = self.dataSource.placeholderView as? PlaceholderView {
            self.styleBrightPlaceholderView(placeholder)
        }
        self.heroGradientLayer?.colors = [
            ErrorLogCSSTheme.heroStartColor.resolvedColor(with: self.traitCollection).cgColor,
            ErrorLogCSSTheme.heroEndColor.resolvedColor(with: self.traitCollection).cgColor
        ]
        if let btn = self.floatingClearAllButton {
            btn.layer.borderColor = ErrorLogCSSTheme.border.resolvedColor(with: self.traitCollection).cgColor
            btn.layer.shadowColor = ErrorLogCSSTheme.cardShadowColor.resolvedColor(with: self.traitCollection).cgColor
            btn.layer.shadowOpacity = ErrorLogCSSTheme.cardShadowOpacity(for: self.traitCollection)
        }
        self.tableView.reloadData()
    }

    override func prepare(for segue: UIStoryboardSegue, sender: Any?)
    {
        guard let loggedError = sender as? LoggedError, segue.identifier == "showErrorDetails" else { return }
        
        let navigationController = segue.destination as! UINavigationController
        
        let errorDetailsViewController = navigationController.viewControllers.first as! ErrorDetailsViewController
        errorDetailsViewController.loggedError = loggedError
    }

    @IBAction private func unwindFromErrorDetails(_ segue: UIStoryboardSegue)
    {
    }
}

private extension ErrorLogViewController
{
    func applySmartWebCSSTheme() {
        self.enforceBrightGradientBackground()
        self.tableView.separatorStyle = .none

        self.setupCSSHeroBanner()
    }

    func enforceBrightGradientBackground() {
        self.view.backgroundColor = ErrorLogCSSTheme.fallbackBg
        self.tableView.backgroundColor = ErrorLogCSSTheme.fallbackBg
        
        if let placeholder = self.tableView.backgroundView, !(placeholder is ErrorLogGradientBackgroundView) {
            placeholder.backgroundColor = .clear
            
            let bgTag = 991122
            if let existingGradient = placeholder.viewWithTag(bgTag) as? ErrorLogGradientBackgroundView {
                existingGradient.frame = placeholder.bounds
                existingGradient.updateGradientColors()
                placeholder.sendSubviewToBack(existingGradient)
            } else {
                let gradientBg = ErrorLogGradientBackgroundView(frame: placeholder.bounds)
                gradientBg.tag = bgTag
                gradientBg.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                placeholder.insertSubview(gradientBg, at: 0)
            }
        } else if let gradientView = self.tableView.backgroundView as? ErrorLogGradientBackgroundView {
            gradientView.updateGradientColors()
        } else if self.tableView.backgroundView == nil {
            let bgView = ErrorLogGradientBackgroundView(frame: UIScreen.main.bounds)
            bgView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            self.tableView.backgroundView = bgView
        }
    }

    func styleBrightPlaceholderView(_ placeholderView: PlaceholderView) {
        placeholderView.backgroundColor = .clear
        
        let bgTag = 991122
        if let existingBg = placeholderView.viewWithTag(bgTag) as? ErrorLogGradientBackgroundView {
            existingBg.updateGradientColors()
        } else if placeholderView.viewWithTag(bgTag) == nil {
            let gradientBg = ErrorLogGradientBackgroundView(frame: UIScreen.main.bounds)
            gradientBg.tag = bgTag
            gradientBg.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            placeholderView.insertSubview(gradientBg, at: 0)
        }
        
        placeholderView.textLabel.text = "✓ Hệ Thống Hoạt Động Ổn Định"
        placeholderView.textLabel.textColor = ErrorLogCSSTheme.blue
        if let roundedDesc = UIFont.systemFont(ofSize: 19, weight: .heavy).fontDescriptor.withDesign(.rounded) {
            placeholderView.textLabel.font = UIFont(descriptor: roundedDesc, size: 19)
        } else {
            placeholderView.textLabel.font = UIFont.systemFont(ofSize: 19, weight: .heavy)
        }
        
        placeholderView.detailTextLabel.text = "Nhật ký hiện đang trống.\nMọi sự cố phát sinh khi cài đặt IPA hoặc làm mới (Refresh) ứng dụng sẽ được ghi lại tại đây."
        placeholderView.detailTextLabel.textColor = ErrorLogCSSTheme.subText
        placeholderView.detailTextLabel.font = UIFont.systemFont(ofSize: 14, weight: .semibold)
        
        if let stackView = placeholderView.textLabel.superview {
            let cardTag = 991133
            let cardBg: UIView
            if let existingCard = placeholderView.viewWithTag(cardTag) {
                cardBg = existingCard
            } else {
                let newCard = UIView()
                newCard.tag = cardTag
                newCard.translatesAutoresizingMaskIntoConstraints = false
                newCard.layer.cornerRadius = ErrorLogCSSTheme.cornerRadius
                if #available(iOS 13.0, *) {
                    newCard.layer.cornerCurve = .continuous
                }
                newCard.layer.borderWidth = 1.1
                newCard.layer.shadowOffset = CGSize(width: 0, height: 6)
                newCard.layer.shadowRadius = 14
                newCard.isUserInteractionEnabled = false
                
                placeholderView.insertSubview(newCard, belowSubview: stackView)
                NSLayoutConstraint.activate([
                    newCard.leadingAnchor.constraint(equalTo: stackView.leadingAnchor, constant: -20),
                    newCard.trailingAnchor.constraint(equalTo: stackView.trailingAnchor, constant: 20),
                    newCard.topAnchor.constraint(equalTo: stackView.topAnchor, constant: -24),
                    newCard.bottomAnchor.constraint(equalTo: stackView.bottomAnchor, constant: 24)
                ])
                cardBg = newCard
            }
            cardBg.backgroundColor = ErrorLogCSSTheme.cardBackground
            cardBg.layer.borderColor = ErrorLogCSSTheme.border.resolvedColor(with: self.traitCollection).cgColor
            cardBg.layer.shadowColor = ErrorLogCSSTheme.cardShadowColor.resolvedColor(with: self.traitCollection).cgColor
            cardBg.layer.shadowOpacity = ErrorLogCSSTheme.cardShadowOpacity(for: self.traitCollection)
        }
    }

    func setupCSSHeroBanner() {
        let headerContainer = UIView(frame: CGRect(x: 0, y: 0, width: self.tableView.bounds.width, height: 118))
        headerContainer.backgroundColor = .clear
        
        let heroCard = UIView()
        heroCard.translatesAutoresizingMaskIntoConstraints = false
        heroCard.layer.cornerRadius = ErrorLogCSSTheme.cornerRadius
        if #available(iOS 13.0, *) {
            heroCard.layer.cornerCurve = .continuous
        }
        heroCard.layer.masksToBounds = false
        heroCard.layer.shadowColor = ErrorLogCSSTheme.blue.cgColor
        heroCard.layer.shadowOffset = CGSize(width: 0, height: 7)
        heroCard.layer.shadowRadius = 14
        heroCard.layer.shadowOpacity = 0.26

        let clipView = UIView()
        clipView.translatesAutoresizingMaskIntoConstraints = false
        clipView.layer.cornerRadius = ErrorLogCSSTheme.cornerRadius
        if #available(iOS 13.0, *) {
            clipView.layer.cornerCurve = .continuous
        }
        clipView.clipsToBounds = true
        clipView.layer.borderWidth = 1.2
        clipView.layer.borderColor = UIColor.white.withAlphaComponent(0.32).cgColor
        self.heroClipView = clipView
        
        let gradient = CAGradientLayer()
        gradient.colors = [ErrorLogCSSTheme.heroStart, ErrorLogCSSTheme.heroEnd]
        gradient.startPoint = CGPoint(x: 0, y: 0)
        gradient.endPoint = CGPoint(x: 1, y: 1)
        clipView.layer.insertSublayer(gradient, at: 0)
        self.heroGradientLayer = gradient

        let decorCircle = UIView()
        decorCircle.translatesAutoresizingMaskIntoConstraints = false
        decorCircle.backgroundColor = UIColor.white.withAlphaComponent(0.12)
        decorCircle.layer.cornerRadius = 60
        decorCircle.isUserInteractionEnabled = false
        clipView.addSubview(decorCircle)

        let titleStack = UIStackView()
        titleStack.translatesAutoresizingMaskIntoConstraints = false
        titleStack.axis = .horizontal
        titleStack.spacing = 8
        titleStack.alignment = .center

        let iconBadge = UIView()
        iconBadge.translatesAutoresizingMaskIntoConstraints = false
        iconBadge.backgroundColor = UIColor.white.withAlphaComponent(0.22)
        iconBadge.layer.cornerRadius = 15

        let iconView = UIImageView()
        iconView.translatesAutoresizingMaskIntoConstraints = false
        let iconSymConfig = UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)
        iconView.image = UIImage(systemName: "exclamationmark.shield.fill", withConfiguration: iconSymConfig)
        iconView.tintColor = .white
        iconBadge.addSubview(iconView)
        
        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "Nhật Ký Lỗi Hệ Thống"
        if let roundedDesc = UIFont.systemFont(ofSize: 22, weight: .heavy).fontDescriptor.withDesign(.rounded) {
            titleLabel.font = UIFont(descriptor: roundedDesc, size: 22)
        } else {
            titleLabel.font = UIFont.systemFont(ofSize: 22, weight: .heavy)
        }
        titleLabel.textColor = ErrorLogCSSTheme.white
        titleLabel.textAlignment = .center
        titleLabel.layer.shadowColor = UIColor.black.cgColor
        titleLabel.layer.shadowOffset = CGSize(width: 0, height: 2)
        titleLabel.layer.shadowRadius = 4
        titleLabel.layer.shadowOpacity = 0.28

        titleStack.addArrangedSubview(iconBadge)
        titleStack.addArrangedSubview(titleLabel)
        
        let subLabel = UILabel()
        subLabel.translatesAutoresizingMaskIntoConstraints = false
        subLabel.text = "Theo dõi và chẩn đoán chi tiết các sự cố phát sinh khi cài đặt IPA hoặc làm mới ứng dụng"
        subLabel.font = UIFont.systemFont(ofSize: 13, weight: .semibold)
        subLabel.textColor = ErrorLogCSSTheme.white.withAlphaComponent(0.96)
        subLabel.textAlignment = .center
        subLabel.numberOfLines = 2
        
        clipView.addSubview(titleStack)
        clipView.addSubview(subLabel)
        heroCard.addSubview(clipView)
        headerContainer.addSubview(heroCard)
        
        NSLayoutConstraint.activate([
            heroCard.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: ErrorLogCSSTheme.cardHorizontalInset),
            heroCard.trailingAnchor.constraint(equalTo: headerContainer.trailingAnchor, constant: -ErrorLogCSSTheme.cardHorizontalInset),
            heroCard.topAnchor.constraint(equalTo: headerContainer.topAnchor, constant: 12),
            heroCard.bottomAnchor.constraint(equalTo: headerContainer.bottomAnchor, constant: -6),

            clipView.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor),
            clipView.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor),
            clipView.topAnchor.constraint(equalTo: heroCard.topAnchor),
            clipView.bottomAnchor.constraint(equalTo: heroCard.bottomAnchor),

            decorCircle.widthAnchor.constraint(equalToConstant: 120),
            decorCircle.heightAnchor.constraint(equalToConstant: 120),
            decorCircle.trailingAnchor.constraint(equalTo: clipView.trailingAnchor, constant: 35),
            decorCircle.topAnchor.constraint(equalTo: clipView.topAnchor, constant: -45),

            iconBadge.widthAnchor.constraint(equalToConstant: 30),
            iconBadge.heightAnchor.constraint(equalToConstant: 30),
            iconView.centerXAnchor.constraint(equalTo: iconBadge.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconBadge.centerYAnchor),
            
            titleStack.centerXAnchor.constraint(equalTo: clipView.centerXAnchor),
            titleStack.topAnchor.constraint(equalTo: clipView.topAnchor, constant: 18),
            
            subLabel.topAnchor.constraint(equalTo: titleStack.bottomAnchor, constant: 6),
            subLabel.leadingAnchor.constraint(equalTo: clipView.leadingAnchor, constant: 14),
            subLabel.trailingAnchor.constraint(equalTo: clipView.trailingAnchor, constant: -14)
        ])
        
        heroCard.alpha = 0
        heroCard.transform = CGAffineTransform(translationX: 0, y: -10)
        UIView.animate(withDuration: 0.5, delay: 0.05, usingSpringWithDamping: 0.85, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            heroCard.alpha = 1
            heroCard.transform = .identity
        }
        
        self.tableView.tableHeaderView = headerContainer
    }

    func setupFloatingClearAllButton() {
        guard let nav = self.navigationController else { return }
        if self.floatingClearAllButton == nil {
            let btn = UIButton(type: .system)
            btn.translatesAutoresizingMaskIntoConstraints = false
            
            let config = UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)
            btn.setImage(UIImage(systemName: "trash.fill", withConfiguration: config), for: .normal)
            btn.tintColor = ErrorLogCSSTheme.danger
            btn.backgroundColor = ErrorLogCSSTheme.floatingPillBg
            
            btn.layer.cornerRadius = 17
            btn.layer.borderWidth = 1.0
            btn.layer.borderColor = ErrorLogCSSTheme.border.resolvedColor(with: self.traitCollection).cgColor
            btn.layer.shadowColor = ErrorLogCSSTheme.cardShadowColor.resolvedColor(with: self.traitCollection).cgColor
            btn.layer.shadowOffset = CGSize(width: 0, height: 2)
            btn.layer.shadowRadius = 6
            btn.layer.shadowOpacity = ErrorLogCSSTheme.cardShadowOpacity(for: self.traitCollection)
            
            btn.addTarget(self, action: #selector(handleFloatingClearAllTapped(_:)), for: .touchUpInside)
            nav.view.addSubview(btn)
            
            NSLayoutConstraint.activate([
                btn.trailingAnchor.constraint(equalTo: nav.view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
                btn.topAnchor.constraint(equalTo: nav.view.safeAreaLayoutGuide.topAnchor, constant: 6),
                btn.widthAnchor.constraint(equalToConstant: 34),
                btn.heightAnchor.constraint(equalToConstant: 34)
            ])
            
            self.floatingClearAllButton = btn
        }
        
        if let btn = self.floatingClearAllButton {
            btn.backgroundColor = ErrorLogCSSTheme.floatingPillBg
            btn.layer.borderColor = ErrorLogCSSTheme.border.resolvedColor(with: self.traitCollection).cgColor
            btn.layer.shadowColor = ErrorLogCSSTheme.cardShadowColor.resolvedColor(with: self.traitCollection).cgColor
            btn.layer.shadowOpacity = ErrorLogCSSTheme.cardShadowOpacity(for: self.traitCollection)
            nav.view.bringSubviewToFront(btn)
        }
    }

    func updateFloatingClearAllButtonState() {
        guard let btn = self.floatingClearAllButton else { return }
        let hasErrors = (self.dataSource.fetchedResultsController.fetchedObjects?.isEmpty == false)
        btn.isEnabled = hasErrors
        btn.tintColor = hasErrors ? ErrorLogCSSTheme.danger : UIColor.systemGray3
        btn.alpha = 1.0
    }

    @objc func handleFloatingClearAllTapped(_ sender: UIButton) {
        UIView.animate(withDuration: 0.12, animations: {
            sender.transform = CGAffineTransform(scaleX: 0.88, y: 0.88)
        }) { _ in
            UIView.animate(withDuration: 0.25) {
                sender.transform = .identity
            }
        }
        
        let alertController = UIAlertController(
            title: "Xóa toàn bộ nhật ký lỗi?",
            message: "Thao tác này sẽ xóa vĩnh viễn tất cả lịch sử báo lỗi cài đặt IPA và làm mới ứng dụng.",
            preferredStyle: .actionSheet
        )
        alertController.popoverPresentationController?.sourceView = sender
        alertController.popoverPresentationController?.sourceRect = sender.bounds
        alertController.addAction(UIAlertAction(title: "Hủy", style: .cancel, handler: nil))
        alertController.addAction(UIAlertAction(title: "Xóa tất cả nhật ký", style: .destructive) { [weak self] _ in
            Task {
                await self?.clearLoggedErrors()
                await MainActor.run {
                    self?.enforceBrightGradientBackground()
                    self?.updateFloatingClearAllButtonState()
                }
            }
        })
        self.present(alertController, animated: true)
    }

    func resolveVietnameseFailureTitle(for loggedError: LoggedError) -> String {
        if let customFailure = (loggedError.userInfo[NSLocalizedFailureErrorKey] as? String) ??
                               (loggedError.userInfo[NSLocalizedFailureReasonErrorKey] as? String),
           !customFailure.isEmpty {
            return self.translateErrorFailureTitle(customFailure)
        }
        return self.translateErrorFailureTitle(loggedError.localizedFailure)
    }

    func translateErrorFailureTitle(_ text: String?) -> String {
        guard let text = text, !text.isEmpty else {
            return "Thao tác thất bại"
        }
        
        var translated = text
        let exactDictionary: [String: String] = [
            "Operation Failed": "Thao tác thất bại",
            "Failed to Refresh App": "Không thể làm mới ứng dụng",
            "Failed to Refresh Apps": "Không thể làm mới các ứng dụng",
            "Failed to Install App": "Không thể cài đặt ứng dụng (IPA)",
            "Failed to Sideload App": "Không thể cài đặt ứng dụng (Sideload)",
            "Failed to Update App": "Không thể cập nhật ứng dụng",
            "Failed to Activate App": "Không thể kích hoạt ứng dụng",
            "Failed to Deactivate App": "Không thể hủy kích hoạt ứng dụng",
            "Failed to Backup App": "Không thể sao lưu ứng dụng",
            "Failed to Restore App": "Không thể khôi phục ứng dụng",
            "Failed to Enable JIT": "Không thể kích hoạt JIT",
            "Failed to Remove App": "Không thể gỡ bỏ ứng dụng",
            "Failed to Sign App": "Không thể ký chứng chỉ ứng dụng",
            "Failed to Verify App": "Không thể xác minh gói IPA",
            "Failed to Fetch Source": "Không thể tải dữ liệu nguồn (Source)",
            "Failed to Log In": "Đăng nhập tài khoản thất bại",
            "Failed to Sign In": "Đăng nhập ID Apple thất bại"
        ]
        
        if let exact = exactDictionary[translated] {
            return exact
        }
        
        if translated.hasSuffix(" Failed") {
            let withoutSuffix = String(translated.dropLast(" Failed".count))
            let actionPrefixes: [(String, String)] = [
                ("Install ", "Lỗi cài đặt "),
                ("Resign ", "Lỗi ký lại "),
                ("Update ", "Lỗi cập nhật "),
                ("Refresh ", "Lỗi làm mới "),
                ("Activate ", "Lỗi kích hoạt "),
                ("Deactivate ", "Lỗi tắt kích hoạt "),
                ("Backup ", "Lỗi sao lưu "),
                ("Restore ", "Lỗi khôi phục "),
                ("Remove ", "Lỗi gỡ cài đặt "),
                ("Enable JIT for ", "Lỗi bật JIT cho ")
            ]
            for (enPrefix, viPrefix) in actionPrefixes {
                if withoutSuffix.hasPrefix(enPrefix) {
                    let appName = withoutSuffix.dropFirst(enPrefix.count)
                    return viPrefix + appName
                }
            }
        }
        
        let prefixReplacements: [(String, String)] = [
            ("Failed to Refresh ", "Lỗi làm mới "),
            ("Failed to Install ", "Lỗi cài đặt "),
            ("Failed to Sideload ", "Lỗi cài đặt IPA "),
            ("Failed to Update ", "Lỗi cập nhật "),
            ("Failed to Activate ", "Lỗi kích hoạt "),
            ("Failed to Deactivate ", "Lỗi tắt kích hoạt "),
            ("Failed to Backup ", "Lỗi sao lưu "),
            ("Failed to Restore ", "Lỗi khôi phục "),
            ("Failed to Remove ", "Lỗi gỡ cài đặt "),
            ("Failed to Enable JIT for ", "Lỗi bật JIT cho "),
            ("Could not install ", "Không thể cài đặt "),
            ("Could not refresh ", "Không thể làm mới ")
        ]
        
        for (enPrefix, viPrefix) in prefixReplacements {
            if translated.hasPrefix(enPrefix) {
                translated = viPrefix + translated.dropFirst(enPrefix.count)
                break
            }
        }
        
        return translated
    }

    func translateErrorDescriptionText(_ text: String) -> String {
        var result = text
        let phraseReplacements: [(String, String)] = [
            ("The operation couldn’t be completed.", "Thao tác không thể hoàn tất."),
            ("The operation couldn't be completed.", "Thao tác không thể hoàn tất."),
            ("Could not connect to server.", "Không thể kết nối tới máy chủ."),
            ("The Internet connection appears to be offline.", "Kết nối mạng có vẻ đang bị ngắt."),
            ("A server with the specified hostname could not be found.", "Không tìm thấy máy chủ với tên miền được chỉ định."),
            ("The request timed out.", "Yêu cầu kết nối đã quá thời gian chờ (Timeout)."),
            ("Make sure you are connected to Wi-Fi and your VPN/StosVPN/LocalDevVPN is enabled.", "Hãy đảm bảo bạn đang bật Wi-Fi và đã kết nối VPN (StosVPN / WireGuard / LocalDevVPN)."),
            ("Unable to connect to device.", "Không thể kết nối với thiết bị. Hãy kiểm tra lại VPN hoặc tệp Pairing."),
            ("Invalid pairing file", "Tệp ghép đôi (Pairing file) không hợp lệ hoặc đã hết hạn"),
            ("No pairing file found", "Không tìm thấy tệp ghép đôi (Pairing file)"),
            ("Your session has expired. Please sign in again.", "Phiên đăng nhập ID Apple đã hết hạn. Vui lòng đăng nhập lại."),
            ("Maximum number of App IDs reached", "Đã đạt giới hạn tối đa 10 App ID của tài khoản Apple miễn phí"),
            ("You cannot activate more than 3 apps", "Tài khoản miễn phí không thể kích hoạt quá 3 ứng dụng cùng lúc"),
            ("The app is invalid.", "Tệp ứng dụng (.ipa) không hợp lệ hoặc bị hỏng."),
            ("Failed to verify code signature", "Xác thực chữ ký số (Code Signature) thất bại"),
            ("Certificate has been revoked", "Chứng chỉ phát triển đã bị thu hồi (Revoked)"),
            ("Anisette error", "Lỗi máy chủ xác thực Anisette"),
            ("Failed to fetch Anisette data", "Không thể lấy dữ liệu xác thực Anisette")
        ]
        
        for (en, vi) in phraseReplacements {
            result = result.replacingOccurrences(of: en, with: vi)
        }
        return result
    }

    func styleInnerCardOfErrorCell(_ cell: ErrorLogTableViewCell, at indexPath: IndexPath, totalRows: Int) {
        cell.backgroundColor = .clear
        cell.contentView.backgroundColor = .clear
        cell.contentView.clipsToBounds = false
        cell.clipsToBounds = false
        
        cell.preservesSuperviewLayoutMargins = false
        cell.contentView.preservesSuperviewLayoutMargins = false
        let innerPadding = ErrorLogCSSTheme.cardInnerPadding
        cell.contentView.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 14,
            leading: innerPadding,
            bottom: 14,
            trailing: innerPadding
        )
        
        let cardTag = 8899
        let cardView: UIView
        if let existing = cell.contentView.viewWithTag(cardTag) {
            cardView = existing
        } else {
            let newCard = UIView()
            newCard.tag = cardTag
            newCard.translatesAutoresizingMaskIntoConstraints = false
            newCard.isUserInteractionEnabled = false
            cell.contentView.insertSubview(newCard, at: 0)
            cardView = newCard
        }
        
        let widthConstraintID = "ErrorCardExactBannerWidth"
        if !self.tableView.constraints.contains(where: { $0.identifier == widthConstraintID && ($0.firstItem === cardView || $0.secondItem === cardView) }) {
            let lead = cardView.leadingAnchor.constraint(equalTo: self.tableView.frameLayoutGuide.leadingAnchor, constant: ErrorLogCSSTheme.cardHorizontalInset)
            lead.identifier = widthConstraintID
            lead.priority = .required
            
            let trail = cardView.trailingAnchor.constraint(equalTo: self.tableView.frameLayoutGuide.trailingAnchor, constant: -ErrorLogCSSTheme.cardHorizontalInset)
            trail.identifier = widthConstraintID
            trail.priority = .required
            
            let fallbackLead = cardView.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor)
            fallbackLead.priority = UILayoutPriority(750)
            
            let fallbackTrail = cardView.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor)
            fallbackTrail.priority = UILayoutPriority(750)
            
            let top = cardView.topAnchor.constraint(equalTo: cell.contentView.topAnchor)
            let bottom = cardView.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor)
            
            NSLayoutConstraint.activate([lead, trail, fallbackLead, fallbackTrail, top, bottom])
        }
        
        cardView.backgroundColor = ErrorLogCSSTheme.cardBackground
        if #available(iOS 13.0, *) {
            cardView.layer.cornerCurve = .continuous
        }
        
        var corners: CACornerMask = []
        if totalRows == 1 {
            corners = [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        } else if indexPath.row == 0 {
            corners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        } else if indexPath.row == totalRows - 1 {
            corners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        }
        
        cardView.layer.cornerRadius = corners.isEmpty ? 0 : ErrorLogCSSTheme.cornerRadius
        cardView.layer.maskedCorners = corners
        cardView.layer.borderWidth = totalRows == 1 ? 1.1 : 0.6
        cardView.layer.borderColor = ErrorLogCSSTheme.border.resolvedColor(with: self.traitCollection).cgColor
        
        cell.layer.masksToBounds = false
        cell.layer.shadowColor = ErrorLogCSSTheme.cardShadowColor.resolvedColor(with: self.traitCollection).cgColor
        cell.layer.shadowOffset = CGSize(width: 0, height: 6)
        cell.layer.shadowRadius = 14
        cell.layer.shadowOpacity = ErrorLogCSSTheme.cardShadowOpacity(for: self.traitCollection)
        
        let sepTag = 8888
        cell.contentView.viewWithTag(sepTag)?.removeFromSuperview()
        if indexPath.row < totalRows - 1 {
            let sep = UIView()
            sep.tag = sepTag
            sep.backgroundColor = ErrorLogCSSTheme.border
            sep.translatesAutoresizingMaskIntoConstraints = false
            cell.contentView.addSubview(sep)
            NSLayoutConstraint.activate([
                sep.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: innerPadding),
                sep.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -innerPadding),
                sep.bottomAnchor.constraint(equalTo: cardView.bottomAnchor),
                sep.heightAnchor.constraint(equalToConstant: 1.0)
            ])
        }
        
        cell.errorFailureLabel.textColor = ErrorLogCSSTheme.pureBlack
        cell.errorFailureLabel.font = UIFont.systemFont(ofSize: 16, weight: .bold)
        
        cell.dateLabel.textColor = ErrorLogCSSTheme.blue
        cell.dateLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .bold)
        
        cell.errorCodeLabel.textColor = ErrorLogCSSTheme.purple
        cell.errorCodeLabel.font = UIFont.monospacedSystemFont(ofSize: 11.5, weight: .bold)
        cell.errorCodeLabel.backgroundColor = ErrorLogCSSTheme.purple.withAlphaComponent(0.12)
        cell.errorCodeLabel.layer.cornerRadius = 7
        cell.errorCodeLabel.layer.masksToBounds = true
        
        cell.errorDescriptionTextView.backgroundColor = .clear
        cell.errorDescriptionTextView.textContainer.lineFragmentPadding = 0
        cell.errorDescriptionTextView.textContainerInset = UIEdgeInsets(top: 4, left: 2, bottom: 4, right: 2)
        cell.errorDescriptionTextView.textColor = ErrorLogCSSTheme.subText
        cell.errorDescriptionTextView.font = UIFont.systemFont(ofSize: 13.8, weight: .medium)
        cell.errorDescriptionTextView.moreButton.setTitle("Xem thêm", for: .normal)
        cell.errorDescriptionTextView.moreButton.setTitleColor(ErrorLogCSSTheme.blue, for: .normal)
        cell.errorDescriptionTextView.moreButton.tintColor = ErrorLogCSSTheme.blue
        
        cell.appIconImageView.layer.cornerRadius = 13
        if #available(iOS 13.0, *) {
            cell.appIconImageView.layer.cornerCurve = .continuous
        }
        cell.appIconImageView.layer.masksToBounds = true
        cell.appIconImageView.layer.borderColor = ErrorLogCSSTheme.border.resolvedColor(with: self.traitCollection).cgColor
        cell.appIconImageView.layer.borderWidth = 1.0
        cell.appIconImageView.backgroundColor = ErrorLogCSSTheme.light
    }
}

private extension ErrorLogViewController
{
    func makeDataSource() -> FetchedResultsTableViewPrefetchingDataSource<LoggedError, UIImage>
    {
        let fetchRequest = LoggedError.fetchRequest() as NSFetchRequest<LoggedError>
        fetchRequest.sortDescriptors = [NSSortDescriptor(keyPath: \LoggedError.date, ascending: false)]
        fetchRequest.returnsObjectsAsFaults = false

        let fetchedResultsController = NSFetchedResultsController(
            fetchRequest: fetchRequest,
            managedObjectContext: DatabaseManager.shared.viewContext,
            sectionNameKeyPath: #keyPath(LoggedError.localizedDateString),
            cacheName: nil
        )
        
        let dataSource = FetchedResultsTableViewPrefetchingDataSource<LoggedError, UIImage>(fetchedResultsController: fetchedResultsController)
        dataSource.proxy = self
        dataSource.rowAnimation = .fade
        dataSource.cellConfigurationHandler = { [weak self] (cell, loggedError, indexPath) in
            guard let self else { return }
            
            let cell = cell as! ErrorLogTableViewCell
            cell.dateLabel.text = self.timeFormatter.string(from: loggedError.date)
            cell.errorFailureLabel.text = self.resolveVietnameseFailureTitle(for: loggedError)
            cell.errorCodeLabel.text = "  \(loggedError.error.localizedErrorCode)  "
            
            let nsError = loggedError.error as NSError
            let rawDescription = [nsError.localizedDescription, nsError.localizedRecoverySuggestion].compactMap { $0 }.joined(separator: "\n\n")
            let errorDescription = self.translateErrorDescriptionText(rawDescription)
            
            cell.errorDescriptionTextView.text = errorDescription
            cell.errorDescriptionTextView.maximumNumberOfLines = 5
            cell.errorDescriptionTextView.isCollapsed = !self.expandedErrorIDs.contains(loggedError.objectID)
            cell.errorDescriptionTextView.moreButton.addTarget(self, action: #selector(ErrorLogViewController.toggleCollapsingCell(_:)), for: .primaryActionTriggered)
            
            cell.appIconImageView.image = UIImage(systemName: "exclamationmark.triangle.fill")?.withTintColor(ErrorLogCSSTheme.purple.withAlphaComponent(0.75), renderingMode: .alwaysOriginal)
            cell.appIconImageView.contentMode = .scaleAspectFit
            cell.appIconImageView.isIndicatingActivity = true
            
            cell.menuButton.isHidden = true
            if #available(tvOS 17.0, *) {
                cell.menuButton.menu = nil
            }
            cell.selectionStyle = .none

            cell.accessibilityLabel = [cell.errorFailureLabel.text, cell.dateLabel.text, cell.errorCodeLabel.text, cell.errorDescriptionTextView.text].compactMap { $0 }.joined(separator: ". ")
            cell.errorDescriptionTextView.accessibilityLabel = cell.errorDescriptionTextView.text
            
            self.updateFloatingClearAllButtonState()
        }
        dataSource.prefetchHandler = { (loggedError, indexPath) in
            let (installedApp, iconURL) = await loggedError.managedObjectContext?.perform {
                (loggedError.installedApp, loggedError.storeApp?.iconURL)
            } ?? (nil, nil)
            
            if let installedApp {
                return try await installedApp.loadIcon()
            } else if let iconURL {
                return try await ImagePipeline.shared.image(for: iconURL)
            } else {
                return nil
            }
        }
        dataSource.prefetchCompletionHandler = { (cell, image, indexPath, error) in
            let cell = cell as! ErrorLogTableViewCell
            if let image = image {
                cell.appIconImageView.contentMode = .scaleAspectFill
                cell.appIconImageView.image = image
            } else {
                cell.appIconImageView.contentMode = .center
                let config = UIImage.SymbolConfiguration(pointSize: 20, weight: .bold)
                cell.appIconImageView.image = UIImage(systemName: "app.badge.checkmark", withConfiguration: config)?.withTintColor(ErrorLogCSSTheme.blue, renderingMode: .alwaysOriginal)
            }
            cell.appIconImageView.isIndicatingActivity = false
        }
        
        let placeholderView = PlaceholderView()
        self.styleBrightPlaceholderView(placeholderView)
        dataSource.placeholderView = placeholderView
        
        return dataSource
    }
}

private extension ErrorLogViewController
{
    @IBAction func toggleCollapsingCell(_ sender: UIButton)
    {
        let point = self.tableView.convert(sender.center, from: sender.superview)
        guard let indexPath = self.tableView.indexPathForRow(at: point), let cell = self.tableView.cellForRow(at: indexPath) as? ErrorLogTableViewCell else { return }

        let loggedError = self.dataSource.item(at: indexPath)
        
        if cell.errorDescriptionTextView.isCollapsed
        {
            self.expandedErrorIDs.remove(loggedError.objectID)
        }
        else
        {
            self.expandedErrorIDs.insert(loggedError.objectID)
        }
        
        self.tableView.performBatchUpdates {
            cell.layoutIfNeeded()
        }
    }

    enum LogView: String {
        case consoleLog = "console-log"

        func getLogPath() -> URL {
            let appDelegate = UIApplication.shared.delegate as! AppDelegate
            return appDelegate.consoleLog.logFileURL
        }
    }

    @IBAction func showConsoleLogs(_ sender: UIBarButtonItem) {
        let consoleLogView = ConsoleLogView(logURL: (UIApplication.shared.delegate as! AppDelegate).consoleLog.logFileURL)
        let consoleLogController = UIHostingController(rootView: consoleLogView)
        
        #if !os(tvOS)
        consoleLogController.modalPresentationStyle = .pageSheet
        if let sheet = consoleLogController.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
            sheet.selectedDetentIdentifier = .large
        }
        #endif
        
        present(consoleLogController, animated: true, completion: nil)
    }
        
    @IBAction func clearLoggedErrors(_ sender: UIBarButtonItem)
    {
        let alertController = UIAlertController(
            title: "Bạn có chắc chắn muốn xóa toàn bộ nhật ký lỗi?",
            message: nil,
            preferredStyle: .actionSheet
        )
        alertController.popoverPresentationController?.barButtonItem = sender
        alertController.addAction(UIAlertAction(title: "Hủy", style: .cancel, handler: nil))
        alertController.addAction(UIAlertAction(title: "Xóa tất cả nhật ký", style: .destructive) { _ in
            Task {
                await self.clearLoggedErrors()
                await MainActor.run {
                    self.enforceBrightGradientBackground()
                    self.updateFloatingClearAllButtonState()
                }
            }
        })
        self.present(alertController, animated: true)
    }

    func clearLoggedErrors() async
    {
        do
        {
            try await DatabaseManager.shared.purgeLoggedErrors()
        }
        catch
        {
            let alertController = UIAlertController(
                title: "Không thể xóa nhật ký lỗi",
                message: error.localizedDescription,
                preferredStyle: .alert
            )
            alertController.addAction(.ok)
            self.present(alertController, animated: true)
        }
    }

    func copyErrorMessage(for loggedError: LoggedError)
    {
        #if !os(tvOS)
        let nsError = loggedError.error as NSError
        let rawMessage = [nsError.localizedDescription, nsError.localizedRecoverySuggestion].compactMap { $0 }.joined(separator: "\n\n")
        
        UIPasteboard.general.string = self.translateErrorDescriptionText(rawMessage)
        #endif
    }

    func copyErrorCode(for loggedError: LoggedError)
    {
        #if !os(tvOS)
        let errorCode = loggedError.error.localizedErrorCode
        UIPasteboard.general.string = errorCode
        #endif
    }

    func searchFAQ(for loggedError: LoggedError)
    {
        let staticURL = AppConstants.URLs.errorCodesDocumentation
        self.openWebURL(staticURL, preferredTintColor: ErrorLogCSSTheme.blue)
    }

    func viewMoreDetails(for loggedError: LoggedError) {
        self.performSegue(withIdentifier: "showErrorDetails", sender: loggedError)
    }
}

extension ErrorLogViewController
{
    override func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        guard let errorCell = cell as? ErrorLogTableViewCell else { return }
        let totalRows = tableView.numberOfRows(inSection: indexPath.section)
        self.styleInnerCardOfErrorCell(errorCell, at: indexPath, totalRows: totalRows)
    }

    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        return 44.0
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let headerTitle = self.tableView(tableView, titleForHeaderInSection: section) ?? ""
        
        let container = UIView()
        container.backgroundColor = .clear

        let iconBox = UIView()
        iconBox.translatesAutoresizingMaskIntoConstraints = false
        iconBox.backgroundColor = ErrorLogCSSTheme.blue.withAlphaComponent(0.14)
        iconBox.layer.cornerRadius = 6.5
        if #available(iOS 13.0, *) {
            iconBox.layer.cornerCurve = .continuous
        }

        let iconView = UIImageView()
        iconView.translatesAutoresizingMaskIntoConstraints = false
        let iconConfig = UIImage.SymbolConfiguration(pointSize: 11.5, weight: .heavy)
        iconView.image = UIImage(systemName: "calendar.badge.exclamationmark", withConfiguration: iconConfig)
            ?? UIImage(systemName: "calendar", withConfiguration: iconConfig)
        iconView.tintColor = ErrorLogCSSTheme.blue
        iconBox.addSubview(iconView)
        
        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = headerTitle.uppercased()
        if let roundedDesc = UIFont.systemFont(ofSize: 14, weight: .heavy).fontDescriptor.withDesign(.rounded) {
            titleLabel.font = UIFont(descriptor: roundedDesc, size: 14)
        } else {
            titleLabel.font = UIFont.systemFont(ofSize: 14, weight: .heavy)
        }
        titleLabel.textColor = ErrorLogCSSTheme.blue
        
        let underline = ErrorLogAccentUnderlineView()
        underline.translatesAutoresizingMaskIntoConstraints = false
        
        container.addSubview(iconBox)
        container.addSubview(titleLabel)
        container.addSubview(underline)
        
        NSLayoutConstraint.activate([
            iconBox.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: ErrorLogCSSTheme.cardHorizontalInset + 4),
            iconBox.centerYAnchor.constraint(equalTo: container.centerYAnchor, constant: 1),
            iconBox.widthAnchor.constraint(equalToConstant: 22),
            iconBox.heightAnchor.constraint(equalToConstant: 22),

            iconView.centerXAnchor.constraint(equalTo: iconBox.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconBox.centerYAnchor),

            titleLabel.leadingAnchor.constraint(equalTo: iconBox.trailingAnchor, constant: 7),
            titleLabel.centerYAnchor.constraint(equalTo: iconBox.centerYAnchor),
            
            underline.leadingAnchor.constraint(equalTo: iconBox.leadingAnchor),
            underline.topAnchor.constraint(equalTo: iconBox.bottomAnchor, constant: 4),
            underline.widthAnchor.constraint(equalToConstant: 38),
            underline.heightAnchor.constraint(equalToConstant: 3.5)
        ])
        
        return container
    }

    @available(tvOS 17.0, *)
    override func tableView(_ tableView: UITableView, contextMenuConfigurationForRowAt indexPath: IndexPath, point: CGPoint) -> UIContextMenuConfiguration?
    {
        let loggedError = self.dataSource.item(at: indexPath)
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
            return UIMenu(title: "Tùy chọn lỗi", children: [
                UIAction(title: "Sao chép nội dung lỗi", image: UIImage(systemName: "doc.on.doc")) { [weak self] _ in
                    self?.copyErrorMessage(for: loggedError)
                },
                UIAction(title: "Sao chép mã lỗi (Code)", image: UIImage(systemName: "number.square")) { [weak self] _ in
                    self?.copyErrorCode(for: loggedError)
                },
                UIAction(title: "Tra cứu hướng dẫn sửa lỗi (FAQ)", image: UIImage(systemName: "magnifyingglass")) { [weak self] _ in
                    self?.searchFAQ(for: loggedError)
                },
                UIAction(title: "Xem chi tiết kỹ thuật", image: UIImage(systemName: "ellipsis.circle")) { [weak self] _ in
                    self?.viewMoreDetails(for: loggedError)
                },
            ])
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath)
    {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let cell = tableView.cellForRow(at: indexPath) as? ErrorLogTableViewCell else { return }
        
        UIView.animate(withDuration: 0.12, animations: {
            cell.transform = CGAffineTransform(scaleX: 0.98, y: 0.98)
        }) { _ in
            UIView.animate(withDuration: 0.25) {
                cell.transform = .identity
            }
        }
        
        if !cell.errorDescriptionTextView.moreButton.isHidden
        {
            self.toggleCollapsingCell(cell.errorDescriptionTextView.moreButton)
        }
        else
        {
            let loggedError = self.dataSource.item(at: indexPath)
            self.viewMoreDetails(for: loggedError)
        }
    }

    #if !os(tvOS)
    override func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration?
    {
        let deleteAction = UIContextualAction(style: .destructive, title: "Xóa") { [weak self] _, _, completion in
            guard let self = self else {
                completion(false)
                return
            }
            let loggedError = self.dataSource.item(at: indexPath)
            DatabaseManager.shared.persistentContainer.performBackgroundTask { context in
                do
                {
                    let loggedError = context.object(with: loggedError.objectID) as! LoggedError
                    context.delete(loggedError)
                    
                    try context.save()
                    DispatchQueue.main.async {
                        self.enforceBrightGradientBackground()
                        self.updateFloatingClearAllButtonState()
                        completion(true)
                    }
                }
                catch
                {
                    debugLog("[SideStore] Failed to delete LoggedError \(loggedError.objectID): \(error)")
                    DispatchQueue.main.async {
                        completion(false)
                    }
                }
            }
        }
        deleteAction.backgroundColor = ErrorLogCSSTheme.danger
        
        let configuration = UISwipeActionsConfiguration(actions: [deleteAction])
        configuration.performsFirstActionWithFullSwipe = false
        return configuration
    }
    #endif

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String?
    {
        let indexPath = IndexPath(row: 0, section: section)
        let loggedError = self.dataSource.item(at: indexPath)
        
        if Calendar.current.isDateInToday(loggedError.date)
        {
            return "Hôm nay"
        }
        else if Calendar.current.isDateInYesterday(loggedError.date)
        {
            return "Hôm qua"
        }
        else
        {
            return loggedError.localizedDateString
        }
    }
}

extension ErrorLogViewController
{
    override func scrollViewWillBeginDragging(_ scrollView: UIScrollView)
    {
        self.isScrolling = true
    }

    override func scrollViewDidEndDecelerating(_ scrollView: UIScrollView)
    {
        self.isScrolling = false
    }

    override func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool)
    {
        guard !decelerate else { return }
        self.isScrolling = false
    }

    private func updateButtonInteractivity()
    {
        if #available(tvOS 17.0, *) {
            for case let cell as ErrorLogTableViewCell in self.tableView.visibleCells
            {
                if self.isScrolling
                {
                    cell.menuButton.showsMenuAsPrimaryAction = false
                }
                else
                {
                    cell.menuButton.showsMenuAsPrimaryAction = true
                }
            }
        }
    }
}
