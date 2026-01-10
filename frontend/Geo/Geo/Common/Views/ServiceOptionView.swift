import UIKit

class ServiceOptionView: UIView {
    
    // MARK: - Properties
    let id: String
    
    private let containerView: UIView = {
        let view = UIView()
        view.backgroundColor = DesignSystem.Colors.surface
        view.layer.cornerRadius = DesignSystem.Radius.card
        view.layer.borderWidth = 1.5
        view.layer.borderColor = DesignSystem.Colors.border.cgColor
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private let iconContainer: UIView = {
        let view = UIView()
        view.backgroundColor = DesignSystem.Colors.background
        view.layer.cornerRadius = 14
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private let iconImageView: UIImageView = {
        let iv = UIImageView()
        iv.contentMode = .scaleAspectFit
        iv.tintColor = DesignSystem.Colors.primaryText
        iv.translatesAutoresizingMaskIntoConstraints = false
        return iv
    }()
    
    private let titleLabel: UILabel = {
        let label = UILabel()
        label.font = DesignSystem.Typography.primary(16) // Medium instead of Bold
        label.textColor = DesignSystem.Colors.primaryText
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let infoLabel: UILabel = {
        let label = UILabel()
        label.text = "Nearby"
        label.font = DesignSystem.Typography.regular(13) // Regular and 13pt
        label.textColor = DesignSystem.Colors.secondaryText
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let priceLabel: UILabel = {
        let label = UILabel()
        label.font = DesignSystem.Typography.semibold(16) // Semibold instead of Heavy
        label.textColor = DesignSystem.Colors.primaryText
        label.textAlignment = .right
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let originalPriceLabel: UILabel = {
        let label = UILabel()
        label.font = DesignSystem.Typography.regular(12) // Explicit regular
        label.textColor = DesignSystem.Colors.lightText
        label.textAlignment = .right
        label.isHidden = true
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    var isSelectedOption: Bool = false {
        didSet { updateSelectionState() }
    }
    
    var onTap: (() -> Void)?
    
    // MARK: - Init
    init(id: String, title: String, price: String, iconName: String) {
        self.id = id
        super.init(frame: .zero)
        setupUI()
        configure(title: title, price: price, iconName: iconName)
        
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        addGestureRecognizer(tap)
    }
    
    required init?(coder: NSCoder) { fatalError() }
    
    private func setupUI() {
        backgroundColor = .clear
        translatesAutoresizingMaskIntoConstraints = false
        
        addSubview(containerView)
        containerView.addSubview(iconContainer)
        iconContainer.addSubview(iconImageView)
        containerView.addSubview(titleLabel)
        containerView.addSubview(infoLabel)
        containerView.addSubview(priceLabel)
        containerView.addSubview(originalPriceLabel)
        
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 80),
            
            containerView.leadingAnchor.constraint(equalTo: leadingAnchor),
            containerView.trailingAnchor.constraint(equalTo: trailingAnchor),
            containerView.topAnchor.constraint(equalTo: topAnchor),
            containerView.bottomAnchor.constraint(equalTo: bottomAnchor),
            
            iconContainer.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: DesignSystem.Spacing.s12),
            iconContainer.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            iconContainer.widthAnchor.constraint(equalToConstant: 52),
            iconContainer.heightAnchor.constraint(equalToConstant: 52),
            
            iconImageView.centerXAnchor.constraint(equalTo: iconContainer.centerXAnchor),
            iconImageView.centerYAnchor.constraint(equalTo: iconContainer.centerYAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 28),
            iconImageView.heightAnchor.constraint(equalToConstant: 28),
            
            titleLabel.leadingAnchor.constraint(equalTo: iconContainer.trailingAnchor, constant: DesignSystem.Spacing.s16),
            titleLabel.topAnchor.constraint(equalTo: iconContainer.topAnchor, constant: 4),
            
            infoLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            infoLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            
            priceLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -DesignSystem.Spacing.s16),
            priceLabel.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            
            originalPriceLabel.trailingAnchor.constraint(equalTo: priceLabel.trailingAnchor),
            originalPriceLabel.topAnchor.constraint(equalTo: priceLabel.bottomAnchor, constant: 2)
        ])
    }
    
    private func configure(title: String, price: String, iconName: String) {
        titleLabel.text = title
        priceLabel.text = price
        iconImageView.image = UIImage(systemName: iconName, withConfiguration: UIImage.SymbolConfiguration(weight: .bold))
        
        // Custom info labels per service
        switch id {
        case "bike": infoLabel.text = "Fastest in traffic"
        case "xl": infoLabel.text = "Up to 6 seats"
        default: infoLabel.text = "Nearby • 4 min"
        }
    }
    
    func setOriginalPrice(_ price: String) {
        let attributeString = NSMutableAttributedString(string: price)
        attributeString.addAttribute(.strikethroughStyle, value: 2, range: NSRange(location: 0, length: attributeString.length))
        originalPriceLabel.attributedText = attributeString
        originalPriceLabel.isHidden = false
        
        priceLabel.textColor = DesignSystem.Colors.primary
        
        UIView.animate(withDuration: 0.3) {
            self.layoutIfNeeded()
        }
    }
    
    private func updateSelectionState() {
        let isSelected = isSelectedOption
        UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0.5, options: .curveEaseInOut) {
            self.containerView.backgroundColor = isSelected ? DesignSystem.Colors.primarySubtle : DesignSystem.Colors.surface
            self.containerView.layer.borderColor = isSelected ? DesignSystem.Colors.primary.cgColor : DesignSystem.Colors.border.cgColor
            self.containerView.layer.borderWidth = isSelected ? 2.0 : 1.5
            
            self.iconContainer.backgroundColor = isSelected ? .white : DesignSystem.Colors.background
            self.iconImageView.tintColor = isSelected ? DesignSystem.Colors.primary : DesignSystem.Colors.primaryText
            
            if isSelected {
                self.transform = CGAffineTransform(scaleX: 1.02, y: 1.02)
                DesignSystem.Shadows.applyCard(self.containerView)
            } else {
                self.transform = .identity
                self.containerView.layer.shadowOpacity = 0
            }
        }
    }
    
    @objc private func handleTap() {
        let feedback = UIImpactFeedbackGenerator(style: .light)
        feedback.impactOccurred()
        onTap?()
    }
}
