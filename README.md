# StreamPay

StreamPay is a real-time invoice payment streaming protocol built on the Stacks blockchain that enables continuous settlement and micro-payment support. The protocol allows users to create payment streams that settle over time, facilitating real-time fund transfers between parties with per-block granularity.

## Overview

Traditional payment systems require full upfront payment or scheduled installments. StreamPay introduces a novel approach where payments flow continuously over time, calculated per blockchain block. This enables use cases such as:

- Real-time salary payments
- Subscription services with continuous billing
- Escrow services with gradual release
- Invoice payments with automated streaming
- Freelance work compensation tied to time

## Features

- **Continuous Payment Streams**: Create payment streams that distribute funds continuously over a specified duration
- **Block-Based Settlement**: Payments are calculated per Stacks block, providing precise time-based distribution
- **Flexible Withdrawals**: Recipients can withdraw available funds at any time without waiting for the stream to complete
- **Stream Cancellation**: Senders can cancel active streams, with earned funds going to recipients and remaining funds returned
- **Invoice Integration**: Optional invoice ID tracking for accounting and reconciliation purposes
- **Batch Operations**: Withdraw from multiple streams in a single transaction
- **Real-Time Balance Tracking**: Query withdrawable amounts, stream progress, and balances at any time
- **User Stream Management**: Track all streams associated with a user address

## Technical Specifications

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity 2
- **Epoch**: 2.5
- **Maximum Streams per User**: 100
- **Maximum Batch Withdrawal**: 10 streams per transaction
- **Payment Token**: STX (native Stacks token)

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Smart contract development tool
- [Stacks CLI](https://docs.stacks.co/docs/write-smart-contracts/cli-wallet-quickstart) - For contract deployment
- Node.js (optional, for testing and scripting)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd StreamPay
```

2. Install Clarinet (if not already installed):
```bash
# macOS/Linux
curl -L https://github.com/hirosystems/clarinet/releases/latest/download/clarinet-linux-x64.tar.gz | tar xz
sudo mv clarinet /usr/local/bin/

# Or use Homebrew on macOS
brew install clarinet
```

3. Verify the installation:
```bash
cd StreamPay_contract
clarinet --version
```

4. Check the contract:
```bash
clarinet check
```

## Usage Examples

### Creating a Payment Stream

Create a new payment stream to send 1000 STX over 1000 blocks (approximately 7 days):

```clarity
(contract-call? .StreamPay create-stream
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; recipient
    u1000000000                                    ;; 1000 STX (in microSTX)
    u1000                                          ;; duration in blocks
    (some "INV-2024-001")                         ;; optional invoice ID
)
```

### Withdrawing from a Stream

Recipients can withdraw their earned funds at any time:

```clarity
(contract-call? .StreamPay withdraw-from-stream
    u0  ;; stream-id
)
```

### Canceling a Stream

Senders can cancel an active stream, distributing earned funds to the recipient and returning the remainder:

```clarity
(contract-call? .StreamPay cancel-stream
    u0  ;; stream-id
)
```

### Batch Withdrawal

Withdraw from multiple streams in a single transaction:

```clarity
(contract-call? .StreamPay batch-withdraw
    (list u0 u1 u2)  ;; list of stream-ids
)
```

### Checking Stream Details

Query stream information:

```clarity
;; Get full stream details
(contract-call? .StreamPay get-stream u0)

;; Get withdrawable amount
(contract-call? .StreamPay get-withdrawable-amount u0)

;; Get stream progress (0-100)
(contract-call? .StreamPay get-stream-progress u0)

;; Get remaining balance
(contract-call? .StreamPay get-stream-balance u0)

;; Check if stream is complete
(contract-call? .StreamPay is-stream-complete u0)

;; Get all streams for a user
(contract-call? .StreamPay get-user-streams 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

## Contract Functions Documentation

### Public Functions

#### `create-stream`

Creates a new payment stream.

**Parameters:**
- `recipient` (principal): Address that will receive the streamed payments
- `total-amount` (uint): Total amount of STX to stream (in microSTX)
- `duration-blocks` (uint): Number of blocks over which to stream the payment
- `invoice-id` (optional string-ascii 64): Optional invoice identifier for tracking

**Returns:** `(response uint uint)` - Stream ID on success

**Validations:**
- Recipient cannot be the sender
- Total amount must be greater than 0
- Duration must be greater than 0
- Sender must have sufficient STX balance

**Example:**
```clarity
(create-stream 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u1000000000 u1000 (some "INV-001"))
```

#### `withdraw-from-stream`

Allows the recipient to withdraw earned funds from a stream.

**Parameters:**
- `stream-id` (uint): The ID of the stream to withdraw from

**Returns:** `(response uint uint)` - Amount withdrawn on success

**Validations:**
- Only the stream recipient can withdraw
- Stream must be active
- Withdrawable amount must be greater than 0

**Example:**
```clarity
(withdraw-from-stream u0)
```

#### `cancel-stream`

Cancels an active stream, distributing earned funds to the recipient and returning remaining funds to the sender.

**Parameters:**
- `stream-id` (uint): The ID of the stream to cancel

**Returns:** `(response {withdrawn: uint, returned: uint} uint)` - Amounts distributed on success

**Validations:**
- Only the stream sender can cancel
- Stream must be active

**Example:**
```clarity
(cancel-stream u0)
```

#### `batch-withdraw`

Withdraws from multiple streams in a single transaction.

**Parameters:**
- `stream-ids` (list 10 uint): List of stream IDs to withdraw from (max 10)

**Returns:** `(response (list) uint)` - Results for each stream

**Example:**
```clarity
(batch-withdraw (list u0 u1 u2))
```

### Read-Only Functions

#### `get-stream`

Retrieves full details of a stream.

**Parameters:**
- `stream-id` (uint): The stream ID

**Returns:** Stream data including sender, recipient, amounts, blocks, rate, status, and invoice ID

#### `get-withdrawable-amount`

Calculates the amount available for withdrawal based on elapsed blocks.

**Parameters:**
- `stream-id` (uint): The stream ID

**Returns:** `(response uint uint)` - Withdrawable amount in microSTX

#### `get-stream-progress`

Returns the completion percentage of a stream (0-100).

**Parameters:**
- `stream-id` (uint): The stream ID

**Returns:** `(response uint uint)` - Progress percentage

#### `get-user-streams`

Gets all stream IDs associated with a user address.

**Parameters:**
- `user` (principal): The user address

**Returns:** `(response (list 100 uint) uint)` - List of stream IDs

#### `get-stream-count`

Returns the total number of streams created.

**Returns:** `(response uint uint)` - Total stream count

#### `get-stream-balance`

Gets the remaining balance of a stream (total minus withdrawn).

**Parameters:**
- `stream-id` (uint): The stream ID

**Returns:** `(response uint uint)` - Remaining balance in microSTX

#### `is-stream-complete`

Checks if a stream has reached its end block.

**Parameters:**
- `stream-id` (uint): The stream ID

**Returns:** `(response bool uint)` - True if complete, false otherwise

## Deployment Guide

### Local Development (Devnet)

1. Start the Clarinet console:
```bash
cd StreamPay_contract
clarinet console
```

2. Test contract functions in the console:
```clarity
(contract-call? .StreamPay create-stream 'ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5 u1000000 u100 none)
```

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p testnet
```

3. Verify deployment:
```bash
stx get-contract-info <contract-address>.StreamPay --testnet
```

### Mainnet Deployment

1. Audit the contract thoroughly (consider professional audit services)

2. Configure mainnet settings in `settings/Mainnet.toml`

3. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply -p mainnet
```

4. Verify and publish contract source:
```bash
stx get-contract-info <contract-address>.StreamPay --mainnet
```

## Error Codes

The contract uses the following error codes:

- `u100` - ERR-NOT-AUTHORIZED: Caller is not authorized to perform this action
- `u101` - ERR-STREAM-NOT-FOUND: Stream ID does not exist
- `u102` - ERR-STREAM-ALREADY-EXISTS: Stream with this ID already exists
- `u103` - ERR-INVALID-AMOUNT: Amount is invalid (zero or negative)
- `u104` - ERR-INVALID-DURATION: Duration is invalid (zero or negative)
- `u105` - ERR-STREAM-ENDED: Stream has already ended
- `u106` - ERR-INSUFFICIENT-BALANCE: Sender has insufficient STX balance
- `u107` - ERR-STREAM-NOT-ACTIVE: Stream is not active (cancelled or completed)
- `u108` - ERR-ALREADY-CANCELLED: Stream has already been cancelled
- `u109` - ERR-INVALID-RECIPIENT: Recipient address is invalid (cannot be sender)

## Security Considerations

### Auditing

Before deploying to mainnet, consider:
- Professional smart contract audit
- Formal verification of critical functions
- Extensive testnet testing with real-world scenarios
- Community review and feedback period

### Best Practices

1. **Precision Loss**: The contract calculates `rate-per-block` using integer division. For very small amounts or long durations, precision loss may occur. Consider minimum stream amounts.

2. **Front-Running**: Withdrawal transactions can be front-run. This is generally not a critical issue as recipients can only withdraw their earned funds.

3. **Block Time Variations**: Stacks block times may vary. Plan stream durations accordingly, noting that blocks average approximately 10 minutes.

4. **Gas Costs**: Batch operations consume more gas. Test with realistic scenarios to ensure transactions complete within gas limits.

5. **Stream Limits**: Users can have a maximum of 100 active streams. Monitor this limit in user interfaces.

6. **Contract Balance**: The contract holds STX for all active streams. Ensure proper access controls (currently only recipients can withdraw their specific streams).

### Known Limitations

- Streams cannot be paused and resumed (only cancelled)
- Rate precision is limited to integer division (no fractional microSTX per block)
- Maximum 100 streams per user due to list size constraints
- Batch withdrawal limited to 10 streams per transaction
- Invoice IDs are optional and not validated (ensure proper formatting in your application)

## Use Cases

### Salary Streaming

Employers can create streams for employee salaries that vest continuously:
```clarity
;; Stream $5000/month salary (assuming ~4320 blocks/month)
(create-stream 'ST1... u5000000000 u4320 (some "SALARY-JAN-2024"))
```

### Subscription Services

Service providers can set up continuous subscription payments:
```clarity
;; Stream $10/month subscription
(create-stream 'ST1... u10000000 u4320 (some "SUB-PREMIUM-2024"))
```

### Escrow with Gradual Release

Project-based payments can be streamed over the project duration:
```clarity
;; Stream $20000 over 3 months for project work
(create-stream 'ST1... u20000000000 u12960 (some "PROJECT-ABC"))
```

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request with detailed description

## License

[Add your license information here]

## Support

For questions, issues, or feature requests:
- Open an issue on GitHub
- Review existing documentation
- Check Clarity language documentation: https://docs.stacks.co/clarity

## Acknowledgments

Built with Clarity on the Stacks blockchain, leveraging Bitcoin's security for smart contract execution.
