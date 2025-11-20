;; Decentralized Content Quality Assessment Platform
;; A community-driven platform for collaborative content evaluation featuring weighted voting mechanisms,
;; dynamic reputation scoring, curator governance, and automated reward distribution based on content quality metrics

;; Error definitions
(define-constant ERR-UNAUTHORIZED-ACCESS (err u401))
(define-constant ERR-RESOURCE-NOT-FOUND (err u404))
(define-constant ERR-DUPLICATE-VOTE-ATTEMPT (err u409))
(define-constant ERR-INSUFFICIENT-FUNDS (err u402))
(define-constant ERR-INVALID-PARAMETER (err u400))
(define-constant ERR-RESOURCE-ALREADY-EXISTS (err u410))
(define-constant ERR-CURATOR-REQUIREMENTS-NOT-MET (err u403))
(define-constant ERR-EVALUATION-WINDOW-CLOSED (err u411))
(define-constant ERR-SUBMISSION-NOT-ACTIVE (err u412))
(define-constant ERR-MALFORMED-INPUT (err u413))
(define-constant ERR-EMPTY-STRING-PROVIDED (err u414))
(define-constant ERR-UNRECOGNIZED-CATEGORY (err u415))

;; Platform configuration parameters
(define-constant contract-administrator tx-sender)
(define-constant evaluation-window-blocks u144)
(define-constant minimum-curator-reputation-threshold u10)
(define-constant submission-fee-microstx u1000000)
(define-constant curator-reward-share u20)
(define-constant author-reward-share u60)
(define-constant voter-reward-share u20)
(define-constant maximum-category-weight-value u1000)
(define-constant maximum-reputation-score u10000)

;; Submission state identifiers
(define-constant state-under-evaluation u0)
(define-constant state-community-approved u1)
(define-constant state-community-rejected u2)
(define-constant state-flagged-inappropriate u3)

;; Platform state variables
(define-data-var submission-identifier-counter uint u0)
(define-data-var accumulated-reward-treasury uint u0)
(define-data-var platform-fee-basis-points uint u5)

;; Primary data storage structures
(define-map content-submissions 
    uint 
    {
        content-creator: principal,
        submission-title: (string-ascii 100),
        submission-description: (string-ascii 500),
        distributed-content-hash: (string-ascii 64),
        content-category: (string-ascii 50),
        submission-block-height: uint,
        evaluation-deadline-block: uint,
        current-state: uint,
        positive-vote-weight: uint,
        negative-vote-weight: uint,
        allocated-rewards: uint,
        assigned-curator: (optional principal)
    }
)

(define-map participant-reputation-scores principal uint)

(define-map evaluation-votes {submission-id: uint, voter-address: principal} {vote-direction: bool, vote-weight: uint, vote-block-height: uint})

(define-map curator-content-assignments principal (list 50 uint))

(define-map content-category-weighting (string-ascii 50) uint)

(define-map participant-token-balances principal uint)

(define-map submission-metadata-tags uint (list 10 (string-ascii 20)))

(define-map participant-feed-preferences principal {preferred-categories: (list 10 (string-ascii 50)), minimum-author-reputation: uint})

(define-data-var platform-approved-categories (list 20 (string-ascii 50)) 
    (list "technology" "science" "art" "entertainment" "news" "education" "health" "sports" "business" "politics"))

;; Category weight initialization
(map-set content-category-weighting "technology" u100)
(map-set content-category-weighting "science" u100)
(map-set content-category-weighting "art" u80)
(map-set content-category-weighting "entertainment" u60)
(map-set content-category-weighting "news" u90)
(map-set content-category-weighting "education" u100)
(map-set content-category-weighting "health" u95)
(map-set content-category-weighting "sports" u70)
(map-set content-category-weighting "business" u85)
(map-set content-category-weighting "politics" u75)

;; Input validation utilities
(define-private (validate-non-empty-string (input-string (string-ascii 500)))
    (> (len input-string) u0)
)

(define-private (validate-title-format (title-string (string-ascii 100)))
    (and 
        (> (len title-string) u0)
        (<= (len title-string) u100)
    )
)

(define-private (validate-description-format (description-string (string-ascii 500)))
    (and 
        (> (len description-string) u0)
        (<= (len description-string) u500)
    )
)

(define-private (validate-content-hash-format (hash-string (string-ascii 64)))
    (and 
        (> (len hash-string) u40)
        (<= (len hash-string) u64)
    )
)

(define-private (verify-category-exists (category-name (string-ascii 50)))
    (is-some (index-of (var-get platform-approved-categories) category-name))
)

(define-private (check-tag-invalid (tag-string (string-ascii 20)))
    (or 
        (is-eq (len tag-string) u0)
        (> (len tag-string) u20)
    )
)

(define-private (validate-tag-list (tag-collection (list 10 (string-ascii 20))))
    (and 
        (<= (len tag-collection) u10)
        (is-eq (len (filter check-tag-invalid tag-collection)) u0)
    )
)

(define-private (validate-amount-range (amount-value uint))
    (and 
        (> amount-value u0)
        (<= amount-value u1000000000000)
    )
)

(define-private (validate-weight-bounds (weight-value uint))
    (<= weight-value maximum-category-weight-value)
)

(define-private (validate-reputation-bounds (reputation-value uint))
    (<= reputation-value maximum-reputation-score)
)

(define-private (verify-submission-exists (submission-id uint))
    (and 
        (> submission-id u0)
        (<= submission-id (var-get submission-identifier-counter))
        (is-some (map-get? content-submissions submission-id))
    )
)

(define-private (check-category-invalid (category-name (string-ascii 50)))
    (not (verify-category-exists category-name))
)

(define-private (validate-category-list (category-collection (list 10 (string-ascii 50))))
    (and 
        (<= (len category-collection) u10)
        (is-eq (len (filter check-category-invalid category-collection)) u0)
    )
)

(define-private (get-blockchain-height) 
    stacks-block-height
)

;; Reputation and voting weight calculation
(define-private (compute-voter-influence (voter-address principal))
    (let ((reputation-score (default-to u1 (map-get? participant-reputation-scores voter-address))))
        (if (>= reputation-score u100)
            u10
            (if (>= reputation-score u50)
                u5
                (if (>= reputation-score u20)
                    u3
                    u1
                )
            )
        )
    )
)

(define-private (fetch-participant-reputation (participant-address principal))
    (default-to u0 (map-get? participant-reputation-scores participant-address))
)

(define-private (adjust-participant-reputation (participant-address principal) (reputation-delta int))
    (let ((current-reputation (fetch-participant-reputation participant-address)))
        (if (< reputation-delta 0)
            (if (>= current-reputation (to-uint (- reputation-delta)))
                (map-set participant-reputation-scores participant-address (- current-reputation (to-uint (- reputation-delta))))
                (map-set participant-reputation-scores participant-address u0)
            )
            (let ((updated-reputation (+ current-reputation (to-uint reputation-delta))))
                (map-set participant-reputation-scores participant-address (if (> updated-reputation maximum-reputation-score) maximum-reputation-score updated-reputation))
            )
        )
    )
)

(define-private (verify-curator-eligibility (curator-address principal))
    (>= (fetch-participant-reputation curator-address) minimum-curator-reputation-threshold)
)

(define-private (calculate-submission-quality-score (submission-id uint))
    (match (map-get? content-submissions submission-id)
        submission-record 
        (let ((category-multiplier (default-to u50 (map-get? content-category-weighting (get content-category submission-record))))
              (positive-votes (get positive-vote-weight submission-record))
              (negative-votes (get negative-vote-weight submission-record))
              (net-vote-count (if (> positive-votes negative-votes) (- positive-votes negative-votes) u0)))
            (* net-vote-count category-multiplier)
        )
        u0
    )
)

(define-private (credit-participant-balance (participant-address principal) (credit-amount uint))
    (let ((existing-balance (default-to u0 (map-get? participant-token-balances participant-address))))
        (map-set participant-token-balances participant-address (+ existing-balance credit-amount))
        true
    )
)

(define-private (allocate-submission-rewards (submission-id uint))
    (match (map-get? content-submissions submission-id)
        submission-record
        (let ((quality-score (calculate-submission-quality-score submission-id))
              (base-reward-amount (* quality-score u1000)))
            (map-set content-submissions submission-id (merge submission-record {allocated-rewards: base-reward-amount}))
            (let ((creator-share (/ (* base-reward-amount author-reward-share) u100))
                  (curator-share (/ (* base-reward-amount curator-reward-share) u100))
                  (voter-pool-share (/ (* base-reward-amount voter-reward-share) u100)))
                (credit-participant-balance (get content-creator submission-record) creator-share)
                (match (get assigned-curator submission-record)
                    curator-address (credit-participant-balance curator-address curator-share)
                    true
                )
                (adjust-participant-reputation (get content-creator submission-record) 10)
                (match (get assigned-curator submission-record)
                    curator-address (adjust-participant-reputation curator-address 5)
                    true
                )
                true
            )
        )
        false
    )
)

;; Public interface functions
(define-public (create-content-submission 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (content-hash (string-ascii 64))
    (category (string-ascii 50))
    (tags (list 10 (string-ascii 20))))
    (begin
        (asserts! (validate-title-format title) ERR-EMPTY-STRING-PROVIDED)
        (asserts! (validate-description-format description) ERR-EMPTY-STRING-PROVIDED)
        (asserts! (validate-content-hash-format content-hash) ERR-MALFORMED-INPUT)
        (asserts! (verify-category-exists category) ERR-UNRECOGNIZED-CATEGORY)
        (asserts! (validate-tag-list tags) ERR-MALFORMED-INPUT)
        (let ((new-submission-id (+ (var-get submission-identifier-counter) u1))
              (current-block-height (get-blockchain-height)))
            (try! (stx-transfer? submission-fee-microstx tx-sender (as-contract tx-sender)))
            (map-set content-submissions new-submission-id {
                content-creator: tx-sender,
                submission-title: title,
                submission-description: description,
                distributed-content-hash: content-hash,
                content-category: category,
                submission-block-height: current-block-height,
                evaluation-deadline-block: (+ current-block-height evaluation-window-blocks),
                current-state: state-under-evaluation,
                positive-vote-weight: u0,
                negative-vote-weight: u0,
                allocated-rewards: u0,
                assigned-curator: none
            })
            (map-set submission-metadata-tags new-submission-id tags)
            (var-set submission-identifier-counter new-submission-id)
            (var-set accumulated-reward-treasury (+ (var-get accumulated-reward-treasury) submission-fee-microstx))
            (adjust-participant-reputation tx-sender 1)
            (ok new-submission-id)
        )
    )
)

(define-public (designate-submission-curator (submission-id uint) (curator-address principal))
    (begin
        (asserts! (verify-submission-exists submission-id) ERR-RESOURCE-NOT-FOUND)
        (let ((submission-record (unwrap! (map-get? content-submissions submission-id) ERR-RESOURCE-NOT-FOUND))
              (curator-workload (default-to (list) (map-get? curator-content-assignments curator-address))))
            (asserts! (or (is-eq tx-sender contract-administrator) (verify-curator-eligibility tx-sender)) ERR-UNAUTHORIZED-ACCESS)
            (asserts! (verify-curator-eligibility curator-address) ERR-CURATOR-REQUIREMENTS-NOT-MET)
            (asserts! (is-eq (get current-state submission-record) state-under-evaluation) ERR-SUBMISSION-NOT-ACTIVE)
            (map-set content-submissions submission-id (merge submission-record {assigned-curator: (some curator-address)}))
            (map-set curator-content-assignments curator-address (unwrap-panic (as-max-len? (append curator-workload submission-id) u50)))
            (ok true)
        )
    )
)

(define-public (cast-evaluation-vote (submission-id uint) (vote-positive bool))
    (begin
        (asserts! (verify-submission-exists submission-id) ERR-RESOURCE-NOT-FOUND)
        (let ((submission-record (unwrap! (map-get? content-submissions submission-id) ERR-RESOURCE-NOT-FOUND))
              (voting-power (compute-voter-influence tx-sender))
              (current-block-height (get-blockchain-height)))
            (asserts! (is-eq (get current-state submission-record) state-under-evaluation) ERR-SUBMISSION-NOT-ACTIVE)
            (asserts! (< current-block-height (get evaluation-deadline-block submission-record)) ERR-EVALUATION-WINDOW-CLOSED)
            (asserts! (is-none (map-get? evaluation-votes {submission-id: submission-id, voter-address: tx-sender})) ERR-DUPLICATE-VOTE-ATTEMPT)
            (map-set evaluation-votes {submission-id: submission-id, voter-address: tx-sender} {
                vote-direction: vote-positive,
                vote-weight: voting-power,
                vote-block-height: current-block-height
            })
            (if vote-positive
                (map-set content-submissions submission-id (merge submission-record {positive-vote-weight: (+ (get positive-vote-weight submission-record) voting-power)}))
                (map-set content-submissions submission-id (merge submission-record {negative-vote-weight: (+ (get negative-vote-weight submission-record) voting-power)}))
            )
            (adjust-participant-reputation tx-sender 1)
            (ok true)
        )
    )
)

(define-public (conclude-submission-evaluation (submission-id uint))
    (begin
        (asserts! (verify-submission-exists submission-id) ERR-RESOURCE-NOT-FOUND)
        (let ((submission-record (unwrap! (map-get? content-submissions submission-id) ERR-RESOURCE-NOT-FOUND))
              (current-block-height (get-blockchain-height)))
            (asserts! (>= current-block-height (get evaluation-deadline-block submission-record)) ERR-EVALUATION-WINDOW-CLOSED)
            (asserts! (is-eq (get current-state submission-record) state-under-evaluation) ERR-SUBMISSION-NOT-ACTIVE)
            (let ((positive-votes (get positive-vote-weight submission-record))
                  (negative-votes (get negative-vote-weight submission-record))
                  (final-state (if (> positive-votes negative-votes) state-community-approved state-community-rejected)))
                (map-set content-submissions submission-id (merge submission-record {current-state: final-state}))
                (if (is-eq final-state state-community-approved)
                    (allocate-submission-rewards submission-id)
                    true
                )
                (ok true)
            )
        )
    )
)

(define-public (report-inappropriate-content (submission-id uint) (violation-reason (string-ascii 200)))
    (begin
        (asserts! (verify-submission-exists submission-id) ERR-RESOURCE-NOT-FOUND)
        (asserts! (validate-non-empty-string violation-reason) ERR-EMPTY-STRING-PROVIDED)
        (let ((submission-record (unwrap! (map-get? content-submissions submission-id) ERR-RESOURCE-NOT-FOUND)))
            (asserts! (or (is-eq tx-sender contract-administrator) (verify-curator-eligibility tx-sender)) ERR-UNAUTHORIZED-ACCESS)
            (map-set content-submissions submission-id (merge submission-record {current-state: state-flagged-inappropriate}))
            (adjust-participant-reputation (get content-creator submission-record) -5)
            (ok true)
        )
    )
)

(define-public (configure-feed-preferences 
    (categories (list 10 (string-ascii 50)))
    (min-reputation uint))
    (begin
        (asserts! (validate-category-list categories) ERR-UNRECOGNIZED-CATEGORY)
        (asserts! (validate-reputation-bounds min-reputation) ERR-INVALID-PARAMETER)
        (map-set participant-feed-preferences tx-sender {
            preferred-categories: categories,
            minimum-author-reputation: min-reputation
        })
        (ok true)
    )
)

(define-public (withdraw-earned-tokens (withdrawal-amount uint))
    (begin
        (asserts! (validate-amount-range withdrawal-amount) ERR-INVALID-PARAMETER)
        (let ((available-balance (default-to u0 (map-get? participant-token-balances tx-sender))))
            (asserts! (>= available-balance withdrawal-amount) ERR-INSUFFICIENT-FUNDS)
            (map-set participant-token-balances tx-sender (- available-balance withdrawal-amount))
            (as-contract (stx-transfer? withdrawal-amount tx-sender tx-sender))
        )
    )
)

(define-public (modify-category-weighting (category (string-ascii 50)) (weight uint))
    (begin
        (asserts! (verify-category-exists category) ERR-UNRECOGNIZED-CATEGORY)
        (asserts! (validate-weight-bounds weight) ERR-INVALID-PARAMETER)
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (map-set content-category-weighting category weight)
        (ok true)
    )
)

(define-public (adjust-platform-fee-rate (new-fee-percentage uint))
    (begin
        (asserts! (<= new-fee-percentage u50) ERR-INVALID-PARAMETER)
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (var-set platform-fee-basis-points new-fee-percentage)
        (ok true)
    )
)

(define-public (register-new-category (category (string-ascii 50)))
    (begin
        (asserts! (> (len category) u0) ERR-EMPTY-STRING-PROVIDED)
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (let ((existing-categories (var-get platform-approved-categories)))
            (asserts! (is-none (index-of existing-categories category)) ERR-RESOURCE-ALREADY-EXISTS)
            (var-set platform-approved-categories (unwrap-panic (as-max-len? (append existing-categories category) u20)))
            (map-set content-category-weighting category u50)
            (ok true)
        )
    )
)

;; Read-only query functions
(define-read-only (fetch-submission-details (submission-id uint))
    (map-get? content-submissions submission-id)
)

(define-read-only (query-participant-reputation (participant-address principal))
    (fetch-participant-reputation participant-address)
)

(define-read-only (query-token-balance (participant-address principal))
    (default-to u0 (map-get? participant-token-balances participant-address))
)

(define-read-only (fetch-vote-record (submission-id uint) (voter-address principal))
    (map-get? evaluation-votes {submission-id: submission-id, voter-address: voter-address})
)

(define-read-only (fetch-submission-tags (submission-id uint))
    (default-to (list) (map-get? submission-metadata-tags submission-id))
)

(define-read-only (query-category-weight (category (string-ascii 50)))
    (default-to u50 (map-get? content-category-weighting category))
)

(define-read-only (fetch-feed-preferences (participant-address principal))
    (map-get? participant-feed-preferences participant-address)
)

(define-read-only (query-curator-assignments (curator-address principal))
    (default-to (list) (map-get? curator-content-assignments curator-address))
)

(define-read-only (calculate-content-quality-score (submission-id uint))
    (calculate-submission-quality-score submission-id)
)

(define-read-only (get-latest-submission-id)
    (var-get submission-identifier-counter)
)

(define-read-only (get-total-reward-pool)
    (var-get accumulated-reward-treasury)
)

(define-read-only (get-approved-category-list)
    (var-get platform-approved-categories)
)

(define-read-only (verify-voting-eligibility (submission-id uint) (participant-address principal))
    (let ((submission-record (map-get? content-submissions submission-id))
          (participant-reputation (fetch-participant-reputation participant-address))
          (current-block-height (get-blockchain-height)))
        (match submission-record
            submission-data
            (and 
                (>= participant-reputation u1)
                (is-eq (get current-state submission-data) state-under-evaluation)
                (< current-block-height (get evaluation-deadline-block submission-data))
                (is-none (map-get? evaluation-votes {submission-id: submission-id, voter-address: participant-address}))
            )
            false
        )
    )
)

(define-read-only (check-submission-state (submission-id uint) (state-value uint))
    (match (map-get? content-submissions submission-id)
        submission-record (is-eq (get current-state submission-record) state-value)
        false
    )
)