;; TextShare Token Contract
;; Manages the token economy for the TextShare educational resource sharing platform
;; Handles token distribution, rewards, payments, and economic incentives

;; Define TextShare Token (TST)
(define-fungible-token textshare-token)

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-INSUFFICIENT-BALANCE (err u402))
(define-constant ERR-INVALID-AMOUNT (err u400))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-ALREADY-CLAIMED (err u409))
(define-constant ERR-TRANSFER-FAILED (err u500))

;; Token Economics Constants
(define-constant REGISTRATION-REWARD u100) ;; Tokens for registering a textbook
(define-constant SHARING-REWARD u50) ;; Base reward for sharing
(define-constant RATING-BONUS u10) ;; Bonus per rating point above 3
(define-constant INITIAL-USER-TOKENS u1000) ;; Starting tokens for new users
(define-constant MIN-SHARE-PRICE u10) ;; Minimum price for sharing access
(define-constant MAX-SHARE-PRICE u500) ;; Maximum price for sharing access

;; Data Variables
(define-data-var total-supply uint u0)
(define-data-var total-users uint u0)
(define-data-var platform-treasury uint u0)
(define-data-var reward-pool uint u0)

;; Data Maps
;; User balances and activity tracking
(define-map user-balances
  principal
  {
    balance: uint,
    total-earned: uint,
    total-spent: uint,
    last-activity: uint,
    registration-reward-claimed: bool
  }
)

;; Transaction history
(define-map transactions
  uint ;; transaction-id
  {
    from: principal,
    to: principal,
    amount: uint,
    transaction-type: (string-ascii 20),
    textbook-id: (optional uint),
    timestamp: uint,
    block-height: uint
  }
)

;; Reward claims tracking
(define-map reward-claims
  { user: principal, textbook-id: uint, claim-type: (string-ascii 20) }
  {
    claimed-at: uint,
    amount: uint
  }
)

;; Staking for reputation enhancement
(define-map user-stakes
  principal
  {
    staked-amount: uint,
    stake-timestamp: uint,
    rewards-earned: uint
  }
)

;; Transaction counter
(define-data-var next-transaction-id uint u1)

;; Private Functions

;; Validate amount is positive
(define-private (is-valid-amount (amount uint))
  (> amount u0)
)

;; Initialize user account if first time
(define-private (initialize-user-account (user principal))
  (if (is-none (map-get? user-balances user))
    (begin
      ;; Create new user account with initial tokens
      (map-set user-balances user {
        balance: INITIAL-USER-TOKENS,
        total-earned: INITIAL-USER-TOKENS,
        total-spent: u0,
        last-activity: burn-block-height,
        registration-reward-claimed: false
      })
      ;; Update total supply and users
      (var-set total-supply (+ (var-get total-supply) INITIAL-USER-TOKENS))
      (var-set total-users (+ (var-get total-users) u1))
      ;; Mint initial tokens
      (unwrap-panic (ft-mint? textshare-token INITIAL-USER-TOKENS user))
      true
    )
    false
  )
)

;; Record transaction in history
(define-private (record-transaction 
  (from principal) 
  (to principal) 
  (amount uint) 
  (tx-type (string-ascii 20)) 
  (textbook-id (optional uint))
)
  (let ((tx-id (var-get next-transaction-id)))
    (map-set transactions tx-id {
      from: from,
      to: to,
      amount: amount,
      transaction-type: tx-type,
      textbook-id: textbook-id,
      timestamp: burn-block-height,
      block-height: burn-block-height
    })
    (var-set next-transaction-id (+ tx-id u1))
    tx-id
  )
)

;; Update user balance after transaction
(define-private (update-user-balance (user principal) (amount-delta int) (earned uint) (spent uint))
  (let ((user-data (unwrap-panic (map-get? user-balances user))))
    (map-set user-balances user {
      balance: (if (< amount-delta 0) 
                 (- (get balance user-data) (to-uint (- 0 amount-delta)))
                 (+ (get balance user-data) (to-uint amount-delta))),
      total-earned: (+ (get total-earned user-data) earned),
      total-spent: (+ (get total-spent user-data) spent),
      last-activity: burn-block-height,
      registration-reward-claimed: (get registration-reward-claimed user-data)
    })
    true
  )
)

;; Public Functions

;; Initialize user account (called automatically on first interaction)
(define-public (initialize-account)
  (ok (initialize-user-account tx-sender))
)

;; Claim registration reward for adding a textbook
(define-public (claim-registration-reward (textbook-id uint))
  (let (
    (user tx-sender)
    (claim-key { user: user, textbook-id: textbook-id, claim-type: "registration" })
  )
    ;; Initialize user if needed
    (initialize-user-account user)
    
    ;; Check if already claimed
    (asserts! (is-none (map-get? reward-claims claim-key)) ERR-ALREADY-CLAIMED)
    
    ;; Mint reward tokens
    (try! (ft-mint? textshare-token REGISTRATION-REWARD user))
    
    ;; Record claim
    (map-set reward-claims claim-key {
      claimed-at: burn-block-height,
      amount: REGISTRATION-REWARD
    })
    
    ;; Update user balance
    (update-user-balance user (to-int REGISTRATION-REWARD) REGISTRATION-REWARD u0)
    
    ;; Update totals
    (var-set total-supply (+ (var-get total-supply) REGISTRATION-REWARD))
    
    ;; Record transaction
    (record-transaction CONTRACT-OWNER user REGISTRATION-REWARD "reward" (some textbook-id))
    
    (ok REGISTRATION-REWARD)
  )
)

;; Claim sharing reward with rating bonus
(define-public (claim-sharing-reward (textbook-id uint) (rating uint))
  (let (
    (user tx-sender)
    (claim-key { user: user, textbook-id: textbook-id, claim-type: "sharing" })
    (bonus (if (> rating u3) (* (- rating u3) RATING-BONUS) u0))
    (total-reward (+ SHARING-REWARD bonus))
  )
    ;; Initialize user if needed
    (initialize-user-account user)
    
    ;; Check if already claimed
    (asserts! (is-none (map-get? reward-claims claim-key)) ERR-ALREADY-CLAIMED)
    ;; Validate rating
    (asserts! (and (>= rating u1) (<= rating u5)) ERR-INVALID-AMOUNT)
    
    ;; Mint reward tokens
    (try! (ft-mint? textshare-token total-reward user))
    
    ;; Record claim
    (map-set reward-claims claim-key {
      claimed-at: burn-block-height,
      amount: total-reward
    })
    
    ;; Update user balance
    (update-user-balance user (to-int total-reward) total-reward u0)
    
    ;; Update totals
    (var-set total-supply (+ (var-get total-supply) total-reward))
    
    ;; Record transaction
    (record-transaction CONTRACT-OWNER user total-reward "sharing-reward" (some textbook-id))
    
    (ok total-reward)
  )
)

;; Process payment for accessing a textbook
(define-public (process-share-payment (textbook-owner principal) (amount uint) (textbook-id uint))
  (let ((payer tx-sender))
    ;; Initialize accounts if needed
    (initialize-user-account payer)
    (initialize-user-account textbook-owner)
    
    ;; Validate amount
    (asserts! (is-valid-amount amount) ERR-INVALID-AMOUNT)
    (asserts! (and (>= amount MIN-SHARE-PRICE) (<= amount MAX-SHARE-PRICE)) ERR-INVALID-AMOUNT)
    ;; Check sufficient balance
    (asserts! (>= (get-user-balance payer) amount) ERR-INSUFFICIENT-BALANCE)
    
    ;; Transfer tokens from payer to textbook owner
    (try! (ft-transfer? textshare-token amount payer textbook-owner))
    
    ;; Update balances
    (update-user-balance payer (- 0 (to-int amount)) u0 amount)
    (update-user-balance textbook-owner (to-int amount) amount u0)
    
    ;; Record transaction
    (record-transaction payer textbook-owner amount "payment" (some textbook-id))
    
    (ok true)
  )
)

;; Transfer tokens between users
(define-public (transfer-tokens (recipient principal) (amount uint) (memo (optional (buff 34))))
  (let ((sender tx-sender))
    ;; Initialize accounts if needed
    (initialize-user-account sender)
    (initialize-user-account recipient)
    
    ;; Validate amount
    (asserts! (is-valid-amount amount) ERR-INVALID-AMOUNT)
    ;; Check sufficient balance
    (asserts! (>= (get-user-balance sender) amount) ERR-INSUFFICIENT-BALANCE)
    
    ;; Transfer tokens
    (try! (ft-transfer? textshare-token amount sender recipient))
    
    ;; Update balances
    (update-user-balance sender (- 0 (to-int amount)) u0 amount)
    (update-user-balance recipient (to-int amount) amount u0)
    
    ;; Record transaction
    (record-transaction sender recipient amount "transfer" none)
    
    (ok true)
  )
)

;; Stake tokens for reputation enhancement
(define-public (stake-tokens (amount uint))
  (let ((user tx-sender))
    ;; Initialize user if needed
    (initialize-user-account user)
    
    ;; Validate amount
    (asserts! (is-valid-amount amount) ERR-INVALID-AMOUNT)
    ;; Check sufficient balance
    (asserts! (>= (get-user-balance user) amount) ERR-INSUFFICIENT-BALANCE)
    
    ;; Update or create stake
    (if (is-some (map-get? user-stakes user))
      (let ((existing-stake (unwrap-panic (map-get? user-stakes user))))
        (map-set user-stakes user {
          staked-amount: (+ (get staked-amount existing-stake) amount),
          stake-timestamp: burn-block-height,
          rewards-earned: (get rewards-earned existing-stake)
        })
      )
      (map-set user-stakes user {
        staked-amount: amount,
        stake-timestamp: burn-block-height,
        rewards-earned: u0
      })
    )
    
    ;; Burn tokens from circulation (staked tokens are locked)
    (try! (ft-burn? textshare-token amount user))
    
    ;; Update user balance
    (update-user-balance user (- 0 (to-int amount)) u0 amount)
    
    ;; Record transaction
    (record-transaction user CONTRACT-OWNER amount "stake" none)
    
    (ok true)
  )
)

;; Unstake tokens (with potential rewards)
(define-public (unstake-tokens (amount uint))
  (let (
    (user tx-sender)
    (stake-info (unwrap! (map-get? user-stakes user) ERR-NOT-FOUND))
  )
    ;; Validate amount
    (asserts! (<= amount (get staked-amount stake-info)) ERR-INSUFFICIENT-BALANCE)
    
    ;; Calculate rewards based on stake duration
    (let (
      (stake-duration (- burn-block-height (get stake-timestamp stake-info)))
      (reward-amount (/ (* amount stake-duration) u1000)) ;; Simple reward calculation
    )
      ;; Update stake record
      (if (is-eq amount (get staked-amount stake-info))
        (map-delete user-stakes user)
        (map-set user-stakes user {
          staked-amount: (- (get staked-amount stake-info) amount),
          stake-timestamp: (get stake-timestamp stake-info),
          rewards-earned: (+ (get rewards-earned stake-info) reward-amount)
        })
      )
      
      ;; Mint back staked tokens plus rewards
      (try! (ft-mint? textshare-token (+ amount reward-amount) user))
      
      ;; Update balance
      (update-user-balance user (to-int (+ amount reward-amount)) (+ amount reward-amount) u0)
      
      ;; Record transaction
      (record-transaction CONTRACT-OWNER user (+ amount reward-amount) "unstake" none)
      
      (ok (+ amount reward-amount))
    )
  )
)

;; Read-only functions

;; Get user's token balance
(define-read-only (get-user-balance (user principal))
  (default-to u0 (get balance (map-get? user-balances user)))
)

;; Get user's complete balance information
(define-read-only (get-user-info (user principal))
  (default-to {
    balance: u0,
    total-earned: u0,
    total-spent: u0,
    last-activity: u0,
    registration-reward-claimed: false
  } (map-get? user-balances user))
)

;; Get user's stake information
(define-read-only (get-user-stake (user principal))
  (map-get? user-stakes user)
)

;; Get transaction details
(define-read-only (get-transaction (tx-id uint))
  (map-get? transactions tx-id)
)

;; Get reward claim status
(define-read-only (get-reward-claim (user principal) (textbook-id uint) (claim-type (string-ascii 20)))
  (map-get? reward-claims { user: user, textbook-id: textbook-id, claim-type: claim-type })
)

;; Get platform token statistics
(define-read-only (get-token-stats)
  {
    total-supply: (var-get total-supply),
    total-users: (var-get total-users),
    platform-treasury: (var-get platform-treasury),
    reward-pool: (var-get reward-pool),
    next-transaction-id: (var-get next-transaction-id)
  }
)

;; Get token name
(define-read-only (get-name)
  (ok "TextShare Token")
)

;; Get token symbol
(define-read-only (get-symbol)
  (ok "TST")
)

;; Get token decimals
(define-read-only (get-decimals)
  (ok u0)
)

;; Get total supply
(define-read-only (get-total-supply)
  (ok (ft-get-supply textshare-token))
)

;; Get token balance for a user (standard SIP-010 function)
(define-read-only (get-balance (user principal))
  (ok (ft-get-balance textshare-token user))
)

