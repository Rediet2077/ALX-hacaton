package com.adera;

import com.adera.repository.*;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

import java.util.*;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;

/** Safe Mode preferences: defaults protect her, only her case can read them, bad values are refused, deleting the case removes them. */
@SpringBootTest(properties = {"spring.datasource.url=jdbc:h2:mem:adera_safe;DB_CLOSE_DELAY=-1", "spring.jpa.hibernate.ddl-auto=create-drop"})
@AutoConfigureMockMvc
class SafeModeTest {
    @Autowired MockMvc mvc; @Autowired ObjectMapper json; @Autowired Repos.SafeModePrefs prefs;

    record Res(int status, Map<String, Object> body) {}

    Res call(MockHttpServletRequestBuilder b, Object body, String token) throws Exception {
        if (token != null) b.header("Authorization", "Bearer " + token);
        if (body != null) b.contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(body));
        var r = mvc.perform(b).andReturn().getResponse();
        String s = r.getContentAsString();
        return new Res(r.getStatus(), s.isEmpty() ? Map.of() : new ObjectMapper().readValue(s, new TypeReference<>() {}));
    }

    String newCase() throws Exception { return (String) call(post("/cases"), Map.of("pin", "4321"), null).body().get("token"); }

    @Test void defaultsAreProtectiveAndExplainLimits() throws Exception {
        Res r = call(get("/cases/me/safe-mode"), null, newCase());
        assertEquals(200, r.status());
        assertEquals(false, r.body().get("enabled"));
        assertEquals(5, r.body().get("auto_lock_minutes"));
        assertEquals(true, r.body().get("hide_notifications"));
        assertEquals(true, r.body().get("hide_in_app_switcher"));
        assertEquals("shop", r.body().get("exit_target"));
        assertTrue(((String) r.body().get("limits")).contains("does not erase"));
    }

    @Test void saveAndReadBack() throws Exception {
        String t = newCase();
        Res r = call(put("/cases/me/safe-mode"), Map.of("enabled", true, "auto_lock_minutes", 1, "require_pin", true), t);
        assertEquals(200, r.status());
        Res back = call(get("/cases/me/safe-mode"), null, t);
        assertEquals(true, back.body().get("enabled"));
        assertEquals(1, back.body().get("auto_lock_minutes"));
        assertEquals(true, back.body().get("require_pin"));
        assertEquals(true, back.body().get("hide_notifications"), "fields not sent keep their value");
    }

    @Test void refusesUnknownValues() throws Exception {
        String t = newCase();
        assertEquals(403, call(put("/cases/me/safe-mode"), Map.of("auto_lock_minutes", 7), t).status());
        assertEquals(403, call(put("/cases/me/safe-mode"), Map.of("exit_target", "notes"), t).status());
    }

    @Test void needsSignInAndIsPerCase() throws Exception {
        assertEquals(403, call(get("/cases/me/safe-mode"), null, null).status());
        String a = newCase(), b = newCase();
        call(put("/cases/me/safe-mode"), Map.of("enabled", true), a);
        assertEquals(false, call(get("/cases/me/safe-mode"), null, b).body().get("enabled"));
    }

    @Test void deletingTheCaseRemovesPreferences() throws Exception {
        String t = newCase();
        call(put("/cases/me/safe-mode"), Map.of("enabled", true), t);
        long before = prefs.count();
        assertEquals(200, call(delete("/cases/me"), null, t).status());
        assertEquals(before - 1, prefs.count());
    }
}
