import Foundation

let APP_UA = "Mozilla/5.0 (iPhone; CPU iPhone OS 16_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.0 Mobile/15E148 Safari/604.1"

enum NetError: LocalizedError {
    case badURL
    case http(Int)
    case empty

    var errorDescription: String? {
        switch self {
        case .badURL: return "地址不对"
        case .http(let c): return "网络返回 \(c)"
        case .empty: return "没有拿到数据"
        }
    }
}

func urlEnc(_ s: String) -> String {
    var cs = CharacterSet.urlQueryAllowed
    cs.remove(charactersIn: "&=+?#%")
    return s.addingPercentEncoding(withAllowedCharacters: cs) ?? s
}

func originOf(_ u: String) -> String? {
    guard let c = URLComponents(string: u), let scheme = c.scheme, let host = c.host else { return nil }
    return scheme + "://" + host + "/"
}

func httpData(_ urlString: String, referer: String? = nil, timeout: TimeInterval = 12) async throws -> Data {
    guard let u = URL(string: urlString) else { throw NetError.badURL }
    var req = URLRequest(url: u)
    req.timeoutInterval = timeout
    req.setValue(APP_UA, forHTTPHeaderField: "User-Agent")
    req.setValue("zh-CN,zh;q=0.9", forHTTPHeaderField: "Accept-Language")
    if let r = referer { req.setValue(r, forHTTPHeaderField: "Referer") }
    let (data, resp) = try await URLSession.shared.data(for: req)
    if let h = resp as? HTTPURLResponse, h.statusCode >= 400 { throw NetError.http(h.statusCode) }
    if data.isEmpty { throw NetError.empty }
    return data
}

func httpText(_ urlString: String, referer: String? = nil, timeout: TimeInterval = 12) async throws -> String {
    let d = try await httpData(urlString, referer: referer, timeout: timeout)
    if let s = String(data: d, encoding: .utf8) { return s }
    if let s = String(data: d, encoding: .isoLatin1) { return s }
    return ""
}

func httpJSON(_ urlString: String, referer: String? = nil, timeout: TimeInterval = 12) async throws -> Any {
    let d = try await httpData(urlString, referer: referer, timeout: timeout)
    if let o = try? JSONSerialization.jsonObject(with: d, options: [.fragmentsAllowed]) {
        return o
    }
    let gb = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
    if let s = String(data: d, encoding: String.Encoding(rawValue: gb)),
       let utf8 = s.data(using: .utf8),
       let o = try? JSONSerialization.jsonObject(with: utf8, options: [.fragmentsAllowed]) {
        return o
    }
    throw NetError.empty
}

typealias JSONDict = [String: Any]

extension Dictionary where Key == String, Value == Any {
    func str(_ k: String) -> String {
        if let v = self[k] as? String { return v }
        if let v = self[k] as? NSNumber { return v.stringValue }
        return ""
    }

    func int(_ k: String) -> Int {
        if let v = self[k] as? Int { return v }
        if let v = self[k] as? NSNumber { return v.intValue }
        if let v = self[k] as? Double { return Int(v) }
        if let v = self[k] as? String, let n = Int(v.trimmingCharacters(in: .whitespaces)) { return n }
        return 0
    }

    func dbl(_ k: String) -> Double {
        if let v = self[k] as? Double { return v }
        if let v = self[k] as? NSNumber { return v.doubleValue }
        if let v = self[k] as? String, let d = Double(v) { return d }
        return 0
    }

    func arr(_ k: String) -> [Any] {
        (self[k] as? [Any]) ?? []
    }

    func dict(_ k: String) -> JSONDict {
        (self[k] as? JSONDict) ?? [:]
    }

    func dicts(_ k: String) -> [JSONDict] {
        arr(k).compactMap { $0 as? JSONDict }
    }
}

extension Array where Element == Any {
    var dictList: [JSONDict] { compactMap { $0 as? JSONDict } }
}

func stripHTML(_ s: String) -> String {
    var t = s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
    let map = ["&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&#39;": "'", "&nbsp;": " ", "&ldquo;": "“", "&rdquo;": "”"]
    for (k, v) in map { t = t.replacingOccurrences(of: k, with: v) }
    return t.trimmingCharacters(in: .whitespacesAndNewlines)
}

func humanCount(_ n: Int) -> String {
    if n <= 0 { return "" }
    if n >= 100_000_000 { return String(format: "%.1f亿", Double(n) / 100_000_000) }
    if n >= 10_000 { return String(format: "%.1f万", Double(n) / 10_000) }
    return "\(n)"
}
