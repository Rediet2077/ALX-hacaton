package com.adera.service;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.Instant;
import java.util.*;

/** Audio saved in the Evidence Vault. Saving seals it: the hash is taken then and the original is kept as is. */
@Service
@Transactional(noRollbackFor = Refused.class)
public class AudioEvidenceService {
    private final Repos.AudioEvidences items; private final Repos.Grants grants; private final Repos.Evidence classic;
    private final AudioRecordingService audio; private final EncryptionService enc; private final AderaService core;
    private final Audit audit; private final Time time;

    public AudioEvidenceService(Repos.AudioEvidences items, Repos.Grants grants, Repos.Evidence classic, AudioRecordingService audio,
                                EncryptionService enc, AderaService core, Audit audit, Time time) {
        this.items = items; this.grants = grants; this.classic = classic; this.audio = audio; this.enc = enc;
        this.core = core; this.audit = audit; this.time = time;
    }

    private Map<String, Object> meta(AudioEvidence a) { return new HashMap<>(enc.openMeta(a.metaCipher, a.metaKey)); }
    private void putMeta(AudioEvidence a, Map<String, Object> m) { byte[][] x = enc.sealMeta(m); a.metaCipher = x[0]; a.metaKey = x[1]; }

    public Map<String, Object> view(AudioEvidence a) {
        RecordingMetadata r = audio.byId(a.recordingId); Map<String, Object> m = meta(a);
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("id", a.id); out.put("type", "audio"); out.put("title", m.getOrDefault("title", "")); out.put("notes", m.getOrDefault("notes", ""));
        out.put("created_at", a.sealedAt.toString()); out.put("sealed_at", a.sealedAt.toString());
        out.put("duration_ms", r.durationMs); out.put("size_bytes", r.sizeBytes); out.put("mime", r.mime); out.put("language", r.language);
        out.put("upload_status", r.uploadStatus); out.put("encryption_status", r.encryptionStatus);
        out.put("integrity_status", audio.integrityStatus(r)); out.put("integrity_note", EvidenceIntegrityService.NOTE);
        int n = grants.findByRecordingIdAndRevokedAtIsNull(r.id).size();
        out.put("privacy_status", n == 0 ? "private" : "shared_with_" + n);
        out.put("file_hash_sha256", r.fileHash);
        return out;
    }

    public Map<String, Object> create(CaseEntity c, byte[] data, String mime, Long durationMs, String language, String title, String notes, String clientSha) {
        RecordingMetadata r = audio.store(c, "audio_evidence", data, mime, durationMs, language, clientSha);
        AudioEvidence a = new AudioEvidence(); a.caseId = c.id; a.recordingId = r.id; a.sealedAt = time.now();
        Map<String, Object> m = new HashMap<>(); m.put("title", title == null ? "" : title.trim()); m.put("notes", notes == null ? "" : notes);
        putMeta(a, m); items.save(a);
        audit.log("survivor", "evidence_sealed", "ok", c.ref, "audio " + a.id);
        return view(a);
    }

    public AudioEvidence owned(CaseEntity c, Long id) {
        AudioEvidence a = id == null ? null : items.findById(id).orElse(null);
        if (a == null || !a.caseId.equals(c.id)) throw new Refused("Not found");
        return a;
    }

    public Map<String, Object> get(CaseEntity c, Long id) { return view(owned(c, id)); }

    /** One list for the vault: sealed files and audio, newest first. kind = all | image | document | audio. */
    public List<Map<String, Object>> vault(CaseEntity c, String kind) {
        String k = kind == null ? "all" : kind;
        if (!Set.of("all", "image", "document", "audio").contains(k)) throw new Refused("Unknown filter");
        List<Map<String, Object>> out = new ArrayList<>();
        if (k.equals("all") || k.equals("audio")) for (AudioEvidence a : items.findByCaseIdOrderByIdDesc(c.id)) out.add(view(a));
        if (!k.equals("audio")) for (EvidenceItem e : classic.findByCaseId(c.id)) {
            String ek = e.kind == null ? "document" : e.kind;
            if (!k.equals("all") && !k.equals(ek)) continue;
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("id", e.id); m.put("evidence_id", e.id); m.put("type", ek); m.put("title", e.title == null ? "" : e.title);
            m.put("created_at", e.sealedAt.toString()); m.put("sealed_at", e.sealedAt.toString());
            m.put("size_bytes", e.ciphertext == null ? 0 : e.ciphertext.length);
            m.put("upload_status", "saved"); m.put("encryption_status", "encrypted_on_your_phone");
            m.put("integrity_status", "ok"); m.put("privacy_status", "private");
            out.add(m);
        }
        out.sort((x, y) -> String.valueOf(y.get("created_at")).compareTo(String.valueOf(x.get("created_at"))));
        return out;
    }

    public RecordingMetadata play(CaseEntity c, Long id) {
        AudioEvidence a = owned(c, id);
        audit.log("survivor", "play_audio_evidence", "ok", c.ref, "audio " + id);
        return audio.byId(a.recordingId);
    }
    public byte[] bytes(RecordingMetadata r) { return audio.read(r); }

    /** The audio itself is never edited. Only the title and notes can change. */
    public Map<String, Object> update(CaseEntity c, Long id, String title, String notes) {
        AudioEvidence a = owned(c, id); Map<String, Object> m = meta(a);
        if (title != null) m.put("title", title.trim());
        if (notes != null) m.put("notes", notes);
        putMeta(a, m); items.save(a);
        audit.log("survivor", "evidence_notes_changed", "ok", c.ref, "audio " + id);
        return view(a);
    }

    public Map<String, Object> verify(CaseEntity c, Long id) {
        AudioEvidence a = owned(c, id); RecordingMetadata r = audio.byId(a.recordingId);
        String st = audio.integrityStatus(r);
        audit.log("survivor", "evidence_verified", st, c.ref, "audio " + id);
        return Map.of("id", id, "unchanged", st.equals("ok"), "file_hash_sha256", r.fileHash, "sealed_at", a.sealedAt.toString(),
                "limits", EvidenceIntegrityService.NOTE);
    }

    public void delete(CaseEntity c, Long id) {
        AudioEvidence a = owned(c, id);
        for (GrantEntity g : grants.findByRecordingIdAndRevokedAtIsNull(a.recordingId)) { g.revokedAt = time.now(); grants.save(g); }
        RecordingMetadata r = audio.byId(a.recordingId);
        items.delete(a); audio.delete(r);
        audit.log("survivor", "evidence_deleted", "ok", c.ref, "audio " + id);
    }

    public String share(CaseEntity c, Long id, Long providerId) {
        AudioEvidence a = owned(c, id);
        return core.shareRecording(c, "audio_evidence", a.recordingId, providerId);
    }
}
