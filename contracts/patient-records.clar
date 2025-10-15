;; HealthNet Patient Records Contract
;; Manages secure storage and access of patient health records
;; Ensures patient privacy and controlled access

;; ===================
;; CONSTANTS & ERRORS
;; ===================

(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-RECORD-NOT-FOUND (err u101))
(define-constant ERR-INVALID-INPUT (err u102))
(define-constant ERR-RECORD-EXISTS (err u103))
(define-constant ERR-EMERGENCY-ONLY (err u104))
(define-constant ERR-ACCESS-DENIED (err u105))

(define-constant CONTRACT-OWNER tx-sender)
(define-constant EMERGENCY-ACCESS-DURATION u144) ;; ~24 hours in blocks

;; ===================
;; DATA STORAGE
;; ===================

;; Patient health records storage
(define-map patient-records
    principal
    {
        medical-history: (string-ascii 500),
        current-medications: (string-ascii 300),
        allergies: (string-ascii 200),
        emergency-contact: (string-ascii 100),
        blood-type: (string-ascii 10),
        date-of-birth: (string-ascii 20),
        last-updated: uint,
        record-hash: (string-ascii 64),
        is-active: bool
    }
)

;; Emergency access tracking
(define-map emergency-access
    principal
    {
        granted-at: uint,
        granted-by: principal,
        expires-at: uint,
        reason: (string-ascii 200)
    }
)

;; Patient record versions for history
(define-map record-history
    {patient: principal, version: uint}
    {
        medical-history: (string-ascii 500),
        current-medications: (string-ascii 300),
        updated-at: uint,
        updated-by: principal
    }
)

;; Track record version numbers
(define-map patient-versions principal uint)

;; Authorized doctors per patient
(define-map patient-authorized-doctors
    {patient: principal, doctor: principal}
    {
        access-level: (string-ascii 20),
        granted-at: uint,
        expires-at: uint,
        is-active: bool
    }
)

;; ===================
;; PUBLIC FUNCTIONS
;; ===================

;; Create new patient record
(define-public (create-patient-record 
    (medical-history (string-ascii 500))
    (current-medications (string-ascii 300))
    (allergies (string-ascii 200))
    (emergency-contact (string-ascii 100))
    (blood-type (string-ascii 10))
    (date-of-birth (string-ascii 20))
    (record-hash (string-ascii 64))
  )
  (let (
    (patient tx-sender)
    (current-block stacks-block-height)
  )
    ;; Check if record already exists
    (asserts! (is-none (map-get? patient-records patient)) ERR-RECORD-EXISTS)
    
    ;; Validate inputs
    (asserts! (> (len medical-history) u0) ERR-INVALID-INPUT)
    (asserts! (> (len emergency-contact) u0) ERR-INVALID-INPUT)
    (asserts! (> (len blood-type) u0) ERR-INVALID-INPUT)
    
    ;; Create the record
    (map-set patient-records patient {
        medical-history: medical-history,
        current-medications: current-medications,
        allergies: allergies,
        emergency-contact: emergency-contact,
        blood-type: blood-type,
        date-of-birth: date-of-birth,
        last-updated: current-block,
        record-hash: record-hash,
        is-active: true
    })
    
    ;; Initialize version counter
    (map-set patient-versions patient u1)
    
    ;; Save initial version to history
    (map-set record-history {patient: patient, version: u1} {
        medical-history: medical-history,
        current-medications: current-medications,
        updated-at: current-block,
        updated-by: patient
    })
    
    (ok true)
  )
)

;; Update existing patient record
(define-public (update-patient-record 
    (medical-history (string-ascii 500))
    (current-medications (string-ascii 300))
    (allergies (string-ascii 200))
    (emergency-contact (string-ascii 100))
    (record-hash (string-ascii 64))
  )
  (let (
    (patient tx-sender)
    (current-block stacks-block-height)
    (existing-record (unwrap! (map-get? patient-records patient) ERR-RECORD-NOT-FOUND))
    (current-version (default-to u0 (map-get? patient-versions patient)))
    (new-version (+ current-version u1))
  )
    ;; Validate inputs
    (asserts! (> (len medical-history) u0) ERR-INVALID-INPUT)
    (asserts! (> (len emergency-contact) u0) ERR-INVALID-INPUT)
    
    ;; Update the record
    (map-set patient-records patient (merge existing-record {
        medical-history: medical-history,
        current-medications: current-medications,
        allergies: allergies,
        emergency-contact: emergency-contact,
        last-updated: current-block,
        record-hash: record-hash
    }))
    
    ;; Update version counter
    (map-set patient-versions patient new-version)
    
    ;; Save version to history
    (map-set record-history {patient: patient, version: new-version} {
        medical-history: medical-history,
        current-medications: current-medications,
        updated-at: current-block,
        updated-by: patient
    })
    
    (ok true)
  )
)

;; Authorize doctor access
(define-public (authorize-doctor 
    (doctor principal)
    (access-level (string-ascii 20))
    (duration-blocks uint)
  )
  (let (
    (patient tx-sender)
    (current-block stacks-block-height)
    (expires-at (+ current-block duration-blocks))
  )
    ;; Validate patient has a record
    (asserts! (is-some (map-get? patient-records patient)) ERR-RECORD-NOT-FOUND)
    
    ;; Set doctor authorization
    (map-set patient-authorized-doctors {patient: patient, doctor: doctor} {
        access-level: access-level,
        granted-at: current-block,
        expires-at: expires-at,
        is-active: true
    })
    
    (ok true)
  )
)

;; Revoke doctor access
(define-public (revoke-doctor-access (doctor principal))
  (let (
    (patient tx-sender)
    (auth-record (unwrap! (map-get? patient-authorized-doctors {patient: patient, doctor: doctor}) ERR-NOT-AUTHORIZED))
  )
    ;; Deactivate authorization
    (map-set patient-authorized-doctors {patient: patient, doctor: doctor} 
        (merge auth-record {is-active: false})
    )
    
    (ok true)
  )
)

;; Grant emergency access (can be called by medical professionals)
(define-public (grant-emergency-access 
    (patient principal)
    (reason (string-ascii 200))
  )
  (let (
    (current-block stacks-block-height)
    (expires-at (+ current-block EMERGENCY-ACCESS-DURATION))
  )
    ;; Only allow if patient record exists
    (asserts! (is-some (map-get? patient-records patient)) ERR-RECORD-NOT-FOUND)
    
    ;; Set emergency access
    (map-set emergency-access patient {
        granted-at: current-block,
        granted-by: tx-sender,
        expires-at: expires-at,
        reason: reason
    })
    
    (ok true)
  )
)

;; Deactivate patient record
(define-public (deactivate-record)
  (let (
    (patient tx-sender)
    (existing-record (unwrap! (map-get? patient-records patient) ERR-RECORD-NOT-FOUND))
  )
    ;; Update record to inactive
    (map-set patient-records patient (merge existing-record {is-active: false}))
    
    (ok true)
  )
)

;; ===================
;; READ-ONLY FUNCTIONS
;; ===================

;; Get patient record (with access control)
(define-read-only (get-patient-record (patient principal))
  (let (
    (caller tx-sender)
    (current-block stacks-block-height)
    (record (map-get? patient-records patient))
  )
    (match record
      some-record 
        (if (or 
            ;; Patient can access their own record
            (is-eq caller patient)
            ;; Check if caller is authorized doctor
            (is-authorized-doctor patient caller)
            ;; Check emergency access
            (has-emergency-access patient caller)
          )
          (some some-record)
          none
        )
      none
    )
  )
)

;; Get basic patient info (limited access)
(define-read-only (get-patient-basic-info (patient principal))
  (let (
    (record (map-get? patient-records patient))
  )
    (match record
      some-record (some {
        emergency-contact: (get emergency-contact some-record),
        blood-type: (get blood-type some-record),
        allergies: (get allergies some-record),
        is-active: (get is-active some-record)
      })
      none
    )
  )
)

;; Get patient record history
(define-read-only (get-patient-history (patient principal) (version uint))
  (if (is-eq tx-sender patient)
    (map-get? record-history {patient: patient, version: version})
    none
  )
)

;; Get current version number
(define-read-only (get-patient-version (patient principal))
  (default-to u0 (map-get? patient-versions patient))
)

;; Check if doctor is authorized
(define-read-only (is-doctor-authorized (patient principal) (doctor principal))
  (let (
    (auth-record (map-get? patient-authorized-doctors {patient: patient, doctor: doctor}))
    (current-block stacks-block-height)
  )
    (match auth-record
      some-auth 
        (and 
          (get is-active some-auth)
          (< current-block (get expires-at some-auth))
        )
      false
    )
  )
)

;; Get emergency access info
(define-read-only (get-emergency-access-info (patient principal))
  (let (
    (access-info (map-get? emergency-access patient))
    (current-block stacks-block-height)
  )
    (match access-info
      some-access
        (if (< current-block (get expires-at some-access))
          (some some-access)
          none
        )
      none
    )
  )
)

;; ===================
;; PRIVATE FUNCTIONS
;; ===================

;; Check if caller is authorized doctor
(define-private (is-authorized-doctor (patient principal) (caller principal))
  (let (
    (auth-record (map-get? patient-authorized-doctors {patient: patient, doctor: caller}))
    (current-block stacks-block-height)
  )
    (match auth-record
      some-auth 
        (and 
          (get is-active some-auth)
          (< current-block (get expires-at some-auth))
        )
      false
    )
  )
)

;; Check if caller has emergency access
(define-private (has-emergency-access (patient principal) (caller principal))
  (let (
    (access-info (map-get? emergency-access patient))
    (current-block stacks-block-height)
  )
    (match access-info
      some-access
        (and
          (is-eq (get granted-by some-access) caller)
          (< current-block (get expires-at some-access))
        )
      false
    )
  )
)
