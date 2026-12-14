//
//  PlaybackEventReporter.swift
//  flutter_to_airplay
//

import AVKit
import AVFoundation
import Flutter

/// Observes one player and sends its playback events to Dart over a
/// per-view event channel. Events sent before Dart listens are queued.
class PlaybackEventReporter: NSObject, FlutterStreamHandler {
    private let player: AVPlayer
    private let reportsCompletion: Bool
    private let channel: FlutterEventChannel
    private var observations: [NSKeyValueObservation] = []
    private var notificationObservers: [NSObjectProtocol] = []
    private var sink: FlutterEventSink?
    private var pending: [[String: Any]] = []
    private var isBuffering = false
    private var hasRenderedFirstFrame = false
    private var lastSize = CGSize.zero

    init(player: AVPlayer,
         playerViewController: AVPlayerViewController,
         reportsCompletion: Bool,
         channel: FlutterEventChannel) {
        self.player = player
        self.reportsCompletion = reportsCompletion
        self.channel = channel
        super.init()
        channel.setStreamHandler(self)
        observe(player: player, playerViewController: playerViewController)
    }

    /// Removes every observer and releases the channel; the player view
    /// calls this when it goes away.
    func stop() {
        observations.forEach { $0.invalidate() }
        observations.removeAll()
        notificationObservers.forEach { NotificationCenter.default.removeObserver($0) }
        notificationObservers.removeAll()
        channel.setStreamHandler(nil)
        sink = nil
        pending.removeAll()
    }

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        sink = events
        pending.forEach { events($0) }
        pending.removeAll()
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        sink = nil
        return nil
    }

    private func observe(player: AVPlayer, playerViewController: AVPlayerViewController) {
        observations = [
            playerViewController.observe(\.isReadyForDisplay, options: [.initial, .new]) { [weak self] controller, _ in
                guard controller.isReadyForDisplay else { return }
                self?.onMain { $0.firstFrameRendered() }
            },
            player.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
                self?.onMain { $0.waitingChanged(player) }
            },
            player.observe(\.reasonForWaitingToPlay, options: [.new]) { [weak self] player, _ in
                self?.onMain { $0.waitingChanged(player) }
            },
            player.observe(\.status, options: [.new]) { [weak self] player, _ in
                guard player.status == .failed else { return }
                self?.onMain { $0.send(["event": "error", "errorType": "player_failed"]) }
            },
            player.observe(\.currentItem?.status, options: [.initial, .new]) { [weak self] player, _ in
                guard player.currentItem?.status == .failed else { return }
                self?.onMain { $0.send(["event": "error", "errorType": "item_failed"]) }
            },
            player.observe(\.currentItem?.presentationSize, options: [.initial, .new]) { [weak self] player, _ in
                guard let size = player.currentItem?.presentationSize else { return }
                self?.onMain { $0.videoSize(size) }
            },
        ]

        let center = NotificationCenter.default
        notificationObservers = [
            center.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main) { [weak self] note in
                guard let self = self, self.reportsCompletion, self.isCurrentItem(note.object) else { return }
                self.send(["event": "completed"])
            },
            center.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: nil, queue: .main) { [weak self] note in
                guard let self = self, self.isCurrentItem(note.object) else { return }
                self.send(["event": "error", "errorType": "failed_to_play_to_end"])
            },
        ]
    }

    private func isCurrentItem(_ object: Any?) -> Bool {
        guard let item = object as? AVPlayerItem else { return false }
        return item === player.currentItem
    }

    private func firstFrameRendered() {
        guard !hasRenderedFirstFrame else { return }
        hasRenderedFirstFrame = true
        send(["event": "firstFrame"])
    }

    // Only waiting to avoid a stall is buffering; `.evaluatingBufferingRate`
    // and `.noItemToPlay` (between looped items) are not.
    private func waitingChanged(_ player: AVPlayer) {
        buffering(player.timeControlStatus == .waitingToPlayAtSpecifiedRate
            && player.reasonForWaitingToPlay == .toMinimizeStalls)
    }

    private func buffering(_ value: Bool) {
        guard value != isBuffering else { return }
        isBuffering = value
        send(["event": "buffering", "isBuffering": value])
    }

    private func videoSize(_ size: CGSize) {
        guard size.width > 0, size.height > 0, size != lastSize else { return }
        lastSize = size
        send(["event": "videoSize", "width": Int(size.width), "height": Int(size.height)])
    }

    private func send(_ event: [String: Any]) {
        if let sink = sink {
            sink(event)
        } else {
            pending.append(event)
        }
    }

    // KVO can call back on any thread; the event sink and this object's
    // state are used on the main thread only.
    private func onMain(_ work: @escaping (PlaybackEventReporter) -> Void) {
        if Thread.isMainThread {
            work(self)
        } else {
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                work(self)
            }
        }
    }
}
