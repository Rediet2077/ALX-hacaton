package com.adera.service;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.Instant;
import java.util.*;

/** Encrypted audio files on disk under random names. Deleted files are overwritten first. */
@Service
public class AudioStorageService {
    private final java.nio.file.Path dir;
    private final java.security.SecureRandom rng = new java.security.SecureRandom();

    public AudioStorageService(@org.springframework.beans.factory.annotation.Value("${adera.audio-dir:storage/audio}") String dir) {
        this.dir = java.nio.file.Path.of(dir).toAbsolutePath().normalize();
    }

    public java.nio.file.Path dir() { return dir; }

    public String write(byte[] data) {
        try {
            java.nio.file.Files.createDirectories(dir);
            byte[] n = new byte[16]; rng.nextBytes(n);
            String name = HexFormat.of().formatHex(n) + ".bin";
            java.nio.file.Files.write(dir.resolve(name), data);
            return name;
        } catch (java.io.IOException e) { throw new IllegalStateException("could not store audio", e); }
    }

    public byte[] read(String name) {
        try { return java.nio.file.Files.readAllBytes(resolve(name)); }
        catch (java.io.IOException e) { throw new IllegalStateException("stored audio is missing", e); }
    }

    public void secureDelete(String name) {
        try {
            java.nio.file.Path p = resolve(name);
            if (!java.nio.file.Files.exists(p)) return;
            long len = java.nio.file.Files.size(p);
            java.nio.file.Files.write(p, new byte[(int) len]);
            java.nio.file.Files.delete(p);
        } catch (java.io.IOException ignored) { }
    }

    private java.nio.file.Path resolve(String name) {
        if (name == null || !name.matches("[0-9a-f]{32}\\.bin")) throw new IllegalStateException("bad name");
        return dir.resolve(name);
    }
}
