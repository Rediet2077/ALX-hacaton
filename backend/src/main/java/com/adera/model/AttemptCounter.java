package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="attempt_counters")
public class AttemptCounter {
    @Id public String keyHash;
    public int failures;
    public Instant lockedUntil;
}
