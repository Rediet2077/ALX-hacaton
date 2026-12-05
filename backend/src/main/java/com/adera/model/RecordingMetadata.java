package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

/** One stored recording. The audio file lives encrypted on disk; this row never holds audio or text. */
@Entity
@Table(name="recordings")
public class RecordingMetadata {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) public Long id;
    public Long caseId;
    public String kind;            // voice_story | audio_evidence
    public String mime;
    public long sizeBytes;
    public long durationMs;
    public String language;
    public String fileHash;        // SHA-256 of the audio exactly as received
    public String cipherHash;      // SHA-256 of the encrypted copy on disk
    public String storageName;     // random name, reveals nothing
    @Column(length=2000) public byte[] wrappedKey;
    public String encryptionStatus; // encrypted_at_rest
    public String uploadStatus;     // saved
    public Instant createdAt;
}
