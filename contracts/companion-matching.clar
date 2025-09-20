;; Safe matching of elderly with companion volunteers
;; This contract manages the registration, verification, and matching of elderly users with companions

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-already-matched (err u104))
(define-constant err-invalid-rating (err u105))
(define-constant err-insufficient-permissions (err u106))

;; Data Variables
(define-data-var next-user-id uint u1)
(define-data-var next-match-id uint u1)
(define-data-var platform-fee uint u1000000) ;; 1 STX in microSTX

;; User Types
(define-constant user-type-elderly u1)
(define-constant user-type-companion u2)

;; User Status
(define-constant status-pending u0)
(define-constant status-verified u1)
(define-constant status-active u2)
(define-constant status-suspended u3)

;; Match Status
(define-constant match-pending u0)
(define-constant match-active u1)
(define-constant match-completed u2)
(define-constant match-cancelled u3)

;; Data Maps
(define-map users principal {
  user-id: uint,
  user-type: uint,
  status: uint,
  name: (string-ascii 100),
  age: uint,
  location: (string-ascii 100),
  interests: (string-ascii 200),
  emergency-contact: (string-ascii 100),
  verification-level: uint,
  rating: uint,
  total-ratings: uint,
  created-at: uint,
  background-checked: bool
})

(define-map user-preferences principal {
  preferred-age-range: {min: uint, max: uint},
  preferred-interests: (string-ascii 200),
  availability: (string-ascii 100),
  special-needs: (string-ascii 200),
  communication-preference: (string-ascii 50)
})

(define-map matches uint {
  match-id: uint,
  elderly-user: principal,
  companion: principal,
  status: uint,
  created-at: uint,
  started-at: (optional uint),
  ended-at: (optional uint),
  rating-elderly: (optional uint),
  rating-companion: (optional uint),
  notes: (string-ascii 500)
})

(define-map user-matches principal (list 10 uint))
(define-map emergency-contacts principal (list 3 principal))
(define-map verification-requests uint {
  user: principal,
  requested-at: uint,
  verified-by: (optional principal),
  verified-at: (optional uint),
  status: uint
})

;; Read-only functions
(define-read-only (get-user (user principal))
  (map-get? users user)
)

(define-read-only (get-user-preferences (user principal))
  (map-get? user-preferences user)
)

(define-read-only (get-match (match-id uint))
  (map-get? matches match-id)
)

(define-read-only (get-user-matches (user principal))
  (default-to (list) (map-get? user-matches user))
)

(define-read-only (get-emergency-contacts (user principal))
  (default-to (list) (map-get? emergency-contacts user))
)

(define-read-only (is-verified-user (user principal))
  (match (map-get? users user)
    some-user (>= (get status some-user) status-verified)
    false
  )
)

(define-read-only (calculate-compatibility (elderly principal) (companion principal))
  (let (
    (elderly-data (unwrap! (map-get? users elderly) (err err-not-found)))
    (companion-data (unwrap! (map-get? users companion) (err err-not-found)))
    (elderly-prefs (map-get? user-preferences elderly))
    (companion-prefs (map-get? user-preferences companion))
  )
    ;; Simple compatibility scoring based on rating and verification
    (ok (+ 
      (if (>= (get rating elderly-data) u4) u25 u0)
      (if (>= (get rating companion-data) u4) u25 u0)
      (if (get background-checked elderly-data) u25 u0)
      (if (get background-checked companion-data) u25 u0)
    ))
  )
)

;; Public functions
(define-public (register-user 
  (user-type uint)
  (name (string-ascii 100))
  (age uint)
  (location (string-ascii 100))
  (interests (string-ascii 200))
  (emergency-contact (string-ascii 100))
)
  (let (
    (user-id (var-get next-user-id))
  )
    (asserts! (or (is-eq user-type user-type-elderly) (is-eq user-type user-type-companion)) err-invalid-status)
    (asserts! (is-none (map-get? users tx-sender)) err-already-matched)
    
    (map-set users tx-sender {
      user-id: user-id,
      user-type: user-type,
      status: status-pending,
      name: name,
      age: age,
      location: location,
      interests: interests,
      emergency-contact: emergency-contact,
      verification-level: u0,
      rating: u5,
      total-ratings: u0,
      created-at: block-height,
      background-checked: false
    })
    
    (var-set next-user-id (+ user-id u1))
    (ok user-id)
  )
)

(define-public (set-user-preferences
  (min-age uint)
  (max-age uint)
  (preferred-interests (string-ascii 200))
  (availability (string-ascii 100))
  (special-needs (string-ascii 200))
  (communication-preference (string-ascii 50))
)
  (begin
    (asserts! (is-some (map-get? users tx-sender)) err-not-found)
    
    (map-set user-preferences tx-sender {
      preferred-age-range: {min: min-age, max: max-age},
      preferred-interests: preferred-interests,
      availability: availability,
      special-needs: special-needs,
      communication-preference: communication-preference
    })
    
    (ok true)
  )
)

(define-public (request-verification)
  (let (
    (user-data (unwrap! (map-get? users tx-sender) err-not-found))
  )
    (asserts! (is-eq (get status user-data) status-pending) err-invalid-status)
    
    (map-set verification-requests (get user-id user-data) {
      user: tx-sender,
      requested-at: block-height,
      verified-by: none,
      verified-at: none,
      status: status-pending
    })
    
    (ok (get user-id user-data))
  )
)

(define-public (verify-user (user principal))
  (let (
    (user-data (unwrap! (map-get? users user) err-not-found))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set users user (merge user-data {
      status: status-verified,
      verification-level: u1,
      background-checked: true
    }))
    
    (ok true)
  )
)

(define-public (create-match (elderly principal) (companion principal))
  (let (
    (match-id (var-get next-match-id))
    (elderly-data (unwrap! (map-get? users elderly) err-not-found))
    (companion-data (unwrap! (map-get? users companion) err-not-found))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get user-type elderly-data) user-type-elderly) err-invalid-status)
    (asserts! (is-eq (get user-type companion-data) user-type-companion) err-invalid-status)
    (asserts! (>= (get status elderly-data) status-verified) err-insufficient-permissions)
    (asserts! (>= (get status companion-data) status-verified) err-insufficient-permissions)
    
    (map-set matches match-id {
      match-id: match-id,
      elderly-user: elderly,
      companion: companion,
      status: match-pending,
      created-at: block-height,
      started-at: none,
      ended-at: none,
      rating-elderly: none,
      rating-companion: none,
      notes: ""
    })
    
    ;; Update user match lists
    (map-set user-matches elderly 
      (unwrap-panic (as-max-len? (append (get-user-matches elderly) match-id) u10))
    )
    (map-set user-matches companion 
      (unwrap-panic (as-max-len? (append (get-user-matches companion) match-id) u10))
    )
    
    (var-set next-match-id (+ match-id u1))
    (ok match-id)
  )
)

(define-public (accept-match (match-id uint))
  (let (
    (match-data (unwrap! (map-get? matches match-id) err-not-found))
  )
    (asserts! (or 
      (is-eq tx-sender (get elderly-user match-data))
      (is-eq tx-sender (get companion match-data))
    ) err-unauthorized)
    (asserts! (is-eq (get status match-data) match-pending) err-invalid-status)
    
    (map-set matches match-id (merge match-data {
      status: match-active,
      started-at: (some block-height)
    }))
    
    (ok true)
  )
)

(define-public (complete-match (match-id uint) (notes (string-ascii 500)))
  (let (
    (match-data (unwrap! (map-get? matches match-id) err-not-found))
  )
    (asserts! (or 
      (is-eq tx-sender (get elderly-user match-data))
      (is-eq tx-sender (get companion match-data))
    ) err-unauthorized)
    (asserts! (is-eq (get status match-data) match-active) err-invalid-status)
    
    (map-set matches match-id (merge match-data {
      status: match-completed,
      ended-at: (some block-height),
      notes: notes
    }))
    
    (ok true)
  )
)

(define-public (rate-user (match-id uint) (rating uint))
  (let (
    (match-data (unwrap! (map-get? matches match-id) err-not-found))
    (is-elderly (is-eq tx-sender (get elderly-user match-data)))
    (is-companion (is-eq tx-sender (get companion match-data)))
    (target-user (if is-elderly (get companion match-data) (get elderly-user match-data)))
    (target-data (unwrap! (map-get? users target-user) err-not-found))
  )
    (asserts! (or is-elderly is-companion) err-unauthorized)
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
    (asserts! (is-eq (get status match-data) match-completed) err-invalid-status)
    
    ;; Update match with rating
    (if is-elderly
      (map-set matches match-id (merge match-data {rating-elderly: (some rating)}))
      (map-set matches match-id (merge match-data {rating-companion: (some rating)}))
    )
    
    ;; Update user's average rating
    (let (
      (current-total (get total-ratings target-data))
      (current-rating (get rating target-data))
      (new-total (+ current-total u1))
      (new-average (/ (+ (* current-rating current-total) rating) new-total))
    )
      (map-set users target-user (merge target-data {
        rating: new-average,
        total-ratings: new-total
      }))
    )
    
    (ok true)
  )
)

(define-public (add-emergency-contact (contact principal))
  (let (
    (current-contacts (get-emergency-contacts tx-sender))
  )
    (asserts! (is-some (map-get? users tx-sender)) err-not-found)
    (asserts! (< (len current-contacts) u3) err-insufficient-permissions)
    
    (map-set emergency-contacts tx-sender 
      (unwrap-panic (as-max-len? (append current-contacts contact) u3))
    )
    
    (ok true)
  )
)

(define-public (emergency-alert (user principal) (message (string-ascii 200)))
  (let (
    (user-data (unwrap! (map-get? users user) err-not-found))
    (contacts (get-emergency-contacts user))
  )
    (asserts! (or 
      (is-eq tx-sender user)
      (is-some (index-of? contacts tx-sender))
    ) err-unauthorized)
    
    ;; In a real implementation, this would trigger external notifications
    ;; For now, we just log the event
    (print {
      type: "emergency-alert",
      user: user,
      message: message,
      timestamp: block-height,
      reporter: tx-sender
    })
    
    (ok true)
  )
)


;; title: companion-matching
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

