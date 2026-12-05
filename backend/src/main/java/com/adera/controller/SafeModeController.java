package com.adera.controller;

import com.adera.service.*;
import org.springframework.web.bind.annotation.*;
import java.util.*;

/** Safe Mode preferences for the signed-in case. */
@RestController
public class SafeModeController {
    private final AderaService core; private final SafeModeService safe;
    public SafeModeController(AderaService core, SafeModeService safe) { this.core = core; this.safe = safe; }

    @GetMapping("/cases/me/safe-mode")
    Map<String, Object> mine(@RequestHeader(value = "Authorization", required = false) String a) {
        return safe.get(core.currentCase(a));
    }

    @PutMapping("/cases/me/safe-mode")
    Map<String, Object> set(@RequestHeader(value = "Authorization", required = false) String a, @RequestBody SafeModeService.Update b) {
        return safe.update(core.currentCase(a), b);
    }
}
