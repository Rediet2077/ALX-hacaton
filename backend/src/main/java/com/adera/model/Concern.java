package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="concerns")
public class Concern {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) public Long id;
    @Column(unique=true) public String refHash;
    public String about;
    @Lob @Column(length=20000) public byte[] sealed;
    @Lob @Column(length=1000) public byte[] wrappedKey;
    public String status;
    public Instant createdAt;
}
