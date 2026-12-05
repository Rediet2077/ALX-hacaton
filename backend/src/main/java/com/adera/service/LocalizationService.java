package com.adera.service;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.Instant;
import java.util.*;

/** Languages the app offers. English is the default and the fallback. Translation text lives in the app. */
@Service
@Transactional(noRollbackFor = Refused.class)
public class LocalizationService {
    public record Lang(String code, String name, String english, String script, boolean reviewed) {}
    public static final String DEFAULT = "en";
    public static final List<Lang> SUPPORTED = List.of(
            new Lang("en", "English", "English", "Latn", true),
            new Lang("am", "አማርኛ", "Amharic", "Ethi", false),
            new Lang("om", "Afaan Oromoo", "Afaan Oromo", "Latn", false),
            new Lang("ti", "ትግርኛ", "Tigrinya", "Ethi", false),
            new Lang("so", "Soomaali", "Somali", "Latn", false),
            new Lang("sw", "Kiswahili", "Swahili", "Latn", false));
    private final Repos.LangPrefs prefs; private final Time time;

    public LocalizationService(Repos.LangPrefs prefs, Time time) { this.prefs = prefs; this.time = time; }

    public static boolean supported(String code) { return SUPPORTED.stream().anyMatch(l -> l.code().equals(code)); }
    public static String normalise(String code) { return code != null && supported(code) ? code : DEFAULT; }

    public List<Map<String, Object>> languages() {
        List<Map<String, Object>> out = new ArrayList<>();
        for (Lang l : SUPPORTED)
            out.add(Map.of("code", l.code(), "name", l.name(), "english_name", l.english(), "script", l.script(),
                    "rtl", false, "translation_reviewed", l.reviewed()));
        return out;
    }

    public String get(CaseEntity c) { return prefs.findById(c.id).map(p -> p.language).orElse(DEFAULT); }

    public String set(CaseEntity c, String code) {
        if (!supported(code)) throw new Refused("That language is not available");
        UserLanguagePreference p = prefs.findById(c.id).orElseGet(UserLanguagePreference::new);
        p.caseId = c.id; p.language = code; p.updatedAt = time.now(); prefs.save(p);
        return code;
    }

    public void deleteFor(Long caseId) { prefs.deleteById(caseId); }
}
