;; TimeLockVault - Temporal Asset Protection System
;; A smart contract for secure wealth preservation through time-locked vault mechanisms

;; Constants
(define-constant vault-custodian tx-sender)
(define-constant err-custodian-only (err u100))
(define-constant err-vault-not-initialized (err u101))
(define-constant err-vault-already-initialized (err u102))
(define-constant err-insufficient-assets (err u103))
(define-constant err-invalid-configuration (err u104))
(define-constant err-vault-frozen (err u105))
(define-constant err-unauthorized-operation (err u106))

;; Data Variables
(define-data-var total-vaults-initialized uint u0)
(define-data-var release-penalty uint u100) ;; 1% = 100 basis points

;; Data Maps
(define-map time-vaults
  { beneficiary: principal }
  {
    vault-label: (string-ascii 50),
    target-capacity: uint,
    assets-secured: uint,
    contribution-size: uint,
    contribution-period-blocks: uint, ;; blocks between scheduled contributions
    last-contribution-block: uint,
    vault-initialization-block: uint,
    vault-operational: bool,
    auto-rollover-enabled: bool
  }
)

(define-map beneficiary-metrics
  { beneficiary: principal }
  { 
    total-contributions: uint,
    total-releases: uint,
    incentive-payments: uint
  }
)

(define-map transaction-registry
  { beneficiary: principal, transaction-id: uint }
  {
    transaction-amount: uint,
    block-height: uint,
    transaction-class: (string-ascii 20) ;; "contribution", "capacity-reached", "incentive"
  }
)

(define-map beneficiary-transaction-count
  { beneficiary: principal }
  { records: uint }
)

;; Read-only functions
(define-read-only (get-vault-state (beneficiary principal))
  (map-get? time-vaults { beneficiary: beneficiary })
)

(define-read-only (get-beneficiary-metrics (beneficiary principal))
  (default-to 
    { total-contributions: u0, total-releases: u0, incentive-payments: u0 }
    (map-get? beneficiary-metrics { beneficiary: beneficiary })
  )
)

(define-read-only (get-transaction-record (beneficiary principal) (transaction-id uint))
  (map-get? transaction-registry { beneficiary: beneficiary, transaction-id: transaction-id })
)

(define-read-only (get-release-penalty)
  (var-get release-penalty)
)

(define-read-only (compute-capacity-status (beneficiary principal))
  (let (
    (vault (unwrap! (get-vault-state beneficiary) (err err-vault-not-initialized)))
  )
    (ok {
      fill-ratio: (/ (* (get assets-secured vault) u10000) (get target-capacity vault)),
      capacity-remaining: (- (get target-capacity vault) (get assets-secured vault))
    })
  )
)

(define-read-only (get-transaction-history (beneficiary principal))
  (default-to 
    { records: u0 }
    (map-get? beneficiary-transaction-count { beneficiary: beneficiary })
  )
)

(define-read-only (get-blockchain-height)
  stacks-block-height
)

;; Public functions
(define-public (initialize-vault 
  (vault-label (string-ascii 50))
  (target-capacity uint)
  (contribution-size uint)
  (contribution-period-blocks uint)
  (auto-rollover-enabled bool)
)
  (let (
    (existing-vault (get-vault-state tx-sender))
    (initialization-block stacks-block-height)
  )
    (asserts! (is-none existing-vault) err-vault-already-initialized)
    (asserts! (> target-capacity u0) err-invalid-configuration)
    
    (map-set time-vaults
      { beneficiary: tx-sender }
      {
        vault-label: vault-label,
        target-capacity: target-capacity,
        assets-secured: u0,
        contribution-size: contribution-size,
        contribution-period-blocks: contribution-period-blocks,
        last-contribution-block: initialization-block,
        vault-initialization-block: initialization-block,
        vault-operational: true,
        auto-rollover-enabled: auto-rollover-enabled
      }
    )
    
    (var-set total-vaults-initialized (+ (var-get total-vaults-initialized) u1))
    (ok true)
  )
)

(define-public (secure-assets (contribution-value uint))
  (let (
    (vault (unwrap! (get-vault-state tx-sender) err-vault-not-initialized))
    (metrics (get-beneficiary-metrics tx-sender))
    (transaction-id (get records (get-transaction-history tx-sender)))
    (current-block stacks-block-height)
  )
    (asserts! (> contribution-value u0) err-invalid-configuration)
    (asserts! (get vault-operational vault) err-vault-frozen)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? contribution-value tx-sender (as-contract tx-sender)))
    
    ;; Update vault assets
    (map-set time-vaults
      { beneficiary: tx-sender }
      (merge vault {
        assets-secured: (+ (get assets-secured vault) contribution-value),
        last-contribution-block: current-block
      })
    )
    
    ;; Update beneficiary metrics
    (map-set beneficiary-metrics
      { beneficiary: tx-sender }
      (merge metrics {
        total-contributions: (+ (get total-contributions metrics) contribution-value)
      })
    )
    
    ;; Record transaction registry entry
    (map-set transaction-registry
      { beneficiary: tx-sender, transaction-id: transaction-id }
      {
        transaction-amount: contribution-value,
        block-height: current-block,
        transaction-class: "contribution"
      }
    )
    
    ;; Increment transaction counter
    (map-set beneficiary-transaction-count
      { beneficiary: tx-sender }
      { records: (+ transaction-id u1) }
    )
    
    (ok true)
  )
)

(define-public (release-assets (release-value uint))
  (let (
    (vault (unwrap! (get-vault-state tx-sender) err-vault-not-initialized))
    (metrics (get-beneficiary-metrics tx-sender))
    (penalty-amount (/ (* release-value (var-get release-penalty)) u10000))
    (net-release (- release-value penalty-amount))
  )
    (asserts! (> release-value u0) err-invalid-configuration)
    (asserts! (>= (get assets-secured vault) release-value) err-insufficient-assets)
    
    ;; Transfer STX from contract to beneficiary (minus penalty)
    (try! (as-contract (stx-transfer? net-release tx-sender tx-sender)))
    
    ;; Update vault assets
    (map-set time-vaults
      { beneficiary: tx-sender }
      (merge vault {
        assets-secured: (- (get assets-secured vault) release-value)
      })
    )
    
    ;; Update beneficiary metrics
    (map-set beneficiary-metrics
      { beneficiary: tx-sender }
      (merge metrics {
        total-releases: (+ (get total-releases metrics) release-value)
      })
    )
    
    (ok net-release)
  )
)

(define-public (adjust-target-capacity (new-capacity uint))
  (let (
    (vault (unwrap! (get-vault-state tx-sender) err-vault-not-initialized))
  )
    (asserts! (> new-capacity u0) err-invalid-configuration)
    
    (map-set time-vaults
      { beneficiary: tx-sender }
      (merge vault { target-capacity: new-capacity })
    )
    (ok true)
  )
)

(define-public (toggle-vault-operation)
  (let (
    (vault (unwrap! (get-vault-state tx-sender) err-vault-not-initialized))
  )
    (map-set time-vaults
      { beneficiary: tx-sender }
      (merge vault { vault-operational: (not (get vault-operational vault)) })
    )
    (ok (not (get vault-operational vault)))
  )
)

(define-public (distribute-incentive (receiver principal) (incentive-value uint))
  (let (
    (vault (unwrap! (get-vault-state receiver) err-vault-not-initialized))
    (metrics (get-beneficiary-metrics receiver))
    (transaction-id (get records (get-transaction-history receiver)))
    (current-block stacks-block-height)
  )
    (asserts! (is-eq tx-sender vault-custodian) err-custodian-only)
    (asserts! (> incentive-value u0) err-invalid-configuration)
    
    ;; Update vault assets
    (map-set time-vaults
      { beneficiary: receiver }
      (merge vault {
        assets-secured: (+ (get assets-secured vault) incentive-value)
      })
    )
    
    ;; Update beneficiary metrics with incentive payments
    (map-set beneficiary-metrics
      { beneficiary: receiver }
      (merge metrics {
        incentive-payments: (+ (get incentive-payments metrics) incentive-value)
      })
    )
    
    ;; Record as incentive entry
    (map-set transaction-registry
      { beneficiary: receiver, transaction-id: transaction-id }
      {
        transaction-amount: incentive-value,
        block-height: current-block,
        transaction-class: "incentive"
      }
    )
    
    (map-set beneficiary-transaction-count
      { beneficiary: receiver }
      { records: (+ transaction-id u1) }
    )
    
    (ok true)
  )
)

;; Admin functions
(define-public (reconfigure-release-penalty (new-penalty uint))
  (begin
    (asserts! (is-eq tx-sender vault-custodian) err-custodian-only)
    (asserts! (<= new-penalty u1000) err-invalid-configuration) ;; Max 10%
    (var-set release-penalty new-penalty)
    (ok true)
  )
)