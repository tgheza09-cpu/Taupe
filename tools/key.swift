// Reads one base64 seed from stdin. Emits only the derived public key.
import Foundation
import CryptoKit
guard let line = readLine(), let raw = Data(base64Encoded: line),
      let key = try? Curve25519.Signing.PrivateKey(rawRepresentation: raw) else { exit(1) }
print(key.publicKey.rawRepresentation.base64EncodedString())
