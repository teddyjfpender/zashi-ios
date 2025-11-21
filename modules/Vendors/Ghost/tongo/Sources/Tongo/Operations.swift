import Foundation
import BigInt
import SHE

// MARK: - Operation Types

/// Operation type enumeration
/// Reference: typescript-reference/tongo-sdk/src/operations/operation.ts:3-11
public enum OperationType: String, Sendable {
    case audit = "audit"
    case fund = "fund"
    case ragequit = "ragequit"
    case withdraw = "withdraw"
    case rollover = "rollover"
    case transfer = "transfer"
}

// MARK: - Operation Serialization Protocol

/// Protocol for operations that can be serialized to calldata format
/// This is the Swift equivalent of TypeScript's `toCalldata()` method
/// Reference: typescript-reference/tongo-sdk/src/operations/operation.ts:13-16
public protocol SerializableOperation {
    /// The operation type
    var type: OperationType { get }

    /// Converts the operation to a dictionary suitable for serialization
    /// The iOS app can use this to construct contract calls
    func toSerializable() -> [String: Any]
}

// MARK: - Serialization Helpers

/// Helper function to serialize a ProjectivePoint to dictionary
fileprivate func serializeProjectivePoint(_ point: ProjectivePoint) -> [String: String] {
    let affine = point.toAffine()
    return [
        "x": affine.x.description,
        "y": affine.y.description
    ]
}

/// Helper function to serialize a CipherBalance to dictionary
fileprivate func serializeCipherBalance(_ cipher: CipherBalance) -> [String: Any] {
    return [
        "L": serializeProjectivePoint(cipher.L),
        "R": serializeProjectivePoint(cipher.R)
    ]
}

/// Helper function to serialize an AEBalance to dictionary
fileprivate func serializeAEBalance(_ ae: AEBalance) -> [String: String] {
    return [
        "ciphertext": ae.ciphertext.description,
        "nonce": ae.nonce.description
    ]
}

/// Helper function to serialize an optional value
fileprivate func serializeOptional<T>(_ value: T?, serializer: (T) -> [String: Any]) -> Any {
    if let val = value {
        return serializer(val)
    } else {
        return NSNull()
    }
}

// MARK: - Audit

/// Audit structure for balance verification
/// Reference: typescript-reference/tongo-sdk/src/operations/audit.ts:5-9
public struct Audit: Equatable, Sendable {
    public let auditedBalance: CipherBalance
    public let hint: AEBalance
    public let proof: ProofOfAudit

    public init(auditedBalance: CipherBalance, hint: AEBalance, proof: ProofOfAudit) {
        self.auditedBalance = auditedBalance
        self.hint = hint
        self.proof = proof
    }

    /// Serialize Audit to dictionary
    fileprivate func toSerializable() -> [String: Any] {
        return [
            "auditedBalance": serializeCipherBalance(auditedBalance),
            "hint": serializeAEBalance(hint),
            "proof": proof.toSerializable()
        ]
    }
}

/// Ex-post audit inputs
/// Reference: typescript-reference/tongo-sdk/src/operations/audit.ts:11-14
public struct ExPost: Equatable, Sendable {
    public let inputs: InputsAudit
    public let proof: ProofOfAudit

    public init(inputs: InputsAudit, proof: ProofOfAudit) {
        self.inputs = inputs
        self.proof = proof
    }
}

// MARK: - Fund Operation

/// Fund operation to add funds to a Tongo account
/// Reference: typescript-reference/tongo-sdk/src/operations/fund.ts:35-77
public struct FundOperation: Equatable, Sendable {
    public let type: OperationType = .fund
    public let to: ProjectivePoint
    public let amount: BigInt
    public let hint: AEBalance
    public let proof: ProofOfFund
    public let auditPart: Audit?

    public init(
        to: ProjectivePoint,
        amount: BigInt,
        hint: AEBalance,
        proof: ProofOfFund,
        auditPart: Audit?
    ) {
        self.to = to
        self.amount = amount
        self.hint = hint
        self.proof = proof
        self.auditPart = auditPart
    }
}

extension FundOperation: SerializableOperation {
    /// Converts FundOperation to serializable dictionary
    /// Reference: typescript-reference/tongo-sdk/src/operations/fund.ts:55-65
    public func toSerializable() -> [String: Any] {
        return [
            "to": serializeProjectivePoint(to),
            "amount": amount.description,
            "hint": serializeAEBalance(hint),
            "proof": proof.toSerializable(),
            "auditPart": serializeOptional(auditPart) { $0.toSerializable() }
        ]
    }
}

// MARK: - Withdraw Operation

/// Withdraw operation to remove funds from a Tongo account
/// Reference: typescript-reference/tongo-sdk/src/operations/withdraw.ts:33-65
public struct WithdrawOperation: Equatable, Sendable {
    public let type: OperationType = .withdraw
    public let from: ProjectivePoint
    public let to: BigInt  // Starknet contract address
    public let amount: BigInt
    public let hint: AEBalance
    public let proof: ProofOfWithdraw
    public let auditPart: Audit?

    public init(
        from: ProjectivePoint,
        to: BigInt,
        amount: BigInt,
        hint: AEBalance,
        proof: ProofOfWithdraw,
        auditPart: Audit?
    ) {
        self.from = from
        self.to = to
        self.amount = amount
        self.hint = hint
        self.proof = proof
        self.auditPart = auditPart
    }
}

// MARK: - Transfer Operation

/// Transfer operation to send funds between Tongo accounts
/// Reference: typescript-reference/tongo-sdk/src/operations/transfer.ts:42-94
public struct TransferOperation: Equatable, Sendable {
    public let type: OperationType = .transfer
    public let from: ProjectivePoint
    public let to: ProjectivePoint
    public let transferBalance: CipherBalance
    public let transferBalanceSelf: CipherBalance
    public let hintTransfer: AEBalance
    public let hintLeftover: AEBalance
    public let proof: ProofOfTransfer
    public let auditPart: Audit?
    public let auditPartTransfer: Audit?

    public init(
        from: ProjectivePoint,
        to: ProjectivePoint,
        transferBalance: CipherBalance,
        transferBalanceSelf: CipherBalance,
        hintTransfer: AEBalance,
        hintLeftover: AEBalance,
        proof: ProofOfTransfer,
        auditPart: Audit?,
        auditPartTransfer: Audit?
    ) {
        self.from = from
        self.to = to
        self.transferBalance = transferBalance
        self.transferBalanceSelf = transferBalanceSelf
        self.hintTransfer = hintTransfer
        self.hintLeftover = hintLeftover
        self.proof = proof
        self.auditPart = auditPart
        self.auditPartTransfer = auditPartTransfer
    }
}

// MARK: - Rollover Operation

/// Rollover operation to update account state
/// Reference: typescript-reference/tongo-sdk/src/operations/rollover.ts:26-43
public struct RolloverOperation: Equatable, Sendable {
    public let type: OperationType = .rollover
    public let to: ProjectivePoint
    public let hint: AEBalance
    public let proof: ProofOfRollover

    public init(
        to: ProjectivePoint,
        hint: AEBalance,
        proof: ProofOfRollover
    ) {
        self.to = to
        self.hint = hint
        self.proof = proof
    }
}

// MARK: - Ragequit Operation

/// Ragequit operation to withdraw all funds and exit
/// Reference: typescript-reference/tongo-sdk/src/operations/ragequit.ts:33-65
public struct RagequitOperation: Equatable, Sendable {
    public let type: OperationType = .ragequit
    public let from: ProjectivePoint
    public let to: BigInt  // Starknet contract address
    public let amount: BigInt
    public let hint: AEBalance
    public let proof: ProofOfRagequit
    public let auditPart: Audit?

    public init(
        from: ProjectivePoint,
        to: BigInt,
        amount: BigInt,
        hint: AEBalance,
        proof: ProofOfRagequit,
        auditPart: Audit?
    ) {
        self.from = from
        self.to = to
        self.amount = amount
        self.hint = hint
        self.proof = proof
        self.auditPart = auditPart
    }
}

// MARK: - Placeholder Proof Types

/// These are placeholder types for ZK proofs that will be implemented in Phase 4
/// For now, they're simple structs to allow operations to compile

// ProofOfAudit and InputsAudit are now defined in Provers/AuditProver.swift

// ProofOfFund is now defined in Provers/FundProver.swift

// ProofOfRollover and InputsRollover are now defined in Provers/RolloverProver.swift

// ProofOfWithdraw and InputsWithdraw are now defined in Provers/WithdrawProver.swift

// ProofOfRagequit and InputsRagequit are now defined in Provers/RagequitProver.swift

// ProofOfTransfer and InputsTransfer are now defined in Provers/TransferProver.swift

extension WithdrawOperation: SerializableOperation {
    /// Converts WithdrawOperation to serializable dictionary
    /// Reference: typescript-reference/tongo-sdk/src/operations/withdraw.ts:53-64
    public func toSerializable() -> [String: Any] {
        return [
            "from": serializeProjectivePoint(from),
            "to": "0x" + String(to, radix: 16),
            "amount": amount.description,
            "hint": serializeAEBalance(hint),
            "proof": proof.toSerializable(),
            "auditPart": serializeOptional(auditPart) { $0.toSerializable() }
        ]
    }
}

extension TransferOperation: SerializableOperation {
    /// Converts TransferOperation to serializable dictionary
    /// Reference: typescript-reference/tongo-sdk/src/operations/transfer.ts:79-93
    public func toSerializable() -> [String: Any] {
        return [
            "from": serializeProjectivePoint(from),
            "to": serializeProjectivePoint(to),
            "transferBalance": serializeCipherBalance(transferBalance),
            "transferBalanceSelf": serializeCipherBalance(transferBalanceSelf),
            "hintTransfer": serializeAEBalance(hintTransfer),
            "hintLeftover": serializeAEBalance(hintLeftover),
            "proof": proof.toSerializable(),
            "auditPart": serializeOptional(auditPart) { $0.toSerializable() },
            "auditPartTransfer": serializeOptional(auditPartTransfer) { $0.toSerializable() }
        ]
    }
}

extension RolloverOperation: SerializableOperation {
    /// Converts RolloverOperation to serializable dictionary
    /// Reference: typescript-reference/tongo-sdk/src/operations/rollover.ts:40-42
    public func toSerializable() -> [String: Any] {
        return [
            "to": serializeProjectivePoint(to),
            "hint": serializeAEBalance(hint),
            "proof": proof.toSerializable()
        ]
    }
}

extension RagequitOperation: SerializableOperation {
    /// Converts RagequitOperation to serializable dictionary
    /// Reference: typescript-reference/tongo-sdk/src/operations/ragequit.ts:53-64
    public func toSerializable() -> [String: Any] {
        return [
            "from": serializeProjectivePoint(from),
            "to": "0x" + String(to, radix: 16),
            "amount": amount.description,
            "hint": serializeAEBalance(hint),
            "proof": proof.toSerializable(),
            "auditPart": serializeOptional(auditPart) { $0.toSerializable() }
        ]
    }
}
