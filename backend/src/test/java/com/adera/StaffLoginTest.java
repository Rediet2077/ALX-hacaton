package com.adera;

import com.adera.config.Support;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;

/** With the default settings, staff sign in with username and password only (no 6-digit code). */
@SpringBootTest(properties = {"spring.datasource.url=jdbc:h2:mem:adera_login;DB_CLOSE_DELAY=-1", "spring.jpa.hibernate.ddl-auto=create-drop"})
@AutoConfigureMockMvc
class StaffLoginTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;

    int login(String user, String password) throws Exception {
        return mvc.perform(post("/staff/login").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("username", user, "password", password)))).andReturn().getResponse().getStatus();
    }

    @Test void passwordAloneSignsIn() throws Exception {
        assertEquals(200, login("nurse.a", Support.DEMO_PASSWORD));
        assertEquals(200, login("admin", Support.DEMO_PASSWORD));
    }

    @Test void wrongPasswordIsStillRefused() throws Exception {
        assertNotEquals(200, login("nurse.b", "wrong-password"));
    }
}
