import SwiftUI

struct MoreView: View {
    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                List {
                    Section {
                        NavigationLink { HotView() } label: {
                            row(icon: "flame.fill", title: "热搜", sub: "头条 / 百度 / 微博 / 知乎 / B站，App 内直接看")
                        }
                        NavigationLink { WallView() } label: {
                            row(icon: "photo.on.rectangle.angled", title: "壁纸", sub: "手机竖版：必应、摄影、人像、抽象")
                        }
                        NavigationLink { LocalVideoView() } label: {
                            row(icon: "play.square.stack.fill", title: "本地视频", sub: "播放手机里存的视频")
                        }
                    }
                    .listRowBackground(Theme.card)

                    Section {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("小助手 2.0").font(.footnote.weight(.semibold)).foregroundStyle(Theme.text)
                            Text("全部功能都在手机上跑：影视、彩票、纪念日、天气、热搜、壁纸、本地播放，不需要电脑。")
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

    private func row(icon: String, title: String, sub: String) -> some View {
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

// MARK: - 纪念日

struct CountdownView: View {
    @StateObject private var store = AnnivStore.shared
    @State private var adding = false

    var body: some View {
        NavigationStack {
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
