package com.adera.config;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import com.adera.service.*;
import com.adera.controller.*;


import com.adera.model.Provider;
import com.adera.model.StaffUser;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.config.annotation.CorsRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** CORS for the React console and Flutter web, a timer for late alerts, and synthetic demo data. */
@Configuration
public class Support implements WebMvcConfigurer {
    public static final String DEMO_PASSWORD = "demo-password-change-me";
    private final AderaProps props;

    public Support(AderaProps props) { this.props = props; }

    @Override
    public void addCorsMappings(CorsRegistry r) {
        r.addMapping("/**").allowedOrigins(props.getCorsOrigins().split(",")).allowedMethods("*").allowedHeaders("*");
    }

    @Component
    public static class Timer {
        private final AderaService svc;
        public Timer(AderaService svc) { this.svc = svc; }
        @Scheduled(fixedDelay = 60_000, initialDelay = 60_000)
        public void tick() { svc.raiseLateAlerts(); svc.expireLocations(); }
    }

    /** Made-up pins for the synthetic services only (names starting "Demo "), spread around a city centre so the map
     *  has something to show. They are marked demo; the app labels them "demo location, not a real place". */
    static final Map<String, double[]> DEMO_PINS = Map.of(
            "Demo Health Centre A", new double[]{9.0180, 38.7525}, "Demo Health Centre B", new double[]{8.9950, 38.7890},
            "Demo Legal Aid", new double[]{9.0300, 38.7400}, "Demo Safe House", new double[]{9.0050, 38.7300},
            "Demo Counselling", new double[]{9.0220, 38.7700});

    static void demoPins(Repos.Providers providers) {
        for (Provider p : providers.findAll()) {
            double[] at = DEMO_PINS.get(p.name);
            if (at != null && p.latitude == null) { p.latitude = at[0]; p.longitude = at[1]; p.demoLocation = true; providers.save(p); }
        }
    }

    /** Synthetic providers and staff only. Never real data. Prints each demo user's TOTP secret once when the code is required. */
    @Bean
    CommandLineRunner seed(Repos.Providers providers, Repos.Staff staff, Crypto crypto, Time time) {
        return args -> {
            if (!props.isSeedDemo() || props.isProd()) return;
            demoPins(providers);
            if (providers.count() > 0) return;
            String[][] provs = {{"Demo Health Centre A", "health", "Demo Area 1"}, {"Demo Health Centre B", "health", "Demo Area 2"},
                    {"Demo Legal Aid", "legal", "Demo Area 1"}, {"Demo Safe House", "shelter", "Demo Area 1"}, {"Demo Counselling", "counselling", "Demo Area 1"}};
            List<Provider> saved = new java.util.ArrayList<>();
            for (String[] p : provs) {
                Provider x = new Provider(); x.name = p[0]; x.type = p[1]; x.area = p[2]; x.verifiedAt = time.now(); saved.add(providers.save(x));
            }
            demoPins(providers);
            Object[][] users = {{"nurse.a", 0, "provider"}, {"nurse.b", 1, "provider"}, {"lawyer", 2, "provider"}, {"shelter", 3, "provider"},
                    {"counsellor", 4, "provider"}, {"coordinator", -1, "coordinator"}, {"childworker", -1, "child_protection"}, {"admin", -1, "admin"}};
            System.out.println("Synthetic staff created. Password for all: " + DEMO_PASSWORD);
            for (Object[] u : users) {
                StaffUser s = new StaffUser();
                s.username = (String) u[0]; s.role = (String) u[2]; s.active = true;
                s.providerId = (int) u[1] >= 0 ? saved.get((int) u[1]).id : null;
                s.passwordHash = crypto.hashSecret(DEMO_PASSWORD); s.totpSecret = Totp.newSecret();
                staff.save(s);
                if (props.isRequireTotp()) System.out.printf("  %-12s TOTP secret %s%n", s.username, s.totpSecret);
            }
        };
    }
}
