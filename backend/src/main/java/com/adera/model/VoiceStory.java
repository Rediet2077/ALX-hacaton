package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="voice_stories")
public class VoiceStory {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) public Long id;
    public Long caseId;
    public Long recordingId;
    @Lob @Column(length=200000) public byte[] metaCipher;   // title, transcript (encrypted)
    @Column(length=2000) public byte[] metaKey;
    public Instant createdAt;
}
