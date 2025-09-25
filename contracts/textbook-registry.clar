;; TextShare Textbook Registry Contract
;; Manages the registration, tracking, and sharing of educational textbooks
;; Provides core functionality for textbook metadata, ownership, and availability

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-INVALID-INPUT (err u400))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-UNAVAILABLE (err u403))

;; Textbook condition ratings
(define-constant CONDITION-EXCELLENT u5)
(define-constant CONDITION-GOOD u4)
(define-constant CONDITION-FAIR u3)
(define-constant CONDITION-POOR u2)
(define-constant CONDITION-DAMAGED u1)

;; Data Variables
(define-data-var next-textbook-id uint u1)
(define-data-var total-textbooks uint u0)
(define-data-var platform-fee uint u50) ;; Fee in basis points (0.5%)

;; Data Maps
;; Textbook information storage
(define-map textbooks
  uint ;; textbook-id
  {
    title: (string-ascii 100),
    author: (string-ascii 50),
    isbn: (string-ascii 20),
    edition: uint,
    subject: (string-ascii 30),
    condition: uint,
    owner: principal,
    available: bool,
    share-price: uint,
    total-shares: uint,
    rating: uint,
    created-at: uint,
    last-updated: uint
  }
)

;; User textbook ownership tracking
(define-map user-textbooks
  principal ;; user address
  (list 50 uint) ;; list of textbook IDs owned
)

;; Textbook sharing history
(define-map sharing-history
  uint ;; textbook-id
  (list 20 {
    borrower: principal,
    timestamp: uint,
    duration: uint,
    rating: uint
  })
)

;; User reputation scores
(define-map user-reputation
  principal
  {
    total-shares: uint,
    successful-shares: uint,
    average-rating: uint,
    reputation-score: uint
  }
)

;; Textbook availability requests
(define-map access-requests
  { textbook-id: uint, requester: principal }
  {
    requested-at: uint,
    approved: bool,
    expires-at: uint
  }
)

;; Private Functions

;; Validate textbook condition (1-5 scale)
(define-private (is-valid-condition (condition uint))
  (and (>= condition u1) (<= condition u5))
)

;; Validate string inputs are not empty
(define-private (is-valid-string (str (string-ascii 100)))
  (> (len str) u0)
)

;; Calculate reputation score based on sharing history
(define-private (calculate-reputation-score (total-shares uint) (successful-shares uint) (avg-rating uint))
  (if (is-eq total-shares u0)
    u0
    (/ (* (/ (* successful-shares u100) total-shares) avg-rating) u20)
  )
)

;; Update user's textbook list
(define-private (add-textbook-to-user (user principal) (textbook-id uint))
  (let ((current-list (default-to (list) (map-get? user-textbooks user))))
    (map-set user-textbooks user (unwrap-panic (as-max-len? (append current-list textbook-id) u50)))
  )
)

;; Public Functions

;; Register a new textbook
(define-public (register-textbook 
  (title (string-ascii 100))
  (author (string-ascii 50))
  (isbn (string-ascii 20))
  (edition uint)
  (subject (string-ascii 30))
  (condition uint)
  (share-price uint)
)
  (let (
    (textbook-id (var-get next-textbook-id))
    (current-block burn-block-height)
  )
    ;; Input validation
    (asserts! (is-valid-string title) ERR-INVALID-INPUT)
    (asserts! (is-valid-string author) ERR-INVALID-INPUT)
    (asserts! (is-valid-string isbn) ERR-INVALID-INPUT)
    (asserts! (is-valid-string subject) ERR-INVALID-INPUT)
    (asserts! (is-valid-condition condition) ERR-INVALID-INPUT)
    (asserts! (> edition u0) ERR-INVALID-INPUT)
    (asserts! (> share-price u0) ERR-INVALID-INPUT)
    
    ;; Create textbook record
    (map-set textbooks textbook-id {
      title: title,
      author: author,
      isbn: isbn,
      edition: edition,
      subject: subject,
      condition: condition,
      owner: tx-sender,
      available: true,
      share-price: share-price,
      total-shares: u0,
      rating: u0,
      created-at: current-block,
      last-updated: current-block
    })
    
    ;; Update tracking variables
    (var-set next-textbook-id (+ textbook-id u1))
    (var-set total-textbooks (+ (var-get total-textbooks) u1))
    
    ;; Add to user's textbook list
    (add-textbook-to-user tx-sender textbook-id)
    
    ;; Initialize empty sharing history
    (map-set sharing-history textbook-id (list))
    
    (ok textbook-id)
  )
)

;; Update textbook availability status
(define-public (update-textbook-status (textbook-id uint) (available bool))
  (let ((textbook (unwrap! (map-get? textbooks textbook-id) ERR-NOT-FOUND)))
    ;; Only owner can update status
    (asserts! (is-eq (get owner textbook) tx-sender) ERR-UNAUTHORIZED)
    
    ;; Update textbook status
    (map-set textbooks textbook-id
      (merge textbook {
        available: available,
        last-updated: burn-block-height
      })
    )
    
    (ok true)
  )
)

;; Request access to a textbook
(define-public (request-textbook-access (textbook-id uint) (duration uint))
  (let (
    (textbook (unwrap! (map-get? textbooks textbook-id) ERR-NOT-FOUND))
    (current-block burn-block-height)
  )
    ;; Validate textbook is available
    (asserts! (get available textbook) ERR-UNAVAILABLE)
    ;; Requester cannot be the owner
    (asserts! (not (is-eq (get owner textbook) tx-sender)) ERR-UNAUTHORIZED)
    ;; Validate duration
    (asserts! (and (> duration u0) (<= duration u30)) ERR-INVALID-INPUT) ;; Max 30 blocks
    
    ;; Create access request
    (map-set access-requests
      { textbook-id: textbook-id, requester: tx-sender }
      {
        requested-at: current-block,
        approved: false,
        expires-at: (+ current-block duration)
      }
    )
    
    (ok true)
  )
)

;; Approve access request
(define-public (approve-access-request (textbook-id uint) (requester principal))
  (let (
    (textbook (unwrap! (map-get? textbooks textbook-id) ERR-NOT-FOUND))
    (request (unwrap! (map-get? access-requests { textbook-id: textbook-id, requester: requester }) ERR-NOT-FOUND))
  )
    ;; Only textbook owner can approve
    (asserts! (is-eq (get owner textbook) tx-sender) ERR-UNAUTHORIZED)
    ;; Request must not be expired
    (asserts! (< burn-block-height (get expires-at request)) ERR-UNAUTHORIZED)
    
    ;; Update request status
    (map-set access-requests
      { textbook-id: textbook-id, requester: requester }
      (merge request { approved: true })
    )
    
    ;; Update textbook share count
    (map-set textbooks textbook-id
      (merge textbook {
        total-shares: (+ (get total-shares textbook) u1),
        last-updated: burn-block-height
      })
    )
    
    (ok true)
  )
)

;; Rate a textbook after sharing
(define-public (rate-textbook (textbook-id uint) (rating uint))
  (let (
    (textbook (unwrap! (map-get? textbooks textbook-id) ERR-NOT-FOUND))
    (request (unwrap! (map-get? access-requests { textbook-id: textbook-id, requester: tx-sender }) ERR-NOT-FOUND))
    (current-history (default-to (list) (map-get? sharing-history textbook-id)))
  )
    ;; Validate rating (1-5 scale)
    (asserts! (and (>= rating u1) (<= rating u5)) ERR-INVALID-INPUT)
    ;; Only approved requesters can rate
    (asserts! (get approved request) ERR-UNAUTHORIZED)
    
    ;; Add to sharing history
    (map-set sharing-history textbook-id
      (unwrap-panic (as-max-len? 
        (append current-history {
          borrower: tx-sender,
          timestamp: burn-block-height,
          duration: (- burn-block-height (get requested-at request)),
          rating: rating
        })
        u20
      ))
    )
    
    ;; Update textbook average rating
    (let (
      (total-shares (get total-shares textbook))
      (current-rating (get rating textbook))
      (new-rating (if (is-eq total-shares u1)
        rating
        (/ (+ (* current-rating (- total-shares u1)) rating) total-shares)
      ))
    )
      (map-set textbooks textbook-id
        (merge textbook { rating: new-rating })
      )
    )
    
    ;; Update owner reputation
    (let (
      (owner (get owner textbook))
      (current-rep (default-to { total-shares: u0, successful-shares: u0, average-rating: u0, reputation-score: u0 }
                                (map-get? user-reputation owner)))
      (new-total (+ (get total-shares current-rep) u1))
      (new-successful (if (>= rating u3) (+ (get successful-shares current-rep) u1) (get successful-shares current-rep)))
      (new-avg (/ (+ (* (get average-rating current-rep) (get total-shares current-rep)) rating) new-total))
    )
      (map-set user-reputation owner {
        total-shares: new-total,
        successful-shares: new-successful,
        average-rating: new-avg,
        reputation-score: (calculate-reputation-score new-total new-successful new-avg)
      })
    )
    
    (ok true)
  )
)

;; Read-only functions

;; Get textbook information
(define-read-only (get-textbook-info (textbook-id uint))
  (map-get? textbooks textbook-id)
)

;; Get user's textbooks
(define-read-only (get-user-textbooks (user principal))
  (default-to (list) (map-get? user-textbooks user))
)

;; Get user reputation
(define-read-only (get-user-reputation (user principal))
  (default-to { total-shares: u0, successful-shares: u0, average-rating: u0, reputation-score: u0 }
              (map-get? user-reputation user))
)

;; Get textbook sharing history
(define-read-only (get-textbook-history (textbook-id uint))
  (default-to (list) (map-get? sharing-history textbook-id))
)

;; Get access request status
(define-read-only (get-access-request (textbook-id uint) (requester principal))
  (map-get? access-requests { textbook-id: textbook-id, requester: requester })
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  {
    total-textbooks: (var-get total-textbooks),
    next-textbook-id: (var-get next-textbook-id),
    platform-fee: (var-get platform-fee)
  }
)

