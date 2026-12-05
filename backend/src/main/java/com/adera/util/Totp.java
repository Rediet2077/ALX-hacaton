package com.adera.util;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import com.adera.service.*;
import com.adera.controller.*;


import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.ByteBuffer;
import java.security.SecureRandom;

/** RFC 6238 time-based codes (SHA-1, 6 digits, 30 s) so staff can use any authenticator app. */
public final class Totp {
    private static final String ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";
    private Totp() {}

    public static String newSecret() {
        byte[] b = new byte[20]; new SecureRandom().nextBytes(b);
        StringBuilder sb = new StringBuilder();
        int buffer = 0, bits = 0;
        for (byte x : b) {
            buffer = (buffer << 8) | (x & 0xff); bits += 8;
            while (bits >= 5) { sb.append(ALPHABET.charAt((buffer >> (bits - 5)) & 31)); bits -= 5; }
        }
        return sb.toString();
    }

    private static byte[] decode(String s) {
        byte[] out = new byte[s.length() * 5 / 8];
        int buffer = 0, bits = 0, idx = 0;
        for (char c : s.toCharArray()) {
            buffer = (buffer << 5) | ALPHABET.indexOf(c); bits += 5;
            if (bits >= 8) { out[idx++] = (byte) (buffer >> (bits - 8)); bits -= 8; }
        }
        return out;
    }

    public static String code(String secret, long epochSeconds) {
        try {
            Mac mac = Mac.getInstance("HmacSHA1");
            mac.init(new SecretKeySpec(decode(secret), "HmacSHA1"));
            byte[] h = mac.doFinal(ByteBuffer.allocate(8).putLong(epochSeconds / 30).array());
            int o = h[h.length - 1] & 0xf;
            int bin = ((h[o] & 0x7f) << 24) | ((h[o + 1] & 0xff) << 16) | ((h[o + 2] & 0xff) << 8) | (h[o + 3] & 0xff);
            return String.format("%06d", bin % 1_000_000);
        } catch (Exception e) { throw new IllegalStateException(e); }
    }

    public static boolean verify(String secret, String code, long epochSeconds) {
        if (code == null) return false;
        for (int w = -1; w <= 1; w++) if (code(secret, epochSeconds + 30L * w).equals(code)) return true;
        return false;
    }
}
