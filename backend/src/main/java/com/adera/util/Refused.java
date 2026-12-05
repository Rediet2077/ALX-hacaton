package com.adera.util;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import com.adera.service.*;
import com.adera.controller.*;


/** Request refused. {@code getMessage()} is safe to show; {@code reason} goes to the log. */
public class Refused extends RuntimeException {
    public final String reason;
    public final boolean locked;
    public Refused(String publicMsg) { this(publicMsg, publicMsg, false); }
    public Refused(String publicMsg, String reason) { this(publicMsg, reason, false); }
    protected Refused(String publicMsg, String reason, boolean locked) { super(publicMsg); this.reason = reason; this.locked = locked; }
    public static Refused locked() { return new Refused("Too many wrong tries. Please wait and try again later.", "locked", true); }
}
