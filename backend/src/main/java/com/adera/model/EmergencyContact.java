package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="emergency_contacts")
public class EmergencyContact {
    @Id @Column(name="case_id") public Long caseId;
    @Lob @Column(length=2000) public byte[] sealed;
    @Lob @Column(length=1000) public byte[] wrappedKey;
    public boolean contactAgreed;
}
