package com.adera.service;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import com.adera.service.*;
import com.adera.controller.*;


import com.adera.model.AttemptCounter;
import org.springframework.stereotype.Component;

/** Lock a key (a case code, a staff login, a client) after repeated failures. */
@Component
public class Lockout {
    private final Repos.Attempts repo;
    private final Crypto crypto;
    private final AderaProps props;
    private final Time time;

    public Lockout(Repos.Attempts repo, Crypto crypto, AderaProps props, Time time) {
        this.repo = repo; this.crypto = crypto; this.props = props; this.time = time;
    }

    private AttemptCounter get(String kind, String subject) {
        String key = crypto.keyedHash("lock:" + kind, subject);
        return repo.findById(key).orElseGet(() -> {
            AttemptCounter c = new AttemptCounter(); c.keyHash = key; return repo.save(c);
        });
    }

    public boolean isLocked(String kind, String subject) {
        AttemptCounter c = get(kind, subject);
        return c.lockedUntil != null && c.lockedUntil.isAfter(time.now());
    }

    /** @return true if this failure triggered a lock */
    public boolean failure(String kind, String subject) {
        AttemptCounter c = get(kind, subject);
        if (c.lockedUntil != null && !c.lockedUntil.isAfter(time.now())) { c.failures = 0; c.lockedUntil = null; }
        c.failures++;
        boolean lock = c.failures >= props.maxFailures();
        if (lock) c.lockedUntil = time.now().plus(props.lockDuration());
        repo.save(c);
        return lock;
    }

    public void success(String kind, String subject) {
        AttemptCounter c = get(kind, subject);
        c.failures = 0; c.lockedUntil = null; repo.save(c);
    }
}
