/// What the server tells us about one recording. The audio itself is never part of a model.
class RecordingMetadata {
  RecordingMetadata.fromJson(Map<String, dynamic> j)
      : id = j['id'] as int,
        title = (j['title'] ?? '') as String,
        notes = (j['notes'] ?? '') as String,
        createdAt = DateTime.tryParse((j['created_at'] ?? '') as String) ?? DateTime.now(),
        durationMs = (j['duration_ms'] ?? 0) as int,
        sizeBytes = (j['size_bytes'] ?? 0) as int,
        language = (j['language'] ?? 'en') as String,
        mime = (j['mime'] ?? 'audio/webm') as String,
        uploadStatus = (j['upload_status'] ?? '') as String,
        encryptionStatus = (j['encryption_status'] ?? '') as String,
        integrityStatus = (j['integrity_status'] ?? '') as String,
        privacyStatus = (j['privacy_status'] ?? 'private') as String,
        transcript = j['transcript'] as String?,
        transcriptSource = j['transcript_source'] as String?;

  final int id;
  final String title;
  final String notes;
  final DateTime createdAt;
  final int durationMs;
  final int sizeBytes;
  final String language;
  final String mime;
  final String uploadStatus;
  final String encryptionStatus;
  final String integrityStatus;
  final String privacyStatus;
  final String? transcript;
  final String? transcriptSource;

  bool get isShared => privacyStatus != 'private';
  bool get intact => integrityStatus == 'ok';
}

/// A recording she made to tell her story in her own voice.
class VoiceStory extends RecordingMetadata {
  VoiceStory.fromJson(super.j) : super.fromJson();
}

/// A recording kept in the Evidence Vault. Saving it seals it: it can no longer be changed.
class AudioEvidence extends RecordingMetadata {
  AudioEvidence.fromJson(super.j) : super.fromJson();
}

/// One row of the Evidence Vault list: a sealed file or an audio recording.
class VaultItem {
  VaultItem.fromJson(Map<String, dynamic> j)
      : id = j['id'] as int,
        type = (j['type'] ?? 'document') as String,
        title = (j['title'] ?? '') as String,
        createdAt = DateTime.tryParse((j['created_at'] ?? '') as String) ?? DateTime.now(),
        durationMs = (j['duration_ms'] ?? 0) as int,
        sizeBytes = (j['size_bytes'] ?? 0) as int,
        uploadStatus = (j['upload_status'] ?? '') as String,
        integrityStatus = (j['integrity_status'] ?? '') as String,
        privacyStatus = (j['privacy_status'] ?? 'private') as String;

  final int id;
  final String type; // image | document | audio
  final String title;
  final DateTime createdAt;
  final int durationMs;
  final int sizeBytes;
  final String uploadStatus;
  final String integrityStatus;
  final String privacyStatus;
  bool get isAudio => type == 'audio';
}

/// One share she has made. Sharing is always her choice, one part or one recording at a time.
class Consent {
  Consent.fromJson(Map<String, dynamic> j)
      : part = j['part'] as String,
        provider = j['provider'] as String,
        active = j['active'] as bool,
        status = j['status'] as String?;
  final String part;
  final String provider;
  final bool active;
  final String? status;
}
