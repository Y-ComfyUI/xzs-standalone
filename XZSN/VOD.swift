import Foundation

struct VodSite: Hashable {
    let key: String
    let name: String
    let api: String
    var alt: [String] = []
    var apis: [String] { [api] + alt }
}

enum Sites {
    static let all: [VodSite] = [
        VodSite(key: "maoyan", name: "猫眼资源", api: "https://api.maoyanapi.top/api.php/provide/vod"),
        VodSite(key: "qlys", name: "麒麟资源", api: "https://www.qlys.cc/api.php/provide/vod"),
        VodSite(key: "zuid", name: "最大资源", api: "https://api.zuidapi.com/api.php/provide/vod",
                alt: ["http://zuidazy.me/api.php/provide/vod"]),
        VodSite(key: "hongniu", name: "红牛资源", api: "https://www.hongniuzy2.com/api.php/provide/vod"),
        VodSite(key: "s360", name: "360资源", api: "https://360zyzz.com/api.php/provide/vod",
                alt: ["https://360zy.com/api.php/provide/vod"]),
        VodSite(key: "ffzy", name: "非凡资源", api: "https://api.ffzyapi.com/api.php/provide/vod",
                alt: ["https://ffzy5.tv/api.php/provide/vod"]),
        VodSite(key: "huya", name: "虎牙资源", api: "https://www.huyaapi.com/api.php/provide/vod"),
        VodSite(key: "uku", name: "U酷资源", api: "https://api.ukuapi88.com/api.php/provide/vod"),
        VodSite(key: "jisu", name: "极速资源", api: "https://jszyapi.com/api.php/provide/vod"),
        VodSite(key: "bfzy", name: "暴风资源", api: "https://bfzy2.tv/api.php/provide/vod"),
        VodSite(key: "wujin", name: "无尽资源", api: "https://api.wujinapi.me/api.php/provide/vod"),
        VodSite(key: "mdzy", name: "魔都资源", api: "https://www.mdzyapi.com/api.php/provide/vod"),
        VodSite(key: "iqiyi", name: "爱奇艺资源", api: "https://www.iqiyizyapi.com/api.php/provide/vod"),
        VodSite(key: "hhzy", name: "豪华资源", api: "https://hhzyapi.com/api.php/provide/vod"),
        VodSite(key: "maotai", name: "茅台资源", api: "https://caiji.maotaizy.cc/api.php/provide/vod"),
        VodSite(key: "gs", name: "光速资源", api: "https://api.guangsuapi.com/api.php/provide/vod")
    ]

    static let kinds: [(key: String, name: String)] = [
        ("movie", "电影"), ("tv", "剧集"), ("show", "综艺"), ("anime", "动漫")
    ]

    static let kindWords: [String: [String]] = [
        "movie": ["电影", "动作片", "剧情片", "喜剧片", "科幻片", "爱情片", "悬疑片", "战争片"],
        "tv": ["连续剧", "国产剧", "大陆剧", "港台剧", "日韩剧", "欧美剧", "海外剧"],
        "show": ["综艺", "大陆综艺", "港台综艺", "日韩综艺", "欧美综艺"],
        "anime": ["动漫", "国产动漫", "日韩动漫", "欧美动漫", "动画片"]
    ]

    static func site(_ key: String) -> VodSite? { all.first { $0.key == key } }
}

struct VodPick: Hashable {
    let site: String
    let siteName: String
    let vid: String
    var score: String
}

struct VodCard: Identifiable {
    var name: String
    var year: String
    var type: String
    var remarks: String
    var pic: String
    var updated: String
    var picks: [VodPick]

    var id: String { name + "|" + year }
    var badge: String { remarks.isEmpty ? type : remarks }
    var sub: String {
        [year, type].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

struct VodEpisode: Identifiable {
    let id = UUID()
    let name: String
    let url: String
    var kind: String {
        let u = url.lowercased()
        if u.contains(".m3u8") { return "hls" }
        if u.contains(".mp4") || u.contains(".m4v") { return "mp4" }
        return "other"
    }
    var playable: Bool { kind != "other" }
}

struct VodLine: Identifiable {
    let id = UUID()
    let from: String
    let episodes: [VodEpisode]
}

struct VodDetail {
    var name = ""
    var year = ""
    var area = ""
    var type = ""
    var remarks = ""
    var score = ""
    var pic = ""
    var director = ""
    var actors = ""
    var brief = ""
    var updated = ""
    var lines: [VodLine] = []
}

// MARK: - 聚合

private func normName(_ s: String) -> String {
    let junk = CharacterSet(charactersIn: " 　·:：,，.。—-_.()（）[]【】、/\\")
    let cleaned = s.unicodeScalars.filter { !junk.contains($0) }.map { Character($0) }
    return String(cleaned).lowercased()
}

private func normYear(_ s: String) -> String {
    let digits = s.filter { $0.isNumber }
    if digits.count >= 4 { return String(digits.prefix(4)) }
    return s.trimmingCharacters(in: .whitespaces)
}

private func cardFromRaw(_ v: JSONDict, site: VodSite) -> VodCard? {
    let name = v.str("vod_name").trimmingCharacters(in: .whitespacesAndNewlines)
    if name.isEmpty { return nil }
    let vid = v.str("vod_id")
    var pic = v.str("vod_pic").trimmingCharacters(in: .whitespacesAndNewlines)
    if pic.hasPrefix("//") { pic = "https:" + pic }
    return VodCard(name: name,
                   year: v.str("vod_year"),
                   type: v.str("type_name"),
                   remarks: v.str("vod_remarks"),
                   pic: pic,
                   updated: v.str("vod_time"),
                   picks: [VodPick(site: site.key, siteName: site.name, vid: vid, score: v.str("vod_score"))])
}

private func fetchSiteRows(_ site: VodSite, query: String) async -> [VodCard] {
    for base in site.apis {
        let full = base + "?" + query
        guard URL(string: full) != nil else { continue }
        do {
            let json = try await httpJSON(full, referer: originOf(base), timeout: 7)
            guard let dict = json as? JSONDict else { continue }
            let rows = dict.dicts("list")
            if rows.isEmpty {
                return []
            }
            return rows.prefix(24).compactMap { cardFromRaw($0, site: site) }
        } catch {
            continue
        }
    }
    return []
}

func vodGroup(_ rows: [VodCard]) -> [VodCard] {
    var index: [String: Int] = [:]
    var out: [VodCard] = []
    for r in rows {
        let key = normName(r.name) + "|" + normYear(r.year)
        if let i = index[key] {
            out[i].picks.append(contentsOf: r.picks)
            if out[i].pic.isEmpty { out[i].pic = r.pic }
            if out[i].remarks.isEmpty { out[i].remarks = r.remarks }
            if out[i].type.isEmpty { out[i].type = r.type }
        } else {
            index[key] = out.count
            out.append(r)
        }
    }
    return out
}

private func gather(_ query: String, limit: Int = 16) async -> [VodCard] {
    let use = Array(Sites.all.prefix(limit))
    var rows: [VodCard] = []
    await withTaskGroup(of: [VodCard].self) { group in
        for s in use {
            group.addTask { await fetchSiteRows(s, query: query) }
        }
        for await r in group { rows.append(contentsOf: r) }
    }
    return vodGroup(rows)
}

func vodSearch(_ keyword: String) async -> [VodCard] {
    let kw = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !kw.isEmpty else { return [] }
    var cards = await gather("ac=detail&wd=" + urlEnc(kw) + "&pg=1")
    cards.sort { a, b in
        if (a.name == kw) != (b.name == kw) { return a.name == kw }
        return a.picks.count > b.picks.count
    }
    return cards
}

func vodLatest() async -> [VodCard] {
    var cards = await gather("ac=detail&pg=1")
    cards.sort { $0.updated > $1.updated }
    return cards
}

func vodCat(_ kind: String) async -> [VodCard] {
    let words = Sites.kindWords[kind] ?? []
    guard !words.isEmpty else { return [] }
    var rows: [VodCard] = []
    await withTaskGroup(of: [VodCard].self) { group in
        for s in Sites.all {
            group.addTask { await fetchCatSite(s, kind: kind, words: words) }
        }
        for await r in group { rows.append(contentsOf: r) }
    }
    var cards = vodGroup(rows)
    cards.sort { $0.updated > $1.updated }
    return cards
}

private func fetchCatSite(_ site: VodSite, kind: String, words: [String]) async -> [VodCard] {
    for base in site.apis {
        guard let classJSON = try? await httpJSON(base + "?ac=list", referer: originOf(base), timeout: 6),
              let cdict = classJSON as? JSONDict else { continue }
        let classes = cdict.dicts("class")
        if classes.isEmpty { continue }
        var order: [String] = []
        for w in words {
            for c in classes {
                let cid = c.str("type_id")
                if c.str("type_name") == w && !order.contains(cid) { order.append(cid) }
            }
        }
        for w in words where order.count < 3 {
            for c in classes {
                let cid = c.str("type_id")
                if c.str("type_name").contains(w) && !order.contains(cid) && order.count < 3 { order.append(cid) }
            }
        }
        for tid in order.prefix(3) {
            let u = base + "?ac=detail&t=" + urlEnc(tid) + "&pg=1"
            guard let j = try? await httpJSON(u, referer: originOf(base), timeout: 7),
                  let d = j as? JSONDict else { continue }
            let list = d.dicts("list")
            if list.isEmpty { continue }
            return list.prefix(24).compactMap { cardFromRaw($0, site: site) }
        }
    }
    return []
}

func vodDetail(site key: String, vid: String) async -> VodDetail? {
    guard let site = Sites.site(key), !vid.isEmpty else { return nil }
    for base in site.apis {
        let u = base + "?ac=detail&ids=" + urlEnc(vid)
        do {
            let j = try await httpJSON(u, referer: originOf(base), timeout: 10)
            guard let d = j as? JSONDict, let first = d.dicts("list").first else { continue }
            return parseDetail(first)
        } catch {
            continue
        }
    }
    return nil
}

private func parseDetail(_ d: JSONDict) -> VodDetail {
    var out = VodDetail()
    out.name = d.str("vod_name")
    out.year = d.str("vod_year")
    out.area = d.str("vod_area")
    out.type = d.str("type_name")
    out.remarks = d.str("vod_remarks")
    out.score = d.str("vod_score")
    out.director = d.str("vod_director")
    out.actors = d.str("vod_actor")
    out.updated = d.str("vod_time")
    out.brief = String(stripHTML(d.str("vod_content")).prefix(400))

    var pic = d.str("vod_pic").trimmingCharacters(in: .whitespacesAndNewlines)
    if pic.hasPrefix("//") { pic = "https:" + pic }
    out.pic = pic

    let froms = d.str("vod_play_from").components(separatedBy: "$$$")
    let blobs = d.str("vod_play_url").components(separatedBy: "$$$")
    var lines: [VodLine] = []
    for (i, blob) in blobs.enumerated() {
        let label: String
        if i < froms.count && !froms[i].isEmpty { label = froms[i] } else { label = "线路\(i + 1)" }
        var eps: [VodEpisode] = []
        for part in blob.components(separatedBy: "#") {
            let p = part.trimmingCharacters(in: .whitespacesAndNewlines)
            if p.isEmpty { continue }
            var name = ""
            var link = p
            if let r = p.range(of: "$") {
                name = String(p[p.startIndex..<r.lowerBound])
                link = String(p[r.upperBound...])
            }
            link = link.trimmingCharacters(in: .whitespacesAndNewlines)
            if !link.lowercased().hasPrefix("http") { continue }
            if name.isEmpty { name = "第\(eps.count + 1)集" }
            eps.append(VodEpisode(name: name, url: link))
        }
        if !eps.isEmpty { lines.append(VodLine(from: label, episodes: eps)) }
    }
    lines.sort { a, b in
        let ap = a.episodes.first?.playable ?? false
        let bp = b.episodes.first?.playable ?? false
        if ap != bp { return ap }
        return a.episodes.count > b.episodes.count
    }
    out.lines = lines
    return out
}
