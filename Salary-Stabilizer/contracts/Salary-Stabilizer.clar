;; Salary Stabilizer Contract
;; Allows employees to hedge STX-denominated salaries against volatility

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-balance (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-hedge-expired (err u106))
(define-constant err-hedge-not-ready (err u107))

;; Data Variables
(define-data-var stx-usd-price uint u100000) ;; Price in cents (e.g., $1.00 = 100000)
(define-data-var hedge-counter uint u0)

;; Data Maps
(define-map companies
  principal
  {
    name: (string-ascii 50),
    active: bool,
    total-hedged: uint
  }
)

(define-map employees
  principal
  {
    company: principal,
    salary-usd: uint, ;; Monthly salary in cents
    active: bool
  }
)

(define-map hedges
  uint
  {
    employee: principal,
    stx-locked: uint,
    usd-value: uint,
    lock-price: uint,
    created-at: uint,
    expires-at: uint,
    settled: bool
  }
)

(define-map company-deposits
  principal
  uint
)

;; Read-only functions
(define-read-only (get-stx-price)
  (ok (var-get stx-usd-price))
)

(define-read-only (get-company (company principal))
  (ok (map-get? companies company))
)

(define-read-only (get-employee (employee principal))
  (ok (map-get? employees employee))
)

(define-read-only (get-hedge (hedge-id uint))
  (ok (map-get? hedges hedge-id))
)

(define-read-only (get-company-balance (company principal))
  (ok (default-to u0 (map-get? company-deposits company)))
)

(define-read-only (calculate-stx-amount (usd-amount uint))
  (let
    (
      (price (var-get stx-usd-price))
    )
    (ok (/ (* usd-amount u1000000) price))
  )
)

(define-read-only (calculate-usd-value (stx-amount uint))
  (let
    (
      (price (var-get stx-usd-price))
    )
    (ok (/ (* stx-amount price) u1000000))
  )
)

;; Public functions

;; Owner functions
(define-public (update-stx-price (new-price uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-price u0) err-invalid-amount)
    (var-set stx-usd-price new-price)
    (ok true)
  )
)

;; Company functions
(define-public (register-company (name (string-ascii 50)))
  (let
    (
      (company tx-sender)
    )
    (asserts! (is-none (map-get? companies company)) err-already-exists)
    (map-set companies company {
      name: name,
      active: true,
      total-hedged: u0
    })
    (ok true)
  )
)

(define-public (deposit-funds (amount uint))
  (let
    (
      (company tx-sender)
      (current-balance (default-to u0 (map-get? company-deposits company)))
    )
    (asserts! (is-some (map-get? companies company)) err-not-found)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set company-deposits company (+ current-balance amount))
    (ok true)
  )
)

(define-public (register-employee (employee principal) (salary-usd uint))
  (let
    (
      (company tx-sender)
    )
    (asserts! (is-some (map-get? companies company)) err-not-found)
    (asserts! (> salary-usd u0) err-invalid-amount)
    (map-set employees employee {
      company: company,
      salary-usd: salary-usd,
      active: true
    })
    (ok true)
  )
)

;; Employee functions
(define-public (create-hedge (usd-value uint) (duration uint))
  (let
    (
      (employee tx-sender)
      (employee-data (unwrap! (map-get? employees employee) err-not-found))
      (company (get company employee-data))
      (current-price (var-get stx-usd-price))
      (stx-amount (unwrap! (calculate-stx-amount usd-value) err-invalid-amount))
      (company-balance (default-to u0 (map-get? company-deposits company)))
      (hedge-id (+ (var-get hedge-counter) u1))
      (current-block stacks-block-height)
    )
    (asserts! (get active employee-data) err-unauthorized)
    (asserts! (> usd-value u0) err-invalid-amount)
    (asserts! (>= company-balance stx-amount) err-insufficient-balance)
    
    ;; Lock STX from company deposit
    (map-set company-deposits company (- company-balance stx-amount))
    
    ;; Create hedge
    (map-set hedges hedge-id {
      employee: employee,
      stx-locked: stx-amount,
      usd-value: usd-value,
      lock-price: current-price,
      created-at: current-block,
      expires-at: (+ current-block duration),
      settled: false
    })
    
    ;; Update counter
    (var-set hedge-counter hedge-id)
    
    ;; Update company stats
    (map-set companies company 
      (merge (unwrap! (map-get? companies company) err-not-found)
        {total-hedged: (+ (get total-hedged (unwrap! (map-get? companies company) err-not-found)) stx-amount)}
      )
    )
    
    (ok hedge-id)
  )
)

(define-public (settle-hedge (hedge-id uint))
  (let
    (
      (hedge-data (unwrap! (map-get? hedges hedge-id) err-not-found))
      (employee (get employee hedge-data))
      (employee-data (unwrap! (map-get? employees employee) err-not-found))
      (company (get company employee-data))
      (current-price (var-get stx-usd-price))
      (lock-price (get lock-price hedge-data))
      (stx-locked (get stx-locked hedge-data))
      (usd-value (get usd-value hedge-data))
    )
    (asserts! (is-eq tx-sender employee) err-unauthorized)
    (asserts! (not (get settled hedge-data)) err-already-exists)
    (asserts! (>= stacks-block-height (get expires-at hedge-data)) err-hedge-not-ready)
    
    ;; Calculate payout based on price movement
    (let
      (
        (current-stx-value (unwrap! (calculate-stx-amount usd-value) err-invalid-amount))
        (payout-amount (if (> current-price lock-price)
          ;; STX price increased, employee gets locked STX
          stx-locked
          ;; STX price decreased, employee gets more STX to maintain USD value
          (if (> current-stx-value stx-locked)
            current-stx-value
            stx-locked
          )
        ))
      )
      
      ;; Transfer payout to employee
      (try! (as-contract (stx-transfer? payout-amount tx-sender employee)))
      
      ;; Mark hedge as settled
      (map-set hedges hedge-id (merge hedge-data {settled: true}))
      
      (ok payout-amount)
    )
  )
)

(define-public (withdraw-company-funds (amount uint))
  (let
    (
      (company tx-sender)
      (balance (default-to u0 (map-get? company-deposits company)))
    )
    (asserts! (is-some (map-get? companies company)) err-not-found)
    (asserts! (>= balance amount) err-insufficient-balance)
    
    (map-set company-deposits company (- balance amount))
    (try! (as-contract (stx-transfer? amount tx-sender company)))
    (ok true)
  )
)

;; Initialize contract
(begin
  (var-set stx-usd-price u100000) ;; Initialize at $1.00
)