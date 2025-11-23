;; CustodyValuation - Institutional custody proof-of-reserves verification
;; Advanced contract with comprehensive features for custody management

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-AMOUNT (err u101))
(define-constant ERR-CUSTODY-EXISTS (err u102))
(define-constant ERR-CUSTODY-NOT-FOUND (err u103))
(define-constant ERR-ALREADY-VERIFIED (err u104))
(define-constant ERR-INSUFFICIENT-BALANCE (err u105))
(define-constant ERR-INVALID-WITHDRAWAL (err u106))
(define-constant ERR-AUDITOR-NOT-FOUND (err u107))
(define-constant ERR-SNAPSHOT-NOT-FOUND (err u108))
(define-constant ERR-ALREADY-DISPUTED (err u109))
(define-constant ERR-NOT-DISPUTED (err u110))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Data variables
(define-data-var last-custody-id uint u0)
(define-data-var last-snapshot-id uint u0)
(define-data-var verification-threshold uint u2)
(define-data-var dispute-period uint u144) ;; ~24 hours in blocks

;; Data maps
(define-map custodians 
  principal 
  { 
    active: bool, 
    registration-date: uint,
    total-reports: uint,
    reputation-score: uint
  }
)

(define-map auditors 
  principal 
  { 
    active: bool, 
    verifications-count: uint 
  }
)

(define-map custody-records
  uint
  {
    custodian: principal,
    asset-name: (string-ascii 50),
    amount: uint,
    timestamp: uint,
    verified: bool,
    verifications-count: uint,
    auditors: (list 10 principal),
    disputed: bool,
    dispute-reason: (optional (string-ascii 256)),
    metadata-hash: (optional (buff 32))
  }
)

(define-map custodian-holdings
  { custodian: principal, asset-name: (string-ascii 50) }
  { 
    total-amount: uint, 
    record-count: uint,
    last-updated: uint,
    withdrawn-amount: uint
  }
)

(define-map withdrawal-records
  uint
  {
    custody-id: uint,
    custodian: principal,
    asset-name: (string-ascii 50),
    amount: uint,
    timestamp: uint,
    approved: bool
  }
)

(define-map reserve-snapshots
  uint
  {
    custodian: principal,
    asset-name: (string-ascii 50),
    total-reserves: uint,
    timestamp: uint,
    snapshot-hash: (buff 32)
  }
)

(define-map asset-prices
  (string-ascii 50)
  { 
    price: uint, 
    last-updated: uint,
    oracle: principal
  }
)

(define-map dispute-records
  uint
  {
    custody-id: uint,
    disputer: principal,
    reason: (string-ascii 256),
    timestamp: uint,
    resolved: bool,
    resolution: (optional (string-ascii 256))
  }
)

;; Authorization functions
(define-read-only (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-read-only (is-custodian (account principal))
  (match (map-get? custodians account)
    custodian (get active custodian)
    false
  )
)

(define-read-only (is-auditor (account principal))
  (match (map-get? auditors account)
    auditor (get active auditor)
    false
  )
)

;; Admin functions
(define-public (add-custodian (custodian principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (ok (map-set custodians custodian {
      active: true,
      registration-date: stacks-block-height,
      total-reports: u0,
      reputation-score: u100
    }))
  )
)

(define-public (remove-custodian (custodian principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (ok (map-set custodians custodian 
      (merge (unwrap! (map-get? custodians custodian) ERR-CUSTODY-NOT-FOUND)
        { active: false }
      )
    ))
  )
)

(define-public (add-auditor (auditor principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (ok (map-set auditors auditor {
      active: true,
      verifications-count: u0
    }))
  )
)

(define-public (remove-auditor (auditor principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (ok (map-set auditors auditor
      (merge (unwrap! (map-get? auditors auditor) ERR-AUDITOR-NOT-FOUND)
        { active: false }
      )
    ))
  )
)

(define-public (set-verification-threshold (threshold uint))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (ok (var-set verification-threshold threshold))
  )
)

;; Custody reporting functions
(define-public (report-custody (asset-name (string-ascii 50)) (amount uint) (metadata-hash (optional (buff 32))))
  (let
    (
      (custody-id (+ (var-get last-custody-id) u1))
      (custodian-key { custodian: tx-sender, asset-name: asset-name })
      (existing-holdings (map-get? custodian-holdings custodian-key))
      (custodian-info (unwrap! (map-get? custodians tx-sender) ERR-NOT-AUTHORIZED))
    )
    (asserts! (get active custodian-info) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    
    ;; Create custody record
    (map-set custody-records custody-id {
      custodian: tx-sender,
      asset-name: asset-name,
      amount: amount,
      timestamp: stacks-block-height,
      verified: false,
      verifications-count: u0,
      auditors: (list),
      disputed: false,
      dispute-reason: none,
      metadata-hash: metadata-hash
    })
    
    ;; Update custodian holdings
    (match existing-holdings
      holdings (map-set custodian-holdings custodian-key {
        total-amount: (+ (get total-amount holdings) amount),
        record-count: (+ (get record-count holdings) u1),
        last-updated: stacks-block-height,
        withdrawn-amount: (get withdrawn-amount holdings)
      })
      (map-set custodian-holdings custodian-key {
        total-amount: amount,
        record-count: u1,
        last-updated: stacks-block-height,
        withdrawn-amount: u0
      })
    )
    
    ;; Update custodian stats
    (map-set custodians tx-sender
      (merge custodian-info {
        total-reports: (+ (get total-reports custodian-info) u1)
      })
    )
    
    ;; Update last custody ID
    (var-set last-custody-id custody-id)
    (ok custody-id)
  )
)

(define-public (verify-custody (custody-id uint))
  (let
    (
      (custody (unwrap! (map-get? custody-records custody-id) ERR-CUSTODY-NOT-FOUND))
      (auditor-info (unwrap! (map-get? auditors tx-sender) ERR-NOT-AUTHORIZED))
      (new-auditors (unwrap! (as-max-len? (append (get auditors custody) tx-sender) u10) ERR-ALREADY-VERIFIED))
      (new-verification-count (+ (get verifications-count custody) u1))
      (is-verified (>= new-verification-count (var-get verification-threshold)))
    )
    (asserts! (get active auditor-info) ERR-NOT-AUTHORIZED)
    (asserts! (not (get verified custody)) ERR-ALREADY-VERIFIED)
    
    ;; Update custody record
    (map-set custody-records custody-id
      (merge custody { 
        verified: is-verified,
        verifications-count: new-verification-count,
        auditors: new-auditors
      })
    )
    
    ;; Update auditor stats
    (map-set auditors tx-sender
      (merge auditor-info {
        verifications-count: (+ (get verifications-count auditor-info) u1)
      })
    )
    
    (ok is-verified)
  )
)

;; Withdrawal functions
(define-public (record-withdrawal (custody-id uint) (amount uint))
  (let
    (
      (custody (unwrap! (map-get? custody-records custody-id) ERR-CUSTODY-NOT-FOUND))
      (custodian-key { custodian: tx-sender, asset-name: (get asset-name custody) })
      (holdings (unwrap! (map-get? custodian-holdings custodian-key) ERR-CUSTODY-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get custodian custody)) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= (get total-amount holdings) (+ (get withdrawn-amount holdings) amount)) ERR-INSUFFICIENT-BALANCE)
    
    ;; Update holdings with withdrawal
    (map-set custodian-holdings custodian-key
      (merge holdings {
        withdrawn-amount: (+ (get withdrawn-amount holdings) amount),
        last-updated: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; Snapshot functions
(define-public (create-reserve-snapshot (asset-name (string-ascii 50)) (snapshot-hash (buff 32)))
  (let
    (
      (snapshot-id (+ (var-get last-snapshot-id) u1))
      (custodian-key { custodian: tx-sender, asset-name: asset-name })
      (holdings (unwrap! (map-get? custodian-holdings custodian-key) ERR-CUSTODY-NOT-FOUND))
    )
    (asserts! (is-custodian tx-sender) ERR-NOT-AUTHORIZED)
    
    (map-set reserve-snapshots snapshot-id {
      custodian: tx-sender,
      asset-name: asset-name,
      total-reserves: (- (get total-amount holdings) (get withdrawn-amount holdings)),
      timestamp: stacks-block-height,
      snapshot-hash: snapshot-hash
    })
    
    (var-set last-snapshot-id snapshot-id)
    (ok snapshot-id)
  )
)

;; Price oracle functions
(define-public (update-asset-price (asset-name (string-ascii 50)) (price uint))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (ok (map-set asset-prices asset-name {
      price: price,
      last-updated: stacks-block-height,
      oracle: tx-sender
    }))
  )
)

;; Dispute functions
(define-public (dispute-custody (custody-id uint) (reason (string-ascii 256)))
  (let
    (
      (custody (unwrap! (map-get? custody-records custody-id) ERR-CUSTODY-NOT-FOUND))
    )
    (asserts! (is-auditor tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (get disputed custody)) ERR-ALREADY-DISPUTED)
    
    (map-set custody-records custody-id
      (merge custody {
        disputed: true,
        dispute-reason: (some reason)
      })
    )
    
    (ok true)
  )
)

(define-public (resolve-dispute (custody-id uint) (resolution (string-ascii 256)))
  (let
    (
      (custody (unwrap! (map-get? custody-records custody-id) ERR-CUSTODY-NOT-FOUND))
    )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (get disputed custody) ERR-NOT-DISPUTED)
    
    (map-set custody-records custody-id
      (merge custody {
        disputed: false
      })
    )
    
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-custody-record (custody-id uint))
  (map-get? custody-records custody-id)
)

(define-read-only (get-custodian-info (custodian principal))
  (map-get? custodians custodian)
)

(define-read-only (get-auditor-info (auditor principal))
  (map-get? auditors auditor)
)

(define-read-only (get-custodian-holdings (custodian principal) (asset-name (string-ascii 50)))
  (map-get? custodian-holdings { custodian: custodian, asset-name: asset-name })
)

(define-read-only (get-net-reserves (custodian principal) (asset-name (string-ascii 50)))
  (match (map-get? custodian-holdings { custodian: custodian, asset-name: asset-name })
    holdings (ok (- (get total-amount holdings) (get withdrawn-amount holdings)))
    (ok u0)
  )
)

(define-read-only (get-reserve-snapshot (snapshot-id uint))
  (map-get? reserve-snapshots snapshot-id)
)

(define-read-only (get-asset-price (asset-name (string-ascii 50)))
  (map-get? asset-prices asset-name)
)

(define-read-only (calculate-portfolio-value (custodian principal) (asset-name (string-ascii 50)))
  (let
    (
      (holdings (get-net-reserves custodian asset-name))
      (price-info (map-get? asset-prices asset-name))
    )
    (match price-info
      info (ok (* (unwrap-panic holdings) (get price info)))
      (ok u0)
    )
  )
)

(define-read-only (get-last-custody-id)
  (var-get last-custody-id)
)

(define-read-only (get-last-snapshot-id)
  (var-get last-snapshot-id)
)

(define-read-only (get-verification-threshold)
  (var-get verification-threshold)
)

(define-read-only (is-custody-verified (custody-id uint))
  (match (map-get? custody-records custody-id)
    custody (ok (get verified custody))
    ERR-CUSTODY-NOT-FOUND
  )
)