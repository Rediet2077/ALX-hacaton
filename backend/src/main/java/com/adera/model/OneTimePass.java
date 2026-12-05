package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="one_time_passes")
public class OneTimePass {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) public Long id;
    @Column(unique=true) public Long grantId;
    @Column(unique=true) public String passHash;
    public Instant expiresAt;
    public Instant usedAt;
    public Long usedBy;
}
