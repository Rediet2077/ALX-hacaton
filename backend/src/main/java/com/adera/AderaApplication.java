package com.adera;

import com.adera.config.AderaProps;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.data.jpa.repository.config.EnableJpaRepositories;
import org.springframework.scheduling.annotation.EnableScheduling;

@SpringBootApplication
@EnableScheduling
@EnableJpaRepositories(basePackages = "com.adera.repository", considerNestedRepositories = true)
@EnableConfigurationProperties(AderaProps.class)
public class AderaApplication {
    public static void main(String[] args) { SpringApplication.run(AderaApplication.class, args); }
}
