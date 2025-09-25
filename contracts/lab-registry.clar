;; ===== LAB REGISTRY CONTRACT =====
;; Title: Lab Registry Contract
;; Description: Maintains a verified on-chain registry of research labs eligible for funding and governance participation
;; Version: 1.0.0
;; Author: University Research Labs System
;; License: MIT

;; This contract implements a foundational registry system for university research labs,
;; ensuring only accredited labs can participate in the funding and governance ecosystem.

;; ===== CONSTANTS =====

;; Contract owner (deployer)
(define-constant contract-owner tx-sender)

;; Error codes - Authorization errors (100-199)
(define-constant err-unauthorized (err u100))
(define-constant err-not-lab-admin (err u101))

;; Error codes - Validation errors (200-299)
(define-constant err-invalid-lab-name (err u200))
(define-constant err-invalid-university (err u201))
(define-constant err-invalid-metadata (err u202))
(define-constant err-lab-already-exists (err u203))
(define-constant err-lab-not-found (err u204))

;; Error codes - Business logic errors (300-399)
(define-constant err-lab-not-verified (err u300))
(define-constant err-lab-already-verified (err u301))

;; Maximum string lengths for validation
(define-constant max-lab-name-length u100)
(define-constant max-university-length u100)
(define-constant max-metadata-length u500)

;; ===== DATA STRUCTURES =====

;; Main lab registry mapping: principal -> lab data
(define-map labs principal {
  name: (string-ascii 100),
  university: (string-ascii 100),
  verified: bool,
  metadata: (string-ascii 500),
  registration-height: uint,
  admin: principal
})

;; Lab admin mapping for access control
(define-map lab-admins principal principal)

;; Lab verification status tracking
(define-map verification-requests principal {
  requested-by: principal,
  request-height: uint,
  approved: bool
})

;; Counter for total registered labs
(define-data-var total-labs uint u0)

;; ===== PRIVATE FUNCTIONS =====

;; Validate lab name length and content
(define-private (is-valid-lab-name (name (string-ascii 100)))
  (and
    (> (len name) u0)
    (<= (len name) max-lab-name-length)
  )
)

;; Validate university name length and content
(define-private (is-valid-university (university (string-ascii 100)))
  (and
    (> (len university) u0)
    (<= (len university) max-university-length)
  )
)

;; Validate metadata length
(define-private (is-valid-metadata (metadata (string-ascii 500)))
  (<= (len metadata) max-metadata-length)
)

;; Check if caller is authorized to manage a specific lab
(define-private (is-lab-admin (lab-id principal) (caller principal))
  (match (map-get? labs lab-id)
    lab-data (is-eq (get admin lab-data) caller)
    false
  )
)

;; Check if lab exists in registry
(define-private (lab-exists (lab-id principal))
  (is-some (map-get? labs lab-id))
)

;; Emit lab registration event
(define-private (emit-lab-registered-event (lab-id principal) (lab-name (string-ascii 100)) (university (string-ascii 100)) (admin principal))
  (print {
    event: "lab-registered",
    lab-id: lab-id,
    lab-name: lab-name,
    university: university,
    admin: admin,
    block-height: stacks-block-height,
    timestamp: stacks-block-height
  })
)

;; Emit lab verification event
(define-private (emit-lab-verified-event (lab-id principal) (verified-by principal))
  (print {
    event: "lab-verified",
    lab-id: lab-id,
    verified-by: verified-by,
    block-height: stacks-block-height,
    timestamp: stacks-block-height
  })
)

;; ===== READ-ONLY FUNCTIONS =====

;; Get lab information by lab ID
;; @param lab-id: Principal address of the lab
;; @returns: Lab data or none if not found
(define-read-only (get-lab (lab-id principal))
  (map-get? labs lab-id)
)

;; Check if a lab is verified
;; @param lab-id: Principal address of the lab
;; @returns: True if lab exists and is verified, false otherwise
(define-read-only (is-lab-verified (lab-id principal))
  (match (map-get? labs lab-id)
    lab-data (get verified lab-data)
    false
  )
)

;; Get lab admin for a specific lab
;; @param lab-id: Principal address of the lab
;; @returns: Admin principal or none if lab not found
(define-read-only (get-lab-admin (lab-id principal))
  (match (map-get? labs lab-id)
    lab-data (some (get admin lab-data))
    none
  )
)

;; Get total number of registered labs
;; @returns: Total count of registered labs
(define-read-only (get-total-labs)
  (var-get total-labs)
)

;; Check if caller can manage a specific lab
;; @param lab-id: Principal address of the lab
;; @param caller: Principal to check authorization for
;; @returns: True if caller is authorized, false otherwise
(define-read-only (can-manage-lab (lab-id principal) (caller principal))
  (or
    (is-eq caller contract-owner)
    (is-lab-admin lab-id caller)
  )
)

;; Get contract information
;; @returns: Contract metadata and statistics
(define-read-only (get-contract-info)
  {
    name: "Lab Registry",
    version: "1.0.0",
    total-labs: (var-get total-labs),
    contract-owner: contract-owner
  }
)

;; ===== PUBLIC FUNCTIONS =====

;; Register a new research lab in the registry
;; @param lab-id: Principal address that will represent the lab
;; @param lab-name: Name of the research lab
;; @param university: University the lab belongs to
;; @param metadata: Additional metadata about the lab (research focus, contact info, etc.)
;; @param admin: Principal who will be the admin for this lab
;; @returns: (response bool uint) - success or error code
(define-public (register-lab (lab-id principal) (lab-name (string-ascii 100)) (university (string-ascii 100)) (metadata (string-ascii 500)) (admin principal))
  (begin
    ;; Validate inputs
    (asserts! (is-valid-lab-name lab-name) err-invalid-lab-name)
    (asserts! (is-valid-university university) err-invalid-university)
    (asserts! (is-valid-metadata metadata) err-invalid-metadata)
    (asserts! (not (lab-exists lab-id)) err-lab-already-exists)

    ;; Only contract owner can register new labs initially
    (asserts! (is-eq contract-caller contract-owner) err-unauthorized)

    ;; Register the lab
    (map-set labs lab-id {
      name: lab-name,
      university: university,
      verified: false,
      metadata: metadata,
      registration-height: stacks-block-height,
      admin: admin
    })

    ;; Set lab admin mapping
    (map-set lab-admins lab-id admin)

    ;; Update total labs counter
    (var-set total-labs (+ (var-get total-labs) u1))

    ;; Emit registration event
    (emit-lab-registered-event lab-id lab-name university admin)

    (ok true)
  )
)

;; Update lab information (only by lab admin or contract owner)
;; @param lab-id: Principal address of the lab to update
;; @param lab-name: New name for the lab
;; @param university: New university for the lab
;; @param metadata: New metadata for the lab
;; @returns: (response bool uint) - success or error code
(define-public (update-lab-info (lab-id principal) (lab-name (string-ascii 100)) (university (string-ascii 100)) (metadata (string-ascii 500)))
  (let ((existing-lab (unwrap! (map-get? labs lab-id) err-lab-not-found)))
    (begin
      ;; Validate inputs
      (asserts! (is-valid-lab-name lab-name) err-invalid-lab-name)
      (asserts! (is-valid-university university) err-invalid-university)
      (asserts! (is-valid-metadata metadata) err-invalid-metadata)

      ;; Check authorization
      (asserts! (can-manage-lab lab-id contract-caller) err-unauthorized)

      ;; Update lab information (preserve verification status and admin)
      (map-set labs lab-id {
        name: lab-name,
        university: university,
        verified: (get verified existing-lab),
        metadata: metadata,
        registration-height: (get registration-height existing-lab),
        admin: (get admin existing-lab)
      })

      ;; Emit update event
      (print {
        event: "lab-updated",
        lab-id: lab-id,
        updated-by: contract-caller,
        block-height: stacks-block-height
      })

      (ok true)
    )
  )
)

;; Verify a lab (only by contract owner)
;; @param lab-id: Principal address of the lab to verify
;; @returns: (response bool uint) - success or error code
(define-public (verify-lab (lab-id principal))
  (let ((existing-lab (unwrap! (map-get? labs lab-id) err-lab-not-found)))
    (begin
      ;; Only contract owner can verify labs
      (asserts! (is-eq contract-caller contract-owner) err-unauthorized)

      ;; Check if lab is already verified
      (asserts! (not (get verified existing-lab)) err-lab-already-verified)

      ;; Update verification status
      (map-set labs lab-id (merge existing-lab { verified: true }))

      ;; Record verification request
      (map-set verification-requests lab-id {
        requested-by: contract-caller,
        request-height: stacks-block-height,
        approved: true
      })

      ;; Emit verification event
      (emit-lab-verified-event lab-id contract-caller)

      (ok true)
    )
  )
)

;; Revoke lab verification (only by contract owner)
;; @param lab-id: Principal address of the lab to revoke verification
;; @returns: (response bool uint) - success or error code
(define-public (revoke-lab-verification (lab-id principal))
  (let ((existing-lab (unwrap! (map-get? labs lab-id) err-lab-not-found)))
    (begin
      ;; Only contract owner can revoke verification
      (asserts! (is-eq contract-caller contract-owner) err-unauthorized)

      ;; Check if lab is currently verified
      (asserts! (get verified existing-lab) err-lab-not-verified)

      ;; Update verification status
      (map-set labs lab-id (merge existing-lab { verified: false }))

      ;; Emit revocation event
      (print {
        event: "lab-verification-revoked",
        lab-id: lab-id,
        revoked-by: contract-caller,
        block-height: stacks-block-height
      })

      (ok true)
    )
  )
)

;; Transfer lab admin rights (only by current admin or contract owner)
;; @param lab-id: Principal address of the lab
;; @param new-admin: Principal who will become the new admin
;; @returns: (response bool uint) - success or error code
(define-public (transfer-lab-admin (lab-id principal) (new-admin principal))
  (let ((existing-lab (unwrap! (map-get? labs lab-id) err-lab-not-found)))
    (begin
      ;; Check authorization (current admin or contract owner)
      (asserts! (can-manage-lab lab-id contract-caller) err-unauthorized)

      ;; Update lab admin
      (map-set labs lab-id (merge existing-lab { admin: new-admin }))

      ;; Update admin mapping
      (map-set lab-admins lab-id new-admin)

      ;; Emit admin transfer event
      (print {
        event: "lab-admin-transferred",
        lab-id: lab-id,
        old-admin: (get admin existing-lab),
        new-admin: new-admin,
        transferred-by: contract-caller,
        block-height: stacks-block-height
      })

      (ok true)
    )
  )
)

;; Remove a lab from the registry (only by contract owner)
;; @param lab-id: Principal address of the lab to remove
;; @returns: (response bool uint) - success or error code
(define-public (remove-lab (lab-id principal))
  (let ((existing-lab (unwrap! (map-get? labs lab-id) err-lab-not-found)))
    (begin
      ;; Only contract owner can remove labs
      (asserts! (is-eq contract-caller contract-owner) err-unauthorized)

      ;; Remove lab from registry
      (map-delete labs lab-id)
      (map-delete lab-admins lab-id)
      (map-delete verification-requests lab-id)

      ;; Update total labs counter
      (var-set total-labs (- (var-get total-labs) u1))

      ;; Emit removal event
      (print {
        event: "lab-removed",
        lab-id: lab-id,
        removed-by: contract-caller,
        block-height: stacks-block-height
      })

      (ok true)
    )
  )
)

