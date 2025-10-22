;; Tournament Event System Contract
;; Schedule community tournaments, track player ratings, and coordinate prize distribution

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-already-exists (err u302))
(define-constant err-invalid-input (err u303))
(define-constant err-unauthorized (err u304))
(define-constant err-tournament-full (err u305))
(define-constant err-already-registered (err u306))
(define-constant err-not-registered (err u307))
(define-constant err-tournament-ended (err u308))

;; Data Variables
(define-data-var tournament-nonce uint u0)
(define-data-var match-nonce uint u0)
(define-data-var total-tournaments uint u0)
(define-data-var total-matches uint u0)

;; Data Maps
(define-map tournaments
  uint
  {
    organizer: principal,
    name: (string-ascii 100),
    location-id: uint,
    start-block: uint,
    end-block: uint,
    max-players: uint,
    current-players: uint,
    entry-fee: uint,
    prize-pool: uint,
    status: (string-ascii 20),
    tournament-type: (string-ascii 30),
    time-control: (string-ascii 30)
  }
)

(define-map tournament-registrations
  { tournament-id: uint, player: principal }
  {
    registered-at: uint,
    paid-fee: bool,
    current-rating: uint,
    matches-played: uint,
    matches-won: uint,
    points: uint,
    eliminated: bool
  }
)

(define-map player-ratings
  principal
  {
    current-rating: uint,
    peak-rating: uint,
    total-tournaments: uint,
    total-matches: uint,
    wins: uint,
    losses: uint,
    draws: uint,
    last-updated: uint
  }
)

(define-map tournament-matches
  uint
  {
    tournament-id: uint,
    round: uint,
    white-player: principal,
    black-player: principal,
    result: (string-ascii 10),
    winner: (optional principal),
    played-at: uint,
    verified: bool
  }
)

(define-map prize-distributions
  { tournament-id: uint, position: uint }
  {
    player: principal,
    amount: uint,
    distributed: bool,
    distributed-at: (optional uint)
  }
)

(define-map organizer-statistics
  principal
  {
    tournaments-organized: uint,
    total-participants: uint,
    total-prize-distributed: uint,
    reputation-score: uint
  }
)

;; Public Functions

(define-public (create-tournament
  (name (string-ascii 100))
  (location-id uint)
  (start-block uint)
  (end-block uint)
  (max-players uint)
  (entry-fee uint)
  (tournament-type (string-ascii 30))
  (time-control (string-ascii 30))
  )
  (let
    (
      (tournament-id (+ (var-get tournament-nonce) u1))
      (organizer-stats (default-to
        { tournaments-organized: u0, total-participants: u0, total-prize-distributed: u0, reputation-score: u0 }
        (map-get? organizer-statistics tx-sender)
      ))
    )
    (asserts! (> (len name) u0) err-invalid-input)
    (asserts! (> start-block stacks-block-height) err-invalid-input)
    (asserts! (> end-block start-block) err-invalid-input)
    (asserts! (and (>= max-players u2) (<= max-players u128)) err-invalid-input)
    
    (map-set tournaments
      tournament-id
      {
        organizer: tx-sender,
        name: name,
        location-id: location-id,
        start-block: start-block,
        end-block: end-block,
        max-players: max-players,
        current-players: u0,
        entry-fee: entry-fee,
        prize-pool: u0,
        status: "upcoming",
        tournament-type: tournament-type,
        time-control: time-control
      }
    )
    
    (map-set organizer-statistics
      tx-sender
      (merge organizer-stats {
        tournaments-organized: (+ (get tournaments-organized organizer-stats) u1),
        reputation-score: (+ (get reputation-score organizer-stats) u3)
      })
    )
    
    (var-set tournament-nonce tournament-id)
    (var-set total-tournaments (+ (var-get total-tournaments) u1))
    (ok tournament-id)
  )
)

(define-public (register-for-tournament
  (tournament-id uint)
  (current-rating uint)
  )
  (let
    (
      (tournament (unwrap! (map-get? tournaments tournament-id) err-not-found))
      (player-stats (default-to
        { current-rating: u1200, peak-rating: u1200, total-tournaments: u0, total-matches: u0,
          wins: u0, losses: u0, draws: u0, last-updated: u0 }
        (map-get? player-ratings tx-sender)
      ))
    )
    (asserts! (< (get current-players tournament) (get max-players tournament)) err-tournament-full)
    (asserts! (is-none (map-get? tournament-registrations { tournament-id: tournament-id, player: tx-sender }))
      err-already-registered)
    (asserts! (< stacks-block-height (get start-block tournament)) err-invalid-input)
    
    (map-set tournament-registrations
      { tournament-id: tournament-id, player: tx-sender }
      {
        registered-at: stacks-block-height,
        paid-fee: true,
        current-rating: current-rating,
        matches-played: u0,
        matches-won: u0,
        points: u0,
        eliminated: false
      }
    )
    
    (map-set tournaments
      tournament-id
      (merge tournament {
        current-players: (+ (get current-players tournament) u1),
        prize-pool: (+ (get prize-pool tournament) (get entry-fee tournament))
      })
    )
    
    (map-set player-ratings
      tx-sender
      (merge player-stats {
        total-tournaments: (+ (get total-tournaments player-stats) u1)
      })
    )
    
    (ok true)
  )
)

(define-public (record-match-result
  (tournament-id uint)
  (round uint)
  (white-player principal)
  (black-player principal)
  (result (string-ascii 10))
  (winner (optional principal))
  )
  (let
    (
      (tournament (unwrap! (map-get? tournaments tournament-id) err-not-found))
      (match-id (+ (var-get match-nonce) u1))
      (white-reg (unwrap! (map-get? tournament-registrations { tournament-id: tournament-id, player: white-player })
        err-not-registered))
      (black-reg (unwrap! (map-get? tournament-registrations { tournament-id: tournament-id, player: black-player })
        err-not-registered))
    )
    (asserts! (is-eq tx-sender (get organizer tournament)) err-unauthorized)
    (asserts! (>= stacks-block-height (get start-block tournament)) err-invalid-input)
    (asserts! (<= stacks-block-height (get end-block tournament)) err-tournament-ended)
    
    (map-set tournament-matches
      match-id
      {
        tournament-id: tournament-id,
        round: round,
        white-player: white-player,
        black-player: black-player,
        result: result,
        winner: winner,
        played-at: stacks-block-height,
        verified: true
      }
    )
    
    (map-set tournament-registrations
      { tournament-id: tournament-id, player: white-player }
      (merge white-reg {
        matches-played: (+ (get matches-played white-reg) u1),
        matches-won: (if (is-eq (some white-player) winner)
          (+ (get matches-won white-reg) u1)
          (get matches-won white-reg)),
        points: (+ (get points white-reg)
          (if (is-eq (some white-player) winner) u3
            (if (is-eq result "draw") u1 u0)))
      })
    )
    
    (map-set tournament-registrations
      { tournament-id: tournament-id, player: black-player }
      (merge black-reg {
        matches-played: (+ (get matches-played black-reg) u1),
        matches-won: (if (is-eq (some black-player) winner)
          (+ (get matches-won black-reg) u1)
          (get matches-won black-reg)),
        points: (+ (get points black-reg)
          (if (is-eq (some black-player) winner) u3
            (if (is-eq result "draw") u1 u0)))
      })
    )
    
    (var-set match-nonce match-id)
    (var-set total-matches (+ (var-get total-matches) u1))
    (ok match-id)
  )
)

(define-public (update-player-rating
  (player principal)
  (new-rating uint)
  )
  (let
    (
      (player-stats (default-to
        { current-rating: u1200, peak-rating: u1200, total-tournaments: u0, total-matches: u0,
          wins: u0, losses: u0, draws: u0, last-updated: u0 }
        (map-get? player-ratings player)
      ))
      (new-peak (if (> new-rating (get peak-rating player-stats))
        new-rating
        (get peak-rating player-stats)))
    )
    (map-set player-ratings
      player
      (merge player-stats {
        current-rating: new-rating,
        peak-rating: new-peak,
        last-updated: stacks-block-height
      })
    )
    (ok true)
  )
)

(define-public (distribute-prize
  (tournament-id uint)
  (position uint)
  (player principal)
  (amount uint)
  )
  (let
    (
      (tournament (unwrap! (map-get? tournaments tournament-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get organizer tournament)) err-unauthorized)
    (asserts! (is-eq (get status tournament) "completed") err-invalid-input)
    
    (map-set prize-distributions
      { tournament-id: tournament-id, position: position }
      {
        player: player,
        amount: amount,
        distributed: true,
        distributed-at: (some stacks-block-height)
      }
    )
    (ok true)
  )
)

(define-public (update-tournament-status
  (tournament-id uint)
  (new-status (string-ascii 20))
  )
  (let
    (
      (tournament (unwrap! (map-get? tournaments tournament-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get organizer tournament)) err-unauthorized)
    
    (map-set tournaments
      tournament-id
      (merge tournament { status: new-status })
    )
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-tournament (tournament-id uint))
  (ok (map-get? tournaments tournament-id))
)

(define-read-only (get-tournament-registration (tournament-id uint) (player principal))
  (ok (map-get? tournament-registrations { tournament-id: tournament-id, player: player }))
)

(define-read-only (get-player-rating (player principal))
  (ok (map-get? player-ratings player))
)

(define-read-only (get-match (match-id uint))
  (ok (map-get? tournament-matches match-id))
)

(define-read-only (get-prize-distribution (tournament-id uint) (position uint))
  (ok (map-get? prize-distributions { tournament-id: tournament-id, position: position }))
)

(define-read-only (get-organizer-statistics (organizer principal))
  (ok (map-get? organizer-statistics organizer))
)

(define-read-only (get-total-tournaments)
  (ok (var-get total-tournaments))
)

(define-read-only (get-total-matches)
  (ok (var-get total-matches))
)

(define-read-only (is-tournament-active (tournament-id uint))
  (match (map-get? tournaments tournament-id)
    tournament
      (ok (and
        (>= stacks-block-height (get start-block tournament))
        (<= stacks-block-height (get end-block tournament))
        (is-eq (get status tournament) "active")
      ))
    err-not-found
  )
)

(define-read-only (calculate-player-win-rate (player principal))
  (match (map-get? player-ratings player)
    stats
      (let
        (
          (total-games (get total-matches stats))
          (wins (get wins stats))
        )
        (if (> total-games u0)
          (ok (/ (* wins u100) total-games))
          (ok u0)
        )
      )
    (ok u0)
  )
)

;; title: tournament-event-system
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

