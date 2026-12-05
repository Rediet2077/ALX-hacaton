package com.adera.service;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.Duration;
import java.time.Instant;
import java.time.format.DateTimeParseException;
import java.util.*;
import java.util.function.Function;
import java.util.function.Supplier;

/**
 * Makes uploads from the phone's offline outbox safe to repeat. Same item id twice: the first result comes back,
 * marked duplicate, and nothing is stored again. Keeps the time she recorded it. Never sends anything by itself:
 * the phone only uploads what she chose to send.
 */
@Service
@Transactional(noRollbackFor = Refused.class)
public class OfflineSyncService {
    public static final Set<String> KINDS = Set.of("voice_story", "audio_evidence");
    private final Repos.SyncReceipts receipts; private final Time time;

    public OfflineSyncService(Repos.SyncReceipts receipts, Time time) { this.receipts = receipts; this.time = time; }

    static boolean validClientId(String id) { return id != null && id.matches("[A-Za-z0-9-]{8,64}"); }

    Instant parseRecordedAt(String s) {
        if (s == null || s.isBlank()) return null;
        try {
            Instant t = Instant.parse(s.trim());
            if (t.isAfter(time.now().plus(Duration.ofMinutes(10)))) throw new Refused("The recording time is in the future");
            return t;
        } catch (DateTimeParseException e) { throw new Refused("The recording time is not valid"); }
    }

    /**
     * Run [create] once per (case, clientId). With no clientId it simply runs [create] (normal online upload).
     * [create] must return a map with the new item's "id".
     */
    public Map<String, Object> once(CaseEntity c, String clientId, String kind, String recordedAt,
                                    Supplier<Map<String, Object>> create, Function<Long, Map<String, Object>> get) {
        if (clientId == null || clientId.isBlank()) return create.get();
        if (!validClientId(clientId)) throw new Refused("Item id is not valid");
        if (!KINDS.contains(kind)) throw new Refused("Unknown item type");
        Instant rec = parseRecordedAt(recordedAt);
        Optional<SyncReceipt> prior = receipts.findByCaseIdAndClientId(c.id, clientId);
        if (prior.isPresent()) {
            SyncReceipt r = prior.get();
            if (!r.kind.equals(kind)) throw new Refused("This item id was already used for something else");
            Map<String, Object> out;
            try { out = new LinkedHashMap<>(get.apply(r.resultId)); }
            catch (Refused gone) { throw new Refused("This item was already sent and later deleted"); }
            return withReceipt(out, r, true);
        }
        Map<String, Object> out = new LinkedHashMap<>(create.get());
        SyncReceipt r = new SyncReceipt();
        r.caseId = c.id; r.clientId = clientId; r.kind = kind; r.resultId = ((Number) out.get("id")).longValue();
        r.recordedAt = rec; r.syncedAt = time.now();
        receipts.save(r);
        return withReceipt(out, r, false);
    }

    static Map<String, Object> withReceipt(Map<String, Object> out, SyncReceipt r, boolean duplicate) {
        out.put("client_id", r.clientId);
        out.put("recorded_at", r.recordedAt == null ? null : r.recordedAt.toString());
        out.put("synced_at", r.syncedAt.toString());
        out.put("duplicate", duplicate);
        return out;
    }

    /** Lets the phone check an item whose upload was interrupted: did it arrive? */
    public Map<String, Object> status(CaseEntity c, String clientId) {
        if (!validClientId(clientId)) throw new Refused("Item id is not valid");
        return receipts.findByCaseIdAndClientId(c.id, clientId)
                .map(r -> view(r))
                .orElseGet(() -> { Map<String, Object> m = new LinkedHashMap<>(); m.put("client_id", clientId); m.put("received", false); return m; });
    }

    public List<Map<String, Object>> list(CaseEntity c) {
        return receipts.findByCaseIdOrderByIdDesc(c.id).stream().map(OfflineSyncService::view).toList();
    }

    static Map<String, Object> view(SyncReceipt r) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("client_id", r.clientId); m.put("received", true); m.put("kind", r.kind); m.put("result_id", r.resultId);
        m.put("recorded_at", r.recordedAt == null ? null : r.recordedAt.toString()); m.put("synced_at", r.syncedAt.toString());
        return m;
    }

    public void deleteFor(Long caseId) { receipts.deleteAll(receipts.findByCaseIdOrderByIdDesc(caseId)); }
}
