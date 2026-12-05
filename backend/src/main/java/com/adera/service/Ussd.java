package com.adera.service;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import com.adera.service.*;
import com.adera.controller.*;


import com.adera.model.*;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.util.*;

import static com.adera.util.Questions.*;

/**
 * USSD menu state machine (Africa's Talking style: sessionId, text). Privacy rules (SRS 0.2 section 6): the
 * first screen is the privacy warning, numbered choices only, 0 exits from any screen, each answer is saved the
 * moment it is given, she resumes with code and PIN. The gateway's phone number is never read or stored.
 */
@Service
@Transactional(noRollbackFor = Refused.class)
public class Ussd {
    static final Duration TTL = Duration.ofMinutes(5);
    static final int MAX_SIGNIN_FAILURES = 3;
    static final String BYE = "Goodbye. Your answers so far are saved.";
    static final String HOME = "Adera\nIn danger now? Press 3\n1 New case\n2 Return with code and PIN\n3 Urgent help\n0 Exit";
    static final String CASE_MENU = "1 Answer questions\n2 Share one part\n3 See history\n4 Stop all sharing\n5 Delete case\n0 Exit";
    static final String PRIVACY = PRIVACY_FIRST + "\n1 Continue\n0 Exit";

    private final AderaService svc; private final Repos.Sessions sessions; private final Crypto crypto; private final Time time;
    private final ObjectMapper json = new ObjectMapper();

    public Ussd(AderaService svc, Repos.Sessions sessions, Crypto crypto, Time time) {
        this.svc = svc; this.sessions = sessions; this.crypto = crypto; this.time = time;
    }

    private static String con(String s) { return "CON " + s; }
    private static String end(String s) { return "END " + s; }

    public String handle(String sessionId, String text) {
        String key = crypto.keyedHash("ussd", sessionId);
        SessionEntity s = sessions.findById(key).orElse(null);
        if (s == null || s.expiresAt.isBefore(time.now())) {
            if (s != null) sessions.delete(s);
            SessionEntity n = new SessionEntity();
            n.tokenHash = key; n.kind = "ussd"; n.expiresAt = time.now().plus(TTL);
            n.state = write(new HashMap<>(Map.of("screen", "privacy")));
            sessions.saveAndFlush(n);
            return con(PRIVACY);   // input from a dropped session is ignored: always start at the privacy screen
        }
        Map<String, Object> st = read(s.state);
        String entry = text == null || text.isEmpty() ? "" : text.substring(text.lastIndexOf('*') + 1).trim();
        String reply = step(st, entry);
        if (reply.startsWith("END")) sessions.delete(s);
        else { s.state = write(st); s.expiresAt = time.now().plus(TTL); sessions.save(s); }
        return reply;
    }

    private Map<String, Object> read(String s) {
        try { return json.readValue(s, new TypeReference<HashMap<String, Object>>() {}); } catch (Exception e) { throw new IllegalStateException(e); }
    }
    private String write(Map<String, Object> m) {
        try { return json.writeValueAsString(m); } catch (Exception e) { throw new IllegalStateException(e); }
    }

    private String questionScreen(String part, int idx) {
        Q q = forPart(part).get(idx);
        StringBuilder sb = new StringBuilder(q.text());
        for (int i = 0; i < q.options().size(); i++) sb.append('\n').append(i + 1).append(' ').append(q.options().get(i));
        return sb.append("\n0 Exit").toString();
    }

    private String partsMenu(String title) {
        StringBuilder sb = new StringBuilder(title);
        for (int i = 0; i < PART_ORDER.size(); i++) sb.append('\n').append(i + 1).append(' ').append(PARTS.get(PART_ORDER.get(i)));
        return sb.append("\n9 Back").toString();
    }

    private static boolean isNum(String s, int lo, int hi) { return s.matches("\\d{1,2}") && Integer.parseInt(s) >= lo && Integer.parseInt(s) <= hi; }

    @SuppressWarnings("unchecked")
    private String step(Map<String, Object> st, String entry) {
        String screen = (String) st.get("screen");
        if (entry.equals("0")) return end(BYE);

        switch (screen) {
            case "privacy":
                if (entry.equals("1")) { st.put("screen", "home"); return con(HOME); }
                return con(PRIVACY);
            case "home":
                if (entry.equals("1")) { st.put("screen", "new_pin"); return con("Choose a 4-digit PIN.\nDo not use your birth year.\n0 Exit"); }
                if (entry.equals("2")) { st.put("screen", "login_code"); return con("Enter your case code\n0 Exit"); }
                if (entry.equals("3")) { st.put("screen", "urgent"); return con(URGENT_HELP + "\n9 Back\n0 Exit"); }
                return con(HOME);
            case "urgent": st.put("screen", "home"); return con(HOME);
            case "new_pin":
                if (!entry.matches("\\d{4}")) return con("PIN must be 4 digits. Try again.\n0 Exit");
                st.put("pin1", crypto.keyedHash("tmp-pin", entry)); st.put("screen", "new_pin2");
                return con("Enter the same PIN again\n0 Exit");
            case "new_pin2": {
                Object first = st.remove("pin1");
                if (!crypto.keyedHash("tmp-pin", entry).equals(first)) { st.put("screen", "new_pin"); return con("PINs did not match. Choose a 4-digit PIN.\n0 Exit"); }
                AderaService.NewCase nc = svc.createCase(entry);
                st.put("screen", "show_code"); st.put("case_id", nc.entity().id);
                return con("Your case code: " + nc.code() + "\nKeep it safe. You need it and your PIN to come back. It will not be shown again.\n1 Continue");
            }
            case "show_code": st.put("screen", "case_menu"); return con(CASE_MENU);
            case "login_code": st.put("code", entry); st.put("screen", "login_pin"); return con("Enter your PIN\n0 Exit");
            case "login_pin": {
                String code = (String) st.remove("code");
                try {
                    CaseEntity c = svc.openCase(code, entry);
                    st.put("screen", "case_menu"); st.put("case_id", c.id);
                    return con(CASE_MENU);
                } catch (Refused r) {
                    if (r.locked) return end(r.getMessage());
                    int fails = ((Number) st.getOrDefault("fails", 0)).intValue() + 1;
                    st.put("fails", fails);
                    if (fails >= MAX_SIGNIN_FAILURES) return end("Code or PIN not recognised. Please try again later.");
                    st.put("screen", "login_code");
                    return con("Code or PIN not recognised.\nEnter your case code\n0 Exit");
                }
            }
            default: break;
        }

        // ---- Signed-in screens ----
        CaseEntity c = svc.caseById(((Number) st.get("case_id")).longValue());
        if (c == null || c.deletedAt != null) return end(BYE);

        switch (screen) {
            case "case_menu":
                switch (entry) {
                    case "1": st.put("screen", "pick_part"); st.put("mode", "answer"); return con(partsMenu("Which part?"));
                    case "2": st.put("screen", "pick_part"); st.put("mode", "share"); return con(partsMenu("Share which ONE part?"));
                    case "3": return con(historyScreen(c));
                    case "4": {
                        int n = svc.stopAccess(c);
                        return con("All sharing stopped (" + n + "). Providers can no longer open your answers.\n9 Menu\n0 Exit");
                    }
                    case "5": st.put("screen", "delete_confirm");
                        return con("Delete your case? This cannot be undone. Providers may already have seen what you shared.\n1 Delete\n9 Back");
                    default: return con(CASE_MENU);
                }
            case "pick_part": {
                if (!isNum(entry, 1, PART_ORDER.size())) { st.put("screen", "case_menu"); return con(CASE_MENU); }
                String part = PART_ORDER.get(Integer.parseInt(entry) - 1);
                st.put("part", part);
                if ("answer".equals(st.get("mode"))) {
                    int idx = svc.nextUnanswered(c, part);
                    if (idx < 0) idx = 0;   // all answered: let her review and change from the start
                    st.put("screen", "question"); st.put("q", idx);
                    return con(questionScreen(part, idx));
                }
                return providerList(st, c, part);
            }
            case "question": {
                String part = (String) st.get("part"); int idx = ((Number) st.get("q")).intValue();
                Q q = forPart(part).get(idx);
                if (!isNum(entry, 1, q.options().size())) return con(questionScreen(part, idx));
                svc.saveAnswer(c, part, q.id(), Integer.parseInt(entry));   // saved now: she can stop any time
                if (idx + 1 < forPart(part).size()) { st.put("q", idx + 1); return con(questionScreen(part, idx + 1)); }
                st.put("screen", "part_done");
                return con("Saved. Nothing is shared yet.\n1 Share " + PARTS.get(part) + "\n9 Menu\n0 Exit");
            }
            case "part_done":
                if (entry.equals("1")) return providerList(st, c, (String) st.get("part"));
                st.put("screen", "case_menu"); return con(CASE_MENU);
            case "pick_provider": {
                List<Number> ids = (List<Number>) st.getOrDefault("providers", List.of());
                if (!isNum(entry, 1, ids.size())) { st.put("screen", "case_menu"); return con(CASE_MENU); }
                Long pid = ids.get(Integer.parseInt(entry) - 1).longValue();
                st.put("screen", "share_confirm"); st.put("provider_id", pid);
                Provider p = svc.providerById(pid);
                return con("Share only your " + PARTS.get((String) st.get("part")) + " answers with " + p.name
                        + "? They may have a legal duty to report.\n1 Yes\n9 No");
            }
            case "share_confirm": {
                if (!entry.equals("1")) { st.put("screen", "case_menu"); return con(CASE_MENU); }
                Provider p = svc.providerById(((Number) st.get("provider_id")).longValue());
                String code = svc.sharePart(c, (String) st.get("part"), p.id, "referral");
                st.put("screen", "after_share");
                return con("Pass: " + code + "\nGive it to " + p.name + ". Works once, for 24 hours. You can stop access any time.\n9 Menu\n0 Exit");
            }
            case "delete_confirm":
                if (entry.equals("1")) { svc.deleteCase(c); return end("Your case is deleted."); }
                st.put("screen", "case_menu"); return con(CASE_MENU);
            default:
                st.put("screen", "case_menu"); return con(CASE_MENU);
        }
    }

    private String providerList(Map<String, Object> st, CaseEntity c, String part) {
        if (svc.answers(c, part).isEmpty()) { st.put("screen", "case_menu"); return con("Answer the questions for this part first.\n" + CASE_MENU); }
        List<Provider> provs = svc.listProviders(null, part).stream().limit(5).toList();
        if (provs.isEmpty()) { st.put("screen", "case_menu"); return con("No confirmed service for this yet.\n" + URGENT_HELP + "\n9 Menu"); }
        st.put("screen", "pick_provider"); st.put("providers", provs.stream().map(p -> p.id).toList());
        StringBuilder sb = new StringBuilder("Share " + PARTS.get(part) + " with:");
        for (int i = 0; i < provs.size(); i++) sb.append('\n').append(i + 1).append(' ').append(provs.get(i).name);
        return con(sb.append("\n9 Back").toString());
    }

    @SuppressWarnings("unchecked")
    private String historyScreen(CaseEntity c) {
        Map<String, Object> h = svc.history(c);
        List<Map<String, Object>> events = (List<Map<String, Object>>) h.get("events");
        List<Map<String, Object>> shares = (List<Map<String, Object>>) h.get("shares");
        long views = events.stream().filter(e -> List.of("redeem", "view").contains(e.get("action")) && "ok".equals(e.get("result"))).count();
        long refused = events.stream().filter(e -> ((String) e.get("result")).startsWith("refused") || List.of("wrong_pin", "locked").contains(e.get("result"))).count();
        StringBuilder sb = new StringBuilder();
        for (Map<String, Object> s : shares.subList(Math.max(0, shares.size() - 3), shares.size())) {
            String status = s.get("reply") != null ? (String) s.get("reply") : !(Boolean) s.get("active") ? "stopped" : String.valueOf(s.get("status"));
            String line = PARTS.getOrDefault((String) s.get("part"), "File") + "-" + s.get("provider") + ": " + status;
            sb.append(line, 0, Math.min(58, line.length())).append('\n');
        }
        if (shares.isEmpty()) sb.append("Nothing shared.\n");
        return sb + "Views " + views + ", refused " + refused + "\n9 Menu\n0 Exit";
    }
}
