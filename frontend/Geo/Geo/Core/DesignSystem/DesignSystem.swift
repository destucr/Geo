import UIKit

struct DesignSystem {
    
    // MARK: - Colors (Premium Palette)
    struct Colors {
        static let primary = UIColor(red: 0.00, green: 0.67, blue: 0.35, alpha: 1.00) // Deep Premium Green
        static let primarySubtle = UIColor(red: 0.00, green: 0.67, blue: 0.35, alpha: 0.08)
        static let primaryText = UIColor(red: 0.05, green: 0.05, blue: 0.05, alpha: 1.00)
        static let secondaryText = UIColor(red: 0.45, green: 0.45, blue: 0.45, alpha: 1.00)
        static let lightText = UIColor(red: 0.65, green: 0.65, blue: 0.65, alpha: 1.00)
        
        static let background = UIColor(red: 0.98, green: 0.98, blue: 0.98, alpha: 1.00)
        static let surface = UIColor.white
        
        static let accentBlue = UIColor(red: 0.00, green: 0.48, blue: 1.00, alpha: 1.00)
        static let accentRed = UIColor(red: 1.00, green: 0.23, blue: 0.19, alpha: 1.00)
        
        static let pickup = accentBlue
        static let dropoff = accentRed
        
        static let border = UIColor(red: 0.00, green: 0.00, blue: 0.00, alpha: 0.05)
    }
    
    // MARK: - Shadows (Layered for Depth)
    struct Shadows {
        static func applyFloating(_ view: UIView) {
            view.layer.shadowColor = UIColor.black.cgColor
            view.layer.shadowOpacity = 0.08
            view.layer.shadowOffset = CGSize(width: 0, height: 12)
            view.layer.shadowRadius = 24
        }
        
        static func applyCard(_ view: UIView) {
            view.layer.shadowColor = UIColor.black.cgColor
            view.layer.shadowOpacity = 0.04
            view.layer.shadowOffset = CGSize(width: 0, height: 4)
            view.layer.shadowRadius = 8
        }
    }
    
    // MARK: - Typography (Intentional Hierarchy)
    struct Typography {
        static func header(_ size: CGFloat) -> UIFont { .systemFont(ofSize: size, weight: .bold) } // Changed from heavy to bold
        static func title(_ size: CGFloat) -> UIFont { .systemFont(ofSize: size, weight: .semibold) } // Changed from bold to semibold
        static func primary(_ size: CGFloat) -> UIFont { .systemFont(ofSize: size, weight: .medium) } // New semantic helper
        static func body(_ size: CGFloat) -> UIFont { .systemFont(ofSize: size, weight: .regular) } // Regular weight for standard text
        static func semibold(_ size: CGFloat) -> UIFont { .systemFont(ofSize: size, weight: .semibold) }
        static func regular(_ size: CGFloat) -> UIFont { .systemFont(ofSize: size, weight: .regular) }
    }
    
    // MARK: - Spacing & Radius
    struct Spacing {
        static let s4: CGFloat = 4
        static let s8: CGFloat = 8
        static let s12: CGFloat = 12
        static let s16: CGFloat = 16
        static let s20: CGFloat = 20
        static let s24: CGFloat = 24
        static let s32: CGFloat = 32
    }
    
    struct Radius {
        static let rounded: CGFloat = 12
        static let card: CGFloat = 18
        static let container: CGFloat = 32
        static let pill: CGFloat = 100
    }
    
    // MARK: - Animations
    struct Animation {
        static let springDamping: CGFloat = 0.8
        static let springVelocity: CGFloat = 0.5
        static let duration: TimeInterval = 0.5
    }
}
