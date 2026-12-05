package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

/**
 * Her Safe Mode choices, one row per case. No PIN is kept here: the Safe Mode PIN stays on her phone only.
 * Added additively (new table); nothing existing changes.
 */
@Entity
@Table(name="safe_mode_preferences")
public class SafeModePreference {
    @Id public Long caseId;
    public boolean enabled;             // show the shopping screen when the app opens
    public int autoLockMinutes;         // 0 = off; otherwise lock after this long in the background
    public boolean hideNotifications;   // notifications use neutral wording, never case content
    public boolean hideInAppSwitcher;   // ask the phone to blank the app preview (Android)
    public boolean requirePin;          // ask for her Safe Mode PIN before leaving the shop
    public String exitTarget;           // "shop" (only value for now; kept for future choices)
    public Instant updatedAt;
}
