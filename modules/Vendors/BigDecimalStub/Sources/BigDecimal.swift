import Foundation

// Provide missing aliases expected by the original BigDecimal API.
public extension NSDecimalNumber.RoundingMode {
    static let toNearestOrEven: NSDecimalNumber.RoundingMode = .bankers
}

public struct BigDecimal: Equatable, Hashable, Comparable, Codable, ExpressibleByIntegerLiteral, ExpressibleByFloatLiteral, ExpressibleByStringLiteral {
    public enum Style {
        case plain
    }
    
    public struct Rounding {
        public let mode: NSDecimalNumber.RoundingMode
        public let scale: Int
        
        public init(_ mode: NSDecimalNumber.RoundingMode, _ scale: Int) {
            self.mode = mode
            self.scale = scale
        }
    }
    
    private var value: Decimal
    
    public init(integerLiteral value: IntegerLiteralType) {
        self.value = Decimal(value)
    }
    
    public init(floatLiteral value: FloatLiteralType) {
        self.value = Decimal(value)
    }
    
    public init(_ decimal: Decimal) {
        self.value = decimal
    }
    
    public init(_ double: Double) {
        self.value = Decimal(double)
    }
    
    public init(_ string: String) {
        self.value = Decimal(string: string) ?? .nan
    }
    
    public init(stringLiteral value: StringLiteralType) {
        self.value = Decimal(string: value) ?? .nan
    }
    
    public func asDouble() -> Double {
        (value as NSDecimalNumber).doubleValue
    }
    
    public func asDecimal() -> Decimal {
        value
    }
    
    public func asString(_ style: Style = .plain) -> String {
        switch style {
        case .plain:
            return "\(value)"
        }
    }
    
    public var exponent: Int {
        return NSDecimalNumber(decimal: value).decimalValue.exponent
    }
    
    public var trim: BigDecimal {
        self
    }
    
    public func round(_ rounding: Rounding) -> BigDecimal {
        var result = Decimal()
        var mutable = value
        NSDecimalRound(&result, &mutable, rounding.scale, rounding.mode)
        return BigDecimal(result)
    }
    
    // MARK: - Comparable
    public static func < (lhs: BigDecimal, rhs: BigDecimal) -> Bool {
        lhs.value < rhs.value
    }
    
    // MARK: - Arithmetic
    public static func + (lhs: BigDecimal, rhs: BigDecimal) -> BigDecimal {
        BigDecimal(lhs.value + rhs.value)
    }
    
    public static func - (lhs: BigDecimal, rhs: BigDecimal) -> BigDecimal {
        BigDecimal(lhs.value - rhs.value)
    }
    
    public static func * (lhs: BigDecimal, rhs: BigDecimal) -> BigDecimal {
        BigDecimal(lhs.value * rhs.value)
    }
    
    public static func / (lhs: BigDecimal, rhs: BigDecimal) -> BigDecimal {
        BigDecimal(lhs.value / rhs.value)
    }
}

public extension BigDecimal {
    var isNaN: Bool { value.isNaN }
    
    var significantFractionalDecimalDigits: Int {
        max(-value.exponent, 0)
    }
}

// Provide the original top-level API shape used by zcash-swift-payment-uri.
public typealias Rounding = BigDecimal.Rounding
