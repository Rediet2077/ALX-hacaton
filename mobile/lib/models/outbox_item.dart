/// The six states an item saved on the phone can be in.
enum SyncStatus {
  savedLocally,          // kept on this phone; she has not asked to send it
  waitingForConnection,  // she asked to send it; no connection yet. It goes when the connection returns.
  uploading,
  synced,                // the server confirmed it. The phone copy is deleted.
  failed,                // the server refused it (for example too large); she can try again or delete it
  requiresAction,        // needs her: sign in, or the item was changed on the server
}

const kSyncStatusKeys = {
  SyncStatus.savedLocally: 'sync.st.saved_locally',
  SyncStatus.waitingForConnection: 'sync.st.waiting',
  SyncStatus.uploading: 'sync.st.uploading',
  SyncStatus.synced: 'sync.st.synced',
  SyncStatus.failed: 'sync.st.failed',
  SyncStatus.requiresAction: 'sync.st.action',
};

/// One recording waiting on the phone. Its audio is kept separately, encrypted; this record is encrypted too.
class OutboxItem {
  OutboxItem({
    required this.id,
    required this.kind,
    required this.mime,
    required this.durationMs,
    required this.sizeBytes,
    required this.sha256,
    required this.language,
    required this.recordedAt,
    this.title = '',
    this.notes = '',
    this.status = SyncStatus.savedLocally,
    this.attempts = 0,
    this.lastError,
    this.serverId,
    this.syncedAt,
  });

  final String id;           // the phone's id; the server uses it to refuse a second copy
  final String kind;         // voice_story | audio_evidence
  final String mime;
  final int durationMs;
  final int sizeBytes;
  final String sha256;
  final String language;
  final DateTime recordedAt; // when she recorded it; sent with the upload and kept by the server
  String title;
  String notes;
  SyncStatus status;
  int attempts;
  String? lastError;         // a translation key, never server text with content
  int? serverId;
  DateTime? syncedAt;

  bool get hasAudioOnPhone => status != SyncStatus.synced;

  Map<String, dynamic> toJson() => {
        'id': id, 'kind': kind, 'mime': mime, 'duration_ms': durationMs, 'size': sizeBytes, 'sha256': sha256,
        'language': language, 'recorded_at': recordedAt.toUtc().toIso8601String(), 'title': title, 'notes': notes,
        'status': status.name, 'attempts': attempts, 'last_error': lastError, 'server_id': serverId,
        'synced_at': syncedAt?.toUtc().toIso8601String(),
      };

  factory OutboxItem.fromJson(Map<String, dynamic> j) => OutboxItem(
        id: j['id'] as String,
        kind: j['kind'] as String,
        mime: j['mime'] as String,
        durationMs: j['duration_ms'] as int,
        sizeBytes: j['size'] as int,
        sha256: j['sha256'] as String,
        language: j['language'] as String,
        recordedAt: DateTime.parse(j['recorded_at'] as String),
        title: (j['title'] ?? '') as String,
        notes: (j['notes'] ?? '') as String,
        status: SyncStatus.values.firstWhere((s) => s.name == j['status'], orElse: () => SyncStatus.savedLocally),
        attempts: (j['attempts'] ?? 0) as int,
        lastError: j['last_error'] as String?,
        serverId: j['server_id'] as int?,
        syncedAt: j['synced_at'] == null ? null : DateTime.parse(j['synced_at'] as String),
      );
}
