package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="grants")
public class GrantEntity {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) public Long id;
    public Long caseId;
    public String partType;
    public Long providerId;
    public String purpose;
    public Long evidenceId;
    public Long recordingId;
    @Column(length=4000) public String shareKey;
    public Instant createdAt;
    public Instant expiresAt;
    public Instant revokedAt;
}
