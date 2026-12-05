package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="audio_evidence")
public class AudioEvidence {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) public Long id;
    public Long caseId;
    public Long recordingId;
    @Lob @Column(length=200000) public byte[] metaCipher;   // title and notes (encrypted)
    @Column(length=2000) public byte[] metaKey;
    public Instant sealedAt;
}
