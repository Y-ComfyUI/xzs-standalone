import SwiftUI
import AVKit

struct PlayTarget: Identifiable {
    let id = UUID()
    var url: String
    var title: String
    var referer: String?
}

struct PlayerScreen: View {
    let target: PlayTarget

    @Environment(\.dismiss) private var dismiss
    @State private var player = AVPlayer()
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VideoPlayer(player: player)
                .ignoresSafeArea()

            VStack {
                HStack(spacing: 10) {
                    Button {
                        player.pause()
                        dismiss()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                            Text("返回")
                        }
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color.black.opacity(0.55)))
                        .overlay(Capsule().stroke(Color.white.opacity(0.15), lineWidth: 1))
                        .foregroundStyle(.white)
                    }
                    Spacer()
                    Text(target.title)
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(1)
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)

                Spacer()

                if let e = errorText {
                    Text(e)
                        .font(.footnote)
                        .foregroundStyle(Theme.red)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.6)))
                        .padding(.bottom, 24)
                }
            }
        }
        .onAppear { start() }
        .onDisappear { player.pause() }
    }

    private func start() {
        guard let url = URL(string: target.url) else {
            errorText = "播放地址不对"
            return
        }
        var headers: [String: String] = ["User-Agent": APP_UA]
        if let ref = target.referer, !ref.isEmpty { headers["Referer"] = ref }
        let opts: [String: Any] = ["AVURLAssetHTTPHeaderFieldsKey": headers]
        let asset = AVURLAsset(url: url, options: opts)
        player.replaceCurrentItem(with: AVPlayerItem(asset: asset))
        player.play()
    }
}
