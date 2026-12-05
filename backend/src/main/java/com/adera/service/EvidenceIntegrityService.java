package com.adera.service;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.Instant;
import java.util.*;

/** Integrity means the file has not changed since it was saved. It never means the content is true. */
@Service
public class EvidenceIntegrityService {
    public static final String NOTE = "Integrity means this recording has not been changed since it was saved at the time shown. "
            + "It does not prove that what is said in it is true.";
    private final Crypto crypto;
    public EvidenceIntegrityService(Crypto crypto) { this.crypto = crypto; }

    public String hash(byte[] data) { return crypto.sha256Hex(data); }

    /** @return ok | changed. Checks both the stored encrypted copy and the decrypted audio against the hash taken at saving. */
    public String check(RecordingMetadata m, byte[] storedCipher, java.util.function.Function<byte[], byte[]> decrypt) {
        try {
            if (!hash(storedCipher).equals(m.cipherHash)) return "changed";
            return hash(decrypt.apply(storedCipher)).equals(m.fileHash) ? "ok" : "changed";
        } catch (RuntimeException e) { return "changed"; }
    }
}
