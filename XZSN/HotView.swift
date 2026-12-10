import SwiftUI

struct HotView: View {
    @State private var tab: HotTab = .all
    @State private var items: [HotItem] = []
    @State private var loading = false
    @State private var note = ""
    @State private var browse: BrowserLink?

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 6) {
                tabRow
                if loading && items.isEmpty {
                    Spacer()
                    VStack(spacing: 10) {
                        ProgressView().tint(Theme.green)
                        Text("正在抓热搜…").font(.footnote).foregroundStyle(Theme.dim)
                    }
                    Spacer()
                } else if items.isEmpty {
                    Spacer()
                    VStack(spacing: 8) {
                        Image(systemName: "flame").font(.system(size: 36)).foregroundStyle(Theme.dim)
                        Text(note.isEmpty ? "没抓到，下拉刷新一下" : note)
                            .font(.footnote).foregroundStyle(Theme.dim)
                            .multilineTextAlignment(.center)
                    }
                    Spacer()
                } else {
                    List {
                        ForEach(items.indices, id: \.self) { idx in
                            let it = items[idx]
                            Button {
                                browse = BrowserLink(url: linkURL(it.url))
                            } label: {
                                HotRow(index: idx + 1, item: it)
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(Theme.card)
                            .listRowSeparator(.hidden)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .refreshable { await load() }
                }
            }
        }
        .navigationTitle("热搜")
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
        .task {
            if items.isEmpty { await load() }
        }
        .sheet(item: $browse) { b in
            InAppBrowser(url: b.url)
                .ignoresSafeArea()
        }
    }

    private var tabRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(HotTab.allCases) { t in
                    Button {
                        tab = t
                        Task { await load() }
                    } label: {
                        Text(t.rawValue)
                            .font(.footnote.weight(.medium))
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(tab == t ? Theme.green.opacity(0.22) : Theme.card))
                            .overlay(Capsule().stroke(tab == t ? Theme.green.opacity(0.55) : Theme.line, lineWidth: 1))
                            .foregroundStyle(tab == t ? Theme.text : Theme.dim)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 6)
        }
    }

    private func linkURL(_ s: String) -> URL {
        URL(string: s) ?? URL(string: "https://www.baidu.com")!
    }

    private func load() async {
        loading = true
        let res = await fetchHot(tab)
        if res.items.isEmpty {
            note = res.errors.isEmpty ? "这个源这次没给数据" : res.errors.joined(separator: "、")
            items = []
        } else {
            items = res.items
            note = ""
        }
        loading = false
    }
}

struct HotRow: View {
    let index: Int
    let item: HotItem

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(index)")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(index <= 3 ? Theme.red : Theme.dim)
                .frame(width: 24, alignment: .leading)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.footnote)
                    .foregroundStyle(Theme.text)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 8) {
                    Text(item.source)
                        .font(.system(size: 10, weight: .semibold))
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(Capsule().fill(Theme.green.opacity(0.16)))
                        .foregroundStyle(Theme.green)
                    if !item.label.isEmpty {
                        Text(item.label)
                            .font(.system(size: 10))
                            .foregroundStyle(Theme.gold)
                    }
                    if !item.hotText.isEmpty {
                        Text(item.hotText)
                            .font(.system(size: 10))
                            .foregroundStyle(Theme.dim)
                    }
                }
            }

            Spacer(minLength: 0)

            if !item.cover.isEmpty {
                AsyncImage(url: URL(string: item.cover)) { phase in
                    if let img = phase.image {
                        img.resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Rectangle().fill(Theme.bg2)
                    }
                }
                .frame(width: 52, height: 52)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
        .padding(.vertical, 4)
    }
}
