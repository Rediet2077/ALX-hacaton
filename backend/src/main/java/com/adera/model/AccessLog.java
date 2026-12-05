package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name="access_log")
public class AccessLog {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) public Long seq;
    public Instant at;
    @Column(name="case_ref") public String caseRef;
    public String actor;
    public String action;
    public String result;
    public String detail;
    public String prevHash;
    @Column(name="row_hash") public String hash;
}
