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
@RequestMapping("/cases/me/voice-stories")
public class VoiceStoryController {
    private final AderaService core; private final VoiceStoryService stories; private final OfflineSyncService sync;
    public VoiceStoryController(AderaService core, VoiceStoryService stories, OfflineSyncService sync) { this.core = core; this.stories = stories; this.sync = sync; }
    record TitleIn(String title) {}
    record TextIn(String text) {}
    record ShareIn(@JsonProperty("provider_id") Long providerId) {}

    @PostMapping(consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    Map<String, Object> create(@RequestHeader(value = "Authorization", required = false) String a,
                               @RequestHeader(value = "X-Content-SHA256", required = false) String sha,
                               @RequestParam("audio") MultipartFile audio,
                               @RequestParam(value = "duration_ms", required = false) Long durationMs,
                               @RequestParam(value = "language", required = false) String language,
                               @RequestParam(value = "title", required = false) String title,
                               @RequestHeader(value = "Idempotency-Key", required = false) String clientId,
                               @RequestParam(value = "recorded_at", required = false) String recordedAt) throws IOException {
        var c = core.currentCase(a);
        byte[] bytes = audio.getBytes();
        return sync.once(c, clientId, "voice_story", recordedAt,
                () -> stories.create(c, bytes, audio.getContentType(), durationMs, language, title, sha), id -> stories.get(c, id));
    }

    @GetMapping List<Map<String, Object>> list(@RequestHeader(value = "Authorization", required = false) String a) { return stories.list(core.currentCase(a)); }
    @GetMapping("/{id}") Map<String, Object> get(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id) { return stories.get(core.currentCase(a), id); }

    @GetMapping("/{id}/audio")
    ResponseEntity<byte[]> audio(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id) {
        RecordingMetadata r = stories.play(core.currentCase(a), id);
        return AudioEvidenceController.stream(stories.bytes(r), r.mime);
    }

    @PatchMapping("/{id}") Map<String, Object> rename(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id, @RequestBody TitleIn b) { return stories.update(core.currentCase(a), id, b.title()); }
    @PutMapping("/{id}/transcript") Map<String, Object> transcript(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id, @RequestBody TextIn b) { return stories.setTranscript(core.currentCase(a), id, b.text()); }
    @PostMapping("/{id}/transcribe") Map<String, Object> transcribe(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id) { return stories.transcribe(core.currentCase(a), id); }
    @DeleteMapping("/{id}") Map<String, Object> delete(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id) { stories.delete(core.currentCase(a), id); return Map.of("ok", true); }

    @PostMapping("/{id}/share")
    Map<String, Object> share(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id, @RequestBody ShareIn b) {
        return Map.of("pass", stories.share(core.currentCase(a), id, b.providerId()), "pass_expires_in_hours", 24);
    }
}
