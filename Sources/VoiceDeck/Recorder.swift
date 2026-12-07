import AVFoundation

@Observable
final class Recorder: NSObject {
    enum State { case idle, recording, paused }
    var state: State = .idle
    var elapsed: TimeInterval = 0
    var level: Float = 0
    var denied = false

    @ObservationIgnored private var rec: AVAudioRecorder?
    @ObservationIgnored private var timer: Timer?

    func start() {
        AVCaptureDevice.requestAccess(for: .audio) { ok in
            DispatchQueue.main.async { ok ? self.begin() : (self.denied = true) }
        }
    }

    private func begin() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 128_000]
        guard let r = try? AVAudioRecorder(url: url, settings: settings) else { return }
        r.isMeteringEnabled = true
        r.record()
        rec = r; state = .recording; elapsed = 0
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            guard let self, let r = self.rec else { return }
            r.updateMeters()
            self.elapsed = r.currentTime
            self.level = max(0, (r.averagePower(forChannel: 0) + 60) / 60)
        }
    }

    func pause()  { rec?.pause();  state = .paused }
    func resume() { rec?.record(); state = .recording }

    /// Stop and keep the file.
    func finish() -> (url: URL, duration: TimeInterval)? {
        guard let r = rec else { return nil }
        let d = r.currentTime, u = r.url
        r.stop(); reset()
        return (u, d)
    }

    /// Stop and throw the audio away.
    func discard() {
        rec?.stop(); rec?.deleteRecording(); reset()
    }

    private func reset() {
        timer?.invalidate(); timer = nil; rec = nil
        state = .idle; elapsed = 0; level = 0
    }
}
