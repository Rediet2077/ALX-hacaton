package com.adera.service;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.Instant;
import java.util.*;

/** Optional speech-to-text. No engine is connected, so this honestly reports "unavailable". */
@Service
public class TranscriptionService {
    public Optional<String> transcribe(byte[] audio, String mime, String language) { return Optional.empty(); }
    public boolean available() { return false; }
}
