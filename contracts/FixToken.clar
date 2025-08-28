;; FixToken - Advanced SIP-10 Fungible Token for FixStake with Enhanced Features

(define-trait sip-10-trait
  (
    (transfer (uint principal principal (optional (buff 34))) (response bool uint))
    (get-name () (response (string-ascii 32) uint))
    (get-symbol () (response (string-ascii 32) uint))
    (get-decimals () (response uint uint))
    (get-balance (principal) (response uint uint))
    (get-total-supply () (response uint uint))
    (get-token-uri () (response (optional (string-utf8 256)) uint))
  )
)

(define-fungible-token fix-token u1000000000) ;; 1 billion total supply

(define-constant ERR-NOT-AUTHORIZED u401)
(define-constant ERR-PAUSED u402)
(define-constant ERR-INVALID-AMOUNT u403)
(define-constant ERR-INVALID-RECIPIENT u404)
(define-constant ERR-INVALID-MINTER u405)
(define-constant ERR-ALREADY-REGISTERED u406)
(define-constant ERR-METADATA-TOO-LONG u407)
(define-constant ERR-NOT-OWNER u408)
(define-constant MAX-METADATA-LEN u500)

(define-data-var contract-owner principal tx-sender)
(define-data-var paused bool false)
(define-data-var total-supply uint u0)
(define-map balances principal uint)
(define-map minters principal bool)
(define-map mint-records uint { amount: uint, recipient: principal, metadata: (string-utf8 500), timestamp: uint })
(define-data-var mint-counter uint u0)

;; Initialization
(begin
  (map-set minters tx-sender true) ;; Owner is initial minter
  (map-set balances tx-sender u1000000000)
  (var-set total-supply u1000000000)
)

(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
  (begin
    (asserts! (not (var-get paused)) (err ERR-PAUSED))
    (asserts! (is-eq tx-sender sender) (err ERR-NOT-AUTHORIZED))
    (asserts! (> amount u0) (err ERR-INVALID-AMOUNT))
    (asserts! (not (is-eq recipient 'SP000000000000000000002Q6VF78)) (err ERR-INVALID-RECIPIENT)) ;; Example invalid recipient
    (match (ft-transfer? fix-token amount sender recipient)
      success (ok true)
      error (err error)
    )
  )
)

(define-read-only (get-name)
  (ok "FixToken")
)

(define-read-only (get-symbol)
  (ok "FIX")
)

(define-read-only (get-decimals)
  (ok u6)
)

(define-read-only (get-balance (account principal))
  (ok (ft-get-balance fix-token account))
)

(define-read-only (get-total-supply)
  (ok (var-get total-supply))
)

(define-read-only (get-token-uri)
  (ok (some u"https://fixstake.com/token-metadata.json"))
)

(define-public (set-owner (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-NOT-AUTHORIZED))
    (var-set contract-owner new-owner)
    (ok true)
  )
)

(define-public (pause)
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-NOT-AUTHORIZED))
    (var-set paused true)
    (ok true)
  )
)

(define-public (unpause)
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-NOT-AUTHORIZED))
    (var-set paused false)
    (ok true)
  )
)

(define-public (add-minter (minter principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-NOT-AUTHORIZED))
    (asserts! (is-none (map-get? minters minter)) (err ERR-ALREADY-REGISTERED))
    (map-set minters minter true)
    (ok true)
  )
)

(define-public (remove-minter (minter principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-NOT-AUTHORIZED))
    (map-set minters minter false)
    (ok true)
  )
)

(define-read-only (is-minter (account principal))
  (default-to false (map-get? minters account))
)

(define-read-only (is-paused)
  (var-get paused)
)

(define-public (mint (amount uint) (recipient principal) (metadata (string-utf8 500)))
  (begin
    (asserts! (not (var-get paused)) (err ERR-PAUSED))
    (asserts! (is-minter tx-sender) (err ERR-INVALID-MINTER))
    (asserts! (> amount u0) (err ERR-INVALID-AMOUNT))
    (asserts! (not (is-eq recipient 'SP000000000000000000002Q6VF78)) (err ERR-INVALID-RECIPIENT))
    (asserts! (<= (len metadata) MAX-METADATA-LEN) (err ERR-METADATA-TOO-LONG))
    (match (ft-mint? fix-token amount recipient)
      success (begin
        (let ((current-total (var-get total-supply)))
          (var-set total-supply (+ current-total amount))
        )
        (let ((token-id (+ (var-get mint-counter) u1)))
          (map-set mint-records token-id { amount: amount, recipient: recipient, metadata: metadata, timestamp: block-height })
          (var-set mint-counter token-id)
        )
        (ok true)
      )
      error (err error)
    )
  )
)

(define-read-only (get-mint-record (token-id uint))
  (map-get? mint-records token-id)
)

(define-public (burn (amount uint))
  (begin
    (asserts! (not (var-get paused)) (err ERR-PAUSED))
    (asserts! (> amount u0) (err ERR-INVALID-AMOUNT))
    (match (ft-burn? fix-token amount tx-sender)
      success (begin
        (let ((current-total (var-get total-supply)))
          (var-set total-supply (- current-total amount))
        )
        (ok true)
      )
      error (err error)
    )
  )
)

(define-public (burn-from (amount uint) (owner principal))
  (begin
    (asserts! (not (var-get paused)) (err ERR-PAUSED))
    (asserts! (is-eq tx-sender owner) (err ERR-NOT-OWNER)) ;; Simplified, add allowances in full impl
    (asserts! (> amount u0) (err ERR-INVALID-AMOUNT))
    (match (ft-burn? fix-token amount owner)
      success (begin
        (let ((current-total (var-get total-supply)))
          (var-set total-supply (- current-total amount))
        )
        (ok true)
      )
      error (err error)
    )
  )
)

;; Additional utility functions for robustness
(define-read-only (get-owner)
  (ok (var-get contract-owner))
)

(define-read-only (get-mint-counter)
  (ok (var-get mint-counter))
)