package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="parts")
public class Part {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) public Long id;
    @Column(name="case_id") public Long caseId;
    public String type;
    @Lob @Column(length=100000) public byte[] ciphertext;
    @Lob @Column(length=1000) public byte[] wrappedKey;
    public Instant updatedAt;
}
