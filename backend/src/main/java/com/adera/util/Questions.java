package com.adera.util;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import com.adera.service.*;
import com.adera.controller.*;


import java.util.*;

/**
 * Short numbered questions only: no names, places or free text. Wording is neutral ("help", never
 * "violence") in case someone reads the screen. Amharic text must be written and checked by native
 * speakers; only English is filled in so far.
 */
public final class Questions {
    private Questions() {}
    public record Q(String id, String text, List<String> options) {}

    public static final List<String> PART_ORDER = List.of("health", "legal", "shelter", "counselling");
    public static final Map<String, String> PARTS = Map.of("health", "Health", "legal", "Legal advice",
            "shelter", "Safe place", "counselling", "Someone to talk to");
    public static final Map<String, List<Q>> QUESTIONS = Map.of(
        "health", List.of(
            new Q("when", "When did it happen?", List.of("Less than 3 days", "3 to 5 days", "More than 5 days", "Prefer not to say")),
            new Q("need", "What do you need most?", List.of("Care for an injury", "Prevent pregnancy", "Prevent infection", "Not sure"))),
        "legal", List.of(
            new Q("need", "What legal help?", List.of("Understand my options", "Protection from someone", "Help to report", "Not sure")),
            new Q("before", "Have you asked for legal help before?", List.of("Yes", "No"))),
        "shelter", List.of(
            new Q("when", "Do you need a safe place?", List.of("Tonight", "This week", "Not now")),
            new Q("children", "Would children come with you?", List.of("Yes", "No"))),
        "counselling", List.of(
            new Q("how", "How would you like to talk?", List.of("In person", "By phone", "Not sure")),
            new Q("lang", "Which language?", List.of("Amharic", "Afaan Oromo", "Tigrinya", "Other"))));

    /** Fixed, neutral provider replies. */
    public static final Map<String, String> REPLIES = new LinkedHashMap<>(Map.of(
            "can_help", "Can help, please visit", "call_desk", "Can help, ask at the front desk",
            "cannot_help", "Cannot help, see other options"));

    public static final String URGENT_HELP = "If you are hurt or in danger now, go to the nearest health centre "
            + "or call 907 (ambulance) or 991 (police).";   // confirm these numbers by calling before real use
    public static final String PRIVACY_FIRST = "This is not fully private. Use a phone you trust.";

    public static List<Q> forPart(String part) { return QUESTIONS.getOrDefault(part, List.of()); }

    public static boolean valid(String part, String qid, int value) {
        return forPart(part).stream().anyMatch(q -> q.id().equals(qid) && value >= 1 && value <= q.options().size());
    }

    public static String label(String part, String qid, int value) {
        return forPart(part).stream().filter(q -> q.id().equals(qid)).findFirst()
                .map(q -> q.text() + " " + q.options().get(value - 1)).orElse("");
    }
}
