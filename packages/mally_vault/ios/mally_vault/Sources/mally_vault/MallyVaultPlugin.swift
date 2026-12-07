import CryptoKit
import Flutter
import Foundation
import Security
import UIKit

/// The offline copy's files, sealed on the iPhone — the same contract as the Android plugin:
/// AES-256-GCM under a key kept in the Keychain (this device only, never in a backup or on
/// another phone), each file bound to its own name (associated data), kept in Application
/// Support/offline, excluded from iCloud and computer backups. A file that fails to open
/// (tampered, or the key is gone) is deleted and reported as missing. All file and crypto work
/// runs off the main thread, one operation at a time.
///
/// File layout: version (1) | nonce (12) | ciphertext | tag (16).
public class MallyVaultPlugin: NSObject, FlutterPlugin {
  private static let keyAccount = "app.mali.vault.offline.v1"
  private static let version: UInt8 = 1
  private static let nonceBytes = 12
  private static let tagBytes = 16

  private let worker = DispatchQueue(label: "app.mali.vault")

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "app.mali/vault", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(MallyVaultPlugin(), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "write":
      guard let name = args["name"] as? String, Self.validName(name), let data = args["data"] as? FlutterStandardTypedData else {
        result(FlutterError(code: "VAULT", message: "bad arguments", details: nil))
        return
      }
      let keep = args["keep"] as? Int ?? 400
      background(result) {
        let dir = try Self.dir()
        let sealed = try Self.seal(name: name, plain: data.data)
        try sealed.write(to: dir.appendingPathComponent(name), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        Self.prune(dir, keep: keep)
        return nil
      }
    case "read":
      guard let name = args["name"] as? String, Self.validName(name) else {
        result(FlutterError(code: "VAULT", message: "bad arguments", details: nil))
        return
      }
      background(result) {
        let file = try Self.dir().appendingPathComponent(name)
        guard let sealed = try? Data(contentsOf: file) else { return nil }
        do {
          return FlutterStandardTypedData(bytes: try Self.open(name: name, sealed: sealed))
        } catch {
          try? FileManager.default.removeItem(at: file) // Tampered, or sealed under a key that no longer exists.
          return nil
        }
      }
    case "clear":
      background(result) {
        let dir = try Self.dir()
        for f in (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? [] {
          try? FileManager.default.removeItem(at: f)
        }
        return nil
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func background(_ result: @escaping FlutterResult, _ job: @escaping () throws -> Any?) {
    worker.async {
      do {
        let value = try job()
        DispatchQueue.main.async { result(value) }
      } catch {
        DispatchQueue.main.async { result(FlutterError(code: "VAULT", message: String(describing: type(of: error)), details: nil)) }
      }
    }
  }

  private static func validName(_ name: String) -> Bool {
    !name.isEmpty && name.utf8.count <= 64 && name.utf8.allSatisfy { (97...122).contains($0) || (48...57).contains($0) }
  }

  private static func dir() throws -> URL {
    var url = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
      .appendingPathComponent("offline", isDirectory: true)
    if !FileManager.default.fileExists(atPath: url.path) {
      try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try url.setResourceValues(values)
    return url
  }

  /// The 256-bit key: read from the Keychain, or made once and stored there (this device only).
  private static func key() throws -> SymmetricKey {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "app.mali.vault",
      kSecAttrAccount as String: keyAccount,
    ]
    var item: CFTypeRef?
    let found = SecItemCopyMatching(query.merging([kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]) { $1 } as CFDictionary, &item)
    if found == errSecSuccess, let data = item as? Data, data.count == 32 { return SymmetricKey(data: data) }
    let fresh = SymmetricKey(size: .bits256)
    let bytes = fresh.withUnsafeBytes { Data($0) }
    SecItemDelete(query as CFDictionary)
    let added = SecItemAdd(query.merging([
      kSecValueData as String: bytes,
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
    ]) { $1 } as CFDictionary, nil)
    guard added == errSecSuccess else { throw VaultError.keychain }
    return fresh
  }

  private static func seal(name: String, plain: Data) throws -> Data {
    let box = try AES.GCM.seal(plain, using: key(), authenticating: Data(name.utf8))
    var out = Data([version])
    box.nonce.withUnsafeBytes { out.append(contentsOf: $0) }
    out.append(box.ciphertext)
    out.append(box.tag)
    return out
  }

  private static func open(name: String, sealed: Data) throws -> Data {
    guard sealed.count >= 1 + nonceBytes + tagBytes, sealed.first == version else { throw VaultError.badFile }
    let bytes = [UInt8](sealed)
    let nonce = try AES.GCM.Nonce(data: Data(bytes[1..<(1 + nonceBytes)]))
    let body = Data(bytes[(1 + nonceBytes)..<(bytes.count - tagBytes)])
    let tag = Data(bytes[(bytes.count - tagBytes)...])
    let box = try AES.GCM.SealedBox(nonce: nonce, ciphertext: body, tag: tag)
    return try AES.GCM.open(box, using: key(), authenticating: Data(name.utf8))
  }

  /// At most [keep] files: the least recently written go first.
  private static func prune(_ dir: URL, keep: Int) {
    let files = ((try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [])
    guard files.count > keep else { return }
    let dated = files.map { ($0, (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast) }
      .sorted { $0.1 < $1.1 }
    for (f, _) in dated.prefix(files.count - keep) { try? FileManager.default.removeItem(at: f) }
  }

  private enum VaultError: Error { case keychain, badFile }
}
