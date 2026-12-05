package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="staff_users")
public class StaffUser {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) public Long id;
    @Column(unique=true) public String username;
    public Long providerId;
    public String role;
    public String passwordHash;
    public String totpSecret;
    public boolean active;
}
