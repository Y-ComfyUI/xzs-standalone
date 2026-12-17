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
    ("dlt", "大乐透", "每周一、三、六 20:30 开奖"),
    ("3d", "福彩3D", "每天 21:15 开奖")
]

func lotIs3D(_ game: String) -> Bool { game == "3d" }

func lotLimits(_ game: String) -> (rn: Int, bn: Int, rk: Int, bk: Int) {
    if game == "3d" { return (9, 0, 3, 0) }
    return game == "dlt" ? (35, 12, 5, 2) : (33, 16, 6, 1)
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

    if game == "3d" {
        let url = "https://www.cwl.gov.cn/cwl_admin/front/cwlkj/search/kjxx/findDrawNotice?name=3d&issueCount=1"
        guard let j = try? await httpJSON(url, referer: "https://www.cwl.gov.cn/ygkj/wqkjgg/3d/", timeout: 15),
              let d = j as? JSONDict, let it = d.dicts("result").first else {
            res.error = "官方接口没返回，稍后再试"
            return res
        }
        let ds = digits(it.str("red"))
        guard ds.count == 3, ds.allSatisfy({ $0 >= 0 && $0 <= 9 }) else {
            res.error = "号码解析失败"
            return res
        }
        res.period = it.str("code")
        res.date = String(it.str("date").prefix(10))
        res.red = ds          // 百 / 十 / 个位，保持顺序不排序
        res.blue = []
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

    if game == "3d" {
        let url = "https://www.cwl.gov.cn/cwl_admin/front/cwlkj/search/kjxx/findDrawNotice?name=3d&issueCount=\(n)"
        guard let j = try? await httpJSON(url, referer: "https://www.cwl.gov.cn/ygkj/wqkjgg/3d/", timeout: 25),
              let d = j as? JSONDict else { return [] }
        var rows: [[Int]] = []
        for it in d.dicts("result") {
            let ds = digits(it.str("red"))
            guard ds.count == 3, ds.allSatisfy({ $0 >= 0 && $0 <= 9 }) else { continue }
            rows.append(ds)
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
    var idx = pool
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

// 跟电脑端同算法：追热 1 + 6×(次数/最高)，追冷 1 + 5×((最高−次数)/(最高+1))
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

// MARK: - 福彩3D：每位 0–9，读近 100 期分析 奇偶 / 大小 / 和值 / 和值单双 / 组三组六豹子 / 跨度

struct D3Stat {
    var periods = 0
    var pos: [[Int]] = [[Int]](repeating: [Int](repeating: 0, count: 10), count: 3)  // 百/十/个位各自 0–9 次数
    var digit: [Int] = [Int](repeating: 0, count: 10)                                // 不分位总次数
    var sums: [Int] = [Int](repeating: 0, count: 28)                                 // 和值 0–27
    var spans: [Int] = [Int](repeating: 0, count: 10)                                // 跨度 0–9
    var zu6 = 0
    var zu3 = 0
    var bao = 0
    var oddCnt: [Int] = [0, 0, 0, 0]     // 三位里有几个奇数（下标 0..3）
    var bigCnt: [Int] = [0, 0, 0, 0]     // 三位里有几个大数（5–9 为大）
    var sumOdd = 0                       // 和值为单的期数
    var sumEven = 0                      // 和值为双的期数
    var sumTotal = 0
    var avgSum: Double { periods > 0 ? Double(sumTotal) / Double(periods) : 0 }
}

/// 三位号码形态：豹子 / 组三 / 组六
func d3Shape(_ r: [Int]) -> String {
    guard r.count == 3 else { return "zu6" }
    let a = r[0], b = r[1], c = r[2]
    if a == b && b == c { return "bao" }
    if a == b || b == c || a == c { return "zu3" }
    return "zu6"
}

func d3ShapeName(_ r: [Int]) -> String {
    let s = d3Shape(r)
    return s == "bao" ? "豹子" : (s == "zu3" ? "组三" : "组六")
}

func d3Stat(_ rows: [[Int]]) -> D3Stat {
    var st = D3Stat()
    for r in rows where r.count == 3 && r.allSatisfy({ $0 >= 0 && $0 <= 9 }) {
        st.periods += 1
        for i in 0..<3 {
            st.pos[i][r[i]] += 1
            st.digit[r[i]] += 1
        }
        let s = r[0] + r[1] + r[2]
        st.sums[s] += 1
        st.sumTotal += s
        let sp = (r.max() ?? 0) - (r.min() ?? 0)
        st.spans[max(0, min(9, sp))] += 1
        let sh = d3Shape(r)
        if sh == "bao" { st.bao += 1 } else if sh == "zu3" { st.zu3 += 1 } else { st.zu6 += 1 }
        let odd = r.filter { $0 % 2 == 1 }.count
        let big = r.filter { $0 >= 5 }.count
        st.oddCnt[odd] += 1
        st.bigCnt[big] += 1
        if s % 2 == 1 { st.sumOdd += 1 } else { st.sumEven += 1 }
    }
    return st
}

/// 不分位冷热：返回 [(数字, 次数)]，hot=true 次数多的在前，否则次数少的在前
func d3HotCold(_ st: D3Stat, hot: Bool, top: Int) -> [LotN] {
    let sorted = (0..<10).sorted { a, b in
        if st.digit[a] == st.digit[b] { return a < b }
        return hot ? st.digit[a] > st.digit[b] : st.digit[a] < st.digit[b]
    }
    return sorted.prefix(top).map { LotN(n: $0, c: st.digit[$0]) }
}

/// 和值出现最多的前 top 个
func d3SumHot(_ st: D3Stat, top: Int) -> [LotN] {
    let sorted = (0..<28).sorted { a, b in
        if st.sums[a] == st.sums[b] { return a < b }
        return st.sums[a] > st.sums[b]
    }
    return sorted.prefix(top).map { LotN(n: $0, c: st.sums[$0]) }
}

/// 跨度出现最多的前 top 个
func d3SpanHot(_ st: D3Stat, top: Int) -> [LotN] {
    let sorted = (0..<10).sorted { a, b in
        if st.spans[a] == st.spans[b] { return a < b }
        return st.spans[a] > st.spans[b]
    }
    return sorted.prefix(top).map { LotN(n: $0, c: st.spans[$0]) }
}

private func weightedDigit(_ w: [Double]) -> Int {
    let total = w.reduce(0, +)
    if total <= 0 { return Int.random(in: 0...9) }
    var r = Double.random(in: 0..<total)
    for i in 0..<10 {
        r -= w[i]
        if r <= 0 { return i }
    }
    return 9
}

/// 跟电脑端同算法：
/// random 每位 0–9 独立随机（不看历史）；
/// hot/cold 先按每一位的冷热权重抽 24 组候选，再按近 100 期的和值、跨度、
/// 组三/组六/豹子、奇偶个数、大小个数、和值单双出现频率加权选出一组。
func d3Pick(mode: String, stat: D3Stat) -> [Int] {
    if stat.periods == 0 || mode == "random" {
        return (0..<3).map { _ in Int.random(in: 0...9) }
    }
    var wpos: [[Double]] = []
    for i in 0..<3 {
        let mx = Double(stat.pos[i].max() ?? 0)
        let arr: [Double] = (0..<10).map { d in
            let c = Double(stat.pos[i][d])
            if mode == "hot" { return 1.0 + 6.0 * (mx > 0 ? c / mx : 0) }
            return 1.0 + 5.0 * ((mx - c) / (mx + 1.0))
        }
        wpos.append(arr)
    }
    let maxSum = Double(stat.sums.max() ?? 0)
    let maxSpan = Double(stat.spans.max() ?? 0)
    let maxShape = Double(max(stat.zu6, stat.zu3, stat.bao))
    let maxOdd = Double(stat.oddCnt.max() ?? 0)
    let maxBig = Double(stat.bigCnt.max() ?? 0)
    let maxSO = Double(max(stat.sumOdd, stat.sumEven))

    func score(_ r: [Int]) -> Double {
        let s = r[0] + r[1] + r[2]
        let sp = (r.max() ?? 0) - (r.min() ?? 0)
        let sh = d3Shape(r)
        let shc = Double(sh == "bao" ? stat.bao : (sh == "zu3" ? stat.zu3 : stat.zu6))
        let odd = r.filter { $0 % 2 == 1 }.count
        let big = r.filter { $0 >= 5 }.count
        let soc = Double(s % 2 == 1 ? stat.sumOdd : stat.sumEven)
        var f = 1.0
        f *= 1.0 + 0.9 * (maxSum > 0 ? Double(stat.sums[s]) / maxSum : 0)
        f *= 1.0 + 0.6 * (maxSpan > 0 ? Double(stat.spans[sp]) / maxSpan : 0)
        f *= 1.0 + 0.7 * (maxShape > 0 ? shc / maxShape : 0)
        f *= 1.0 + 0.5 * (maxOdd > 0 ? Double(stat.oddCnt[odd]) / maxOdd : 0)
        f *= 1.0 + 0.5 * (maxBig > 0 ? Double(stat.bigCnt[big]) / maxBig : 0)
        f *= 1.0 + 0.4 * (maxSO > 0 ? soc / maxSO : 0)
        return f
    }

    var cands: [[Int]] = []
    var ws: [Double] = []
    for _ in 0..<24 {
        let r = [weightedDigit(wpos[0]), weightedDigit(wpos[1]), weightedDigit(wpos[2])]
        cands.append(r)
        ws.append(score(r))
    }
    let tot = ws.reduce(0, +)
    var pick = Double.random(in: 0..<tot)
    for i in cands.indices {
        pick -= ws[i]
        if pick <= 0 { return cands[i] }
    }
    return cands[cands.count - 1]
}

/// "和值 8 · 跨度 7 · 组六"
func d3Meta(_ r: [Int]) -> String {
    guard r.count == 3 else { return "" }
    let sum = r[0] + r[1] + r[2]
    let span = (r.max() ?? 0) - (r.min() ?? 0)
    return "和值 \(sum) · 跨度 \(span) · \(d3ShapeName(r))"
}
