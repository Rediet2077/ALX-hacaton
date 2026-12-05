package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="referrals")
public class Referral {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) public Long id;
    @Column(unique=true) public Long grantId;
    public String status;
    public Instant respondBy;
    public String reply;
    public Instant alertedAt;
}
