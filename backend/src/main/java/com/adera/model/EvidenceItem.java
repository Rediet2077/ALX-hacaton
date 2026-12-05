package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="evidence_items")
public class EvidenceItem {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) public Long id;
    public Long caseId;
    @Lob @Column(length=20000000) public byte[] ciphertext;
    public String cipherHash;
    public String fileHash;
    public Instant sealedAt;
    public String kind;     // image | document (set by the app; optional)
    public String title;
}
