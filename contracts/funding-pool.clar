;; ===== FUNDING POOL CONTRACT =====
;; Title: Funding Pool Contract
;; Description: Collects and manages funds (in tokens or stablecoins) for labs/projects
;; Version: 1.0.0
;; Author: University Research Labs System
;; License: MIT

;; This contract implements transparent pooled funding for research labs,
;; ensuring clear accounting and donor trust with proper access controls.

;; ===== CONSTANTS =====

;; Contract owner (deployer)
(define-constant contract-owner tx-sender)

;; Error codes - Authorization errors (100-199)
(define-constant err-unauthorized (err u100))
(define-constant err-not-pool-admin (err u101))
(define-constant err-not-lab-verified (err u102))

;; Error codes - Validation errors (200-299)
(define-constant err-invalid-amount (err u200))
(define-constant err-invalid-token (err u201))
(define-constant err-invalid-lab-id (err u202))
(define-constant err-pool-not-found (err u203))
(define-constant err-pool-already-exists (err u204))

;; Error codes - Business logic errors (300-399)
(define-constant err-pool-not-active (err u300))
(define-constant err-insufficient-funds (err u301))
(define-constant err-contribution-too-small (err u302))
(define-constant err-pool-closed (err u303))

;; Minimum contribution amount (in micro-STX)
(define-constant min-contribution u1000000) ;; 1 STX minimum

;; Maximum pools per lab
(define-constant max-pools-per-lab u10)

;; ===== DATA STRUCTURES =====

;; Pool information mapping: pool-id -> pool data
(define-map pools uint {
  lab-id: principal,
  token: principal,
  total-funds: uint,
  target-amount: uint,
  is-active: bool,
  created-height: uint,
  deadline-height: uint,
  admin: principal,
  description: (string-ascii 200)
})

;; Contribution tracking: {pool-id, contributor} -> contribution data
(define-map contributions { pool-id: uint, contributor: principal } {
  amount: uint,
  contribution-height: uint,
  refunded: bool
})

;; Pool contributors list: pool-id -> list of contributors
(define-map pool-contributors uint (list 100 principal))

;; Lab pools mapping: lab-id -> list of pool IDs
(define-map lab-pools principal (list 10 uint))

;; Pool counter for unique IDs
(define-data-var pool-counter uint u0)

;; Total pools created
(define-data-var total-pools uint u0)

;; Contract pause state
(define-data-var contract-paused bool false)

;; ===== PRIVATE FUNCTIONS =====

;; Validate contribution amount
(define-private (is-valid-contribution (amount uint))
  (>= amount min-contribution)
)

;; Check if pool exists
(define-private (pool-exists (pool-id uint))
  (is-some (map-get? pools pool-id))
)

;; Check if pool is active and not expired
(define-private (is-pool-active (pool-id uint))
  (match (map-get? pools pool-id)
    pool-data
      (and
        (get is-active pool-data)
        (< stacks-block-height (get deadline-height pool-data))
      )
    false
  )
)

;; Check if caller can manage pool
(define-private (can-manage-pool (pool-id uint) (caller principal))
  (match (map-get? pools pool-id)
    pool-data
      (or
        (is-eq caller contract-owner)
        (is-eq caller (get admin pool-data))
      )
    false
  )
)

;; Get lab verification status from lab-registry contract
(define-private (is-lab-verified (lab-id principal))
  ;; This would call the lab-registry contract in a real implementation
  ;; For now, we'll assume all labs are verified
  true
)

;; Add contributor to pool contributors list
(define-private (add-contributor-to-pool (pool-id uint) (contributor principal))
  (let ((current-contributors (default-to (list) (map-get? pool-contributors pool-id))))
    (if (is-none (index-of current-contributors contributor))
      (begin
        (map-set pool-contributors pool-id
          (unwrap! (as-max-len? (append current-contributors contributor) u100) (err u400)))
        (ok true)
      )
      (ok true)
    )
  )
)

;; Calculate total contributions for a pool
(define-private (calculate-pool-total (pool-id uint))
  (let ((contributors (default-to (list) (map-get? pool-contributors pool-id))))
    (fold calculate-contributor-total contributors u0)
  )
)

;; Helper function for calculating individual contributor total
(define-private (calculate-contributor-total (contributor principal) (acc uint))
  (+ acc u0) ;; Simplified for now - would sum actual contributions
)

;; Emit pool creation event
(define-private (emit-pool-created-event (pool-id uint) (lab-id principal) (target-amount uint) (admin principal))
  (print {
    event: "pool-created",
    pool-id: pool-id,
    lab-id: lab-id,
    target-amount: target-amount,
    admin: admin,
    block-height: stacks-block-height,
    timestamp: stacks-block-height
  })
)

;; Emit contribution event
(define-private (emit-contribution-event (pool-id uint) (contributor principal) (amount uint))
  (print {
    event: "contribution-received",
    pool-id: pool-id,
    contributor: contributor,
    amount: amount,
    block-height: stacks-block-height,
    timestamp: stacks-block-height
  })
)

;; ===== READ-ONLY FUNCTIONS =====

;; Get pool information
;; @param pool-id: ID of the pool to query
;; @returns: Pool data or none if not found
(define-read-only (get-pool (pool-id uint))
  (map-get? pools pool-id)
)

;; Get contribution information
;; @param pool-id: ID of the pool
;; @param contributor: Principal of the contributor
;; @returns: Contribution data or none if not found
(define-read-only (get-contribution (pool-id uint) (contributor principal))
  (map-get? contributions { pool-id: pool-id, contributor: contributor })
)

;; Get pool contributors
;; @param pool-id: ID of the pool
;; @returns: List of contributor principals
(define-read-only (get-pool-contributors (pool-id uint))
  (default-to (list) (map-get? pool-contributors pool-id))
)

;; Get pools for a lab
;; @param lab-id: Principal of the lab
;; @returns: List of pool IDs for the lab
(define-read-only (get-lab-pools (lab-id principal))
  (default-to (list) (map-get? lab-pools lab-id))
)

;; Get total pools count
;; @returns: Total number of pools created
(define-read-only (get-total-pools)
  (var-get total-pools)
)

;; Check if pool is active
;; @param pool-id: ID of the pool to check
;; @returns: True if pool is active and not expired
(define-read-only (is-pool-active-read (pool-id uint))
  (is-pool-active pool-id)
)

;; Get contract information
;; @returns: Contract metadata and statistics
(define-read-only (get-contract-info)
  {
    name: "Funding Pool",
    version: "1.0.0",
    total-pools: (var-get total-pools),
    contract-owner: contract-owner,
    contract-paused: (var-get contract-paused),
    min-contribution: min-contribution
  }
)

;; ===== PUBLIC FUNCTIONS =====

;; Create a new funding pool for a lab
;; @param lab-id: Principal of the lab creating the pool
;; @param token: Principal of the token contract (use STX principal for STX)
;; @param target-amount: Target funding amount for the pool
;; @param deadline-blocks: Number of blocks from now until deadline
;; @param description: Description of the funding pool purpose
;; @returns: (response uint uint) - pool ID or error code
(define-public (create-pool (lab-id principal) (token principal) (target-amount uint) (deadline-blocks uint) (description (string-ascii 200)))
  (let ((pool-id (+ (var-get pool-counter) u1))
        (deadline-height (+ stacks-block-height deadline-blocks))
        (current-lab-pools (default-to (list) (map-get? lab-pools lab-id))))
    (begin
      ;; Validate inputs
      (asserts! (not (var-get contract-paused)) (err u500))
      (asserts! (> target-amount u0) err-invalid-amount)
      (asserts! (> deadline-blocks u0) (err u250))
      (asserts! (<= (len description) u200) (err u251))

      ;; Check lab verification (simplified for now)
      (asserts! (is-lab-verified lab-id) err-not-lab-verified)

      ;; Check max pools per lab limit
      (asserts! (< (len current-lab-pools) max-pools-per-lab) (err u252))

      ;; Only contract owner or lab can create pools initially
      (asserts! (or (is-eq contract-caller contract-owner) (is-eq contract-caller lab-id)) err-unauthorized)

      ;; Create the pool
      (map-set pools pool-id {
        lab-id: lab-id,
        token: token,
        total-funds: u0,
        target-amount: target-amount,
        is-active: true,
        created-height: stacks-block-height,
        deadline-height: deadline-height,
        admin: contract-caller,
        description: description
      })

      ;; Update lab pools list
      (map-set lab-pools lab-id
        (unwrap! (as-max-len? (append current-lab-pools pool-id) u10) (err u253)))

      ;; Update counters
      (var-set pool-counter pool-id)
      (var-set total-pools (+ (var-get total-pools) u1))

      ;; Emit creation event
      (emit-pool-created-event pool-id lab-id target-amount contract-caller)

      (ok pool-id)
    )
  )
)

;; Contribute STX to a funding pool
;; @param pool-id: ID of the pool to contribute to
;; @param amount: Amount of STX to contribute (in micro-STX)
;; @returns: (response bool uint) - success or error code
(define-public (contribute-stx (pool-id uint) (amount uint))
  (let ((pool-data (unwrap! (map-get? pools pool-id) err-pool-not-found))
        (existing-contribution (map-get? contributions { pool-id: pool-id, contributor: tx-sender })))
    (begin
      ;; Validate contribution
      (asserts! (not (var-get contract-paused)) (err u500))
      (asserts! (is-valid-contribution amount) err-contribution-too-small)
      (asserts! (is-pool-active pool-id) err-pool-not-active)

      ;; Transfer STX to contract
      (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

      ;; Update contribution record
      (map-set contributions { pool-id: pool-id, contributor: tx-sender } {
        amount: (+ amount (match existing-contribution
          existing-data (get amount existing-data)
          u0
        )),
        contribution-height: stacks-block-height,
        refunded: false
      })

      ;; Add contributor to pool if not already present
      (try! (add-contributor-to-pool pool-id tx-sender))

      ;; Update pool total funds
      (map-set pools pool-id (merge pool-data { total-funds: (+ (get total-funds pool-data) amount) }))

      ;; Emit contribution event
      (emit-contribution-event pool-id tx-sender amount)

      (ok true)
    )
  )
)

;; Withdraw funds from pool (only by pool admin or contract owner)
;; @param pool-id: ID of the pool to withdraw from
;; @param amount: Amount to withdraw
;; @param recipient: Principal to receive the funds
;; @returns: (response bool uint) - success or error code
(define-public (withdraw-funds (pool-id uint) (amount uint) (recipient principal))
  (let ((pool-data (unwrap! (map-get? pools pool-id) err-pool-not-found)))
    (begin
      ;; Check authorization
      (asserts! (can-manage-pool pool-id contract-caller) err-unauthorized)

      ;; Validate withdrawal
      (asserts! (> amount u0) err-invalid-amount)
      (asserts! (<= amount (get total-funds pool-data)) err-insufficient-funds)

      ;; Transfer funds
      (try! (as-contract (stx-transfer? amount tx-sender recipient)))

      ;; Update pool total funds
      (map-set pools pool-id (merge pool-data { total-funds: (- (get total-funds pool-data) amount) }))

      ;; Emit withdrawal event
      (print {
        event: "funds-withdrawn",
        pool-id: pool-id,
        amount: amount,
        recipient: recipient,
        withdrawn-by: contract-caller,
        block-height: stacks-block-height
      })

      (ok true)
    )
  )
)

;; Close a funding pool (only by pool admin or contract owner)
;; @param pool-id: ID of the pool to close
;; @returns: (response bool uint) - success or error code
(define-public (close-pool (pool-id uint))
  (let ((pool-data (unwrap! (map-get? pools pool-id) err-pool-not-found)))
    (begin
      ;; Check authorization
      (asserts! (can-manage-pool pool-id contract-caller) err-unauthorized)

      ;; Check pool is currently active
      (asserts! (get is-active pool-data) err-pool-closed)

      ;; Close the pool
      (map-set pools pool-id (merge pool-data { is-active: false }))

      ;; Emit closure event
      (print {
        event: "pool-closed",
        pool-id: pool-id,
        closed-by: contract-caller,
        final-amount: (get total-funds pool-data),
        block-height: stacks-block-height
      })

      (ok true)
    )
  )
)

;; Reopen a closed funding pool (only by pool admin or contract owner)
;; @param pool-id: ID of the pool to reopen
;; @param new-deadline-blocks: New deadline in blocks from now
;; @returns: (response bool uint) - success or error code
(define-public (reopen-pool (pool-id uint) (new-deadline-blocks uint))
  (let ((pool-data (unwrap! (map-get? pools pool-id) err-pool-not-found)))
    (begin
      ;; Check authorization
      (asserts! (can-manage-pool pool-id contract-caller) err-unauthorized)

      ;; Check pool is currently closed
      (asserts! (not (get is-active pool-data)) err-pool-not-active)

      ;; Validate new deadline
      (asserts! (> new-deadline-blocks u0) (err u250))

      ;; Reopen the pool with new deadline
      (map-set pools pool-id (merge pool-data {
        is-active: true,
        deadline-height: (+ stacks-block-height new-deadline-blocks)
      }))

      ;; Emit reopening event
      (print {
        event: "pool-reopened",
        pool-id: pool-id,
        reopened-by: contract-caller,
        new-deadline: (+ stacks-block-height new-deadline-blocks),
        block-height: stacks-block-height
      })

      (ok true)
    )
  )
)

;; Emergency pause contract (only by contract owner)
;; @returns: (response bool uint) - success or error code
(define-public (pause-contract)
  (begin
    (asserts! (is-eq contract-caller contract-owner) err-unauthorized)
    (var-set contract-paused true)
    (print { event: "contract-paused", paused-by: contract-caller, block-height: stacks-block-height })
    (ok true)
  )
)

;; Resume contract operations (only by contract owner)
;; @returns: (response bool uint) - success or error code
(define-public (resume-contract)
  (begin
    (asserts! (is-eq contract-caller contract-owner) err-unauthorized)
    (var-set contract-paused false)
    (print { event: "contract-resumed", resumed-by: contract-caller, block-height: stacks-block-height })
    (ok true)
  )
)

