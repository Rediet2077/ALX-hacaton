package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="outbox")
public class Outbox {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) public Long id;
    public Long alertId;
    public String kind;
    @Column(length=400) public String body;
    public Instant at;
}
