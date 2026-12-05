package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="cases")
public class CaseEntity {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) public Long id;
    @Column(unique=true) public String ref;
    @Column(unique=true) public String codeHash;
    public String pinHash;
    public Instant createdAt;
    public Instant deletedAt;
}
