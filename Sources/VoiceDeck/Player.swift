import AVFoundation

@Observable
final class Player: NSObject, AVAudioPlayerDelegate {
    var current: Recording?
    var isPlaying = false
    var time: TimeInterval = 0
    var duration: TimeInterval = 0

    @ObservationIgnored private var ap: AVAudioPlayer?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var queue: [Recording] = []
    @ObservationIgnored private var store: Store?

    func play(_ r: Recording, in list: [Recording], store: Store) {
        self.store = store; queue = list; start(r)
    }

    private func start(_ r: Recording) {
        guard let store, let p = try? AVAudioPlayer(contentsOf: store.url(for: r)) else { return }
        ap?.stop(); ap = p; p.delegate = self; p.play()
        current = r; duration = p.duration; isPlaying = true
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.time = self?.ap?.currentTime ?? 0
        }
    }

    func toggle() {
        guard let ap else { return }
        if ap.isPlaying { ap.pause(); isPlaying = false } else { ap.play(); isPlaying = true }
    }
    func seek(_ t: TimeInterval) { ap?.currentTime = t; time = t }

    func next() {
        guard let c = current, let i = queue.firstIndex(where: { $0.id == c.id }), i + 1 < queue.count
        else { stop(); return }
        start(queue[i + 1])
    }
    func previous() {
        if time > 3 { seek(0); return }
        guard let c = current, let i = queue.firstIndex(where: { $0.id == c.id }), i > 0 else { seek(0); return }
        start(queue[i - 1])
    }
    func stop() {
        ap?.stop(); ap = nil; current = nil; isPlaying = false; time = 0
        timer?.invalidate(); timer = nil
    }

    func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully: Bool) {
        DispatchQueue.main.async { self.next() }
    }
}
