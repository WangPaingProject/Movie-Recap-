import 'scene.dart';
import 'subtitle.dart';

class RecapProject {
  String id;
  String movieTitle;
  String sourcePath;
  List<Scene> scenes;
  List<Subtitle> subtitles;
  int speakerId;
  int fontStyle;
  int transition;
  String? logoPath;
  bool editingSubtitle;
  Duration playhead;

  RecapProject({
    required this.id,
    required this.movieTitle,
    required this.sourcePath,
    List<Scene>? scenes,
    List<Subtitle>? subtitles,
    this.speakerId = 0,
    this.fontStyle = 0,
    this.transition = 0,
    this.logoPath,
    this.editingSubtitle = false,
    this.playhead = Duration.zero,
  })  : scenes = scenes ?? [],
        subtitles = subtitles ?? [];

  void updateSubtitle(Subtitle s) {
    final i = subtitles.indexWhere((x) => x.index == s.index);
    if (i >= 0) subtitles[i] = s;
  }

  List<Subtitle> get activeSubtitles => subtitles
      .where((s) =>
          playhead.inMilliseconds >= s.start.inMilliseconds &&
          playhead.inMilliseconds <= s.end.inMilliseconds)
      .toList();

  double get totalDuration =>
      scenes.fold(0.0, (sum, s) => sum + s.duration);
}