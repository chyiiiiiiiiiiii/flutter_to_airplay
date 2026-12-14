import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_to_airplay/flutter_to_airplay.dart';

void main() {
  test('parses each native message', () {
    expect(
      AVPlayerPlaybackEvent.fromMap({'event': 'firstFrame'}),
      isA<AVPlayerFirstFrame>(),
    );
    expect(
      AVPlayerPlaybackEvent.fromMap(
          {'event': 'buffering', 'isBuffering': true}),
      isA<AVPlayerBuffering>()
          .having((e) => e.isBuffering, 'isBuffering', true),
    );
    expect(
      AVPlayerPlaybackEvent.fromMap({'event': 'completed'}),
      isA<AVPlayerCompleted>(),
    );
    expect(
      AVPlayerPlaybackEvent.fromMap({
        'event': 'error',
        'errorType': 'item_failed',
      }),
      isA<AVPlayerError>()
          .having((e) => e.errorType, 'errorType', 'item_failed'),
    );
    expect(
      AVPlayerPlaybackEvent.fromMap({
        'event': 'videoSize',
        'width': 1280,
        'height': 720,
      }),
      isA<AVPlayerVideoSize>()
          .having((e) => e.width, 'width', 1280)
          .having((e) => e.height, 'height', 720),
    );
  });

  test('ignores unknown or malformed messages', () {
    expect(AVPlayerPlaybackEvent.fromMap(null), isNull);
    expect(AVPlayerPlaybackEvent.fromMap('firstFrame'), isNull);
    expect(AVPlayerPlaybackEvent.fromMap({'event': 'rateChanged'}), isNull);
    expect(AVPlayerPlaybackEvent.fromMap({'event': 'buffering'}), isNull);
    expect(AVPlayerPlaybackEvent.fromMap({'event': 'videoSize', 'width': 1}),
        isNull);
  });

  test('asks the native side to observe only when someone listens', () {
    const silent = FlutterAVPlayerView(urlString: 'https://example.com/v.mp4');
    final listening = FlutterAVPlayerView(
      urlString: 'https://example.com/v.mp4',
      onPlaybackEvent: (_) {},
    );

    expect(silent.getCreateParams()['reportPlaybackEvents'], false);
    expect(listening.getCreateParams()['reportPlaybackEvents'], true);
    expect(
      FlutterAVPlayerView.playbackEventChannelName(3),
      'flutter_to_airplay/avplayer_events/3',
    );
  });
}
