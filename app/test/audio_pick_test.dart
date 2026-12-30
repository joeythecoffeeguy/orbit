import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/viewer/media_tracks.dart';

MediaTrack _track(int index,
        {String? language,
        String? label,
        bool on = false,
        bool plays = true}) =>
    MediaTrack(
      index: index,
      groupIndex: index,
      trackIndex: 0,
      selected: on,
      supported: plays,
      language: language,
      label: label,
    );

void main() {
  test('the track tagged with the wanted language is picked', () {
    final tracks = [
      _track(0, language: 'hin', on: true),
      _track(1, language: 'eng'),
    ];
    expect(pickAudioTrack(tracks, 'en', 'Film.mkv')?.index, 1);
  });

  test('nothing changes when the right language already plays', () {
    final tracks = [
      _track(0, language: 'en', on: true),
      _track(1, language: 'hi'),
    ];
    expect(pickAudioTrack(tracks, 'en', 'Film.mkv'), isNull);
    expect(pickAudioTrack(tracks, '', 'Film.mkv'), isNull);
  });

  test('a track title names the language when the tag does not', () {
    final tracks = [
      _track(0, label: 'Hindi DD 5.1', on: true),
      _track(1, label: 'ENG 5.1'),
    ];
    expect(pickAudioTrack(tracks, 'en', 'Film.mkv')?.index, 1);
  });

  test('a commentary track is passed over', () {
    final tracks = [
      _track(0, language: 'hi', on: true),
      _track(1, language: 'en', label: 'Director commentary'),
      _track(2, language: 'en'),
    ];
    expect(pickAudioTrack(tracks, 'en', 'Film.mkv')?.index, 2);
  });

  test('untagged tracks follow the order of languages in the file name', () {
    final tracks = [_track(0, on: true), _track(1)];
    expect(
      pickAudioTrack(tracks, 'en', 'Film.2019.1080p.Hindi-English.x264.mkv')
          ?.index,
      1,
    );
    expect(
      pickAudioTrack(tracks, 'en', 'Film.2019.Dual.Audio.Hin.Eng.mkv')?.index,
      1,
    );
    // The name lists three languages for two tracks: too unsure to act on.
    expect(
      pickAudioTrack(tracks, 'en', 'Film.Hindi.Tamil.English.mkv'),
      isNull,
    );
    expect(pickAudioTrack(tracks, 'en', 'Film.mkv'), isNull);
  });

  test('a track the phone cannot play is not switched to', () {
    final tracks = [
      _track(0, language: 'fr', on: true),
      _track(1, language: 'en', plays: false),
    ];
    expect(pickAudioTrack(tracks, 'en', 'Film.mkv'), isNull);
  });

  test('a file without the wanted language is left alone', () {
    final tracks = [
      _track(0, language: 'hi', on: true),
      _track(1, language: 'ta'),
    ];
    expect(pickAudioTrack(tracks, 'en', 'Film.Hindi.Tamil.mkv'), isNull);
  });
}
