package com.adera.service;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.util.*;

/**
 * Safe Mode preferences. Only settings, never content: what she chose for quick exit, auto-lock and privacy.
 * Safe Mode never deletes evidence and never changes who can see what.
 */
@Service
@Transactional(noRollbackFor = Refused.class)
public class SafeModeService {
    public static final Set<Integer> LOCK_CHOICES = Set.of(0, 1, 5, 15, 30);
    public static final Set<String> EXIT_TARGETS = Set.of("shop");

    private final Repos.SafeModePrefs prefs; private final Time time;

    public SafeModeService(Repos.SafeModePrefs prefs, Time time) { this.prefs = prefs; this.time = time; }

    /** Defaults are the privacy-protective choices. */
    static SafeModePreference defaults(Long caseId) {
        SafeModePreference p = new SafeModePreference();
        p.caseId = caseId; p.enabled = false; p.autoLockMinutes = 5; p.hideNotifications = true;
        p.hideInAppSwitcher = true; p.requirePin = false; p.exitTarget = "shop";
        return p;
    }

    public Map<String, Object> get(CaseEntity c) { return view(prefs.findById(c.id).orElseGet(() -> defaults(c.id))); }

    public record Update(Boolean enabled, Integer autoLockMinutes, Boolean hideNotifications, Boolean hideInAppSwitcher,
                         Boolean requirePin, String exitTarget) {}

    public Map<String, Object> update(CaseEntity c, Update u) {
        if (u == null) throw new Refused("Nothing to save");
        if (u.autoLockMinutes() != null && !LOCK_CHOICES.contains(u.autoLockMinutes()))
            throw new Refused("Auto-lock must be off, 1, 5, 15 or 30 minutes");
        if (u.exitTarget() != null && !EXIT_TARGETS.contains(u.exitTarget())) throw new Refused("Unknown exit choice");
        SafeModePreference p = prefs.findById(c.id).orElseGet(() -> defaults(c.id));
        if (u.enabled() != null) p.enabled = u.enabled();
        if (u.autoLockMinutes() != null) p.autoLockMinutes = u.autoLockMinutes();
        if (u.hideNotifications() != null) p.hideNotifications = u.hideNotifications();
        if (u.hideInAppSwitcher() != null) p.hideInAppSwitcher = u.hideInAppSwitcher();
        if (u.requirePin() != null) p.requirePin = u.requirePin();
        if (u.exitTarget() != null) p.exitTarget = u.exitTarget();
        p.updatedAt = time.now();
        return view(prefs.save(p));
    }

    public void deleteFor(Long caseId) { if (prefs.existsById(caseId)) prefs.deleteById(caseId); }

    static Map<String, Object> view(SafeModePreference p) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("enabled", p.enabled); m.put("auto_lock_minutes", p.autoLockMinutes);
        m.put("hide_notifications", p.hideNotifications); m.put("hide_in_app_switcher", p.hideInAppSwitcher);
        m.put("require_pin", p.requirePin); m.put("exit_target", p.exitTarget);
        m.put("lock_choices", List.of(0, 1, 5, 15, 30));
        m.put("limits", "Safe Mode changes what this app shows. It does not erase phone history, downloads or notifications "
                + "already shown, and it cannot hide the app from monitoring software.");
        return m;
    }
}
