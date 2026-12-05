package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="sessions")
public class SessionEntity {
    @Id public String tokenHash;
    public String kind;
    public Long subjectId;
    @Column(length=4000) public String state;
    public Instant expiresAt;
}
