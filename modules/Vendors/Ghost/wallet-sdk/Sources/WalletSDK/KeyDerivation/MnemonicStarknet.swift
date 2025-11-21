import Foundation
@preconcurrency import Starknet
import BigInt

/// High-level API for deriving Starknet keys from BIP-39 mnemonics.
public enum StarknetHD {
  /// Derive **Starknet private key** (hex with 0x) from mnemonic+passphrase and a BIP32/44 path (e.g., m/44'/9004'/0'/0/0).
  public static func starkPrivateKeyHex(mnemonic: String, passphrase: String = "", path: String) throws -> String {
    let seed = BIP39.seed(mnemonic: mnemonic, passphrase: passphrase)
    let master = HDKey.master(fromSeed: seed)
    let node = try master.derive(path: try HDPath(path))
    let ground = StarkGrind.grindToStarkKeyHex(node.priv)
    return "0x" + ground
  }

  /// Convenience: get Stark signer from mnemonic+path.
  public static func signer(mnemonic: String, passphrase: String = "", path: String) throws -> StarkCurveSigner {
    let hex = try starkPrivateKeyHex(mnemonic: mnemonic, passphrase: passphrase, path: path)
    guard let felt = Felt(fromHex: hex) else {
      throw HDPathError.invalidFormat
    }
    guard let signer = StarkCurveSigner(privateKey: felt) else {
      throw HDPathError.invalidFormat
    }
    return signer
  }
}
