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
    /** Map position. Null until someone sets it; the app then lists the service without a pin. */
    public Double latitude;
    public Double longitude;
    /** True for the synthetic demo services: their pins are made-up places, and the app says so. */
    public Boolean demoLocation;
}
