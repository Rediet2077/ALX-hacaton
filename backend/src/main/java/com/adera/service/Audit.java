package com.adera.service;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import com.adera.service.*;
import com.adera.controller.*;


import com.adera.model.AccessLog;
import org.springframework.stereotype.Component;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;

/** Tamper-evident access log: each row's hash covers the previous row's hash. */
@Component
public class Audit {
    private static final String GENESIS = "0".repeat(64);
    private final Repos.Logs logs;
    private final Crypto crypto;
    private final Time time;

    public Audit(Repos.Logs logs, Crypto crypto, Time time) { this.logs = logs; this.crypto = crypto; this.time = time; }

    private String rowHash(String prev, Instant at, String caseRef, String actor, String action, String result, String detail) {
        String payload = String.join("|", prev, at.toString(), nz(caseRef), actor, action, result, nz(detail));
        return crypto.sha256Hex(payload.getBytes(java.nio.charset.StandardCharsets.UTF_8));
    }
    private static String nz(String s) { return s == null ? "" : s; }

    public synchronized void log(String actor, String action, String result, String caseRef, String detail) {
        String prev = logs.findFirstByOrderBySeqDesc().map(l -> l.hash).orElse(GENESIS);
        AccessLog l = new AccessLog();
        l.at = time.now().truncatedTo(ChronoUnit.MICROS);
        l.caseRef = caseRef; l.actor = actor; l.action = action; l.result = result;
        l.detail = detail == null ? "" : detail;
        l.prevHash = prev;
        l.hash = rowHash(prev, l.at, caseRef, actor, action, result, l.detail);
        logs.saveAndFlush(l);
    }
    public void log(String actor, String action, String result, String caseRef) { log(actor, action, result, caseRef, ""); }

    public boolean verifyChain() {
        String prev = GENESIS;
        List<AccessLog> all = logs.findAllByOrderBySeq();
        for (AccessLog l : all) {
            if (!l.prevHash.equals(prev)) return false;
            if (!l.hash.equals(rowHash(prev, l.at, l.caseRef, l.actor, l.action, l.result, l.detail))) return false;
            prev = l.hash;
        }
        return true;
    }
}
