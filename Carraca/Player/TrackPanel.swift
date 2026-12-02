import SwiftUI

/// Audio, subtítulos y sincronización dentro del reproductor.
/// Es un panel propio (como la lista de canales) y no un `Menu`: un menú de sistema se cerraba solo si la lista
/// era larga (los controles se esconden a los 4 s y el reproductor se repinta varias veces por segundo)
/// y desplazarse hacia abajo hacía cosas raras. Aquí se desplaza con calma y no se cierra hasta que se pide.
struct TrackPanel: View {
    @ObservedObject var vlc: VLCController
    let onClose: () -> Void

    var body: some View {
        let audio = vlc.audioTracks
        let subs = vlc.subtitleTracks
        let currentAudio = vlc.currentAudio
        let currentSub = vlc.currentSubtitle
        ZStack(alignment: .trailing) {
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: onClose)
            VStack(spacing: 10) {
                HStack {
                    Text("Audio y subtítulos").font(.headline)
                    Spacer()
                    Button(action: onClose) {
                        Image(systemName: "xmark").font(.subheadline.bold()).padding(8)
                            .background(Color.white.opacity(0.12), in: Circle())
                            .hitTarget()
                    }
                    .accessibilityLabel("Cerrar")
                }
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        if !audio.isEmpty {
                            header("Audio")
                            ForEach(audio) { t in
                                row(t.name, selected: t.id == currentAudio) {
                                    vlc.setAudio(t.id)
                                    PlaybackPrefs.remember(audio: t, among: audio)
                                }
                            }
                        }
                        if !subs.isEmpty {
                            header("Subtítulos")
                            ForEach(subs) { t in
                                row(t.name, selected: t.id == currentSub) {
                                    vlc.setSubtitle(t.id)
                                    PlaybackPrefs.remember(subtitle: t, among: subs)
                                }
                            }
                        }
                        header("Sincronizar")
                        syncRow("Subtítulos", ms: vlc.subtitleDelayMs, step: 500) { vlc.subtitleDelayMs = $0 }
                        syncRow("Audio", ms: vlc.audioDelayMs, step: 100) { vlc.audioDelayMs = $0 }
                    }
                    .padding(.bottom, 16)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .frame(width: 340)
            .frame(maxHeight: .infinity)
            .background(.ultraThinMaterial, ignoresSafeAreaEdges: [.top, .bottom, .trailing])
            .environment(\.colorScheme, .dark)
        }
        .foregroundStyle(.white)
        .gesture(DragGesture(minimumDistance: 30).onEnded { v in
            if v.translation.width > 60, abs(v.translation.width) > abs(v.translation.height) { onClose() }
        })
    }

    private func header(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white.opacity(0.6))
            .padding(.horizontal, 8)
            .padding(.top, 10)
            .padding(.bottom, 4)
    }

    private func row(_ name: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(name)
                    .font(.subheadline.weight(selected ? .bold : .regular))
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                Spacer(minLength: 0)
                if selected { Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(Color.accentColor) }
            }
            .padding(.horizontal, 8).padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 10).fill(selected ? Color.accentColor.opacity(0.3) : Color.clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func syncRow(_ title: String, ms: Int, step: Int, set: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline)
                Text(Self.delayText(ms)).font(.caption).foregroundStyle(.white.opacity(0.7))
            }
            Spacer(minLength: 0)
            stepButton("minus", label: "Adelantar") { set(ms - step) }
            stepButton("plus", label: "Retrasar") { set(ms + step) }
            Button("Restablecer") { set(0) }
                .font(.caption)
                .disabled(ms == 0)
        }
        .padding(.horizontal, 8).padding(.vertical, 6)
    }

    private func stepButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.subheadline.bold()).padding(8)
                .background(Color.white.opacity(0.12), in: Circle())
                .hitTarget()
        }
        .accessibilityLabel(label)
    }

    private static func delayText(_ ms: Int) -> String {
        ms == 0 ? "0 s" : String(format: "%+.1f s", Double(ms) / 1000).replacingOccurrences(of: ".", with: ",")
    }
}
