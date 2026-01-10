import UIKit

class VoucherModalViewController: UIViewController {
    
    var vouchers: [Voucher] = []
    var onVoucherSelected: ((Voucher?) -> Void)?
    
    private let titleLabel: UILabel = {
        let label = UILabel()
        label.text = "Available Vouchers"
        label.font = DesignSystem.Typography.header(24)
        label.textColor = DesignSystem.Colors.primaryText
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let tableView: UITableView = {
        let table = UITableView()
        table.backgroundColor = .clear
        table.separatorStyle = .none
        table.translatesAutoresizingMaskIntoConstraints = false
        return table
    }()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DesignSystem.Colors.surface
        setupUI()
    }
    
    private func setupUI() {
        view.addSubview(titleLabel)
        view.addSubview(tableView)
        
        tableView.delegate = self
        tableView.dataSource = self
        
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.topAnchor, constant: DesignSystem.Spacing.s24),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: DesignSystem.Spacing.s20),
            
            tableView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: DesignSystem.Spacing.s16),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }
}

extension VoucherModalViewController: UITableViewDelegate, UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return vouchers.count + 1 // +1 for "No Voucher" option
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: "VoucherCell")
        cell.backgroundColor = .clear
        cell.selectionStyle = .none
        
        let container = UIView()
        container.backgroundColor = DesignSystem.Colors.background
        container.layer.cornerRadius = 14
        container.layer.borderWidth = 1
        container.layer.borderColor = DesignSystem.Colors.border.cgColor
        container.translatesAutoresizingMaskIntoConstraints = false
        
        cell.contentView.addSubview(container)
        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: 8),
            container.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: -8),
            container.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 20),
            container.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -20),
            container.heightAnchor.constraint(equalToConstant: 80)
        ])
        
        let labelStack = UIStackView()
        labelStack.axis = .vertical
        labelStack.spacing = 4
        labelStack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(labelStack)
        
        let title = UILabel()
        let sub = UILabel()
        title.font = DesignSystem.Typography.semibold(16)
        sub.font = DesignSystem.Typography.regular(13)
        sub.textColor = DesignSystem.Colors.secondaryText
        
        labelStack.addArrangedSubview(title)
        labelStack.addArrangedSubview(sub)
        
        NSLayoutConstraint.activate([
            labelStack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            labelStack.centerYAnchor.constraint(equalTo: container.centerYAnchor)
        ])
        
        if indexPath.row == 0 {
            title.text = "No Voucher"
            sub.text = "Don't use any promo code"
            title.textColor = DesignSystem.Colors.accentRed
        } else {
            let v = vouchers[indexPath.row - 1]
            title.text = v.code
            sub.text = v.description
            title.textColor = DesignSystem.Colors.primary
        }
        
        return cell
    }
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        if indexPath.row == 0 {
            onVoucherSelected?(nil)
        } else {
            onVoucherSelected?(vouchers[indexPath.row - 1])
        }
        dismiss(animated: true)
    }
}
