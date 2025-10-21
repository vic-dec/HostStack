;; title: HostStack
;; version: 1.0.0
;; summary: A hospitality invoicing protocol for hotels and restaurants
;; description: Handles invoicing, split billing, and group reservations for hospitality businesses

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-already-paid (err u105))
(define-constant err-invalid-split (err u106))
(define-constant err-not-participant (err u107))
(define-constant err-reservation-closed (err u108))

;; data vars
(define-data-var invoice-nonce uint u0)
(define-data-var reservation-nonce uint u0)

;; data maps

;; Invoice storage
(define-map invoices
    uint
    {
        business: principal,
        total-amount: uint,
        paid-amount: uint,
        status: (string-ascii 20),
        created-at: uint,
        reservation-id: (optional uint),
        description: (string-utf8 256)
    }
)

;; Group reservations
(define-map reservations
    uint
    {
        business: principal,
        organizer: principal,
        total-participants: uint,
        status: (string-ascii 20),
        created-at: uint,
        name: (string-utf8 100)
    }
)

;; Reservation participants
(define-map reservation-participants
    { reservation-id: uint, participant: principal }
    {
        joined-at: uint,
        active: bool
    }
)

;; Split bill assignments - tracks how much each participant owes for an invoice
(define-map split-bills
    { invoice-id: uint, participant: principal }
    {
        amount-owed: uint,
        amount-paid: uint,
        paid: bool
    }
)

;; Business registry
(define-map businesses
    principal
    {
        name: (string-utf8 100),
        business-type: (string-ascii 20),
        active: bool,
        registered-at: uint
    }
)

;; read only functions

;; Get invoice details
(define-read-only (get-invoice (invoice-id uint))
    (ok (map-get? invoices invoice-id))
)

;; Get reservation details
(define-read-only (get-reservation (reservation-id uint))
    (ok (map-get? reservations reservation-id))
)

;; Get participant info for a reservation
(define-read-only (get-participant-info (reservation-id uint) (participant principal))
    (ok (map-get? reservation-participants { reservation-id: reservation-id, participant: participant }))
)

;; Get split bill details for a participant
(define-read-only (get-split-bill (invoice-id uint) (participant principal))
    (ok (map-get? split-bills { invoice-id: invoice-id, participant: participant }))
)

;; Get business details
(define-read-only (get-business (business principal))
    (ok (map-get? businesses business))
)

;; Get current invoice nonce
(define-read-only (get-invoice-nonce)
    (ok (var-get invoice-nonce))
)

;; Get current reservation nonce
(define-read-only (get-reservation-nonce)
    (ok (var-get reservation-nonce))
)

;; Check if user is participant in reservation
(define-read-only (is-reservation-participant (reservation-id uint) (participant principal))
    (match (map-get? reservation-participants { reservation-id: reservation-id, participant: participant })
        participant-data (ok (get active participant-data))
        (ok false)
    )
)

;; public functions

;; Register a business (hotel or restaurant)
(define-public (register-business (name (string-utf8 100)) (business-type (string-ascii 20)))
    (let
        (
            (caller tx-sender)
        )
        (asserts! (is-none (map-get? businesses caller)) err-already-exists)
        (ok (map-set businesses caller {
            name: name,
            business-type: business-type,
            active: true,
            registered-at: stacks-block-height
        }))
    )
)

;; Create a group reservation
(define-public (create-reservation (name (string-utf8 100)))
    (let
        (
            (reservation-id (+ (var-get reservation-nonce) u1))
            (caller tx-sender)
        )
        (asserts! (is-some (map-get? businesses caller)) err-unauthorized)

        (map-set reservations reservation-id {
            business: caller,
            organizer: caller,
            total-participants: u0,
            status: "open",
            created-at: stacks-block-height,
            name: name
        })

        (var-set reservation-nonce reservation-id)
        (ok reservation-id)
    )
)

;; Add participant to a reservation
(define-public (join-reservation (reservation-id uint) (participant principal))
    (let
        (
            (reservation (unwrap! (map-get? reservations reservation-id) err-not-found))
            (caller tx-sender)
        )
        (asserts! (or (is-eq caller (get business reservation)) (is-eq caller participant)) err-unauthorized)
        (asserts! (is-eq (get status reservation) "open") err-reservation-closed)
        (asserts! (is-none (map-get? reservation-participants { reservation-id: reservation-id, participant: participant })) err-already-exists)

        (map-set reservation-participants
            { reservation-id: reservation-id, participant: participant }
            { joined-at: stacks-block-height, active: true }
        )

        (ok (map-set reservations reservation-id
            (merge reservation { total-participants: (+ (get total-participants reservation) u1) })
        ))
    )
)

;; Close a reservation (no more participants can join)
(define-public (close-reservation (reservation-id uint))
    (let
        (
            (reservation (unwrap! (map-get? reservations reservation-id) err-not-found))
            (caller tx-sender)
        )
        (asserts! (is-eq caller (get business reservation)) err-unauthorized)
        (asserts! (is-eq (get status reservation) "open") err-already-paid)

        (ok (map-set reservations reservation-id
            (merge reservation { status: "closed" })
        ))
    )
)

;; Create an invoice
(define-public (create-invoice
    (total-amount uint)
    (description (string-utf8 256))
    (reservation-id (optional uint)))
    (let
        (
            (invoice-id (+ (var-get invoice-nonce) u1))
            (caller tx-sender)
        )
        (asserts! (is-some (map-get? businesses caller)) err-unauthorized)
        (asserts! (> total-amount u0) err-invalid-amount)

        ;; If reservation-id provided, verify it exists
        (match reservation-id
            res-id (asserts! (is-some (map-get? reservations res-id)) err-not-found)
            true
        )

        (map-set invoices invoice-id {
            business: caller,
            total-amount: total-amount,
            paid-amount: u0,
            status: "pending",
            created-at: stacks-block-height,
            reservation-id: reservation-id,
            description: description
        })

        (var-set invoice-nonce invoice-id)
        (ok invoice-id)
    )
)

;; Assign split bill to participants
(define-public (assign-split-bill (invoice-id uint) (participant principal) (amount uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
            (caller tx-sender)
        )
        (asserts! (is-eq caller (get business invoice)) err-unauthorized)
        (asserts! (> amount u0) err-invalid-amount)

        ;; If invoice has a reservation, verify participant is in it
        (match (get reservation-id invoice)
            res-id (asserts! (is-eq (unwrap! (is-reservation-participant res-id participant) err-not-participant) true) err-not-participant)
            true
        )

        (ok (map-set split-bills
            { invoice-id: invoice-id, participant: participant }
            {
                amount-owed: amount,
                amount-paid: u0,
                paid: false
            }
        ))
    )
)

;; Pay split bill portion
(define-public (pay-split-bill (invoice-id uint) (amount uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
            (caller tx-sender)
            (split-bill (unwrap! (map-get? split-bills { invoice-id: invoice-id, participant: caller }) err-not-found))
        )
        (asserts! (not (get paid split-bill)) err-already-paid)
        (asserts! (>= amount (get amount-owed split-bill)) err-invalid-amount)

        ;; Transfer payment to business
        (try! (stx-transfer? amount caller (get business invoice)))

        ;; Update split bill
        (map-set split-bills
            { invoice-id: invoice-id, participant: caller }
            (merge split-bill {
                amount-paid: amount,
                paid: true
            })
        )

        ;; Update invoice paid amount
        (ok (map-set invoices invoice-id
            (merge invoice {
                paid-amount: (+ (get paid-amount invoice) amount)
            })
        ))
    )
)

;; Pay full invoice
(define-public (pay-invoice (invoice-id uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
            (caller tx-sender)
            (amount-due (- (get total-amount invoice) (get paid-amount invoice)))
        )
        (asserts! (not (is-eq (get status invoice) "paid")) err-already-paid)
        (asserts! (> amount-due u0) err-invalid-amount)

        ;; Transfer payment to business
        (try! (stx-transfer? amount-due caller (get business invoice)))

        ;; Update invoice
        (ok (map-set invoices invoice-id
            (merge invoice {
                paid-amount: (get total-amount invoice),
                status: "paid"
            })
        ))
    )
)

;; Mark invoice as completed (can only be done by business when fully paid)
(define-public (complete-invoice (invoice-id uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
            (caller tx-sender)
        )
        (asserts! (is-eq caller (get business invoice)) err-unauthorized)
        (asserts! (is-eq (get paid-amount invoice) (get total-amount invoice)) err-invalid-amount)

        (ok (map-set invoices invoice-id
            (merge invoice { status: "completed" })
        ))
    )
)
