import SwiftUI

struct PickSet {
    var red: [Int]
    var blue: [Int]
}

struct LotteryView: View {
    @State private var results: [String: DrawResult] = [:]
    @State private var stats: [String: LotStat] = [:]
    @State private var picks: [String: PickSet] = [:]
    @State private var d3stat: D3Stat?
    @State private var d3pick: [Int]?
    @State private var mode = "hot"
    @State private var loading = false
    @State private var histLoading = false

    private let modes: [(key: String, name: String)] = [
        ("hot", "追热"),
        ("cold", "追冷"),
        ("random", "随机")
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 14) {
                        modeRow
                        ForEach(LOTTERY_GAMES.indices, id: \.self) { i in
                            if lotIs3D(LOTTERY_GAMES[i].key) {
                                d3Card(LOTTERY_GAMES[i].name, rule: LOTTERY_GAMES[i].rule)
                            } else {
                                gameCard(LOTTERY_GAMES[i].key,
                                         name: LOTTERY_GAMES[i].name,
                                         rule: LOTTERY_GAMES[i].rule)
                            }
                        }
                        Text("号码按近 100 期开奖频次筛选生成，仅供参考。福彩3D 额外参考近 100 期的和值、跨度、组三/组六、奇偶、大小、和值单双出现频率。")
                            .font(.system(size: 10))
                            .foregroundStyle(Theme.dim)
                            .padding(.top, 2)
                    }
                    .padding(14)
                }
                .refreshable { await load() }
            }
            .navigationTitle("彩票")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await load() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(loading)
                }
            }
        }
        .task { if results.isEmpty { await load() } }
    }

    private var modeRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                ForEach(modes.indices, id: \.self) { i in
                    let m = modes[i]
                    Button {
                        mode = m.key
                        picks.removeAll()
                        d3pick = nil
                    } label: {
                        Text(m.name)
                            .font(.footnote.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(mode == m.key ? Theme.green.opacity(0.22) : Theme.card))
                            .overlay(Capsule().stroke(mode == m.key ? Theme.green.opacity(0.55) : Theme.line, lineWidth: 1))
                            .foregroundStyle(mode == m.key ? Theme.text : Theme.dim)
                    }
                }
            }
            Text(modeHint)
                .font(.system(size: 10))
                .foregroundStyle(Theme.dim)
        }
        .cardStyle()
    }

    private var modeHint: String {
        if histLoading { return "正在拉近 100 期开奖数据…" }
        switch mode {
        case "hot": return "追热：出现次数越多的号，被选中的概率越高"
        case "cold": return "追冷：久未出现的号，被选中的概率越高"
        default: return "随机：完全不看历史，纯随机抽"
        }
    }

    private func gameCard(_ key: String, name: String, rule: String) -> some View {
        let res = results[key]
        let st = stats[key]
        let pick = picks[key]
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                Spacer()
                Text(rule).font(.system(size: 10)).foregroundStyle(Theme.dim)
            }

            if let r = res, r.ok {
                HStack(spacing: 6) {
                    Text("第 \(r.period) 期").font(.system(size: 11)).foregroundStyle(Theme.dim)
                    Text(r.date).font(.system(size: 11)).foregroundStyle(Theme.dim)
                    if r.date == todayString() {
                        Text("今晚开").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.gold)
                    }
                }
                HStack(spacing: 6) {
                    ForEach(r.red, id: \.self) { n in ball("\(n)", color: Theme.red, size: 28) }
                    Divider().frame(height: 18).overlay(Theme.line)
                    ForEach(r.blue, id: \.self) { n in ball("\(n)", color: Theme.green, size: 28) }
                }
            } else if loading {
                ProgressView().tint(Theme.green)
            } else {
                Text(res?.error ?? "还没拉到开奖数据")
                    .font(.system(size: 11)).foregroundStyle(Theme.dim)
            }

            if let s = st, s.periods > 0 {
                Divider().overlay(Theme.line)
                VStack(alignment: .leading, spacing: 6) {
                    Text("近 \(s.periods) 期 · 红球冷热")
                        .font(.system(size: 10)).foregroundStyle(Theme.dim)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            Text("热").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.red)
                            ForEach(lotHot(s, red: true, top: 5), id: \.n) { it in
                                hotChip(it.n, it.c, color: Theme.red)
                            }
                            Text("冷").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.dim)
                                .padding(.leading, 4)
                            ForEach(lotCold(s, red: true, top: 5), id: \.n) { it in
                                hotChip(it.n, it.c, color: Theme.dim)
                            }
                        }
                    }
                }
            } else if histLoading {
                Text("正在统计往期…").font(.system(size: 10)).foregroundStyle(Theme.dim)
            }

            Divider().overlay(Theme.line)

            if let p = pick {
                HStack(spacing: 5) {
                    ForEach(p.red, id: \.self) { n in ball("\(n)", color: Theme.red, size: 30) }
                    ForEach(p.blue, id: \.self) { n in ball("\(n)", color: Theme.green, size: 30) }
                }
                Text("再点一次换一组").font(.system(size: 10)).foregroundStyle(Theme.dim)
            }

            Button {
                let st2 = stats[key] ?? LotStat()
                let got = lotPickSmart(key, mode: mode, stat: st2)
                picks[key] = PickSet(red: got.red, blue: got.blue)
            } label: {
                Text(pick == nil ? "按近 100 期摇一注" : "再摇一注")
                    .font(.footnote.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Theme.green.opacity(0.18)))
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(Theme.green.opacity(0.5), lineWidth: 1))
                    .foregroundStyle(Theme.text)
            }
        }
        .cardStyle()
    }

    private func hotChip(_ n: Int, _ c: Int, color: Color, pad: Bool = true) -> some View {
        HStack(spacing: 2) {
            Text(pad ? String(format: "%02d", n) : "\(n)")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
            Text("×\(c)").font(.system(size: 9))
        }
        .padding(.horizontal, 6).padding(.vertical, 3)
        .background(Capsule().fill(color.opacity(0.16)))
        .foregroundStyle(color)
    }

    // MARK: - 福彩3D 卡片

    private func d3Card(_ name: String, rule: String) -> some View {
        let res = results["3d"]
        let st = d3stat
        let pick = d3pick
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                Spacer()
                Text(rule).font(.system(size: 10)).foregroundStyle(Theme.dim)
            }

            if let r = res, r.ok {
                HStack(spacing: 6) {
                    Text("第 \(r.period) 期").font(.system(size: 11)).foregroundStyle(Theme.dim)
                    Text(r.date).font(.system(size: 11)).foregroundStyle(Theme.dim)
                    if r.date == todayString() {
                        Text("今晚开").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.gold)
                    }
                }
                HStack(spacing: 6) {
                    ForEach(r.red.indices, id: \.self) { i in
                        ball("\(r.red[i])", color: Theme.gold, size: 30)
                    }
                    Text(d3Meta(r.red))
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.dim)
                        .padding(.leading, 4)
                }
            } else if loading {
                ProgressView().tint(Theme.green)
            } else {
                Text(res?.error ?? "还没拉到开奖数据")
                    .font(.system(size: 11)).foregroundStyle(Theme.dim)
            }

            if let s = st, s.periods > 0 {
                Divider().overlay(Theme.line)
                d3Analysis(s)
            } else if histLoading {
                Text("正在统计往期…").font(.system(size: 10)).foregroundStyle(Theme.dim)
            }

            Divider().overlay(Theme.line)

            if let p = pick {
                HStack(spacing: 6) {
                    ForEach(p.indices, id: \.self) { i in
                        ball("\(p[i])", color: Theme.gold, size: 32)
                    }
                    Text(d3Meta(p))
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.dim)
                        .padding(.leading, 4)
                }
                Text("再点一次换一组").font(.system(size: 10)).foregroundStyle(Theme.dim)
            }

            Button {
                let st2 = d3stat ?? D3Stat()
                d3pick = d3Pick(mode: mode, stat: st2)
            } label: {
                Text(pick == nil ? "按近 100 期摇一注" : "再摇一注")
                    .font(.footnote.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Theme.green.opacity(0.18)))
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(Theme.green.opacity(0.5), lineWidth: 1))
                    .foregroundStyle(Theme.text)
            }
        }
        .cardStyle()
    }

    private func d3Analysis(_ s: D3Stat) -> some View {
        let tot = max(1, s.periods)
        func pct(_ n: Int) -> String {
            String(format: "%.0f%%", Double(n) * 100.0 / Double(tot))
        }
        let shapeLine = "组六 \(pct(s.zu6)) · 组三 \(pct(s.zu3)) · 豹子 \(pct(s.bao))"
        let oddLine = "3奇 \(pct(s.oddCnt[3])) · 2奇1偶 \(pct(s.oddCnt[2])) · 1奇2偶 \(pct(s.oddCnt[1])) · 0奇3偶 \(pct(s.oddCnt[0]))"
        let bigLine = "3大 \(pct(s.bigCnt[3])) · 2大1小 \(pct(s.bigCnt[2])) · 1大2小 \(pct(s.bigCnt[1])) · 0大3小 \(pct(s.bigCnt[0]))"
        let soLine = "和值单 \(pct(s.sumOdd)) · 和值双 \(pct(s.sumEven))"
        let avgLine = String(format: "均值 %.1f", s.avgSum)
        return VStack(alignment: .leading, spacing: 8) {
            Text("近 \(s.periods) 期走势分析")
                .font(.system(size: 10)).foregroundStyle(Theme.dim)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Text("热").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.red)
                    ForEach(d3HotCold(s, hot: true, top: 4), id: \.n) { it in
                        hotChip(it.n, it.c, color: Theme.red, pad: false)
                    }
                    Text("冷").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.green)
                        .padding(.leading, 4)
                    ForEach(d3HotCold(s, hot: false, top: 4), id: \.n) { it in
                        hotChip(it.n, it.c, color: Theme.green, pad: false)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                metricRow("形态", shapeLine)
                metricRow("奇偶", oddLine)
                metricRow("大小", bigLine)
                metricRow("单双", soLine)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Text("热和值").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.gold)
                    ForEach(d3SumHot(s, top: 5), id: \.n) { it in
                        hotChip(it.n, it.c, color: Theme.gold, pad: false)
                    }
                    Text(avgLine).font(.system(size: 10)).foregroundStyle(Theme.dim)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Text("热跨度").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.gold)
                    ForEach(d3SpanHot(s, top: 4), id: \.n) { it in
                        hotChip(it.n, it.c, color: Theme.gold, pad: false)
                    }
                }
            }
        }
    }

    private func metricRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Theme.dim)
                .frame(width: 28, alignment: .leading)
            Text(value)
                .font(.system(size: 11))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func ball(_ s: String, color: Color, size: CGFloat) -> some View {
        Text(s)
            .font(.system(size: size * 0.42, weight: .semibold, design: .rounded))
            .frame(width: size, height: size)
            .background(Circle().fill(color.opacity(0.18)))
            .overlay(Circle().stroke(color.opacity(0.55), lineWidth: 1))
            .foregroundStyle(color)
    }

    private func todayString() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }

    private func load() async {
        loading = true
        histLoading = true
        async let a = fetchDraw("ssq")
        async let b = fetchDraw("dlt")
        async let c3 = fetchDraw("3d")
        async let c = fetchHistory("ssq", count: 100)
        async let d = fetchHistory("dlt", count: 100)
        async let e = fetchHistory("3d", count: 100)
        let (x, y, z, hs, hd, h3) = await (a, b, c3, c, d, e)
        results["ssq"] = x
        results["dlt"] = y
        results["3d"] = z
        stats["ssq"] = lotStat(hs, game: "ssq")
        stats["dlt"] = lotStat(hd, game: "dlt")
        d3stat = d3Stat(h3)
        loading = false
        histLoading = false
    }
}
