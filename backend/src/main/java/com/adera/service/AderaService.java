package com.adera.service;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import com.adera.service.*;
import com.adera.controller.*;


import com.adera.model.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.time.Instant;
import java.util.*;

import static com.adera.util.Questions.*;

/** Business rules shared by USSD, the survivor API, staff and admin. */
@Service
@Transactional(noRollbackFor = Refused.class)   // refused attempts must still keep their log row and lockout count
public class AderaService {
    public static final Duration CANCEL_WINDOW = Duration.ofSeconds(10);
    public static final Duration LOCATION_TTL = Duration.ofMinutes(30);
    public static final Duration SURVIVOR_SESSION = Duration.ofMinutes(15);
    public static final Duration STAFF_SESSION = Duration.ofHours(8);
    public static final String CERT_LIMITS = "This shows the file has not changed since it was sealed at the time above. "
            + "It does not show that what the file contains is true.";
    public static final List<String> CONCERN_DONT = List.of("Do not confront the suspect.",
            "Do not question the child again and again.", "Do not photograph injuries.", "Do not post about it online.");
    public static final String ADULT_GUIDANCE = "You can offer to listen and share the service list. Do not contact her "
            + "or act for her. She decides what to do. No case is opened for her.";
    public static final List<String> CHILD_WORDS = List.of("You are not in trouble.", "You can tell a person you trust.", "Adults can help.");
    public static final int CONCERN_LIMIT_NOTE = 5;

    final Repos.Cases cases; final Repos.Parts parts; final Repos.Providers providers; final Repos.Staff staff;
    final Repos.Grants grants; final Repos.Passes passes; final Repos.Referrals referrals; final Repos.Sessions sessions;
    final Repos.Logs logs; final Repos.Evidence evidence; final Repos.Contacts contacts; final Repos.Alerts alerts;
    final Repos.Outboxes outbox; final Repos.Concerns concerns;
    final AudioRecordingService audioSvc; final LocalizationService langSvc; final SafeModeService safeSvc; final OfflineSyncService syncSvc;
    final Crypto crypto; final Audit audit; final Lockout lockout; final AderaProps props; final Time time;

    public AderaService(Repos.Cases cases, Repos.Parts parts, Repos.Providers providers, Repos.Staff staff,
                        Repos.Grants grants, Repos.Passes passes, Repos.Referrals referrals, Repos.Sessions sessions,
                        Repos.Logs logs, Repos.Evidence evidence, Repos.Contacts contacts, Repos.Alerts alerts,
                        Repos.Outboxes outbox, Repos.Concerns concerns, AudioRecordingService audioSvc, LocalizationService langSvc, SafeModeService safeSvc, OfflineSyncService syncSvc, Crypto crypto, Audit audit, Lockout lockout,
                        AderaProps props, Time time) {
        this.cases = cases; this.parts = parts; this.providers = providers; this.staff = staff; this.grants = grants;
        this.passes = passes; this.referrals = referrals; this.sessions = sessions; this.logs = logs;
        this.evidence = evidence; this.contacts = contacts; this.alerts = alerts; this.outbox = outbox;
        this.concerns = concerns; this.audioSvc = audioSvc; this.langSvc = langSvc; this.safeSvc = safeSvc; this.syncSvc = syncSvc; this.crypto = crypto; this.audit = audit; this.lockout = lockout;
        this.props = props; this.time = time;
    }

    // Accessors: callers hold the transactional proxy, so they must not read its fields directly.
    public CaseEntity caseById(Long id) { return cases.findById(id).orElse(null); }
    public Provider providerById(Long id) { return providers.findById(id).orElseThrow(); }
    public StaffUser staffByName(String username) { return staff.findByUsernameAndActiveTrue(username).orElseThrow(); }

    // ---------- Sessions ----------

    public String startSession(String kind, Long subjectId, Duration ttl) {
        String token = crypto.newToken();
        SessionEntity s = new SessionEntity();
        s.tokenHash = crypto.keyedHash("session", token); s.kind = kind; s.subjectId = subjectId;
        s.expiresAt = time.now().plus(ttl);
        sessions.save(s);
        return token;
    }

    private SessionEntity session(String authHeader, String kind) {
        if (authHeader == null || !authHeader.startsWith("Bearer ")) throw new Refused("Sign in first");
        SessionEntity s = sessions.findById(crypto.keyedHash("session", authHeader.substring(7))).orElse(null);
        if (s == null || !s.kind.equals(kind) || s.expiresAt.isBefore(time.now())) throw new Refused("Sign in first");
        return s;
    }

    public CaseEntity currentCase(String auth) {
        CaseEntity c = cases.findById(session(auth, "survivor").subjectId).orElse(null);
        if (c == null || c.deletedAt != null) throw new Refused("Sign in first");
        return c;
    }

    public StaffUser currentStaff(String auth) {
        StaffUser u = staff.findById(session(auth, "staff").subjectId).orElse(null);
        if (u == null || !u.active) throw new Refused("Sign in first");
        return u;
    }

    public void staffLogout(String auth) { sessions.deleteById(crypto.keyedHash("session", auth.substring(7))); }

    // ---------- Cases ----------

    public record NewCase(CaseEntity entity, String code) {}

    public NewCase createCase(String pin) {
        if (pin == null || !pin.matches("\\d{4}")) throw new Refused("PIN must be 4 digits");
        String code, hash;
        do { code = crypto.randomDigits(8); hash = crypto.keyedHash("case", code); } while (cases.existsByCodeHash(hash));
        CaseEntity c = new CaseEntity();
        c.ref = crypto.newToken().substring(0, 24); c.codeHash = hash; c.pinHash = crypto.hashSecret(pin);
        c.createdAt = time.now();
        cases.save(c);
        audit.log("survivor", "case_created", "ok", c.ref);
        return new NewCase(c, code);
    }

    public CaseEntity openCase(String code, String pin) {
        code = code == null ? "" : code.trim(); pin = pin == null ? "" : pin;
        // The lock key is the typed code, real or not, so a lock reveals nothing about which codes exist.
        if (lockout.isLocked("pin", code)) throw Refused.locked();
        CaseEntity c = cases.findByCodeHashAndDeletedAtIsNull(crypto.keyedHash("case", code)).orElse(null);
        boolean ok = crypto.verifySecret(c != null ? c.pinHash : crypto.dummyHash, pin) && c != null;
        if (!ok) {
            boolean now = lockout.failure("pin", code);
            if (c != null) audit.log("someone", "sign_in", now ? "locked" : "wrong_pin", c.ref);
            throw now ? Refused.locked() : new Refused("Code or PIN not recognised");
        }
        lockout.success("pin", code);
        audit.log("survivor", "sign_in", "ok", c.ref);
        return c;
    }

    public void deleteCase(CaseEntity c) {
        stopAccess(c);
        parts.deleteAll(parts.findByCaseId(c.id));
        evidence.deleteAll(evidence.findByCaseId(c.id));
        audioSvc.deleteAllForCase(c.id);
        langSvc.deleteFor(c.id);
        safeSvc.deleteFor(c.id);
        syncSvc.deleteFor(c.id);
        contacts.deleteById(c.id);
        c.deletedAt = time.now();
        c.codeHash = crypto.keyedHash("deleted", crypto.newToken());   // the code can never open it again
        cases.save(c);
        audit.log("survivor", "case_deleted", "ok", c.ref);
    }

    // ---------- Parts (short menu answers) ----------

    public Map<String, Integer> answers(CaseEntity c, String part) {
        Part p = parts.findByCaseIdAndType(c.id, part).orElse(null);
        if (p == null) return new LinkedHashMap<>();
        Map<String, Integer> out = new LinkedHashMap<>();
        crypto.decrypt(p.ciphertext, p.wrappedKey).forEach((k, v) -> out.put(k, ((Number) v).intValue()));
        return out;
    }

    public void saveAnswer(CaseEntity c, String part, String qid, int value) {
        if (!PARTS.containsKey(part) || !Questions.valid(part, qid, value)) throw new Refused("Not a valid choice");
        Map<String, Integer> a = answers(c, part);
        a.put(qid, value);
        byte[][] enc = crypto.encrypt(new LinkedHashMap<>(a));
        Part p = parts.findByCaseIdAndType(c.id, part).orElseGet(() -> { Part n = new Part(); n.caseId = c.id; n.type = part; return n; });
        p.ciphertext = enc[0]; p.wrappedKey = enc[1]; p.updatedAt = time.now();
        parts.save(p);
    }

    /** @return index of the first unanswered question, or -1 when all are answered */
    public int nextUnanswered(CaseEntity c, String part) {
        Map<String, Integer> a = answers(c, part);
        List<Q> qs = forPart(part);
        for (int i = 0; i < qs.size(); i++) if (!a.containsKey(qs.get(i).id())) return i;
        return -1;
    }

    // ---------- Providers and sharing ----------

    public List<Provider> listProviders(String area, String type) {
        return providers.findByVerifiedAtIsNotNullOrderById().stream()
                .filter(p -> area == null || area.equals(p.area)).filter(p -> type == null || type.equals(p.type)).toList();
    }

    private Provider verifiedProvider(Long id) {
        Provider p = id == null ? null : providers.findById(id).orElse(null);
        if (p == null || p.verifiedAt == null) throw new Refused("Not a verified provider");
        return p;
    }

    /** Creates grant, one-time pass and referral. Returns the pass shown to her once. */
    private String grantWithPass(CaseEntity c, String partType, Provider prov, String purpose, Long evidenceId, Long recordingId, String shareKey, String logDetail) {
        Instant t = time.now();
        GrantEntity g = new GrantEntity();
        g.caseId = c.id; g.partType = partType; g.providerId = prov.id; g.purpose = purpose;
        g.evidenceId = evidenceId; g.recordingId = recordingId; g.shareKey = shareKey; g.createdAt = t; g.expiresAt = t.plus(props.grantTtl());
        grants.save(g);
        String code, hash;
        do { code = crypto.randomDigits(8); hash = crypto.keyedHash("pass", code); } while (passes.existsByPassHash(hash));
        OneTimePass p = new OneTimePass(); p.grantId = g.id; p.passHash = hash; p.expiresAt = t.plus(props.passTtl());
        passes.save(p);
        Referral r = new Referral(); r.grantId = g.id; r.status = "sent"; r.respondBy = t.plus(props.responseDeadline());
        referrals.save(r);
        audit.log("survivor", "shared", "ok", c.ref, logDetail + " with " + prov.name);
        return code;
    }

    public String sharePart(CaseEntity c, String part, Long providerId, String purpose) {
        Provider prov = verifiedProvider(providerId);
        if (!PARTS.containsKey(part) || answers(c, part).isEmpty()) throw new Refused("Answer the questions for this part first");
        return grantWithPass(c, part, prov, purpose == null ? "referral" : purpose, null, null, null, part);
    }

    /** A separate consent for one recording. She must name the provider. Nothing is shared by default. */
    public String shareRecording(CaseEntity c, String part, Long recordingId, Long providerId) {
        return grantWithPass(c, part, verifiedProvider(providerId), part, null, recordingId, null, part + " recording " + recordingId);
    }

    public int stopAccess(CaseEntity c) {
        Instant t = time.now(); int n = 0;
        for (GrantEntity g : grants.findByCaseIdAndRevokedAtIsNull(c.id)) {
            g.revokedAt = t; grants.save(g);
            referrals.findByGrantId(g.id).ifPresent(r -> { if (!"answered".equals(r.status)) { r.status = "withdrawn"; referrals.save(r); } });
            n++;
        }
        audit.log("survivor", "stop_access", "ok", c.ref, n + " share(s) stopped");
        return n;
    }

    private boolean active(GrantEntity g) { return g.revokedAt == null && g.expiresAt.isAfter(time.now()); }

    public Map<String, Object> history(CaseEntity c) {
        List<Map<String, Object>> events = new ArrayList<>();
        for (AccessLog l : logs.findByCaseRefOrderBySeq(c.ref))
            events.add(Map.of("at", l.at.toString().substring(0, 16), "who", l.actor, "action", l.action, "result", l.result, "detail", l.detail));
        List<Map<String, Object>> shares = new ArrayList<>();
        for (GrantEntity g : grants.findByCaseIdOrderById(c.id)) {
            Referral r = referrals.findByGrantId(g.id).orElse(null);
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("part", g.partType); m.put("provider", providers.findById(g.providerId).map(p -> p.name).orElse("?"));
            m.put("active", active(g)); m.put("status", r == null ? null : r.status);
            m.put("reply", r != null && r.reply != null ? REPLIES.get(r.reply) : null);
            shares.add(m);
        }
        return Map.of("shares", shares, "events", events);
    }

    // ---------- Staff ----------

    public String staffLogin(String username, String password, String totp) {
        username = username == null ? "" : username;
        if (lockout.isLocked("staff_login", username)) throw Refused.locked();
        StaffUser u = staff.findByUsernameAndActiveTrue(username).orElse(null);
        boolean ok = crypto.verifySecret(u != null ? u.passwordHash : crypto.dummyHash, password == null ? "" : password) && u != null;
        if (ok && props.isRequireTotp()) ok = Totp.verify(u.totpSecret, totp, time.now().getEpochSecond());
        if (!ok) {
            boolean now = lockout.failure("staff_login", username);
            audit.log("staff:" + username, "login", "refused", null);
            throw now ? Refused.locked() : new Refused("Login failed");
        }
        lockout.success("staff_login", username);
        audit.log("staff:" + username, "login", "ok", null);
        return startSession("staff", u.id, STAFF_SESSION);
    }

    private static String actor(StaffUser s) { return "staff:" + s.username; }

    private Map<String, Object> partView(GrantEntity g) {
        Map<String, Object> m = new LinkedHashMap<>();
        if (g.evidenceId != null) {
            EvidenceItem ev = evidence.findById(g.evidenceId).orElseThrow();
            m.put("part", "evidence"); m.put("ciphertext_b64", Base64.getEncoder().encodeToString(ev.ciphertext));
            m.put("file_hash", ev.fileHash); m.put("sealed_at", ev.sealedAt.toString());
            m.put("wrapped_key_for_provider", g.shareKey);
            return m;
        }
        if (g.recordingId != null) {
            RecordingMetadata r = audioSvc.byId(g.recordingId);
            m.put("part", g.partType); m.put("audio", true); m.put("duration_ms", r.durationMs); m.put("size_bytes", r.sizeBytes);
            m.put("mime", r.mime); m.put("language", r.language); m.put("file_hash_sha256", r.fileHash);
            m.put("integrity_note", EvidenceIntegrityService.NOTE);
            return m;
        }
        CaseEntity c = cases.findById(g.caseId).orElseThrow();
        List<String> labels = new ArrayList<>();
        answers(c, g.partType).forEach((q, v) -> labels.add(label(g.partType, q, v)));
        m.put("part", g.partType); m.put("answers", labels);
        return m;
    }

    public Map<String, Object> redeemPass(StaffUser s, String passCode) {
        if (!"provider".equals(s.role)) throw new Refused("Only provider staff can redeem passes");
        if (lockout.isLocked("pass", String.valueOf(s.id))) { audit.log(actor(s), "redeem", "locked", null); throw Refused.locked(); }
        OneTimePass otp = passes.findByPassHash(crypto.keyedHash("pass", passCode == null ? "" : passCode.trim())).orElse(null);
        GrantEntity g = otp == null ? null : grants.findById(otp.grantId).orElse(null);
        CaseEntity c = g == null ? null : cases.findById(g.caseId).orElse(null);
        String reason = null;
        if (otp == null) reason = "unknown_pass";
        else if (otp.usedAt != null) reason = "already_used";
        else if (!otp.expiresAt.isAfter(time.now())) reason = "expired";
        else if (g.revokedAt != null) reason = "access_stopped";
        else if (!Objects.equals(g.providerId, s.providerId)) reason = "wrong_provider";
        else if (c == null || c.deletedAt != null) reason = "case_deleted";
        if (reason != null) {
            boolean now = lockout.failure("pass", String.valueOf(s.id));
            audit.log(actor(s), "redeem", "refused:" + reason, c == null ? null : c.ref);
            throw now ? Refused.locked() : new Refused("This pass cannot be used", reason);
        }
        lockout.success("pass", String.valueOf(s.id));
        otp.usedAt = time.now(); otp.usedBy = s.id; passes.save(otp);
        Referral r = referrals.findByGrantId(g.id).orElseThrow();
        r.status = "opened"; referrals.save(r);
        audit.log(actor(s), "redeem", "ok", c.ref, g.partType + " at " + providers.findById(s.providerId).map(p -> p.name).orElse(""));
        Map<String, Object> out = partView(g);
        out.put("referral_id", r.id); out.put("respond_by", r.respondBy.toString());
        return out;
    }

    private record Ref(Referral r, GrantEntity g, CaseEntity c) {}

    private Ref staffReferral(StaffUser s, Long id) {
        Referral r = id == null ? null : referrals.findById(id).orElse(null);
        GrantEntity g = r == null ? null : grants.findById(r.grantId).orElse(null);
        CaseEntity c = g == null ? null : cases.findById(g.caseId).orElse(null);
        OneTimePass otp = g == null ? null : passes.findByGrantId(g.id).orElse(null);
        String reason = null;
        if (r == null) reason = "unknown_referral";
        else if (!"provider".equals(s.role) || !Objects.equals(g.providerId, s.providerId)) reason = "wrong_provider";
        else if (otp == null || otp.usedAt == null) reason = "pass_not_redeemed";
        else if (!active(g)) reason = g.revokedAt != null ? "access_stopped" : "expired";
        else if (c == null || c.deletedAt != null) reason = "case_deleted";
        if (reason != null) {
            audit.log(actor(s), "view", "refused:" + reason, c == null ? null : c.ref);
            throw new Refused("Access refused", reason);
        }
        return new Ref(r, g, c);
    }

    public Map<String, Object> viewReferral(StaffUser s, Long id) {
        Ref x = staffReferral(s, id);
        audit.log(actor(s), "view", "ok", x.c.ref, x.g.partType);
        Map<String, Object> out = partView(x.g);
        out.put("referral_id", x.r.id); out.put("status", x.r.status); out.put("respond_by", x.r.respondBy.toString());
        return out;
    }

    /** Provider listens to a shared recording. Same checks as viewing, and each play is logged. */
    public record Played(byte[] bytes, String mime) {}
    public Played playShared(StaffUser s, Long id) {
        Ref x = staffReferral(s, id);
        if (x.g.recordingId == null) throw new Refused("Nothing to play here");
        RecordingMetadata r = audioSvc.byId(x.g.recordingId);
        audit.log(actor(s), "play_audio", "ok", x.c.ref, x.g.partType);
        return new Played(audioSvc.read(r), r.mime);
    }

    public void replyReferral(StaffUser s, Long id, String reply) {
        if (!REPLIES.containsKey(reply)) throw new Refused("Choose one of the fixed replies");
        Ref x = staffReferral(s, id);
        x.r.reply = reply; x.r.status = "answered"; referrals.save(x.r);
        audit.log(actor(s), "reply", "ok", x.c.ref, REPLIES.get(reply));
    }

    /** Provider's own opened referrals, so staff can come back to a case without the pass. No content. */
    public List<Map<String, Object>> myReferrals(StaffUser s) {
        if (!"provider".equals(s.role)) throw new Refused("Provider staff only");
        List<Map<String, Object>> out = new ArrayList<>();
        for (Referral r : referrals.findAll()) {
            GrantEntity g = grants.findById(r.grantId).orElse(null);
            if (g == null || !Objects.equals(g.providerId, s.providerId) || !active(g)) continue;
            OneTimePass otp = passes.findByGrantId(g.id).orElse(null);
            if (otp == null || otp.usedAt == null) continue;
            out.add(Map.of("referral_id", r.id, "part", g.partType, "status", r.status, "respond_by", r.respondBy.toString()));
        }
        return out;
    }

    // ---------- Coordinator: late-referral alert (no content) ----------

    public int raiseLateAlerts() {
        int n = 0; Instant t = time.now();
        for (Referral r : referrals.late(t)) {
            if (r.alertedAt == null) {
                r.alertedAt = t; referrals.save(r);
                audit.log("system", "late_referral_alert", "raised", null, "referral " + r.id);
                n++;
            }
        }
        return n;
    }

    public List<Map<String, Object>> overdue(StaffUser s) {
        if (!"coordinator".equals(s.role)) throw new Refused("Coordinators only");
        raiseLateAlerts();
        Instant t = time.now();
        List<Map<String, Object>> out = new ArrayList<>();
        for (Referral r : referrals.late(t)) {
            GrantEntity g = grants.findById(r.grantId).orElseThrow();
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("referral_id", r.id); m.put("provider", providers.findById(g.providerId).map(p -> p.name).orElse("?"));
            m.put("part_type", g.partType); m.put("status", r.status);
            m.put("hours_overdue", Math.round(Duration.between(r.respondBy, t).toMinutes() / 6.0) / 10.0);
            out.add(m);
        }
        audit.log(actor(s), "view_overdue", "ok", null, out.size() + " late");
        return out;
    }

    // ---------- Admin ----------

    private void admin(StaffUser s) { if (!"admin".equals(s.role)) throw new Refused("Administrators only"); }

    public List<Map<String, Object>> adminProviders(StaffUser s) {
        admin(s);
        List<Map<String, Object>> out = new ArrayList<>();
        for (Provider p : providers.findAll())
            out.add(new LinkedHashMap<>(Map.of("id", p.id, "name", p.name, "type", p.type, "area", p.area, "verified", p.verifiedAt != null,
                    "has_location", p.latitude != null, "location_is_demo", Boolean.TRUE.equals(p.demoLocation))));
        return out;
    }

    public Provider adminAddProvider(StaffUser s, String name, String type, String area, Double latitude, Double longitude) {
        admin(s);
        if (!PARTS.containsKey(type)) throw new Refused("Type must be health, legal, shelter or counselling");
        Provider p = new Provider(); p.name = name; p.type = type; p.area = area;   // unverified until checked by hand
        if ((latitude == null) != (longitude == null)) throw new Refused("Give both latitude and longitude, or neither");
        if (latitude != null && (latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180)) throw new Refused("Location is out of range");
        p.latitude = latitude; p.longitude = longitude; p.demoLocation = false;
        providers.save(p);
        audit.log(actor(s), "admin_add_provider", "ok", null, name);
        return p;
    }

    public void adminVerifyProvider(StaffUser s, Long id, boolean verified) {
        admin(s);
        Provider p = providers.findById(id).orElseThrow(() -> new Refused("Not found"));
        p.verifiedAt = verified ? time.now() : null; providers.save(p);
        audit.log(actor(s), verified ? "admin_verify_provider" : "admin_unverify_provider", "ok", null, p.name);
    }

    public List<Map<String, Object>> adminStaff(StaffUser s) {
        admin(s);
        List<Map<String, Object>> out = new ArrayList<>();
        for (StaffUser u : staff.findAll())
            out.add(Map.of("id", u.id, "username", u.username, "role", u.role, "provider_id", u.providerId == null ? 0 : u.providerId, "active", u.active));
        return out;
    }

    /** Each person gets their own login. Returns the one-time TOTP secret to load into an authenticator app. */
    public Map<String, Object> adminCreateStaff(StaffUser s, String username, String password, String role, Long providerId) {
        admin(s);
        if (!List.of("provider", "coordinator", "child_protection", "admin").contains(role)) throw new Refused("Unknown role");
        if (username == null || username.isBlank() || password == null || password.length() < 10) throw new Refused("Username needed, password at least 10 characters");
        if (staff.existsByUsername(username)) throw new Refused("Username taken");
        if ("provider".equals(role)) verifiedProvider(providerId);
        StaffUser u = new StaffUser();
        u.username = username; u.role = role; u.providerId = "provider".equals(role) ? providerId : null;
        u.passwordHash = crypto.hashSecret(password); u.totpSecret = Totp.newSecret(); u.active = true;
        staff.save(u);
        audit.log(actor(s), "admin_create_staff", "ok", null, username + " (" + role + ")");
        return Map.of("id", u.id, "username", username, "totp_secret", u.totpSecret);
    }

    public void adminSetActive(StaffUser s, Long id, boolean active) {
        admin(s);
        StaffUser u = staff.findById(id).orElseThrow(() -> new Refused("Not found"));
        if (u.id.equals(s.id)) throw new Refused("You cannot deactivate yourself");
        u.active = active; staff.save(u);
        audit.log(actor(s), active ? "admin_activate_staff" : "admin_deactivate_staff", "ok", null, u.username);
    }

    public Map<String, Object> adminLog(StaffUser s) {
        admin(s);
        List<Map<String, Object>> rows = new ArrayList<>();
        for (AccessLog l : logs.findTop100ByOrderBySeqDesc())
            rows.add(Map.of("seq", l.seq, "at", l.at.toString(), "actor", l.actor, "action", l.action, "result", l.result, "detail", l.detail));
        return Map.of("chain_ok", audit.verifyChain(), "rows", rows);
    }

    public Map<String, Object> adminStats(StaffUser s) {
        admin(s);   // counts only: no case content, no case references
        return Map.of("cases", cases.count(), "active_shares", grants.findAll().stream().filter(this::active).count(),
                "late_referrals", referrals.late(time.now()).size(), "providers_verified", providers.findByVerifiedAtIsNotNullOrderById().size());
    }

    // ---------- Evidence sealing (encrypted on her device before upload) ----------

    public EvidenceItem sealEvidence(CaseEntity c, String cipherB64, String fileHash, String kind, String title) {
        if (fileHash == null || !fileHash.matches("[0-9a-f]{64}")) throw new Refused("file_hash must be a SHA-256 hex string");
        byte[] ct;
        try { ct = Base64.getDecoder().decode(cipherB64 == null ? "" : cipherB64); }
        catch (IllegalArgumentException e) { throw new Refused("Nothing was sealed: the upload was not valid"); }
        if (ct.length == 0) throw new Refused("Nothing was sealed: the upload was empty");
        EvidenceItem e = new EvidenceItem();
        e.caseId = c.id; e.ciphertext = ct; e.cipherHash = crypto.sha256Hex(ct); e.fileHash = fileHash; e.sealedAt = time.now();
        e.kind = "image".equals(kind) || "document".equals(kind) ? kind : "document";
        e.title = title == null ? null : title.trim();
        evidence.save(e);
        audit.log("survivor", "evidence_sealed", "ok", c.ref, "item " + e.id);
        return e;
    }

    private EvidenceItem ownEvidence(CaseEntity c, Long id) {
        EvidenceItem e = id == null ? null : evidence.findById(id).orElse(null);
        if (e == null || !e.caseId.equals(c.id)) throw new Refused("Not found");
        return e;
    }

    public List<Map<String, Object>> listEvidence(CaseEntity c) {
        List<Map<String, Object>> out = new ArrayList<>();
        for (EvidenceItem e : evidence.findByCaseId(c.id)) out.add(Map.of("evidence_id", e.id, "sealed_at", e.sealedAt.toString()));
        return out;
    }

    public Map<String, Object> certificate(CaseEntity c, Long id) {
        EvidenceItem e = ownEvidence(c, id);
        return Map.of("evidence_id", e.id, "file_hash_sha256", e.fileHash, "stored_copy_hash_sha256", e.cipherHash,
                "sealed_at", e.sealedAt.toString(), "limits", CERT_LIMITS);
    }

    public Map<String, Object> verifyEvidence(CaseEntity c, Long id, byte[] file) {
        EvidenceItem e = ownEvidence(c, id);
        return Map.of("stored_copy_unchanged", crypto.sha256Hex(e.ciphertext).equals(e.cipherHash),
                "file_matches_seal", crypto.sha256Hex(file).equals(e.fileHash), "limits", CERT_LIMITS);
    }

    /** A separate consent from sharing a story part. The file key is wrapped on her device. */
    public String shareEvidence(CaseEntity c, Long evidenceId, Long providerId, String wrappedKey) {
        ownEvidence(c, evidenceId);
        return grantWithPass(c, "evidence", verifiedProvider(providerId), "evidence", evidenceId, null, wrappedKey, "evidence " + evidenceId);
    }

    // ---------- Emergency button (simulated: nothing is really called or sent) ----------

    public void setContact(CaseEntity c, String label, String number, boolean agreed) {
        if (!agreed) throw new Refused("The trusted person must agree first");
        byte[][] enc = crypto.encrypt(new LinkedHashMap<>(Map.of("label", trunc(label, 30), "number", trunc(number, 20))));
        EmergencyContact ec = contacts.findById(c.id).orElseGet(() -> { EmergencyContact n = new EmergencyContact(); n.caseId = c.id; return n; });
        ec.sealed = enc[0]; ec.wrappedKey = enc[1]; ec.contactAgreed = true;
        contacts.save(ec);
        audit.log("survivor", "emergency_contact_set", "ok", c.ref);
    }

    private static String trunc(String s, int n) { s = s == null ? "" : s; return s.length() > n ? s.substring(0, n) : s; }

    public void removeContact(CaseEntity c) {
        contacts.deleteById(c.id);
        audit.log("survivor", "emergency_contact_removed", "ok", c.ref);
    }

    public boolean hasContact(CaseEntity c) { return contacts.existsById(c.id); }

    public EmergencyAlert pressButton(CaseEntity c, boolean practice, String location) {
        if (!contacts.existsById(c.id)) throw new Refused("Set up a trusted person first");
        Instant t = time.now();
        EmergencyAlert a = new EmergencyAlert();
        a.caseId = c.id; a.practice = practice; a.pressedAt = t; a.cancelUntil = t.plus(CANCEL_WINDOW); a.status = "pending";
        a.location = practice || location == null || location.isBlank() ? null : trunc(location, 60);
        alerts.save(a);
        audit.log("survivor", "emergency_pressed", practice ? "practice" : "ok", c.ref);
        return a;
    }

    private EmergencyAlert ownAlert(CaseEntity c, Long id) {
        EmergencyAlert a = id == null ? null : alerts.findById(id).orElse(null);
        if (a == null || !a.caseId.equals(c.id)) throw new Refused("Not found");
        return a;
    }

    public EmergencyAlert cancelAlert(CaseEntity c, Long id) {
        EmergencyAlert a = ownAlert(c, id);
        if (!"pending".equals(a.status) || time.now().isAfter(a.cancelUntil)) throw new Refused("Too late to cancel");
        a.status = "cancelled"; return alerts.save(a);
    }

    public EmergencyAlert markSafe(CaseEntity c, Long id) {
        EmergencyAlert a = ownAlert(c, id);
        a.status = "safe"; a.location = null; a.locationUntil = null; return alerts.save(a);
    }

    /** Stands in for a calling service: after the cancel window, call the contact; if unanswered, message the
     *  location (real mode only). Practice mode contacts nobody. */
    public EmergencyAlert processAlert(CaseEntity c, Long id, boolean answered) {
        EmergencyAlert a = ownAlert(c, id);
        Instant t = time.now();
        if (!"pending".equals(a.status) || t.isBefore(a.cancelUntil)) return a;
        EmergencyContact ec = contacts.findById(c.id).orElseThrow(() -> new Refused("No trusted person set up"));
        String who = (String) crypto.decrypt(ec.sealed, ec.wrappedKey).get("label");
        String prefix = a.practice ? "[PRACTICE, nobody contacted] " : "[SIMULATED] ";
        addOutbox(a, "call", prefix + "Call to " + who);
        a.status = "called";
        if (!answered && !a.practice) {
            if (a.location != null) {
                addOutbox(a, "message", "[SIMULATED] Message to " + who + ": help needed. Location " + a.location + ". Stops in 30 min.");
                a.locationUntil = t.plus(LOCATION_TTL);
            } else addOutbox(a, "message", "[SIMULATED] Message to " + who + ": help needed. Location unavailable.");
            a.status = "messaged";
        }
        return alerts.save(a);
    }

    private void addOutbox(EmergencyAlert a, String kind, String body) {
        Outbox o = new Outbox(); o.alertId = a.id; o.kind = kind; o.body = body; o.at = time.now(); outbox.save(o);
    }

    public List<Map<String, String>> alertOutbox(CaseEntity c, Long id) {
        ownAlert(c, id);
        List<Map<String, String>> out = new ArrayList<>();
        for (Outbox o : outbox.findByAlertIdOrderById(id)) out.add(Map.of("kind", o.kind, "body", o.body));
        return out;
    }

    public int expireLocations() {
        int n = 0;
        for (EmergencyAlert a : alerts.findByLocationUntilIsNotNull())
            if (!a.locationUntil.isAfter(time.now())) { a.location = null; a.locationUntil = null; a.status = "expired"; alerts.save(a); n++; }
        return n;
    }

    // ---------- Witness concerns ----------

    public Map<String, Object> submitConcern(String clientKey, String about, List<String> saw, List<String> heard,
                                             List<String> told, List<String> guesses, String callback) {
        if (!"child".equals(about) && !"adult".equals(about)) throw new Refused("about must be child or adult");
        // Limit repeat abuse of the form. The key is a keyed hash, never a raw address.
        if (lockout.isLocked("concern", clientKey)) throw Refused.locked();
        lockout.failure("concern", clientKey);
        String ref = crypto.randomDigits(8);
        Map<String, Object> obs = new LinkedHashMap<>();
        obs.put("saw", clip(saw)); obs.put("heard", clip(heard)); obs.put("told", clip(told)); obs.put("guesses", clip(guesses));
        obs.put("callback", trunc(callback, 20));
        byte[][] enc = crypto.encrypt(obs);
        Concern k = new Concern();
        k.refHash = crypto.keyedHash("concern", ref); k.about = about; k.sealed = enc[0]; k.wrappedKey = enc[1];
        k.status = "received"; k.createdAt = time.now();
        concerns.save(k);
        audit.log("witness", "concern_received", about, null);
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("reference", ref); out.put("unverified", true);
        if ("child".equals(about)) {
            out.put("dont", CONCERN_DONT);
            out.put("next", "A trained child protection worker will review this. Nobody is contacted automatically: not the police, and not parents or carers.");
        } else out.put("guidance", ADULT_GUIDANCE);
        return out;
    }

    private static List<String> clip(List<String> l) {
        List<String> out = new ArrayList<>();
        if (l != null) for (String s : l.subList(0, Math.min(10, l.size()))) out.add(trunc(s, 200));
        return out;
    }

    public Map<String, String> concernStatus(String ref) {
        Concern k = concerns.findByRefHash(crypto.keyedHash("concern", ref == null ? "" : ref)).orElseThrow(() -> new Refused("Reference not found"));
        return Map.of("status", k.status);   // received or reviewed only
    }

    @SuppressWarnings("unchecked")
    public List<Map<String, Object>> concernQueue(StaffUser s) {
        if (!"child_protection".equals(s.role)) throw new Refused("Child protection workers only");
        List<Map<String, Object>> out = new ArrayList<>();
        for (Concern k : concerns.findByAboutAndStatus("child", "received")) {
            Map<String, Object> o = crypto.decrypt(k.sealed, k.wrappedKey);
            audit.log(actor(s), "view_concern", "ok", null, "concern " + k.id);
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("id", k.id); m.put("received", k.createdAt.toString()); m.put("saw", o.get("saw")); m.put("heard", o.get("heard"));
            m.put("told", o.get("told")); m.put("guesses_unverified", o.get("guesses"));
            out.add(m);
        }
        return out;
    }

    public void reviewConcern(StaffUser s, Long id) {
        if (!"child_protection".equals(s.role)) throw new Refused("Child protection workers only");
        Concern k = concerns.findById(id).orElseThrow(() -> new Refused("Not found"));
        k.status = "reviewed"; concerns.save(k);
        audit.log(actor(s), "review_concern", "ok", null, "concern " + k.id);
    }
}
