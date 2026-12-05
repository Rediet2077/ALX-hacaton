package com.adera.service;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.Instant;
import java.util.*;

/** Validates, encrypts, stores, reads and deletes recordings. The only code that touches audio bytes. */
@Service
@Transactional(noRollbackFor = Refused.class)
public class AudioRecordingService {
    public static final Set<String> MIMES = Set.of("audio/webm", "audio/ogg", "audio/mp4", "audio/m4a", "audio/x-m4a",
            "audio/mpeg", "audio/wav", "audio/x-wav", "audio/aac", "audio/3gpp");
    private final Repos.Recordings recs; private final Repos.VoiceStories stories; private final Repos.AudioEvidences evidence;
    private final AudioStorageService storage; private final EncryptionService enc; private final EvidenceIntegrityService integrity;
    private final Audit audit; private final Time time;
    private final long maxBytes;

    public AudioRecordingService(Repos.Recordings recs, Repos.VoiceStories stories, Repos.AudioEvidences evidence,
                                 AudioStorageService storage, EncryptionService enc, EvidenceIntegrityService integrity,
                                 Audit audit, Time time,
                                 @org.springframework.beans.factory.annotation.Value("${adera.audio-max-bytes:26214400}") long maxBytes) {
        this.recs = recs; this.stories = stories; this.evidence = evidence; this.storage = storage; this.enc = enc;
        this.integrity = integrity; this.audit = audit; this.time = time; this.maxBytes = maxBytes;
    }

    static String baseMime(String m) { return m == null ? "" : m.split(";")[0].trim().toLowerCase(Locale.ROOT); }

    /** The first bytes must look like audio, whatever the label says. */
    static boolean looksLikeAudio(byte[] b) {
        if (b.length < 12) return false;
        if ((b[0] & 0xFF) == 0x1A && (b[1] & 0xFF) == 0x45 && (b[2] & 0xFF) == 0xDF && (b[3] & 0xFF) == 0xA3) return true; // webm
        String h = new String(b, 0, 4, java.nio.charset.StandardCharsets.ISO_8859_1);
        if (h.equals("OggS")) return true;
        if (h.equals("RIFF") && new String(b, 8, 4, java.nio.charset.StandardCharsets.ISO_8859_1).equals("WAVE")) return true;
        if (new String(b, 4, 4, java.nio.charset.StandardCharsets.ISO_8859_1).equals("ftyp")) return true; // mp4, m4a, 3gp
        if (h.startsWith("ID3")) return true;
        return (b[0] & 0xFF) == 0xFF && (b[1] & 0xE0) == 0xE0;   // mp3 / aac frames
    }

    public RecordingMetadata store(CaseEntity c, String kind, byte[] data, String mime, Long durationMs, String language, String clientSha) {
        if (data == null || data.length == 0) throw new Refused("Nothing was saved: the recording was empty");
        if (data.length > maxBytes) throw new Refused("This recording is too large to save (limit " + maxBytes / 1048576 + " MB)");
        String m = baseMime(mime);
        if (!MIMES.contains(m) || !looksLikeAudio(data)) throw new Refused("Nothing was saved: this is not an audio file we can keep");
        long dur = durationMs == null ? 0 : durationMs;
        if (dur < 0 || dur > 4L * 3600 * 1000) throw new Refused("The recording length is not valid");
        String fileHash = integrity.hash(data);
        if (clientSha != null && !clientSha.isBlank() && !clientSha.trim().equalsIgnoreCase(fileHash))
            throw new Refused("Nothing was saved: the upload was damaged on the way. Please try again");
        byte[][] sealed = enc.seal(data);
        String name = storage.write(sealed[0]);
        try {
            RecordingMetadata r = new RecordingMetadata();
            r.caseId = c.id; r.kind = kind; r.mime = m; r.sizeBytes = data.length; r.durationMs = dur;
            r.language = LocalizationService.normalise(language); r.fileHash = fileHash;
            r.cipherHash = integrity.hash(sealed[0]); r.storageName = name; r.wrappedKey = sealed[1];
            r.encryptionStatus = "encrypted_at_rest"; r.uploadStatus = "saved"; r.createdAt = time.now();
            recs.save(r);
            audit.log("survivor", kind + "_saved", "ok", c.ref, "recording " + r.id);   // no title, notes or content
            return r;
        } catch (RuntimeException e) { storage.secureDelete(name); throw e; }
    }

    public RecordingMetadata owned(CaseEntity c, Long id) {
        RecordingMetadata r = id == null ? null : recs.findById(id).orElse(null);
        if (r == null || !r.caseId.equals(c.id)) throw new Refused("Not found");
        return r;
    }

    public RecordingMetadata byId(Long id) { return recs.findById(id).orElseThrow(); }

    public byte[] read(RecordingMetadata r) {
        try { return enc.open(storage.read(r.storageName), r.wrappedKey); }
        catch (RuntimeException e) { throw new Refused("This recording can no longer be opened safely"); }
    }

    public String integrityStatus(RecordingMetadata r) {
        try { return integrity.check(r, storage.read(r.storageName), b -> enc.open(b, r.wrappedKey)); }
        catch (RuntimeException e) { return "changed"; }
    }

    public void delete(RecordingMetadata r) { storage.secureDelete(r.storageName); recs.delete(r); }

    public void deleteAllForCase(Long caseId) {
        for (RecordingMetadata r : recs.findByCaseId(caseId)) delete(r);
        stories.deleteAll(stories.findByCaseIdOrderByIdDesc(caseId));
        evidence.deleteAll(evidence.findByCaseIdOrderByIdDesc(caseId));
    }
}
