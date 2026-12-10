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

let LOTTERY_GAMES: [(key: String, name: String, rule: String)] = [
    ("ssq", "双色球", "每周二、四、日 21:15 开奖"),
    ("dlt", "大乐透", "每周一、三、六 20:30 开奖")
]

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

func randomPick(_ game: String) -> (red: [Int], blue: [Int]) {
    if game == "dlt" {
        var pool = Array(1...35)
        pool.shuffle()
        let red = Array(pool.prefix(5)).sorted()
        var back = Array(1...12)
        back.shuffle()
        return (red, Array(back.prefix(2)).sorted())
    }
    var pool = Array(1...33)
    pool.shuffle()
    let red = Array(pool.prefix(6)).sorted()
    var back = Array(1...16)
    back.shuffle()
    return (red, Array(back.prefix(1)).sorted())
}
