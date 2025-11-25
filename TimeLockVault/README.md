# TimeLockVault - Temporal Asset Protection System

A sophisticated Clarity smart contract for the Stacks blockchain that provides secure, time-based wealth preservation through customizable vault mechanisms with penalty-based early release options.

## Overview

TimeLockVault enables users to create personal time-locked vaults for STX tokens with configurable contribution schedules, capacity targets, and automated rollover options. The system includes custodian-managed incentives and penalty mechanisms to encourage long-term asset preservation.

## Key Features

### Vault Architecture
- **Personal Time Vaults**: Individual secure storage with customizable parameters
- **Capacity Targets**: Set specific asset accumulation goals
- **Scheduled Contributions**: Configure periodic asset securing intervals
- **Auto-Rollover**: Optional automatic reinvestment of incentive payments
- **Operational Controls**: Freeze/unfreeze vault for strategic asset management

### Asset Management
- **Secure Contributions**: Lock STX tokens into time-protected vaults
- **Penalty-Based Release**: Early withdrawal with configurable penalty (default: 1%)
- **Capacity Tracking**: Real-time monitoring of vault fill status
- **Transaction History**: Complete registry of all vault operations

### Incentive System
- **Custodian Incentives**: Contract administrator can reward disciplined savers
- **Performance Bonuses**: Encourage consistent contribution behavior
- **Transparent Tracking**: All incentives recorded in transaction registry

## Contract Architecture

### Data Structures

**Time Vaults Map**
```clarity
{ beneficiary: principal } → {
  vault-label: string,
  target-capacity: uint,
  assets-secured: uint,
  contribution-size: uint,
  contribution-period-blocks: uint,
  last-contribution-block: uint,
  vault-initialization-block: uint,
  vault-operational: bool,
  auto-rollover-enabled: bool
}
```

**Beneficiary Metrics**
- Total contributions made
- Total releases processed
- Cumulative incentive payments received

**Transaction Registry**
- Timestamped operation records
- Transaction classification (contribution/capacity-reached/incentive)
- Complete audit trail per beneficiary

## Usage Guide

### Initializing a Vault

```clarity
(contract-call? .timelock-vault initialize-vault 
  "Retirement Fund"     ;; vault label
  u500000000            ;; target capacity (500 STX)
  u10000000             ;; contribution size (10 STX)
  u1008                 ;; period (approx. 1 week in blocks)
  true                  ;; auto-rollover enabled
)
```

### Securing Assets

```clarity
(contract-call? .timelock-vault secure-assets u10000000) ;; Secure 10 STX
```

### Checking Capacity Status

```clarity
(contract-call? .timelock-vault compute-capacity-status tx-sender)
;; Returns: { fill-ratio: uint, capacity-remaining: uint }
```

### Releasing Assets (Early Withdrawal)

```clarity
(contract-call? .timelock-vault release-assets u50000000) ;; Release 50 STX
;; Note: Subject to release penalty (default 1%)
```

### Adjusting Vault Capacity

```clarity
(contract-call? .timelock-vault adjust-target-capacity u750000000) ;; New capacity: 750 STX
```

### Freezing/Unfreezing Vault

```clarity
(contract-call? .timelock-vault toggle-vault-operation)
;; Freezes vault if operational, unfreezes if frozen
```

## Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-vault-state` | Retrieve complete vault configuration |
| `get-beneficiary-metrics` | View lifetime contribution/release statistics |
| `get-transaction-record` | Fetch specific transaction registry entry |
| `compute-capacity-status` | Calculate current fill ratio and remaining capacity |
| `get-release-penalty` | Query current penalty percentage |
| `get-transaction-history` | Get total transaction count |
| `get-blockchain-height` | Get current block height |

## Custodian Functions

### Distribute Incentives
```clarity
(contract-call? .timelock-vault distribute-incentive 
  'SP1234...ABCD        ;; receiver beneficiary
  u5000000              ;; incentive value (5 STX)
)
```

### Reconfigure Release Penalty
```clarity
(contract-call? .timelock-vault reconfigure-release-penalty u300) ;; Set to 3% (300 basis points)
;; Maximum allowed: 10% (1000 basis points)
```

## Security Features

- **Access Control**: Custodian functions restricted to contract deployer
- **Input Validation**: All parameters verified for valid ranges and values
- **State Verification**: Vault existence and operational status validated
- **Balance Protection**: Prevents over-release with asset availability checks
- **Penalty Caps**: Release penalties limited to 10% maximum
- **Unique Vaults**: One vault per beneficiary to prevent conflicts

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-custodian-only` | Operation requires custodian privileges |
| u101 | `err-vault-not-initialized` | Vault does not exist for this beneficiary |
| u102 | `err-vault-already-initialized` | Beneficiary already has an active vault |
| u103 | `err-insufficient-assets` | Not enough assets for release |
| u104 | `err-invalid-configuration` | Invalid parameter value provided |
| u105 | `err-vault-frozen` | Vault is currently non-operational |
| u106 | `err-unauthorized-operation` | Caller not authorized for this action |

## Use Cases

### Long-Term Savings
- **Retirement Planning**: Lock assets for future security
- **Education Funds**: Preserve wealth for children's education
- **Emergency Reserves**: Accumulate assets with penalty-based access

### Institutional Treasury
- **Corporate Reserves**: Secure company assets with controlled release
- **DAO Treasuries**: Time-locked governance funds
- **Grant Programs**: Scheduled disbursement mechanisms

### Investment Strategies
- **Dollar-Cost Averaging**: Systematic STX accumulation
- **Market Hedging**: Locked positions during volatility
- **Yield Optimization**: Incentive-earning vault holdings

## Best Practices

1. **Set Realistic Capacities**: Choose achievable target levels
2. **Plan Contribution Schedules**: Align with income streams
3. **Consider Penalty Costs**: Factor early release penalties into strategy
4. **Monitor Fill Ratios**: Track progress toward capacity targets
5. **Use Operational Toggles**: Freeze vaults during strategic planning periods
6. **Secure Your Keys**: Maintain control of beneficiary principal
7. **Document Vault Purpose**: Use descriptive labels for clarity

## Technical Specifications

- **Blockchain**: Stacks (Bitcoin-anchored layer)
- **Language**: Clarity (version 2 compatible)
- **Token**: STX (Stacks native token)
- **Penalty Basis**: Basis points (1% = 100 basis points)
- **Block Time**: ~10 minutes average (Bitcoin anchored)
- **Precision**: Micro-STX (1 STX = 1,000,000 micro-STX)

## Security Considerations

### Audit Recommendations
1. **Penalty Calculation**: Verify arithmetic precision
2. **Access Controls**: Confirm custodian-only restrictions
3. **Reentrancy**: Review STX transfer sequences
4. **Integer Overflow**: Validate large value handling
5. **State Management**: Check vault operational logic

### Known Limitations
- Single vault per beneficiary (by design)
- No emergency pause mechanism
- Penalty applies to all releases (no grace period)
- Custodian is immutable (set at deployment)
