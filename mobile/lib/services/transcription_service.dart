import 'package:adera_mobile/services/api.dart';

/// Optional "write it down for me". Never required, never replaces the audio, always editable.
/// The server tells us honestly when no engine is connected.
class TranscriptionService {
  Future<({bool available, String? message, Map<String, dynamic>? story})> transcribe(int storyId) async {
    final r = await Api.instance.transcribe(storyId);
    return (
      available: r['available'] == true,
      message: r['message'] as String?,
      story: r['story'] == null ? null : Map<String, dynamic>.from(r['story'] as Map),
    );
  }
}
