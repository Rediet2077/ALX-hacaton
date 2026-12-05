package com.adera.util;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import com.adera.service.*;
import com.adera.controller.*;


import org.springframework.stereotype.Component;
import java.time.Duration;
import java.time.Instant;

/** One source of "now" so tests can move time forward. */
@Component
public class Time {
    private volatile Duration offset = Duration.ZERO;
    public Instant now() { return Instant.now().plus(offset); }
    public void advance(Duration d) { offset = offset.plus(d); }
    public void reset() { offset = Duration.ZERO; }
}
