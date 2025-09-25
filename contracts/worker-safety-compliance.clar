;; Worker Safety Compliance System
;; Track safety certifications, record incidents, and ensure compliance across supply chains

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-INVALID-INPUT (err u102))
(define-constant ERR-ALREADY-EXISTS (err u103))
(define-constant ERR-CERTIFICATION-EXPIRED (err u104))
(define-constant ERR-INCIDENT-CLOSED (err u105))
(define-constant ERR-INSUFFICIENT-PERMISSIONS (err u106))
(define-constant ERR-INVALID-STATUS (err u107))
(define-constant ERR-WORKER-NOT-CERTIFIED (err u108))
(define-constant ERR-FACILITY-NOT-APPROVED (err u109))

;; Data Variables
(define-data-var next-incident-id uint u1)
(define-data-var next-certification-id uint u1)
(define-data-var certification-validity-blocks uint u52560) ;; ~1 year
(define-data-var incident-investigation-period uint u1008) ;; ~1 week
(define-data-var compliance-threshold uint u80) ;; 80% compliance required

;; Data Maps

;; Worker profiles and safety records
(define-map workers
    { worker: principal }
    {
        registered: bool,
        name: (string-ascii 50),
        employee-id: (string-ascii 20),
        facility: (string-ascii 50),
        registration-block: uint,
        active-certifications: uint,
        total-incidents: uint,
        compliance-score: uint,
        last-training: uint
    }
)

;; Safety certifications and credentials
(define-map certifications
    { certification-id: uint }
    {
        worker: principal,
        cert-type: (string-ascii 50),
        issuing-authority: (string-ascii 50),
        issue-date: uint,
        expiry-date: uint,
        status: (string-ascii 20), ;; "active", "expired", "suspended", "revoked"
        facility: (string-ascii 50),
        verification-hash: (string-ascii 64)
    }
)

;; Incident reports and investigations
(define-map incidents
    { incident-id: uint }
    {
        reporter: principal,
        incident-type: (string-ascii 30),
        severity: (string-ascii 20), ;; "minor", "moderate", "severe", "critical"
        location: (string-ascii 100),
        facility: (string-ascii 50),
        description: (string-ascii 200),
        report-date: uint,
        investigation-status: (string-ascii 20), ;; "open", "investigating", "closed"
        assigned-investigator: (optional principal),
        resolution: (optional (string-ascii 200)),
        corrective-actions: (optional (string-ascii 200)),
        closed-date: (optional uint)
    }
)

;; Facility information and compliance status
(define-map facilities
    { facility-id: (string-ascii 50) }
    {
        name: (string-ascii 100),
        location: (string-ascii 100),
        facility-type: (string-ascii 30),
        manager: principal,
        compliance-status: (string-ascii 20), ;; "compliant", "non-compliant", "under-review"
        last-audit: uint,
        active-workers: uint,
        total-incidents: uint,
        certification-requirements: (list 10 (string-ascii 50))
    }
)

;; Training records and requirements
(define-map training-records
    { worker: principal, training-type: (string-ascii 50) }
    {
        completion-date: uint,
        trainer: (string-ascii 50),
        validity-period: uint,
        next-renewal: uint,
        certification-earned: (optional uint)
    }
)

;; Compliance audit records
(define-map audit-records
    { facility: (string-ascii 50), audit-date: uint }
    {
        auditor: principal,
        audit-type: (string-ascii 30),
        compliance-score: uint,
        violations-found: uint,
        recommendations: (string-ascii 200),
        follow-up-required: bool,
        next-audit-due: uint
    }
)

;; Safety officer and investigator roles
(define-map safety-officers
    { officer: principal }
    {
        name: (string-ascii 50),
        authority-level: (string-ascii 20), ;; "facility", "regional", "corporate"
        assigned-facilities: (list 5 (string-ascii 50)),
        certification-authority: bool,
        investigation-authority: bool
    }
)

;; Regulatory requirements by jurisdiction
(define-map regulatory-requirements
    { jurisdiction: (string-ascii 30), requirement-type: (string-ascii 50) }
    {
        description: (string-ascii 200),
        mandatory-certification: bool,
        renewal-period: uint,
        penalty-non-compliance: uint,
        effective-date: uint
    }
)

;; Read-only functions

;; Get worker profile with compliance status
(define-read-only (get-worker-info (worker principal))
    (map-get? workers { worker: worker })
)

;; Get certification details
(define-read-only (get-certification-details (certification-id uint))
    (map-get? certifications { certification-id: certification-id })
)

;; Get incident report
(define-read-only (get-incident-details (incident-id uint))
    (map-get? incidents { incident-id: incident-id })
)

;; Get facility information
(define-read-only (get-facility-info (facility-id (string-ascii 50)))
    (map-get? facilities { facility-id: facility-id })
)

;; Check if certification is valid
(define-read-only (is-certification-valid (certification-id uint))
    (match (get-certification-details certification-id)
        cert-data
        (and
            (is-eq (get status cert-data) "active")
            (> (get expiry-date cert-data) block-height)
        )
        false
    )
)

;; Get worker's active certifications count
(define-read-only (get-worker-certification-count (worker principal))
    (match (get-worker-info worker)
        worker-data
        (get active-certifications worker-data)
        u0
    )
)

;; Check facility compliance status
(define-read-only (check-facility-compliance (facility-id (string-ascii 50)))
    (match (get-facility-info facility-id)
        facility-data
        (is-eq (get compliance-status facility-data) "compliant")
        false
    )
)

;; Get safety officer information
(define-read-only (get-safety-officer-info (officer principal))
    (map-get? safety-officers { officer: officer })
)

;; Public functions

;; Register a new worker
(define-public (register-worker (name (string-ascii 50)) (employee-id (string-ascii 20)) (facility (string-ascii 50)))
    (let ((existing-worker (map-get? workers { worker: tx-sender })))
        (if (is-some existing-worker)
            ERR-ALREADY-EXISTS
            (begin
                (map-set workers
                    { worker: tx-sender }
                    {
                        registered: true,
                        name: name,
                        employee-id: employee-id,
                        facility: facility,
                        registration-block: block-height,
                        active-certifications: u0,
                        total-incidents: u0,
                        compliance-score: u100,
                        last-training: block-height
                    }
                )
                (ok true)
            )
        )
    )
)

;; Register facility
(define-public (register-facility (facility-id (string-ascii 50)) (name (string-ascii 100)) 
                                  (location (string-ascii 100)) (facility-type (string-ascii 30)))
    (let ((existing-facility (map-get? facilities { facility-id: facility-id })))
        (if (is-some existing-facility)
            ERR-ALREADY-EXISTS
            (begin
                (map-set facilities
                    { facility-id: facility-id }
                    {
                        name: name,
                        location: location,
                        facility-type: facility-type,
                        manager: tx-sender,
                        compliance-status: "under-review",
                        last-audit: block-height,
                        active-workers: u0,
                        total-incidents: u0,
                        certification-requirements: (list)
                    }
                )
                (ok true)
            )
        )
    )
)

;; Issue safety certification
(define-public (issue-certification (worker principal) (cert-type (string-ascii 50)) 
                                    (issuing-authority (string-ascii 50)) (facility (string-ascii 50))
                                    (verification-hash (string-ascii 64)))
    (let ((certification-id (var-get next-certification-id))
          (expiry-date (+ block-height (var-get certification-validity-blocks))))
        
        ;; Check if issuer is authorized
        (asserts! (is-authorized-issuer tx-sender) ERR-NOT-AUTHORIZED)
        
        ;; Create certification record
        (map-set certifications
            { certification-id: certification-id }
            {
                worker: worker,
                cert-type: cert-type,
                issuing-authority: issuing-authority,
                issue-date: block-height,
                expiry-date: expiry-date,
                status: "active",
                facility: facility,
                verification-hash: verification-hash
            }
        )
        
        ;; Update worker certification count
        (match (get-worker-info worker)
            worker-data
            (map-set workers
                { worker: worker }
                (merge worker-data { 
                    active-certifications: (+ (get active-certifications worker-data) u1)
                })
            )
            false
        )
        
        ;; Increment certification ID
        (var-set next-certification-id (+ certification-id u1))
        
        (ok certification-id)
    )
)

;; Report safety incident
(define-public (report-incident (incident-type (string-ascii 30)) (severity (string-ascii 20))
                                (location (string-ascii 100)) (facility (string-ascii 50))
                                (description (string-ascii 200)))
    (let ((incident-id (var-get next-incident-id)))
        
        ;; Validate severity level
        (asserts! (or (is-eq severity "minor") (is-eq severity "moderate")
                      (is-eq severity "severe") (is-eq severity "critical")) ERR-INVALID-INPUT)
        
        ;; Create incident record
        (map-set incidents
            { incident-id: incident-id }
            {
                reporter: tx-sender,
                incident-type: incident-type,
                severity: severity,
                location: location,
                facility: facility,
                description: description,
                report-date: block-height,
                investigation-status: "open",
                assigned-investigator: none,
                resolution: none,
                corrective-actions: none,
                closed-date: none
            }
        )
        
        ;; Update facility incident count
        (match (get-facility-info facility)
            facility-data
            (map-set facilities
                { facility-id: facility }
                (merge facility-data {
                    total-incidents: (+ (get total-incidents facility-data) u1)
                })
            )
            false
        )
        
        ;; Update worker incident count if reporter is a worker
        (match (get-worker-info tx-sender)
            worker-data
            (map-set workers
                { worker: tx-sender }
                (merge worker-data {
                    total-incidents: (+ (get total-incidents worker-data) u1)
                })
            )
            true
        )
        
        ;; Increment incident ID
        (var-set next-incident-id (+ incident-id u1))
        
        (ok incident-id)
    )
)

;; Assign incident investigation
(define-public (assign-investigation (incident-id uint) (investigator principal))
    (match (get-incident-details incident-id)
        incident-data
        (if (is-authorized-investigator tx-sender)
            (if (is-eq (get investigation-status incident-data) "open")
                (begin
                    (map-set incidents
                        { incident-id: incident-id }
                        (merge incident-data {
                            investigation-status: "investigating",
                            assigned-investigator: (some investigator)
                        })
                    )
                    (ok true)
                )
                ERR-INVALID-STATUS
            )
            ERR-NOT-AUTHORIZED
        )
        ERR-NOT-FOUND
    )
)

;; Close incident investigation
(define-public (close-incident (incident-id uint) (resolution (string-ascii 200)) 
                               (corrective-actions (string-ascii 200)))
    (match (get-incident-details incident-id)
        incident-data
        (if (and 
                (is-authorized-investigator tx-sender)
                (is-eq (get investigation-status incident-data) "investigating")
            )
            (begin
                (map-set incidents
                    { incident-id: incident-id }
                    (merge incident-data {
                        investigation-status: "closed",
                        resolution: (some resolution),
                        corrective-actions: (some corrective-actions),
                        closed-date: (some block-height)
                    })
                )
                (ok true)
            )
            ERR-NOT-AUTHORIZED
        )
        ERR-NOT-FOUND
    )
)

;; Renew safety certification
(define-public (renew-certification (certification-id uint) (new-expiry uint))
    (match (get-certification-details certification-id)
        cert-data
        (if (is-authorized-issuer tx-sender)
            (begin
                (map-set certifications
                    { certification-id: certification-id }
                    (merge cert-data {
                        expiry-date: new-expiry,
                        status: "active"
                    })
                )
                (ok true)
            )
            ERR-NOT-AUTHORIZED
        )
        ERR-NOT-FOUND
    )
)

;; Revoke certification
(define-public (revoke-certification (certification-id uint) (reason (string-ascii 100)))
    (match (get-certification-details certification-id)
        cert-data
        (if (is-authorized-issuer tx-sender)
            (let ((worker (get worker cert-data)))
                ;; Update certification status
                (map-set certifications
                    { certification-id: certification-id }
                    (merge cert-data { status: "revoked" })
                )
                
                ;; Update worker certification count
                (match (get-worker-info worker)
                    worker-data
                    (if (> (get active-certifications worker-data) u0)
                        (map-set workers
                            { worker: worker }
                            (merge worker-data {
                                active-certifications: (- (get active-certifications worker-data) u1)
                            })
                        )
                        false
                    )
                    false
                )
                
                (ok true)
            )
            ERR-NOT-AUTHORIZED
        )
        ERR-NOT-FOUND
    )
)

;; Conduct facility audit
(define-public (conduct-facility-audit (facility (string-ascii 50)) (audit-type (string-ascii 30))
                                       (compliance-score uint) (violations-found uint)
                                       (recommendations (string-ascii 200)))
    (let ((follow-up-required (< compliance-score (var-get compliance-threshold)))
          (next-audit-due (+ block-height u5040))) ;; ~5 weeks
        
        ;; Check if auditor is authorized
        (asserts! (is-authorized-auditor tx-sender) ERR-NOT-AUTHORIZED)
        
        ;; Create audit record
        (map-set audit-records
            { facility: facility, audit-date: block-height }
            {
                auditor: tx-sender,
                audit-type: audit-type,
                compliance-score: compliance-score,
                violations-found: violations-found,
                recommendations: recommendations,
                follow-up-required: follow-up-required,
                next-audit-due: next-audit-due
            }
        )
        
        ;; Update facility compliance status
        (match (get-facility-info facility)
            facility-data
            (let ((new-status (if (>= compliance-score (var-get compliance-threshold))
                                "compliant"
                                "non-compliant")))
                (map-set facilities
                    { facility-id: facility }
                    (merge facility-data {
                        compliance-status: new-status,
                        last-audit: block-height
                    })
                )
            )
            false
        )
        
        (ok true)
    )
)

;; Register safety officer
(define-public (register-safety-officer (officer principal) (name (string-ascii 50))
                                         (authority-level (string-ascii 20))
                                         (assigned-facilities (list 5 (string-ascii 50)))
                                         (certification-authority bool) (investigation-authority bool))
    (if (is-eq tx-sender CONTRACT-OWNER)
        (begin
            (map-set safety-officers
                { officer: officer }
                {
                    name: name,
                    authority-level: authority-level,
                    assigned-facilities: assigned-facilities,
                    certification-authority: certification-authority,
                    investigation-authority: investigation-authority
                }
            )
            (ok true)
        )
        ERR-NOT-AUTHORIZED
    )
)

;; Record training completion
(define-public (record-training (worker principal) (training-type (string-ascii 50))
                                (trainer (string-ascii 50)) (validity-period uint))
    (let ((next-renewal (+ block-height validity-period)))
        
        ;; Check if recorder is authorized
        (asserts! (is-authorized-trainer tx-sender) ERR-NOT-AUTHORIZED)
        
        ;; Record training
        (map-set training-records
            { worker: worker, training-type: training-type }
            {
                completion-date: block-height,
                trainer: trainer,
                validity-period: validity-period,
                next-renewal: next-renewal,
                certification-earned: none
            }
        )
        
        ;; Update worker last training date
        (match (get-worker-info worker)
            worker-data
            (map-set workers
                { worker: worker }
                (merge worker-data { last-training: block-height })
            )
            false
        )
        
        (ok true)
    )
)

;; Private helper functions

;; Check if caller is authorized to issue certifications
(define-private (is-authorized-issuer (caller principal))
    (match (get-safety-officer-info caller)
        officer-data
        (get certification-authority officer-data)
        (is-eq caller CONTRACT-OWNER)
    )
)

;; Check if caller is authorized to investigate incidents
(define-private (is-authorized-investigator (caller principal))
    (match (get-safety-officer-info caller)
        officer-data
        (get investigation-authority officer-data)
        (is-eq caller CONTRACT-OWNER)
    )
)

;; Check if caller is authorized to conduct audits
(define-private (is-authorized-auditor (caller principal))
    (match (get-safety-officer-info caller)
        officer-data
        (or (is-eq (get authority-level officer-data) "regional")
            (is-eq (get authority-level officer-data) "corporate"))
        (is-eq caller CONTRACT-OWNER)
    )
)

;; Check if caller is authorized to record training
(define-private (is-authorized-trainer (caller principal))
    (or (is-some (get-safety-officer-info caller))
        (is-eq caller CONTRACT-OWNER))
)

;; Administrative functions (contract owner only)

;; Update certification validity period
(define-public (set-certification-validity (new-validity uint))
    (if (is-eq tx-sender CONTRACT-OWNER)
        (begin
            (var-set certification-validity-blocks new-validity)
            (ok true)
        )
        ERR-NOT-AUTHORIZED
    )
)

;; Update compliance threshold
(define-public (set-compliance-threshold (new-threshold uint))
    (if (is-eq tx-sender CONTRACT-OWNER)
        (begin
            (var-set compliance-threshold new-threshold)
            (ok true)
        )
        ERR-NOT-AUTHORIZED
    )
)


;; title: worker-safety-compliance
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

