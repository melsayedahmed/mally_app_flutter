import Flutter
import PhotosUI
import QuickLook
import UIKit
import UniformTypeIdentifiers

/// The iPhone side of the app's `mally/files` channel — the same methods and answers as Android's
/// MainActivity, with the iPhone's own screens:
///
///  - stash            keeps a file the server generated in Caches/exports (the 8 newest only)
///  - share            the share sheet (WhatsApp, Mail, Files…)
///  - open             Quick Look, inside the app (PDF, Excel, CSV, images); false if it cannot show it
///  - saveToDownloads  a copy in the app's Documents, shown in Files › On My iPhone › مالي
///  - pick             a photo (Photos picker, no permission needed) or a document (Files), as bytes;
///                     images scaled down to JPEG when asked (avatars, proofs)
///  - openUrl          the phone's own app for a link; false when none
///  - shareText        the share sheet with text
///
/// Always on the user's tap; nothing runs in the background. Nothing here needs an entitlement or a
/// paid Apple account (works when signed with a free Apple ID).
public class MallyFilesPlugin: NSObject, FlutterPlugin {
  static let keep = 8

  /// The picker waiting for the user's choice (one at a time).
  private var pending: FlutterResult?
  private var pendingTypes: [String] = []
  private var pendingImage: (maxSide: Int, maxBytes: Int)?
  /// The file Quick Look is showing.
  private var previewing: URL?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "mally/files", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(MallyFilesPlugin(), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let a = call.arguments as? [String: Any] ?? [:]
    do {
      switch call.method {
      case "stash":
        guard let name = a["name"] as? String, let bytes = a["bytes"] as? FlutterStandardTypedData else { throw FilesError.arguments }
        result(try Self.stash(name: name, data: bytes.data))
      case "share":
        present(activity: [try Self.exported(a["name"])], result: result)
      case "open":
        open(try Self.exported(a["name"]), result: result)
      case "saveToDownloads":
        result(try Self.save(try Self.exported(a["name"])))
      case "pick":
        pick(types: a["types"] as? [String] ?? ["*/*"], maxSide: a["maxSide"] as? Int, maxBytes: a["maxBytes"] as? Int, result: result)
      case "openUrl":
        guard let text = a["url"] as? String, let url = URL(string: text), url.scheme != nil else {
          result(false)
          return
        }
        UIApplication.shared.open(url, options: [:]) { opened in result(opened) }
      case "shareText":
        present(activity: [a["text"] as? String ?? ""], result: result)

      // For the device tests (integration_test/ios_files_test.dart); harmless in a release build.
      case "testPaths":
        result(["exports": try Self.exportsDir().path, "saved": try Self.savedDir().path])
      case "testShrink":
        guard let bytes = a["bytes"] as? FlutterStandardTypedData, let side = a["maxSide"] as? Int, let max = a["maxBytes"] as? Int else { throw FilesError.arguments }
        result(FlutterStandardTypedData(bytes: try Self.shrink(bytes.data, maxSide: side, maxBytes: max)))
      case "testContentTypes":
        result(Self.contentTypes(a["types"] as? [String] ?? []).map(\.identifier))
      case "testPresented":
        result(Self.top().map { String(describing: type(of: $0)) })
      case "testDismiss":
        // Closes whatever is shown; a picker left open answers "cancelled".
        guard let root = Self.root(), root.presentedViewController != nil else {
          finish(nil)
          result(nil)
          return
        }
        root.dismiss(animated: false) {
          self.finish(nil)
          result(nil)
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    } catch {
      result(FlutterError(code: "FILES", message: (error as? FilesError)?.message ?? error.localizedDescription, details: nil))
    }
  }

  // MARK: Files the server generated

  static func exportsDir() throws -> URL {
    let dir = try FileManager.default.url(for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
      .appendingPathComponent("exports", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
  }

  /// Documents: what Files shows under On My iPhone › مالي (UIFileSharingEnabled). Nothing else of the
  /// app is kept there (the offline copy is in Application Support, sealed).
  static func savedDir() throws -> URL {
    try FileManager.default.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
  }

  /// A file name only: no folders, nothing outside exports/.
  static func safeName(_ name: String) -> String {
    let last = name.split(whereSeparator: { $0 == "/" || $0 == "\\" }).last.map(String.init) ?? ""
    let trimmed = last.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty || trimmed == "." || trimmed == ".." ? "mally-export" : trimmed
  }

  static func stash(name: String, data: Data) throws -> String {
    let dir = try exportsDir()
    let safe = safeName(name)
    // Only the latest files: the folder never grows.
    let old = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
    let newestFirst = old.sorted { modified($0) > modified($1) }
    for f in newestFirst.dropFirst(keep) { try? FileManager.default.removeItem(at: f) }
    try data.write(to: dir.appendingPathComponent(safe), options: .atomic)
    return safe
  }

  private static func modified(_ url: URL) -> Date {
    (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
  }

  static func exported(_ name: Any?) throws -> URL {
    guard let name = name as? String else { throw FilesError.arguments }
    let url = try exportsDir().appendingPathComponent(safeName(name))
    guard FileManager.default.fileExists(atPath: url.path) else { throw FilesError.missing }
    return url
  }

  /// A copy in Files › On My iPhone › مالي (a file of the same name is replaced). Returns where.
  static func save(_ source: URL) throws -> String {
    let target = try savedDir().appendingPathComponent(source.lastPathComponent)
    if FileManager.default.fileExists(atPath: target.path) { try FileManager.default.removeItem(at: target) }
    try FileManager.default.copyItem(at: source, to: target)
    let app = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Mally"
    return "Files/\(app)/\(source.lastPathComponent)"
  }

  // MARK: Screens

  static func root() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let windows = scenes.flatMap(\.windows)
    return (windows.first(where: \.isKeyWindow) ?? windows.first)?.rootViewController
  }

  static func top() -> UIViewController? {
    var vc = root()
    while let next = vc?.presentedViewController, !next.isBeingDismissed { vc = next }
    return vc
  }

  /// On an iPad a sheet needs an anchor: the bottom middle of the screen, no arrow.
  private static func anchor(_ vc: UIViewController, in host: UIViewController) {
    guard let pop = vc.popoverPresentationController else { return }
    pop.sourceView = host.view
    pop.sourceRect = CGRect(x: host.view.bounds.midX, y: host.view.bounds.maxY - 80, width: 1, height: 1)
    pop.permittedArrowDirections = []
  }

  private func present(activity items: [Any], result: @escaping FlutterResult) {
    guard let host = Self.top() else {
      result(FlutterError(code: "FILES", message: FilesError.noScreen.message, details: nil))
      return
    }
    let sheet = UIActivityViewController(activityItems: items, applicationActivities: nil)
    Self.anchor(sheet, in: host)
    host.present(sheet, animated: true)
    result(true)
  }

  private func open(_ url: URL, result: @escaping FlutterResult) {
    guard QLPreviewController.canPreview(url as NSURL), let host = Self.top() else {
      result(false) // Nothing on the phone shows this kind of file: the app offers share / save instead.
      return
    }
    previewing = url
    let preview = QLPreviewController()
    preview.dataSource = self
    host.present(preview, animated: true)
    result(true)
  }

  // MARK: Picking

  private func pick(types: [String], maxSide: Int?, maxBytes: Int?, result: @escaping FlutterResult) {
    if pending != nil {
      result(FlutterError(code: "FILES", message: "busy", details: nil))
      return
    }
    guard let host = Self.top() else {
      result(FlutterError(code: "FILES", message: FilesError.noScreen.message, details: nil))
      return
    }
    pending = result
    pendingTypes = types
    pendingImage = maxSide != nil && maxBytes != nil ? (maxSide!, maxBytes!) : nil
    let images = types.filter { $0.hasPrefix("image/") }
    if !images.isEmpty && images.count == types.count {
      presentPhotos(host)
    } else if !images.isEmpty {
      // A photo or a document (a payment proof, an asset's papers): the iPhone keeps them in two places.
      let arabic = Locale.preferredLanguages.first?.hasPrefix("ar") ?? false
      let sheet = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)
      sheet.addAction(UIAlertAction(title: arabic ? "الصور" : "Photos", style: .default) { _ in self.presentPhotos(host) })
      sheet.addAction(UIAlertAction(title: arabic ? "الملفات" : "Files", style: .default) { _ in self.presentDocuments(types, host) })
      sheet.addAction(UIAlertAction(title: arabic ? "إلغاء" : "Cancel", style: .cancel) { _ in self.finish(nil) })
      Self.anchor(sheet, in: host)
      host.present(sheet, animated: true)
    } else {
      presentDocuments(types, host)
    }
  }

  private func presentPhotos(_ host: UIViewController) {
    var config = PHPickerConfiguration() // Without a photo library: no permission prompt, no access beyond the one photo.
    config.filter = .images
    config.selectionLimit = 1
    let picker = PHPickerViewController(configuration: config)
    picker.delegate = self
    picker.presentationController?.delegate = self
    host.present(picker, animated: true)
  }

  private func presentDocuments(_ types: [String], _ host: UIViewController) {
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: Self.contentTypes(types), asCopy: true)
    picker.delegate = self
    picker.allowsMultipleSelection = false
    host.present(picker, animated: true)
  }

  /// The app's MIME types as the iPhone's content types ("*/*" → any file, octet-stream → any data).
  static func contentTypes(_ mimes: [String]) -> [UTType] {
    var out: [UTType] = []
    for mime in mimes {
      let type: UTType?
      switch mime.lowercased() {
      case "*/*": type = .item
      case "application/octet-stream": type = .data
      case "text/csv", "text/comma-separated-values": type = .commaSeparatedText
      case "image/*": type = .image
      default: type = UTType(mimeType: mime)
      }
      if let type, !out.contains(type) { out.append(type) }
    }
    return out.isEmpty ? [.item] : out
  }

  /// The chosen file to the app: as it is, or an image as JPEG (scaled down when asked, and always when
  /// its own format is not one the app asked for — an iPhone photo is usually HEIC).
  private func deliver(data: Data, name: String, type: UTType?) {
    let mime = type?.preferredMIMEType ?? "application/octet-stream"
    do {
      let isImage = type?.conforms(to: .image) ?? false
      if isImage, let image = pendingImage {
        finish(Self.picked(name: Self.stem(name) + ".jpg", mime: "image/jpeg", data: try Self.shrink(data, maxSide: image.maxSide, maxBytes: image.maxBytes)))
      } else if isImage, !pendingTypes.contains(mime), !pendingTypes.contains("image/*"), !pendingTypes.contains("*/*") {
        finish(Self.picked(name: Self.stem(name) + ".jpg", mime: "image/jpeg", data: try Self.shrink(data, maxSide: 100_000, maxBytes: Int.max)))
      } else {
        finish(Self.picked(name: name, mime: mime, data: data))
      }
    } catch {
      fail((error as? FilesError)?.message ?? error.localizedDescription)
    }
  }

  private static func picked(name: String, mime: String, data: Data) -> [String: Any] {
    ["name": name, "mime": mime, "bytes": FlutterStandardTypedData(bytes: data)]
  }

  private static func stem(_ name: String) -> String {
    let base = (name as NSString).deletingPathExtension
    return base.isEmpty ? "photo" : base
  }

  /// The image at most [maxSide] px on its longer side (the right way up), as JPEG of at most
  /// [maxBytes] (lower quality until it fits, not below 40%). Transparent parts become white.
  static func shrink(_ data: Data, maxSide: Int, maxBytes: Int) throws -> Data {
    guard let image = UIImage(data: data) else { throw FilesError.notImage }
    let width = image.size.width * image.scale
    let height = image.size.height * image.scale
    let scale = min(1, CGFloat(maxSide) / max(width, height))
    let size = CGSize(width: max(1, (width * scale).rounded(.down)), height: max(1, (height * scale).rounded(.down)))
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    let drawn = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
      UIColor.white.setFill()
      ctx.fill(CGRect(origin: .zero, size: size))
      image.draw(in: CGRect(origin: .zero, size: size))
    }
    var quality: CGFloat = 0.9
    while true {
      guard let jpeg = drawn.jpegData(compressionQuality: quality) else { throw FilesError.notImage }
      if jpeg.count <= maxBytes || quality <= 0.41 { return jpeg }
      quality -= 0.1
    }
  }

  private func finish(_ value: Any?) {
    DispatchQueue.main.async {
      let result = self.pending
      self.pending = nil
      self.pendingImage = nil
      self.pendingTypes = []
      result?(value)
    }
  }

  private func fail(_ message: String) {
    DispatchQueue.main.async {
      let result = self.pending
      self.pending = nil
      self.pendingImage = nil
      self.pendingTypes = []
      result?(FlutterError(code: "FILES", message: message, details: nil))
    }
  }
}

// MARK: - Picker answers

extension MallyFilesPlugin: PHPickerViewControllerDelegate, UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate {
  public func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    guard let provider = results.first?.itemProvider else {
      finish(nil)
      return
    }
    let type = provider.registeredTypeIdentifiers.compactMap { UTType($0) }.first { $0.conforms(to: .image) } ?? .image
    let name = (provider.suggestedName ?? "photo") + "." + (type.preferredFilenameExtension ?? "jpg")
    provider.loadDataRepresentation(forTypeIdentifier: type.identifier) { data, _ in
      guard let data else {
        self.fail(FilesError.unreadable.message)
        return
      }
      self.deliver(data: data, name: name, type: type)
    }
  }

  public func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let url = urls.first else {
      finish(nil)
      return
    }
    let scoped = url.startAccessingSecurityScopedResource()
    defer {
      if scoped { url.stopAccessingSecurityScopedResource() }
      try? FileManager.default.removeItem(at: url) // The copy the picker made for the app (asCopy).
    }
    guard let data = try? Data(contentsOf: url) else {
      fail(FilesError.unreadable.message)
      return
    }
    deliver(data: data, name: url.lastPathComponent, type: UTType(filenameExtension: url.pathExtension))
  }

  public func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    finish(nil)
  }

  /// The photo picker swiped away.
  public func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    finish(nil)
  }
}

extension MallyFilesPlugin: QLPreviewControllerDataSource {
  public func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
    previewing == nil ? 0 : 1
  }

  public func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
    (previewing ?? URL(fileURLWithPath: "/")) as NSURL
  }
}

enum FilesError: Error {
  case arguments, missing, notImage, unreadable, noScreen

  var message: String {
    switch self {
    case .arguments: return "bad arguments"
    case .missing: return "الملف لم يعد موجوداً على الموبايل — جهّزه من جديد"
    case .notImage: return "تعذرت قراءة الصورة"
    case .unreadable: return "تعذرت قراءة الملف"
    case .noScreen: return "تعذر فتح الشاشة"
    }
  }
}
