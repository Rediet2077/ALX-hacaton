package com.adera;

import com.adera.config.Support;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import java.util.*;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;

/** Services carry a map position; the synthetic ones are clearly marked as demo places. */
@SpringBootTest(properties = {"spring.datasource.url=jdbc:h2:mem:adera_map;DB_CLOSE_DELAY=-1", "spring.jpa.hibernate.ddl-auto=create-drop"})
@AutoConfigureMockMvc
class ProviderMapTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;

    List<Map<String, Object>> providers() throws Exception {
        String body = mvc.perform(get("/providers")).andReturn().getResponse().getContentAsString();
        return json.readValue(body, new TypeReference<>() {});
    }

    String adminToken() throws Exception {
        String body = mvc.perform(post("/staff/login").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("username", "admin", "password", Support.DEMO_PASSWORD)))).andReturn().getResponse().getContentAsString();
        return (String) json.readValue(body, Map.class).get("token");
    }

    int addProvider(String token, Map<String, Object> b) throws Exception {
        return mvc.perform(post("/admin/providers").header("Authorization", "Bearer " + token).contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(b))).andReturn().getResponse().getStatus();
    }

    @Test void demoServicesHavePinsMarkedAsDemo() throws Exception {
        var all = providers();
        assertFalse(all.isEmpty());
        for (var p : all) {
            assertNotNull(p.get("latitude"), p.toString());
            assertNotNull(p.get("longitude"));
            assertEquals(true, p.get("location_is_demo"));
        }
    }

    @Test void adminCanGiveALocationButOnlyAValidOne() throws Exception {
        String t = adminToken();
        assertEquals(200, addProvider(t, Map.of("name", "Placed Clinic", "type", "health", "area", "X", "latitude", 9.1, "longitude", 38.8)));
        assertEquals(200, addProvider(t, Map.of("name", "No Pin Clinic", "type", "health", "area", "X")));
        assertNotEquals(200, addProvider(t, Map.of("name", "Half", "type", "health", "area", "X", "latitude", 9.1)));
        assertNotEquals(200, addProvider(t, Map.of("name", "Far", "type", "health", "area", "X", "latitude", 99.0, "longitude", 38.8)));
    }
}
