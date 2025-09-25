;; ===== MILESTONE ESCROW CONTRACT =====
;; Title: Milestone Escrow Contract
;; Description: Releases funds to labs/projects based on verified milestone completion
;; Version: 1.0.0
;; Author: University Research Labs System
;; License: MIT

;; This contract implements milestone-based fund release system ensuring accountability
;; by releasing funds only when predefined research outcomes are validated by evaluators.

;; ===== CONSTANTS =====

;; Contract owner (deployer)
(define-constant contract-owner tx-sender)

;; Error codes - Authorization errors (100-199)
(define-constant err-unauthorized (err u100))
(define-constant err-not-evaluator (err u101))
(define-constant err-not-milestone-creator (err u102))

;; Error codes - Validation errors (200-299)
(define-constant err-invalid-amount (err u200))
(define-constant err-invalid-description (err u201))
(define-constant err-invalid-pool-id (err u202))
(define-constant err-milestone-not-found (err u203))
(define-constant err-milestone-already-exists (err u204))

;; Error codes - Business logic errors (300-399)
(define-constant err-milestone-already-approved (err u300))
(define-constant err-milestone-not-approved (err u301))
(define-constant err-insufficient-escrow-funds (err u302))
(define-constant err-funds-already-released (err u303))
(define-constant err-milestone-expired (err u304))

;; Maximum description length
(define-constant max-description-length u500)

;; Maximum evaluators per milestone
(define-constant max-evaluators u10)

;; Minimum approval threshold (percentage)
(define-constant min-approval-threshold u60) ;; 60%

;; ===== DATA STRUCTURES =====

;; Milestone information mapping: milestone-id -> milestone data
(define-map milestones uint {
  pool-id: uint,
  description: (string-ascii 500),
  amount: uint,
  approved: bool,
  funds-released: bool,
  created-height: uint,
  deadline-height: uint,
  creator: principal,
  required-approvals: uint,
  current-approvals: uint
})

;; Evaluator approvals: {milestone-id, evaluator} -> approval data
(define-map approvals { milestone-id: uint, evaluator: principal } {
  approved: bool,
  approval-height: uint,
  comments: (string-ascii 200)
})

;; Authorized evaluators: evaluator -> authorization data
(define-map authorized-evaluators principal {
  authorized: bool,
  authorized-by: principal,
  authorization-height: uint,
  specialization: (string-ascii 100)
})

;; Milestone evaluators: milestone-id -> list of assigned evaluators
(define-map milestone-evaluators uint (list 10 principal))

;; Pool milestones: pool-id -> list of milestone IDs
(define-map pool-milestones uint (list 50 uint))

;; Escrow funds: milestone-id -> escrowed amount
(define-map escrow-funds uint uint)

;; Milestone counter for unique IDs
(define-data-var milestone-counter uint u0)

;; Total milestones created
(define-data-var total-milestones uint u0)

;; Contract pause state
(define-data-var contract-paused bool false)

;; ===== PRIVATE FUNCTIONS =====

;; Validate milestone description
(define-private (is-valid-description (description (string-ascii 500)))
  (and
    (> (len description) u0)
    (<= (len description) max-description-length)
  )
)

;; Check if milestone exists
(define-private (milestone-exists (milestone-id uint))
  (is-some (map-get? milestones milestone-id))
)

;; Check if milestone is expired
(define-private (is-milestone-expired (milestone-id uint))
  (match (map-get? milestones milestone-id)
    milestone-data (> stacks-block-height (get deadline-height milestone-data))
    true
  )
)

;; Check if evaluator is authorized
(define-private (is-authorized-evaluator (evaluator principal))
  (match (map-get? authorized-evaluators evaluator)
    evaluator-data (get authorized evaluator-data)
    false
  )
)

;; Check if evaluator is assigned to milestone
(define-private (is-evaluator-assigned (milestone-id uint) (evaluator principal))
  (let ((assigned-evaluators (default-to (list) (map-get? milestone-evaluators milestone-id))))
    (is-some (index-of assigned-evaluators evaluator))
  )
)

;; Calculate approval percentage
(define-private (calculate-approval-percentage (milestone-id uint))
  (match (map-get? milestones milestone-id)
    milestone-data
      (let ((required (get required-approvals milestone-data))
            (current (get current-approvals milestone-data)))
        (if (> required u0)
          (/ (* current u100) required)
          u0
        )
      )
    u0
  )
)

;; Check if milestone has enough approvals
(define-private (has-sufficient-approvals (milestone-id uint))
  (>= (calculate-approval-percentage milestone-id) min-approval-threshold)
)

;; Add evaluator to milestone
(define-private (add-evaluator-to-milestone (milestone-id uint) (evaluator principal))
  (let ((current-evaluators (default-to (list) (map-get? milestone-evaluators milestone-id))))
    (if (is-none (index-of current-evaluators evaluator))
      (begin
        (map-set milestone-evaluators milestone-id
          (unwrap! (as-max-len? (append current-evaluators evaluator) u10) (err u400)))
        (ok true)
      )
      (ok true)
    )
  )
)

;; Emit milestone creation event
(define-private (emit-milestone-created-event (milestone-id uint) (pool-id uint) (amount uint) (creator principal))
  (print {
    event: "milestone-created",
    milestone-id: milestone-id,
    pool-id: pool-id,
    amount: amount,
    creator: creator,
    block-height: stacks-block-height,
    timestamp: stacks-block-height
  })
)

;; Emit milestone approval event
(define-private (emit-milestone-approved-event (milestone-id uint) (evaluator principal))
  (print {
    event: "milestone-approved",
    milestone-id: milestone-id,
    evaluator: evaluator,
    block-height: stacks-block-height,
    timestamp: stacks-block-height
  })
)

;; Emit funds release event
(define-private (emit-funds-released-event (milestone-id uint) (pool-id uint) (amount uint) (recipient principal))
  (print {
    event: "funds-released",
    milestone-id: milestone-id,
    pool-id: pool-id,
    amount: amount,
    recipient: recipient,
    block-height: stacks-block-height,
    timestamp: stacks-block-height
  })
)

;; ===== READ-ONLY FUNCTIONS =====

;; Get milestone information
;; @param milestone-id: ID of the milestone to query
;; @returns: Milestone data or none if not found
(define-read-only (get-milestone (milestone-id uint))
  (map-get? milestones milestone-id)
)

;; Get approval information
;; @param milestone-id: ID of the milestone
;; @param evaluator: Principal of the evaluator
;; @returns: Approval data or none if not found
(define-read-only (get-approval (milestone-id uint) (evaluator principal))
  (map-get? approvals { milestone-id: milestone-id, evaluator: evaluator })
)

;; Get milestone evaluators
;; @param milestone-id: ID of the milestone
;; @returns: List of assigned evaluator principals
(define-read-only (get-milestone-evaluators (milestone-id uint))
  (default-to (list) (map-get? milestone-evaluators milestone-id))
)

;; Get pool milestones
;; @param pool-id: ID of the pool
;; @returns: List of milestone IDs for the pool
(define-read-only (get-pool-milestones (pool-id uint))
  (default-to (list) (map-get? pool-milestones pool-id))
)

;; Get escrow funds for milestone
;; @param milestone-id: ID of the milestone
;; @returns: Amount of funds in escrow
(define-read-only (get-escrow-funds (milestone-id uint))
  (default-to u0 (map-get? escrow-funds milestone-id))
)

;; Check if evaluator is authorized
;; @param evaluator: Principal to check
;; @returns: True if evaluator is authorized
(define-read-only (is-evaluator-authorized (evaluator principal))
  (is-authorized-evaluator evaluator)
)

;; Get milestone approval status
;; @param milestone-id: ID of the milestone
;; @returns: Approval percentage and status
(define-read-only (get-milestone-approval-status (milestone-id uint))
  (let ((percentage (calculate-approval-percentage milestone-id))
        (sufficient (has-sufficient-approvals milestone-id)))
    {
      approval-percentage: percentage,
      has-sufficient-approvals: sufficient,
      required-threshold: min-approval-threshold
    }
  )
)

;; Get total milestones count
;; @returns: Total number of milestones created
(define-read-only (get-total-milestones)
  (var-get total-milestones)
)

;; Get contract information
;; @returns: Contract metadata and statistics
(define-read-only (get-contract-info)
  {
    name: "Milestone Escrow",
    version: "1.0.0",
    total-milestones: (var-get total-milestones),
    contract-owner: contract-owner,
    contract-paused: (var-get contract-paused),
    min-approval-threshold: min-approval-threshold
  }
)

;; ===== PUBLIC FUNCTIONS =====

;; Authorize an evaluator (only by contract owner)
;; @param evaluator: Principal to authorize as evaluator
;; @param specialization: Area of expertise for the evaluator
;; @returns: (response bool uint) - success or error code
(define-public (authorize-evaluator (evaluator principal) (specialization (string-ascii 100)))
  (begin
    ;; Only contract owner can authorize evaluators
    (asserts! (is-eq contract-caller contract-owner) err-unauthorized)
    (asserts! (not (var-get contract-paused)) (err u500))
    (asserts! (<= (len specialization) u100) (err u252))

    ;; Authorize the evaluator
    (map-set authorized-evaluators evaluator {
      authorized: true,
      authorized-by: contract-caller,
      authorization-height: stacks-block-height,
      specialization: specialization
    })

    ;; Emit authorization event
    (print {
      event: "evaluator-authorized",
      evaluator: evaluator,
      specialization: specialization,
      authorized-by: contract-caller,
      block-height: stacks-block-height
    })

    (ok true)
  )
)

;; Revoke evaluator authorization (only by contract owner)
;; @param evaluator: Principal to revoke authorization from
;; @returns: (response bool uint) - success or error code
(define-public (revoke-evaluator (evaluator principal))
  (begin
    ;; Only contract owner can revoke evaluators
    (asserts! (is-eq contract-caller contract-owner) err-unauthorized)

    ;; Check if evaluator is currently authorized
    (asserts! (is-authorized-evaluator evaluator) err-not-evaluator)

    ;; Revoke authorization
    (map-delete authorized-evaluators evaluator)

    ;; Emit revocation event
    (print {
      event: "evaluator-revoked",
      evaluator: evaluator,
      revoked-by: contract-caller,
      block-height: stacks-block-height
    })

    (ok true)
  )
)

;; Create a new milestone with escrow
;; @param pool-id: ID of the funding pool this milestone belongs to
;; @param description: Description of the milestone requirements
;; @param amount: Amount of funds to escrow for this milestone
;; @param deadline-blocks: Number of blocks from now until deadline
;; @param evaluators: List of evaluators assigned to this milestone
;; @returns: (response uint uint) - milestone ID or error code
(define-public (create-milestone (pool-id uint) (description (string-ascii 500)) (amount uint) (deadline-blocks uint) (evaluators (list 10 principal)))
  (let ((milestone-id (+ (var-get milestone-counter) u1))
        (deadline-height (+ stacks-block-height deadline-blocks))
        (current-pool-milestones (default-to (list) (map-get? pool-milestones pool-id))))
    (begin
      ;; Validate inputs
      (asserts! (not (var-get contract-paused)) (err u500))
      (asserts! (is-valid-description description) err-invalid-description)
      (asserts! (> amount u0) err-invalid-amount)
      (asserts! (> deadline-blocks u0) (err u250))
      (asserts! (<= (len evaluators) max-evaluators) (err u251))

      ;; Validate all evaluators are authorized
      (asserts! (is-eq (len (filter is-authorized-evaluator evaluators)) (len evaluators)) err-not-evaluator)

      ;; Transfer funds to escrow
      (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

      ;; Create the milestone
      (map-set milestones milestone-id {
        pool-id: pool-id,
        description: description,
        amount: amount,
        approved: false,
        funds-released: false,
        created-height: stacks-block-height,
        deadline-height: deadline-height,
        creator: tx-sender,
        required-approvals: (len evaluators),
        current-approvals: u0
      })

      ;; Set escrow funds
      (map-set escrow-funds milestone-id amount)

      ;; Assign evaluators to milestone
      (map-set milestone-evaluators milestone-id evaluators)

      ;; Update pool milestones list
      (map-set pool-milestones pool-id
        (unwrap! (as-max-len? (append current-pool-milestones milestone-id) u50) (err u253)))

      ;; Update counters
      (var-set milestone-counter milestone-id)
      (var-set total-milestones (+ (var-get total-milestones) u1))

      ;; Emit creation event
      (emit-milestone-created-event milestone-id pool-id amount tx-sender)

      (ok milestone-id)
    )
  )
)

;; Submit milestone approval (only by assigned evaluators)
;; @param milestone-id: ID of the milestone to approve
;; @param approved: Whether the milestone is approved or rejected
;; @param comments: Comments about the evaluation
;; @returns: (response bool uint) - success or error code
(define-public (submit-approval (milestone-id uint) (approved bool) (comments (string-ascii 200)))
  (let ((milestone-data (unwrap! (map-get? milestones milestone-id) err-milestone-not-found)))
    (begin
      ;; Validate inputs
      (asserts! (not (var-get contract-paused)) (err u500))
      (asserts! (<= (len comments) u200) (err u252))

      ;; Check if evaluator is assigned to this milestone
      (asserts! (is-evaluator-assigned milestone-id contract-caller) err-not-evaluator)

      ;; Check if milestone is not expired
      (asserts! (not (is-milestone-expired milestone-id)) err-milestone-expired)

      ;; Check if evaluator hasn't already submitted approval
      (asserts! (is-none (map-get? approvals { milestone-id: milestone-id, evaluator: contract-caller })) err-milestone-already-approved)

      ;; Submit approval
      (map-set approvals { milestone-id: milestone-id, evaluator: contract-caller } {
        approved: approved,
        approval-height: stacks-block-height,
        comments: comments
      })

      ;; Update milestone approval count if approved
      (if approved
        (map-set milestones milestone-id
          (merge milestone-data { current-approvals: (+ (get current-approvals milestone-data) u1) }))
        true
      )

      ;; Check if milestone now has sufficient approvals
      (let ((updated-milestone (unwrap! (map-get? milestones milestone-id) err-milestone-not-found)))
        (if (and approved (has-sufficient-approvals milestone-id))
          (map-set milestones milestone-id (merge updated-milestone { approved: true }))
          true
        )
      )

      ;; Emit approval event
      (emit-milestone-approved-event milestone-id contract-caller)

      (ok true)
    )
  )
)

;; Release funds for approved milestone
;; @param milestone-id: ID of the milestone to release funds for
;; @param recipient: Principal to receive the funds
;; @returns: (response bool uint) - success or error code
(define-public (release-funds (milestone-id uint) (recipient principal))
  (let ((milestone-data (unwrap! (map-get? milestones milestone-id) err-milestone-not-found))
        (escrow-amount (get-escrow-funds milestone-id)))
    (begin
      ;; Check if milestone is approved
      (asserts! (get approved milestone-data) err-milestone-not-approved)

      ;; Check if funds haven't been released already
      (asserts! (not (get funds-released milestone-data)) err-funds-already-released)

      ;; Check if there are sufficient escrow funds
      (asserts! (>= escrow-amount (get amount milestone-data)) err-insufficient-escrow-funds)

      ;; Only milestone creator or contract owner can release funds
      (asserts! (or (is-eq contract-caller (get creator milestone-data)) (is-eq contract-caller contract-owner)) err-unauthorized)

      ;; Transfer funds from escrow to recipient
      (try! (as-contract (stx-transfer? (get amount milestone-data) tx-sender recipient)))

      ;; Mark funds as released
      (map-set milestones milestone-id (merge milestone-data { funds-released: true }))

      ;; Update escrow funds
      (map-set escrow-funds milestone-id (- escrow-amount (get amount milestone-data)))

      ;; Emit funds release event
      (emit-funds-released-event milestone-id (get pool-id milestone-data) (get amount milestone-data) recipient)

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

