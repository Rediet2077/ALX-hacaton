package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="language_preferences")
public class UserLanguagePreference {
    @Id public Long caseId;
    public String language;
    public Instant updatedAt;
}
