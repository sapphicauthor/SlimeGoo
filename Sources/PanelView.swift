import SwiftUI

struct PanelView: View {
    static let width: CGFloat = 310
    @ObservedObject var slime: Slime

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("SlimeGoo").font(.headline)
                Spacer()
                Text("\(Fmt.bytes(slime.free)) free").monospacedDigit().foregroundStyle(.secondary)
            }
            ProgressView(value: slime.total > 0 ? Double(slime.total - slime.free) / Double(slime.total) : 0)

            VStack(alignment: .leading, spacing: 9) {
                ForEach(Target.allCases) { t in
                    row(t)
                    if t == .developer && slime.showDev { devList }
                }
            }

            if slime.aerialsInUse { aerialNote }

            Divider()

            HStack {
                Button("Clean now") { slime.clean(Target.allCases.filter(slime.isOn)) }
                    .disabled(slime.busy || !slime.anyOn)
                if slime.busy { ProgressView().controlSize(.small) }
                Spacer()
                Text(slime.status).font(.caption).foregroundStyle(.secondary)
            }
            if slime.trashed > 0 {
                Text("\(Fmt.bytes(slime.trashed)) is in the Trash. Empty the Trash to free that space.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text("Checked items also clean at launch, every hour, and when space runs low.")
                .font(.caption2)
                .foregroundStyle(.tertiary)

            Divider()

            HStack {
                Toggle("Open at login", isOn: $slime.opensAtLogin).toggleStyle(SlimeToggleStyle())
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }.buttonStyle(.borderless)
            }
        }
        .padding(14)
        .frame(width: Self.width)
    }

    private func row(_ t: Target) -> some View {
        let paused = t == .wallpaper && slime.aerialsInUse
        return HStack(spacing: 6) {
            Toggle(isOn: Binding(get: { slime.isOn(t) }, set: { slime.set(t, $0) })) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(t.title)
                    Text(paused ? "Paused while aerials are on" : t.detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(SlimeToggleStyle())
            .help(t.help)
            Spacer(minLength: 4)
            Text(Fmt.bytes(slime.sizes[t] ?? 0)).monospacedDigit().foregroundStyle(.secondary)
            if t == .developer {
                Button {
                    withAnimation(.snappy) { slime.showDev.toggle() }
                } label: {
                    Image(systemName: "chevron.right").rotationEffect(.degrees(slime.showDev ? 90 : 0))
                }
                .buttonStyle(.borderless)
                .help("Review each cache")
            }
            Button { slime.clean([t]) } label: { Image(systemName: "trash") }
                .buttonStyle(.borderless)
                .disabled(slime.busy || paused || (slime.sizes[t] ?? 0) == 0)
                .help(paused ? "Turn off aerials first, or macOS downloads them again" : "Clean \(t.title.lowercased()) now")
        }
    }

    /// Every developer cache with its age; delete any one by hand.
    private var devList: some View {
        VStack(alignment: .leading, spacing: 5) {
            if slime.devItems.isEmpty {
                Text("No developer caches right now")
            }
            ForEach(slime.devItems) { item in
                HStack(spacing: 6) {
                    Text(item.name).lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 4)
                    Text(item.inUse ? "in use" : Fmt.age(item.lastUsed))
                    Text(Fmt.bytes(item.size)).monospacedDigit().frame(width: 58, alignment: .trailing)
                    Button { slime.deleteDev(item.id) } label: { Image(systemName: "trash") }
                        .buttonStyle(.borderless)
                        .disabled(slime.busy || item.inUse || item.size == 0)
                        .help(item.inUse ? "In use right now" : "Delete \(item.name)")
                }
            }
            Text("Download caches only. Projects and installed tools are never touched.")
                .foregroundStyle(.tertiary)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.leading, 25)
    }

    /// Plain-language help to stop macOS downloading aerials, with a button to the right setting.
    private var aerialNote: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Your screen saver keeps downloading aerial videos. To stop it:")
            VStack(alignment: .leading, spacing: 2) {
                Text("1.  Click Open Settings below")
                Text("2.  Click the **Screen Saver…** button")
                Text("3.  Under **Screen Savers**, pick **Hello** or **Drift**")
            }
            .padding(.leading, 4)
            HStack(spacing: 8) {
                Button("Open Settings") { slime.openScreenSaverSettings() }
                    .controlSize(.small)
                if slime.watchingAerials {
                    ProgressView().controlSize(.mini)
                    Text("Waiting for the change…").foregroundStyle(.tertiary)
                }
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }
}
