package com.adera;

import com.adera.config.*;
import com.adera.repository.*;
import com.adera.service.*;
import com.adera.util.*;

import com.adera.model.*;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.*;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;

/** Acceptance tests from SRS 0.2 section 9, plus the full-scope features. Synthetic data only. */
@SpringBootTest(properties = {"spring.datasource.url=jdbc:h2:mem:adera_test;DB_CLOSE_DELAY=-1",
        "spring.jpa.hibernate.ddl-auto=create-drop", "adera.require-totp=true"})
@AutoConfigureMockMvc
class AcceptanceTest {
    @Autowired MockMvc mvc; @Autowired ObjectMapper json; @Autowired Time time; @Autowired Audit audit;
    @Autowired Repos.Staff staffRepo; @Autowired Repos.Attempts attempts; @Autowired Repos.Referrals referrals;
    @Autowired Repos.Passes passes; @Autowired Repos.Grants grants; @Autowired Repos.Parts parts; @Autowired Repos.Evidence evidence;
    @Autowired Repos.Sessions sessions; @Autowired Repos.Concerns concerns; @Autowired Repos.Alerts alerts;
    @Autowired Repos.Outboxes outbox; @Autowired Repos.Contacts contacts; @Autowired Repos.Logs logs; @Autowired Repos.Cases cases;
    @Autowired AderaService svc; @Autowired Crypto crypto;

    record Res(int status, String body) {
        Map<String, Object> map() { try { return new ObjectMapper().readValue(body, new TypeReference<>() {}); } catch (Exception e) { throw new RuntimeException(body, e); } }
        List<Map<String, Object>> list() { try { return new ObjectMapper().readValue(body, new TypeReference<>() {}); } catch (Exception e) { throw new RuntimeException(body, e); } }
    }

    @BeforeEach
    void clean() {
        time.reset();
        contacts.deleteAll(); outbox.deleteAll(); alerts.deleteAll(); concerns.deleteAll(); referrals.deleteAll(); passes.deleteAll();
        grants.deleteAll(); parts.deleteAll(); evidence.deleteAll(); attempts.deleteAll();
        sessions.deleteAll(); logs.deleteAll(); cases.deleteAll();
    }

    Res call(MockHttpServletRequestBuilder b, Object body, String token) throws Exception {
        b.contentType(MediaType.APPLICATION_JSON);
        if (body != null) b.content(body instanceof String s ? s : json.writeValueAsString(body));
        if (token != null) b.header("Authorization", "Bearer " + token);
        var r = mvc.perform(b).andReturn().getResponse();
        return new Res(r.getStatus(), r.getContentAsString());
    }
    Res post(String p, Object body, String t) throws Exception { return call(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post(p), body == null ? "{}" : body, t); }
    Res get(String p, String t) throws Exception { return call(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get(p), null, t); }

    String staffToken(String username) throws Exception {
        StaffUser u = staffRepo.findByUsernameAndActiveTrue(username).orElseThrow();
        Res r = post("/staff/login", Map.of("username", username, "password", Support.DEMO_PASSWORD,
                "totp", Totp.code(u.totpSecret, time.now().getEpochSecond())), null);
        assertEquals(200, r.status, r.body);
        return (String) r.map().get("token");
    }

    record Case(String code, String token) {}
    Case newCase() throws Exception {
        Res r = post("/cases", Map.of("pin", "4321"), null);
        assertEquals(200, r.status, r.body);
        return new Case((String) r.map().get("code"), (String) r.map().get("token"));
    }
    Case healthAndLegal() throws Exception {
        Case c = newCase();
        assertEquals(200, call(put("/cases/me/parts/health"), Map.of("answers", Map.of("when", 1, "need", 2)), c.token).status);
        assertEquals(200, call(put("/cases/me/parts/legal"), Map.of("answers", Map.of("need", 1, "before", 2)), c.token).status);
        return c;
    }
    long providerId(String name) throws Exception {
        return ((Number) get("/providers", null).list().stream().filter(p -> name.equals(p.get("name"))).findFirst().orElseThrow().get("id")).longValue();
    }
    String shareHealth(Case c) throws Exception {
        Res r = post("/cases/me/grants", Map.of("part", "health", "provider_id", providerId("Demo Health Centre A")), c.token);
        assertEquals(200, r.status, r.body);
        return (String) r.map().get("pass");
    }
    Res redeem(String token, String pass) throws Exception { return post("/provider/redeem", Map.of("pass_code", pass), token); }

    String ussd(String sid, String text) throws Exception {
        var r = mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post("/ussd").contentType(MediaType.APPLICATION_FORM_URLENCODED)
                .param("sessionId", sid).param("phoneNumber", "+251900000000").param("text", text)).andReturn().getResponse();
        assertEquals(200, r.getStatus());
        return r.getContentAsString();
    }
    /** Types entries one at a time like a phone does: text grows as 1*2*3. */
    class Phone {
        final String sid; String text = "";
        Phone(String sid) { this.sid = sid; }
        String send(String entry) throws Exception {
            if (entry != null) text = text.isEmpty() ? entry : text + "*" + entry;
            return ussd(sid, text);
        }
    }

    // ---------- USSD ----------

    @Test void ussdFirstScreenIsPrivacyWarning() throws Exception {
        assertEquals("CON This is not fully private. Use a phone you trust.\n1 Continue\n0 Exit", new Phone("s1").send(null));
    }

    @Test void ussdCaseWithoutNameOrPhoneAndResume() throws Exception {
        Phone u = new Phone("s2");
        u.send(null); u.send("1"); u.send("1"); u.send("2468");
        String out = u.send("2468");
        assertTrue(out.contains("Your case code:"));
        String code = out.split("Your case code: ")[1].split("\n")[0];
        u.send("1"); u.send("1");
        assertTrue(u.send("1").contains("When did it happen?"));
        assertTrue(u.send("1").contains("What do you need most?"));
        assertTrue(u.send("0").startsWith("END"));          // she stops halfway

        // Nothing identifying is stored anywhere.
        StringBuilder dump = new StringBuilder();
        logs.findAll().forEach(l -> dump.append(l.caseRef).append(l.actor).append(l.detail));
        sessions.findAll().forEach(s -> dump.append(s.state));
        cases.findAll().forEach(c -> dump.append(c.ref).append(c.codeHash));
        assertFalse(dump.toString().contains("+251900000000"));
        assertFalse(dump.toString().contains(code));

        // Resume from another session with code and PIN: continues at the unanswered question.
        Phone u2 = new Phone("s3");
        u2.send(null); u2.send("1"); u2.send("2"); u2.send(code);
        assertTrue(u2.send("2468").contains("Answer questions"));
        u2.send("1");
        assertTrue(u2.send("1").contains("What do you need most?"));
    }

    @Test void ussdScreensFitTheLimit() throws Exception {
        Phone u = new Phone("s4");
        List<String> screens = new ArrayList<>();
        for (String e : new String[]{null, "1", "3", "9", "1", "1111", "1111", "1", "1", "1", "1", "2", "1", "1", "1", "3", "4"}) screens.add(u.send(e));
        for (String s : screens) assertTrue(s.length() - 4 <= 182, s);
    }

    @Test void ussdEndsAfterThreeFailedSignins() throws Exception {
        Phone u = new Phone("s5");
        u.send(null); u.send("1"); u.send("2");
        for (int i = 0; i < 2; i++) { u.send("11112222"); assertTrue(u.send("0001").contains("not recognised")); }
        u.send("11112222");
        assertTrue(u.send("0001").startsWith("END"));
    }

    @Test void ussdStopAccessIsOneStep() throws Exception {
        Case c = healthAndLegal(); shareHealth(c);
        Phone u = new Phone("s6");
        u.send(null); u.send("1"); u.send("2"); u.send(c.code); u.send("4321");
        assertTrue(u.send("4").contains("All sharing stopped (1)"));
    }

    // ---------- Handover ----------

    @Test void healthPassShowsHealthAndRefusesOthers() throws Exception {
        Case c = healthAndLegal(); String pass = shareHealth(c);
        String nurse = staffToken("nurse.a");
        Res r = redeem(nurse, pass);
        assertEquals(200, r.status);
        assertEquals("health", r.map().get("part"));
        assertFalse(r.body.toLowerCase().contains("legal help"));
        long ref = ((Number) r.map().get("referral_id")).longValue();
        assertEquals("health", get("/provider/referrals/" + ref, nurse).map().get("part"));
        assertEquals(403, get("/provider/referrals/" + ref, staffToken("lawyer")).status);
    }

    @Test void passForAnotherProviderIsRefused() throws Exception {
        Case c = healthAndLegal(); String pass = shareHealth(c);
        assertEquals(403, redeem(staffToken("nurse.b"), pass).status);
        assertTrue(get("/cases/me/history", c.token).body.contains("refused:wrong_provider"));
    }

    @Test void usedOrExpiredPassIsRefused() throws Exception {
        Case c = healthAndLegal(); String nurse = staffToken("nurse.a");
        String p1 = shareHealth(c);
        assertEquals(200, redeem(nurse, p1).status);
        assertEquals(403, redeem(nurse, p1).status);
        String p2 = shareHealth(c);
        time.advance(Duration.ofHours(24).plusMinutes(1));
        nurse = staffToken("nurse.a");
        assertEquals(403, redeem(nurse, p2).status);
        String token = (String) post("/cases/session", Map.of("code", c.code, "pin", "4321"), null).map().get("token");
        String h = get("/cases/me/history", token).body;
        assertTrue(h.contains("refused:already_used") && h.contains("refused:expired"));
    }

    @Test void wrongPinLocksTheCode() throws Exception {
        Case c = newCase();
        for (int i = 0; i < 4; i++) assertEquals(403, post("/cases/session", Map.of("code", c.code, "pin", "0000"), null).status);
        assertEquals(429, post("/cases/session", Map.of("code", c.code, "pin", "0000"), null).status);
        assertEquals(429, post("/cases/session", Map.of("code", c.code, "pin", "4321"), null).status);   // right PIN, still locked
        time.advance(Duration.ofMinutes(16));
        assertEquals(200, post("/cases/session", Map.of("code", c.code, "pin", "4321"), null).status);
    }

    @Test void unknownCodeLocksTheSameWay() throws Exception {
        for (int i = 0; i < 4; i++) assertEquals(403, post("/cases/session", Map.of("code", "12345678", "pin", "0000"), null).status);
        assertEquals(429, post("/cases/session", Map.of("code", "12345678", "pin", "0000"), null).status);
    }

    @Test void wrongPassAttemptsLockTheStaffLogin() throws Exception {
        Case c = healthAndLegal(); String good = shareHealth(c);
        String nurse = staffToken("nurse.a");
        for (int i = 0; i < 4; i++) assertEquals(403, redeem(nurse, "9999000" + i).status);
        assertEquals(429, redeem(nurse, "99990009").status);
        assertEquals(429, redeem(nurse, good).status);
    }

    @Test void staffLoginNeedsSecondFactor() throws Exception {
        assertEquals(403, post("/staff/login", Map.of("username", "nurse.a", "password", Support.DEMO_PASSWORD), null).status);
        assertEquals(403, post("/staff/login", Map.of("username", "nurse.a", "password", Support.DEMO_PASSWORD, "totp", "000000"), null).status);
    }

    @Test @SuppressWarnings("unchecked") void everyStaffViewIsInHerHistory() throws Exception {
        Case c = healthAndLegal(); String nurse = staffToken("nurse.a");
        long ref = ((Number) redeem(nurse, shareHealth(c)).map().get("referral_id")).longValue();
        get("/provider/referrals/" + ref, nurse); get("/provider/referrals/" + ref, nurse);
        call(patch("/provider/referrals/" + ref), Map.of("reply", "can_help"), nurse);
        Map<String, Object> hist = get("/cases/me/history", c.token).map();
        List<Map<String, Object>> events = (List<Map<String, Object>>) hist.get("events");
        List<Object> actions = events.stream().filter(e -> "staff:nurse.a".equals(e.get("who"))).map(e -> e.get("action")).toList();
        assertEquals(List.of("redeem", "view", "view", "reply"), actions);
        List<Map<String, Object>> shares = (List<Map<String, Object>>) hist.get("shares");
        assertEquals("Can help, please visit", shares.get(0).get("reply"));
    }

    @Test void stopAccessBlocksTheNextView() throws Exception {
        Case c = healthAndLegal(); String nurse = staffToken("nurse.a");
        long ref = ((Number) redeem(nurse, shareHealth(c)).map().get("referral_id")).longValue();
        String unused = shareHealth(c);
        assertEquals(2, ((Number) post("/cases/me/stop-access", null, c.token).map().get("stopped")).intValue());
        assertEquals(403, get("/provider/referrals/" + ref, nurse).status);
        assertEquals(403, redeem(nurse, unused).status);
    }

    @Test void missedDeadlineReachesCoordinatorWithoutContent() throws Exception {
        Case c = healthAndLegal(); shareHealth(c);
        assertEquals(0, get("/coordinator/overdue", staffToken("coordinator")).list().size());
        time.advance(Duration.ofHours(8).plusMinutes(30));
        String coord = staffToken("coordinator");
        List<Map<String, Object>> late = get("/coordinator/overdue", coord).list();
        assertEquals(1, late.size());
        assertEquals(Set.of("referral_id", "provider", "part_type", "status", "hours_overdue"), late.get(0).keySet());
        assertFalse(late.toString().contains("Less than 3 days"));
        assertEquals(403, get("/provider/referrals/" + late.get(0).get("referral_id"), coord).status);
    }

    @Test void partsAreEncryptedAtRest() throws Exception {
        healthAndLegal();
        for (Part p : parts.findAll()) {
            String raw = new String(p.ciphertext, StandardCharsets.ISO_8859_1);
            assertFalse(raw.contains("when") || raw.contains("need"));
        }
    }

    @Test void editingALogRowBreaksTheChain() throws Exception {
        Case c = healthAndLegal(); shareHealth(c);
        assertTrue(audit.verifyChain());
        AccessLog row = logs.findAll().stream().filter(l -> l.action.equals("shared")).findFirst().orElseThrow();
        row.detail = "nothing to see"; logs.save(row);
        assertFalse(audit.verifyChain());
    }

    @Test void deleteCase() throws Exception {
        Case c = healthAndLegal();
        assertEquals(200, call(delete("/cases/me"), null, c.token).status);
        assertEquals(403, post("/cases/session", Map.of("code", c.code, "pin", "4321"), null).status);
        assertEquals(0, parts.count());
    }

    // ---------- Evidence sealing ----------

    String b64(byte[] b) { return Base64.getEncoder().encodeToString(b); }
    long seal(Case c, byte[] original) throws Exception {
        byte[] ct = ("ciphertext-made-in-browser-" + new StringBuilder(new String(original)).reverse()).getBytes();
        Res r = post("/cases/me/evidence", Map.of("ciphertext_b64", b64(ct), "file_hash", crypto.sha256Hex(original)), c.token);
        assertEquals(200, r.status, r.body);
        return ((Number) r.map().get("evidence_id")).longValue();
    }

    @Test void evidenceIsCiphertextOnlyAndCertificateStatesLimits() throws Exception {
        Case c = newCase(); long id = seal(c, "synthetic photo bytes".getBytes());
        assertFalse(new String(evidence.findAll().get(0).ciphertext).contains("synthetic photo"));
        assertTrue(get("/cases/me/evidence/" + id + "/certificate", c.token).body.contains("does not show that what the file contains is true"));
    }

    @Test void changingOneByteFailsTheFingerprintCheck() throws Exception {
        Case c = newCase(); byte[] original = "synthetic photo bytes".getBytes(); long id = seal(c, original);
        Map<String, Object> ok = post("/cases/me/evidence/" + id + "/verify", Map.of("file_b64", b64(original)), c.token).map();
        assertEquals(true, ok.get("file_matches_seal")); assertEquals(true, ok.get("stored_copy_unchanged"));
        byte[] changed = original.clone(); changed[0] ^= 1;
        assertEquals(false, post("/cases/me/evidence/" + id + "/verify", Map.of("file_b64", b64(changed)), c.token).map().get("file_matches_seal"));
        EvidenceItem e = evidence.findAll().get(0); e.ciphertext = "tampered".getBytes(); evidence.save(e);
        assertEquals(false, post("/cases/me/evidence/" + id + "/verify", Map.of("file_b64", b64(original)), c.token).map().get("stored_copy_unchanged"));
    }

    @Test void emptyOrBadUploadSealsNothing() throws Exception {
        Case c = newCase();
        assertEquals(403, post("/cases/me/evidence", Map.of("ciphertext_b64", "", "file_hash", "a".repeat(64)), c.token).status);
        assertEquals(403, post("/cases/me/evidence", Map.of("ciphertext_b64", "!!!", "file_hash", "a".repeat(64)), c.token).status);
        assertEquals(0, evidence.count());
    }

    @Test void sharingAFileIsASeparateConsentWithItsOwnPass() throws Exception {
        Case c = newCase(); long id = seal(c, "synthetic photo bytes".getBytes());
        String pass = (String) post("/cases/me/evidence/" + id + "/share", Map.of("provider_id", providerId("Demo Legal Aid"), "wrapped_key_for_provider", "opaque"), c.token).map().get("pass");
        String lawyer = staffToken("lawyer");
        Map<String, Object> r = redeem(lawyer, pass).map();
        assertEquals("evidence", r.get("part")); assertNotNull(r.get("ciphertext_b64"));
        Case other = newCase();
        assertEquals(403, post("/cases/me/evidence/" + id + "/share", Map.of("provider_id", providerId("Demo Legal Aid"), "wrapped_key_for_provider", "x"), other.token).status);
        post("/cases/me/stop-access", null, c.token);
        assertEquals(403, get("/provider/referrals/" + r.get("referral_id"), lawyer).status);
    }

    // ---------- Emergency button (simulated) ----------

    Res setContact(Case c, boolean agreed) throws Exception {
        return call(put("/cases/me/emergency/contact"), Map.of("label", "Trusted friend", "number", "+251911000000", "contact_agreed", agreed), c.token);
    }
    long press(Case c, boolean practice, String loc) throws Exception {
        Map<String, Object> body = new HashMap<>(); body.put("practice", practice); body.put("location", loc);
        return ((Number) post("/cases/me/emergency/press", body, c.token).map().get("alert_id")).longValue();
    }
    Map<String, Object> processAlert(Case c, long id, boolean answered) throws Exception {
        return post("/cases/me/emergency/" + id + "/process", Map.of("call_answered", answered), c.token).map();
    }

    @Test void contactNeedsTheTrustedPersonsAgreementAndIsEncrypted() throws Exception {
        Case c = newCase();
        assertEquals(403, setContact(c, false).status);
        assertEquals(403, post("/cases/me/emergency/press", Map.of(), c.token).status);
        assertEquals(200, setContact(c, true).status);
        String raw = new String(contacts.findAll().get(0).sealed, StandardCharsets.ISO_8859_1);
        assertFalse(raw.contains("251911") || raw.contains("Trusted friend"));
    }

    @Test @SuppressWarnings("unchecked") void buttonWaitsOutCancelWindowThenCallsThenMessagesLocation() throws Exception {
        Case c = newCase(); setContact(c, true);
        long a = press(c, false, "9.01,38.75");
        assertEquals(0, ((List<?>) processAlert(c, a, false).get("outbox")).size());
        time.advance(Duration.ofSeconds(11));
        Map<String, Object> out = processAlert(c, a, false);
        List<Map<String, String>> box = (List<Map<String, String>>) out.get("outbox");
        assertEquals(List.of("call", "message"), box.stream().map(m -> m.get("kind")).toList());
        assertTrue(box.get(1).get("body").contains("9.01,38.75"));
        time.advance(Duration.ofMinutes(31));
        assertEquals(1, svc.expireLocations());
    }

    @Test @SuppressWarnings("unchecked") void answeredCallSharesNoLocationAndCancelWorks() throws Exception {
        Case c = newCase(); setContact(c, true);
        long a = press(c, false, "9.01,38.75");
        time.advance(Duration.ofSeconds(11));
        assertEquals(List.of("call"), ((List<Map<String, String>>) processAlert(c, a, true).get("outbox")).stream().map(m -> m.get("kind")).toList());
        long b = press(c, false, null);
        assertEquals("cancelled", post("/cases/me/emergency/" + b + "/cancel", null, c.token).map().get("status"));
        time.advance(Duration.ofSeconds(11));
        assertEquals(0, ((List<?>) processAlert(c, b, false).get("outbox")).size());
    }

    @Test @SuppressWarnings("unchecked") void practiceModeContactsNobodyAndSafeClearsLocation() throws Exception {
        Case c = newCase(); setContact(c, true);
        long a = press(c, true, "1,1");
        time.advance(Duration.ofSeconds(11));
        List<Map<String, String>> box = (List<Map<String, String>>) processAlert(c, a, false).get("outbox");
        assertEquals(1, box.size()); assertTrue(box.get(0).get("body").contains("PRACTICE"));
        long b = press(c, false, "2,2"); time.advance(Duration.ofSeconds(11)); processAlert(c, b, false);
        assertEquals("safe", post("/cases/me/emergency/" + b + "/safe", null, c.token).map().get("status"));
        assertNull(alerts.findById(b).orElseThrow().location);
    }

    // ---------- Witness concerns ----------

    @Test void childConcernRoutingNoNameNoAutoContact() throws Exception {
        Map<String, Object> body = Map.of("about", "child", "saw", List.of("synthetic: loud shouting"), "heard", List.of("synthetic: crying"),
                "guesses", List.of("synthetic: maybe a relative"));
        Map<String, Object> r = post("/concerns", body, null).map();
        assertEquals(true, r.get("unverified"));
        assertTrue(r.get("next").toString().contains("not parents or carers"));
        assertEquals("received", get("/concerns/" + r.get("reference"), null).map().get("status"));
        assertFalse(new String(concerns.findAll().get(0).sealed, StandardCharsets.ISO_8859_1).contains("shouting"));
        assertEquals(403, get("/childcare/concerns", staffToken("nurse.a")).status);
        String cw = staffToken("childworker");
        List<Map<String, Object>> q = get("/childcare/concerns", cw).list();
        assertEquals(List.of("synthetic: loud shouting"), q.get(0).get("saw"));
        assertEquals(List.of("synthetic: maybe a relative"), q.get(0).get("guesses_unverified"));
        post("/childcare/concerns/" + q.get(0).get("id") + "/review", null, cw);
        assertEquals("reviewed", get("/concerns/" + r.get("reference"), null).map().get("status"));
    }

    @Test void adultConcernGetsGuidanceAndIsNotRoutedToChildQueue() throws Exception {
        Map<String, Object> r = post("/concerns", Map.of("about", "adult", "saw", List.of("synthetic")), null).map();
        assertTrue(r.get("guidance").toString().contains("No case is opened"));
        assertEquals(0, get("/childcare/concerns", staffToken("childworker")).list().size());
    }

    @Test void concernFormIsRateLimited() throws Exception {
        List<Integer> codes = new ArrayList<>();
        for (int i = 0; i < 7; i++) codes.add(post("/concerns", Map.of("about", "child", "saw", List.of("synthetic")), null).status);
        assertEquals(List.of(200, 200, 200, 200, 200), codes.subList(0, 5));
        assertEquals(429, codes.get(5));
    }

    // ---------- Admin console ----------

    @Test void adminManagesProvidersAndStaffAndOthersCannot() throws Exception {
        String admin = staffToken("admin");
        assertEquals(403, get("/admin/staff", staffToken("nurse.a")).status);
        Map<String, Object> p = post("/admin/providers", Map.of("name", "Demo New Clinic", "type", "health", "area", "Demo Area 1"), admin).map();
        assertFalse(get("/providers", null).body.contains("Demo New Clinic"));               // unverified providers are not listed
        call(patch("/admin/providers/" + p.get("id")), Map.of("verified", true), admin);
        assertTrue(get("/providers", null).body.contains("Demo New Clinic"));
        Map<String, Object> s = post("/admin/staff", Map.of("username", "nurse.new", "password", "a-long-demo-password", "role", "provider",
                "provider_id", p.get("id")), admin).map();
        assertNotNull(s.get("totp_secret"));
        assertEquals(403, post("/admin/staff", Map.of("username", "x", "password", "short", "role", "admin"), admin).status);
        call(patch("/admin/staff/" + s.get("id")), Map.of("active", false), admin);
        assertEquals(403, post("/staff/login", Map.of("username", "nurse.new", "password", "a-long-demo-password",
                "totp", Totp.code((String) s.get("totp_secret"), time.now().getEpochSecond())), null).status);
        assertEquals(true, get("/admin/log", admin).map().get("chain_ok"));
    }

    @Test void totpMatchesRfc6238Vector() {
        // RFC 6238 test secret "12345678901234567890" (base32), time 59 -> 94287082, so the 6-digit code is 287082
        assertEquals("287082", Totp.code("GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ", 59));
    }
}
