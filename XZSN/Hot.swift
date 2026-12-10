import Foundation

struct HotItem: Identifiable {
    let id = UUID()
    var title: String
    var hot: Int
    var url: String
    var source: String
    var label: String
    var cover: String

    var hotText: String { humanCount(hot) }
}

enum HotTab: String, CaseIterable, Identifiable {
    case all = "全部"
    case toutiao = "头条"
    case baidu = "百度"
    case weibo = "微博"
    case zhihu = "知乎"
    case bili = "B站"

    var id: String { rawValue }
}

private func walkDicts(_ obj: Any) -> [JSONDict] {
    var out: [JSONDict] = []
    if let d = obj as? JSONDict {
        out.append(d)
        for (_, v) in d { out.append(contentsOf: walkDicts(v)) }
    } else if let a = obj as? [Any] {
        for v in a { out.append(contentsOf: walkDicts(v)) }
    }
    return out
}

private func fetchToutiao() async -> [HotItem] {
    let url = "https://www.toutiao.com/hot-event/hot-board/?origin=toutiao_pc"
    guard let j = try? await httpJSON(url, referer: "https://www.toutiao.com/", timeout: 10),
          let d = j as? JSONDict else { return [] }
    var out: [HotItem] = []
    for it in d.dicts("data") {
        let title = it.str("Title").trimmingCharacters(in: .whitespacesAndNewlines)
        if title.isEmpty { continue }
        var cover = it.dict("Image").str("url")
        if cover.hasPrefix("//") { cover = "https:" + cover }
        out.append(HotItem(title: title,
                           hot: it.int("HotValue"),
                           url: it.str("Url"),
                           source: "头条",
                           label: it.str("Label"),
                           cover: cover))
    }
    return out
}

private func fetchBaidu() async -> [HotItem] {
    let url = "https://top.baidu.com/api/board?platform=wise&tab=realtime"
    guard let j = try? await httpJSON(url, referer: "https://top.baidu.com/", timeout: 10) else { return [] }
    var out: [HotItem] = []
    var seen = Set<String>()
    for d in walkDicts(j) {
        var word = d.str("word")
        if word.isEmpty { word = d.str("query") }
        word = word.trimmingCharacters(in: .whitespacesAndNewlines)
        if word.isEmpty { continue }
        let key = word.lowercased()
        if seen.contains(key) { continue }
        seen.insert(key)
        var link = d.str("url")
        if link.isEmpty { link = d.str("rawUrl") }
        if link.isEmpty { link = "https://www.baidu.com/s?wd=" + urlEnc(word) }
        var hot = 0
        for k in ["hotScore", "hotValue", "score"] where hot == 0 { hot = d.int(k) }
        out.append(HotItem(title: word, hot: hot, url: link, source: "百度", label: "", cover: ""))
    }
    return out
}

private func fetchWeibo() async -> [HotItem] {
    let url = "https://weibo.com/ajax/side/hotSearch"
    guard let j = try? await httpJSON(url, referer: "https://weibo.com/", timeout: 10),
          let d = j as? JSONDict else { return [] }
    var out: [HotItem] = []
    for it in d.dict("data").dicts("realtime") {
        let word = it.str("word").trimmingCharacters(in: .whitespacesAndNewlines)
        if word.isEmpty { continue }
        var hot = it.int("num")
        if hot == 0 { hot = it.int("raw_hot") }
        out.append(HotItem(title: word,
                           hot: hot,
                           url: "https://s.weibo.com/weibo?q=" + urlEnc("#\(word)#"),
                           source: "微博",
                           label: it.str("label_name"),
                           cover: ""))
    }
    return out
}

private func fetchZhihu() async -> [HotItem] {
    let url = "https://api.zhihu.com/topstory/hot-lists/total?limit=50&reverse_order=0"
    guard let j = try? await httpJSON(url, referer: "https://www.zhihu.com/", timeout: 10),
          let d = j as? JSONDict else { return [] }
    var out: [HotItem] = []
    for it in d.dicts("data") {
        let t = it.dict("target")
        let title = t.str("title").trimmingCharacters(in: .whitespacesAndNewlines)
        if title.isEmpty { continue }
        var hot = 0
        let det = t.str("detail_text")
        if let r = det.range(of: "万热度") {
            let head = det[det.startIndex..<r.lowerBound]
            let digits = head.filter { $0.isNumber || $0 == "," }.replacingOccurrences(of: ",", with: "")
            if let v = Int(digits) { hot = v * 10000 }
        }
        var link = t.str("url")
        if link.isEmpty { link = "https://www.zhihu.com/search?type=content&q=" + urlEnc(title) }
        out.append(HotItem(title: title, hot: hot, url: link, source: "知乎", label: "", cover: ""))
    }
    return out
}

private func fetchBiliHot() async -> [HotItem] {
    let url = "https://api.bilibili.com/x/web-interface/ranking/v2?rid=0&type=all"
    guard let j = try? await httpJSON(url, referer: "https://www.bilibili.com/v/popular/rank/all", timeout: 12),
          let d = j as? JSONDict, d.int("code") == 0 else { return [] }
    var out: [HotItem] = []
    for it in d.dict("data").dicts("list") {
        let bvid = it.str("bvid")
        let title = stripHTML(it.str("title"))
        if bvid.isEmpty || title.isEmpty { continue }
        var pic = it.str("pic")
        if pic.hasPrefix("//") { pic = "https:" + pic }
        out.append(HotItem(title: title,
                           hot: it.dict("stat").int("view"),
                           url: "https://www.bilibili.com/video/" + bvid,
                           source: "B站",
                           label: "",
                           cover: pic))
    }
    return out
}

func fetchHot(_ tab: HotTab) async -> (items: [HotItem], errors: [String]) {
    switch tab {
    case .toutiao:
        return (await fetchToutiao(), [])
    case .baidu:
        return (await fetchBaidu(), [])
    case .weibo:
        return (await fetchWeibo(), [])
    case .zhihu:
        return (await fetchZhihu(), [])
    case .bili:
        return (await fetchBiliHot(), [])
    case .all:
        var items: [HotItem] = []
        var errors: [String] = []
        async let tt = fetchToutiao()
        async let bi = fetchBiliHot()
        async let wb = fetchWeibo()
        async let zh = fetchZhihu()
        async let bd = fetchBaidu()
        let (a, b, c, d, e) = await (tt, bi, wb, zh, bd)
        if a.isEmpty { errors.append("头条没返回") } else { items.append(contentsOf: a.prefix(26)) }
        if b.isEmpty { errors.append("B站没返回") } else { items.append(contentsOf: b.prefix(14)) }
        if c.isEmpty { errors.append("微博没返回") } else { items.append(contentsOf: c.prefix(10)) }
        if d.isEmpty { errors.append("知乎没返回") } else { items.append(contentsOf: d.prefix(8)) }
        if e.isEmpty { errors.append("百度没返回") } else { items.append(contentsOf: e.prefix(8)) }
        return (items, errors)
    }
}
