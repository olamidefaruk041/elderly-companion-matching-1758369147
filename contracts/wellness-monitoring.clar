;; Non-intrusive wellness monitoring and check-ins
;; This contract manages wellness tracking, health status updates, and emergency alerts

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-status (err u203))
(define-constant err-invalid-score (err u204))
(define-constant err-already-exists (err u205))
(define-constant err-insufficient-permissions (err u206))
(define-constant err-invalid-frequency (err u207))

;; Data Variables
(define-data-var next-wellness-id uint u1)
(define-data-var next-alert-id uint u1)
(define-data-var emergency-threshold uint u3) ;; 3 missed check-ins = emergency
(define-data-var default-checkin-frequency uint u24) ;; 24 hours

;; Wellness Status Constants
(define-constant wellness-excellent u5)
(define-constant wellness-good u4)
(define-constant wellness-fair u3)
(define-constant wellness-poor u2)
(define-constant wellness-critical u1)

;; Alert Types
(define-constant alert-missed-checkin u1)
(define-constant alert-health-decline u2)
(define-constant alert-emergency u3)
(define-constant alert-recovery u4)

;; Data Maps
(define-map wellness-profiles principal {
  user-id: uint,
  last-checkin: uint,
  current-wellness-score: uint,
  checkin-frequency: uint, ;; in hours
  missed-checkins: uint,
  total-checkins: uint,
  emergency-contacts: (list 3 principal),
  monitoring-enabled: bool,
  privacy-level: uint,
  created-at: uint,
  updated-at: uint
})

(define-map wellness-records uint {
  wellness-id: uint,
  user: principal,
  wellness-score: uint,
  symptoms: (string-ascii 300),
  mood-rating: uint,
  activity-level: uint,
  sleep-quality: uint,
  medication-taken: bool,
  notes: (string-ascii 500),
  timestamp: uint,
  verified-by: (optional principal)
})

(define-map wellness-alerts uint {
  alert-id: uint,
  user: principal,
  alert-type: uint,
  severity: uint,
  message: (string-ascii 300),
  created-at: uint,
  resolved-at: (optional uint),
  resolved-by: (optional principal),
  status: uint
})

(define-map user-wellness-history principal (list 30 uint))
(define-map authorized-monitors principal (list 5 principal))
(define-map wellness-trends principal {
  trend-direction: int, ;; -1 declining, 0 stable, 1 improving
  consecutive-days: uint,
  average-score: uint,
  last-calculated: uint
})

;; Caregiver permissions
(define-map caregiver-permissions {
  user: principal,
  caregiver: principal
} {
  can-view-records: bool,
  can-create-alerts: bool,
  can-update-wellness: bool,
  granted-at: uint,
  expires-at: (optional uint)
})

;; Read-only functions
(define-read-only (get-wellness-profile (user principal))
  (map-get? wellness-profiles user)
)

(define-read-only (get-wellness-record (wellness-id uint))
  (map-get? wellness-records wellness-id)
)

(define-read-only (get-wellness-alert (alert-id uint))
  (map-get? wellness-alerts alert-id)
)

(define-read-only (get-user-wellness-history (user principal))
  (default-to (list) (map-get? user-wellness-history user))
)

(define-read-only (get-wellness-trends (user principal))
  (map-get? wellness-trends user)
)

(define-read-only (is-overdue-checkin (user principal))
  (match (map-get? wellness-profiles user)
    profile
      (let (
        (hours-since-checkin (/ (- block-height (get last-checkin profile)) u6)) ;; assuming 6 blocks per hour
        (required-frequency (get checkin-frequency profile))
      )
        (> hours-since-checkin required-frequency)
      )
    false
  )
)

(define-read-only (calculate-wellness-trend (user principal))
  (match (map-get? user-wellness-history user)
    history
      (if (>= (len history) u7) ;; need at least 7 days of data
        (let (
          (recent-records (unwrap-panic (slice? history (- (len history) u7) (len history))))
          (first-half-avg (calculate-average-score (unwrap-panic (slice? recent-records u0 u3))))
          (second-half-avg (calculate-average-score (unwrap-panic (slice? recent-records u3 u7))))
        )
          (if (> second-half-avg first-half-avg)
            1  ;; improving
            (if (< second-half-avg first-half-avg)
              -1 ;; declining
              0  ;; stable
            )
          )
        )
        0 ;; not enough data
      )
    0 ;; no history
  )
)

(define-read-only (calculate-average-score (records (list 30 uint)))
  (if (> (len records) u0)
    (/ (fold + records u0) (len records))
    u0
  )
)

(define-read-only (has-caregiver-permission (user principal) (caregiver principal) (permission-type (string-ascii 50)))
  (match (map-get? caregiver-permissions {user: user, caregiver: caregiver})
    permissions
      (let (
        (is-valid (or 
          (is-none (get expires-at permissions))
          (< block-height (unwrap-panic (get expires-at permissions)))
        ))
      )
        (and is-valid
          (if (is-eq permission-type "view")
            (get can-view-records permissions)
            (if (is-eq permission-type "alert")
              (get can-create-alerts permissions)
              (if (is-eq permission-type "update")
                (get can-update-wellness permissions)
                false
              )
            )
          )
        )
      )
    false
  )
)

;; Public functions
(define-public (create-wellness-profile 
  (checkin-frequency uint)
  (privacy-level uint)
  (emergency-contacts (list 3 principal))
)
  (begin
    (asserts! (is-none (map-get? wellness-profiles tx-sender)) err-already-exists)
    (asserts! (and (>= checkin-frequency u1) (<= checkin-frequency u168)) err-invalid-frequency) ;; 1 hour to 1 week
    
    (map-set wellness-profiles tx-sender {
      user-id: (var-get next-wellness-id),
      last-checkin: block-height,
      current-wellness-score: wellness-good,
      checkin-frequency: checkin-frequency,
      missed-checkins: u0,
      total-checkins: u0,
      emergency-contacts: emergency-contacts,
      monitoring-enabled: true,
      privacy-level: privacy-level,
      created-at: block-height,
      updated-at: block-height
    })
    
    (var-set next-wellness-id (+ (var-get next-wellness-id) u1))
    (ok true)
  )
)

(define-public (record-wellness-checkin
  (wellness-score uint)
  (symptoms (string-ascii 300))
  (mood-rating uint)
  (activity-level uint)
  (sleep-quality uint)
  (medication-taken bool)
  (notes (string-ascii 500))
)
  (let (
    (wellness-id (var-get next-wellness-id))
    (profile (unwrap! (map-get? wellness-profiles tx-sender) err-not-found))
  )
    (asserts! (and (>= wellness-score u1) (<= wellness-score u5)) err-invalid-score)
    (asserts! (and (>= mood-rating u1) (<= mood-rating u5)) err-invalid-score)
    (asserts! (and (>= activity-level u1) (<= activity-level u5)) err-invalid-score)
    (asserts! (and (>= sleep-quality u1) (<= sleep-quality u5)) err-invalid-score)
    
    ;; Create wellness record
    (map-set wellness-records wellness-id {
      wellness-id: wellness-id,
      user: tx-sender,
      wellness-score: wellness-score,
      symptoms: symptoms,
      mood-rating: mood-rating,
      activity-level: activity-level,
      sleep-quality: sleep-quality,
      medication-taken: medication-taken,
      notes: notes,
      timestamp: block-height,
      verified-by: none
    })
    
    ;; Update profile
    (map-set wellness-profiles tx-sender (merge profile {
      last-checkin: block-height,
      current-wellness-score: wellness-score,
      missed-checkins: u0,
      total-checkins: (+ (get total-checkins profile) u1),
      updated-at: block-height
    }))
    
    ;; Update history
    (let (
      (current-history (get-user-wellness-history tx-sender))
    )
      (map-set user-wellness-history tx-sender
        (unwrap-panic (as-max-len? (append current-history wellness-id) u30))
      )
    )
    
    ;; Check for alerts
    (if (< wellness-score u3)
      (begin
        (unwrap-panic (create-health-alert tx-sender alert-health-decline u3 "Wellness score indicates health concern"))
        u0
      )
      u0
    )
    
    (var-set next-wellness-id (+ wellness-id u1))
    (ok wellness-id)
  )
)

(define-public (create-health-alert
  (user principal)
  (alert-type uint)
  (severity uint)
  (message (string-ascii 300))
)
  (let (
    (alert-id (var-get next-alert-id))
    (profile (unwrap! (map-get? wellness-profiles user) err-not-found))
  )
    (asserts! (or 
      (is-eq tx-sender user)
      (has-caregiver-permission user tx-sender "alert")
      (is-eq tx-sender contract-owner)
    ) err-unauthorized)
    
    (map-set wellness-alerts alert-id {
      alert-id: alert-id,
      user: user,
      alert-type: alert-type,
      severity: severity,
      message: message,
      created-at: block-height,
      resolved-at: none,
      resolved-by: none,
      status: u1 ;; active
    })
    
    ;; Print event for external monitoring
    (print {
      type: "wellness-alert",
      alert-id: alert-id,
      user: user,
      alert-type: alert-type,
      severity: severity,
      timestamp: block-height
    })
    
    (var-set next-alert-id (+ alert-id u1))
    (ok alert-id)
  )
)

(define-public (resolve-alert (alert-id uint) (resolution-notes (string-ascii 300)))
  (let (
    (alert-data (unwrap! (map-get? wellness-alerts alert-id) err-not-found))
  )
    (asserts! (or 
      (is-eq tx-sender (get user alert-data))
      (has-caregiver-permission (get user alert-data) tx-sender "update")
      (is-eq tx-sender contract-owner)
    ) err-unauthorized)
    
    (map-set wellness-alerts alert-id (merge alert-data {
      resolved-at: (some block-height),
      resolved-by: (some tx-sender),
      status: u0 ;; resolved
    }))
    
    (print {
      type: "alert-resolved",
      alert-id: alert-id,
      resolved-by: tx-sender,
      timestamp: block-height
    })
    
    (ok true)
  )
)

(define-public (grant-caregiver-permission
  (caregiver principal)
  (can-view bool)
  (can-alert bool)
  (can-update bool)
  (duration-hours (optional uint))
)
  (let (
    (expires-at (match duration-hours
      hours (some (+ block-height (* hours u6))) ;; assuming 6 blocks per hour
      none
    ))
  )
    (map-set caregiver-permissions {user: tx-sender, caregiver: caregiver} {
      can-view-records: can-view,
      can-create-alerts: can-alert,
      can-update-wellness: can-update,
      granted-at: block-height,
      expires-at: expires-at
    })
    
    (ok true)
  )
)

(define-public (revoke-caregiver-permission (caregiver principal))
  (begin
    (map-delete caregiver-permissions {user: tx-sender, caregiver: caregiver})
    (ok true)
  )
)

(define-public (update-checkin-frequency (new-frequency uint))
  (let (
    (profile (unwrap! (map-get? wellness-profiles tx-sender) err-not-found))
  )
    (asserts! (and (>= new-frequency u1) (<= new-frequency u168)) err-invalid-frequency)
    
    (map-set wellness-profiles tx-sender (merge profile {
      checkin-frequency: new-frequency,
      updated-at: block-height
    }))
    
    (ok true)
  )
)

(define-public (emergency-override (user principal) (override-message (string-ascii 300)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (unwrap-panic (create-health-alert user alert-emergency u5 override-message))
    
    (print {
      type: "emergency-override",
      user: user,
      message: override-message,
      timestamp: block-height,
      initiated-by: tx-sender
    })
    
    (ok true)
  )
)

(define-public (batch-wellness-check (users (list 20 principal)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map check-user-wellness users)
    (ok (len users))
  )
)

;; Private functions
(define-private (check-user-wellness (user principal))
  (match (map-get? wellness-profiles user)
    profile
      (if (is-overdue-checkin user)
        (let (
          (missed (+ (get missed-checkins profile) u1))
        )
          (map-set wellness-profiles user (merge profile {
            missed-checkins: missed,
            updated-at: block-height
          }))
          
          (begin
            (if (>= missed (var-get emergency-threshold))
              (unwrap-panic (create-health-alert user alert-missed-checkin u4 "Multiple missed check-ins detected"))
              (unwrap-panic (create-health-alert user alert-missed-checkin u2 "Missed wellness check-in"))
            )
            true
          )
        )
        true
      )
    false
  )
)

(define-public (calculate-and-update-trends (user principal))
  (let (
    (trend-direction (calculate-wellness-trend user))
    (history (get-user-wellness-history user))
    (avg-score (if (> (len history) u0)
      (calculate-average-score history)
      u0
    ))
  )
    (map-set wellness-trends user {
      trend-direction: trend-direction,
      consecutive-days: u7, ;; simplified for demo
      average-score: avg-score,
      last-calculated: block-height
    })
    
    (ok {
      trend: trend-direction,
      average: avg-score
    })
  )
)


;; title: wellness-monitoring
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

