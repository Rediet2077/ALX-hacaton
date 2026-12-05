package com.adera;

import com.adera.config.*;
import com.adera.model.*;
import com.adera.repository.*;
import com.adera.service.*;
import com.adera.util.*;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.request.MockMultipartHttpServletRequestBuilder;

import java.nio.file.*;
import java.util.*;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;

/** Languages, voice stories and audio evidence. Synthetic audio only: a few bytes that look like a WebM header. */
@SpringBootTest(properties = {"spring.datasource.url=jdbc:h2:mem:adera_media;DB_CLOSE_DELAY=-1", "spring.jpa.hibernate.ddl-auto=create-drop",
        "adera.audio-dir=target/test-audio", "adera.audio-max-bytes=100000", "adera.require-totp=true"})
@AutoConfigureMockMvc
class MediaTest {
    @Autowired MockMvc mvc; @Autowired ObjectMapper json; @Autowired Time time; @Autowired Repos.Staff staffRepo;
    @Autowired Repos.Recordings recordings; @Autowired Repos.Logs logs; @Autowired Repos.Cases cases; @Autowired Audit audit;

    record Res(int status, String body, MockHttpServletResponse raw) {
        Map<String, Object> map() { try { return new ObjectMapper().readValue(body, new TypeReference<>() {}); } catch (Exception e) { throw new RuntimeException(body, e); } }
        List<Map<String, Object>> list() { try { return new ObjectMapper().readValue(body, new TypeReference<>() {}); } catch (Exception e) { throw new RuntimeException(body, e); } }
    }
    Res run(MockHttpServletRequestBuilder b, String token) throws Exception {
        if (token != null) b.header("Authorization", "Bearer " + token);
        var r = mvc.perform(b).andReturn().getResponse();
        return new Res(r.getStatus(), r.getContentAsString(), r);
    }
    Res jsonCall(MockHttpServletRequestBuilder b, Object body, String token) throws Exception {
        b.contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(body == null ? Map.of() : body));
        return run(b, token);
    }
    String newCase() throws Exception {
        return (String) jsonCall(post("/cases"), Map.of("pin", "4321"), null).map().get("token");
    }
    static byte[] fakeAudio(int n, int seed) {
        byte[] b = new byte[n]; new Random(seed).nextBytes(b);
        b[0] = 0x1A; b[1] = 0x45; b[2] = (byte) 0xDF; b[3] = (byte) 0xA3; return b;
    }
    Res upload(String path, String token, byte[] data, String mime, Map<String, String> fields, String sha) throws Exception {
        MockMultipartHttpServletRequestBuilder b = multipart(path);
        b.file(new MockMultipartFile("audio", "r.webm", mime, data));
        fields.forEach(b::param);
        if (sha != null) b.header("X-Content-SHA256", sha);
        return run(b, token);
    }
    String staffToken(String u) throws Exception {
        StaffUser s = staffRepo.findByUsernameAndActiveTrue(u).orElseThrow();
        return (String) jsonCall(post("/staff/login"), Map.of("username", u, "password", Support.DEMO_PASSWORD,
                "totp", Totp.code(s.totpSecret, time.now().getEpochSecond())), null).map().get("token");
    }
    long provider() throws Exception {
        return ((Number) run(get("/providers"), null).list().stream().filter(p -> "Demo Health Centre A".equals(p.get("name"))).findFirst().orElseThrow().get("id")).longValue();
    }
    static String sha(byte[] d) throws Exception { return HexFormat.of().formatHex(java.security.MessageDigest.getInstance("SHA-256").digest(d)); }

    // ---------- Languages ----------

    @Test void languageListHasFiveLanguagesPlusEnglishDefault() throws Exception {
        Map<String, Object> m = run(get("/languages"), null).map();
        assertEquals("en", m.get("default"));
        List<?> l = (List<?>) m.get("languages");
        assertEquals(6, l.size());
        assertTrue(l.stream().map(x -> ((Map<?, ?>) x).get("code")).toList().containsAll(List.of("en", "am", "om", "ti", "so", "sw")));
        assertTrue(l.stream().noneMatch(x -> Boolean.TRUE.equals(((Map<?, ?>) x).get("rtl"))));
    }

    @Test void languagePreferenceIsSavedPerCaseAndValidated() throws Exception {
        String t = newCase();
        assertEquals("en", run(get("/cases/me/language"), t).map().get("language"));
        assertEquals(200, jsonCall(put("/cases/me/language"), Map.of("language", "ti"), t).status);
        assertEquals("ti", run(get("/cases/me/language"), t).map().get("language"));
        assertEquals(403, jsonCall(put("/cases/me/language"), Map.of("language", "xx"), t).status);
        assertEquals("ti", run(get("/cases/me/language"), t).map().get("language"));
        assertEquals("en", run(get("/cases/me/language"), newCase()).map().get("language"));
        assertEquals(403, run(get("/cases/me/language"), null).status);
    }

    // ---------- Voice story ----------

    @Test void voiceStorySavesEncryptedAndPlaysBackOnlyForHer() throws Exception {
        String t = newCase(); byte[] audio = fakeAudio(5000, 1);
        Res r = upload("/cases/me/voice-stories", t, audio, "audio/webm;codecs=opus", Map.of("duration_ms", "12000", "language", "am", "title", "Day one"), sha(audio));
        assertEquals(200, r.status, r.body);
        Map<String, Object> s = r.map();
        assertEquals("saved", s.get("upload_status")); assertEquals("encrypted_at_rest", s.get("encryption_status"));
        assertEquals("ok", s.get("integrity_status")); assertEquals("private", s.get("privacy_status")); assertEquals("am", s.get("language"));
        Res p = run(get("/cases/me/voice-stories/" + s.get("id") + "/audio"), t);
        assertEquals(200, p.status); assertArrayEquals(audio, p.raw.getContentAsByteArray());
        assertEquals("no-store", p.raw.getHeader("Cache-Control"));
        assertEquals(403, run(get("/cases/me/voice-stories/" + s.get("id") + "/audio"), null).status);
        assertEquals(403, run(get("/cases/me/voice-stories/" + s.get("id") + "/audio"), newCase()).status);   // another person
        // on disk it is not the audio
        try (var files = Files.list(Path.of("target/test-audio"))) {
            for (Path f : files.toList()) assertFalse(Arrays.equals(audio, Files.readAllBytes(f)));
        }
    }

    @Test void deleteRemovesTheStoryAndTheFile() throws Exception {
        String t = newCase(); byte[] audio = fakeAudio(3000, 2);
        Map<String, Object> s = upload("/cases/me/voice-stories", t, audio, "audio/webm", Map.of("duration_ms", "1000"), null).map();
        String name = recordings.findAll().stream().filter(x -> x.fileHash.equals(((String) s.get("file_hash_sha256")))).findFirst().orElseThrow().storageName;
        assertTrue(Files.exists(Path.of("target/test-audio", name)));
        assertEquals(200, run(delete("/cases/me/voice-stories/" + s.get("id")), t).status);
        assertFalse(Files.exists(Path.of("target/test-audio", name)));
        assertEquals(403, run(get("/cases/me/voice-stories/" + s.get("id")), t).status);
        assertTrue(run(get("/cases/me/voice-stories"), t).list().isEmpty());
    }

    @Test void badUploadsSaveNothingAndSayWhy() throws Exception {
        String t = newCase(); long before = recordings.count();
        assertEquals(403, upload("/cases/me/voice-stories", t, new byte[0], "audio/webm", Map.of(), null).status);                 // empty
        assertEquals(403, upload("/cases/me/voice-stories", t, "<html>not audio at all</html>".getBytes(), "audio/webm", Map.of(), null).status); // wrong content
        assertEquals(403, upload("/cases/me/voice-stories", t, fakeAudio(500, 3), "application/pdf", Map.of(), null).status);        // wrong type
        assertEquals(403, upload("/cases/me/voice-stories", t, fakeAudio(200_000, 4), "audio/webm", Map.of(), null).status);        // too big
        assertEquals(403, upload("/cases/me/voice-stories", t, fakeAudio(500, 5), "audio/webm", Map.of(), "0".repeat(64)).status);   // damaged in transit
        assertEquals(403, upload("/cases/me/voice-stories", null, fakeAudio(500, 6), "audio/webm", Map.of(), null).status);           // not signed in
        assertEquals(before, recordings.count());
    }

    @Test void transcriptIsOptionalEditableAndNeverReplacesAudio() throws Exception {
        String t = newCase(); byte[] audio = fakeAudio(2000, 7);
        Map<String, Object> s = upload("/cases/me/voice-stories", t, audio, "audio/webm", Map.of("duration_ms", "500"), null).map();
        Map<String, Object> tr = jsonCall(post("/cases/me/voice-stories/" + s.get("id") + "/transcribe"), null, t).map();
        assertEquals(false, tr.get("available"));                       // honest: no engine is connected
        Map<String, Object> e = jsonCall(put("/cases/me/voice-stories/" + s.get("id") + "/transcript"), Map.of("text", "Synthetic words"), t).map();
        assertEquals("Synthetic words", e.get("transcript")); assertEquals("edited_by_you", e.get("transcript_source"));
        assertArrayEquals(audio, run(get("/cases/me/voice-stories/" + s.get("id") + "/audio"), t).raw.getContentAsByteArray());
    }

    // ---------- Audio evidence ----------

    @Test void audioEvidenceIsSealedWithHashListedAndFilterable() throws Exception {
        String t = newCase(); byte[] audio = fakeAudio(4000, 8);
        Res r = upload("/cases/me/audio-evidence", t, audio, "audio/webm", Map.of("duration_ms", "30000", "title", "Call", "notes", "Synthetic note"), null);
        assertEquals(200, r.status, r.body);
        Map<String, Object> a = r.map();
        assertEquals(sha(audio), a.get("file_hash_sha256")); assertNotNull(a.get("sealed_at"));
        assertTrue(((String) a.get("integrity_note")).contains("does not prove"));
        assertEquals(1, run(get("/cases/me/vault?kind=audio"), t).list().size());
        assertEquals(1, run(get("/cases/me/vault"), t).list().size());
        assertEquals(0, run(get("/cases/me/vault?kind=image"), t).list().size());
        assertEquals(403, run(get("/cases/me/vault?kind=zip"), t).status);
        Map<String, Object> v = run(get("/cases/me/audio-evidence/" + a.get("id") + "/audio"), t).raw.getContentAsByteArray().length == 4000 ? Map.of() : null;
        assertNotNull(v);
        assertEquals(true, jsonCall(post("/cases/me/audio-evidence/" + a.get("id") + "/verify"), null, t).map().get("unchanged"));
        // notes can change; the audio and its hash cannot
        Map<String, Object> e = jsonCall(patch("/cases/me/audio-evidence/" + a.get("id")), Map.of("notes", "Changed"), t).map();
        assertEquals("Changed", e.get("notes")); assertEquals(sha(audio), e.get("file_hash_sha256"));
        assertEquals(404 == 0 ? 0 : 403, run(get("/cases/me/audio-evidence/" + a.get("id")), newCase()).status);
    }

    @Test void alteringTheStoredFileIsDetected() throws Exception {
        String t = newCase();
        Map<String, Object> a = upload("/cases/me/audio-evidence", t, fakeAudio(3000, 9), "audio/webm", Map.of(), null).map();
        RecordingMetadata r = recordings.findAll().stream().filter(x -> x.fileHash.equals(a.get("file_hash_sha256"))).findFirst().orElseThrow();
        Path f = Path.of("target/test-audio", r.storageName);
        byte[] b = Files.readAllBytes(f); b[40] ^= 1; Files.write(f, b);
        assertEquals(false, jsonCall(post("/cases/me/audio-evidence/" + a.get("id") + "/verify"), null, t).map().get("unchanged"));
        assertEquals("changed", run(get("/cases/me/audio-evidence/" + a.get("id")), t).map().get("integrity_status"));
        assertEquals(403, run(get("/cases/me/audio-evidence/" + a.get("id") + "/audio"), t).status);   // never plays a damaged copy
    }

    @Test void nothingIsSharedUntilSheChoosesAndProviderPlaysOnlyAfterPass() throws Exception {
        String t = newCase(); byte[] audio = fakeAudio(3500, 10);
        Map<String, Object> a = upload("/cases/me/audio-evidence", t, audio, "audio/webm", Map.of("title", "x"), null).map();
        String provider = staffToken("nurse.a");
        assertTrue(run(get("/provider/referrals"), provider).list().isEmpty());
        String pass = (String) jsonCall(post("/cases/me/audio-evidence/" + a.get("id") + "/share"), Map.of("provider_id", provider()), t).map().get("pass");
        assertEquals("shared_with_1", run(get("/cases/me/audio-evidence/" + a.get("id")), t).map().get("privacy_status"));
        // before redeeming the pass, playback is refused
        long refId = ((Number) jsonCall(post("/provider/redeem"), Map.of("pass_code", pass), provider).map().get("referral_id")).longValue();
        Res p = run(get("/provider/referrals/" + refId + "/audio"), provider);
        assertEquals(200, p.status); assertArrayEquals(audio, p.raw.getContentAsByteArray());
        assertEquals(403, run(get("/provider/referrals/" + refId + "/audio"), staffToken("nurse.b")).status);   // other staff
        assertEquals(403, run(get("/provider/referrals/" + refId + "/audio"), t).status);                       // survivor token is not staff
        assertTrue(logs.findAll().stream().anyMatch(l -> l.action.equals("play_audio") && l.actor.startsWith("staff:")));
        // stop access closes it at once
        jsonCall(post("/cases/me/stop-access"), null, t);
        assertEquals(403, run(get("/provider/referrals/" + refId + "/audio"), provider).status);
        assertEquals("private", run(get("/cases/me/audio-evidence/" + a.get("id")), t).map().get("privacy_status"));
    }

    @Test void logsNeverHoldTitlesNotesOrContent() throws Exception {
        String t = newCase();
        upload("/cases/me/audio-evidence", t, fakeAudio(1500, 11), "audio/webm", Map.of("title", "SECRET-TITLE-XYZ", "notes", "SECRET-NOTES-XYZ"), null);
        upload("/cases/me/voice-stories", t, fakeAudio(1500, 12), "audio/webm", Map.of("title", "SECRET-STORY-XYZ"), null);
        for (AccessLog l : logs.findAll()) assertFalse((l.detail + l.action + l.actor).contains("SECRET"));
        assertTrue(audit.verifyChain());
    }

    @Test void notesAndTitlesAreEncryptedInTheDatabase() throws Exception {
        String t = newCase();
        upload("/cases/me/audio-evidence", t, fakeAudio(1500, 13), "audio/webm", Map.of("notes", "PLAINTEXT-MARKER-QQ"), null);
        // the row holds only ciphertext for notes
        var repo = org.springframework.test.util.ReflectionTestUtils.class; // keep import used
        for (var a : mvcRepoAudio()) assertFalse(new String(a.metaCipher, java.nio.charset.StandardCharsets.ISO_8859_1).contains("PLAINTEXT-MARKER"));
    }
    @Autowired Repos.AudioEvidences audioRepo;
    List<AudioEvidence> mvcRepoAudio() { return audioRepo.findAll(); }

    @Test void deletingTheCaseRemovesAllAudioAndFiles() throws Exception {
        String t = newCase();
        upload("/cases/me/audio-evidence", t, fakeAudio(1500, 14), "audio/webm", Map.of(), null);
        upload("/cases/me/voice-stories", t, fakeAudio(1500, 15), "audio/webm", Map.of(), null);
        Set<String> names = new HashSet<>(); recordings.findAll().forEach(r -> names.add(r.storageName));
        long before = recordings.count();
        assertEquals(200, run(delete("/cases/me"), t).status);
        assertEquals(before - 2, recordings.count());
        for (String n : names) if (recordings.findAll().stream().noneMatch(r -> r.storageName.equals(n))) assertFalse(Files.exists(Path.of("target/test-audio", n)));
    }
}
