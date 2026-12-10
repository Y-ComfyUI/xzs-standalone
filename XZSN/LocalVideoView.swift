import SwiftUI
import UniformTypeIdentifiers

struct LocalFile: Identifiable {
    var name: String
    var url: URL
    var bytes: Int64
    var id: String { name }

    var sizeText: String {
        let mb = Double(bytes) / 1024 / 1024
        if mb >= 1024 { return String(format: "%.2f GB", mb / 1024) }
        return String(format: "%.0f MB", mb)
    }
}

func videosDir() -> URL {
    let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    let dir = base.appendingPathComponent("Videos", isDirectory: true)
    if !FileManager.default.fileExists(atPath: dir.path) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }
    return dir
}

func listLocalVideos() -> [LocalFile] {
    let dir = videosDir()
    let names = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
    var out: [LocalFile] = []
    for n in names where !n.hasPrefix(".") {
        let u = dir.appendingPathComponent(n)
        let attrs = try? FileManager.default.attributesOfItem(atPath: u.path)
        let size = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
        out.append(LocalFile(name: n, url: u, bytes: size))
    }
    return out.sorted { $0.name < $1.name }
}

struct LocalVideoView: View {
    @State private var files: [LocalFile] = []
    @State private var importing = false
    @State private var playing: PlayTarget?
    @State private var toast = ""

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 10) {
                if files.isEmpty {
                    Spacer()
                    VStack(spacing: 10) {
                        Image(systemName: "square.and.arrow.down").font(.system(size: 38)).foregroundStyle(Theme.dim)
                        Text("还没导入视频").font(.footnote).foregroundStyle(Theme.dim)
                        Text("点下面的按钮从「文件」里选，导进来的会留在 App 里")
                            .font(.system(size: 11)).foregroundStyle(Theme.dim)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 40)
                    Spacer()
                } else {
                    List {
                        ForEach(files) { f in
                            Button {
                                playing = PlayTarget(url: f.url.absoluteString, title: f.name, referer: nil)
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "play.circle.fill")
                                        .font(.system(size: 22))
                                        .foregroundStyle(Theme.green)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(f.name).font(.footnote).foregroundStyle(Theme.text).lineLimit(1)
                                        Text(f.sizeText).font(.system(size: 10)).foregroundStyle(Theme.dim)
                                    }
                                }
                            }
                            .listRowBackground(Theme.card)
                        }
                        .onDelete { idx in
                            for i in idx {
                                try? FileManager.default.removeItem(at: files[i].url)
                            }
                            reload()
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }

                Button {
                    importing = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus.circle.fill")
                        Text("从「文件」导入视频")
                    }
                    .font(.footnote.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.green.opacity(0.18)))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.green.opacity(0.5), lineWidth: 1))
                    .foregroundStyle(Theme.text)
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 12)

                if !toast.isEmpty {
                    Text(toast).font(.footnote).foregroundStyle(Theme.gold)
                }
            }
        }
        .navigationTitle("本地视频")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { reload() }
        .fullScreenCover(item: $playing) { t in
            PlayerScreen(target: t)
        }
        .fileImporter(isPresented: $importing,
                      allowedContentTypes: [.movie, .mpeg4Movie, .quickTimeMovie, .video],
                      allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                if let src = urls.first { importOne(src) }
            case .failure(let e):
                toast = "选文件失败：\(e.localizedDescription)"
            }
        }
    }

    private func reload() {
        files = listLocalVideos()
    }

    private func importOne(_ src: URL) {
        let got = src.startAccessingSecurityScopedResource()
        defer { if got { src.stopAccessingSecurityScopedResource() } }
        let dst = videosDir().appendingPathComponent(src.lastPathComponent)
        do {
            if FileManager.default.fileExists(atPath: dst.path) {
                try FileManager.default.removeItem(at: dst)
            }
            try FileManager.default.copyItem(at: src, to: dst)
            toast = "已导入 \(src.lastPathComponent)"
            reload()
        } catch {
            toast = "导入失败：\(error.localizedDescription)"
        }
    }
}
