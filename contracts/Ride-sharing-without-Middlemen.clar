;; title: Ride-sharing-without-Middlemen

(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_RIDE_NOT_FOUND (err u101))
(define-constant ERR_RIDE_ALREADY_EXISTS (err u102))
(define-constant ERR_RIDE_ALREADY_ACCEPTED (err u103))
(define-constant ERR_RIDE_NOT_ACCEPTED (err u104))
(define-constant ERR_RIDE_ALREADY_COMPLETED (err u105))
(define-constant ERR_INSUFFICIENT_FARE (err u106))
(define-constant ERR_INVALID_DRIVER (err u107))
(define-constant ERR_INVALID_RIDER (err u108))
(define-constant ERR_RIDE_EXPIRED (err u109))
(define-constant ERR_CANNOT_CANCEL (err u110))
(define-constant ERR_INVALID_LIMIT (err u111))

(define-constant RIDE_STATUS_OPEN u1)
(define-constant RIDE_STATUS_ACCEPTED u2)
(define-constant RIDE_STATUS_IN_PROGRESS u3)
(define-constant RIDE_STATUS_COMPLETED u4)
(define-constant RIDE_STATUS_CANCELLED u5)

(define-data-var next-ride-id uint u1)
(define-data-var platform-fee-percent uint u200)

(define-map rides uint {
    rider: principal,
    driver: (optional principal),
    pickup-location: (string-ascii 100),
    destination: (string-ascii 100),
    fare: uint,
    status: uint,
    created-at: uint,
    accepted-at: (optional uint),
    completed-at: (optional uint),
    expires-at: uint
})

(define-map driver-profiles principal {
    name: (string-ascii 50),
    vehicle: (string-ascii 50),
    rating: uint,
    total-rides: uint,
    active: bool
})

(define-map rider-profiles principal {
    name: (string-ascii 50),
    rating: uint,
    total-rides: uint
})

(define-map ride-escrow uint {
    amount: uint,
    released: bool
})

(define-map driver-earnings principal {
    total-earned: uint,
    platform-fees-paid: uint,
    completed-rides: uint
})

(define-map rider-history principal {
    total-spent: uint,
    completed-rides: uint
})

(define-map ride-records {user: principal, ride-id: uint} {
    fare: uint,
    earnings: uint,
    platform-fee: uint,
    completed-at: uint,
    other-party: principal,
    role: (string-ascii 10)
})

(define-public (register-driver (name (string-ascii 50)) (vehicle (string-ascii 50)))
    (begin
        (asserts! (is-none (map-get? driver-profiles tx-sender)) ERR_NOT_AUTHORIZED)
        (ok (map-set driver-profiles tx-sender {
            name: name,
            vehicle: vehicle,
            rating: u500,
            total-rides: u0,
            active: true
        }))
    )
)

(define-public (register-rider (name (string-ascii 50)))
    (begin
        (asserts! (is-none (map-get? rider-profiles tx-sender)) ERR_NOT_AUTHORIZED)
        (ok (map-set rider-profiles tx-sender {
            name: name,
            rating: u500,
            total-rides: u0
        }))
    )
)

(define-public (create-ride (pickup (string-ascii 100)) (destination (string-ascii 100)) (fare uint))
    (let ((ride-id (var-get next-ride-id))
          (current-height u1)
          (expires-at (+ current-height u144)))
        (asserts! (> fare u0) ERR_INSUFFICIENT_FARE)
        (asserts! (is-some (map-get? rider-profiles tx-sender)) ERR_INVALID_RIDER)
        (try! (stx-transfer? fare tx-sender (as-contract tx-sender)))
        (map-set rides ride-id {
            rider: tx-sender,
            driver: none,
            pickup-location: pickup,
            destination: destination,
            fare: fare,
            status: RIDE_STATUS_OPEN,
            created-at: current-height,
            accepted-at: none,
            completed-at: none,
            expires-at: expires-at
        })
        (map-set ride-escrow ride-id {
            amount: fare,
            released: false
        })
        (var-set next-ride-id (+ ride-id u1))
        (ok ride-id)
    )
)

(define-public (accept-ride (ride-id uint))
    (let ((ride (unwrap! (map-get? rides ride-id) ERR_RIDE_NOT_FOUND))
          (current-height u1))
        (asserts! (is-some (map-get? driver-profiles tx-sender)) ERR_INVALID_DRIVER)
        (asserts! (is-eq (get status ride) RIDE_STATUS_OPEN) ERR_RIDE_ALREADY_ACCEPTED)
        (asserts! (< current-height (get expires-at ride)) ERR_RIDE_EXPIRED)
        (asserts! (not (is-eq tx-sender (get rider ride))) ERR_NOT_AUTHORIZED)
        (map-set rides ride-id (merge ride {
            driver: (some tx-sender),
            status: RIDE_STATUS_ACCEPTED,
            accepted-at: (some current-height)
        }))
        (ok true)
    )
)

(define-public (start-ride (ride-id uint))
    (let ((ride (unwrap! (map-get? rides ride-id) ERR_RIDE_NOT_FOUND)))
        (asserts! (is-eq (some tx-sender) (get driver ride)) ERR_NOT_AUTHORIZED)
        (asserts! (is-eq (get status ride) RIDE_STATUS_ACCEPTED) ERR_RIDE_NOT_ACCEPTED)
        (map-set rides ride-id (merge ride {
            status: RIDE_STATUS_IN_PROGRESS
        }))
        (ok true)
    )
)

(define-public (complete-ride (ride-id uint) (rider-rating uint) (driver-rating uint))
    (let ((ride (unwrap! (map-get? rides ride-id) ERR_RIDE_NOT_FOUND))
          (escrow (unwrap! (map-get? ride-escrow ride-id) ERR_RIDE_NOT_FOUND))
          (current-height u1)
          (driver (unwrap! (get driver ride) ERR_INVALID_DRIVER))
          (rider (get rider ride)))
        (asserts! (or (is-eq tx-sender driver) (is-eq tx-sender rider)) ERR_NOT_AUTHORIZED)
        (asserts! (is-eq (get status ride) RIDE_STATUS_IN_PROGRESS) ERR_RIDE_NOT_ACCEPTED)
        (asserts! (not (get released escrow)) ERR_RIDE_ALREADY_COMPLETED)
        (asserts! (and (<= rider-rating u1000) (<= driver-rating u1000)) ERR_NOT_AUTHORIZED)
        (try! (release-escrow ride-id))
        (try! (update-ratings rider driver rider-rating driver-rating))
        (map-set rides ride-id (merge ride {
            status: RIDE_STATUS_COMPLETED,
            completed-at: (some current-height)
        }))
        (ok true)
    )
)

(define-public (cancel-ride (ride-id uint))
    (let ((ride (unwrap! (map-get? rides ride-id) ERR_RIDE_NOT_FOUND))
          (escrow (unwrap! (map-get? ride-escrow ride-id) ERR_RIDE_NOT_FOUND))
          (current-height u1))
        (asserts! (or (is-eq tx-sender (get rider ride)) 
                     (and (is-some (get driver ride)) (is-eq tx-sender (unwrap-panic (get driver ride))))) 
                 ERR_NOT_AUTHORIZED)
        (asserts! (not (is-eq (get status ride) RIDE_STATUS_COMPLETED)) ERR_CANNOT_CANCEL)
        (asserts! (not (get released escrow)) ERR_RIDE_ALREADY_COMPLETED)
        (try! (as-contract (stx-transfer? (get fare ride) tx-sender (get rider ride))))
        (map-set ride-escrow ride-id (merge escrow { released: true }))
        (map-set rides ride-id (merge ride {
            status: RIDE_STATUS_CANCELLED
        }))
        (ok true)
    )
)

(define-public (auto-complete-expired-ride (ride-id uint))
    (let ((ride (unwrap! (map-get? rides ride-id) ERR_RIDE_NOT_FOUND))
          (current-height u1))
        (asserts! (is-eq (get status ride) RIDE_STATUS_IN_PROGRESS) ERR_RIDE_NOT_ACCEPTED)
        (asserts! (> current-height (+ (unwrap! (get accepted-at ride) ERR_RIDE_NOT_ACCEPTED) u288)) ERR_CANNOT_CANCEL)
        (try! (release-escrow ride-id))
        (map-set rides ride-id (merge ride {
            status: RIDE_STATUS_COMPLETED,
            completed-at: (some current-height)
        }))
        (ok true)
    )
)

(define-private (release-escrow (ride-id uint))
    (let ((ride (unwrap! (map-get? rides ride-id) ERR_RIDE_NOT_FOUND))
          (escrow (unwrap! (map-get? ride-escrow ride-id) ERR_RIDE_NOT_FOUND))
          (driver (unwrap! (get driver ride) ERR_INVALID_DRIVER))
          (rider (get rider ride))
          (platform-fee (/ (* (get fare ride) (var-get platform-fee-percent)) u10000))
          (driver-payment (- (get fare ride) platform-fee))
          (current-height u1))
        (asserts! (not (get released escrow)) ERR_RIDE_ALREADY_COMPLETED)
        (try! (as-contract (stx-transfer? driver-payment tx-sender driver)))
        (record-driver-earnings driver driver-payment platform-fee current-height)
        (record-rider-spend rider (get fare ride) current-height)
        (record-ride-history ride-id driver rider driver-payment platform-fee (get fare ride) current-height)
        (map-set ride-escrow ride-id (merge escrow { released: true }))
        (ok true)
    )
)

(define-private (update-ratings (rider principal) (driver principal) (rider-rating uint) (driver-rating uint))
    (let ((rider-profile (unwrap! (map-get? rider-profiles rider) ERR_INVALID_RIDER))
          (driver-profile (unwrap! (map-get? driver-profiles driver) ERR_INVALID_DRIVER))
          (rider-total (get total-rides rider-profile))
          (driver-total (get total-rides driver-profile))
          (new-rider-rating (/ (+ (* (get rating rider-profile) rider-total) rider-rating) (+ rider-total u1)))
          (new-driver-rating (/ (+ (* (get rating driver-profile) driver-total) driver-rating) (+ driver-total u1))))
        (map-set rider-profiles rider (merge rider-profile {
            rating: new-rider-rating,
            total-rides: (+ rider-total u1)
        }))
        (map-set driver-profiles driver (merge driver-profile {
            rating: new-driver-rating,
            total-rides: (+ driver-total u1)
        }))
        (ok true)
    )
)

(define-public (update-driver-status (active bool))
    (let ((profile (unwrap! (map-get? driver-profiles tx-sender) ERR_INVALID_DRIVER)))
        (map-set driver-profiles tx-sender (merge profile { active: active }))
        (ok true)
    )
)

(define-public (set-platform-fee (fee-percent uint))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_NOT_AUTHORIZED)
        (asserts! (<= fee-percent u1000) ERR_NOT_AUTHORIZED)
        (var-set platform-fee-percent fee-percent)
        (ok true)
    )
)

(define-data-var contract-owner principal tx-sender)

(define-read-only (get-ride (ride-id uint))
    (map-get? rides ride-id)
)

(define-read-only (get-driver-profile (driver principal))
    (map-get? driver-profiles driver)
)

(define-read-only (get-rider-profile (rider principal))
    (map-get? rider-profiles rider)
)

(define-read-only (get-ride-escrow (ride-id uint))
    (map-get? ride-escrow ride-id)
)

(define-read-only (get-next-ride-id)
    (var-get next-ride-id)
)

(define-read-only (get-platform-fee)
    (var-get platform-fee-percent)
)

(define-read-only (get-active-rides-count)
    (let ((current-id (var-get next-ride-id)))
        (fold count-active-rides (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20) u0)
    )
)

(define-private (count-active-rides (ride-id uint) (count uint))
    (match (map-get? rides ride-id)
        ride (if (or (is-eq (get status ride) RIDE_STATUS_OPEN) 
                    (is-eq (get status ride) RIDE_STATUS_ACCEPTED)
                    (is-eq (get status ride) RIDE_STATUS_IN_PROGRESS))
                (+ count u1)
                count)
        count
    )
)

(define-private (record-driver-earnings (driver principal) (payment uint) (fee uint) (timestamp uint))
    (let ((current-earnings (default-to {total-earned: u0, platform-fees-paid: u0, completed-rides: u0} (map-get? driver-earnings driver))))
        (map-set driver-earnings driver {
            total-earned: (+ (get total-earned current-earnings) payment),
            platform-fees-paid: (+ (get platform-fees-paid current-earnings) fee),
            completed-rides: (+ (get completed-rides current-earnings) u1)
        })
    )
)

(define-private (record-rider-spend (rider principal) (fare uint) (timestamp uint))
    (let ((current-history (default-to {total-spent: u0, completed-rides: u0} (map-get? rider-history rider))))
        (map-set rider-history rider {
            total-spent: (+ (get total-spent current-history) fare),
            completed-rides: (+ (get completed-rides current-history) u1)
        })
    )
)

(define-private (record-ride-history (ride-id uint) (driver principal) (rider principal) (payment uint) (fee uint) (fare uint) (timestamp uint))
    (begin
        (map-set ride-records {user: driver, ride-id: ride-id} {
            fare: fare,
            earnings: payment,
            platform-fee: fee,
            completed-at: timestamp,
            other-party: rider,
            role: "driver"
        })
        (map-set ride-records {user: rider, ride-id: ride-id} {
            fare: fare,
            earnings: u0,
            platform-fee: u0,
            completed-at: timestamp,
            other-party: driver,
            role: "rider"
        })
        true
    )
)

(define-read-only (get-driver-earnings (driver principal))
    (map-get? driver-earnings driver)
)

(define-read-only (get-rider-history (rider principal))
    (map-get? rider-history rider)
)

(define-read-only (get-ride-record (user principal) (ride-id uint))
    (map-get? ride-records {user: user, ride-id: ride-id})
)
