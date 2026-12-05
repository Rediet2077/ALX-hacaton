package com.adera.config;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import com.adera.service.*;
import com.adera.controller.*;


import org.springframework.boot.context.properties.ConfigurationProperties;
import java.time.Duration;
import java.util.Base64;

/** Settings. Every default is a proposal to test with providers. */
@ConfigurationProperties(prefix = "adera")
public class AderaProps {
    public static final String DEV_PEPPER = "dev-only-pepper-do-not-use-in-production";
    private String env = "dev", pepper = DEV_PEPPER, masterKey, corsOrigins = "*";
    private boolean requireTotp = false, seedDemo = true;
    private int passTtlHours = 24, grantTtlHours = 72, responseDeadlineHours = 8, maxFailures = 5, lockMinutes = 15;

    public String getEnv() { return env; } public void setEnv(String v) { env = v; }
    public String getPepper() { return pepper; } public void setPepper(String v) { pepper = v; }
    public String getMasterKey() { return masterKey; } public void setMasterKey(String v) { masterKey = v; }
    public String getCorsOrigins() { return corsOrigins; } public void setCorsOrigins(String v) { corsOrigins = v; }
    public boolean isRequireTotp() { return requireTotp; } public void setRequireTotp(boolean v) { requireTotp = v; }
    public boolean isSeedDemo() { return seedDemo; } public void setSeedDemo(boolean v) { seedDemo = v; }
    public void setPassTtlHours(int v) { passTtlHours = v; } public void setGrantTtlHours(int v) { grantTtlHours = v; }
    public void setResponseDeadlineHours(int v) { responseDeadlineHours = v; }
    public void setMaxFailures(int v) { maxFailures = v; } public void setLockMinutes(int v) { lockMinutes = v; }
    public Duration passTtl() { return Duration.ofHours(passTtlHours); }
    public Duration grantTtl() { return Duration.ofHours(grantTtlHours); }
    public Duration responseDeadline() { return Duration.ofHours(responseDeadlineHours); }
    public int maxFailures() { return maxFailures; }
    public Duration lockDuration() { return Duration.ofMinutes(lockMinutes); }
    public byte[] masterKeyBytes() {
        byte[] k = Base64.getDecoder().decode(masterKey);
        if (k.length != 32) throw new IllegalStateException("adera.master-key must be 32 bytes, base64");
        return k;
    }
    public boolean isProd() { return "production".equals(env); }
}
