# CustodyValuation Smart Contract

## Overview

CustodyValuation is a comprehensive institutional custody proof-of-reserves verification system built on the Stacks blockchain using Clarity. This smart contract enables financial institutions to transparently report, verify, and audit custody holdings in a decentralized manner.

## Purpose

The contract provides a trustless framework for:
- Institutional custodians to report asset holdings
- Independent auditors to verify custody records
- Public verification of proof-of-reserves
- Real-time portfolio valuation
- Historical audit trails through snapshots
- Dispute resolution mechanisms

## Key Features

### 1. Multi-Party Authorization System
- **Contract Owner**: Administrative control over the entire system
- **Custodians**: Authorized institutions that can report holdings
- **Auditors**: Independent verifiers who can validate custody records

### 2. Custody Reporting
- Report asset holdings with detailed metadata
- Automatic timestamp recording
- Optional metadata hash for off-chain data verification
- Cumulative holdings tracking per custodian and asset type

### 3. Multi-Auditor Verification
- Configurable verification threshold requiring multiple auditors
- Tracks all auditors who verified each record
- Prevents duplicate verifications
- Auditor performance metrics

### 4. Withdrawal Management
- Record withdrawals from custody holdings
- Automatic balance validation
- Calculate net reserves (total deposits minus withdrawals)
- Prevent over-withdrawal attempts

### 5. Reserve Snapshots
- Create point-in-time snapshots of custody holdings
- Hash-based integrity verification
- Immutable historical audit trail
- Per-custodian and per-asset granularity

### 6. Price Oracle Integration
- Update asset prices on-chain
- Track price update timestamps and sources
- Calculate real-time portfolio valuations
- Oracle identity tracking for accountability

### 7. Dispute System
- Auditors can flag questionable custody records
- Document dispute reasons on-chain
- Owner-mediated dispute resolution
- Transparency in the dispute process

### 8. Reputation System
- Track custodian registration dates
- Count total reports per custodian
- Reputation scoring mechanism
- Auditor verification statistics

## Contract Architecture

### Data Structures

#### Custodians Map
```clarity
{
  active: bool,
  registration-date: uint,
  total-reports: uint,
  reputation-score: uint
}
```

#### Auditors Map
```clarity
{
  active: bool,
  verifications-count: uint
}
```

#### Custody Records Map
```clarity
{
  custodian: principal,
  asset-name: string-ascii,
  amount: uint,
  timestamp: uint,
  verified: bool,
  verifications-count: uint,
  auditors: list of principals,
  disputed: bool,
  dispute-reason: optional string,
  metadata-hash: optional buffer
}
```

#### Custodian Holdings Map
```clarity
{
  total-amount: uint,
  record-count: uint,
  last-updated: uint,
  withdrawn-amount: uint
}
```

## Public Functions

### Administrative Functions

#### add-custodian
```clarity
(add-custodian (custodian principal))
```
Adds a new authorized custodian to the system. Only callable by contract owner.

#### remove-custodian
```clarity
(remove-custodian (custodian principal))
```
Deactivates a custodian. Only callable by contract owner.

#### add-auditor
```clarity
(add-auditor (auditor principal))
```
Adds a new authorized auditor to the system. Only callable by contract owner.

#### remove-auditor
```clarity
(remove-auditor (auditor principal))
```
Deactivates an auditor. Only callable by contract owner.

#### set-verification-threshold
```clarity
(set-verification-threshold (threshold uint))
```
Sets the number of auditor verifications required for a custody record to be considered verified. Only callable by contract owner.

### Custodian Functions

#### report-custody
```clarity
(report-custody (asset-name (string-ascii 50)) (amount uint) (metadata-hash (optional (buff 32))))
```
Reports custody holdings for a specific asset. Only callable by active custodians.

Returns: Custody ID for the created record.

#### record-withdrawal
```clarity
(record-withdrawal (custody-id uint) (amount uint))
```
Records a withdrawal from custody holdings. Only callable by the custodian who owns the custody record.

#### create-reserve-snapshot
```clarity
(create-reserve-snapshot (asset-name (string-ascii 50)) (snapshot-hash (buff 32)))
```
Creates a point-in-time snapshot of current net reserves for an asset. Only callable by custodians.

Returns: Snapshot ID.

### Auditor Functions

#### verify-custody
```clarity
(verify-custody (custody-id uint))
```
Verifies a custody record. Only callable by active auditors. Records become verified once threshold is met.

Returns: Boolean indicating if record is now verified.

#### dispute-custody
```clarity
(dispute-custody (custody-id uint) (reason (string-ascii 256)))
```
Flags a custody record as disputed with a reason. Only callable by active auditors.

### Owner Functions

#### update-asset-price
```clarity
(update-asset-price (asset-name (string-ascii 50)) (price uint))
```
Updates the oracle price for an asset. Only callable by contract owner.

#### resolve-dispute
```clarity
(resolve-dispute (custody-id uint) (resolution (string-ascii 256)))
```
Resolves a disputed custody record. Only callable by contract owner.

## Read-Only Functions

#### get-custody-record
```clarity
(get-custody-record (custody-id uint))
```
Retrieves complete details of a custody record.

#### get-custodian-info
```clarity
(get-custodian-info (custodian principal))
```
Retrieves custodian information including reputation and statistics.

#### get-auditor-info
```clarity
(get-auditor-info (auditor principal))
```
Retrieves auditor information and verification statistics.

#### get-custodian-holdings
```clarity
(get-custodian-holdings (custodian principal) (asset-name (string-ascii 50)))
```
Retrieves total holdings information for a custodian and asset combination.

#### get-net-reserves
```clarity
(get-net-reserves (custodian principal) (asset-name (string-ascii 50)))
```
Calculates net reserves (total deposits minus withdrawals) for a custodian and asset.

#### get-reserve-snapshot
```clarity
(get-reserve-snapshot (snapshot-id uint))
```
Retrieves a historical reserve snapshot.

#### get-asset-price
```clarity
(get-asset-price (asset-name (string-ascii 50)))
```
Retrieves current price information for an asset.

#### calculate-portfolio-value
```clarity
(calculate-portfolio-value (custodian principal) (asset-name (string-ascii 50)))
```
Calculates the total value of holdings based on current oracle prices.

#### is-custody-verified
```clarity
(is-custody-verified (custody-id uint))
```
Checks if a custody record has been verified.

#### get-verification-threshold
```clarity
(get-verification-threshold)
```
Returns the current verification threshold setting.

## Error Codes

- `u100` - ERR-NOT-AUTHORIZED: Caller lacks required permissions
- `u101` - ERR-INVALID-AMOUNT: Amount must be greater than zero
- `u102` - ERR-CUSTODY-EXISTS: Custody record already exists
- `u103` - ERR-CUSTODY-NOT-FOUND: Custody record does not exist
- `u104` - ERR-ALREADY-VERIFIED: Record has already been verified
- `u105` - ERR-INSUFFICIENT-BALANCE: Insufficient balance for withdrawal
- `u106` - ERR-INVALID-WITHDRAWAL: Invalid withdrawal attempt
- `u107` - ERR-AUDITOR-NOT-FOUND: Auditor does not exist
- `u108` - ERR-SNAPSHOT-NOT-FOUND: Snapshot does not exist
- `u109` - ERR-ALREADY-DISPUTED: Record is already disputed
- `u110` - ERR-NOT-DISPUTED: Record is not disputed

## Usage Examples

### Setting Up the System

```clarity
;; Deploy contract (owner automatically set to deployer)

;; Add custodians
(contract-call? .custody-valuation add-custodian 'ST1CUSTODIAN1...)
(contract-call? .custody-valuation add-custodian 'ST1CUSTODIAN2...)

;; Add auditors
(contract-call? .custody-valuation add-auditor 'ST1AUDITOR1...)
(contract-call? .custody-valuation add-auditor 'ST1AUDITOR2...)

;; Set verification threshold (require 2 auditors)
(contract-call? .custody-valuation set-verification-threshold u2)
```

### Reporting Custody

```clarity
;; Custodian reports BTC holdings
(contract-call? .custody-valuation report-custody "BTC" u100000000 (some 0x1234...))
;; Returns: (ok u1) - custody-id

;; Custodian reports ETH holdings
(contract-call? .custody-valuation report-custody "ETH" u5000000000 none)
;; Returns: (ok u2)
```

### Verification Process

```clarity
;; First auditor verifies custody-id 1
(contract-call? .custody-valuation verify-custody u1)
;; Returns: (ok false) - not yet fully verified

;; Second auditor verifies custody-id 1
(contract-call? .custody-valuation verify-custody u1)
;; Returns: (ok true) - now verified (threshold met)
```

### Recording Withdrawals

```clarity
;; Custodian withdraws some BTC
(contract-call? .custody-valuation record-withdrawal u1 u10000000)
;; Returns: (ok true)

;; Check net reserves
(contract-call? .custody-valuation get-net-reserves 'ST1CUSTODIAN... "BTC")
;; Returns: (ok u90000000) - 100M - 10M
```

### Creating Snapshots

```clarity
;; Create monthly snapshot
(contract-call? .custody-valuation create-reserve-snapshot "BTC" 0xabcd...)
;; Returns: (ok u1) - snapshot-id
```

### Price Oracle Updates

```clarity
;; Update BTC price (in smallest unit, e.g., cents)
(contract-call? .custody-valuation update-asset-price "BTC" u4500000)
;; Returns: (ok true)

;; Calculate portfolio value
(contract-call? .custody-valuation calculate-portfolio-value 'ST1CUSTODIAN... "BTC")
;; Returns: (ok u405000000000) - 90M BTC * $45,000
```

### Dispute Management

```clarity
;; Auditor disputes a custody record
(contract-call? .custody-valuation dispute-custody u1 "Metadata hash mismatch detected")
;; Returns: (ok true)

;; Owner resolves dispute
(contract-call? .custody-valuation resolve-dispute u1 "Verified with custodian, hash corrected")
;; Returns: (ok true)
```

## Security Considerations

### Authorization Model
- All sensitive functions are protected by role-based access control
- Three-tier permission system: Owner, Custodians, Auditors
- Active/inactive status prevents unauthorized access after deactivation

### Data Integrity
- All records are immutable once created
- Metadata hashes enable off-chain verification
- Snapshot hashes provide tamper-proof audit trails
- Timestamps recorded at blockchain block height

### Balance Safety
- Withdrawal validation prevents over-withdrawal
- Net reserve calculations ensure accurate accounting
- Separate tracking of deposits and withdrawals

### Verification Integrity
- Configurable multi-auditor threshold
- Tracks individual auditor contributions
- Prevents duplicate verifications by same auditor
- Maximum 10 auditors per record (list size limit)

## Deployment Instructions

### Prerequisites
- Clarinet CLI installed
- Stacks wallet with STX for deployment
- Node.js (for testing)

### Steps

1. Clone or create project directory
```bash
mkdir custody-valuation
cd custody-valuation
clarinet new
```

2. Add contract to contracts folder
```bash
# Copy contract code to contracts/custody-valuation.clar
```

3. Check contract syntax
```bash
clarinet check
```

4. Run tests
```bash
npm install
npm test
```

5. Deploy to testnet
```bash
clarinet deploy --testnet
```

6. Deploy to mainnet
```bash
clarinet deploy --mainnet
```

## Testing

The contract should be thoroughly tested before mainnet deployment:

1. Authorization tests (owner, custodian, auditor roles)
2. Custody reporting and verification flow
3. Withdrawal validation and balance checks
4. Snapshot creation and retrieval
5. Price oracle updates and valuation calculations
6. Dispute creation and resolution
7. Edge cases (max list size, zero amounts, etc.)

## Limitations

- Asset names limited to 50 ASCII characters
- Maximum 10 auditors can verify a single custody record (Clarity list limitation)
- Dispute reasons limited to 256 characters
- Metadata hashes must be 32 bytes (standard hash size)
- Prices stored as unsigned integers (requires off-chain decimal handling)

## Future Enhancements

Potential improvements for future versions:
- Multi-signature withdrawal approval
- Automated periodic snapshot creation
- Time-locked custody records
- Cross-chain oracle integration
- Advanced reputation algorithms
- Penalty mechanisms for false disputes
- Custodian performance scoring
- Support for multiple price oracles per asset

## Support and Contributions

For issues, questions, or contributions, please refer to the project repository.

## Disclaimer

This smart contract is provided as-is for institutional custody verification purposes. Users should conduct thorough security audits before deploying to production environments. The contract authors are not responsible for any losses incurred through use of this contract.