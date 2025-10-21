
;; title: StreamPay
;; version: 1.0.0
;; summary: Real-time invoice payment streaming protocol with continuous settlement and micro-payment support
;; description: StreamPay allows users to create payment streams for invoices that settle continuously over time,
;;              enabling micro-payments and real-time fund transfers between parties.

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-STREAM-NOT-FOUND (err u101))
(define-constant ERR-STREAM-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-INVALID-DURATION (err u104))
(define-constant ERR-STREAM-ENDED (err u105))
(define-constant ERR-INSUFFICIENT-BALANCE (err u106))
(define-constant ERR-STREAM-NOT-ACTIVE (err u107))
(define-constant ERR-ALREADY-CANCELLED (err u108))
(define-constant ERR-INVALID-RECIPIENT (err u109))

;; data vars
;;
(define-data-var stream-nonce uint u0)

;; data maps
;;
;; Stream data structure
(define-map streams
    uint  ;; stream-id
    {
        sender: principal,
        recipient: principal,
        total-amount: uint,
        amount-withdrawn: uint,
        start-block: uint,
        end-block: uint,
        rate-per-block: uint,
        is-active: bool,
        invoice-id: (optional (string-ascii 64))
    }
)

;; Track user's active streams
(define-map user-streams
    principal
    (list 100 uint)
)

;; public functions
;;

;; Create a new payment stream
(define-public (create-stream
    (recipient principal)
    (total-amount uint)
    (duration-blocks uint)
    (invoice-id (optional (string-ascii 64))))
    (let
        (
            (stream-id (var-get stream-nonce))
            (rate (/ total-amount duration-blocks))
            (start-block block-height)
            (end-block (+ block-height duration-blocks))
        )
        ;; Validation
        (asserts! (not (is-eq recipient tx-sender)) ERR-INVALID-RECIPIENT)
        (asserts! (> total-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (> duration-blocks u0) ERR-INVALID-DURATION)
        (asserts! (>= (stx-get-balance tx-sender) total-amount) ERR-INSUFFICIENT-BALANCE)

        ;; Transfer funds to contract
        (try! (stx-transfer? total-amount tx-sender (as-contract tx-sender)))

        ;; Create stream
        (map-set streams stream-id {
            sender: tx-sender,
            recipient: recipient,
            total-amount: total-amount,
            amount-withdrawn: u0,
            start-block: start-block,
            end-block: end-block,
            rate-per-block: rate,
            is-active: true,
            invoice-id: invoice-id
        })

        ;; Update stream nonce
        (var-set stream-nonce (+ stream-id u1))

        ;; Track stream for sender
        (update-user-streams tx-sender stream-id)

        (ok stream-id)
    )
)

;; Withdraw available funds from a stream
(define-public (withdraw-from-stream (stream-id uint))
    (let
        (
            (stream (unwrap! (map-get? streams stream-id) ERR-STREAM-NOT-FOUND))
            (available (try! (get-withdrawable-amount stream-id)))
        )
        ;; Validation
        (asserts! (is-eq tx-sender (get recipient stream)) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active stream) ERR-STREAM-NOT-ACTIVE)
        (asserts! (> available u0) ERR-INVALID-AMOUNT)

        ;; Update stream
        (map-set streams stream-id
            (merge stream {
                amount-withdrawn: (+ (get amount-withdrawn stream) available)
            })
        )

        ;; Transfer funds to recipient
        (try! (as-contract (stx-transfer? available tx-sender (get recipient stream))))

        (ok available)
    )
)

;; Cancel a stream and return remaining funds
(define-public (cancel-stream (stream-id uint))
    (let
        (
            (stream (unwrap! (map-get? streams stream-id) ERR-STREAM-NOT-FOUND))
            (withdrawable (try! (get-withdrawable-amount stream-id)))
            (remaining (- (get total-amount stream)
                         (+ (get amount-withdrawn stream) withdrawable)))
        )
        ;; Only sender can cancel
        (asserts! (is-eq tx-sender (get sender stream)) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active stream) ERR-ALREADY-CANCELLED)

        ;; Mark stream as inactive
        (map-set streams stream-id
            (merge stream {
                is-active: false,
                amount-withdrawn: (+ (get amount-withdrawn stream) withdrawable)
            })
        )

        ;; Transfer withdrawable amount to recipient
        (if (> withdrawable u0)
            (try! (as-contract (stx-transfer? withdrawable tx-sender (get recipient stream))))
            true
        )

        ;; Return remaining funds to sender
        (if (> remaining u0)
            (try! (as-contract (stx-transfer? remaining tx-sender (get sender stream))))
            true
        )

        (ok {withdrawn: withdrawable, returned: remaining})
    )
)

;; Batch withdraw from multiple streams
(define-public (batch-withdraw (stream-ids (list 10 uint)))
    (let
        (
            (results (map withdraw-from-single-stream stream-ids))
        )
        (ok results)
    )
)

;; read only functions
;;

;; Get stream details
(define-read-only (get-stream (stream-id uint))
    (ok (map-get? streams stream-id))
)

;; Calculate withdrawable amount for a stream
(define-read-only (get-withdrawable-amount (stream-id uint))
    (let
        (
            (stream (unwrap! (map-get? streams stream-id) ERR-STREAM-NOT-FOUND))
        )
        (if (get is-active stream)
            (let
                (
                    (current-block block-height)
                    (elapsed-blocks (if (>= current-block (get end-block stream))
                                      (- (get end-block stream) (get start-block stream))
                                      (- current-block (get start-block stream))))
                    (total-earned (* (get rate-per-block stream) elapsed-blocks))
                    (available (- total-earned (get amount-withdrawn stream)))
                )
                (ok available)
            )
            (ok u0)
        )
    )
)

;; Get stream progress percentage (0-100)
(define-read-only (get-stream-progress (stream-id uint))
    (let
        (
            (stream (unwrap! (map-get? streams stream-id) ERR-STREAM-NOT-FOUND))
            (elapsed-blocks (- block-height (get start-block stream)))
            (total-blocks (- (get end-block stream) (get start-block stream)))
            (progress (if (>= block-height (get end-block stream))
                        u100
                        (/ (* elapsed-blocks u100) total-blocks)))
        )
        (ok progress)
    )
)

;; Get all stream IDs for a user
(define-read-only (get-user-streams (user principal))
    (ok (default-to (list) (map-get? user-streams user)))
)

;; Get stream count
(define-read-only (get-stream-count)
    (ok (var-get stream-nonce))
)

;; Get stream balance (total - withdrawn)
(define-read-only (get-stream-balance (stream-id uint))
    (let
        (
            (stream (unwrap! (map-get? streams stream-id) ERR-STREAM-NOT-FOUND))
            (balance (- (get total-amount stream) (get amount-withdrawn stream)))
        )
        (ok balance)
    )
)

;; Check if stream is complete
(define-read-only (is-stream-complete (stream-id uint))
    (let
        (
            (stream (unwrap! (map-get? streams stream-id) ERR-STREAM-NOT-FOUND))
        )
        (ok (>= block-height (get end-block stream)))
    )
)

;; private functions
;;

;; Helper function to update user streams list
(define-private (update-user-streams (user principal) (stream-id uint))
    (let
        (
            (current-streams (default-to (list) (map-get? user-streams user)))
            (updated-streams (unwrap-panic (as-max-len? (append current-streams stream-id) u100)))
        )
        (map-set user-streams user updated-streams)
        true
    )
)

;; Helper for batch withdraw
(define-private (withdraw-from-single-stream (stream-id uint))
    (match (get-withdrawable-amount stream-id)
        success (if (> success u0)
                   {stream-id: stream-id, amount: success, success: true}
                   {stream-id: stream-id, amount: u0, success: false})
        error {stream-id: stream-id, amount: u0, success: false}
    )
)
