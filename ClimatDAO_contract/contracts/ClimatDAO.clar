;; title: ClimatDAO
;; version: 1.0.0
;; summary: Climate-focused voting platform for environmental project prioritization
;; description: A DAO for prioritizing environmental projects with on-chain impact assessment
;;              oracles and transparent fund distribution mechanisms.

;; ===================================
;; Constants
;; ===================================

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-voted (err u102))
(define-constant err-voting-closed (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-project-not-approved (err u106))
(define-constant err-already-oracle (err u107))
(define-constant err-invalid-impact-score (err u108))
(define-constant err-funds-already-distributed (err u109))
(define-constant err-project-not-active (err u110))

;; Voting parameters
(define-constant voting-period u1440) ;; ~10 days in blocks (assuming 10 min blocks)
(define-constant quorum-threshold u100) ;; Minimum 100 votes required
(define-constant approval-threshold u60) ;; 60% approval required

;; ===================================
;; Data Variables
;; ===================================

(define-data-var project-nonce uint u0)
(define-data-var oracle-nonce uint u0)
(define-data-var total-dao-funds uint u0)

;; ===================================
;; Data Maps
;; ===================================

;; Projects storage
(define-map projects
  uint
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-utf8 500),
    funding-requested: uint,
    votes-for: uint,
    votes-against: uint,
    voting-end-block: uint,
    status: (string-ascii 20), ;; "active", "approved", "rejected", "completed"
    funds-distributed: bool,
    impact-score: uint, ;; 0-100, set by oracles after completion
    oracle-assessments: uint ;; Count of oracle assessments received
  }
)

;; Track who voted on which project
(define-map votes
  { project-id: uint, voter: principal }
  { vote: bool } ;; true = for, false = against
)

;; Authorized impact assessment oracles
(define-map oracles
  principal
  {
    authorized: bool,
    assessments-submitted: uint,
    reputation-score: uint
  }
)

;; Oracle assessments for projects
(define-map oracle-assessments
  { project-id: uint, oracle: principal }
  {
    impact-score: uint, ;; 0-100
    assessment-block: uint,
    verified: bool
  }
)

;; Fund allocation tracking
(define-map project-funds
  uint
  {
    allocated: uint,
    distributed: uint,
    remaining: uint
  }
)

;; ===================================
;; Private Functions
;; ===================================

(define-private (calculate-approval-percentage (votes-for uint) (votes-against uint))
  (let ((total-votes (+ votes-for votes-against)))
    (if (is-eq total-votes u0)
      u0
      (/ (* votes-for u100) total-votes)
    )
  )
)

(define-private (is-voting-ended (end-block uint))
  (>= stacks-block-height end-block)
)

(define-private (meets-quorum (votes-for uint) (votes-against uint))
  (>= (+ votes-for votes-against) quorum-threshold)
)

;; ===================================
;; Read-Only Functions
;; ===================================

(define-read-only (get-project (project-id uint))
  (map-get? projects project-id)
)

(define-read-only (get-vote (project-id uint) (voter principal))
  (map-get? votes { project-id: project-id, voter: voter })
)

(define-read-only (get-oracle-info (oracle principal))
  (map-get? oracles oracle)
)

(define-read-only (get-oracle-assessment (project-id uint) (oracle principal))
  (map-get? oracle-assessments { project-id: project-id, oracle: oracle })
)

(define-read-only (get-project-funds (project-id uint))
  (map-get? project-funds project-id)
)

(define-read-only (get-dao-funds)
  (ok (var-get total-dao-funds))
)

(define-read-only (get-project-count)
  (ok (var-get project-nonce))
)

(define-read-only (is-oracle (oracle-address principal))
  (match (map-get? oracles oracle-address)
    oracle-data (get authorized oracle-data)
    false
  )
)

;; ===================================
;; Public Functions - Project Management
;; ===================================

(define-public (create-project
  (title (string-ascii 100))
  (description (string-utf8 500))
  (funding-requested uint))
  (let
    (
      (project-id (+ (var-get project-nonce) u1))
      (end-block (+ stacks-block-height voting-period))
    )
    (map-set projects project-id {
      proposer: tx-sender,
      title: title,
      description: description,
      funding-requested: funding-requested,
      votes-for: u0,
      votes-against: u0,
      voting-end-block: end-block,
      status: "active",
      funds-distributed: false,
      impact-score: u0,
      oracle-assessments: u0
    })
    (var-set project-nonce project-id)
    (ok project-id)
  )
)

(define-public (vote-on-project (project-id uint) (vote-for bool))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
      (existing-vote (map-get? votes { project-id: project-id, voter: tx-sender }))
    )
    ;; Check if already voted
    (asserts! (is-none existing-vote) err-already-voted)

    ;; Check if voting is still open
    (asserts! (not (is-voting-ended (get voting-end-block project))) err-voting-closed)

    ;; Record the vote
    (map-set votes
      { project-id: project-id, voter: tx-sender }
      { vote: vote-for }
    )

    ;; Update project vote counts
    (map-set projects project-id
      (merge project {
        votes-for: (if vote-for (+ (get votes-for project) u1) (get votes-for project)),
        votes-against: (if vote-for (get votes-against project) (+ (get votes-against project) u1))
      })
    )
    (ok true)
  )
)

(define-public (finalize-project-voting (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
      (votes-for (get votes-for project))
      (votes-against (get votes-against project))
      (approval-pct (calculate-approval-percentage votes-for votes-against))
    )
    ;; Check if voting has ended
    (asserts! (is-voting-ended (get voting-end-block project)) err-voting-closed)

    ;; Check if still active
    (asserts! (is-eq (get status project) "active") err-project-not-active)

    ;; Determine if project is approved
    (let
      (
        (is-approved (and
          (meets-quorum votes-for votes-against)
          (>= approval-pct approval-threshold)
        ))
        (new-status (if is-approved "approved" "rejected"))
      )
      (map-set projects project-id (merge project { status: new-status }))

      ;; If approved, allocate funds
      (if is-approved
        (begin
          (map-set project-funds project-id {
            allocated: (get funding-requested project),
            distributed: u0,
            remaining: (get funding-requested project)
          })
          (ok { approved: true, status: new-status })
        )
        (ok { approved: false, status: new-status })
      )
    )
  )
)

;; ===================================
;; Public Functions - Fund Management
;; ===================================

(define-public (contribute-to-dao (amount uint))
  (begin
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set total-dao-funds (+ (var-get total-dao-funds) amount))
    (ok true)
  )
)

(define-public (distribute-funds (project-id uint) (amount uint))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
      (funds (unwrap! (map-get? project-funds project-id) err-not-found))
    )
    ;; Only contract owner can distribute funds
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)

    ;; Project must be approved
    (asserts! (is-eq (get status project) "approved") err-project-not-approved)

    ;; Check if sufficient funds available
    (asserts! (<= amount (get remaining funds)) err-insufficient-funds)
    (asserts! (<= amount (var-get total-dao-funds)) err-insufficient-funds)

    ;; Transfer funds to project proposer
    (try! (as-contract (stx-transfer? amount tx-sender (get proposer project))))

    ;; Update tracking
    (map-set project-funds project-id {
      allocated: (get allocated funds),
      distributed: (+ (get distributed funds) amount),
      remaining: (- (get remaining funds) amount)
    })

    (var-set total-dao-funds (- (var-get total-dao-funds) amount))

    ;; Mark as distributed if fully funded
    (if (is-eq (- (get remaining funds) amount) u0)
      (map-set projects project-id (merge project { funds-distributed: true }))
      true
    )

    (ok true)
  )
)

;; ===================================
;; Public Functions - Oracle Management
;; ===================================

(define-public (add-oracle (oracle-address principal))
  (begin
    ;; Only contract owner can add oracles
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)

    ;; Check if already an oracle
    (asserts! (is-none (map-get? oracles oracle-address)) err-already-oracle)

    (map-set oracles oracle-address {
      authorized: true,
      assessments-submitted: u0,
      reputation-score: u100
    })
    (ok true)
  )
)

(define-public (remove-oracle (oracle-address principal))
  (begin
    ;; Only contract owner can remove oracles
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)

    (map-delete oracles oracle-address)
    (ok true)
  )
)

(define-public (submit-impact-assessment (project-id uint) (impact-score uint))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
      (oracle-info (unwrap! (map-get? oracles tx-sender) err-unauthorized))
      (existing-assessment (map-get? oracle-assessments { project-id: project-id, oracle: tx-sender }))
    )
    ;; Only authorized oracles
    (asserts! (get authorized oracle-info) err-unauthorized)

    ;; Project must be completed (funds distributed)
    (asserts! (get funds-distributed project) err-funds-already-distributed)

    ;; Impact score must be 0-100
    (asserts! (<= impact-score u100) err-invalid-impact-score)

    ;; Check if oracle hasn't already assessed this project
    (asserts! (is-none existing-assessment) err-already-voted)

    ;; Record assessment
    (map-set oracle-assessments
      { project-id: project-id, oracle: tx-sender }
      {
        impact-score: impact-score,
        assessment-block: stacks-block-height,
        verified: true
      }
    )

    ;; Update oracle stats
    (map-set oracles tx-sender
      (merge oracle-info {
        assessments-submitted: (+ (get assessments-submitted oracle-info) u1)
      })
    )

    ;; Update project impact score (average of all assessments)
    (let
      (
        (current-assessments (get oracle-assessments project))
        (new-assessment-count (+ current-assessments u1))
        (current-total-score (* (get impact-score project) current-assessments))
        (new-total-score (+ current-total-score impact-score))
        (new-average-score (/ new-total-score new-assessment-count))
      )
      (map-set projects project-id
        (merge project {
          impact-score: new-average-score,
          oracle-assessments: new-assessment-count,
          status: "completed"
        })
      )
    )

    (ok true)
  )
)

;; ===================================
;; Admin Functions
;; ===================================

(define-public (update-project-status (project-id uint) (new-status (string-ascii 20)))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
    )
    ;; Only contract owner
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)

    (map-set projects project-id (merge project { status: new-status }))
    (ok true)
  )
)
