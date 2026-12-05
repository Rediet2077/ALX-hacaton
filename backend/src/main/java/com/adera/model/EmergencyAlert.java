package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="emergency_alerts")
public class EmergencyAlert {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) public Long id;
    public Long caseId;
    public boolean practice;
    public Instant pressedAt;
    public Instant cancelUntil;
    public String status;
    public String location;
    public Instant locationUntil;
}
