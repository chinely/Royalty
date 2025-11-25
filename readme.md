# HarmonyRoyalty Collective Smart Contract

A decentralized music royalty pool where artists contribute earnings and collectively vote on emergency funding requests, built on the Stacks blockchain.

## Overview

HarmonyRoyalty Collective is a mutual-aid organization for musicians that enables artists to contribute royalty shares, submit emergency funding requests, and collectively vote on financial support. The contract manages the entire lifecycle of funding proposals in a transparent and artist-centric manner.

## Key Features

- **Royalty Pooling System**: Artists contribute earnings to build a collective fund
- **Artist Governance**: Emergency funding requests are approved through member voting
- **Time-bound Proposal Rights**: Funding request submission is active for a limited period
- **Mutual Support Network**: All artists participate in supporting one another

## Contract Constants

| Constant | Description |
|----------|-------------|
| `VOTING_DURATION` | Proposal voting period (~24 hours) |
| `MEMBERSHIP_SPAN` | Period artists can request funding (~10 days) |
| `MAX_FUNDING_REQUEST` | Maximum emergency fund limit |

## Core Functions

### For Artists

#### `contribute_royalties`
Join the collective by contributing royalty earnings.
```clarity
(contribute_royalties (royalty_amount uint))
```
- **Parameters**: `royalty_amount` - Amount of STX to contribute
- **Returns**: `(ok true)` on success
- **Errors**:
  - `ERR_DATA_INVALID` - Invalid input values
  - `ERR_CONTRIBUTION_NEEDED` - Zero amount not allowed
  - STX transfer failures

#### `request_emergency_funding`
Submit an emergency funding proposal.
```clarity
(request_emergency_funding (requesting_artist principal) (funding_amount uint))
```
- **Parameters**: 
  - `requesting_artist` - Principal address of the artist in need
  - `funding_amount` - Requested funding amount
- **Returns**: `(ok proposal_id)` with the new proposal ID
- **Errors**:
  - `ERR_ACCESS_FORBIDDEN` - Caller not an active member
  - `ERR_DATA_INVALID` - Invalid artist principal
  - `ERR_BELOW_THRESHOLD` - Invalid funding amount
  - `ERR_TIME_LIMIT_REACHED` - Membership span expired

#### `vote_on_proposal`
Vote on a pending funding proposal.
```clarity
(vote_on_proposal (proposal_id uint) (vote_yes bool))
```
- **Parameters**:
  - `proposal_id` - ID of the proposal to vote on
  - `vote_yes` - Boolean indicating approval/rejection
- **Returns**: `(ok true)` on successful vote
- **Errors**:
  - `ERR_REQUEST_MISSING` - Invalid proposal ID
  - `ERR_ACCESS_FORBIDDEN` - Caller not a member
  - `ERR_TIME_LIMIT_REACHED` - Voting period closed
  - `ERR_ALREADY_PARTICIPATED` - Already voted on this proposal

### System Functions

#### `tick_beat`
Updates the system's beat counter.
```clarity
(tick_beat)
```
- **Returns**: `(ok updated_beat)` with the new beat value
- **Errors**:
  - `ERR_CONSECUTIVE_ACTION` - Repeated calls from same artist

#### `get_beat_counter`
Read-only function to check the current beat.
```clarity
(get_beat_counter)
```
- **Returns**: Current beat counter value

## Error Codes

| Code | Description |
|------|-------------|
| `ERR_ACCESS_FORBIDDEN (u1)` | Caller lacks necessary permissions |
| `ERR_CONTRIBUTION_NEEDED (u2)` | Contribution amount insufficient |
| `ERR_REQUEST_REJECTED (u3)` | Request parameters invalid |
| `ERR_ALREADY_PARTICIPATED (u4)` | Already voted on this proposal |
| `ERR_TIME_LIMIT_REACHED (u5)` | Action timeframe has expired |
| `ERR_CONSECUTIVE_ACTION (u6)` | Sequential updates from same artist not allowed |
| `ERR_DATA_INVALID (u7)` | Input validation failed |
| `ERR_BELOW_THRESHOLD (u8)` | Amount below minimum threshold |
| `ERR_REQUEST_MISSING (u9)` | Referenced proposal doesn't exist |

## Implementation Details

### Data Structures

The contract uses three primary data maps:
1. `artist_collective` - Tracks artist contributions and membership status
2. `funding_proposals` - Stores emergency funding request details
3. `participation_tracker` - Records voting activity per artist per proposal

### Security Considerations

- Sequential update protection prevents beat counter manipulation
- Comprehensive input validation for all public functions
- Protection against duplicate voting
- Time-bound actions with deadline enforcement

## Usage Example

1. Join the collective:
```clarity
;; Contribute 100 STX in royalties
(contract-call? .harmony-royalty contribute_royalties u100000000)
```

2. Submit emergency funding request:
```clarity
;; Request 50 STX for artist SP123...
(contract-call? .harmony-royalty request_emergency_funding 'SP123456789ABCDEFGHJKL u50000000)
```

3. Vote on a funding proposal:
```clarity
;; Support proposal #5
(contract-call? .harmony-royalty vote_on_proposal u5 true)
```

4. Check current beat:
```clarity
(contract-call? .harmony-royalty get_beat_counter)
```
