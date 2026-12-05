package com.adera.controller;

import com.adera.service.*;
import org.springframework.web.bind.annotation.*;
import java.util.*;

/** What has arrived from her phone's offline outbox. Uploads themselves go to the story and evidence endpoints
 *  with an Idempotency-Key header (the phone's item id) and an optional recorded_at field. */
@RestController
public class OfflineSyncController {
    private final AderaService core; private final OfflineSyncService sync;
    public OfflineSyncController(AderaService core, OfflineSyncService sync) { this.core = core; this.sync = sync; }

    @GetMapping("/cases/me/sync")
    List<Map<String, Object>> list(@RequestHeader(value = "Authorization", required = false) String a) {
        return sync.list(core.currentCase(a));
    }

    @GetMapping("/cases/me/sync/{clientId}")
    Map<String, Object> one(@RequestHeader(value = "Authorization", required = false) String a, @PathVariable String clientId) {
        return sync.status(core.currentCase(a), clientId);
    }
}
