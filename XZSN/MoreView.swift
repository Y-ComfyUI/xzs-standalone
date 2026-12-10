import SwiftUI

struct MoreView: View {
    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                List {
                    Section {
                        NavigationLink { LotteryView() } label: {
                            rowRow(icon: "dice.fill", title: "彩票", sub: "双色球 / 大乐透最近开奖 · 随机选号")
                        }
                        NavigationLink { CountdownView() } label: {
                            rowRow(icon: "calendar", title: "纪念日", sub: "公历 + 农历倒计时")
                        }
                        NavigationLink { LocalVideoView() } label: {
                            rowRow(icon: "play.square.stack.fill", title: "本地视频", sub: "播放手机里存的视频")
                        }
                    }
                    .listRowBackground(Theme.card)

                    Section {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("小助手 2.0").font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                            Text("全部功能都在手机上跑：影视、热搜、壁纸、天气、彩票、纪念日、本地播放，不需要电脑。")
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.dim)
                                .lineSpacing(3)
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowBackground(Theme.card)
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("更多")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func rowRow(icon: String, title: String, sub: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15))
                .frame(width: 34, height: 34)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.green.opacity(0.16)))
                .foregroundStyle(Theme.green)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.footnote.weight(.medium)).foregroundStyle(Theme.text)
                Text(sub).font(.system(size: 11)).foregroundStyle(Theme.dim)
            }
        }
        .padding(.vertical, 3)
    }
}

// MARK: - 彩票

struct PickSet {
    var red: [Int]
    var blue: [Int]
}

struct LotteryView: View {
    @State private var results: [String: DrawResult] = [:]
    @State private var picks: [String: PickSet] = [:]
    @State private var loading = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    ForEach(LOTTERY_GAMES.indices, id: \.self) { i in
                        let g = LOTTERY_GAMES[i]
                        gameCard(g.key, name: g.name, rule: g.rule)
                    }
                    Text("号码仅供参考，别当真。")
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
        .task { if results.isEmpty { await load() } }
    }

    private func gameCard(_ key: String, name: String, rule: String) -> some View {
        let res = results[key]
        let pick = picks[key]
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                Spacer()
                Text(rule).font(.system(size: 10)).foregroundStyle(Theme.dim)
            }

            if loading && res == nil {
                ProgressView().tint(Theme.green)
            } else if let r = res, r.ok {
                HStack(spacing: 6) {
                    Text("第 \(r.period) 期").font(.system(size: 11)).foregroundStyle(Theme.dim)
                    Text(r.date).font(.system(size: 11)).foregroundStyle(Theme.dim)
                    if r.date == todayString() {
                        Text("今晚开").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.gold)
                    }
                }
                balls(r.red, color: Theme.red, extra: key == "dlt" ? "前区" : "红球")
                balls(r.blue, color: Theme.green, extra: key == "dlt" ? "后区" : "蓝球")
            } else {
                Text(res?.error ?? "还没拉到开奖数据")
                    .font(.system(size: 11)).foregroundStyle(Theme.dim)
            }

            Divider().overlay(Theme.line)

            if let p = pick {
                HStack(spacing: 6) {
                    ForEach(p.red, id: \.self) { n in ball("\(n)", color: Theme.red) }
                    ForEach(p.blue, id: \.self) { n in ball("\(n)", color: Theme.green) }
                }
                Text("机选结果 · 再点一次换一组").font(.system(size: 10)).foregroundStyle(Theme.dim)
            }

            Button {
                picks[key] = toPick(randomPick(key))
            } label: {
                Text(pick == nil ? "给我机选一注" : "再摇一注")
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

    private func toPick(_ t: (red: [Int], blue: [Int])) -> PickSet {
        PickSet(red: t.red, blue: t.blue)
    }

    private func balls(_ nums: [Int], color: Color, extra: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(extra).font(.system(size: 10)).foregroundStyle(Theme.dim)
            HStack(spacing: 6) {
                ForEach(nums, id: \.self) { n in ball("\(n)", color: color) }
            }
        }
    }

    private func ball(_ s: String, color: Color) -> some View {
        Text(s)
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .frame(width: 30, height: 30)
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
        async let a = fetchDraw("ssq")
        async let b = fetchDraw("dlt")
        let (x, y) = await (a, b)
        results["ssq"] = x
        results["dlt"] = y
        loading = false
    }
}

// MARK: - 纪念日

struct CountdownView: View {
    @StateObject private var store = AnnivStore.shared
    @State private var adding = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            if store.items.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "calendar.badge.plus").font(.system(size: 38)).foregroundStyle(Theme.dim)
                    Text("加一个日子，它帮你数着").font(.footnote).foregroundStyle(Theme.dim)
                }
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(sorted()) { item in
                            annivRow(item)
                        }
                    }
                    .padding(14)
                }
            }
        }
        .navigationTitle("纪念日")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    adding = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $adding) {
            AddAnnivSheet { item in
                store.add(item)
                adding = false
            }
        }
    }

    private func sorted() -> [Anniv] {
        store.items.sorted { (annivDaysLeft($0) ?? 99999) < (annivDaysLeft($1) ?? 99999) }
    }

    private func shortDate(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }

    private func annivRow(_ item: Anniv) -> some View {
        let left = annivDaysLeft(item)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.name).font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                HStack(spacing: 6) {
                    Text(item.calendarName)
                        .font(.system(size: 10, weight: .semibold))
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(Capsule().fill(Theme.green.opacity(0.16)))
                        .foregroundStyle(Theme.green)
                    Text(annivDateText(item)).font(.system(size: 11)).foregroundStyle(Theme.dim)
                    if item.yearly {
                        Text("每年").font(.system(size: 10)).foregroundStyle(Theme.dim)
                    }
                }
                if let next = annivNextDate(item) {
                    Text("下次 \(shortDate(next))").font(.system(size: 10)).foregroundStyle(Theme.dim)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                if let l = left {
                    Text(l == 0 ? "今天" : "\(l)")
                        .font(.system(size: l == 0 ? 18 : 26, weight: .semibold, design: .rounded))
                        .foregroundStyle(l == 0 ? Theme.gold : Theme.text)
                    if l != 0 {
                        Text("天").font(.system(size: 10)).foregroundStyle(Theme.dim)
                    }
                } else {
                    Text("已过").font(.system(size: 12)).foregroundStyle(Theme.dim)
                }
            }
            Button {
                store.remove(item)
            } label: {
                Image(systemName: "trash").font(.system(size: 12)).foregroundStyle(Theme.dim)
            }
            .buttonStyle(.plain)
        }
        .cardStyle()
    }
}

struct AddAnnivSheet: View {
    var onDone: (Anniv) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var useLunar = false
    @State private var yearly = true
    @State private var date = Date()
    @State private var lunarMonth = 1
    @State private var lunarDay = 1

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("名字").font(.caption).foregroundStyle(Theme.dim)
                            TextField("比如：结婚纪念日", text: $name)
                                .padding(.horizontal, 12).padding(.vertical, 10)
                                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.line, lineWidth: 1))
                                .foregroundStyle(Theme.text)
                        }

                        Toggle(isOn: $useLunar) {
                            Text("农历").font(.footnote).foregroundStyle(Theme.text)
                        }
                        .tint(Theme.green)

                        if useLunar {
                            HStack(spacing: 10) {
                                Picker("月", selection: $lunarMonth) {
                                    ForEach(1...12, id: \.self) { m in Text("\(m)月").tag(m) }
                                }
                                .pickerStyle(.wheel)
                                .frame(height: 110)
                                Picker("日", selection: $lunarDay) {
                                    ForEach(1...30, id: \.self) { d in Text("\(d)日").tag(d) }
                                }
                                .pickerStyle(.wheel)
                                .frame(height: 110)
                            }
                        } else {
                            DatePicker("日期", selection: $date, displayedComponents: .date)
                                .font(.footnote)
                                .foregroundStyle(Theme.text)
                                .datePickerStyle(.compact)
                        }

                        Toggle(isOn: $yearly) {
                            Text("每年重复（生日、纪念日）").font(.footnote).foregroundStyle(Theme.text)
                        }
                        .tint(Theme.green)

                        Button {
                            let f = DateFormatter()
                            f.dateFormat = "yyyy-MM-dd"
                            let item = Anniv(id: UUID().uuidString,
                                             name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "纪念日" : name,
                                             date: f.string(from: date),
                                             yearly: yearly,
                                             lunar: useLunar ? LunarDate(m: lunarMonth, d: lunarDay) : nil)
                            onDone(item)
                            dismiss()
                        } label: {
                            Text("加进去")
                                .font(.footnote.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.green))
                                .foregroundStyle(.black)
                        }
                        .padding(.top, 4)
                    }
                    .padding(16)
                }
            }
            .navigationTitle("新增纪念日")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }
}
