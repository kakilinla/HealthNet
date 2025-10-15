;; HealthNet Doctor Access Contract
;; Manages doctor registration, credentials, and access requests
;; Handles permission management between doctors and patients

;; ===================
;; CONSTANTS & ERRORS
;; ===================

(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-DOCTOR-NOT-FOUND (err u201))
(define-constant ERR-INVALID-INPUT (err u202))
(define-constant ERR-DOCTOR-EXISTS (err u203))
(define-constant ERR-REQUEST-NOT-FOUND (err u204))
(define-constant ERR-REQUEST-EXISTS (err u205))
(define-constant ERR-INVALID-STATUS (err u206))
(define-constant ERR-EXPIRED-REQUEST (err u207))

(define-constant CONTRACT-OWNER tx-sender)
(define-constant DEFAULT-REQUEST-DURATION u1008) ;; ~7 days in blocks
(define-constant MAX-SPECIALTY-LENGTH u50)
(define-constant MAX-LICENSE-LENGTH u30)

;; Access levels
(define-constant ACCESS-LEVEL-BASIC "BASIC")
(define-constant ACCESS-LEVEL-FULL "FULL")
(define-constant ACCESS-LEVEL-EMERGENCY "EMERGENCY")

;; Request statuses
(define-constant STATUS-PENDING "PENDING")
(define-constant STATUS-APPROVED "APPROVED")
(define-constant STATUS-DENIED "DENIED")
(define-constant STATUS-EXPIRED "EXPIRED")

;; ===================
;; DATA STORAGE
;; ===================

;; Doctor registration and credentials
(define-map registered-doctors
    principal
    {
        full-name: (string-ascii 100),
        medical-license: (string-ascii 30),
        specialty: (string-ascii 50),
        hospital-affiliation: (string-ascii 100),
        phone-contact: (string-ascii 20),
        email-contact: (string-ascii 50),
        registration-date: uint,
        is-verified: bool,
        is-active: bool
    }
)

;; Doctor access requests to patient records
(define-map access-requests
    {doctor: principal, patient: principal, request-id: uint}
    {
        requested-access-level: (string-ascii 20),
        purpose: (string-ascii 200),
        requested-at: uint,
        expires-at: uint,
        status: (string-ascii 10),
        patient-response: (optional (string-ascii 200)),
        response-date: (optional uint)
    }
)

;; Counter for generating unique request IDs
(define-map doctor-request-counters principal uint)

;; Active access permissions granted to doctors
(define-map active-permissions
    {doctor: principal, patient: principal}
    {
        access-level: (string-ascii 20),
        granted-at: uint,
        expires-at: uint,
        granted-by-request-id: uint,
        usage-count: uint,
        last-accessed: (optional uint)
    }
)

;; Access audit log
(define-map access-audit-log
    {doctor: principal, patient: principal, access-date: uint}
    {
        access-type: (string-ascii 20),
        data-accessed: (string-ascii 100),
        access-duration: uint,
        authorized-by: principal
    }
)

;; Doctor verification by medical board
(define-map doctor-verifications
    principal
    {
        verified-by: principal,
        verification-date: uint,
        verification-notes: (string-ascii 200),
        next-review-date: uint
    }
)

;; ===================
;; PUBLIC FUNCTIONS
;; ===================

;; Register as a doctor
(define-public (register-doctor 
    (full-name (string-ascii 100))
    (medical-license (string-ascii 30))
    (specialty (string-ascii 50))
    (hospital-affiliation (string-ascii 100))
    (phone-contact (string-ascii 20))
    (email-contact (string-ascii 50))
  )
  (let (
    (doctor tx-sender)
    (current-block stacks-block-height)
  )
    ;; Check if doctor already registered
    (asserts! (is-none (map-get? registered-doctors doctor)) ERR-DOCTOR-EXISTS)
    
    ;; Validate inputs
    (asserts! (> (len full-name) u0) ERR-INVALID-INPUT)
    (asserts! (> (len medical-license) u0) ERR-INVALID-INPUT)
    (asserts! (> (len specialty) u0) ERR-INVALID-INPUT)
    (asserts! (<= (len specialty) MAX-SPECIALTY-LENGTH) ERR-INVALID-INPUT)
    (asserts! (<= (len medical-license) MAX-LICENSE-LENGTH) ERR-INVALID-INPUT)
    
    ;; Register the doctor
    (map-set registered-doctors doctor {
        full-name: full-name,
        medical-license: medical-license,
        specialty: specialty,
        hospital-affiliation: hospital-affiliation,
        phone-contact: phone-contact,
        email-contact: email-contact,
        registration-date: current-block,
        is-verified: false,
        is-active: true
    })
    
    ;; Initialize request counter
    (map-set doctor-request-counters doctor u0)
    
    (ok true)
  )
)

;; Update doctor information
(define-public (update-doctor-info 
    (specialty (string-ascii 50))
    (hospital-affiliation (string-ascii 100))
    (phone-contact (string-ascii 20))
    (email-contact (string-ascii 50))
  )
  (let (
    (doctor tx-sender)
    (existing-record (unwrap! (map-get? registered-doctors doctor) ERR-DOCTOR-NOT-FOUND))
  )
    ;; Update doctor information
    (map-set registered-doctors doctor (merge existing-record {
        specialty: specialty,
        hospital-affiliation: hospital-affiliation,
        phone-contact: phone-contact,
        email-contact: email-contact
    }))
    
    (ok true)
  )
)

;; Request access to patient records
(define-public (request-patient-access 
    (patient principal)
    (access-level (string-ascii 20))
    (purpose (string-ascii 200))
    (duration-blocks uint)
  )
  (let (
    (doctor tx-sender)
    (current-block stacks-block-height)
    (current-counter (default-to u0 (map-get? doctor-request-counters doctor)))
    (new-request-id (+ current-counter u1))
    (expires-at (+ current-block (if (> duration-blocks u0) duration-blocks DEFAULT-REQUEST-DURATION)))
  )
    ;; Verify doctor is registered and active
    (asserts! (is-doctor-active doctor) ERR-NOT-AUTHORIZED)
    
    ;; Validate inputs
    (asserts! (> (len purpose) u0) ERR-INVALID-INPUT)
    (asserts! (is-valid-access-level access-level) ERR-INVALID-INPUT)
    
    ;; Check if request already exists and is pending
    (asserts! (is-none (get-pending-request doctor patient)) ERR-REQUEST-EXISTS)
    
    ;; Create the access request
    (map-set access-requests {doctor: doctor, patient: patient, request-id: new-request-id} {
        requested-access-level: access-level,
        purpose: purpose,
        requested-at: current-block,
        expires-at: expires-at,
        status: STATUS-PENDING,
        patient-response: none,
        response-date: none
    })
    
    ;; Update request counter
    (map-set doctor-request-counters doctor new-request-id)
    
    (ok new-request-id)
  )
)

;; Patient approves doctor access request
(define-public (approve-access-request 
    (doctor principal)
    (request-id uint)
    (response-note (optional (string-ascii 200)))
    (access-duration-blocks uint)
  )
  (let (
    (patient tx-sender)
    (current-block stacks-block-height)
    (request-key {doctor: doctor, patient: patient, request-id: request-id})
    (request-data (unwrap! (map-get? access-requests request-key) ERR-REQUEST-NOT-FOUND))
    (expires-at (+ current-block access-duration-blocks))
  )
    ;; Verify request is pending and not expired
    (asserts! (is-eq (get status request-data) STATUS-PENDING) ERR-INVALID-STATUS)
    (asserts! (< current-block (get expires-at request-data)) ERR-EXPIRED-REQUEST)
    
    ;; Update request status
    (map-set access-requests request-key (merge request-data {
        status: STATUS-APPROVED,
        patient-response: response-note,
        response-date: (some current-block)
    }))
    
    ;; Grant active permission
    (map-set active-permissions {doctor: doctor, patient: patient} {
        access-level: (get requested-access-level request-data),
        granted-at: current-block,
        expires-at: expires-at,
        granted-by-request-id: request-id,
        usage-count: u0,
        last-accessed: none
    })
    
    (ok true)
  )
)

;; Patient denies doctor access request
(define-public (deny-access-request 
    (doctor principal)
    (request-id uint)
    (response-note (optional (string-ascii 200)))
  )
  (let (
    (patient tx-sender)
    (current-block stacks-block-height)
    (request-key {doctor: doctor, patient: patient, request-id: request-id})
    (request-data (unwrap! (map-get? access-requests request-key) ERR-REQUEST-NOT-FOUND))
  )
    ;; Verify request is pending
    (asserts! (is-eq (get status request-data) STATUS-PENDING) ERR-INVALID-STATUS)
    
    ;; Update request status
    (map-set access-requests request-key (merge request-data {
        status: STATUS-DENIED,
        patient-response: response-note,
        response-date: (some current-block)
    }))
    
    (ok true)
  )
)

;; Log access to patient data
(define-public (log-data-access 
    (patient principal)
    (access-type (string-ascii 20))
    (data-accessed (string-ascii 100))
    (access-duration uint)
  )
  (let (
    (doctor tx-sender)
    (current-block stacks-block-height)
    (permission (unwrap! (map-get? active-permissions {doctor: doctor, patient: patient}) ERR-NOT-AUTHORIZED))
  )
    ;; Verify doctor has active permission
    (asserts! (< current-block (get expires-at permission)) ERR-NOT-AUTHORIZED)
    
    ;; Log the access
    (map-set access-audit-log {doctor: doctor, patient: patient, access-date: current-block} {
        access-type: access-type,
        data-accessed: data-accessed,
        access-duration: access-duration,
        authorized-by: patient
    })
    
    ;; Update permission usage
    (map-set active-permissions {doctor: doctor, patient: patient} (merge permission {
        usage-count: (+ (get usage-count permission) u1),
        last-accessed: (some current-block)
    }))
    
    (ok true)
  )
)

;; Revoke active doctor permission (by patient)
(define-public (revoke-doctor-permission (doctor principal))
  (let (
    (patient tx-sender)
    (permission-key {doctor: doctor, patient: patient})
    (permission (unwrap! (map-get? active-permissions permission-key) ERR-NOT-AUTHORIZED))
  )
    ;; Remove the active permission
    (map-delete active-permissions permission-key)
    
    (ok true)
  )
)

;; Verify doctor (by medical board or authority)
(define-public (verify-doctor 
    (doctor principal)
    (verification-notes (string-ascii 200))
    (review-duration-blocks uint)
  )
  (let (
    (verifier tx-sender)
    (current-block stacks-block-height)
    (doctor-record (unwrap! (map-get? registered-doctors doctor) ERR-DOCTOR-NOT-FOUND))
    (next-review (+ current-block review-duration-blocks))
  )
    ;; Update doctor verification status
    (map-set registered-doctors doctor (merge doctor-record {is-verified: true}))
    
    ;; Record verification details
    (map-set doctor-verifications doctor {
        verified-by: verifier,
        verification-date: current-block,
        verification-notes: verification-notes,
        next-review-date: next-review
    })
    
    (ok true)
  )
)

;; ===================
;; READ-ONLY FUNCTIONS
;; ===================

;; Get doctor information
(define-read-only (get-doctor-info (doctor principal))
  (map-get? registered-doctors doctor)
)

;; Get doctor verification status
(define-read-only (get-doctor-verification (doctor principal))
  (map-get? doctor-verifications doctor)
)

;; Get access request details
(define-read-only (get-access-request (doctor principal) (patient principal) (request-id uint))
  (map-get? access-requests {doctor: doctor, patient: patient, request-id: request-id})
)

;; Get active permission details
(define-read-only (get-active-permission (doctor principal) (patient principal))
  (let (
    (permission (map-get? active-permissions {doctor: doctor, patient: patient}))
    (current-block stacks-block-height)
  )
    (match permission
      some-permission
        (if (< current-block (get expires-at some-permission))
          (some some-permission)
          none
        )
      none
    )
  )
)

;; Check if doctor has valid access to patient
(define-read-only (has-patient-access (doctor principal) (patient principal))
  (let (
    (permission (map-get? active-permissions {doctor: doctor, patient: patient}))
    (current-block stacks-block-height)
  )
    (match permission
      some-permission (< current-block (get expires-at some-permission))
      false
    )
  )
)

;; Get access audit log
(define-read-only (get-access-log (doctor principal) (patient principal) (access-date uint))
  (map-get? access-audit-log {doctor: doctor, patient: patient, access-date: access-date})
)

;; Get doctor's current request counter
(define-read-only (get-doctor-request-counter (doctor principal))
  (default-to u0 (map-get? doctor-request-counters doctor))
)

;; ===================
;; PRIVATE FUNCTIONS
;; ===================

;; Check if doctor is active and registered
(define-private (is-doctor-active (doctor principal))
  (let (
    (doctor-record (map-get? registered-doctors doctor))
  )
    (match doctor-record
      some-record (get is-active some-record)
      false
    )
  )
)

;; Validate access level
(define-private (is-valid-access-level (access-level (string-ascii 20)))
  (or 
    (is-eq access-level ACCESS-LEVEL-BASIC)
    (is-eq access-level ACCESS-LEVEL-FULL)
    (is-eq access-level ACCESS-LEVEL-EMERGENCY)
  )
)

;; Get pending request for doctor-patient pair
(define-private (get-pending-request (doctor principal) (patient principal))
  (let (
    (counter (default-to u0 (map-get? doctor-request-counters doctor)))
  )
    (if (> counter u0)
      (let (
        (request (map-get? access-requests {doctor: doctor, patient: patient, request-id: counter}))
      )
        (match request
          some-req 
            (if (is-eq (get status some-req) STATUS-PENDING)
              (some some-req)
              none
            )
          none
        )
      )
      none
    )
  )
)
