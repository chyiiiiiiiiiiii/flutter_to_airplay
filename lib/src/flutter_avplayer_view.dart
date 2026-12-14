import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import 'avplayer_playback_event.dart';

/// This widget returns a UIView from swift with an AVPlayer inside,
/// it can be added as it is, or inside a Container to limit
/// and control its width and height.

class FlutterAVPlayerView extends StatefulWidget {
  const FlutterAVPlayerView({
    super.key,
    this.urlString,
    this.filePath,
    this.assetPath,
    this.autoLoop = false,
    this.onPlaybackEvent,
  }) : assert(urlString != null || filePath != null || assetPath != null);

  /// URL string for the video file, if the file is to be played from the network.
  final String? urlString;

  /// Asset name/path for the video file that needs to be played.
  final String? assetPath;

  /// File name/path for the video file that needs to be played from the Temporary or Document directory.
  final String? filePath;

  /// Boolean to enable/disable autoLoop
  final bool autoLoop;

  /// Called with each playback event of the native player: first frame,
  /// buffering, completion, errors and video size. When `null` the native
  /// side observes nothing.
  final ValueChanged<AVPlayerPlaybackEvent>? onPlaybackEvent;

  /// The channel a view with [viewId] sends its playback events on.
  static String playbackEventChannelName(int viewId) =>
      'flutter_to_airplay/avplayer_events/$viewId';

  /// This function packs the available parameters to be sent to native code.
  /// It will check for the URL first, if it is available, then it will be used,
  /// otherwise filePath will be used.
  /// It is preferred that only one of urlString or filePath is used at a time,
  /// if both are provided, application will prioritise urlString.
  Map<String, dynamic> getCreateParams() {
    final Map<String, dynamic> params = {
      'class': 'FlutterAVPlayerView',
    };

    params['url'] = urlString;
    params['file'] = filePath;
    params['asset'] = assetPath;
    params['autoLoop'] = autoLoop;
    params['reportPlaybackEvents'] = onPlaybackEvent != null;

    return params;
  }

  @override
  State<FlutterAVPlayerView> createState() => _FlutterAVPlayerViewState();
}

class _FlutterAVPlayerViewState extends State<FlutterAVPlayerView> {
  StreamSubscription<Object?>? _playbackEvents;

  void _onPlatformViewCreated(int viewId) {
    if (widget.onPlaybackEvent == null) return;
    _playbackEvents = EventChannel(
      FlutterAVPlayerView.playbackEventChannelName(viewId),
    ).receiveBroadcastStream().listen((message) {
      final event = AVPlayerPlaybackEvent.fromMap(message);
      if (event != null) widget.onPlaybackEvent?.call(event);
    });
  }

  @override
  void dispose() {
    unawaited(_playbackEvents?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return UiKitView(
      viewType:
          'flutter_avplayer_view', // This is the identifier that helps distinguish different views in the native code.
      creationParams: widget
          .getCreateParams(), // parameters to load the video in native code.
      creationParamsCodec:
          const StandardMessageCodec(), // messenger to decode message between flutter and native.
      onPlatformViewCreated: _onPlatformViewCreated,
    );
  }
}
