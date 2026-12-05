package com.adera.service;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.Instant;
import java.util.*;

/** Encrypts audio and its notes at rest. One random key per item, wrapped by the server master key. */
@Service
public class EncryptionService {
    private final Crypto crypto;
    public EncryptionService(Crypto crypto) { this.crypto = crypto; }
    public byte[][] seal(byte[] plain) { return crypto.encryptBytes(plain); }
    public byte[] open(byte[] cipher, byte[] wrappedKey) { return crypto.decryptBytes(cipher, wrappedKey); }
    public byte[][] sealMeta(Map<String, Object> meta) { return crypto.encrypt(meta); }
    public Map<String, Object> openMeta(byte[] cipher, byte[] wrappedKey) { return crypto.decrypt(cipher, wrappedKey); }
}
