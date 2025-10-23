# Salary Stabilizer Smart Contract

A Clarity smart contract built on the Stacks blockchain that enables Web3 companies to offer employees the ability to hedge their STX-denominated salaries against cryptocurrency volatility, ensuring predictable take-home value in USD terms.

## Overview

The Salary Stabilizer contract provides a hedging mechanism where employees can lock in the USD value of their STX salary payments. When the hedge matures, employees receive either their original STX amount (if STX price increased) or additional STX tokens (if STX price decreased) to maintain the locked-in USD value.

## Features

- **Company Registration**: Web3 companies can register and manage employee salary hedges
- **Employee Management**: Companies can register employees with USD-denominated salaries
- **Hedge Creation**: Employees can create hedges to protect against STX price volatility
- **Automatic Settlement**: Smart settlement logic ensures employees maintain their USD value
- **Transparent Pricing**: On-chain STX/USD price tracking
- **Fund Management**: Companies can deposit and withdraw funds as needed

## Architecture

### Data Structures

**Companies Map**
- Company name
- Active status
- Total amount hedged

**Employees Map**
- Associated company
- Monthly salary in USD (cents)
- Active status

**Hedges Map**
- Employee address
- STX locked amount
- USD value locked
- Lock price (STX/USD)
- Creation and expiration blocks
- Settlement status

**Company Deposits**
- Tracks STX balance for each company

## Core Functions

### Administrative Functions

#### `update-stx-price`
```clarity
(update-stx-price (new-price uint))
```
Updates the STX/USD price oracle. Only callable by contract owner.
- **Parameter**: `new-price` - Price in cents (e.g., 100000 = $1.00)
- **Returns**: `(ok true)` on success

### Company Functions

#### `register-company`
```clarity
(register-company (name (string-ascii 50)))
```
Registers a new company on the platform.
- **Parameter**: `name` - Company name (max 50 characters)
- **Returns**: `(ok true)` on success

#### `deposit-funds`
```clarity
(deposit-funds (amount uint))
```
Deposits STX tokens to fund employee hedges.
- **Parameter**: `amount` - Amount of STX in microSTX (1 STX = 1,000,000 microSTX)
- **Returns**: `(ok true)` on success

#### `register-employee`
```clarity
(register-employee (employee principal) (salary-usd uint))
```
Registers an employee with their USD-denominated salary.
- **Parameters**: 
  - `employee` - Employee's Stacks address
  - `salary-usd` - Monthly salary in cents
- **Returns**: `(ok true)` on success

#### `withdraw-company-funds`
```clarity
(withdraw-company-funds (amount uint))
```
Withdraws unused STX from company deposit.
- **Parameter**: `amount` - Amount to withdraw in microSTX
- **Returns**: `(ok true)` on success

### Employee Functions

#### `create-hedge`
```clarity
(create-hedge (usd-value uint) (duration uint))
```
Creates a new salary hedge for the calling employee.
- **Parameters**:
  - `usd-value` - USD amount to hedge in cents
  - `duration` - Duration in blocks before settlement is allowed
- **Returns**: `(ok hedge-id)` - The ID of the created hedge

#### `settle-hedge`
```clarity
(settle-hedge (hedge-id uint))
```
Settles a mature hedge and pays out the employee.
- **Parameter**: `hedge-id` - The ID of the hedge to settle
- **Returns**: `(ok payout-amount)` - The amount of STX paid out

### Read-Only Functions

#### `get-stx-price`
Returns the current STX/USD price in cents.

#### `get-company`
Returns company information for a given principal.

#### `get-employee`
Returns employee information for a given principal.

#### `get-hedge`
Returns hedge details for a given hedge ID.

#### `get-company-balance`
Returns the STX balance for a company.

#### `calculate-stx-amount`
Calculates how much STX equals a given USD amount at current price.

#### `calculate-usd-value`
Calculates the USD value of a given STX amount at current price.

## Settlement Logic

The hedge settlement follows this logic:

1. **Price Increased**: If STX/USD price increased since hedge creation, employee receives the original locked STX amount
2. **Price Decreased**: If STX/USD price decreased, employee receives additional STX to maintain the locked USD value
3. **No Change**: If price is the same, employee receives the original locked amount

This ensures employees always receive at least their locked USD value, protecting against downside volatility while allowing upside participation.

## Usage Example

### For Companies

1. Register your company:
```clarity
(contract-call? .salary-stabilizer register-company "My Web3 Company")
```

2. Deposit STX funds:
```clarity
(contract-call? .salary-stabilizer deposit-funds u10000000000) ;; 10,000 STX
```

3. Register an employee:
```clarity
(contract-call? .salary-stabilizer register-employee 'SP2...' u500000) ;; $5,000/month
```

### For Employees

1. Create a hedge for your monthly salary:
```clarity
(contract-call? .salary-stabilizer create-hedge u500000 u4320) ;; $5,000 for ~30 days
```

2. After the hedge expires, settle it:
```clarity
(contract-call? .salary-stabilizer settle-hedge u1)
```

## Error Codes

- `u100` - Owner only operation
- `u101` - Entity not found
- `u102` - Entity already exists
- `u103` - Insufficient balance
- `u104` - Unauthorized operation
- `u105` - Invalid amount
- `u106` - Hedge expired
- `u107` - Hedge not ready for settlement

## Price Oracle

The contract uses a simple owner-controlled price oracle. For production deployments, consider integrating with:

- **Pyth Network**: Decentralized price feeds
- **RedStone**: Modular oracle infrastructure
- **Chainlink**: Industry-standard oracle solution

The price should be updated regularly (recommended: every hour or more frequently) to ensure accurate hedging.

## Security Considerations

1. **Price Oracle**: Current implementation uses a centralized price feed. Consider multi-oracle aggregation for production
2. **Access Control**: Only registered employees can create hedges
3. **Fund Management**: Companies can only withdraw funds not locked in active hedges
4. **Settlement Timing**: Hedges can only be settled after expiration block height

## Deployment

### Prerequisites
- Clarinet installed
- Stacks wallet with STX for deployment

### Steps

1. Clone the repository
2. Run tests:
```bash
clarinet test
```

3. Deploy to testnet:
```bash
clarinet deploy --testnet
```

4. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

## Testing

Run the test suite:
```bash
clarinet test
```

Run contract checks:
```bash
clarinet check
```

## Block Time Considerations

Stacks blockchain produces blocks approximately every 10 minutes. When setting hedge durations:
- 144 blocks ≈ 1 day
- 1,008 blocks ≈ 1 week
- 4,320 blocks ≈ 30 days

## Gas Optimization

The contract is optimized for gas efficiency:
- Minimal storage reads/writes
- Efficient calculation functions
- Batched operations where possible

## Future Enhancements

Potential improvements for future versions:
- Multi-currency support (BTC, ETH, etc.)
- Automated price oracle integration
- Partial hedge settlements
- Emergency pause functionality
- Governance token for protocol decisions
- Fee mechanism for protocol sustainability
- Advanced hedging strategies (collars, spreads)

## License

MIT License

## Support

For issues, questions, or contributions, please open an issue on the project repository.

## Disclaimer

This smart contract is provided as-is. Users should conduct their own security audits before deploying to mainnet with real funds. Cryptocurrency investments carry risk, and past performance does not guarantee future results.