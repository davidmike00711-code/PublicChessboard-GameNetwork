;; Strategic Thinking Rewards Contract
;; Token incentives for chess set donors, tournament organizers, and teaching volunteers

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u400))
(define-constant err-not-found (err u401))
(define-constant err-already-exists (err u402))
(define-constant err-invalid-input (err u403))
(define-constant err-unauthorized (err u404))
(define-constant err-insufficient-balance (err u405))
(define-constant err-already-claimed (err u406))

;; Reward types
(define-constant reward-donation u100)
(define-constant reward-organization u50)
(define-constant reward-teaching u30)
(define-constant reward-maintenance u20)
(define-constant reward-reporting u10)

;; Data Variables
(define-data-var reward-nonce uint u0)
(define-data-var total-rewards-distributed uint u0)
(define-data-var treasury-balance uint u1000000)

;; Data Maps
(define-map user-balances
  principal
  {
    total-earned: uint,
    total-claimed: uint,
    pending-balance: uint,
    last-claim: uint,
    reward-tier: uint
  }
)

(define-map reward-records
  uint
  {
    recipient: principal,
    reward-type: (string-ascii 30),
    amount: uint,
    reason: (string-ascii 200),
    awarded-by: principal,
    awarded-at: uint,
    claimed: bool,
    claimed-at: (optional uint)
  }
)

(define-map contribution-records
  principal
  {
    donations-made: uint,
    tournaments-organized: uint,
    teaching-hours: uint,
    maintenance-tasks: uint,
    reports-submitted: uint,
    total-contribution-score: uint
  }
)

(define-map reward-multipliers
  uint
  {
    tier-name: (string-ascii 20),
    multiplier: uint,
    min-score-required: uint
  }
)

(define-map monthly-leaderboard
  { month: uint, rank: uint }
  {
    user: principal,
    score: uint,
    bonus-awarded: uint
  }
)

(define-map verified-contributors
  principal
  {
    verified: bool,
    verified-by: principal,
    verified-at: uint,
    verification-notes: (string-ascii 200)
  }
)

;; Public Functions

(define-public (award-donation-reward
  (recipient principal)
  (donation-value uint)
  (reason (string-ascii 200))
  )
  (let
    (
      (reward-id (+ (var-get reward-nonce) u1))
      (reward-amount (* donation-value reward-donation))
      (user-balance (default-to
        { total-earned: u0, total-claimed: u0, pending-balance: u0, last-claim: u0, reward-tier: u1 }
        (map-get? user-balances recipient)
      ))
      (contributions (default-to
        { donations-made: u0, tournaments-organized: u0, teaching-hours: u0,
          maintenance-tasks: u0, reports-submitted: u0, total-contribution-score: u0 }
        (map-get? contribution-records recipient)
      ))
    )
    (asserts! (> donation-value u0) err-invalid-input)
    
    (map-set reward-records
      reward-id
      {
        recipient: recipient,
        reward-type: "donation",
        amount: reward-amount,
        reason: reason,
        awarded-by: tx-sender,
        awarded-at: stacks-block-height,
        claimed: false,
        claimed-at: none
      }
    )
    
    (map-set user-balances
      recipient
      (merge user-balance {
        total-earned: (+ (get total-earned user-balance) reward-amount),
        pending-balance: (+ (get pending-balance user-balance) reward-amount)
      })
    )
    
    (map-set contribution-records
      recipient
      (merge contributions {
        donations-made: (+ (get donations-made contributions) u1),
        total-contribution-score: (+ (get total-contribution-score contributions) u100)
      })
    )
    
    (var-set reward-nonce reward-id)
    (ok reward-id)
  )
)

(define-public (award-organizer-reward
  (recipient principal)
  (tournament-size uint)
  (reason (string-ascii 200))
  )
  (let
    (
      (reward-id (+ (var-get reward-nonce) u1))
      (reward-amount (* tournament-size reward-organization))
      (user-balance (default-to
        { total-earned: u0, total-claimed: u0, pending-balance: u0, last-claim: u0, reward-tier: u1 }
        (map-get? user-balances recipient)
      ))
      (contributions (default-to
        { donations-made: u0, tournaments-organized: u0, teaching-hours: u0,
          maintenance-tasks: u0, reports-submitted: u0, total-contribution-score: u0 }
        (map-get? contribution-records recipient)
      ))
    )
    (asserts! (> tournament-size u0) err-invalid-input)
    
    (map-set reward-records
      reward-id
      {
        recipient: recipient,
        reward-type: "organization",
        amount: reward-amount,
        reason: reason,
        awarded-by: tx-sender,
        awarded-at: stacks-block-height,
        claimed: false,
        claimed-at: none
      }
    )
    
    (map-set user-balances
      recipient
      (merge user-balance {
        total-earned: (+ (get total-earned user-balance) reward-amount),
        pending-balance: (+ (get pending-balance user-balance) reward-amount)
      })
    )
    
    (map-set contribution-records
      recipient
      (merge contributions {
        tournaments-organized: (+ (get tournaments-organized contributions) u1),
        total-contribution-score: (+ (get total-contribution-score contributions) u50)
      })
    )
    
    (var-set reward-nonce reward-id)
    (ok reward-id)
  )
)

(define-public (award-teaching-reward
  (recipient principal)
  (hours uint)
  (reason (string-ascii 200))
  )
  (let
    (
      (reward-id (+ (var-get reward-nonce) u1))
      (reward-amount (* hours reward-teaching))
      (user-balance (default-to
        { total-earned: u0, total-claimed: u0, pending-balance: u0, last-claim: u0, reward-tier: u1 }
        (map-get? user-balances recipient)
      ))
      (contributions (default-to
        { donations-made: u0, tournaments-organized: u0, teaching-hours: u0,
          maintenance-tasks: u0, reports-submitted: u0, total-contribution-score: u0 }
        (map-get? contribution-records recipient)
      ))
    )
    (asserts! (> hours u0) err-invalid-input)
    (asserts! (<= hours u100) err-invalid-input)
    
    (map-set reward-records
      reward-id
      {
        recipient: recipient,
        reward-type: "teaching",
        amount: reward-amount,
        reason: reason,
        awarded-by: tx-sender,
        awarded-at: stacks-block-height,
        claimed: false,
        claimed-at: none
      }
    )
    
    (map-set user-balances
      recipient
      (merge user-balance {
        total-earned: (+ (get total-earned user-balance) reward-amount),
        pending-balance: (+ (get pending-balance user-balance) reward-amount)
      })
    )
    
    (map-set contribution-records
      recipient
      (merge contributions {
        teaching-hours: (+ (get teaching-hours contributions) hours),
        total-contribution-score: (+ (get total-contribution-score contributions) (* hours u3))
      })
    )
    
    (var-set reward-nonce reward-id)
    (ok reward-id)
  )
)

(define-public (award-maintenance-reward
  (recipient principal)
  (task-complexity uint)
  (reason (string-ascii 200))
  )
  (let
    (
      (reward-id (+ (var-get reward-nonce) u1))
      (reward-amount (* task-complexity reward-maintenance))
      (user-balance (default-to
        { total-earned: u0, total-claimed: u0, pending-balance: u0, last-claim: u0, reward-tier: u1 }
        (map-get? user-balances recipient)
      ))
      (contributions (default-to
        { donations-made: u0, tournaments-organized: u0, teaching-hours: u0,
          maintenance-tasks: u0, reports-submitted: u0, total-contribution-score: u0 }
        (map-get? contribution-records recipient)
      ))
    )
    (asserts! (and (>= task-complexity u1) (<= task-complexity u5)) err-invalid-input)
    
    (map-set reward-records
      reward-id
      {
        recipient: recipient,
        reward-type: "maintenance",
        amount: reward-amount,
        reason: reason,
        awarded-by: tx-sender,
        awarded-at: stacks-block-height,
        claimed: false,
        claimed-at: none
      }
    )
    
    (map-set user-balances
      recipient
      (merge user-balance {
        total-earned: (+ (get total-earned user-balance) reward-amount),
        pending-balance: (+ (get pending-balance user-balance) reward-amount)
      })
    )
    
    (map-set contribution-records
      recipient
      (merge contributions {
        maintenance-tasks: (+ (get maintenance-tasks contributions) u1),
        total-contribution-score: (+ (get total-contribution-score contributions) u20)
      })
    )
    
    (var-set reward-nonce reward-id)
    (ok reward-id)
  )
)

(define-public (claim-rewards)
  (let
    (
      (user-balance (unwrap! (map-get? user-balances tx-sender) err-not-found))
      (pending (get pending-balance user-balance))
    )
    (asserts! (> pending u0) err-insufficient-balance)
    (asserts! (<= pending (var-get treasury-balance)) err-insufficient-balance)
    
    (map-set user-balances
      tx-sender
      (merge user-balance {
        total-claimed: (+ (get total-claimed user-balance) pending),
        pending-balance: u0,
        last-claim: stacks-block-height
      })
    )
    
    (var-set treasury-balance (- (var-get treasury-balance) pending))
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) pending))
    (ok pending)
  )
)

(define-public (verify-contributor
  (contributor principal)
  (notes (string-ascii 200))
  )
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set verified-contributors
      contributor
      {
        verified: true,
        verified-by: tx-sender,
        verified-at: stacks-block-height,
        verification-notes: notes
      }
    )
    (ok true)
  )
)

(define-public (update-reward-tier (user principal) (new-tier uint))
  (let
    (
      (user-balance (unwrap! (map-get? user-balances user) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-tier u5) err-invalid-input)
    
    (map-set user-balances
      user
      (merge user-balance { reward-tier: new-tier })
    )
    (ok true)
  )
)

(define-public (fund-treasury (amount uint))
  (begin
    (asserts! (> amount u0) err-invalid-input)
    (var-set treasury-balance (+ (var-get treasury-balance) amount))
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-user-balance (user principal))
  (ok (map-get? user-balances user))
)

(define-read-only (get-reward-record (reward-id uint))
  (ok (map-get? reward-records reward-id))
)

(define-read-only (get-contribution-record (user principal))
  (ok (map-get? contribution-records user))
)

(define-read-only (is-verified-contributor (user principal))
  (match (map-get? verified-contributors user)
    record (ok (get verified record))
    (ok false)
  )
)

(define-read-only (get-treasury-balance)
  (ok (var-get treasury-balance))
)

(define-read-only (get-total-rewards-distributed)
  (ok (var-get total-rewards-distributed))
)

(define-read-only (calculate-user-tier (user principal))
  (match (map-get? contribution-records user)
    record
      (let
        ((score (get total-contribution-score record)))
        (ok
          (if (>= score u1000) u5
          (if (>= score u500) u4
          (if (>= score u200) u3
          (if (>= score u50) u2
          u1))))
        )
      )
    (ok u1)
  )
)

(define-read-only (get-pending-rewards (user principal))
  (match (map-get? user-balances user)
    balance (ok (get pending-balance balance))
    (ok u0)
  )
)

(define-read-only (get-lifetime-earnings (user principal))
  (match (map-get? user-balances user)
    balance (ok (get total-earned balance))
    (ok u0)
  )
)

(define-read-only (calculate-reward-with-multiplier (base-amount uint) (tier uint))
  (ok (* base-amount
    (if (is-eq tier u5) u2
    (if (is-eq tier u4) u175
    (if (is-eq tier u3) u150
    (if (is-eq tier u2) u125
    u100))))
  ))
)

;; title: strategic-thinking-rewards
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

