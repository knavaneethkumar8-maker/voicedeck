import SwiftUI
import AppKit

enum SidebarItem: Hashable { case library, playlist(UUID) }

func timeString(_ t: TimeInterval) -> String {
    let s = Int(t.rounded(.down)); return String(format: "%d:%02d", s / 60, s % 60)
}

struct ContentView: View {
    @Environment(Store.self) var store
    @Environment(Recorder.self) var recorder
    @Environment(Player.self) var player

    @State private var section: SidebarItem? = .library
    @State private var selection = Set<UUID>()
    @State private var confirmDelete = false
    @State private var showNewPlaylist = false
    @State private var newName = ""
    @State private var renameID: UUID?
    @State private var renameText = ""

    private var shown: [Recording] {
        if case .playlist(let id) = section { return store.recordings(in: id) }
        return store.recordings
    }
    private var currentPlaylistID: UUID? {
        if case .playlist(let id) = section { return id }; return nil
    }
    private var title: String {
        if let id = currentPlaylistID, let p = store.playlists.first(where: { $0.id == id }) { return p.name }
        return "All Recordings"
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $section) {
                Label("All Recordings", systemImage: "waveform").tag(SidebarItem.library)
                Section("Playlists") {
                    ForEach(store.playlists) { p in
                        Label(p.name, systemImage: "music.note.list")
                            .tag(SidebarItem.playlist(p.id))
                            .contextMenu {
                                Button("Delete Playlist", role: .destructive) {
                                    store.deletePlaylist(p.id); section = .library
                                }
                            }
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 220)
        } detail: {
            List(selection: $selection) {
                ForEach(shown) { r in
                    RecordingRow(r: r, active: player.current?.id == r.id, playing: player.isPlaying)
                }
                .onMove { from, to in
                    if let id = currentPlaylistID { store.move(in: id, from: from, to: to) }
                }
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
            .contextMenu(forSelectionType: UUID.self) { ids in menu(ids) } primaryAction: { ids in
                if let id = ids.first, let r = shown.first(where: { $0.id == id }) {
                    player.play(r, in: shown, store: store)
                }
            }
            .onDeleteCommand { if !selection.isEmpty { confirmDelete = true } }
            .overlay { if shown.isEmpty { ContentUnavailableView("No Recordings", systemImage: "mic.slash",
                         description: Text("Press New Recording to get started.")) } }
            .navigationTitle(title)
            .navigationSubtitle("\(shown.count) recordings")
            .toolbar {
                ToolbarItemGroup {
                    Button { showNewPlaylist = true } label: { Label("New Playlist", systemImage: "plus.rectangle.on.folder") }
                    Menu { playlistMenu(selection) } label: { Label("Add to Playlist", systemImage: "text.badge.plus") }
                        .disabled(selection.isEmpty)
                    ShareLink(items: store.urls(selection)) { Label("Share", systemImage: "square.and.arrow.up") }
                        .disabled(selection.isEmpty)
                    Button { export(selection) } label: { Label("Export", systemImage: "folder") }
                        .disabled(selection.isEmpty)
                    Button { confirmDelete = true } label: { Label("Delete", systemImage: "trash") }
                        .disabled(selection.isEmpty)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    if player.current != nil { Divider(); PlayerBar() }
                    Divider(); RecorderBar()
                }
                .background(.bar)
            }
        }
        .confirmationDialog("Delete \(selection.count) recording\(selection.count == 1 ? "" : "s")?",
                            isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let c = player.current, selection.contains(c.id) { player.stop() }
                store.delete(selection); selection = []
            }
        } message: { Text("This permanently removes the audio files.") }
        .alert("New Playlist", isPresented: $showNewPlaylist) {
            TextField("Name", text: $newName)
            Button("Create") {
                let id = store.createPlaylist(newName)
                if !selection.isEmpty { store.add(selection, to: id) }
                newName = ""
            }
            Button("Cancel", role: .cancel) { newName = "" }
        }
        .alert("Rename Recording", isPresented: Binding(get: { renameID != nil }, set: { if !$0 { renameID = nil } })) {
            TextField("Title", text: $renameText)
            Button("Rename") { if let id = renameID { store.rename(id, to: renameText) } }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Microphone access needed", isPresented: Binding(get: { recorder.denied }, set: { recorder.denied = $0 })) {
            Button("Open Settings") {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")!)
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    @ViewBuilder private func playlistMenu(_ ids: Set<UUID>) -> some View {
        ForEach(store.playlists) { p in Button(p.name) { store.add(ids, to: p.id) } }
        if !store.playlists.isEmpty { Divider() }
        Button("New Playlist…") { selection = ids; showNewPlaylist = true }
    }

    @ViewBuilder private func menu(_ ids: Set<UUID>) -> some View {
        if !ids.isEmpty {
            Button("Play") {
                if let r = shown.first(where: { ids.contains($0.id) }) { player.play(r, in: shown, store: store) }
            }
            Menu("Add to Playlist") { playlistMenu(ids) }
            if let pid = currentPlaylistID {
                Button("Remove from Playlist") { store.remove(ids, from: pid) }
            }
            Divider()
            Button("Export to Folder…") { export(ids) }
            ShareLink(items: store.urls(ids)) { Label("Share…", systemImage: "square.and.arrow.up") }
            if ids.count == 1, let id = ids.first, let r = store.recordings.first(where: { $0.id == id }) {
                Button("Rename…") { renameText = r.title; renameID = id }
            }
            Divider()
            Button("Delete", role: .destructive) { selection = ids; confirmDelete = true }
        }
    }

    private func export(_ ids: Set<UUID>) {
        let p = NSOpenPanel()
        p.canChooseDirectories = true; p.canChooseFiles = false; p.canCreateDirectories = true
        p.prompt = "Export"; p.message = "Choose a folder for \(ids.count) recording(s)"
        guard p.runModal() == .OK, let folder = p.url else { return }
        let out = store.export(ids, to: folder)
        NSWorkspace.shared.activateFileViewerSelecting(out)
    }
}

struct RecordingRow: View {
    let r: Recording, active: Bool, playing: Bool
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: active && playing ? "speaker.wave.2.fill" : "waveform")
                .foregroundStyle(active ? Color.accentColor : .secondary).frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(r.title).fontWeight(active ? .semibold : .regular)
                Text(r.date.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(timeString(r.duration)).monospacedDigit().foregroundStyle(.secondary)
        }
        .padding(.vertical, 3)
    }
}

struct RecorderBar: View {
    @Environment(Recorder.self) var rec
    @Environment(Store.self) var store
    var body: some View {
        HStack(spacing: 14) {
            if rec.state == .idle {
                Spacer()
                Button { rec.start() } label: { Label("New Recording", systemImage: "record.circle.fill") }
                    .buttonStyle(.borderedProminent).tint(.red).controlSize(.large)
                Spacer()
            } else {
                let paused = rec.state == .paused
                Circle().fill(paused ? .orange : .red).frame(width: 10, height: 10)
                Text(timeString(rec.elapsed)).font(.title2.weight(.semibold).monospacedDigit())
                Text(paused ? "Paused" : "Recording").foregroundStyle(.secondary)
                LevelMeter(level: paused ? 0 : rec.level).frame(width: 120, height: 8)
                Spacer()
                Button { paused ? rec.resume() : rec.pause() } label: {
                    Label(paused ? "Resume" : "Pause", systemImage: paused ? "mic.fill" : "pause.fill")
                }.controlSize(.large)
                Button(role: .destructive) { rec.discard() } label: { Label("Discard", systemImage: "trash") }
                    .controlSize(.large)
                Button {
                    if let r = rec.finish() { store.importRecording(tempURL: r.url, duration: r.duration) }
                } label: { Label("Save", systemImage: "checkmark.circle.fill") }
                    .buttonStyle(.borderedProminent).controlSize(.large)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }
}

struct LevelMeter: View {
    let level: Float
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule().fill(Color.accentColor).frame(width: g.size.width * CGFloat(min(level, 1)))
                    .animation(.linear(duration: 0.05), value: level)
            }
        }
    }
}

struct PlayerBar: View {
    @Environment(Player.self) var player
    var body: some View {
        HStack(spacing: 12) {
            Button { player.previous() } label: { Image(systemName: "backward.fill") }.buttonStyle(.borderless)
            Button { player.toggle() } label: { Image(systemName: player.isPlaying ? "pause.fill" : "play.fill").frame(width: 18) }
                .buttonStyle(.borderless).font(.title3)
            Button { player.next() } label: { Image(systemName: "forward.fill") }.buttonStyle(.borderless)
            Text(player.current?.title ?? "").lineLimit(1).frame(maxWidth: 220, alignment: .leading)
            Text(timeString(player.time)).monospacedDigit().foregroundStyle(.secondary)
            Slider(value: Binding(get: { player.time }, set: { player.seek($0) }), in: 0...max(player.duration, 0.01))
            Text(timeString(player.duration)).monospacedDigit().foregroundStyle(.secondary)
            Button { player.stop() } label: { Image(systemName: "xmark.circle.fill") }.buttonStyle(.borderless)
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
    }
}
