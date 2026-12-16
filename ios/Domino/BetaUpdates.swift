import Foundation
import Combine

struct BetaVersion: Equatable {
  static let bundleID = "com.jsrd12.dominoscorekeeper"
  static let limit = 4096
  let version: String
  let build: Int
  let date: Date?
  private let components: [Int]

  init?(_ version: String, build: Int, buildDate: String? = nil) {
    let parts = version.split(separator: ".", omittingEmptySubsequences: false)
    guard (1...3).contains(parts.count), (1...999999999).contains(build),
      parts.allSatisfy({ (1...6).contains($0.count) && $0.utf8.allSatisfy { (48...57).contains($0) } })
    else { return nil }
    let numbers = parts.compactMap { Int($0) }
    guard numbers.first != 0 else { return nil }
    components = numbers + Array(repeating: 0, count: 3 - numbers.count)
    self.version = version
    self.build = build
    if let buildDate {
      let iso = ISO8601DateFormatter()
      guard let parsed = iso.date(from: buildDate), iso.string(from: parsed) == buildDate else { return nil }
      date = parsed
    } else {
      date = nil
    }
  }

  static func installed(in bundle: Bundle = .main) -> BetaVersion? {
    guard let version = bundle.infoDictionary?["CFBundleShortVersionString"] as? String,
      let raw = bundle.infoDictionary?["CFBundleVersion"] as? String, let build = Int(raw)
    else { return nil }
    let stamp = bundle.url(forResource: "BuildDate", withExtension: "txt")
      .flatMap { try? String(contentsOf: $0, encoding: .utf8) }?.trimmingCharacters(in: .whitespacesAndNewlines)
    return BetaVersion(version, build: build, buildDate: stamp) ?? BetaVersion(version, build: build)
  }

  var label: String {
    let format = DateFormatter()
    format.locale = Locale(identifier: "es_ES")
    format.calendar = Calendar(identifier: .gregorian)
    format.timeZone = TimeZone(secondsFromGMT: 0)
    format.dateFormat = "d MMM yyyy"
    return "\(version) (\(build)) · " + (date.map { format.string(from: $0) } ?? "Fecha no disponible")
  }

  func newer(than other: BetaVersion) -> Bool {
    components == other.components ? build > other.build : other.components.lexicographicallyPrecedes(components)
  }

  private struct Manifest: Decodable {
    let schema: Int
    let bundleId: String
    let version: String
    let build: Int
    let buildDate: String?
  }

  static func decode(_ data: Data) throws -> BetaVersion {
    guard data.count <= limit, let m = try? JSONDecoder().decode(Manifest.self, from: data),
      m.schema == 1, m.bundleId == bundleID,
      let beta = BetaVersion(m.version, build: m.build, buildDate: m.buildDate)
    else { throw URLError(.cannotParseResponse) }
    return beta
  }
}

private final class ManifestTransport: NSObject, URLSessionTaskDelegate {
  func urlSession(_ session: URLSession, task: URLSessionTask,
                  willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                  completionHandler: @escaping (URLRequest?) -> Void) {
    completionHandler(nil)
  }

  static func fetch() async throws -> Data {
    let url = URL(string: "https://raw.githubusercontent.com/jsrd12-apm/domino-scorekeeper/domino-testflight-updates/domino-ios.json")!
    let config = URLSessionConfiguration.ephemeral
    config.urlCache = nil
    config.httpCookieStorage = nil
    config.urlCredentialStorage = nil
    config.requestCachePolicy = .reloadIgnoringLocalCacheData
    config.timeoutIntervalForRequest = 6
    config.timeoutIntervalForResource = 10
    let session = URLSession(configuration: config, delegate: ManifestTransport(), delegateQueue: nil)
    defer { session.invalidateAndCancel() }
    var request = URLRequest(url: url)
    request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
    request.setValue("Domino", forHTTPHeaderField: "User-Agent")
    let (bytes, response) = try await session.bytes(for: request)
    guard response.url == url, response.url?.scheme == "https",
      (response as? HTTPURLResponse)?.statusCode == 200,
      response.expectedContentLength <= BetaVersion.limit else { throw URLError(.badServerResponse) }
    var data = Data()
    for try await byte in bytes {
      guard data.count < BetaVersion.limit else { throw URLError(.dataLengthExceedsMaximum) }
      data.append(byte)
    }
    return data
  }
}

@MainActor final class BetaUpdates: ObservableObject {
  enum Status: Equatable {
    case idle, checking, current, newer, unavailable
  }
  let installed: BetaVersion?
  @Published private(set) var latest: BetaVersion?
  @Published private(set) var status = Status.idle
  private let defaults: UserDefaults
  private let fetch: () async throws -> Data
  private let lastAttempt = "beta.lastAttempt"
  private let cached = "beta.manifest"

  init(installed: BetaVersion? = .installed(), defaults: UserDefaults = .standard,
       fetch: @escaping () async throws -> Data = ManifestTransport.fetch) {
    self.installed = installed
    self.defaults = defaults
    self.fetch = fetch
    if let data = defaults.data(forKey: cached), let beta = try? BetaVersion.decode(data), let installed {
      latest = beta
      status = beta.newer(than: installed) ? .newer : .current
    } else if defaults.object(forKey: lastAttempt) != nil {
      status = .unavailable
    }
  }

  func check(manual: Bool = false, now: Date = Date()) async {
    guard status != .checking else { return }
    if !manual, let last = defaults.object(forKey: lastAttempt) as? Date,
       now.timeIntervalSince(last) < 8 * 3600 { return }
    guard let installed else { status = .unavailable; return }
    defaults.set(now, forKey: lastAttempt)
    status = .checking
    do {
      let data = try await fetch()
      let beta = try BetaVersion.decode(data)
      defaults.set(data, forKey: cached)
      latest = beta
      status = beta.newer(than: installed) ? .newer : .current
    } catch {
      defaults.removeObject(forKey: cached)
      latest = nil
      status = .unavailable
    }
  }
}
