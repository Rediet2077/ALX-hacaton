package com.adera.controller;

import com.adera.model.*;
import com.adera.service.*;
import com.adera.util.*;
import com.fasterxml.jackson.annotation.JsonProperty;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import java.io.IOException;
import java.util.*;

@RestController
public class LanguageController {
    private final AderaService core; private final LocalizationService lang;
    public LanguageController(AderaService core, LocalizationService lang) { this.core = core; this.lang = lang; }
    record LangIn(String language) {}

    @GetMapping("/languages")
    Map<String, Object> languages() { return Map.of("default", LocalizationService.DEFAULT, "languages", lang.languages()); }

    @GetMapping("/cases/me/language")
    Map<String, Object> mine(@RequestHeader(value = "Authorization", required = false) String a) {
        return Map.of("language", lang.get(core.currentCase(a)));
    }

    @PutMapping("/cases/me/language")
    Map<String, Object> set(@RequestHeader(value = "Authorization", required = false) String a, @RequestBody LangIn b) {
        return Map.of("language", lang.set(core.currentCase(a), b.language()));
    }
}
