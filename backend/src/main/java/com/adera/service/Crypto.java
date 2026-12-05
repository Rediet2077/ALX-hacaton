package com.adera.service;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import com.adera.service.*;
import com.adera.controller.*;


import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.security.crypto.argon2.Argon2PasswordEncoder;
import org.springframework.stereotype.Component;

import javax.crypto.Cipher;
import javax.crypto.Mac;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.Base64;
import java.util.HexFormat;
import java.util.Map;

/**
 * PINs and staff passwords: Argon2id. Case codes, passes and session tokens: HMAC-SHA256 with a
 * server-held pepper, so a copied database cannot be searched offline. Parts: AES-256-GCM, each with
 * its own random key, wrapped by the server master key.
 */
@Component
public class Crypto {
    private final AderaProps props;
    private final ObjectMapper json = new ObjectMapper();
    private final SecureRandom rng = new SecureRandom();
    private final Argon2PasswordEncoder argon = Argon2PasswordEncoder.defaultsForSpringSecurity_v5_8();
    public final String dummyHash;

    public Crypto(AderaProps props) {
        this.props = props;
        if (props.isProd() && (AderaProps.DEV_PEPPER.equals(props.getPepper()) || props.getMasterKey() == null))
            throw new IllegalStateException("Set ADERA_PEPPER and ADERA_MASTER_KEY in production");
        if (props.getMasterKey() == null) props.setMasterKey("ZGV2LW9ubHktbWFzdGVyLWtleS0zMi1ieXRlcyEhISE=");
        props.masterKeyBytes();
        this.dummyHash = argon.encode("dummy-for-timing");
    }

    public String keyedHash(String kind, String value) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(props.getPepper().getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
            return HexFormat.of().formatHex(mac.doFinal((kind + ":" + value).getBytes(StandardCharsets.UTF_8)));
        } catch (Exception e) { throw new IllegalStateException(e); }
    }

    public String hashSecret(String v) { return argon.encode(v); }
    public boolean verifySecret(String stored, String v) {
        try { return argon.matches(v, stored); } catch (Exception e) { return false; }
    }

    public String randomDigits(int n) {
        StringBuilder sb = new StringBuilder().append(1 + rng.nextInt(9));
        for (int i = 1; i < n; i++) sb.append(rng.nextInt(10));
        return sb.toString();
    }

    public String newToken() {
        byte[] b = new byte[32]; rng.nextBytes(b);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(b);
    }

    public String sha256Hex(byte[] data) {
        try { return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(data)); }
        catch (Exception e) { throw new IllegalStateException(e); }
    }

    private byte[] gcm(int mode, byte[] key, byte[] data) {
        try {
            Cipher c = Cipher.getInstance("AES/GCM/NoPadding");
            if (mode == Cipher.ENCRYPT_MODE) {
                byte[] iv = new byte[12]; rng.nextBytes(iv);
                c.init(mode, new SecretKeySpec(key, "AES"), new GCMParameterSpec(128, iv));
                byte[] ct = c.doFinal(data);
                byte[] out = new byte[12 + ct.length];
                System.arraycopy(iv, 0, out, 0, 12); System.arraycopy(ct, 0, out, 12, ct.length);
                return out;
            }
            c.init(mode, new SecretKeySpec(key, "AES"), new GCMParameterSpec(128, data, 0, 12));
            return c.doFinal(data, 12, data.length - 12);
        } catch (Exception e) { throw new IllegalStateException("crypto failure", e); }
    }

    /** @return [ciphertext, wrappedKey] */
    public byte[][] encrypt(Map<String, Object> data) {
        try {
            byte[] partKey = new byte[32]; rng.nextBytes(partKey);
            return new byte[][]{gcm(Cipher.ENCRYPT_MODE, partKey, json.writeValueAsBytes(data)),
                    gcm(Cipher.ENCRYPT_MODE, props.masterKeyBytes(), partKey)};
        } catch (Exception e) { throw new IllegalStateException(e); }
    }

    public Map<String, Object> decrypt(byte[] ciphertext, byte[] wrappedKey) {
        try {
            byte[] partKey = gcm(Cipher.DECRYPT_MODE, props.masterKeyBytes(), wrappedKey);
            return json.readValue(gcm(Cipher.DECRYPT_MODE, partKey, ciphertext), new TypeReference<>() {});
        } catch (Exception e) { throw new IllegalStateException(e); }
    }

    /** AES-256-GCM for binary data (audio). @return [ciphertext, wrappedKey] */
    public byte[][] encryptBytes(byte[] data) {
        byte[] k = new byte[32]; rng.nextBytes(k);
        return new byte[][]{gcm(Cipher.ENCRYPT_MODE, k, data), gcm(Cipher.ENCRYPT_MODE, props.masterKeyBytes(), k)};
    }

    public byte[] decryptBytes(byte[] ciphertext, byte[] wrappedKey) {
        byte[] k = gcm(Cipher.DECRYPT_MODE, props.masterKeyBytes(), wrappedKey);
        return gcm(Cipher.DECRYPT_MODE, k, ciphertext);
    }
}
