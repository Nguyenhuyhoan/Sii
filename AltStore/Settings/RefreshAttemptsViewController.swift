
//
//  RefreshAttemptsViewController.swift
//  AltStore
//

@preconcurrency import UIKit
import CoreData

private struct CSSTheme {
    static let white = UIColor.white
    static let cardBackground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 27/255, green: 31/255, blue: 48/255, alpha: 1.0)
            : UIColor.white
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
    static let red = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 255/255, green: 88/255, blue: 104/255, alpha: 1.0)
            : UIColor(red: 220/255, green: 53/255, blue: 69/255, alpha: 1.0)
    }
    static let magenta = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 255/255, green: 82/255, blue: 142/255, alpha: 1.0)
            : UIColor(red: 228/255, green: 30/255, blue: 99/255, alpha: 1.0)
    }
    static let dark = pureBlack

    static let fallbackPageBackground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 17/255, green: 19/255, blue: 31/255, alpha: 1.0)
            : UIColor(red: 235/255, green: 238/255, blue: 255/255, alpha: 1.0)
    }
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
    static var heroStart: CGColor { heroStartColor.cgColor }
    static var heroEnd: CGColor { heroEndColor.cgColor }

    static let cornerRadius: CGFloat = 18.0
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

    private func setupGradient() {
        self.isUserInteractionEnabled = false
        guard let gradientLayer = self.layer as? CAGradientLayer else { return }
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        updateGradientColors()
    }

    private func updateGradientColors() {
        guard let gradientLayer = self.layer as? CAGradientLayer else { return }
        let start = CSSTheme.bgGradientStartColor.resolvedColor(with: self.traitCollection).cgColor
        let end = CSSTheme.bgGradientEndColor.resolvedColor(with: self.traitCollection).cgColor
        gradientLayer.colors = [start, end]
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if self.traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateGradientColors()
        }
    }
}

@objc(RefreshAttemptTableViewCell)
private final class RefreshAttemptTableViewCell: UITableViewCell
{
    @IBOutlet var successLabel: UILabel!
    @IBOutlet var dateLabel: UILabel!
    @IBOutlet var errorDescriptionLabel: UILabel!

    private let cardBackgroundView = UIView()
    private let separatorLine = UIView()

    override func awakeFromNib() {
        super.awakeFromNib()

        self.backgroundColor = .clear
        self.contentView.backgroundColor = .clear
        self.selectionStyle = .none

        self.preservesSuperviewLayoutMargins = false
        self.contentView.preservesSuperviewLayoutMargins = false
        self.contentView.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 14, leading: 32, bottom: 14, trailing: 32)

        cardBackgroundView.translatesAutoresizingMaskIntoConstraints = false
        cardBackgroundView.backgroundColor = CSSTheme.cardBackground
        cardBackgroundView.layer.masksToBounds = false
        cardBackgroundView.layer.borderWidth = 1.0
        cardBackgroundView.layer.borderColor = CSSTheme.border.resolvedColor(with: self.traitCollection).cgColor
        cardBackgroundView.layer.shadowColor = (self.traitCollection.userInterfaceStyle == .dark ? UIColor.black : CSSTheme.blue).cgColor
        cardBackgroundView.layer.shadowOffset = CGSize(width: 0, height: 4)
        cardBackgroundView.layer.shadowRadius = 8
        cardBackgroundView.layer.shadowOpacity = (self.traitCollection.userInterfaceStyle == .dark) ? 0.25 : 0.06
        self.contentView.insertSubview(cardBackgroundView, at: 0)

        separatorLine.translatesAutoresizingMaskIntoConstraints = false
        separatorLine.backgroundColor = CSSTheme.border
        self.contentView.addSubview(separatorLine)

        NSLayoutConstraint.activate([
            cardBackgroundView.leadingAnchor.constraint(equalTo: self.contentView.leadingAnchor, constant: 16),
            cardBackgroundView.trailingAnchor.constraint(equalTo: self.contentView.trailingAnchor, constant: -16),
            cardBackgroundView.topAnchor.constraint(equalTo: self.contentView.topAnchor),
            cardBackgroundView.bottomAnchor.constraint(equalTo: self.contentView.bottomAnchor),

            separatorLine.leadingAnchor.constraint(equalTo: cardBackgroundView.leadingAnchor, constant: 16),
            separatorLine.trailingAnchor.constraint(equalTo: cardBackgroundView.trailingAnchor, constant: -16),
            separatorLine.bottomAnchor.constraint(equalTo: cardBackgroundView.bottomAnchor),
            separatorLine.heightAnchor.constraint(equalToConstant: 1.0)
        ])

        if let sLabel = self.successLabel {
            sLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .bold)
            sLabel.layer.cornerRadius = 6
            sLabel.layer.masksToBounds = true
            sLabel.setContentHuggingPriority(.required, for: .horizontal)
        }

        if let dLabel = self.dateLabel {
            dLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .bold)
            dLabel.textColor = CSSTheme.purple
            dLabel.textAlignment = .right
        }

        if let eLabel = self.errorDescriptionLabel {
            eLabel.font = UIFont.systemFont(ofSize: 13.5, weight: .medium)
            eLabel.textColor = CSSTheme.pureBlack
            eLabel.numberOfLines = 0
        }
    }

    func applyCardCorners(row: Int, totalRows: Int) {
        var corners: CACornerMask = []
        if totalRows == 1 {
            corners = [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        } else if row == 0 {
            corners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        } else if row == totalRows - 1 {
            corners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        }

        cardBackgroundView.layer.cornerRadius = corners.isEmpty ? 0 : CSSTheme.cornerRadius
        cardBackgroundView.layer.maskedCorners = corners
        separatorLine.isHidden = (row >= totalRows - 1)

        let topPadding: CGFloat = (row == 0) ? 16 : 13
        let bottomPadding: CGFloat = (row == totalRows - 1) ? 16 : 13
        self.contentView.directionalLayoutMargins = NSDirectionalEdgeInsets(top: topPadding, leading: 32, bottom: bottomPadding, trailing: 32)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if self.traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            cardBackgroundView.layer.borderColor = CSSTheme.border.resolvedColor(with: self.traitCollection).cgColor
            cardBackgroundView.layer.shadowColor = (self.traitCollection.userInterfaceStyle == .dark ? UIColor.black : CSSTheme.blue.resolvedColor(with: self.traitCollection)).cgColor
            cardBackgroundView.layer.shadowOpacity = (self.traitCollection.userInterfaceStyle == .dark) ? 0.25 : 0.06
        }
    }
}

final class RefreshAttemptsViewController: UITableViewController
{
    private lazy var dataSource = self.makeDataSource()
    private var heroGradientLayer: CAGradientLayer?

    private var floatingClearAllButton: UIButton?

    private lazy var dateFormatter: DateFormatter = {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "vi_VN")
        dateFormatter.dateFormat = "HH:mm • dd/MM/yyyy"
        return dateFormatter
    }()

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

        self.tableView.dataSource = self.dataSource
        self.dataSource.contentView = self.tableView

        self.tableView.rowHeight = UITableView.automaticDimension
        self.tableView.estimatedRowHeight = 76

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
        self.enforceBrightGradientBackground()
        self.setupFloatingClearAllButton(show: true)
        self.updateClearAllButtonState()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        self.setupFloatingClearAllButton(show: false)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let heroHeader = self.tableView.tableHeaderView,
           let heroCard = heroHeader.subviews.first {
            self.heroGradientLayer?.frame = heroCard.bounds
        }
        self.enforceBrightGradientBackground()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        guard self.traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) else { return }

        #if !os(tvOS)
        self.setNeedsStatusBarAppearanceUpdate()
        #endif
        self.heroGradientLayer?.colors = [
            CSSTheme.heroStartColor.resolvedColor(with: self.traitCollection).cgColor,
            CSSTheme.heroEndColor.resolvedColor(with: self.traitCollection).cgColor
        ]
        self.enforceBrightGradientBackground()
        self.tableView.reloadData()
        if let btn = self.floatingClearAllButton {
            btn.layer.borderColor = CSSTheme.border.resolvedColor(with: self.traitCollection).cgColor
            btn.layer.shadowOpacity = (self.traitCollection.userInterfaceStyle == .dark) ? 0.35 : 0.15
        }
        if let placeholderView = self.dataSource.placeholderView {
            if let cardBg = placeholderView.viewWithTag(992233) {
                cardBg.layer.borderColor = CSSTheme.border.resolvedColor(with: self.traitCollection).cgColor
                cardBg.layer.shadowColor = (self.traitCollection.userInterfaceStyle == .dark ? UIColor.black : CSSTheme.blue.resolvedColor(with: self.traitCollection)).cgColor
                cardBg.layer.shadowOpacity = (self.traitCollection.userInterfaceStyle == .dark) ? 0.32 : 0.12
            }
        }
    }

    deinit {
        self.floatingClearAllButton?.removeFromSuperview()
    }
}

private extension RefreshAttemptsViewController
{
    func applySmartWebCSSTheme() {
        self.enforceBrightGradientBackground()
        self.tableView.separatorStyle = .none

        setupCSSHeroBanner()
    }

    func enforceBrightGradientBackground() {
        self.view.backgroundColor = CSSTheme.fallbackPageBackground
        self.tableView.backgroundColor = CSSTheme.fallbackPageBackground

        if let placeholder = self.tableView.backgroundView, !(placeholder is CSSGradientBackgroundView) {
            placeholder.backgroundColor = .clear

            let bgTag = 992211
            if let existingGradient = placeholder.viewWithTag(bgTag) {
                existingGradient.frame = placeholder.bounds
                placeholder.sendSubviewToBack(existingGradient)
            } else {
                let gradientBg = CSSGradientBackgroundView(frame: placeholder.bounds)
                gradientBg.tag = bgTag
                gradientBg.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                placeholder.insertSubview(gradientBg, at: 0)
            }
        } else if self.tableView.backgroundView == nil {
            let bgView = CSSGradientBackgroundView(frame: UIScreen.main.bounds)
            bgView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            self.tableView.backgroundView = bgView
        }
    }

    func styleBrightPlaceholderView(_ placeholderView: PlaceholderView) {
        placeholderView.backgroundColor = .clear

        let bgTag = 992211
        if placeholderView.viewWithTag(bgTag) == nil {
            let gradientBg = CSSGradientBackgroundView(frame: UIScreen.main.bounds)
            gradientBg.tag = bgTag
            gradientBg.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            placeholderView.insertSubview(gradientBg, at: 0)
        }

        placeholderView.textLabel.text = "✓ Chưa Có Lịch Sử Làm Mới"
        placeholderView.textLabel.textColor = CSSTheme.blue
        placeholderView.textLabel.font = UIFont.systemFont(ofSize: 19, weight: .heavy)

        placeholderView.detailTextLabel.text = "Lịch sử làm mới hiện đang trống.\nKhi bạn sử dụng SideStore, hệ thống sẽ tự động ghi lại chi tiết các lần gia hạn ứng dụng tại đây."
        placeholderView.detailTextLabel.textColor = CSSTheme.subText
        placeholderView.detailTextLabel.font = UIFont.systemFont(ofSize: 14, weight: .semibold)

        if let stackView = placeholderView.textLabel.superview {
            let cardTag = 992233
            if placeholderView.viewWithTag(cardTag) == nil {
                let cardBg = UIView()
                cardBg.tag = cardTag
                cardBg.translatesAutoresizingMaskIntoConstraints = false
                cardBg.backgroundColor = CSSTheme.cardBackground
                cardBg.layer.cornerRadius = CSSTheme.cornerRadius + 3
                cardBg.layer.borderWidth = 1.0
                cardBg.layer.borderColor = CSSTheme.border.resolvedColor(with: self.traitCollection).cgColor
                cardBg.layer.shadowColor = (self.traitCollection.userInterfaceStyle == .dark ? UIColor.black : CSSTheme.blue.resolvedColor(with: self.traitCollection)).cgColor
                cardBg.layer.shadowOffset = CGSize(width: 0, height: 6)
                cardBg.layer.shadowRadius = 16
                cardBg.layer.shadowOpacity = (self.traitCollection.userInterfaceStyle == .dark) ? 0.32 : 0.12
                cardBg.isUserInteractionEnabled = false

                placeholderView.insertSubview(cardBg, belowSubview: stackView)
                NSLayoutConstraint.activate([
                    cardBg.leadingAnchor.constraint(equalTo: stackView.leadingAnchor, constant: -20),
                    cardBg.trailingAnchor.constraint(equalTo: stackView.trailingAnchor, constant: 20),
                    cardBg.topAnchor.constraint(equalTo: stackView.topAnchor, constant: -24),
                    cardBg.bottomAnchor.constraint(equalTo: stackView.bottomAnchor, constant: 24)
                ])
            }
        }
    }

    func setupCSSHeroBanner() {
        let headerContainer = UIView(frame: CGRect(x: 0, y: 0, width: self.tableView.bounds.width, height: 108))
        headerContainer.backgroundColor = .clear

        let traits = self.traitCollection
        let isDark = traits.userInterfaceStyle == .dark

        let heroCard = UIView()
        heroCard.translatesAutoresizingMaskIntoConstraints = false
        heroCard.layer.cornerRadius = CSSTheme.cornerRadius
        heroCard.layer.masksToBounds = false
        heroCard.layer.shadowColor = (isDark ? UIColor.black : CSSTheme.blue.resolvedColor(with: traits)).cgColor
        heroCard.layer.shadowOffset = CGSize(width: 0, height: 6)
        heroCard.layer.shadowRadius = 16
        heroCard.layer.shadowOpacity = isDark ? 0.42 : 0.25

        let gradient = CAGradientLayer()
        gradient.colors = [
            CSSTheme.heroStartColor.resolvedColor(with: traits).cgColor,
            CSSTheme.heroEndColor.resolvedColor(with: traits).cgColor
        ]
        gradient.startPoint = CGPoint(x: 0, y: 0)
        gradient.endPoint = CGPoint(x: 1, y: 1)
        gradient.cornerRadius = CSSTheme.cornerRadius
        heroCard.layer.insertSublayer(gradient, at: 0)
        self.heroGradientLayer = gradient

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "Lịch Sử Làm Mới"
        titleLabel.font = UIFont.systemFont(ofSize: 22, weight: .heavy)
        titleLabel.textColor = CSSTheme.white
        titleLabel.textAlignment = .center
        titleLabel.layer.shadowColor = UIColor.black.cgColor
        titleLabel.layer.shadowOffset = CGSize(width: 1, height: 2)
        titleLabel.layer.shadowRadius = 4
        titleLabel.layer.shadowOpacity = 0.35

        let subLabel = UILabel()
        subLabel.translatesAutoresizingMaskIntoConstraints = false
        subLabel.text = "Theo dõi chi tiết các lần tự động gia hạn & làm mới ứng dụng"
        subLabel.font = UIFont.systemFont(ofSize: 12.5, weight: .semibold)
        subLabel.textColor = CSSTheme.white.withAlphaComponent(0.96)
        subLabel.textAlignment = .center
        subLabel.numberOfLines = 2

        heroCard.addSubview(titleLabel)
        heroCard.addSubview(subLabel)
        headerContainer.addSubview(heroCard)

        NSLayoutConstraint.activate([
            heroCard.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: 16),
            heroCard.trailingAnchor.constraint(equalTo: headerContainer.trailingAnchor, constant: -16),
            heroCard.topAnchor.constraint(equalTo: headerContainer.topAnchor, constant: 4),
            heroCard.bottomAnchor.constraint(equalTo: headerContainer.bottomAnchor, constant: -10),

            titleLabel.centerXAnchor.constraint(equalTo: heroCard.centerXAnchor),
            titleLabel.topAnchor.constraint(equalTo: heroCard.topAnchor, constant: 14),

            subLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            subLabel.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 16),
            subLabel.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -16)
        ])

        heroCard.alpha = 0
        heroCard.transform = CGAffineTransform(translationX: 0, y: -10)
        UIView.animate(withDuration: 0.5, delay: 0.05, usingSpringWithDamping: 0.85, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            heroCard.alpha = 1
            heroCard.transform = .identity
        }

        self.tableView.tableHeaderView = headerContainer
    }

    func setupFloatingClearAllButton(show: Bool) {
        guard let hostView = self.navigationController?.view ?? self.view else { return }

        if self.floatingClearAllButton == nil {
            let btn = UIButton(type: .system)
            btn.translatesAutoresizingMaskIntoConstraints = false

            let config = UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)
            btn.setImage(UIImage(systemName: "trash.fill", withConfiguration: config), for: .normal)
            btn.tintColor = CSSTheme.red
            btn.backgroundColor = CSSTheme.cardBackground.withAlphaComponent(0.94)

            btn.layer.cornerRadius = 17
            btn.layer.borderWidth = 1.0
            btn.layer.shadowColor = UIColor.black.cgColor
            btn.layer.shadowOffset = CGSize(width: 0, height: 2)
            btn.layer.shadowRadius = 6

            btn.addTarget(self, action: #selector(handleClearAllTapped), for: .touchUpInside)
            hostView.addSubview(btn)

            NSLayoutConstraint.activate([
                btn.trailingAnchor.constraint(equalTo: hostView.safeAreaLayoutGuide.trailingAnchor, constant: -16),
                btn.topAnchor.constraint(equalTo: hostView.safeAreaLayoutGuide.topAnchor, constant: 6),
                btn.widthAnchor.constraint(equalToConstant: 34),
                btn.heightAnchor.constraint(equalToConstant: 34)
            ])

            self.floatingClearAllButton = btn
        }

        guard let btn = self.floatingClearAllButton else { return }
        let hostTraits = hostView.traitCollection
        btn.layer.borderColor = CSSTheme.border.resolvedColor(with: hostTraits).cgColor
        btn.layer.shadowOpacity = (hostTraits.userInterfaceStyle == .dark) ? 0.35 : 0.15
        hostView.bringSubviewToFront(btn)

        UIView.animate(withDuration: 0.2) {
            btn.alpha = show ? 1.0 : 0.0
            btn.isHidden = !show
        }
    }

    func updateClearAllButtonState() {
        let count = self.dataSource.fetchedResultsController.fetchedObjects?.count ?? 0
        let hasItems = (count > 0)
        self.floatingClearAllButton?.isEnabled = hasItems
        self.floatingClearAllButton?.tintColor = hasItems ? CSSTheme.red : UIColor.systemGray2
    }

    @objc func handleClearAllTapped() {
        if let btn = self.floatingClearAllButton {
            UIView.animate(withDuration: 0.1, animations: {
                btn.transform = CGAffineTransform(scaleX: 0.88, y: 0.88)
            }) { _ in
                UIView.animate(withDuration: 0.2) {
                    btn.transform = .identity
                }
            }
        }

        let count = self.dataSource.fetchedResultsController.fetchedObjects?.count ?? 0
        guard count > 0 else { return }

        let alert = UIAlertController(
            title: "Xoá toàn bộ lịch sử?",
            message: "Bạn có chắc chắn muốn xoá tất cả \(count) mục trong lịch sử làm mới ứng dụng không? Thao tác này không thể hoàn tác.",
            preferredStyle: .alert
        )

        alert.addAction(UIAlertAction(title: "Huỷ", style: .cancel, handler: nil))
        alert.addAction(UIAlertAction(title: "Xoá tất cả", style: .destructive) { [weak self] _ in
            self?.performDeleteAllRefreshAttempts()
        })

        self.present(alert, animated: true, completion: nil)
    }

    func performDeleteAllRefreshAttempts() {
        let context = DatabaseManager.shared.viewContext
        context.perform { [weak self] in
            let fetchRequest = RefreshAttempt.fetchRequest() as NSFetchRequest<RefreshAttempt>
            if let attempts = try? context.fetch(fetchRequest), !attempts.isEmpty {
                for attempt in attempts {
                    context.delete(attempt)
                }
                try? context.save()
            }

            DispatchQueue.main.async {
                guard let self = self else { return }
                self.tableView.reloadData()
                self.enforceBrightGradientBackground()
                self.updateClearAllButtonState()

                let toast = ToastView(text: "Đã xoá toàn bộ lịch sử làm mới", detailText: nil)
                toast.tintColor = CSSTheme.blue
                toast.show(in: self.view)
            }
        }
    }
}

private extension RefreshAttemptsViewController
{
    func makeDataSource() -> FetchedResultsTableViewDataSource<RefreshAttempt>
    {
        let fetchRequest = RefreshAttempt.fetchRequest() as NSFetchRequest<RefreshAttempt>
        fetchRequest.sortDescriptors = [NSSortDescriptor(keyPath: \RefreshAttempt.date, ascending: false)]
        fetchRequest.returnsObjectsAsFaults = false

        let dataSource = FetchedResultsTableViewDataSource(fetchRequest: fetchRequest, managedObjectContext: DatabaseManager.shared.viewContext)
        dataSource.cellConfigurationHandler = { [weak self] (cell, attempt, indexPath) in
            let cell = cell as! RefreshAttemptTableViewCell

            if let formattedDate = self?.dateFormatter.string(from: attempt.date) {
                cell.dateLabel.text = formattedDate
            } else {
                cell.dateLabel.text = nil
            }

            let descriptionText: String

            if attempt.isSuccess
            {
                cell.successLabel.text = "  ✓ Thành công  "
                cell.successLabel.textColor = CSSTheme.green
                cell.successLabel.backgroundColor = CSSTheme.green.withAlphaComponent(0.14)
                descriptionText = "Tất cả ứng dụng đã được gia hạn thành công."
            }
            else
            {
                cell.successLabel.text = "  ✕ Thất bại  "
                cell.successLabel.textColor = CSSTheme.red
                cell.successLabel.backgroundColor = CSSTheme.red.withAlphaComponent(0.14)
                descriptionText = attempt.errorDescription ?? "Đã xảy ra lỗi không xác định trong quá trình làm mới."
            }

            let paragraphStyle = NSMutableParagraphStyle()
            paragraphStyle.lineSpacing = 3.0
            paragraphStyle.paragraphSpacingBefore = 2.0

            cell.errorDescriptionLabel.attributedText = NSAttributedString(
                string: descriptionText,
                attributes: [
                    .font: UIFont.systemFont(ofSize: 13.5, weight: .medium),
                    .foregroundColor: CSSTheme.pureBlack,
                    .paragraphStyle: paragraphStyle
                ]
            )
        }

        let placeholderView = PlaceholderView()
        self.styleBrightPlaceholderView(placeholderView)
        dataSource.placeholderView = placeholderView

        return dataSource
    }
}

extension RefreshAttemptsViewController
{
    override func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        let totalRows = tableView.numberOfRows(inSection: indexPath.section)
        if let attemptCell = cell as? RefreshAttemptTableViewCell {
            attemptCell.applyCardCorners(row: indexPath.row, totalRows: totalRows)
        }
        self.updateClearAllButtonState()
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        if let cell = tableView.cellForRow(at: indexPath) {
            UIView.animate(withDuration: 0.12, animations: {
                cell.transform = CGAffineTransform(translationX: 4, y: -1).scaledBy(x: 0.98, y: 0.98)
            }) { _ in
                UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.6, initialSpringVelocity: 0.5, options: .curveEaseOut) {
                    cell.transform = .identity
                }
            }
        }
        tableView.deselectRow(at: indexPath, animated: true)
    }
}
