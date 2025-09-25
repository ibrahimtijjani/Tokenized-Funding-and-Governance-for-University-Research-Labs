;; ===== GOVERNANCE DAO CONTRACT =====
;; Title: Governance DAO Contract
;; Description: Enables token-holders to propose and vote on research directions, policies, and governance rules
;; Version: 1.0.0
;; Author: University Research Labs System
;; License: MIT

;; This contract implements a decentralized autonomous organization (DAO) for governance
;; of the university research labs system, allowing token holders to participate in
;; decision-making processes through proposals and voting mechanisms.

;; ===== CONSTANTS =====

;; Contract owner (deployer)
(define-constant contract-owner tx-sender)

;; Error codes - Authorization errors (100-199)
(define-constant err-unauthorized (err u100))
(define-constant err-insufficient-tokens (err u101))
(define-constant err-not-proposal-creator (err u102))

;; Error codes - Validation errors (200-299)
(define-constant err-invalid-description (err u200))
(define-constant err-invalid-voting-period (err u201))
(define-constant err-proposal-not-found (err u202))
(define-constant err-proposal-already-exists (err u203))
(define-constant err-invalid-vote-option (err u204))

;; Error codes - Business logic errors (300-399)
(define-constant err-proposal-not-active (err u300))
(define-constant err-proposal-expired (err u301))
(define-constant err-already-voted (err u302))
(define-constant err-proposal-not-passed (err u303))
(define-constant err-proposal-already-executed (err u304))

;; Proposal types
(define-constant proposal-type-policy u1)
(define-constant proposal-type-funding u2)
(define-constant proposal-type-governance u3)
(define-constant proposal-type-research-direction u4)

;; Vote options
(define-constant vote-yes u1)
(define-constant vote-no u2)
(define-constant vote-abstain u3)

;; Governance parameters
(define-constant min-proposal-tokens u1000000) ;; 1 STX minimum to create proposal
(define-constant min-voting-period u144) ;; Minimum 144 blocks (~24 hours)
(define-constant max-voting-period u1008) ;; Maximum 1008 blocks (~1 week)
(define-constant quorum-threshold u20) ;; 20% of total tokens must participate
(define-constant approval-threshold u51) ;; 51% of votes must be yes

;; Maximum description length
(define-constant max-description-length u1000)

;; ===== DATA STRUCTURES =====

;; Proposal information mapping: proposal-id -> proposal data
(define-map proposals uint {
  title: (string-ascii 200),
  description: (string-ascii 1000),
  proposal-type: uint,
  creator: principal,
  created-height: uint,
  voting-start-height: uint,
  voting-end-height: uint,
  yes-votes: uint,
  no-votes: uint,
  abstain-votes: uint,
  total-votes: uint,
  executed: bool,
  passed: bool
})

;; Vote tracking: {proposal-id, voter} -> vote data
(define-map votes { proposal-id: uint, voter: principal } {
  vote-option: uint,
  vote-weight: uint,
  vote-height: uint
})

;; Token balances for voting power: principal -> balance
(define-map token-balances principal uint)

;; Proposal counter for unique IDs
(define-data-var proposal-counter uint u0)

;; Total proposals created
(define-data-var total-proposals uint u0)

;; Total token supply for governance
(define-data-var total-token-supply uint u0)

;; Contract pause state
(define-data-var contract-paused bool false)

;; ===== PRIVATE FUNCTIONS =====

;; Validate proposal description
(define-private (is-valid-description (description (string-ascii 1000)))
  (and
    (> (len description) u0)
    (<= (len description) max-description-length)
  )
)

;; Validate proposal title
(define-private (is-valid-title (title (string-ascii 200)))
  (and
    (> (len title) u0)
    (<= (len title) u200)
  )
)

;; Check if proposal exists
(define-private (proposal-exists (proposal-id uint))
  (is-some (map-get? proposals proposal-id))
)

;; Check if proposal is in voting period
(define-private (is-proposal-active (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal-data
      (and
        (>= stacks-block-height (get voting-start-height proposal-data))
        (< stacks-block-height (get voting-end-height proposal-data))
      )
    false
  )
)

;; Check if proposal voting has ended
(define-private (is-proposal-ended (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal-data (>= stacks-block-height (get voting-end-height proposal-data))
    true
  )
)

;; Get voting power for a principal
(define-private (get-voting-power (voter principal))
  (default-to u0 (map-get? token-balances voter))
)

;; Check if voter has already voted
(define-private (has-voted (proposal-id uint) (voter principal))
  (is-some (map-get? votes { proposal-id: proposal-id, voter: voter }))
)

;; Calculate if proposal meets quorum
(define-private (meets-quorum (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal-data
      (let ((total-supply (var-get total-token-supply))
            (total-votes (get total-votes proposal-data)))
        (if (> total-supply u0)
          (>= (/ (* total-votes u100) total-supply) quorum-threshold)
          false
        )
      )
    false
  )
)

;; Calculate if proposal is approved
(define-private (is-proposal-approved (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal-data
      (let ((yes-votes (get yes-votes proposal-data))
            (total-votes (get total-votes proposal-data)))
        (if (> total-votes u0)
          (>= (/ (* yes-votes u100) total-votes) approval-threshold)
          false
        )
      )
    false
  )
)

;; Emit proposal creation event
(define-private (emit-proposal-created-event (proposal-id uint) (title (string-ascii 200)) (creator principal))
  (print {
    event: "proposal-created",
    proposal-id: proposal-id,
    title: title,
    creator: creator,
    block-height: stacks-block-height,
    timestamp: stacks-block-height
  })
)

;; Emit vote cast event
(define-private (emit-vote-cast-event (proposal-id uint) (voter principal) (vote-option uint) (vote-weight uint))
  (print {
    event: "vote-cast",
    proposal-id: proposal-id,
    voter: voter,
    vote-option: vote-option,
    vote-weight: vote-weight,
    block-height: stacks-block-height,
    timestamp: stacks-block-height
  })
)

;; Emit proposal execution event
(define-private (emit-proposal-executed-event (proposal-id uint) (executor principal))
  (print {
    event: "proposal-executed",
    proposal-id: proposal-id,
    executor: executor,
    block-height: stacks-block-height,
    timestamp: stacks-block-height
  })
)

;; ===== READ-ONLY FUNCTIONS =====

;; Get proposal information
;; @param proposal-id: ID of the proposal to query
;; @returns: Proposal data or none if not found
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

;; Get vote information
;; @param proposal-id: ID of the proposal
;; @param voter: Principal of the voter
;; @returns: Vote data or none if not found
(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get voting power for a principal
;; @param voter: Principal to check voting power for
;; @returns: Voting power (token balance)
(define-read-only (get-voting-power-read (voter principal))
  (get-voting-power voter)
)

;; Check if proposal is currently active for voting
;; @param proposal-id: ID of the proposal to check
;; @returns: True if proposal is in active voting period
(define-read-only (is-proposal-active-read (proposal-id uint))
  (is-proposal-active proposal-id)
)

;; Get proposal voting results
;; @param proposal-id: ID of the proposal
;; @returns: Voting results and status
(define-read-only (get-proposal-results (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal-data
      {
        yes-votes: (get yes-votes proposal-data),
        no-votes: (get no-votes proposal-data),
        abstain-votes: (get abstain-votes proposal-data),
        total-votes: (get total-votes proposal-data),
        meets-quorum: (meets-quorum proposal-id),
        is-approved: (is-proposal-approved proposal-id),
        voting-ended: (is-proposal-ended proposal-id),
        executed: (get executed proposal-data),
        passed: (get passed proposal-data)
      }
    {
      yes-votes: u0,
      no-votes: u0,
      abstain-votes: u0,
      total-votes: u0,
      meets-quorum: false,
      is-approved: false,
      voting-ended: false,
      executed: false,
      passed: false
    }
  )
)

;; Get total proposals count
;; @returns: Total number of proposals created
(define-read-only (get-total-proposals)
  (var-get total-proposals)
)

;; Get total token supply
;; @returns: Total token supply for governance
(define-read-only (get-total-token-supply)
  (var-get total-token-supply)
)

;; Get governance parameters
;; @returns: Current governance configuration
(define-read-only (get-governance-params)
  {
    min-proposal-tokens: min-proposal-tokens,
    min-voting-period: min-voting-period,
    max-voting-period: max-voting-period,
    quorum-threshold: quorum-threshold,
    approval-threshold: approval-threshold
  }
)

;; Get contract information
;; @returns: Contract metadata and statistics
(define-read-only (get-contract-info)
  {
    name: "Governance DAO",
    version: "1.0.0",
    total-proposals: (var-get total-proposals),
    total-token-supply: (var-get total-token-supply),
    contract-owner: contract-owner,
    contract-paused: (var-get contract-paused)
  }
)

;; ===== PUBLIC FUNCTIONS =====

;; Mint governance tokens (only by contract owner for initial distribution)
;; @param recipient: Principal to receive tokens
;; @param amount: Amount of tokens to mint
;; @returns: (response bool uint) - success or error code
(define-public (mint-tokens (recipient principal) (amount uint))
  (begin
    ;; Only contract owner can mint tokens
    (asserts! (is-eq contract-caller contract-owner) err-unauthorized)
    (asserts! (> amount u0) (err u250))

    ;; Update recipient balance
    (map-set token-balances recipient
      (+ (get-voting-power recipient) amount))

    ;; Update total supply
    (var-set total-token-supply (+ (var-get total-token-supply) amount))

    ;; Emit minting event
    (print {
      event: "tokens-minted",
      recipient: recipient,
      amount: amount,
      new-balance: (get-voting-power recipient),
      block-height: stacks-block-height
    })

    (ok true)
  )
)

;; Transfer governance tokens between principals
;; @param recipient: Principal to receive tokens
;; @param amount: Amount of tokens to transfer
;; @returns: (response bool uint) - success or error code
(define-public (transfer-tokens (recipient principal) (amount uint))
  (let ((sender-balance (get-voting-power tx-sender)))
    (begin
      ;; Validate transfer
      (asserts! (> amount u0) (err u250))
      (asserts! (>= sender-balance amount) err-insufficient-tokens)

      ;; Update balances
      (map-set token-balances tx-sender (- sender-balance amount))
      (map-set token-balances recipient
        (+ (get-voting-power recipient) amount))

      ;; Emit transfer event
      (print {
        event: "tokens-transferred",
        from: tx-sender,
        to: recipient,
        amount: amount,
        block-height: stacks-block-height
      })

      (ok true)
    )
  )
)

;; Create a new governance proposal
;; @param title: Title of the proposal
;; @param description: Detailed description of the proposal
;; @param proposal-type: Type of proposal (policy, funding, governance, research)
;; @param voting-period: Duration of voting period in blocks
;; @returns: (response uint uint) - proposal ID or error code
(define-public (create-proposal (title (string-ascii 200)) (description (string-ascii 1000)) (proposal-type uint) (voting-period uint))
  (let ((proposal-id (+ (var-get proposal-counter) u1))
        (voting-start-height (+ stacks-block-height u1))
        (voting-end-height (+ stacks-block-height voting-period u1)))
    (begin
      ;; Validate inputs
      (asserts! (not (var-get contract-paused)) (err u500))
      (asserts! (is-valid-title title) (err u251))
      (asserts! (is-valid-description description) err-invalid-description)
      (asserts! (and (>= voting-period min-voting-period) (<= voting-period max-voting-period)) err-invalid-voting-period)
      (asserts! (and (>= proposal-type u1) (<= proposal-type u4)) (err u252))

      ;; Check if caller has enough tokens to create proposal
      (asserts! (>= (get-voting-power tx-sender) min-proposal-tokens) err-insufficient-tokens)

      ;; Create the proposal
      (map-set proposals proposal-id {
        title: title,
        description: description,
        proposal-type: proposal-type,
        creator: tx-sender,
        created-height: stacks-block-height,
        voting-start-height: voting-start-height,
        voting-end-height: voting-end-height,
        yes-votes: u0,
        no-votes: u0,
        abstain-votes: u0,
        total-votes: u0,
        executed: false,
        passed: false
      })

      ;; Update counters
      (var-set proposal-counter proposal-id)
      (var-set total-proposals (+ (var-get total-proposals) u1))

      ;; Emit creation event
      (emit-proposal-created-event proposal-id title tx-sender)

      (ok proposal-id)
    )
  )
)

;; Cast a vote on a proposal
;; @param proposal-id: ID of the proposal to vote on
;; @param vote-option: Vote choice (1=yes, 2=no, 3=abstain)
;; @returns: (response bool uint) - success or error code
(define-public (cast-vote (proposal-id uint) (vote-option uint))
  (let ((proposal-data (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
        (voter-power (get-voting-power tx-sender)))
    (begin
      ;; Validate vote
      (asserts! (not (var-get contract-paused)) (err u500))
      (asserts! (and (>= vote-option u1) (<= vote-option u3)) err-invalid-vote-option)
      (asserts! (> voter-power u0) err-insufficient-tokens)
      (asserts! (is-proposal-active proposal-id) err-proposal-not-active)
      (asserts! (not (has-voted proposal-id tx-sender)) err-already-voted)

      ;; Record the vote
      (map-set votes { proposal-id: proposal-id, voter: tx-sender } {
        vote-option: vote-option,
        vote-weight: voter-power,
        vote-height: stacks-block-height
      })

      ;; Update proposal vote counts
      (let ((updated-proposal
              (if (is-eq vote-option vote-yes)
                (merge proposal-data {
                  yes-votes: (+ (get yes-votes proposal-data) voter-power),
                  total-votes: (+ (get total-votes proposal-data) voter-power)
                })
                (if (is-eq vote-option vote-no)
                  (merge proposal-data {
                    no-votes: (+ (get no-votes proposal-data) voter-power),
                    total-votes: (+ (get total-votes proposal-data) voter-power)
                  })
                  (merge proposal-data {
                    abstain-votes: (+ (get abstain-votes proposal-data) voter-power),
                    total-votes: (+ (get total-votes proposal-data) voter-power)
                  })
                )
              )))
        (map-set proposals proposal-id updated-proposal)
      )

      ;; Emit vote event
      (emit-vote-cast-event proposal-id tx-sender vote-option voter-power)

      (ok true)
    )
  )
)

;; Finalize a proposal after voting period ends
;; @param proposal-id: ID of the proposal to finalize
;; @returns: (response bool uint) - success or error code
(define-public (finalize-proposal (proposal-id uint))
  (let ((proposal-data (unwrap! (map-get? proposals proposal-id) err-proposal-not-found)))
    (begin
      ;; Check if voting period has ended
      (asserts! (is-proposal-ended proposal-id) err-proposal-not-active)

      ;; Check if proposal hasn't been finalized already
      (asserts! (not (get passed proposal-data)) (err u253))

      ;; Determine if proposal passed
      (let ((passed (and (meets-quorum proposal-id) (is-proposal-approved proposal-id))))
        (map-set proposals proposal-id (merge proposal-data { passed: passed }))

        ;; Emit finalization event
        (print {
          event: "proposal-finalized",
          proposal-id: proposal-id,
          passed: passed,
          meets-quorum: (meets-quorum proposal-id),
          is-approved: (is-proposal-approved proposal-id),
          finalized-by: tx-sender,
          block-height: stacks-block-height
        })

        (ok passed)
      )
    )
  )
)

;; Execute a passed proposal (placeholder for actual execution logic)
;; @param proposal-id: ID of the proposal to execute
;; @returns: (response bool uint) - success or error code
(define-public (execute-proposal (proposal-id uint))
  (let ((proposal-data (unwrap! (map-get? proposals proposal-id) err-proposal-not-found)))
    (begin
      ;; Check if proposal has passed
      (asserts! (get passed proposal-data) err-proposal-not-passed)

      ;; Check if proposal hasn't been executed already
      (asserts! (not (get executed proposal-data)) err-proposal-already-executed)

      ;; Only contract owner or proposal creator can execute
      (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get creator proposal-data))) err-unauthorized)

      ;; Mark as executed
      (map-set proposals proposal-id (merge proposal-data { executed: true }))

      ;; Emit execution event
      (emit-proposal-executed-event proposal-id tx-sender)

      ;; TODO: Add actual execution logic based on proposal type
      ;; This would integrate with other contracts in the system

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

