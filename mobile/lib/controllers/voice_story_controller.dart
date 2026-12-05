import 'package:flutter/foundation.dart';
import 'package:adera_mobile/models/media.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/services/transcription_service.dart';

/// Her saved voice stories: list, rename, words on paper, share, delete.
class VoiceStoryController extends ChangeNotifier {
  VoiceStoryController({TranscriptionService? stt}) : _stt = stt ?? TranscriptionService();
  final TranscriptionService _stt;
  List<VoiceStory> stories = [];
  bool loading = false;
  bool failed = false;

  Future<void> load() async {
    loading = true;
    failed = false;
    notifyListeners();
    try {
      stories = (await Api.instance.voiceStories()).map((e) => VoiceStory.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      failed = true;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> delete(int id) async {
    await Api.instance.deleteVoiceStory(id);
    await load();
  }

  Future<VoiceStory> setTranscript(int id, String text) async =>
      VoiceStory.fromJson(await Api.instance.setTranscript(id, text));

  Future<({bool available, VoiceStory? story})> tryTranscribe(int id) async {
    final r = await _stt.transcribe(id);
    return (available: r.available, story: r.story == null ? null : VoiceStory.fromJson(r.story!));
  }

  Future<String> share(int id, int providerId) => Api.instance.shareVoiceStory(id, providerId);
}
