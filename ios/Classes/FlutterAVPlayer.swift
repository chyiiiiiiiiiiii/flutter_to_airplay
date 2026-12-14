//
//  FlutterAVPlayer.swift
//  flutter_to_airplay
//
//  Created by Junaid Rehmat on 22/08/2020.
//

import Foundation
import AVKit
import AVFoundation
import MediaPlayer
import Flutter

class FlutterAVPlayer: NSObject, FlutterPlatformView {
    private var _flutterAVPlayerViewController : AVPlayerViewController;

    private var looper : AVPlayerLooper?
    private var playerItem: AVPlayerItem?
    private var playbackEvents: PlaybackEventReporter?

    init(frame:CGRect,
          viewIdentifier: CLongLong,
          arguments: Dictionary<String, Any>,
          binaryMessenger: FlutterBinaryMessenger) {
        let autoLoop = arguments["autoLoop"] as? Bool ?? false

        _flutterAVPlayerViewController = AVPlayerViewController()
        _flutterAVPlayerViewController.viewDidLoad()

        let queuePlayer = AVQueuePlayer()

        if let urlString = arguments["url"] {
            let url = URL(string: urlString as! String)!
            playerItem = AVPlayerItem(url: url)
        } else if let filePath = arguments["file"] {
            let item = AVPlayerItem(url: URL(string: filePath as! String)!)
            _flutterAVPlayerViewController.player = AVPlayer(playerItem: item)
        }
        else if let filePath = arguments["asset"] {
            let appDelegate = UIApplication.shared.delegate as! FlutterAppDelegate
            if let window = appDelegate.window, let vc = window.rootViewController as? FlutterViewController {
                let lookUpKey = vc.lookupKey(forAsset: filePath as! String)

                if let path = Bundle.main.path(forResource: lookUpKey, ofType: nil) {
                    playerItem = AVPlayerItem(url: URL(fileURLWithPath: path))
                } else {
                    playerItem = AVPlayerItem(url: URL(fileURLWithPath: filePath as! String))
                }
            }
        }

        if let playerItem = playerItem {
            if (autoLoop){
                looper = AVPlayerLooper(player: queuePlayer, templateItem: playerItem)
                _flutterAVPlayerViewController.player = queuePlayer
            } else {
                _flutterAVPlayerViewController.player = AVPlayer(playerItem: playerItem)
            }

            _flutterAVPlayerViewController.player?.play()
        }

        if arguments["reportPlaybackEvents"] as? Bool ?? false,
           let player = _flutterAVPlayerViewController.player {
            playbackEvents = PlaybackEventReporter(
                player: player,
                playerViewController: _flutterAVPlayerViewController,
                reportsCompletion: !autoLoop,
                channel: FlutterEventChannel(
                    name: "flutter_to_airplay/avplayer_events/\(viewIdentifier)",
                    binaryMessenger: binaryMessenger))
        }
    }

    func view() -> UIView {
        // AVKit only shows its top controls (full screen, AirPlay, volume)
        // for a controller that sits in the view-controller tree; a bare
        // view loses them on the first layout change, such as a rotation.
        if _flutterAVPlayerViewController.parent == nil, let root = rootViewController() {
            root.addChild(_flutterAVPlayerViewController)
            _flutterAVPlayerViewController.didMove(toParent: root)
        }
        return _flutterAVPlayerViewController.view;
    }

    deinit {
        playbackEvents?.stop()
        _flutterAVPlayerViewController.willMove(toParent: nil)
        _flutterAVPlayerViewController.removeFromParent()
    }

    // The window that hosts Flutter, not whichever window is key: an alert
    // or no key window at all (cold start) would leave rotations unseen.
    private func rootViewController() -> UIViewController? {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
        return windows.first { $0.rootViewController is FlutterViewController }?.rootViewController
            ?? (UIApplication.shared.delegate as? FlutterAppDelegate)?.window?.rootViewController
            ?? windows.first { $0.isKeyWindow }?.rootViewController
    }

}

