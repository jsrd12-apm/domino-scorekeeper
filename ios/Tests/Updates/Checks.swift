import Foundation

@main struct Checks {
  @MainActor static func main() async throws {
    let suite = "beta-tests-" + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(suite + ".bundle")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let info = ["CFBundleShortVersionString": "1.10", "CFBundleVersion": "12"]
    try PropertyListEncoder().encode(info).write(to: root.appendingPathComponent("Info.plist"))
    let file = root.appendingPathComponent("BuildDate.txt")
    try Data("2026-12-16T00:00:01Z\n".utf8).write(to: file)
    let bundle = Bundle(url: root)!
    precondition(BetaVersion.installed(in: bundle)?.label == "1.10 (12) · 16 dic 2026")
    try FileManager.default.removeItem(at: file)
    precondition(BetaVersion.installed(in: bundle)?.label == "1.10 (12) · Fecha no disponible")

    let installed = BetaVersion("1.9", build: 7)!
    let json = #"{"schema":1,"bundleId":"com.jsrd12.dominoscorekeeper","version":"1.9","build":7}"#
    let older = Data(json.replacingOccurrences(of: ":7", with: ":6").utf8)
    let newer = Data(json.replacingOccurrences(of: ":7", with: ":10").utf8)
    let dated = Data((json.dropLast() + #","buildDate":"2026-12-16T00:00:01Z"}"#).utf8)
    let published = try BetaVersion.decode(dated)
    precondition(published.label == "1.9 (7) · 16 dic 2026", published.label)
    precondition(installed.label == "1.9 (7) · Fecha no disponible")
    precondition(BetaVersion("1.10", build: 1)!.newer(than: installed))
    precondition(!BetaVersion("1.8", build: 99)!.newer(than: installed))
    precondition(!BetaVersion("1.9.0", build: 7)!.newer(than: installed))
    precondition(BetaVersion("1.9.1", build: 1)!.newer(than: installed))

    var calls = 0
    var result: Result<Data, URLError> = .success(newer)
    let fetch = { () async throws -> Data in
      calls += 1
      return try result.get()
    }
    let model = BetaUpdates(installed: installed, defaults: defaults, fetch: fetch)
    let start = Date(timeIntervalSince1970: 100000)
    await model.check(now: start)
    precondition(model.status == .newer && calls == 1)
    let restored = BetaUpdates(installed: installed, defaults: defaults, fetch: fetch)
    await restored.check(now: start + 28799)
    precondition(restored.status == .newer && calls == 1)
    result = .success(Data(json.utf8))
    await restored.check(now: start + 28800)
    precondition(restored.status == .current && calls == 2)
    result = .success(older)
    await restored.check(manual: true, now: start + 28801)
    precondition(restored.status == .current && restored.latest?.build == 6 && calls == 3)
    result = .failure(URLError(.timedOut))
    await restored.check(manual: true, now: start + 28802)
    await restored.check(now: start + 28803)
    precondition(restored.status == .unavailable && restored.latest == nil && calls == 4)

    let invalid = ["{", String(repeating: " ", count: 4096) + json,
      json.replacingOccurrences(of: ":1,", with: ":2,"),
      json.replacingOccurrences(of: "jsrd12", with: "wrong"),
      json.replacingOccurrences(of: ":7", with: ":0"),
      json.replacingOccurrences(of: ":7", with: ":true"),
      json.replacingOccurrences(of: ":7", with: ":1000000000"),
      String(decoding: dated, as: UTF8.self).replacingOccurrences(of: "12-16", with: "02-30")
    ] + ["1..2", "1.2.3.4", "-1", "1a", "1.", "9999999"].map {
      json.replacingOccurrences(of: "1.9", with: $0)
    }
    for input in invalid {
      result = .success(Data(input.utf8))
      await restored.check(manual: true, now: start)
      precondition(restored.status == .unavailable && restored.latest == nil, input)
    }
    print("Passed date, version ordering, refresh, relaunch, timeout and \(invalid.count) invalid manifests")
  }
}
