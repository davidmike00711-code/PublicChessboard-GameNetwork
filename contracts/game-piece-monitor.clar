;; Game Piece Monitor Contract
;; Track missing pieces, coordinate replacements, and manage weatherproofing

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-invalid-input (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-already-fulfilled (err u205))

;; Piece types
(define-constant piece-pawn u1)
(define-constant piece-knight u2)
(define-constant piece-bishop u3)
(define-constant piece-rook u4)
(define-constant piece-queen u5)
(define-constant piece-king u6)

;; Data Variables
(define-data-var report-nonce uint u0)
(define-data-var replacement-nonce uint u0)
(define-data-var total-reports uint u0)
(define-data-var total-replacements uint u0)

;; Data Maps
(define-map piece-reports
  uint
  {
    reporter: principal,
    location-id: uint,
    piece-type: uint,
    piece-color: (string-ascii 10),
    quantity: uint,
    urgency: uint,
    reported-at: uint,
    status: (string-ascii 20),
    fulfilled-by: (optional principal),
    fulfilled-at: (optional uint)
  }
)

(define-map location-piece-inventory
  uint
  {
    white-pawns: uint,
    white-knights: uint,
    white-bishops: uint,
    white-rooks: uint,
    white-queens: uint,
    white-kings: uint,
    black-pawns: uint,
    black-knights: uint,
    black-bishops: uint,
    black-rooks: uint,
    black-queens: uint,
    black-kings: uint,
    last-updated: uint
  }
)

(define-map weatherproofing-status
  uint
  {
    has-coating: bool,
    coating-type: (string-ascii 50),
    last-treatment: uint,
    next-treatment-due: uint,
    treatment-provider: (optional principal)
  }
)

(define-map replacement-requests
  uint
  {
    requester: principal,
    location-id: uint,
    piece-type: uint,
    piece-color: (string-ascii 10),
    quantity: uint,
    priority: uint,
    requested-at: uint,
    fulfilled: bool,
    fulfiller: (optional principal),
    fulfilled-at: (optional uint),
    notes: (string-ascii 200)
  }
)

(define-map user-contributions
  principal
  {
    reports-submitted: uint,
    replacements-fulfilled: uint,
    total-pieces-donated: uint,
    reputation-score: uint
  }
)

;; Public Functions

(define-public (report-missing-pieces
  (location-id uint)
  (piece-type uint)
  (piece-color (string-ascii 10))
  (quantity uint)
  (urgency uint)
  )
  (let
    (
      (report-id (+ (var-get report-nonce) u1))
      (user-stats (default-to
        { reports-submitted: u0, replacements-fulfilled: u0, total-pieces-donated: u0, reputation-score: u0 }
        (map-get? user-contributions tx-sender)
      ))
    )
    (asserts! (and (>= piece-type u1) (<= piece-type u6)) err-invalid-input)
    (asserts! (> quantity u0) err-invalid-input)
    (asserts! (<= urgency u5) err-invalid-input)
    
    (map-set piece-reports
      report-id
      {
        reporter: tx-sender,
        location-id: location-id,
        piece-type: piece-type,
        piece-color: piece-color,
        quantity: quantity,
        urgency: urgency,
        reported-at: stacks-block-height,
        status: "open",
        fulfilled-by: none,
        fulfilled-at: none
      }
    )
    
    (map-set user-contributions
      tx-sender
      (merge user-stats {
        reports-submitted: (+ (get reports-submitted user-stats) u1),
        reputation-score: (+ (get reputation-score user-stats) u1)
      })
    )
    
    (var-set report-nonce report-id)
    (var-set total-reports (+ (var-get total-reports) u1))
    (ok report-id)
  )
)

(define-public (update-piece-inventory
  (location-id uint)
  (white-pawns uint) (white-knights uint) (white-bishops uint)
  (white-rooks uint) (white-queens uint) (white-kings uint)
  (black-pawns uint) (black-knights uint) (black-bishops uint)
  (black-rooks uint) (black-queens uint) (black-kings uint)
  )
  (begin
    (asserts! (<= white-pawns u8) err-invalid-input)
    (asserts! (<= black-pawns u8) err-invalid-input)
    (asserts! (<= white-knights u2) err-invalid-input)
    (asserts! (<= black-knights u2) err-invalid-input)
    
    (map-set location-piece-inventory
      location-id
      {
        white-pawns: white-pawns,
        white-knights: white-knights,
        white-bishops: white-bishops,
        white-rooks: white-rooks,
        white-queens: white-queens,
        white-kings: white-kings,
        black-pawns: black-pawns,
        black-knights: black-knights,
        black-bishops: black-bishops,
        black-rooks: black-rooks,
        black-queens: black-queens,
        black-kings: black-kings,
        last-updated: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-public (create-replacement-request
  (location-id uint)
  (piece-type uint)
  (piece-color (string-ascii 10))
  (quantity uint)
  (priority uint)
  (notes (string-ascii 200))
  )
  (let
    (
      (request-id (+ (var-get replacement-nonce) u1))
    )
    (asserts! (and (>= piece-type u1) (<= piece-type u6)) err-invalid-input)
    (asserts! (> quantity u0) err-invalid-input)
    (asserts! (<= priority u5) err-invalid-input)
    
    (map-set replacement-requests
      request-id
      {
        requester: tx-sender,
        location-id: location-id,
        piece-type: piece-type,
        piece-color: piece-color,
        quantity: quantity,
        priority: priority,
        requested-at: stacks-block-height,
        fulfilled: false,
        fulfiller: none,
        fulfilled-at: none,
        notes: notes
      }
    )
    
    (var-set replacement-nonce request-id)
    (var-set total-replacements (+ (var-get total-replacements) u1))
    (ok request-id)
  )
)

(define-public (fulfill-replacement-request
  (request-id uint)
  )
  (let
    (
      (request (unwrap! (map-get? replacement-requests request-id) err-not-found))
      (user-stats (default-to
        { reports-submitted: u0, replacements-fulfilled: u0, total-pieces-donated: u0, reputation-score: u0 }
        (map-get? user-contributions tx-sender)
      ))
    )
    (asserts! (not (get fulfilled request)) err-already-fulfilled)
    
    (map-set replacement-requests
      request-id
      (merge request {
        fulfilled: true,
        fulfiller: (some tx-sender),
        fulfilled-at: (some stacks-block-height)
      })
    )
    
    (map-set user-contributions
      tx-sender
      (merge user-stats {
        replacements-fulfilled: (+ (get replacements-fulfilled user-stats) u1),
        total-pieces-donated: (+ (get total-pieces-donated user-stats) (get quantity request)),
        reputation-score: (+ (get reputation-score user-stats) u5)
      })
    )
    
    (ok true)
  )
)

(define-public (update-weatherproofing
  (location-id uint)
  (has-coating bool)
  (coating-type (string-ascii 50))
  (next-treatment-blocks uint)
  )
  (begin
    (map-set weatherproofing-status
      location-id
      {
        has-coating: has-coating,
        coating-type: coating-type,
        last-treatment: stacks-block-height,
        next-treatment-due: (+ stacks-block-height next-treatment-blocks),
        treatment-provider: (some tx-sender)
      }
    )
    (ok true)
  )
)

(define-public (mark-report-resolved (report-id uint))
  (let
    (
      (report (unwrap! (map-get? piece-reports report-id) err-not-found))
    )
    (asserts! (or
      (is-eq tx-sender (get reporter report))
      (is-eq tx-sender contract-owner)
    ) err-unauthorized)
    
    (map-set piece-reports
      report-id
      (merge report {
        status: "resolved",
        fulfilled-by: (some tx-sender),
        fulfilled-at: (some stacks-block-height)
      })
    )
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-piece-report (report-id uint))
  (ok (map-get? piece-reports report-id))
)

(define-read-only (get-location-inventory (location-id uint))
  (ok (map-get? location-piece-inventory location-id))
)

(define-read-only (get-weatherproofing-status (location-id uint))
  (ok (map-get? weatherproofing-status location-id))
)

(define-read-only (get-replacement-request (request-id uint))
  (ok (map-get? replacement-requests request-id))
)

(define-read-only (get-user-contributions (user principal))
  (ok (map-get? user-contributions user))
)

(define-read-only (get-total-reports)
  (ok (var-get total-reports))
)

(define-read-only (get-total-replacements)
  (ok (var-get total-replacements))
)

(define-read-only (needs-weatherproofing (location-id uint))
  (match (map-get? weatherproofing-status location-id)
    status (ok (>= stacks-block-height (get next-treatment-due status)))
    (ok true)
  )
)

(define-read-only (calculate-missing-pieces (location-id uint))
  (match (map-get? location-piece-inventory location-id)
    inventory
      (let
        (
          (expected-pieces u32)
          (actual-pieces (+
            (get white-pawns inventory) (get white-knights inventory)
            (get white-bishops inventory) (get white-rooks inventory)
            (get white-queens inventory) (get white-kings inventory)
            (get black-pawns inventory) (get black-knights inventory)
            (get black-bishops inventory) (get black-rooks inventory)
            (get black-queens inventory) (get black-kings inventory)
          ))
        )
        (ok (- expected-pieces actual-pieces))
      )
    (ok u32)
  )
)

(define-read-only (is-inventory-complete (location-id uint))
  (match (map-get? location-piece-inventory location-id)
    inventory
      (ok (and
        (is-eq (get white-pawns inventory) u8)
        (is-eq (get white-knights inventory) u2)
        (is-eq (get white-bishops inventory) u2)
        (is-eq (get white-rooks inventory) u2)
        (is-eq (get white-queens inventory) u1)
        (is-eq (get white-kings inventory) u1)
        (is-eq (get black-pawns inventory) u8)
        (is-eq (get black-knights inventory) u2)
        (is-eq (get black-bishops inventory) u2)
        (is-eq (get black-rooks inventory) u2)
        (is-eq (get black-queens inventory) u1)
        (is-eq (get black-kings inventory) u1)
      ))
    (ok false)
  )
)

;; title: game-piece-monitor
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

