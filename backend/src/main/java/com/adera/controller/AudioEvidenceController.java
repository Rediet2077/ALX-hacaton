package com.adera.controller;

import com.adera.model.*;
import com.adera.service.*;
import com.adera.util.*;
import com.fasterxml.jackson.annotation.JsonProperty;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import java.io.IOException;
import java.util.*;

@RestController
public class AudioEvidenceController {
    private final AderaService core; private final AudioEvidenceService audio; private final OfflineSyncService sync;
    public AudioEvidenceController(AderaService core, AudioEvidenceService audio, OfflineSyncService sync) { this.core = core; this.audio = audio; this.sync = sync; }
    record EditIn(String title, String notes) {}
    record ShareIn(@JsonProperty("provider_id") Long providerId) {}

    /** Audio is never cached and never guessed by a browser. Playback always needs her sign-in. */
    static ResponseEntity<byte[]> stream(byte[] bytes, String mime) {
        return ResponseEntity.ok().contentType(MediaType.parseMediaType(mime))
                .header("Cache-Control", "no-store").header("Pragma", "no-cache").header("X-Content-Type-Options", "nosniff")
                .contentLength(bytes.length).body(bytes);
    }

    @GetMapping("/cases/me/vault")
    List<Map<String, Object>> vault(@RequestHeader(value = "Authorization", required = false) String a,
                                    @RequestParam(value = "kind", defaultValue = "all") String kind) {
        return audio.vault(core.currentCase(a), kind);
    }

    @PostMapping(value = "/cases/me/audio-evidence", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    Map<String, Object> create(@RequestHeader(value = "Authorization", required = false) String a,
                               @RequestHeader(value = "X-Content-SHA256", required = false) String sha,
                               @RequestParam("audio") MultipartFile file,
                               @RequestParam(value = "duration_ms", required = false) Long durationMs,
                               @RequestParam(value = "language", required = false) String language,
                               @RequestParam(value = "title", required = false) String title,
                               @RequestParam(value = "notes", required = false) String notes,
                               @RequestHeader(value = "Idempotency-Key", required = false) String clientId,
                               @RequestParam(value = "recorded_at", required = false) String recordedAt) throws IOException {
        var c = core.currentCase(a);
        byte[] bytes = file.getBytes();
        return sync.once(c, clientId, "audio_evidence", recordedAt,
                () -> audio.create(c, bytes, file.getContentType(), durationMs, language, title, notes, sha), id -> audio.get(c, id));
    }

    @GetMapping("/cases/me/audio-evidence/{id}") Map<String, Object> get(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id) { return audio.get(core.currentCase(a), id); }

    @GetMapping("/cases/me/audio-evidence/{id}/audio")
    ResponseEntity<byte[]> play(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id) {
        RecordingMetadata r = audio.play(core.currentCase(a), id);
        return stream(audio.bytes(r), r.mime);
    }

    @PatchMapping("/cases/me/audio-evidence/{id}") Map<String, Object> edit(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id, @RequestBody EditIn b) { return audio.update(core.currentCase(a), id, b.title(), b.notes()); }
    @PostMapping("/cases/me/audio-evidence/{id}/verify") Map<String, Object> verify(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id) { return audio.verify(core.currentCase(a), id); }
    @DeleteMapping("/cases/me/audio-evidence/{id}") Map<String, Object> delete(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id) { audio.delete(core.currentCase(a), id); return Map.of("ok", true); }

    @PostMapping("/cases/me/audio-evidence/{id}/share")
    Map<String, Object> share(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id, @RequestBody ShareIn b) {
        return Map.of("pass", audio.share(core.currentCase(a), id, b.providerId()), "pass_expires_in_hours", 24);
    }

    /** A provider listening to a recording she shared with them, after redeeming the one-time pass. */
    @GetMapping("/provider/referrals/{id}/audio")
    ResponseEntity<byte[]> staffPlay(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id) {
        AderaService.Played p = core.playShared(core.currentStaff(a), id);
        return stream(p.bytes(), p.mime());
    }
}
