(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_AMOUNT (err u101))
(define-constant ERR_INSUFFICIENT_COLLATERAL (err u102))
(define-constant ERR_LOAN_NOT_FOUND (err u103))
(define-constant ERR_LOAN_ALREADY_EXISTS (err u104))
(define-constant ERR_UNDERCOLLATERALIZED (err u105))
(define-constant ERR_LOAN_NOT_DUE (err u106))
(define-constant ERR_INSUFFICIENT_BALANCE (err u107))
(define-constant ERR_VAULT_NOT_FOUND (err u108))

(define-constant COLLATERAL_RATIO u150)
(define-constant LIQUIDATION_THRESHOLD u120)
(define-constant INTEREST_RATE_PER_BLOCK u1)
(define-constant LOAN_TERM_BLOCKS u4320)

(define-fungible-token stable-token)

(define-data-var total-loans-issued uint u0)
(define-data-var total-collateral-locked uint u0)
(define-data-var protocol-treasury uint u0)

(define-map vaults
  principal
  {
    stx-collateral: uint,
    btc-collateral: uint,
    total-borrowed: uint,
    loan-active: bool
  }
)

(define-map loans
  principal
  {
    principal-amount: uint,
    remaining-principal: uint,
    interest-accrued: uint,
    start-block: uint,
    due-block: uint,
    collateral-amount: uint,
    collateral-type: (string-ascii 3),
    is-repaid: bool
  }
)

(define-map liquidation-queue
  uint
  {
    borrower: principal,
    collateral-amount: uint,
    debt-amount: uint,
    liquidation-block: uint
  }
)

(define-data-var liquidation-counter uint u0)

(define-private (calculate-required-collateral (loan-amount uint))
  (/ (* loan-amount COLLATERAL_RATIO) u100)
)

(define-private (calculate-interest (principal-amount uint) (blocks-elapsed uint))
  (/ (* (* principal-amount INTEREST_RATE_PER_BLOCK) blocks-elapsed) u10000)
)

(define-private (is-undercollateralized (collateral uint) (debt uint))
  (< (* collateral u100) (* debt LIQUIDATION_THRESHOLD))
)

(define-read-only (get-vault (user principal))
  (map-get? vaults user)
)

(define-read-only (get-loan (user principal))
  (map-get? loans user)
)

(define-read-only (get-collateral-ratio (user principal))
  (let
    (
      (loan-data (unwrap! (map-get? loans user) (err u0)))
      (vault-data (unwrap! (map-get? vaults user) (err u0)))
      (total-debt (+ (get principal-amount loan-data) (get interest-accrued loan-data)))
      (total-collateral (+ (get stx-collateral vault-data) (get btc-collateral vault-data)))
    )
    (ok (/ (* total-collateral u100) total-debt))
  )
)

(define-read-only (get-total-debt (user principal))
  (match (map-get? loans user)
    loan-data
      (let
        (
          (blocks-elapsed (- stacks-block-height (get start-block loan-data)))
          (interest (calculate-interest (get remaining-principal loan-data) blocks-elapsed))
        )
        (ok (+ (get remaining-principal loan-data) interest))
      )
    (err u0)
  )
)

(define-read-only (get-protocol-stats)
  {
    total-loans: (var-get total-loans-issued),
    total-collateral: (var-get total-collateral-locked),
    treasury: (var-get protocol-treasury)
  }
)

(define-public (deposit-stx-collateral (amount uint))
  (let
    (
      (current-vault (default-to 
        {stx-collateral: u0, btc-collateral: u0, total-borrowed: u0, loan-active: false}
        (map-get? vaults tx-sender)
      ))
    )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set vaults tx-sender
      (merge current-vault {stx-collateral: (+ (get stx-collateral current-vault) amount)})
    )
    (var-set total-collateral-locked (+ (var-get total-collateral-locked) amount))
    (ok amount)
  )
)

(define-public (borrow-stable (amount uint))
  (let
    (
      (vault-data (unwrap! (map-get? vaults tx-sender) ERR_VAULT_NOT_FOUND))
      (required-collateral (calculate-required-collateral amount))
      (total-collateral (+ (get stx-collateral vault-data) (get btc-collateral vault-data)))
    )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (not (get loan-active vault-data)) ERR_LOAN_ALREADY_EXISTS)
    (asserts! (>= total-collateral required-collateral) ERR_INSUFFICIENT_COLLATERAL)
    
    (try! (ft-mint? stable-token amount tx-sender))
    
    (map-set vaults tx-sender
      (merge vault-data {total-borrowed: amount, loan-active: true})
    )
    
    (map-set loans tx-sender
      {
        principal-amount: amount,
        remaining-principal: amount,
        interest-accrued: u0,
        start-block: stacks-block-height,
        due-block: (+ stacks-block-height LOAN_TERM_BLOCKS),
        collateral-amount: total-collateral,
        collateral-type: "STX",
        is-repaid: false
      }
    )
    
    (var-set total-loans-issued (+ (var-get total-loans-issued) amount))
    (ok amount)
  )
)

(define-public (repay-loan (amount uint))
  (let
    (
      (loan-data (unwrap! (map-get? loans tx-sender) ERR_LOAN_NOT_FOUND))
      (vault-data (unwrap! (map-get? vaults tx-sender) ERR_VAULT_NOT_FOUND))
      (blocks-elapsed (- stacks-block-height (get start-block loan-data)))
      (interest (calculate-interest (get remaining-principal loan-data) blocks-elapsed))
      (total-debt (+ (get remaining-principal loan-data) interest))
    )
    (asserts! (not (get is-repaid loan-data)) ERR_LOAN_NOT_FOUND)
    (asserts! (>= amount total-debt) ERR_INVALID_AMOUNT)
    
    (try! (ft-burn? stable-token total-debt tx-sender))
    
    (map-set loans tx-sender
      (merge loan-data {is-repaid: true, remaining-principal: u0, interest-accrued: interest})
    )
    
    (map-set vaults tx-sender
      (merge vault-data {total-borrowed: u0, loan-active: false})
    )
    
    (var-set protocol-treasury (+ (var-get protocol-treasury) interest))
    (ok total-debt)
  )
)

(define-public (partial-repay (amount uint))
  (let
    (
      (loan-data (unwrap! (map-get? loans tx-sender) ERR_LOAN_NOT_FOUND))
      (vault-data (unwrap! (map-get? vaults tx-sender) ERR_VAULT_NOT_FOUND))
      (blocks-elapsed (- stacks-block-height (get start-block loan-data)))
      (current-interest (calculate-interest (get remaining-principal loan-data) blocks-elapsed))
      (total-debt (+ (get remaining-principal loan-data) current-interest))
      (interest-payment (if (<= amount current-interest) amount current-interest))
      (principal-payment (if (> amount current-interest) (- amount current-interest) u0))
      (new-remaining (- (get remaining-principal loan-data) principal-payment))
      (total-interest-paid (+ (get interest-accrued loan-data) interest-payment))
    )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (not (get is-repaid loan-data)) ERR_LOAN_NOT_FOUND)
    (asserts! (<= amount total-debt) ERR_INVALID_AMOUNT)
    
    (try! (ft-burn? stable-token amount tx-sender))
    
    (if (is-eq new-remaining u0)
      (begin
        (map-set loans tx-sender
          (merge loan-data {is-repaid: true, remaining-principal: u0, interest-accrued: total-interest-paid})
        )
        (map-set vaults tx-sender
          (merge vault-data {total-borrowed: u0, loan-active: false})
        )
      )
      (map-set loans tx-sender
        (merge loan-data {remaining-principal: new-remaining, interest-accrued: total-interest-paid, start-block: stacks-block-height})
      )
    )
    
    (var-set protocol-treasury (+ (var-get protocol-treasury) interest-payment))
    (ok {principal-paid: principal-payment, interest-paid: interest-payment, remaining: new-remaining})
  )
)

(define-public (withdraw-collateral (amount uint))
  (let
    (
      (vault-data (unwrap! (map-get? vaults tx-sender) ERR_VAULT_NOT_FOUND))
      (stx-collateral (get stx-collateral vault-data))
    )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (not (get loan-active vault-data)) ERR_UNAUTHORIZED)
    (asserts! (>= stx-collateral amount) ERR_INSUFFICIENT_BALANCE)
    
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    
    (map-set vaults tx-sender
      (merge vault-data {stx-collateral: (- stx-collateral amount)})
    )
    
    (var-set total-collateral-locked (- (var-get total-collateral-locked) amount))
    (ok amount)
  )
)

(define-public (liquidate (borrower principal))
  (let
    (
      (loan-data (unwrap! (map-get? loans borrower) ERR_LOAN_NOT_FOUND))
      (vault-data (unwrap! (map-get? vaults borrower) ERR_VAULT_NOT_FOUND))
      (blocks-elapsed (- stacks-block-height (get start-block loan-data)))
      (interest (calculate-interest (get remaining-principal loan-data) blocks-elapsed))
      (total-debt (+ (get remaining-principal loan-data) interest))
      (total-collateral (+ (get stx-collateral vault-data) (get btc-collateral vault-data)))
    )
    (asserts! (not (get is-repaid loan-data)) ERR_LOAN_NOT_FOUND)
    (asserts! (is-undercollateralized total-collateral total-debt) ERR_UNDERCOLLATERALIZED)
    
    (try! (ft-burn? stable-token total-debt tx-sender))
    
    (try! (as-contract (stx-transfer? total-collateral (as-contract tx-sender) tx-sender)))
    
    (map-set loans borrower
      (merge loan-data {is-repaid: true, interest-accrued: interest})
    )
    
    (map-set vaults borrower
      {stx-collateral: u0, btc-collateral: u0, total-borrowed: u0, loan-active: false}
    )
    
    (let
      (
        (counter (var-get liquidation-counter))
      )
      (map-set liquidation-queue counter
        {
          borrower: borrower,
          collateral-amount: total-collateral,
          debt-amount: total-debt,
          liquidation-block: stacks-block-height
        }
      )
      (var-set liquidation-counter (+ counter u1))
    )
    
    (ok total-collateral)
  )
)

(define-public (emergency-withdraw)
  (let
    (
      (vault-data (unwrap! (map-get? vaults tx-sender) ERR_VAULT_NOT_FOUND))
    )
    (asserts! (not (get loan-active vault-data)) ERR_UNAUTHORIZED)
    (try! (withdraw-collateral (get stx-collateral vault-data)))
    (ok true)
  )
)
