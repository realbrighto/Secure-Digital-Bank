;; SECURESTACK DIGITAL BANKING PLATFORM SMART CONTRACT
;; Only state-modifying functions that require gas fees and write to blockchain

;; ERROR CONSTANTS

(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INSUFFICIENT-FUNDS (err u101))
(define-constant ERR-INVALID-TRANSACTION-AMOUNT (err u102))
(define-constant ERR-DAILY-WITHDRAWAL-LIMIT-EXCEEDED (err u103))
(define-constant ERR-BANKING-SYSTEM-OFFLINE (err u104))
(define-constant ERR-CUSTOMER-ACCOUNT-NOT-EXISTS (err u106))
(define-constant ERR-CUSTOMER-ACCOUNT-ALREADY-EXISTS (err u107))
(define-constant ERR-SELF-TRANSFER-NOT-ALLOWED (err u108))
(define-constant ERR-TRANSACTION-FEE-TOO-HIGH (err u109))
(define-constant ERR-LIMIT-BELOW-MINIMUM-THRESHOLD (err u110))
(define-constant ERR-LIMIT-EXCEEDS-MAXIMUM-THRESHOLD (err u111))
(define-constant ERR-CUSTOMER-ACCOUNT-IS-LOCKED (err u112))
(define-constant ERR-INVALID-SECURITY-CODE (err u113))
(define-constant ERR-MAX-UNLOCK-ATTEMPTS-REACHED (err u114))
(define-constant ERR-SECURITY-ATTEMPT-LIMIT-OUT-OF-BOUNDS (err u116))
(define-constant ERR-ACCOUNT-FREEZE-ACTIVE (err u118))
(define-constant ERR-MAINTENANCE-MODE-ACTIVE (err u119))
(define-constant ERR-INVALID-SECURITY-LEVEL (err u120))

;; SYSTEM CONFIGURATION CONSTANTS

(define-constant contract-administrator tx-sender)
(define-constant micro-stx-conversion-rate u1000000)
(define-constant default-transaction-fee micro-stx-conversion-rate)
(define-constant default-daily-withdrawal-cap (* u1000 micro-stx-conversion-rate))
(define-constant maximum-transaction-fee-threshold (* u10 micro-stx-conversion-rate))
(define-constant minimum-daily-limit-threshold micro-stx-conversion-rate)
(define-constant maximum-daily-limit-threshold (* u10000 micro-stx-conversion-rate))
(define-constant blockchain-blocks-per-day u144)
(define-constant min-security-attempts u1)
(define-constant max-security-attempts u10)
(define-constant default-max-unlock-attempts u3)
(define-constant minimum-deposit-amount (* u1 micro-stx-conversion-rate))
(define-constant minimum-withdrawal-amount (* u1 micro-stx-conversion-rate))
(define-constant minimum-transfer-amount (* u1 micro-stx-conversion-rate))
(define-constant maximum-single-transaction (* u100000 micro-stx-conversion-rate))
(define-constant empty-hash-placeholder 0x0000000000000000000000000000000000000000000000000000000000000000)
(define-constant transaction-fee-percentage u100)

;; GLOBAL STATE VARIABLES

(define-data-var banking-system-active bool true)
(define-data-var maintenance-mode-active bool false)
(define-data-var current-withdrawal-fee uint default-transaction-fee)
(define-data-var current-daily-withdrawal-limit uint default-daily-withdrawal-cap)
(define-data-var total-platform-deposits uint u0)
(define-data-var total-platform-withdrawals uint u0)
(define-data-var total-platform-transfers uint u0)
(define-data-var global-transaction-counter uint u0)
(define-data-var max-unlock-attempts-allowed uint default-max-unlock-attempts)
(define-data-var total-registered-customers uint u0)
(define-data-var total-active-accounts uint u0)
(define-data-var total-locked-accounts uint u0)
(define-data-var emergency-pause-enabled bool false)
(define-data-var minimum-account-balance uint u0)

;; DATA STORAGE MAPS

(define-map customer-balances principal uint)
(define-map daily-withdrawal-tracker { customer: principal, day: uint } uint)
(define-map registered-customers principal bool)
(define-map customer-security-settings principal { account-locked: bool, failed-unlock-attempts: uint, security-code-hash: (buff 32), security-level: uint, last-login-block: uint, account-created-block: uint })
(define-map banking-transaction-history uint { tx-id: uint, customer: principal, operation: (string-ascii 30), amount: uint, timestamp: uint, block-number: uint, transaction-fee: uint, recipient: (optional principal), transaction-status: (string-ascii 20) })
(define-map customer-account-metadata principal { account-tier: (string-ascii 20), total-deposits: uint, total-withdrawals: uint, total-transfers-sent: uint, total-transfers-received: uint, account-creation-timestamp: uint, last-activity-block: uint, kyc-verified: bool, account-frozen: bool })

;; UTILITY FUNCTIONS

(define-private (calculate-current-banking-day)
  (/ block-height blockchain-blocks-per-day))

(define-private (calculate-dynamic-transaction-fee (amount uint))
  (let ((percentage-fee (/ (* amount transaction-fee-percentage) u10000)))
    (if (> percentage-fee (var-get current-withdrawal-fee))
        (var-get current-withdrawal-fee)
        percentage-fee)))

(define-private (check-account-lock-status (customer principal))
  (match (map-get? customer-security-settings customer)
    security-data (get account-locked security-data)
    false))

(define-private (check-account-freeze-status (customer principal))
  (match (map-get? customer-account-metadata customer)
    metadata (get account-frozen metadata)
    false))

(define-private (get-current-failed-attempts (customer principal))
  (match (map-get? customer-security-settings customer)
    security-data (get failed-unlock-attempts security-data)
    u0))

(define-private (verify-customer-registration (customer principal))
  (default-to false (map-get? registered-customers customer)))

(define-private (get-daily-withdrawal-total (customer principal))
  (default-to u0 (map-get? daily-withdrawal-tracker { customer: customer, day: (calculate-current-banking-day) })))

(define-private (update-daily-withdrawal-record (customer principal) (amount uint))
  (let ((current-day (calculate-current-banking-day))
        (existing-total (get-daily-withdrawal-total customer)))
    (map-set daily-withdrawal-tracker { customer: customer, day: current-day } (+ existing-total amount))))

(define-private (record-banking-transaction (customer principal) (operation (string-ascii 30)) (amount uint) (fee uint) (recipient (optional principal)))
  (let ((new-tx-id (+ (var-get global-transaction-counter) u1)))
    (map-set banking-transaction-history new-tx-id
      { tx-id: new-tx-id, customer: customer, operation: operation, amount: amount, timestamp: block-height, block-number: block-height, transaction-fee: fee, recipient: recipient, transaction-status: "completed" })
    (var-set global-transaction-counter new-tx-id)
    new-tx-id))

(define-private (update-customer-activity (customer principal))
  (match (map-get? customer-account-metadata customer)
    metadata (map-set customer-account-metadata customer (merge metadata { last-activity-block: block-height }))
    false))

(define-private (validate-transaction-amount (amount uint))
  (and (>= amount minimum-deposit-amount) (<= amount maximum-single-transaction)))

(define-private (check-maintenance-mode)
  (not (var-get maintenance-mode-active)))

;; ON-CHAIN FUNCTIONS (STATE-MODIFYING ONLY)

;; CUSTOMER ACCOUNT MANAGEMENT
(define-public (create-new-customer-account)
  (begin
    (asserts! (var-get banking-system-active) ERR-BANKING-SYSTEM-OFFLINE)
    (asserts! (check-maintenance-mode) ERR-MAINTENANCE-MODE-ACTIVE)
    (asserts! (not (verify-customer-registration tx-sender)) ERR-CUSTOMER-ACCOUNT-ALREADY-EXISTS)
    (map-set registered-customers tx-sender true)
    (map-set customer-balances tx-sender u0)
    (map-set customer-security-settings tx-sender { account-locked: false, failed-unlock-attempts: u0, security-code-hash: empty-hash-placeholder, security-level: u1, last-login-block: block-height, account-created-block: block-height })
    (map-set customer-account-metadata tx-sender { account-tier: "standard", total-deposits: u0, total-withdrawals: u0, total-transfers-sent: u0, total-transfers-received: u0, account-creation-timestamp: block-height, last-activity-block: block-height, kyc-verified: false, account-frozen: false })
    (var-set total-registered-customers (+ (var-get total-registered-customers) u1))
    (var-set total-active-accounts (+ (var-get total-active-accounts) u1))
    (record-banking-transaction tx-sender "account-creation" u0 u0 none)
    (ok true)))

(define-public (enable-account-security (security-hash (buff 32)) (security-level uint))
  (begin
    (asserts! (verify-customer-registration tx-sender) ERR-CUSTOMER-ACCOUNT-NOT-EXISTS)
    (asserts! (not (check-account-lock-status tx-sender)) ERR-CUSTOMER-ACCOUNT-IS-LOCKED)
    (asserts! (not (check-account-freeze-status tx-sender)) ERR-ACCOUNT-FREEZE-ACTIVE)
    (asserts! (not (is-eq security-hash empty-hash-placeholder)) ERR-INVALID-SECURITY-CODE)
    (asserts! (and (>= security-level u1) (<= security-level u5)) ERR-INVALID-SECURITY-LEVEL)
    (let ((current-security (unwrap-panic (map-get? customer-security-settings tx-sender))))
      (map-set customer-security-settings tx-sender (merge current-security { account-locked: true, failed-unlock-attempts: u0, security-code-hash: security-hash, security-level: security-level, last-login-block: block-height })))
    (var-set total-locked-accounts (+ (var-get total-locked-accounts) u1))
    (var-set total-active-accounts (- (var-get total-active-accounts) u1))
    (update-customer-activity tx-sender)
    (record-banking-transaction tx-sender "security-enabled" u0 u0 none)
    (ok true)))

(define-public (unlock-customer-account (provided-security-code (buff 32)))
  (begin
    (asserts! (verify-customer-registration tx-sender) ERR-CUSTOMER-ACCOUNT-NOT-EXISTS)
    (asserts! (check-account-lock-status tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (check-account-freeze-status tx-sender)) ERR-ACCOUNT-FREEZE-ACTIVE)
    (let ((security-data (unwrap-panic (map-get? customer-security-settings tx-sender)))
          (stored-security-hash (get security-code-hash security-data))
          (current-attempts (get failed-unlock-attempts security-data))
          (max-attempts (var-get max-unlock-attempts-allowed)))
      (asserts! (< current-attempts max-attempts) ERR-MAX-UNLOCK-ATTEMPTS-REACHED)
      (if (is-eq provided-security-code stored-security-hash)
        (begin
          (map-set customer-security-settings tx-sender (merge security-data { account-locked: false, failed-unlock-attempts: u0, security-code-hash: empty-hash-placeholder, last-login-block: block-height }))
          (var-set total-locked-accounts (- (var-get total-locked-accounts) u1))
          (var-set total-active-accounts (+ (var-get total-active-accounts) u1))
          (update-customer-activity tx-sender)
          (record-banking-transaction tx-sender "account-unlocked" u0 u0 none)
          (ok true))
        (begin
          (map-set customer-security-settings tx-sender (merge security-data { failed-unlock-attempts: (+ current-attempts u1), last-login-block: block-height }))
          ERR-INVALID-SECURITY-CODE)))))

;; CORE BANKING TRANSACTIONS
(define-public (deposit-funds-to-account (deposit-amount uint))
  (begin
    (asserts! (var-get banking-system-active) ERR-BANKING-SYSTEM-OFFLINE)
    (asserts! (check-maintenance-mode) ERR-MAINTENANCE-MODE-ACTIVE)
    (asserts! (not (var-get emergency-pause-enabled)) ERR-BANKING-SYSTEM-OFFLINE)
    (asserts! (validate-transaction-amount deposit-amount) ERR-INVALID-TRANSACTION-AMOUNT)
    (asserts! (verify-customer-registration tx-sender) ERR-CUSTOMER-ACCOUNT-NOT-EXISTS)
    (asserts! (not (check-account-lock-status tx-sender)) ERR-CUSTOMER-ACCOUNT-IS-LOCKED)
    (asserts! (not (check-account-freeze-status tx-sender)) ERR-ACCOUNT-FREEZE-ACTIVE)
    (try! (stx-transfer? deposit-amount tx-sender (as-contract tx-sender)))
    (let ((current-customer-balance (default-to u0 (map-get? customer-balances tx-sender)))
          (current-metadata (unwrap-panic (map-get? customer-account-metadata tx-sender))))
      (map-set customer-balances tx-sender (+ current-customer-balance deposit-amount))
      (map-set customer-account-metadata tx-sender (merge current-metadata { total-deposits: (+ (get total-deposits current-metadata) deposit-amount), last-activity-block: block-height }))
      (var-set total-platform-deposits (+ (var-get total-platform-deposits) deposit-amount))
      (record-banking-transaction tx-sender "funds-deposited" deposit-amount u0 none)
      (ok deposit-amount))))

(define-public (withdraw-funds-from-account (withdrawal-amount uint))
  (begin
    (asserts! (var-get banking-system-active) ERR-BANKING-SYSTEM-OFFLINE)
    (asserts! (check-maintenance-mode) ERR-MAINTENANCE-MODE-ACTIVE)
    (asserts! (not (var-get emergency-pause-enabled)) ERR-BANKING-SYSTEM-OFFLINE)
    (asserts! (validate-transaction-amount withdrawal-amount) ERR-INVALID-TRANSACTION-AMOUNT)
    (asserts! (verify-customer-registration tx-sender) ERR-CUSTOMER-ACCOUNT-NOT-EXISTS)
    (asserts! (not (check-account-lock-status tx-sender)) ERR-CUSTOMER-ACCOUNT-IS-LOCKED)
    (asserts! (not (check-account-freeze-status tx-sender)) ERR-ACCOUNT-FREEZE-ACTIVE)
    (let ((current-customer-balance (default-to u0 (map-get? customer-balances tx-sender)))
          (processing-fee (calculate-dynamic-transaction-fee withdrawal-amount))
          (total-transaction-cost (+ withdrawal-amount processing-fee))
          (daily-withdrawal-total (get-daily-withdrawal-total tx-sender))
          (daily-limit (var-get current-daily-withdrawal-limit))
          (current-metadata (unwrap-panic (map-get? customer-account-metadata tx-sender))))
      (asserts! (>= current-customer-balance total-transaction-cost) ERR-INSUFFICIENT-FUNDS)
      (asserts! (<= (+ daily-withdrawal-total withdrawal-amount) daily-limit) ERR-DAILY-WITHDRAWAL-LIMIT-EXCEEDED)
      (asserts! (>= (- current-customer-balance total-transaction-cost) (var-get minimum-account-balance)) ERR-INSUFFICIENT-FUNDS)
      (map-set customer-balances tx-sender (- current-customer-balance total-transaction-cost))
      (update-daily-withdrawal-record tx-sender withdrawal-amount)
      (map-set customer-account-metadata tx-sender (merge current-metadata { total-withdrawals: (+ (get total-withdrawals current-metadata) withdrawal-amount), last-activity-block: block-height }))
      (try! (as-contract (stx-transfer? withdrawal-amount tx-sender tx-sender)))
      (var-set total-platform-withdrawals (+ (var-get total-platform-withdrawals) withdrawal-amount))
      (record-banking-transaction tx-sender "funds-withdrawn" withdrawal-amount processing-fee none)
      (ok withdrawal-amount))))

(define-public (transfer-funds-between-accounts (recipient principal) (transfer-amount uint))
  (begin
    (asserts! (var-get banking-system-active) ERR-BANKING-SYSTEM-OFFLINE)
    (asserts! (check-maintenance-mode) ERR-MAINTENANCE-MODE-ACTIVE)
    (asserts! (not (var-get emergency-pause-enabled)) ERR-BANKING-SYSTEM-OFFLINE)
    (asserts! (validate-transaction-amount transfer-amount) ERR-INVALID-TRANSACTION-AMOUNT)
    (asserts! (verify-customer-registration tx-sender) ERR-CUSTOMER-ACCOUNT-NOT-EXISTS)
    (asserts! (verify-customer-registration recipient) ERR-CUSTOMER-ACCOUNT-NOT-EXISTS)
    (asserts! (not (is-eq tx-sender recipient)) ERR-SELF-TRANSFER-NOT-ALLOWED)
    (asserts! (not (check-account-lock-status tx-sender)) ERR-CUSTOMER-ACCOUNT-IS-LOCKED)
    (asserts! (not (check-account-lock-status recipient)) ERR-CUSTOMER-ACCOUNT-IS-LOCKED)
    (asserts! (not (check-account-freeze-status tx-sender)) ERR-ACCOUNT-FREEZE-ACTIVE)
    (asserts! (not (check-account-freeze-status recipient)) ERR-ACCOUNT-FREEZE-ACTIVE)
    (let ((sender-current-balance (default-to u0 (map-get? customer-balances tx-sender)))
          (recipient-current-balance (default-to u0 (map-get? customer-balances recipient)))
          (sender-metadata (unwrap-panic (map-get? customer-account-metadata tx-sender)))
          (recipient-metadata (unwrap-panic (map-get? customer-account-metadata recipient))))
      (asserts! (>= sender-current-balance transfer-amount) ERR-INSUFFICIENT-FUNDS)
      (asserts! (>= (- sender-current-balance transfer-amount) (var-get minimum-account-balance)) ERR-INSUFFICIENT-FUNDS)
      (map-set customer-balances tx-sender (- sender-current-balance transfer-amount))
      (map-set customer-balances recipient (+ recipient-current-balance transfer-amount))
      (map-set customer-account-metadata tx-sender (merge sender-metadata { total-transfers-sent: (+ (get total-transfers-sent sender-metadata) transfer-amount), last-activity-block: block-height }))
      (map-set customer-account-metadata recipient (merge recipient-metadata { total-transfers-received: (+ (get total-transfers-received recipient-metadata) transfer-amount), last-activity-block: block-height }))
      (var-set total-platform-transfers (+ (var-get total-platform-transfers) transfer-amount))
      (record-banking-transaction tx-sender "funds-sent" transfer-amount u0 (some recipient))
      (record-banking-transaction recipient "funds-received" transfer-amount u0 (some tx-sender))
      (ok transfer-amount))))

;; ADMINISTRATIVE CONTROLS
(define-public (update-banking-system-status (system-active bool))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (var-set banking-system-active system-active)
    (record-banking-transaction contract-administrator "system-status-updated" (if system-active u1 u0) u0 none)
    (ok system-active)))

(define-public (update-maintenance-mode (maintenance-active bool))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (var-set maintenance-mode-active maintenance-active)
    (record-banking-transaction contract-administrator "maintenance-mode-updated" (if maintenance-active u1 u0) u0 none)
    (ok maintenance-active)))

(define-public (update-withdrawal-processing-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= new-fee maximum-transaction-fee-threshold) ERR-TRANSACTION-FEE-TOO-HIGH)
    (var-set current-withdrawal-fee new-fee)
    (record-banking-transaction contract-administrator "withdrawal-fee-updated" new-fee u0 none)
    (ok new-fee)))

(define-public (update-daily-withdrawal-limit (new-limit uint))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (>= new-limit minimum-daily-limit-threshold) ERR-LIMIT-BELOW-MINIMUM-THRESHOLD)
    (asserts! (<= new-limit maximum-daily-limit-threshold) ERR-LIMIT-EXCEEDS-MAXIMUM-THRESHOLD)
    (var-set current-daily-withdrawal-limit new-limit)
    (record-banking-transaction contract-administrator "daily-limit-updated" new-limit u0 none)
    (ok new-limit)))

(define-public (administrator-unlock-customer-account (locked-customer principal))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (verify-customer-registration locked-customer) ERR-CUSTOMER-ACCOUNT-NOT-EXISTS)
    (let ((current-security (unwrap-panic (map-get? customer-security-settings locked-customer))))
      (map-set customer-security-settings locked-customer (merge current-security { account-locked: false, failed-unlock-attempts: u0, security-code-hash: empty-hash-placeholder, last-login-block: block-height })))
    (if (check-account-lock-status locked-customer)
        (begin
          (var-set total-locked-accounts (- (var-get total-locked-accounts) u1))
          (var-set total-active-accounts (+ (var-get total-active-accounts) u1)))
        true)
    (record-banking-transaction locked-customer "admin-emergency-unlock" u0 u0 none)
    (ok true)))

(define-public (update-max-unlock-attempt-limit (new-attempt-limit uint))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (and (>= new-attempt-limit min-security-attempts) (<= new-attempt-limit max-security-attempts)) ERR-SECURITY-ATTEMPT-LIMIT-OUT-OF-BOUNDS)
    (var-set max-unlock-attempts-allowed new-attempt-limit)
    (record-banking-transaction contract-administrator "unlock-limit-updated" new-attempt-limit u0 none)
    (ok new-attempt-limit)))

(define-public (emergency-system-fund-recovery (recovery-amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> recovery-amount u0) ERR-INVALID-TRANSACTION-AMOUNT)
    (asserts! (<= recovery-amount (stx-get-balance (as-contract tx-sender))) ERR-INSUFFICIENT-FUNDS)
    (try! (as-contract (stx-transfer? recovery-amount tx-sender contract-administrator)))
    (record-banking-transaction contract-administrator "emergency-fund-recovery" recovery-amount u0 none)
    (ok recovery-amount)))

(define-public (administrator-freeze-customer-account (target-customer principal) (freeze-status bool))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (verify-customer-registration target-customer) ERR-CUSTOMER-ACCOUNT-NOT-EXISTS)
    (let ((current-metadata (unwrap-panic (map-get? customer-account-metadata target-customer))))
      (map-set customer-account-metadata target-customer (merge current-metadata { account-frozen: freeze-status })))
    (record-banking-transaction target-customer (if freeze-status "account-frozen" "account-unfrozen") u0 u0 none)
    (ok freeze-status)))

(define-public (update-minimum-account-balance (new-minimum uint))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= new-minimum (* u100 micro-stx-conversion-rate)) ERR-LIMIT-EXCEEDS-MAXIMUM-THRESHOLD)
    (var-set minimum-account-balance new-minimum)
    (record-banking-transaction contract-administrator "minimum-balance-updated" new-minimum u0 none)
    (ok new-minimum)))

(define-public (emergency-pause-system (pause-enabled bool))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (var-set emergency-pause-enabled pause-enabled)
    (record-banking-transaction contract-administrator "emergency-pause-toggled" (if pause-enabled u1 u0) u0 none)
    (ok pause-enabled)))