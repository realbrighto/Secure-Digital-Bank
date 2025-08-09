# SecureStack Digital Banking Platform

A comprehensive smart contract for digital banking operations built on the Stacks blockchain using Clarity.

## Overview

This smart contract implements a full-featured digital banking platform with account management, secure transactions, administrative controls, and comprehensive security features. It provides a decentralized banking solution with features similar to traditional banking systems.

## Features

### Core Banking Operations
- **Account Creation**: Create new customer accounts with metadata tracking
- **Deposits**: Secure fund deposits with transaction recording
- **Withdrawals**: Controlled withdrawals with fees and daily limits
- **Transfers**: Peer-to-peer transfers between registered accounts

### Security Features
- **Account Locking**: Multi-level security with hash-based authentication
- **Failed Attempt Tracking**: Automatic lockout after failed unlock attempts
- **Account Freezing**: Administrative freeze capabilities
- **Security Levels**: Configurable security levels (1-5)

### Administrative Controls
- **System Status Management**: Enable/disable banking operations
- **Maintenance Mode**: Controlled maintenance windows
- **Emergency Pause**: Immediate system halt capability
- **Fee Management**: Dynamic transaction fee updates
- **Limit Management**: Configurable withdrawal limits

### Advanced Features
- **Daily Withdrawal Limits**: Per-customer daily withdrawal tracking
- **Transaction History**: Comprehensive transaction logging
- **Account Metadata**: Detailed account statistics and KYC status
- **Dynamic Fees**: Percentage-based or fixed fee calculation
- **Emergency Recovery**: Administrative fund recovery functions

## Constants and Configuration

### System Limits
- **Micro STX Conversion**: 1 STX = 1,000,000 micro-STX
- **Default Transaction Fee**: 1 STX
- **Default Daily Withdrawal Cap**: 1,000 STX
- **Maximum Single Transaction**: 100,000 STX
- **Minimum Transaction Amounts**: 1 STX for all operations

### Security Settings
- **Default Max Unlock Attempts**: 3
- **Security Level Range**: 1-5
- **Blocks Per Day**: 144 (approximately 24 hours)

## Data Structures

### Customer Account Data
- **Balance**: Current account balance in micro-STX
- **Security Settings**: Lock status, failed attempts, security hash
- **Metadata**: Account tier, totals, timestamps, verification status
- **Transaction History**: Complete audit trail of all operations

### System Tracking
- **Daily Withdrawal Tracking**: Per-customer daily withdrawal amounts
- **Global Statistics**: Total deposits, withdrawals, transfers
- **Account Counters**: Total registered, active, and locked accounts

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | ERR-UNAUTHORIZED-ACCESS | Access denied |
| 101 | ERR-INSUFFICIENT-FUNDS | Insufficient account balance |
| 102 | ERR-INVALID-TRANSACTION-AMOUNT | Invalid transaction amount |
| 103 | ERR-DAILY-WITHDRAWAL-LIMIT-EXCEEDED | Daily limit exceeded |
| 104 | ERR-BANKING-SYSTEM-OFFLINE | System temporarily unavailable |
| 106 | ERR-CUSTOMER-ACCOUNT-NOT-EXISTS | Account does not exist |
| 107 | ERR-CUSTOMER-ACCOUNT-ALREADY-EXISTS | Account already exists |
| 108 | ERR-SELF-TRANSFER-NOT-ALLOWED | Cannot transfer to same account |
| 109 | ERR-TRANSACTION-FEE-TOO-HIGH | Fee exceeds maximum threshold |
| 110 | ERR-LIMIT-BELOW-MINIMUM-THRESHOLD | Limit too low |
| 111 | ERR-LIMIT-EXCEEDS-MAXIMUM-THRESHOLD | Limit too high |
| 112 | ERR-CUSTOMER-ACCOUNT-IS-LOCKED | Account is locked |
| 113 | ERR-INVALID-SECURITY-CODE | Incorrect security code |
| 114 | ERR-MAX-UNLOCK-ATTEMPTS-REACHED | Too many failed attempts |
| 116 | ERR-SECURITY-ATTEMPT-LIMIT-OUT-OF-BOUNDS | Invalid attempt limit |
| 118 | ERR-ACCOUNT-FREEZE-ACTIVE | Account is frozen |
| 119 | ERR-MAINTENANCE-MODE-ACTIVE | System in maintenance |
| 120 | ERR-INVALID-SECURITY-LEVEL | Invalid security level |

## Public Functions

### Account Management

#### `create-new-customer-account()`
Creates a new customer account for the transaction sender.
- **Returns**: `(ok true)` on success
- **Requirements**: System active, not in maintenance, account doesn't exist

#### `enable-account-security(security-hash, security-level)`
Enables account security with a hashed security code.
- **Parameters**:
  - `security-hash`: 32-byte hash of security code
  - `security-level`: Security level (1-5)
- **Returns**: `(ok true)` on success
- **Side Effect**: Locks the account until unlocked

#### `unlock-customer-account(provided-security-code)`
Unlocks a secured account with the correct security code.
- **Parameters**:
  - `provided-security-code`: 32-byte security hash
- **Returns**: `(ok true)` on successful unlock

### Banking Operations

#### `deposit-funds-to-account(deposit-amount)`
Deposits STX tokens into the caller's account.
- **Parameters**:
  - `deposit-amount`: Amount in micro-STX to deposit
- **Returns**: `(ok deposit-amount)` on success
- **Requirements**: Valid amount, account exists, not locked/frozen

#### `withdraw-funds-from-account(withdrawal-amount)`
Withdraws STX tokens from the caller's account.
- **Parameters**:
  - `withdrawal-amount`: Amount in micro-STX to withdraw
- **Returns**: `(ok withdrawal-amount)` on success
- **Requirements**: Sufficient funds, within daily limit, fees covered

#### `transfer-funds-between-accounts(recipient, transfer-amount)`
Transfers funds between two registered accounts.
- **Parameters**:
  - `recipient`: Principal address of recipient
  - `transfer-amount`: Amount in micro-STX to transfer
- **Returns**: `(ok transfer-amount)` on success
- **Requirements**: Both accounts exist, sufficient funds, not self-transfer

### Administrative Functions (Contract Owner Only)

#### System Management
- `update-banking-system-status(system-active)`: Enable/disable banking system
- `update-maintenance-mode(maintenance-active)`: Toggle maintenance mode
- `emergency-pause-system(pause-enabled)`: Emergency system halt

#### Fee and Limit Management
- `update-withdrawal-processing-fee(new-fee)`: Update withdrawal fees
- `update-daily-withdrawal-limit(new-limit)`: Update daily withdrawal limits
- `update-minimum-account-balance(new-minimum)`: Set minimum balance requirement

#### Security Management
- `administrator-unlock-customer-account(locked-customer)`: Emergency unlock
- `administrator-freeze-customer-account(target-customer, freeze-status)`: Freeze/unfreeze accounts
- `update-max-unlock-attempt-limit(new-attempt-limit)`: Update security attempt limits

#### Emergency Functions
- `emergency-system-fund-recovery(recovery-amount)`: Recover contract funds

## Usage Examples

### Creating an Account
```clarity
;; Create a new customer account
(contract-call? .banking-contract create-new-customer-account)
```

### Securing an Account
```clarity
;; Enable security with a hashed password
(contract-call? .banking-contract enable-account-security 
  0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef 
  u3)
```

### Banking Operations
```clarity
;; Deposit 10 STX
(contract-call? .banking-contract deposit-funds-to-account u10000000)

;; Withdraw 5 STX
(contract-call? .banking-contract withdraw-funds-from-account u5000000)

;; Transfer 2 STX to another account
(contract-call? .banking-contract transfer-funds-between-accounts 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 
  u2000000)
```

## Security Considerations

1. **Access Control**: Only the contract administrator can modify system parameters
2. **Account Security**: Hash-based authentication prevents unauthorized access
3. **Rate Limiting**: Daily withdrawal limits prevent abuse
4. **Emergency Controls**: Multiple emergency mechanisms for system protection
5. **State Validation**: Comprehensive input validation and state checks

## Transaction Fees

The contract implements dynamic transaction fees:
- **Withdrawal Fees**: Calculated as percentage of transaction or fixed fee (whichever is lower)
- **Transfer Fees**: Currently free between accounts
- **Deposit Fees**: No fees for deposits

## Deployment Notes

1. The contract administrator is set to the transaction sender at deployment
2. All monetary amounts are in micro-STX (1 STX = 1,000,000 micro-STX)
3. Daily limits reset every 144 blocks (approximately 24 hours)
4. All transactions are logged for audit purposes