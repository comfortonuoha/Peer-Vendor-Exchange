;; Peer-to-Peer Marketplace with Escrow Smart Contract
;; A trustless marketplace enabling direct buyer-seller transactions with built-in escrow,
;; automated dispute handling, product ratings, and transparent fee collection.
;; Eliminates intermediaries while ensuring secure fund custody and transaction integrity.

;; Administrator is set to contract deployer
(define-constant marketplace-owner tx-sender)

;; System-wide operational constraints
(define-constant max-listings-per-vendor u100)
(define-constant max-purchases-per-customer u500)
(define-constant max-commission-bps u1000)
(define-constant refund-window-blocks u100)
(define-constant min-rating-score u1)
(define-constant max-rating-score u5)
(define-constant bps-divisor u10000)

;; Error constants for failure cases
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-PRICE (err u101))
(define-constant ERR-INVALID-QUANTITY (err u102))
(define-constant ERR-LISTING-NOT-FOUND (err u103))
(define-constant ERR-PURCHASE-NOT-FOUND (err u104))
(define-constant ERR-INSUFFICIENT-BALANCE (err u105))
(define-constant ERR-OUT-OF-STOCK (err u106))
(define-constant ERR-ALREADY-COMPLETED (err u107))
(define-constant ERR-ALREADY-CANCELLED (err u108))
(define-constant ERR-FORBIDDEN (err u109))
(define-constant ERR-INVALID-STATUS (err u110))
(define-constant ERR-DUPLICATE-LISTING (err u111))
(define-constant ERR-INVALID-PRINCIPAL (err u112))
(define-constant ERR-REFUND-FAILED (err u113))
(define-constant ERR-INVALID-RATING (err u114))
(define-constant ERR-MARKETPLACE-PAUSED (err u115))
(define-constant ERR-INVALID-COMMISSION (err u116))
(define-constant ERR-STORAGE-LIMIT (err u117))
(define-constant ERR-NO-FEES (err u118))
(define-constant ERR-INVALID-DATA (err u119))
(define-constant ERR-LISTING-DISABLED (err u120))
(define-constant ERR-REFUND-WINDOW-EXPIRED (err u121))

;; Platform state variables
(define-data-var next-listing-id uint u1)
(define-data-var next-purchase-id uint u1)
(define-data-var platform-fee-bps uint u250)
(define-data-var accumulated-fees uint u0)
(define-data-var platform-active bool true)

;; Product listing storage with vendor information
(define-map listings
    uint
    {
        name: (string-ascii 50),
        description: (string-ascii 200),
        price: uint,
        stock: uint,
        vendor: principal,
        active: bool,
        total-sold: uint,
        created-at: uint
    }
)

;; Purchase order storage with escrow tracking
(define-map purchases
    uint
    {
        listing-id: uint,
        customer: principal,
        quantity: uint,
        total-amount: uint,
        status: (string-ascii 20),
        created-at: uint,
        completed-at: (optional uint),
        shipping-address: (string-ascii 100),
        fee-amount: uint
    }
)

;; Customer purchase history tracking
(define-map customer-purchases principal (list 500 uint))

;; Vendor listing inventory tracking
(define-map vendor-listings principal (list 100 uint))

;; Product review and rating system
(define-map reviews
    {listing-id: uint, customer: principal}
    {
        score: uint,
        comment: (string-ascii 200),
        created-at: uint
    }
)

;; Read-only function to fetch listing details
(define-read-only (get-listing (listing-id uint))
    (map-get? listings listing-id)
)

;; Read-only function to fetch purchase details
(define-read-only (get-purchase (purchase-id uint))
    (map-get? purchases purchase-id)
)

;; Read-only function to fetch customer's purchase history
(define-read-only (get-customer-history (customer principal))
    (default-to (list) (map-get? customer-purchases customer))
)

;; Read-only function to fetch vendor's listings
(define-read-only (get-vendor-inventory (vendor principal))
    (default-to (list) (map-get? vendor-listings vendor))
)

;; Read-only function to fetch current platform fee rate
(define-read-only (get-fee-rate)
    (var-get platform-fee-bps)
)

;; Read-only function to fetch accumulated platform fees
(define-read-only (get-total-fees)
    (var-get accumulated-fees)
)

;; Read-only function to check platform operational status
(define-read-only (is-platform-active)
    (var-get platform-active)
)

;; Read-only function to fetch product review
(define-read-only (get-review (listing-id uint) (customer principal))
    (map-get? reviews {listing-id: listing-id, customer: customer})
)

;; Read-only function to get next listing identifier
(define-read-only (get-next-listing-id)
    (var-get next-listing-id)
)

;; Read-only function to get next purchase identifier
(define-read-only (get-next-purchase-id)
    (var-get next-purchase-id)
)

;; Helper to verify caller is platform owner
(define-private (is-owner)
    (is-eq tx-sender marketplace-owner)
)

;; Helper to verify caller owns the listing
(define-private (owns-listing (listing-id uint))
    (match (get-listing listing-id)
        listing (is-eq tx-sender (get vendor listing))
        false
    )
)

;; Helper to verify caller owns the purchase
(define-private (owns-purchase (purchase-id uint))
    (match (get-purchase purchase-id)
        purchase (is-eq tx-sender (get customer purchase))
        false
    )
)

;; Helper to calculate platform commission from amount
(define-private (compute-fee (amount uint))
    (/ (* amount (var-get platform-fee-bps)) bps-divisor)
)

;; Helper to calculate vendor's net payout after fee
(define-private (compute-payout (amount uint))
    (- amount (compute-fee amount))
)

;; Helper to add purchase to customer's history
(define-private (record-customer-purchase (customer principal) (purchase-id uint))
    (let ((history (get-customer-history customer)))
        (map-set customer-purchases customer
            (unwrap! (as-max-len? (append history purchase-id) u500)
                     ERR-STORAGE-LIMIT)
        )
        (ok true)
    )
)

;; Helper to add listing to vendor's inventory
(define-private (record-vendor-listing (vendor principal) (listing-id uint))
    (let ((inventory (get-vendor-inventory vendor)))
        (map-set vendor-listings vendor
            (unwrap! (as-max-len? (append inventory listing-id) u100)
                     ERR-STORAGE-LIMIT)
        )
        (ok true)
    )
)

;; Helper to validate non-empty product name
(define-private (valid-name (name (string-ascii 50)))
    (> (len name) u0)
)

;; Helper to validate non-empty description
(define-private (valid-description (desc (string-ascii 200)))
    (> (len desc) u0)
)

;; Helper to validate non-empty shipping address
(define-private (valid-address (addr (string-ascii 100)))
    (> (len addr) u0)
)

;; Helper to validate non-empty review comment
(define-private (valid-comment (text (string-ascii 200)))
    (> (len text) u0)
)

;; Helper to check if listing ID exists
(define-private (listing-exists (listing-id uint))
    (and (>= listing-id u1) (< listing-id (var-get next-listing-id)))
)

;; Helper to validate rating is within bounds
(define-private (valid-rating (rating uint))
    (and (>= rating min-rating-score) (<= rating max-rating-score))
)

;; Helper to ensure platform is not paused
(define-private (require-active-platform)
    (begin
        (asserts! (var-get platform-active) ERR-MARKETPLACE-PAUSED)
        (ok true)
    )
)

;; Public function to create new product listing
(define-public (create-listing
    (name (string-ascii 50))
    (description (string-ascii 200))
    (price uint)
    (stock uint))
    (let
        (
            (listing-id (var-get next-listing-id))
        )
        (try! (require-active-platform))
        (asserts! (> price u0) ERR-INVALID-PRICE)
        (asserts! (> stock u0) ERR-INVALID-QUANTITY)
        (asserts! (valid-name name) ERR-INVALID-DATA)
        (asserts! (valid-description description) ERR-INVALID-DATA)

        (map-set listings listing-id {
            name: name,
            description: description,
            price: price,
            stock: stock,
            vendor: tx-sender,
            active: true,
            total-sold: u0,
            created-at: block-height
        })

        (try! (record-vendor-listing tx-sender listing-id))
        (var-set next-listing-id (+ listing-id u1))
        (ok listing-id)
    )
)

;; Public function to update listing stock quantity
(define-public (update-stock (listing-id uint) (new-stock uint))
    (let
        (
            (listing (unwrap! (get-listing listing-id) ERR-LISTING-NOT-FOUND))
        )
        (asserts! (owns-listing listing-id) ERR-FORBIDDEN)
        (try! (require-active-platform))

        (map-set listings listing-id
            (merge listing {stock: new-stock})
        )
        (ok true)
    )
)

;; Public function to update listing price
(define-public (update-price (listing-id uint) (new-price uint))
    (let
        (
            (listing (unwrap! (get-listing listing-id) ERR-LISTING-NOT-FOUND))
        )
        (asserts! (owns-listing listing-id) ERR-FORBIDDEN)
        (asserts! (> new-price u0) ERR-INVALID-PRICE)
        (try! (require-active-platform))

        (map-set listings listing-id
            (merge listing {price: new-price})
        )
        (ok true)
    )
)

;; Public function to deactivate listing
(define-public (deactivate-listing (listing-id uint))
    (let
        (
            (listing (unwrap! (get-listing listing-id) ERR-LISTING-NOT-FOUND))
        )
        (asserts! (owns-listing listing-id) ERR-FORBIDDEN)

        (map-set listings listing-id
            (merge listing {active: false})
        )
        (ok true)
    )
)

;; Public function to reactivate listing
(define-public (activate-listing (listing-id uint))
    (let
        (
            (listing (unwrap! (get-listing listing-id) ERR-LISTING-NOT-FOUND))
        )
        (asserts! (owns-listing listing-id) ERR-FORBIDDEN)

        (map-set listings listing-id
            (merge listing {active: true})
        )
        (ok true)
    )
)

;; Public function to place purchase order with escrow
(define-public (place-order
    (listing-id uint)
    (quantity uint)
    (shipping-address (string-ascii 100)))
    (let
        (
            (listing (unwrap! (get-listing listing-id) ERR-LISTING-NOT-FOUND))
            (total (* (get price listing) quantity))
            (fee (compute-fee total))
            (payout (compute-payout total))
            (purchase-id (var-get next-purchase-id))
        )
        (try! (require-active-platform))
        (asserts! (get active listing) ERR-LISTING-DISABLED)
        (asserts! (> quantity u0) ERR-INVALID-QUANTITY)
        (asserts! (<= quantity (get stock listing)) ERR-OUT-OF-STOCK)
        (asserts! (>= (stx-get-balance tx-sender) total) ERR-INSUFFICIENT-BALANCE)
        (asserts! (listing-exists listing-id) ERR-INVALID-DATA)
        (asserts! (valid-address shipping-address) ERR-INVALID-DATA)

        (try! (stx-transfer? total tx-sender (as-contract tx-sender)))

        (map-set purchases purchase-id {
            listing-id: listing-id,
            customer: tx-sender,
            quantity: quantity,
            total-amount: total,
            status: "pending",
            created-at: block-height,
            completed-at: none,
            shipping-address: shipping-address,
            fee-amount: fee
        })

        (map-set listings listing-id
            (merge listing {
                stock: (- (get stock listing) quantity),
                total-sold: (+ (get total-sold listing) quantity)
            })
        )

        (try! (record-customer-purchase tx-sender purchase-id))
        (var-set next-purchase-id (+ purchase-id u1))
        (var-set accumulated-fees (+ (var-get accumulated-fees) fee))
        (ok purchase-id)
    )
)

;; Public function for vendor to fulfill order and receive payment
(define-public (fulfill-order (purchase-id uint))
    (let
        (
            (purchase (unwrap! (get-purchase purchase-id) ERR-PURCHASE-NOT-FOUND))
            (listing (unwrap! (get-listing (get listing-id purchase)) ERR-LISTING-NOT-FOUND))
            (payout (compute-payout (get total-amount purchase)))
        )
        (asserts! (is-eq tx-sender (get vendor listing)) ERR-FORBIDDEN)
        (asserts! (is-eq (get status purchase) "pending") ERR-INVALID-STATUS)

        (try! (as-contract (stx-transfer? payout tx-sender (get vendor listing))))

        (map-set purchases purchase-id
            (merge purchase {
                status: "fulfilled",
                completed-at: (some block-height)
            })
        )
        (ok true)
    )
)

;; Public function for customer to cancel pending order
(define-public (cancel-order (purchase-id uint))
    (let
        (
            (purchase (unwrap! (get-purchase purchase-id) ERR-PURCHASE-NOT-FOUND))
            (listing (unwrap! (get-listing (get listing-id purchase)) ERR-LISTING-NOT-FOUND))
        )
        (asserts! (owns-purchase purchase-id) ERR-FORBIDDEN)
        (asserts! (is-eq (get status purchase) "pending") ERR-INVALID-STATUS)

        (try! (as-contract (stx-transfer? (get total-amount purchase) tx-sender (get customer purchase))))

        (map-set listings (get listing-id purchase)
            (merge listing {
                stock: (+ (get stock listing) (get quantity purchase)),
                total-sold: (- (get total-sold listing) (get quantity purchase))
            })
        )

        (map-set purchases purchase-id
            (merge purchase {status: "cancelled"})
        )

        (var-set accumulated-fees (- (var-get accumulated-fees) (get fee-amount purchase)))
        (ok true)
    )
)

;; Public function to request refund for completed order
(define-public (request-refund (purchase-id uint))
    (let
        (
            (purchase (unwrap! (get-purchase purchase-id) ERR-PURCHASE-NOT-FOUND))
            (listing (unwrap! (get-listing (get listing-id purchase)) ERR-LISTING-NOT-FOUND))
            (completion-block (unwrap! (get completed-at purchase) ERR-INVALID-STATUS))
        )
        (asserts! (owns-purchase purchase-id) ERR-FORBIDDEN)
        (asserts! (is-eq (get status purchase) "fulfilled") ERR-INVALID-STATUS)
        (asserts! (< (- block-height completion-block) refund-window-blocks) ERR-REFUND-WINDOW-EXPIRED)

        (try! (as-contract (stx-transfer? (get total-amount purchase) tx-sender (get customer purchase))))

        (map-set purchases purchase-id
            (merge purchase {status: "refunded"})
        )
        (ok true)
    )
)

;; Public function to submit product review
(define-public (submit-review
    (listing-id uint)
    (score uint)
    (comment (string-ascii 200)))
    (let
        (
            (listing (unwrap! (get-listing listing-id) ERR-LISTING-NOT-FOUND))
        )
        (asserts! (valid-rating score) ERR-INVALID-RATING)
        (asserts! (listing-exists listing-id) ERR-INVALID-DATA)
        (asserts! (valid-comment comment) ERR-INVALID-DATA)

        (map-set reviews
            {listing-id: listing-id, customer: tx-sender}
            {
                score: score,
                comment: comment,
                created-at: block-height
            }
        )
        (ok true)
    )
)

;; Public function to update platform fee rate
(define-public (set-fee-rate (new-rate uint))
    (begin
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (asserts! (<= new-rate max-commission-bps) ERR-INVALID-COMMISSION)
        (var-set platform-fee-bps new-rate)
        (ok true)
    )
)

;; Public function to pause platform operations
(define-public (pause-platform)
    (begin
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (var-set platform-active false)
        (ok true)
    )
)

;; Public function to resume platform operations
(define-public (unpause-platform)
    (begin
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (var-set platform-active true)
        (ok true)
    )
)

;; Public function to withdraw accumulated fees
(define-public (withdraw-fees)
    (let
        (
            (fees (var-get accumulated-fees))
        )
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (asserts! (> fees u0) ERR-NO-FEES)

        (try! (as-contract (stx-transfer? fees tx-sender marketplace-owner)))
        (var-set accumulated-fees u0)
        (ok fees)
    )
)

;; Public function for owner to cancel any pending order
(define-public (admin-cancel-order (purchase-id uint))
    (let
        (
            (purchase (unwrap! (get-purchase purchase-id) ERR-PURCHASE-NOT-FOUND))
            (listing (unwrap! (get-listing (get listing-id purchase)) ERR-LISTING-NOT-FOUND))
        )
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status purchase) "pending") ERR-INVALID-STATUS)

        (try! (as-contract (stx-transfer? (get total-amount purchase) tx-sender (get customer purchase))))

        (map-set listings (get listing-id purchase)
            (merge listing {
                stock: (+ (get stock listing) (get quantity purchase)),
                total-sold: (- (get total-sold listing) (get quantity purchase))
            })
        )

        (map-set purchases purchase-id
            (merge purchase {status: "cancelled"})
        )

        (var-set accumulated-fees (- (var-get accumulated-fees) (get fee-amount purchase)))
        (ok true)
    )
)