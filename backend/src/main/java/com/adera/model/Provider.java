package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="providers")
public class Provider {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) public Long id;
    public String name;
    public String type;
    public String area;
    public Instant verifiedAt;
}
