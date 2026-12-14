/// A playback event reported by the native AVPlayer behind
/// `FlutterAVPlayerView`.
sealed class AVPlayerPlaybackEvent {
  const AVPlayerPlaybackEvent();

  /// Parses one message from the per-view event channel; `null` for a
  /// message this version does not know.
  static AVPlayerPlaybackEvent? fromMap(Object? message) {
    if (message is! Map) return null;
    switch (message['event']) {
      case 'firstFrame':
        return const AVPlayerFirstFrame();
      case 'buffering':
        final isBuffering = message['isBuffering'];
        return isBuffering is bool ? AVPlayerBuffering(isBuffering) : null;
      case 'completed':
        return const AVPlayerCompleted();
      case 'error':
        final errorType = message['errorType'];
        return errorType is String ? AVPlayerError(errorType) : null;
      case 'videoSize':
        final width = message['width'];
        final height = message['height'];
        return width is int && height is int
            ? AVPlayerVideoSize(width: width, height: height)
            : null;
    }
    return null;
  }
}

/// The player view is ready to display its first frame
/// (`AVPlayerViewController.isReadyForDisplay`).
class AVPlayerFirstFrame extends AVPlayerPlaybackEvent {
  const AVPlayerFirstFrame();
}

/// The player started or stopped waiting for data while asked to play
/// (`timeControlStatus` `.waitingToPlayAtSpecifiedRate` because of
/// `.toMinimizeStalls`, then `.playing` or `.paused`).
class AVPlayerBuffering extends AVPlayerPlaybackEvent {
  const AVPlayerBuffering(this.isBuffering);

  final bool isBuffering;
}

/// The item played to its end (`AVPlayerItemDidPlayToEndTime`). Never sent
/// with `autoLoop`, where playback does not end.
class AVPlayerCompleted extends AVPlayerPlaybackEvent {
  const AVPlayerCompleted();
}

/// Playback failed. [errorType] is one of `item_failed`, `player_failed` or
/// `failed_to_play_to_end`; the error message is never sent.
class AVPlayerError extends AVPlayerPlaybackEvent {
  const AVPlayerError(this.errorType);

  final String errorType;
}

/// The item's presentation size in pixels, once known and when it changes.
class AVPlayerVideoSize extends AVPlayerPlaybackEvent {
  const AVPlayerVideoSize({required this.width, required this.height});

  final int width;
  final int height;
}
