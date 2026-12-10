import Foundation

struct DrawResult {
    var game = "ssq"
    var name = ""
    var period = ""
    var date = ""
    var red: [Int] = []
    var blue: [Int] = []
    var rule = ""
    var error = ""
    var ok: Bool { error.isEmpty && !red.isEmpty }
}

// 近 N 期的频次统计
struct LotStat {
    var periods = 0
    var red: [Int: Int] = [:]
    var blue: [Int: Int] = [:]
}

let LOTTERY_GAMES: [(key: String, name: String, rule: String)] = [
    ("ssq", "双色球", "每周二、四、日 21:15 开奖"),
    ("dlt", "大乐透", "每周一、三、六 20:30 开奖")
]

func lotLimits(_ game: String) -> (rn: Int, bn: Int, rk: Int, bk: Int) {
    game == "dlt" ? (35, 12, 5, 2) : (33, 16, 6, 1)
}

private func digits(_ s: String) -> [Int] {
    var out: [Int] = []
    var cur = ""
    for ch in s {
        if ch.isNumber {
            cur.append(ch)
        } else if !cur.isEmpty {
            out.append(Int(cur) ?? 0)
            cur = ""
        }
    }
    if !cur.isEmpty { out.append(Int(cur) ?? 0) }
    return out
}

func fetchDraw(_ game: String) async -> DrawResult {
    var res = DrawResult()
    res.game = game
    let info = LOTTERY_GAMES.first { $0.key == game } ?? LOTTERY_GAMES[0]
    res.name = info.name
    res.rule = info.rule

    if game == "ssq" {
        let url = "https://www.cwl.gov.cn/cwl_admin/front/cwlkj/search/kjxx/findDrawNotice?name=ssq&issueCount=1"
        guard let j = try? await httpJSON(url, referer: "https://www.cwl.gov.cn/ygkj/wqkjgg/ssq/", timeout: 15),
              let d = j as? JSONDict, let it = d.dicts("result").first else {
            res.error = "官方接口没返回，稍后再试"
            return res
        }
        let red = digits(it.str("red")).sorted()
        let blue = digits(it.str("blue"))
        guard red.count == 6, blue.count == 1 else {
            res.error = "号码解析失败"
            return res
        }
        res.period = it.str("code")
        res.date = String(it.str("date").prefix(10))
        res.red = red
        res.blue = blue
        return res
    }

    let url = "https://webapi.sporttery.cn/gateway/lottery/getHistoryPageListV1.qry?gameNo=85&provinceId=0&pageSize=1&isVerify=1&pageNo=1"
    guard let j = try? await httpJSON(url, referer: "https://static.sporttery.cn/", timeout: 15),
          let d = j as? JSONDict, let it = d.dict("value").dicts("list").first else {
        res.error = "官方接口没返回，稍后再试"
        return res
    }
    let nums = digits(it.str("lotteryDrawResult"))
    guard nums.count == 7 else {
        res.error = "号码解析失败"
        return res
    }
    res.period = it.str("lotteryDrawNum")
    res.date = String(it.str("lotteryDrawTime").prefix(10))
    res.red = Array(nums.prefix(5)).sorted()
    res.blue = Array(nums.suffix(2)).sorted()
    return res
}

// MARK: - 往期历史（跟电脑端一样：拉最近 100 期做筛选）

func fetchHistory(_ game: String, count: Int = 100) async -> [[Int]] {
    let n = max(5, min(200, count))
    let lim = lotLimits(game)

    if game == "ssq" {
        let url = "https://www.cwl.gov.cn/cwl_admin/front/cwlkj/search/kjxx/findDrawNotice?name=ssq&issueCount=\(n)"
        guard let j = try? await httpJSON(url, referer: "https://www.cwl.gov.cn/ygkj/wqkjgg/ssq/", timeout: 25),
              let d = j as? JSONDict else { return [] }
        var rows: [[Int]] = []
        for it in d.dicts("result") {
            let red = digits(it.str("red")).sorted()
            let blue = digits(it.str("blue"))
            guard red.count == lim.rk, blue.count == lim.bk else { continue }
            guard Set(red).count == red.count else { continue }
            guard red.allSatisfy({ $0 >= 1 && $0 <= lim.rn }) else { continue }
            guard blue.allSatisfy({ $0 >= 1 && $0 <= lim.bn }) else { continue }
            rows.append(red + blue)
        }
        return rows
    }

    let url = "https://webapi.sporttery.cn/gateway/lottery/getHistoryPageListV1.qry?gameNo=85&provinceId=0&pageSize=\(n)&isVerify=1&pageNo=1"
    guard let j = try? await httpJSON(url, referer: "https://static.sporttery.cn/", timeout: 25),
          let d = j as? JSONDict else { return [] }
    var rows: [[Int]] = []
    for it in d.dict("value").dicts("list") {
        let nums = digits(it.str("lotteryDrawResult"))
        guard nums.count == lim.rk + lim.bk else { continue }
        let front = Array(nums.prefix(lim.rk))
        let back = Array(nums.suffix(lim.bk))
        guard Set(front).count == front.count, Set(back).count == back.count else { continue }
        guard front.allSatisfy({ $0 >= 1 && $0 <= lim.rn }) else { continue }
        guard back.allSatisfy({ $0 >= 1 && $0 <= lim.bn }) else { continue }
        rows.append(front.sorted() + back.sorted())
    }
    return rows
}

func lotStat(_ rows: [[Int]], game: String) -> LotStat {
    let lim = lotLimits(game)
    var st = LotStat()
    st.periods = rows.count
    for i in 1...lim.rn { st.red[i] = 0 }
    for i in 1...lim.bn { st.blue[i] = 0 }
    for r in rows where r.count == lim.rk + lim.bk {
        for x in r.prefix(lim.rk) where st.red[x] != nil { st.red[x]! += 1 }
        for x in r.suffix(lim.bk) where st.blue[x] != nil { st.blue[x]! += 1 }
    }
    return st
}

struct LotN: Identifiable {
    var n: Int
    var c: Int
    var id: Int { n }
}

func lotHot(_ st: LotStat, red: Bool, top: Int) -> [LotN] {
    let src = red ? st.red : st.blue
    return src.sorted { a, b in
        if a.value == b.value { return a.key < b.key }
        return a.value > b.value
    }.prefix(top).map { LotN(n: $0.key, c: $0.value) }
}

func lotCold(_ st: LotStat, red: Bool, top: Int) -> [LotN] {
    let src = red ? st.red : st.blue
    return src.sorted { a, b in
        if a.value == b.value { return a.key < b.key }
        return a.value < b.value
    }.prefix(top).map { LotN(n: $0.key, c: $0.value) }
}

// 纯随机（不看历史）
func randomPick(_ game: String) -> (red: [Int], blue: [Int]) {
    let lim = lotLimits(game)
    var rp = Array(1...lim.rn)
    rp.shuffle()
    var bp = Array(1...lim.bn)
    bp.shuffle()
    return (Array(rp.prefix(lim.rk)).sorted(), Array(bp.prefix(lim.bk)).sorted())
}

private func weightedPick(from pool: [Int], weights: [Int: Double], k: Int) -> [Int] {
    let idx = pool
    var w = pool.map { max(0.0, weights[$0] ?? 1.0) }
    var out: [Int] = []
    for _ in 0..<k {
        let total = w.reduce(0, +)
        if total <= 0 { break }
        var r = Double.random(in: 0..<total)
        var hit = -1
        for i in idx.indices {
            if w[i] <= 0 { continue }
            r -= w[i]
            if r <= 0 { hit = i; break }
        }
        if hit < 0 { hit = w.indices.max { w[$0] < w[$1] } ?? 0 }
        out.append(idx[hit])
        w[hit] = 0
    }
    return out.sorted()
}

// 跟电脑端同算法：追热 1 + 6×（次数/最高），追冷 1 + 5×((最高−次数)/(最高+1))
func lotPickSmart(_ game: String, mode: String, stat: LotStat) -> (red: [Int], blue: [Int]) {
    let lim = lotLimits(game)
    if stat.periods == 0 || mode == "random" { return randomPick(game) }
    let mr = Double(stat.red.values.max() ?? 0)
    let mb = Double(stat.blue.values.max() ?? 0)

    var wr: [Int: Double] = [:]
    var wb: [Int: Double] = [:]
    for i in 1...lim.rn {
        let c = Double(stat.red[i] ?? 0)
        wr[i] = mode == "hot"
            ? 1.0 + 6.0 * (mr > 0 ? c / mr : 0)
            : 1.0 + 5.0 * ((mr - c) / (mr + 1.0))
    }
    for i in 1...lim.bn {
        let c = Double(stat.blue[i] ?? 0)
        wb[i] = mode == "hot"
            ? 1.0 + 6.0 * (mb > 0 ? c / mb : 0)
            : 1.0 + 5.0 * ((mb - c) / (mb + 1.0))
    }
    return (weightedPick(from: Array(1...lim.rn), weights: wr, k: lim.rk),
            weightedPick(from: Array(1...lim.bn), weights: wb, k: lim.bk))
}
