package com.adera.service;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.Instant;
import java.util.*;

/** "Tell your story": a recording in her own words and language, with an optional reviewable transcript. */
@Service
@Transactional(noRollbackFor = Refused.class)
public class VoiceStoryService {
    private final Repos.VoiceStories stories; private final Repos.Grants grants; private final AudioRecordingService audio;
    private final EncryptionService enc; private final TranscriptionService stt; private final AderaService core;
    private final EvidenceIntegrityService integrity; private final Audit audit; private final Time time;

    public VoiceStoryService(Repos.VoiceStories stories, Repos.Grants grants, AudioRecordingService audio, EncryptionService enc,
                             TranscriptionService stt, AderaService core, EvidenceIntegrityService integrity, Audit audit, Time time) {
        this.stories = stories; this.grants = grants; this.audio = audio; this.enc = enc; this.stt = stt; this.core = core;
        this.integrity = integrity; this.audit = audit; this.time = time;
    }

    private Map<String, Object> meta(VoiceStory s) {
        return s.metaCipher == null ? new HashMap<>() : new HashMap<>(enc.openMeta(s.metaCipher, s.metaKey));
    }
    private void putMeta(VoiceStory s, Map<String, Object> m) { byte[][] x = enc.sealMeta(m); s.metaCipher = x[0]; s.metaKey = x[1]; }

    public Map<String, Object> view(VoiceStory s) {
        RecordingMetadata r = audio.byId(s.recordingId);
        Map<String, Object> m = meta(s);
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("id", s.id); out.put("title", m.getOrDefault("title", ""));
        out.put("created_at", s.createdAt.toString()); out.put("duration_ms", r.durationMs); out.put("size_bytes", r.sizeBytes);
        out.put("language", r.language); out.put("mime", r.mime);
        out.put("upload_status", r.uploadStatus); out.put("encryption_status", r.encryptionStatus);
        out.put("integrity_status", audio.integrityStatus(r)); out.put("integrity_note", EvidenceIntegrityService.NOTE);
        int n = grants.findByRecordingIdAndRevokedAtIsNull(r.id).size();
        out.put("privacy_status", n == 0 ? "private" : "shared_with_" + n);
        out.put("transcript", m.get("transcript")); out.put("transcript_source", m.get("transcript_source"));
        out.put("file_hash_sha256", r.fileHash);
        return out;
    }

    public Map<String, Object> create(CaseEntity c, byte[] data, String mime, Long durationMs, String language, String title, String clientSha) {
        RecordingMetadata r = audio.store(c, "voice_story", data, mime, durationMs, language, clientSha);
        VoiceStory s = new VoiceStory(); s.caseId = c.id; s.recordingId = r.id; s.createdAt = time.now();
        Map<String, Object> m = new HashMap<>(); m.put("title", title == null ? "" : title.trim());
        putMeta(s, m); stories.save(s);
        return view(s);
    }

    public List<Map<String, Object>> list(CaseEntity c) {
        List<Map<String, Object>> out = new ArrayList<>();
        for (VoiceStory s : stories.findByCaseIdOrderByIdDesc(c.id)) out.add(view(s));
        return out;
    }

    public VoiceStory owned(CaseEntity c, Long id) {
        VoiceStory s = id == null ? null : stories.findById(id).orElse(null);
        if (s == null || !s.caseId.equals(c.id)) throw new Refused("Not found");
        return s;
    }

    public Map<String, Object> get(CaseEntity c, Long id) { return view(owned(c, id)); }

    /** Audio for her own playback. Each play is recorded (no content). */
    public RecordingMetadata play(CaseEntity c, Long id) {
        VoiceStory s = owned(c, id);
        audit.log("survivor", "play_story", "ok", c.ref, "story " + id);
        return audio.byId(s.recordingId);
    }
    public byte[] bytes(RecordingMetadata r) { return audio.read(r); }

    public Map<String, Object> update(CaseEntity c, Long id, String title) {
        VoiceStory s = owned(c, id); Map<String, Object> m = meta(s);
        if (title != null) m.put("title", title.trim());
        putMeta(s, m); stories.save(s); return view(s);
    }

    /** The transcript is always a separate, editable text. It never replaces or changes the audio. */
    public Map<String, Object> setTranscript(CaseEntity c, Long id, String text) {
        if (text != null && text.length() > 20000) throw new Refused("The text is too long");
        VoiceStory s = owned(c, id); Map<String, Object> m = meta(s);
        if (text == null || text.isBlank()) { m.remove("transcript"); m.remove("transcript_source"); }
        else { m.put("transcript", text); m.put("transcript_source", "edited_by_you"); }
        putMeta(s, m); stories.save(s); return view(s);
    }

    /** Optional automatic transcript. Returns available=false when no engine is connected. */
    public Map<String, Object> transcribe(CaseEntity c, Long id) {
        VoiceStory s = owned(c, id);
        if (!stt.available()) return Map.of("available", false, "message",
                "Writing the words down automatically is not available. Your recording is saved and you do not need a transcript.");
        RecordingMetadata r = audio.byId(s.recordingId);
        Optional<String> t = stt.transcribe(audio.read(r), r.mime, r.language);
        if (t.isEmpty()) return Map.of("available", false, "message", "We could not write this one down. Your recording is safe.");
        Map<String, Object> m = meta(s); m.put("transcript", t.get()); m.put("transcript_source", "automatic_unreviewed");
        putMeta(s, m); stories.save(s);
        return Map.of("available", true, "story", view(s));
    }

    public void delete(CaseEntity c, Long id) {
        VoiceStory s = owned(c, id);
        for (GrantEntity g : grants.findByRecordingIdAndRevokedAtIsNull(s.recordingId)) { g.revokedAt = time.now(); grants.save(g); }
        RecordingMetadata r = audio.byId(s.recordingId);
        stories.delete(s); audio.delete(r);
        audit.log("survivor", "story_deleted", "ok", c.ref, "story " + id);
    }

    public String share(CaseEntity c, Long id, Long providerId) {
        VoiceStory s = owned(c, id);
        return core.shareRecording(c, "voice_story", s.recordingId, providerId);
    }
}
