package com.adera.controller;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import com.adera.service.*;
import com.adera.controller.*;


import com.adera.model.*;
import com.fasterxml.jackson.annotation.JsonProperty;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import jakarta.servlet.http.HttpServletRequest;

import java.util.*;

import static com.adera.util.Questions.*;

/** All HTTP endpoints. Refusals become 403 (429 when locked) with a safe message. */
@RestController
public class Api {
    private final AderaService svc; private final Ussd ussd; private final Crypto crypto;

    public Api(AderaService svc, Ussd ussd, Crypto crypto) { this.svc = svc; this.ussd = ussd; this.crypto = crypto; }

    // ---------- USSD ----------

    /** Gateway callback. phoneNumber is deliberately ignored and never stored. */
    @PostMapping(value = "/ussd", produces = MediaType.TEXT_PLAIN_VALUE)
    String ussdCallback(@RequestParam(defaultValue = "") String sessionId, @RequestParam(defaultValue = "") String text) {
        return ussd.handle(sessionId, text);
    }

    // ---------- Survivor ----------

    record PinIn(String pin) {}
    record SignIn(String code, String pin) {}
    record AnswersIn(Map<String, Integer> answers) {}
    record ShareIn(String part, @JsonProperty("provider_id") Long providerId, String purpose) {}

    @GetMapping("/questions")
    Map<String, Object> questions() {
        Map<String, Object> out = new LinkedHashMap<>();
        for (String p : PART_ORDER) {
            List<Map<String, Object>> qs = new ArrayList<>();
            for (Q q : forPart(p)) qs.add(Map.of("id", q.id(), "text", q.text(), "options", q.options()));
            out.put(p, qs);
        }
        return out;
    }

    @GetMapping("/info")
    Map<String, Object> info() {
        return Map.of("privacy_first", PRIVACY_FIRST, "urgent_help", URGENT_HELP, "parts", PARTS,
                "legal_note", "A provider may have a legal duty to report. Ask them before you share.");
    }

    @PostMapping("/cases")
    Map<String, Object> createCase(@RequestBody PinIn b) {
        AderaService.NewCase nc = svc.createCase(b.pin());
        return Map.of("code", nc.code(), "token", svc.startSession("survivor", nc.entity().id, AderaService.SURVIVOR_SESSION),
                "note", "Keep your code safe. It will not be shown again.");
    }

    @PostMapping("/cases/session")
    Map<String, Object> openCase(@RequestBody SignIn b) {
        CaseEntity c = svc.openCase(b.code(), b.pin());
        return Map.of("token", svc.startSession("survivor", c.id, AderaService.SURVIVOR_SESSION));
    }

    @GetMapping("/cases/me/parts")
    Map<String, Object> myParts(@RequestHeader(value = "Authorization", required = false) String a) {
        CaseEntity c = svc.currentCase(a);
        Map<String, Object> out = new LinkedHashMap<>();
        for (String p : PART_ORDER) out.put(p, Map.of("answers", svc.answers(c, p), "next", svc.nextUnanswered(c, p)));
        return out;
    }

    @PutMapping("/cases/me/parts/{part}")
    Map<String, Object> savePart(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable String part, @RequestBody AnswersIn b) {
        CaseEntity c = svc.currentCase(a);
        b.answers().forEach((q, v) -> svc.saveAnswer(c, part, q, v));
        return Map.of("saved", true, "next_unanswered", svc.nextUnanswered(c, part));
    }

    @PostMapping("/cases/me/grants")
    Map<String, Object> share(@RequestHeader(value = "Authorization", required = false) String a, @RequestBody ShareIn b) {
        String code = svc.sharePart(svc.currentCase(a), b.part(), b.providerId(), b.purpose());
        return Map.of("pass", code, "part", b.part(), "pass_expires_in_hours", 24);
    }

    @PostMapping("/cases/me/stop-access")
    Map<String, Object> stop(@RequestHeader(value = "Authorization", required = false) String a) {
        return Map.of("stopped", svc.stopAccess(svc.currentCase(a)));
    }

    @GetMapping("/cases/me/history")
    Map<String, Object> history(@RequestHeader(value = "Authorization", required = false) String a) { return svc.history(svc.currentCase(a)); }

    @DeleteMapping("/cases/me")
    Map<String, Object> deleteCase(@RequestHeader(value = "Authorization", required = false) String a) {
        svc.deleteCase(svc.currentCase(a));
        return Map.of("deleted", true, "cannot_undo", "A provider may already have seen what you shared.");
    }

    @GetMapping("/providers")
    List<Map<String, Object>> providers(@RequestParam(required = false) String area, @RequestParam(required = false) String part) {
        return svc.listProviders(area, part).stream().map(Api::providerView).toList();
    }

    // ---------- Evidence sealing ----------

    record EvidenceIn(@JsonProperty("ciphertext_b64") String ciphertextB64, @JsonProperty("file_hash") String fileHash, String kind, String title) {}
    record VerifyIn(@JsonProperty("file_b64") String fileB64) {}
    record ShareEvidenceIn(@JsonProperty("provider_id") Long providerId, @JsonProperty("wrapped_key_for_provider") String wrappedKeyForProvider) {}

    @GetMapping("/cases/me/evidence")
    List<Map<String, Object>> evidenceList(@RequestHeader(value = "Authorization", required = false) String a) { return svc.listEvidence(svc.currentCase(a)); }

    @PostMapping("/cases/me/evidence")
    Map<String, Object> seal(@RequestHeader(value = "Authorization", required = false) String a, @RequestBody EvidenceIn b) {
        EvidenceItem e = svc.sealEvidence(svc.currentCase(a), b.ciphertextB64(), b.fileHash(), b.kind(), b.title());
        return Map.of("evidence_id", e.id, "sealed_at", e.sealedAt.toString(),
                "note", "Originals may remain in your gallery or backups. Keep your recovery phrase: if you lose it the file cannot be opened.");
    }

    @GetMapping("/cases/me/evidence/{id}/certificate")
    Map<String, Object> certificate(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id) { return svc.certificate(svc.currentCase(a), id); }

    @PostMapping("/cases/me/evidence/{id}/verify")
    Map<String, Object> verify(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id, @RequestBody VerifyIn b) {
        return svc.verifyEvidence(svc.currentCase(a), id, Base64.getDecoder().decode(b.fileB64()));
    }

    @PostMapping("/cases/me/evidence/{id}/share")
    Map<String, Object> shareEvidence(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id, @RequestBody ShareEvidenceIn b) {
        return Map.of("pass", svc.shareEvidence(svc.currentCase(a), id, b.providerId(), b.wrappedKeyForProvider()), "pass_expires_in_hours", 24);
    }

    // ---------- Emergency button (simulated) ----------

    record ContactIn(String label, String number, @JsonProperty("contact_agreed") boolean contactAgreed) {}
    record PressIn(boolean practice, String location) {}
    record ProcessIn(@JsonProperty("call_answered") boolean callAnswered) {}

    @GetMapping("/cases/me/emergency")
    Map<String, Object> emergencyState(@RequestHeader(value = "Authorization", required = false) String a) {
        return Map.of("contact_set", svc.hasContact(svc.currentCase(a)));
    }

    @PutMapping("/cases/me/emergency/contact")
    Map<String, Object> setContact(@RequestHeader(value = "Authorization", required = false) String a, @RequestBody ContactIn b) {
        svc.setContact(svc.currentCase(a), b.label(), b.number(), b.contactAgreed());
        return Map.of("saved", true, "warning", "If someone finds this setup they may see the contact.");
    }

    @DeleteMapping("/cases/me/emergency/contact")
    Map<String, Object> removeContact(@RequestHeader(value = "Authorization", required = false) String a) {
        svc.removeContact(svc.currentCase(a)); return Map.of("removed", true);
    }

    @PostMapping("/cases/me/emergency/press")
    Map<String, Object> press(@RequestHeader(value = "Authorization", required = false) String a, @RequestBody PressIn b) {
        EmergencyAlert al = svc.pressButton(svc.currentCase(a), b.practice(), b.location());
        return Map.of("alert_id", al.id, "cancel_until", al.cancelUntil.toString(), "practice", al.practice);
    }

    @PostMapping("/cases/me/emergency/{id}/cancel")
    Map<String, Object> cancel(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id) {
        return Map.of("status", svc.cancelAlert(svc.currentCase(a), id).status);
    }

    @PostMapping("/cases/me/emergency/{id}/safe")
    Map<String, Object> safe(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id) {
        return Map.of("status", svc.markSafe(svc.currentCase(a), id).status);
    }

    /** Simulated calling service. Real calls need a native app or a calling provider. */
    @PostMapping("/cases/me/emergency/{id}/process")
    Map<String, Object> process(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id, @RequestBody ProcessIn b) {
        CaseEntity c = svc.currentCase(a);
        EmergencyAlert al = svc.processAlert(c, id, b.callAnswered());
        return Map.of("status", al.status, "outbox", svc.alertOutbox(c, id), "help_numbers", URGENT_HELP);
    }

    // ---------- Witness concerns ----------

    record ConcernIn(String about, List<String> saw, List<String> heard, List<String> told, List<String> guesses, String callback) {}

    @GetMapping("/concerns/guidance")
    Map<String, Object> guidance() {
        return Map.of("urgent", "If a child is in immediate danger, go to safety and call the police or an ambulance first.",
                "dont", AderaService.CONCERN_DONT, "child_words", AderaService.CHILD_WORDS,
                "helpline_note", "Confirm the child helpline by calling it before real use (sources list 919 and 116).");
    }

    @PostMapping("/concerns")
    Map<String, Object> concern(@RequestBody ConcernIn b, HttpServletRequest req) {
        return svc.submitConcern(crypto.keyedHash("client", req.getRemoteAddr()), b.about(), b.saw(), b.heard(), b.told(), b.guesses(), b.callback());
    }

    @GetMapping("/concerns/{ref}")
    Map<String, String> concernStatus(@PathVariable String ref) { return svc.concernStatus(ref); }

    // ---------- Staff: provider, coordinator, child protection ----------

    record StaffLogin(String username, String password, String totp) {}
    record RedeemIn(@JsonProperty("pass_code") String passCode) {}
    record ReplyIn(String reply) {}

    @PostMapping("/staff/login")
    Map<String, Object> staffLogin(@RequestBody StaffLogin b) {
        String token = svc.staffLogin(b.username(), b.password(), b.totp());
        StaffUser u = svc.staffByName(b.username());
        return Map.of("token", token, "role", u.role, "username", u.username);
    }

    @PostMapping("/staff/logout")
    Map<String, Object> staffLogout(@RequestHeader(value = "Authorization", required = false) String a) {
        svc.currentStaff(a); svc.staffLogout(a); return Map.of("ok", true);
    }

    @PostMapping("/provider/redeem")
    Map<String, Object> redeem(@RequestHeader(value = "Authorization", required = false) String a, @RequestBody RedeemIn b) {
        return svc.redeemPass(svc.currentStaff(a), b.passCode());
    }

    @GetMapping("/provider/referrals")
    List<Map<String, Object>> myReferrals(@RequestHeader(value = "Authorization", required = false) String a) { return svc.myReferrals(svc.currentStaff(a)); }

    @GetMapping("/provider/referrals/{id}")
    Map<String, Object> viewReferral(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id) {
        return svc.viewReferral(svc.currentStaff(a), id);
    }

    @PatchMapping("/provider/referrals/{id}")
    Map<String, Object> reply(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id, @RequestBody ReplyIn b) {
        svc.replyReferral(svc.currentStaff(a), id, b.reply()); return Map.of("ok", true);
    }

    @GetMapping("/provider/replies")
    Map<String, String> replyOptions() { return REPLIES; }

    @GetMapping("/coordinator/overdue")
    List<Map<String, Object>> overdue(@RequestHeader(value = "Authorization", required = false) String a) { return svc.overdue(svc.currentStaff(a)); }

    @GetMapping("/childcare/concerns")
    List<Map<String, Object>> childQueue(@RequestHeader(value = "Authorization", required = false) String a) { return svc.concernQueue(svc.currentStaff(a)); }

    @PostMapping("/childcare/concerns/{id}/review")
    Map<String, Object> childReview(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id) {
        svc.reviewConcern(svc.currentStaff(a), id); return Map.of("ok", true);
    }

    static Map<String, Object> providerView(Provider p) {
        Map<String, Object> m = new java.util.LinkedHashMap<>(Map.of("id", p.id, "name", p.name, "type", p.type, "area", p.area));
        if (p.latitude != null && p.longitude != null) {
            m.put("latitude", p.latitude);
            m.put("longitude", p.longitude);
            m.put("location_is_demo", Boolean.TRUE.equals(p.demoLocation));
        }
        return m;
    }

    // ---------- Admin ----------

    record ProviderIn(String name, String type, String area, Double latitude, Double longitude) {}
    record VerifyProviderIn(boolean verified) {}
    record StaffIn(String username, String password, String role, @JsonProperty("provider_id") Long providerId) {}
    record ActiveIn(boolean active) {}

    @GetMapping("/admin/stats")
    Map<String, Object> stats(@RequestHeader(value = "Authorization", required = false) String a) { return svc.adminStats(svc.currentStaff(a)); }

    @GetMapping("/admin/providers")
    List<Map<String, Object>> adminProviders(@RequestHeader(value = "Authorization", required = false) String a) { return svc.adminProviders(svc.currentStaff(a)); }

    @PostMapping("/admin/providers")
    Map<String, Object> addProvider(@RequestHeader(value = "Authorization", required = false) String a, @RequestBody ProviderIn b) {
        Provider p = svc.adminAddProvider(svc.currentStaff(a), b.name(), b.type(), b.area(), b.latitude(), b.longitude());
        return Map.of("id", p.id, "verified", false);
    }

    @PatchMapping("/admin/providers/{id}")
    Map<String, Object> verifyProvider(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id, @RequestBody VerifyProviderIn b) {
        svc.adminVerifyProvider(svc.currentStaff(a), id, b.verified()); return Map.of("ok", true);
    }

    @GetMapping("/admin/staff")
    List<Map<String, Object>> adminStaff(@RequestHeader(value = "Authorization", required = false) String a) { return svc.adminStaff(svc.currentStaff(a)); }

    @PostMapping("/admin/staff")
    Map<String, Object> createStaff(@RequestHeader(value = "Authorization", required = false) String a, @RequestBody StaffIn b) {
        return svc.adminCreateStaff(svc.currentStaff(a), b.username(), b.password(), b.role(), b.providerId());
    }

    @PatchMapping("/admin/staff/{id}")
    Map<String, Object> setActive(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable Long id, @RequestBody ActiveIn b) {
        svc.adminSetActive(svc.currentStaff(a), id, b.active()); return Map.of("ok", true);
    }

    @GetMapping("/admin/log")
    Map<String, Object> adminLog(@RequestHeader(value = "Authorization", required = false) String a) { return svc.adminLog(svc.currentStaff(a)); }
}
