(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-EXISTS (err u101))
(define-constant ERR-NOT-FOUND (err u102))
(define-constant ERR-INVALID-STATE (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-EXPIRED (err u105))


(define-constant ERR-ALREADY-RATED (err u107))
(define-constant ERR-INVALID-RATING (err u108))

(define-data-var contract-owner principal tx-sender)
(define-data-var escrow-nonce uint u0)

(define-map escrows uint {
    client: principal,
    freelancer: principal,
    total-amount: uint,
    milestone-count: uint,
    current-milestone: uint,
    status: (string-ascii 20)
})

(define-map milestones {escrow-id: uint, milestone-id: uint} {
    amount: uint,
    description: (string-ascii 100),
    submitted: bool,
    approved: bool,
    released: bool,
    submission-block: uint
})

(define-map disputes uint {
    escrow-id: uint,
    milestone-id: uint,
    raised-by: principal,
    reason: (string-ascii 200),
    votes-for: uint,
    votes-against: uint,
    resolved: bool,
    resolution-block: uint
})

(define-map arbitrators principal {
    stake: uint,
    reputation: uint,
    active: bool
})

(define-map dispute-votes {dispute-id: uint, voter: principal} bool)

(define-public (register-arbitrator (stake uint))
    (let ((caller tx-sender))
        (asserts! (>= (stx-get-balance caller) stake) ERR-INSUFFICIENT-FUNDS)
        (try! (stx-transfer? stake caller (as-contract tx-sender)))
        (ok (map-set arbitrators caller {
            stake: stake,
            reputation: u100,
            active: true
        }))
    )
)

(define-public (create-escrow (freelancer principal) (total-amount uint) (milestone-count uint))
    (let ((escrow-id (+ (var-get escrow-nonce) u1))
          (caller tx-sender))
        (asserts! (> total-amount u0) ERR-INSUFFICIENT-FUNDS)
        (asserts! (> milestone-count u0) ERR-INVALID-STATE)
        (asserts! (>= (stx-get-balance caller) total-amount) ERR-INSUFFICIENT-FUNDS)
        (try! (stx-transfer? total-amount caller (as-contract tx-sender)))
        (map-set escrows escrow-id {
            client: caller,
            freelancer: freelancer,
            total-amount: total-amount,
            milestone-count: milestone-count,
            current-milestone: u1,
            status: "active"
        })
        (var-set escrow-nonce escrow-id)
        (ok escrow-id)
    )
)

(define-public (set-milestone (escrow-id uint) (milestone-id uint) (amount uint) (description (string-ascii 100)))
    (let ((escrow (unwrap! (map-get? escrows escrow-id) ERR-NOT-FOUND))
          (caller tx-sender))
        (asserts! (or (is-eq caller (get client escrow)) (is-eq caller (get freelancer escrow))) ERR-NOT-AUTHORIZED)
        (asserts! (<= milestone-id (get milestone-count escrow)) ERR-INVALID-STATE)
        (ok (map-set milestones {escrow-id: escrow-id, milestone-id: milestone-id} {
            amount: amount,
            description: description,
            submitted: false,
            approved: false,
            released: false,
            submission-block: u0
        }))
    )
)

(define-public (submit-milestone (escrow-id uint) (milestone-id uint))
    (let ((escrow (unwrap! (map-get? escrows escrow-id) ERR-NOT-FOUND))
          (milestone (unwrap! (map-get? milestones {escrow-id: escrow-id, milestone-id: milestone-id}) ERR-NOT-FOUND))
          (caller tx-sender))
        (asserts! (is-eq caller (get freelancer escrow)) ERR-NOT-AUTHORIZED)
        (asserts! (not (get submitted milestone)) ERR-INVALID-STATE)
        (ok (map-set milestones {escrow-id: escrow-id, milestone-id: milestone-id}
            (merge milestone {
                submitted: true,
                submission-block: stacks-block-height
            })
        ))
    )
)

(define-public (approve-milestone (escrow-id uint) (milestone-id uint))
    (let ((escrow (unwrap! (map-get? escrows escrow-id) ERR-NOT-FOUND))
          (milestone (unwrap! (map-get? milestones {escrow-id: escrow-id, milestone-id: milestone-id}) ERR-NOT-FOUND))
          (caller tx-sender))
        (asserts! (is-eq caller (get client escrow)) ERR-NOT-AUTHORIZED)
        (asserts! (get submitted milestone) ERR-INVALID-STATE)
        (asserts! (not (get approved milestone)) ERR-INVALID-STATE)
        (ok (map-set milestones {escrow-id: escrow-id, milestone-id: milestone-id}
            (merge milestone { approved: true })
        ))
    )
)

(define-public (release-payment (escrow-id uint) (milestone-id uint))
    (let ((escrow (unwrap! (map-get? escrows escrow-id) ERR-NOT-FOUND))
          (milestone (unwrap! (map-get? milestones {escrow-id: escrow-id, milestone-id: milestone-id}) ERR-NOT-FOUND))
          (caller tx-sender))
        (asserts! (is-eq caller (get client escrow)) ERR-NOT-AUTHORIZED)
        (asserts! (get approved milestone) ERR-INVALID-STATE)
        (asserts! (not (get released milestone)) ERR-INVALID-STATE)
        (try! (as-contract (stx-transfer? (get amount milestone) tx-sender (get freelancer escrow))))
        (ok (map-set milestones {escrow-id: escrow-id, milestone-id: milestone-id}
            (merge milestone { released: true })
        ))
    )
)

(define-public (raise-dispute (escrow-id uint) (milestone-id uint) (reason (string-ascii 200)))
    (let ((escrow (unwrap! (map-get? escrows escrow-id) ERR-NOT-FOUND))
          (milestone (unwrap! (map-get? milestones {escrow-id: escrow-id, milestone-id: milestone-id}) ERR-NOT-FOUND))
          (dispute-id (+ (var-get escrow-nonce) u1000))
          (caller tx-sender))
        (asserts! (or (is-eq caller (get client escrow)) (is-eq caller (get freelancer escrow))) ERR-NOT-AUTHORIZED)
        (asserts! (get submitted milestone) ERR-INVALID-STATE)
        (asserts! (not (get released milestone)) ERR-INVALID-STATE)
        (map-set disputes dispute-id {
            escrow-id: escrow-id,
            milestone-id: milestone-id,
            raised-by: caller,
            reason: reason,
            votes-for: u0,
            votes-against: u0,
            resolved: false,
            resolution-block: u0
        })
        (ok dispute-id)
    )
)

(define-public (vote-dispute (dispute-id uint) (vote-for bool))
    (let ((dispute (unwrap! (map-get? disputes dispute-id) ERR-NOT-FOUND))
          (arbitrator (unwrap! (map-get? arbitrators tx-sender) ERR-NOT-AUTHORIZED))
          (caller tx-sender))
        (asserts! (get active arbitrator) ERR-NOT-AUTHORIZED)
        (asserts! (not (get resolved dispute)) ERR-INVALID-STATE)
        (asserts! (is-none (map-get? dispute-votes {dispute-id: dispute-id, voter: caller})) ERR-ALREADY-EXISTS)
        (map-set dispute-votes {dispute-id: dispute-id, voter: caller} vote-for)
        (ok (map-set disputes dispute-id
            (if vote-for
                (merge dispute { votes-for: (+ (get votes-for dispute) u1) })
                (merge dispute { votes-against: (+ (get votes-against dispute) u1) })
            )
        ))
    )
)

(define-public (resolve-dispute (dispute-id uint))
    (let ((dispute (unwrap! (map-get? disputes dispute-id) ERR-NOT-FOUND))
          (caller tx-sender))
        (asserts! (is-eq caller (var-get contract-owner)) ERR-NOT-AUTHORIZED)
        (asserts! (not (get resolved dispute)) ERR-INVALID-STATE)
        (asserts! (> (+ (get votes-for dispute) (get votes-against dispute)) u2) ERR-INVALID-STATE)
        (let ((resolution (> (get votes-for dispute) (get votes-against dispute))))
            (ok (map-set disputes dispute-id
                (merge dispute {
                    resolved: true,
                    resolution-block: stacks-block-height
                })
            ))
        )
    )
)

(define-read-only (get-escrow (escrow-id uint))
    (map-get? escrows escrow-id)
)

(define-read-only (get-milestone (escrow-id uint) (milestone-id uint))
    (map-get? milestones {escrow-id: escrow-id, milestone-id: milestone-id})
)

(define-read-only (get-dispute (dispute-id uint))
    (map-get? disputes dispute-id)
)

(define-read-only (get-arbitrator (arbitrator principal))
    (map-get? arbitrators arbitrator)
)


(define-constant ERR-EXTENSION-EXISTS (err u106))

(define-data-var extension-nonce uint u0)

(define-map extension-requests uint {
    escrow-id: uint,
    milestone-id: uint,
    requested-by: principal,
    additional-blocks: uint,
    reason: (string-ascii 150),
    approved-by-client: bool,
    approved-by-freelancer: bool,
    status: (string-ascii 15),
    requested-at: uint
})

(define-public (request-extension (escrow-id uint) (milestone-id uint) (additional-blocks uint) (reason (string-ascii 150)))
    (let ((escrow (unwrap! (map-get? escrows escrow-id) ERR-NOT-FOUND))
          (milestone (unwrap! (map-get? milestones {escrow-id: escrow-id, milestone-id: milestone-id}) ERR-NOT-FOUND))
          (caller tx-sender)
          (extension-id (+ (var-get extension-nonce) u1)))
        (asserts! (or (is-eq caller (get client escrow)) (is-eq caller (get freelancer escrow))) ERR-NOT-AUTHORIZED)
        (asserts! (> additional-blocks u0) ERR-INVALID-STATE)
        (asserts! (not (get released milestone)) ERR-INVALID-STATE)
        (map-set extension-requests extension-id {
            escrow-id: escrow-id,
            milestone-id: milestone-id,
            requested-by: caller,
            additional-blocks: additional-blocks,
            reason: reason,
            approved-by-client: (is-eq caller (get client escrow)),
            approved-by-freelancer: (is-eq caller (get freelancer escrow)),
            status: "pending",
            requested-at: stacks-block-height
        })
        (var-set extension-nonce extension-id)
        (ok extension-id)
    )
)

(define-public (approve-extension (extension-id uint))
    (let ((extension (unwrap! (map-get? extension-requests extension-id) ERR-NOT-FOUND))
          (escrow (unwrap! (map-get? escrows (get escrow-id extension)) ERR-NOT-FOUND))
          (caller tx-sender))
        (asserts! (or (is-eq caller (get client escrow)) (is-eq caller (get freelancer escrow))) ERR-NOT-AUTHORIZED)
        (asserts! (not (is-eq caller (get requested-by extension))) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status extension) "pending") ERR-INVALID-STATE)
        (let ((is-client (is-eq caller (get client escrow)))
              (updated-extension (merge extension {
                  approved-by-client: (or (get approved-by-client extension) is-client),
                  approved-by-freelancer: (or (get approved-by-freelancer extension) (not is-client)),
                  status: "approved"
              })))
            (ok (map-set extension-requests extension-id updated-extension))
        )
    )
)

(define-read-only (get-extension-request (extension-id uint))
    (map-get? extension-requests extension-id)
)

(define-map freelancer-ratings principal {
    total-ratings: uint,
    sum-of-ratings: uint,
    completed-milestones: uint,
    total-earned: uint
})

(define-map milestone-ratings {escrow-id: uint, milestone-id: uint} {
    rating: uint,
    review: (string-ascii 200),
    rated-by: principal,
    rated-at: uint
})

(define-public (rate-freelancer (escrow-id uint) (milestone-id uint) (rating uint) (review (string-ascii 200)))
    (let ((escrow (unwrap! (map-get? escrows escrow-id) ERR-NOT-FOUND))
          (milestone (unwrap! (map-get? milestones {escrow-id: escrow-id, milestone-id: milestone-id}) ERR-NOT-FOUND))
          (caller tx-sender)
          (freelancer (get freelancer escrow))
          (existing-stats (default-to {total-ratings: u0, sum-of-ratings: u0, completed-milestones: u0, total-earned: u0}
              (map-get? freelancer-ratings freelancer))))
        (asserts! (is-eq caller (get client escrow)) ERR-NOT-AUTHORIZED)
        (asserts! (get released milestone) ERR-INVALID-STATE)
        (asserts! (and (>= rating u1) (<= rating u5)) ERR-INVALID-RATING)
        (asserts! (is-none (map-get? milestone-ratings {escrow-id: escrow-id, milestone-id: milestone-id})) ERR-ALREADY-RATED)
        (map-set milestone-ratings {escrow-id: escrow-id, milestone-id: milestone-id} {
            rating: rating,
            review: review,
            rated-by: caller,
            rated-at: stacks-block-height
        })
        (ok (map-set freelancer-ratings freelancer {
            total-ratings: (+ (get total-ratings existing-stats) u1),
            sum-of-ratings: (+ (get sum-of-ratings existing-stats) rating),
            completed-milestones: (+ (get completed-milestones existing-stats) u1),
            total-earned: (+ (get total-earned existing-stats) (get amount milestone))
        }))
    )
)

(define-read-only (get-freelancer-stats (freelancer principal))
    (map-get? freelancer-ratings freelancer)
)

(define-read-only (get-freelancer-average-rating (freelancer principal))
    (match (map-get? freelancer-ratings freelancer)
        stats (if (> (get total-ratings stats) u0)
            (ok (/ (* (get sum-of-ratings stats) u100) (get total-ratings stats)))
            (ok u0))
        (ok u0)
    )
)

(define-read-only (get-milestone-rating (escrow-id uint) (milestone-id uint))
    (map-get? milestone-ratings {escrow-id: escrow-id, milestone-id: milestone-id})
)
