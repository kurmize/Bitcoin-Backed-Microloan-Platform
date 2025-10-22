# 🪙 Bitcoin-Backed Microloan Platform

A decentralized lending platform built on Stacks that allows users to lock BTC or STX as collateral to borrow stable-value tokens.

## ✨ Features

- 🔒 **Collateral Vault Management** - Securely lock STX or BTC as collateral
- 💰 **Stable Token Borrowing** - Borrow stable-value tokens against your collateral
- 📊 **Automatic Interest Calculation** - Interest accrues based on block height
- ⚡ **Liquidation Protection** - Automated liquidation when collateral ratio drops below threshold
- 🛡️ **Over-Collateralization** - 150% collateralization ratio ensures platform stability
- 📈 **Real-time Monitoring** - Track collateral ratios and debt positions

## 🎯 Key Parameters

| Parameter | Value | Description |
|-----------|-------|-------------|
| Collateral Ratio | 150% | Minimum collateral required to borrow |
| Liquidation Threshold | 120% | Collateral ratio triggering liquidation |
| Interest Rate | 0.01% per block | Interest accrual rate |
| Loan Term | 4320 blocks | Default loan duration (~30 days) |

## 🚀 Usage

### Deposit Collateral

```clarity
(contract-call? .Bitcoin-Backed-Microloan-Platform deposit-stx-collateral u1000000)
```

Lock STX tokens as collateral in your vault.

### Borrow Stable Tokens

```clarity
(contract-call? .Bitcoin-Backed-Microloan-Platform borrow-stable u500000)
```

Borrow stable tokens against your locked collateral. Requires 150% collateralization.

### Repay Loan

```clarity
(contract-call? .Bitcoin-Backed-Microloan-Platform repay-loan u550000)
```

Repay your loan including accrued interest to unlock your collateral.

### Withdraw Collateral

```clarity
(contract-call? .Bitcoin-Backed-Microloan-Platform withdraw-collateral u1000000)
```

Withdraw STX collateral after repaying your loan.

### Check Your Vault

```clarity
(contract-call? .Bitcoin-Backed-Microloan-Platform get-vault tx-sender)
```

View your current collateral balances and loan status.

### Check Total Debt

```clarity
(contract-call? .Bitcoin-Backed-Microloan-Platform get-total-debt tx-sender)
```

Calculate your total debt including accrued interest.

### Check Collateral Ratio

```clarity
(contract-call? .Bitcoin-Backed-Microloan-Platform get-collateral-ratio tx-sender)
```

Monitor your current collateralization ratio.

### Liquidate Undercollateralized Position

```clarity
(contract-call? .Bitcoin-Backed-Microloan-Platform liquidate 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

Liquidate a position that has fallen below the 120% threshold.

## 📋 Protocol Stats

View global protocol statistics:

```clarity
(contract-call? .Bitcoin-Backed-Microloan-Platform get-protocol-stats)
```

Returns:
- Total loans issued
- Total collateral locked
- Protocol treasury balance

## 🔐 Security Features

- ✅ Over-collateralization requirements
- ✅ Automated liquidation mechanism
- ✅ Interest accrual protection
- ✅ Emergency withdrawal function
- ✅ Principal validation checks

## 🏗️ Architecture

The contract implements:

1. **Vault System** - Maps tracking user collateral deposits
2. **Loan Management** - Individual loan tracking with interest calculations
3. **Liquidation Queue** - Historical liquidation event tracking
4. **Fungible Token** - Custom stable token for lending

## 💡 Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR_UNAUTHORIZED | Unauthorized action |
| u101 | ERR_INVALID_AMOUNT | Invalid amount specified |
| u102 | ERR_INSUFFICIENT_COLLATERAL | Not enough collateral |
| u103 | ERR_LOAN_NOT_FOUND | Loan does not exist |
| u104 | ERR_LOAN_ALREADY_EXISTS | Active loan already exists |
| u105 | ERR_UNDERCOLLATERALIZED | Below liquidation threshold |
| u106 | ERR_LOAN_NOT_DUE | Loan term not yet complete |
| u107 | ERR_INSUFFICIENT_BALANCE | Insufficient balance |
| u108 | ERR_VAULT_NOT_FOUND | Vault does not exist |

## 🧪 Testing

Run the test suite:

```bash
clarinet test
```

Check contract validity:

```bash
clarinet check
```

## 📦 Installation

1. Clone the repository
2. Install Clarinet: `brew install clarinet` (macOS) or visit [clarinet docs](https://docs.hiro.so/clarinet)
3. Run `clarinet check` to verify contract compilation

## 🤝 Contributing

Contributions are welcome! Please ensure all tests pass before submitting a PR.

## 📄 License

MIT License

---

Built with ❤️ on Stacks
