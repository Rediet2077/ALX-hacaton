package com.adera.model;

import jakarta.persistence.*;
import java.time.Instant;

/**
 * One item that arrived from her phone's offline outbox. The phone gives each item its own id before the first try,
 * so a retry after a lost connection finds this row and gets the same result back instead of a second copy.
 * Holds no content: only ids and times.
 */
@Entity
@Table(name="sync_receipts", uniqueConstraints = @UniqueConstraint(columnNames = {"caseId", "clientId"}),
       indexes = @Index(name = "idx_sync_case", columnList = "caseId"))
public class SyncReceipt {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY) public Long id;
    public Long caseId;
    public String clientId;       // the phone's id for the item
    public String kind;           // voice_story | audio_evidence
    public Long resultId;         // id of the saved story or evidence
    public Instant recordedAt;    // when she recorded it on the phone (kept as she made it)
    public Instant syncedAt;      // when it reached the server
}
