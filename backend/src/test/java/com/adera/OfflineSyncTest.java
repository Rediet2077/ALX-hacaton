package com.adera;

import com.adera.repository.*;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.request.MockMultipartHttpServletRequestBuilder;

import java.util.*;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;

/** Offline outbox uploads: retries never make a second copy, her recording time is kept, interrupted uploads can be checked. */
@SpringBootTest(properties = {"spring.datasource.url=jdbc:h2:mem:adera_sync;DB_CLOSE_DELAY=-1", "spring.jpa.hibernate.ddl-auto=create-drop",
        "adera.audio-dir=target/test-audio-sync", "adera.audio-max-bytes=100000"})
@AutoConfigureMockMvc
class OfflineSyncTest {
    @Autowired MockMvc mvc; @Autowired ObjectMapper json; @Autowired Repos.SyncReceipts receipts;

    record Res(int status, String body) {
        Map<String, Object> map() { try { return new ObjectMapper().readValue(body, new TypeReference<>() {}); } catch (Exception e) { throw new RuntimeException(body, e); } }
        List<Map<String, Object>> list() { try { return new ObjectMapper().readValue(body, new TypeReference<>() {}); } catch (Exception e) { throw new RuntimeException(body, e); } }
    }

    Res run(MockHttpServletRequestBuilder b, String token) throws Exception {
        if (token != null) b.header("Authorization", "Bearer " + token);
        var r = mvc.perform(b).andReturn().getResponse();
        return new Res(r.getStatus(), r.getContentAsString());
    }

    String newCase() throws Exception {
        var b = post("/cases").contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("pin", "4321")));
        return (String) run(b, null).map().get("token");
    }

    static byte[] fakeAudio(int seed) {
        byte[] b = new byte[400]; new Random(seed).nextBytes(b);
        b[0] = 0x1A; b[1] = 0x45; b[2] = (byte) 0xDF; b[3] = (byte) 0xA3; return b;
    }

    Res upload(String path, String token, byte[] data, String clientId, String recordedAt) throws Exception {
        MockMultipartHttpServletRequestBuilder b = multipart(path);
        b.file(new MockMultipartFile("audio", "r.webm", "audio/webm", data));
        b.param("duration_ms", "4000"); b.param("language", "en");
        if (recordedAt != null) b.param("recorded_at", recordedAt);
        if (clientId != null) b.header("Idempotency-Key", clientId);
        return run(b, token);
    }

    @Test void retryWithSameIdReturnsTheFirstResultAndStoresNothingNew() throws Exception {
        String t = newCase();
        byte[] audio = fakeAudio(1);
        Res first = upload("/cases/me/voice-stories", t, audio, "item-aaaa-0001", "2026-11-01T08:30:00Z");
        assertEquals(200, first.status(), first.body());
        assertEquals(false, first.map().get("duplicate"));
        assertEquals("2026-11-01T08:30:00Z", first.map().get("recorded_at"));
        Res again = upload("/cases/me/voice-stories", t, audio, "item-aaaa-0001", "2026-11-01T08:30:00Z");
        assertEquals(200, again.status(), again.body());
        assertEquals(true, again.map().get("duplicate"));
        assertEquals(first.map().get("id"), again.map().get("id"));
        assertEquals(1, run(get("/cases/me/voice-stories"), t).list().size());
    }

    @Test void audioEvidenceIsIdempotentToo() throws Exception {
        String t = newCase();
        Res a = upload("/cases/me/audio-evidence", t, fakeAudio(2), "item-bbbb-0002", null);
        Res b = upload("/cases/me/audio-evidence", t, fakeAudio(2), "item-bbbb-0002", null);
        assertEquals(200, a.status(), a.body());
        assertEquals(a.map().get("id"), b.map().get("id"));
        assertEquals(true, b.map().get("duplicate"));
    }

    @Test void withoutAnIdUploadsWorkAsBefore() throws Exception {
        String t = newCase();
        assertEquals(200, upload("/cases/me/voice-stories", t, fakeAudio(3), null, null).status());
        assertEquals(200, upload("/cases/me/voice-stories", t, fakeAudio(3), null, null).status());
        assertEquals(2, run(get("/cases/me/voice-stories"), t).list().size());
    }

    @Test void thePhoneCanAskWhetherAnInterruptedUploadArrived() throws Exception {
        String t = newCase();
        assertEquals(false, run(get("/cases/me/sync/item-cccc-0003"), t).map().get("received"));
        upload("/cases/me/voice-stories", t, fakeAudio(4), "item-cccc-0003", "2026-11-02T10:00:00Z");
        Map<String, Object> s = run(get("/cases/me/sync/item-cccc-0003"), t).map();
        assertEquals(true, s.get("received"));
        assertEquals("voice_story", s.get("kind"));
        assertEquals("2026-11-02T10:00:00Z", s.get("recorded_at"));
        assertEquals(1, run(get("/cases/me/sync"), t).list().size());
    }

    @Test void itemIdsArePerCase() throws Exception {
        String a = newCase(), b = newCase();
        upload("/cases/me/voice-stories", a, fakeAudio(5), "item-dddd-0004", null);
        assertEquals(false, run(get("/cases/me/sync/item-dddd-0004"), b).map().get("received"));
        Res other = upload("/cases/me/voice-stories", b, fakeAudio(6), "item-dddd-0004", null);
        assertEquals(false, other.map().get("duplicate"), "another case's id must not leak a result");
    }

    @Test void badValuesAreRefused() throws Exception {
        String t = newCase();
        assertEquals(403, upload("/cases/me/voice-stories", t, fakeAudio(7), "bad id!", null).status());
        assertEquals(403, upload("/cases/me/voice-stories", t, fakeAudio(7), "item-eeee-0005", "2999-01-01T00:00:00Z").status());
        assertEquals(403, upload("/cases/me/voice-stories", t, fakeAudio(7), "item-eeee-0005", "yesterday").status());
        upload("/cases/me/voice-stories", t, fakeAudio(8), "item-ffff-0006", null);
        assertEquals(403, upload("/cases/me/audio-evidence", t, fakeAudio(8), "item-ffff-0006", null).status(), "same id, different kind");
        assertEquals(403, run(get("/cases/me/sync"), null).status());
    }

    @Test void deletingTheCaseRemovesReceipts() throws Exception {
        String t = newCase();
        upload("/cases/me/voice-stories", t, fakeAudio(9), "item-gggg-0007", null);
        long before = receipts.count();
        assertEquals(200, run(delete("/cases/me"), t).status());
        assertEquals(before - 1, receipts.count());
    }
}
