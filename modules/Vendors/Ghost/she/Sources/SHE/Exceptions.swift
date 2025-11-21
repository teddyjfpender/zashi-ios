import Foundation

/// Base class for all protocol-related errors.
public protocol ProtocolError: Error {
  var errorCode: String { get }
}

/// Thrown when input parameters have invalid lengths, formats, or values.
public struct InvalidInputError: ProtocolError, LocalizedError {
  public let message: String
  public let errorCode: String = "INVALID_INPUT"

  public init(_ message: String) {
    self.message = message
  }

  public var errorDescription: String? {
    message
  }
}

/// Thrown when input values are out of valid ranges.
public struct OutOfRangeError: ProtocolError, LocalizedError {
  public let message: String
  public let value: String?
  public let range: String?
  public let errorCode: String = "OUT_OF_RANGE"

  public init(_ message: String, value: String? = nil, range: String? = nil) {
    self.message = message
    self.value = value
    self.range = range
  }

  public var errorDescription: String? {
    message
  }
}

/// Thrown when preconditions for a protocol operation are not met.
public struct PreconditionError: ProtocolError, LocalizedError {
  public let message: String
  public let errorCode: String = "PRECONDITION_FAILED"

  public init(_ message: String) {
    self.message = message
  }

  public var errorDescription: String? {
    message
  }
}

/// Thrown when array lengths don't match expected requirements.
public struct LengthMismatchError: ProtocolError, LocalizedError {
  public let expected: Int
  public let actual: Int
  public let context: String
  public let errorCode: String = "LENGTH_MISMATCH"

  public init(expected: Int, actual: Int, context: String = "arrays") {
    self.expected = expected
    self.actual = actual
    self.context = context
  }

  public var errorDescription: String? {
    "Length mismatch: expected \(expected) but got \(actual) for \(context)"
  }
}
