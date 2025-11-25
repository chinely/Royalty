;; HarmonyRoyalty Collective Contract
;; Description: A decentralized music royalty pool where artists contribute earnings and vote on emergency funding requests

;; Contract constants
(define-constant COLLECTIVE_FOUNDER tx-sender)
(define-constant ERR_ACCESS_FORBIDDEN (err u1))
(define-constant ERR_CONTRIBUTION_NEEDED (err u2))
(define-constant ERR_REQUEST_REJECTED (err u3))
(define-constant ERR_ALREADY_PARTICIPATED (err u4))
(define-constant ERR_TIME_LIMIT_REACHED (err u5))
(define-constant ERR_CONSECUTIVE_ACTION (err u6))
(define-constant ERR_DATA_INVALID (err u7))
(define-constant ERR_BELOW_THRESHOLD (err u8))
(define-constant ERR_REQUEST_MISSING (err u9))

;; Manual Block Height Tracking
(define-data-var beat_counter uint u0)
(define-data-var last_updater principal tx-sender)

;; Beat Counter Increment Function
(define-public (tick_beat)
    (begin
        ;; Prevent same artist from double-ticking
        (asserts! 
            (not (is-eq (var-get last_updater) tx-sender)) 
            ERR_CONSECUTIVE_ACTION
        )

        ;; Increment beat
        (var-set beat_counter 
            (+ (var-get beat_counter) u1)
        )

        ;; Log updater
        (var-set last_updater tx-sender)

        (ok (var-get beat_counter))
    )
)

;; Storage for artist contributions
(define-map artist_collective 
    {artist: principal} 
    {
        royalty_share: uint,
        membership_valid: bool,
        onboarding_beat: uint
    }
)

;; Storage for emergency funding requests
(define-map funding_proposals
    {proposal_id: uint}
    {
        requesting_artist: principal,
        funding_amount: uint,
        votes_received: uint,
        votes_in_favor: uint,
        distribution_complete: bool,
        proposal_beat: uint,
        voting_closes: uint
    }
)

;; Track artist votes on proposals
(define-map participation_tracker
    {artist: principal, proposal_id: uint}
    {participated: bool}
)

;; Track collective treasury and next proposal ID
(define-data-var collective_vault uint u0)
(define-data-var proposal_counter uint u1)

;; Voting period constants
(define-constant VOTING_DURATION u144) ;; Approximately 24 hours 
(define-constant MEMBERSHIP_SPAN u1440) ;; Approximately 10 days
(define-constant MAX_FUNDING_REQUEST u1000000000) ;; Maximum funding amount

;; Validation helper functions
(define-read-only (proposal_is_valid (id uint))
    (is-some (map-get? funding_proposals {proposal_id: id}))
)

(define-read-only (artist_is_valid (artist principal))
    (and 
        (not (is-eq artist (as-contract tx-sender)))
        (not (is-eq artist 'SP000000000000000000002Q6VF78))
    )
)

(define-read-only (amount_is_valid (amount uint))
    (and (> amount u0) (<= amount MAX_FUNDING_REQUEST))
)

;; Artist contribution function
(define-public (contribute_royalties (royalty_amount uint))
    (let 
        (
            (beat (var-get beat_counter))
        )
        (begin
            ;; Validate input
            (asserts! (amount_is_valid royalty_amount) ERR_DATA_INVALID)
            
            ;; Ensure minimum contribution
            (asserts! (> royalty_amount u0) ERR_CONTRIBUTION_NEEDED)

            ;; Transfer STX to contract
            (try! (stx-transfer? royalty_amount tx-sender (as-contract tx-sender)))

            ;; Register artist
            (map-set artist_collective 
                {artist: tx-sender} 
                {
                    royalty_share: royalty_amount,
                    membership_valid: true,
                    onboarding_beat: beat
                }
            )

            ;; Add to vault
            (var-set collective_vault 
                (+ (var-get collective_vault) royalty_amount)
            )

            (ok true)
        )
    )
)

;; Submit funding request
(define-public (request_emergency_funding 
    (requesting_artist principal) 
    (funding_amount uint)
)
    (let 
        (
            (proposal_id (var-get proposal_counter))
            (beat (var-get beat_counter))
            (artist_info 
                (unwrap! 
                    (map-get? artist_collective {artist: tx-sender}) 
                    ERR_ACCESS_FORBIDDEN
                )
            )
            (deadline (+ beat VOTING_DURATION))
        )
        ;; Validate inputs
        (asserts! (artist_is_valid requesting_artist) ERR_DATA_INVALID)
        (asserts! (amount_is_valid funding_amount) ERR_BELOW_THRESHOLD)

        ;; Ensure artist is active member
        (asserts! (get membership_valid artist_info) ERR_ACCESS_FORBIDDEN)

        ;; Ensure request within membership span
        (asserts! 
            (<= 
                (- beat (get onboarding_beat artist_info)) 
                MEMBERSHIP_SPAN
            ) 
            ERR_TIME_LIMIT_REACHED
        )

        ;; Create funding proposal
        (map-set funding_proposals 
            {proposal_id: proposal_id}
            {
                requesting_artist: requesting_artist,
                funding_amount: funding_amount,
                votes_received: u0,
                votes_in_favor: u0,
                distribution_complete: false,
                proposal_beat: beat,
                voting_closes: deadline
            }
        )

        ;; Increment proposal counter
        (var-set proposal_counter (+ proposal_id u1))

        (ok proposal_id)
    )
)

;; Vote on funding proposal
(define-public (vote_on_proposal 
    (proposal_id uint) 
    (vote_yes bool)
)
    (let 
        (
            (beat (var-get beat_counter))
            (validated_id (asserts! (proposal_is_valid proposal_id) ERR_REQUEST_MISSING))
            (proposal_info 
                (unwrap! 
                    (map-get? funding_proposals {proposal_id: proposal_id}) 
                    ERR_REQUEST_REJECTED
                )
            )
            (artist_info 
                (unwrap! 
                    (map-get? artist_collective {artist: tx-sender}) 
                    ERR_ACCESS_FORBIDDEN
                )
            )
        )

        ;; Ensure voting is open
        (asserts! (< beat (get voting_closes proposal_info)) ERR_TIME_LIMIT_REACHED)

        ;; Prevent duplicate votes
        (asserts! 
            (not (default-to false 
                (get participated (map-get? participation_tracker {artist: tx-sender, proposal_id: proposal_id}))
            )) 
            ERR_ALREADY_PARTICIPATED
        )

        ;; Update vote tallies
        (map-set funding_proposals 
            {proposal_id: proposal_id}
            (merge proposal_info 
                {
                    votes_received: (+ (get votes_received proposal_info) u1),
                    votes_in_favor: (if vote_yes 
                        (+ (get votes_in_favor proposal_info) u1)
                        (get votes_in_favor proposal_info)
                    )
                }
            )
        )

        ;; Track participation
        (map-set participation_tracker 
            {artist: tx-sender, proposal_id: proposal_id}
            {participated: true}
        )

        (ok true)
    )
)

;; Read-only function to get current beat
(define-read-only (get_beat_counter)
  (var-get beat_counter)
)