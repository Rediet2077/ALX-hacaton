package com.adera.repository;

import com.adera.model.*;
import com.adera.repository.*;
import com.adera.config.*;
import com.adera.util.*;
import com.adera.service.*;
import com.adera.controller.*;


import com.adera.model.*;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.*;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import java.time.Instant;
import java.util.List;
import java.util.Optional;

public final class Repos {
    private Repos() {}
    public interface Cases extends JpaRepository<CaseEntity, Long> {
        Optional<CaseEntity> findByCodeHashAndDeletedAtIsNull(String codeHash);
        boolean existsByCodeHash(String codeHash);
    }
    public interface Parts extends JpaRepository<Part, Long> {
        Optional<Part> findByCaseIdAndType(Long caseId, String type);
        List<Part> findByCaseId(Long caseId);
    }
    public interface Providers extends JpaRepository<Provider, Long> {
        List<Provider> findByVerifiedAtIsNotNullOrderById();
    }
    public interface Staff extends JpaRepository<StaffUser, Long> {
        Optional<StaffUser> findByUsernameAndActiveTrue(String username);
        boolean existsByUsername(String username);
    }
    public interface Grants extends JpaRepository<GrantEntity, Long> {
        List<GrantEntity> findByCaseIdOrderById(Long caseId);
        List<GrantEntity> findByCaseIdAndRevokedAtIsNull(Long caseId);
        List<GrantEntity> findByRecordingIdAndRevokedAtIsNull(Long recordingId);
    }
    public interface Passes extends JpaRepository<OneTimePass, Long> {
        Optional<OneTimePass> findByPassHash(String hash);
        Optional<OneTimePass> findByGrantId(Long grantId);
        boolean existsByPassHash(String hash);
    }
    public interface Referrals extends JpaRepository<Referral, Long> {
        Optional<Referral> findByGrantId(Long grantId);
        @Query("select r from Referral r, GrantEntity g where g.id = r.grantId and r.status in ('sent','opened') "
             + "and r.respondBy < :t and g.revokedAt is null and g.expiresAt > :t order by r.id")
        List<Referral> late(@Param("t") Instant t);
    }
    public interface Attempts extends JpaRepository<AttemptCounter, String> {}
    public interface Sessions extends JpaRepository<SessionEntity, String> {}
    public interface Logs extends JpaRepository<AccessLog, Long> {
        List<AccessLog> findByCaseRefOrderBySeq(String caseRef);
        List<AccessLog> findAllByOrderBySeq();
        Optional<AccessLog> findFirstByOrderBySeqDesc();
        List<AccessLog> findTop100ByOrderBySeqDesc();
    }
    public interface Evidence extends JpaRepository<EvidenceItem, Long> {
        List<EvidenceItem> findByCaseId(Long caseId);
    }
    public interface Contacts extends JpaRepository<EmergencyContact, Long> {}
    public interface Alerts extends JpaRepository<EmergencyAlert, Long> {
        List<EmergencyAlert> findByLocationUntilIsNotNull();
    }
    public interface Outboxes extends JpaRepository<Outbox, Long> {
        List<Outbox> findByAlertIdOrderById(Long alertId);
    }
    public interface Concerns extends JpaRepository<Concern, Long> {
        Optional<Concern> findByRefHash(String refHash);
        List<Concern> findByAboutAndStatus(String about, String status);
    }
    public interface Recordings extends JpaRepository<RecordingMetadata, Long> {
        List<RecordingMetadata> findByCaseId(Long caseId);
    }
    public interface VoiceStories extends JpaRepository<VoiceStory, Long> {
        List<VoiceStory> findByCaseIdOrderByIdDesc(Long caseId);
        java.util.Optional<VoiceStory> findByRecordingId(Long recordingId);
    }
    public interface AudioEvidences extends JpaRepository<AudioEvidence, Long> {
        List<AudioEvidence> findByCaseIdOrderByIdDesc(Long caseId);
        java.util.Optional<AudioEvidence> findByRecordingId(Long recordingId);
    }
    public interface LangPrefs extends JpaRepository<UserLanguagePreference, Long> {}
    public interface SafeModePrefs extends JpaRepository<SafeModePreference, Long> {}
    public interface SyncReceipts extends JpaRepository<SyncReceipt, Long> {
        Optional<SyncReceipt> findByCaseIdAndClientId(Long caseId, String clientId);
        List<SyncReceipt> findByCaseIdOrderByIdDesc(Long caseId);
    }
}
