# HostStack

A decentralized hospitality invoicing protocol built on the Stacks blockchain for hotels and restaurants, featuring split billing capabilities and group reservation management.

## Overview

HostStack provides a transparent, blockchain-based solution for hospitality businesses to manage invoices, handle group reservations, and facilitate split billing among multiple participants. The protocol ensures secure payment processing and maintains an immutable record of all transactions.

## Features

- **Business Registration**: Hotels and restaurants can register on the platform with business type identification
- **Group Reservation Management**: Create and manage group reservations with participant tracking
- **Invoice Creation**: Generate invoices with optional reservation association
- **Split Billing**: Assign specific amounts to individual participants for shared expenses
- **Flexible Payment Options**: Support for both full invoice payment and partial split bill payments
- **Participant Management**: Add participants to reservations and track their payment status
- **Status Tracking**: Monitor invoice and reservation states (pending, open, closed, paid, completed)
- **Transparent Records**: All transactions and reservations recorded on the Stacks blockchain

## Technical Specifications

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Clarity Version**: 3
- **Contract Version**: 1.0.0
- **Token Standard**: STX (native Stacks token for payments)

### Data Structures

#### Invoices
- Business principal
- Total amount and paid amount
- Status tracking
- Optional reservation association
- Creation timestamp
- Description field

#### Reservations
- Business and organizer principals
- Participant count tracking
- Status management (open/closed)
- Creation timestamp
- Reservation name

#### Split Bills
- Per-participant amount allocation
- Payment tracking
- Individual payment status

#### Businesses
- Business name and type
- Active status
- Registration timestamp

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v14 or higher)
- [Git](https://git-scm.com/)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd HostStack
```

2. Navigate to the contract directory:
```bash
cd HostStack_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run Clarinet console:
```bash
clarinet console
```

5. Run tests:
```bash
clarinet test
```

## Usage Examples

### Registering a Business

```clarity
(contract-call? .HostStack register-business u"Grand Hotel" "hotel")
```

### Creating a Group Reservation

```clarity
(contract-call? .HostStack create-reservation u"Corporate Event - Team Building")
```

### Adding Participants to a Reservation

```clarity
(contract-call? .HostStack join-reservation u1 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Creating an Invoice

```clarity
;; Invoice without reservation
(contract-call? .HostStack create-invoice u1000000 u"Room Service" none)

;; Invoice with reservation
(contract-call? .HostStack create-invoice u5000000 u"Conference Room Booking" (some u1))
```

### Assigning Split Bills

```clarity
(contract-call? .HostStack assign-split-bill u1 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u250000)
```

### Paying a Split Bill

```clarity
(contract-call? .HostStack pay-split-bill u1 u250000)
```

### Paying a Full Invoice

```clarity
(contract-call? .HostStack pay-invoice u1)
```

### Closing a Reservation

```clarity
(contract-call? .HostStack close-reservation u1)
```

### Completing an Invoice

```clarity
(contract-call? .HostStack complete-invoice u1)
```

## Contract Functions Documentation

### Read-Only Functions

#### get-invoice
```clarity
(define-read-only (get-invoice (invoice-id uint)))
```
Returns invoice details for the specified invoice ID.

#### get-reservation
```clarity
(define-read-only (get-reservation (reservation-id uint)))
```
Returns reservation details for the specified reservation ID.

#### get-participant-info
```clarity
(define-read-only (get-participant-info (reservation-id uint) (participant principal)))
```
Returns participant information for a specific reservation.

#### get-split-bill
```clarity
(define-read-only (get-split-bill (invoice-id uint) (participant principal)))
```
Returns split bill details for a participant on a specific invoice.

#### get-business
```clarity
(define-read-only (get-business (business principal)))
```
Returns business registration details.

#### get-invoice-nonce
```clarity
(define-read-only (get-invoice-nonce))
```
Returns the current invoice counter.

#### get-reservation-nonce
```clarity
(define-read-only (get-reservation-nonce))
```
Returns the current reservation counter.

#### is-reservation-participant
```clarity
(define-read-only (is-reservation-participant (reservation-id uint) (participant principal)))
```
Checks if a principal is an active participant in a reservation.

### Public Functions

#### register-business
```clarity
(define-public (register-business (name (string-utf8 100)) (business-type (string-ascii 20))))
```
Registers a new hospitality business on the platform.

**Parameters:**
- `name`: Business name (UTF-8 string, max 100 characters)
- `business-type`: Type of business (ASCII string, max 20 characters, e.g., "hotel", "restaurant")

**Returns:** `(ok true)` on success

**Errors:**
- `err-already-exists` (u103): Business already registered

#### create-reservation
```clarity
(define-public (create-reservation (name (string-utf8 100))))
```
Creates a new group reservation. Only registered businesses can create reservations.

**Parameters:**
- `name`: Reservation name (UTF-8string, max 100 characters)

**Returns:** `(ok reservation-id)` on success

**Errors:**
- `err-unauthorized` (u102): Caller is not a registered business

#### join-reservation
```clarity
(define-public (join-reservation (reservation-id uint) (participant principal)))
```
Adds a participant to an open reservation.

**Parameters:**
- `reservation-id`: ID of the reservation
- `participant`: Principal address to add

**Returns:** `(ok true)` on success

**Errors:**
- `err-not-found` (u101): Reservation does not exist
- `err-unauthorized` (u102): Caller is neither the business nor the participant
- `err-reservation-closed` (u108): Reservation is closed
- `err-already-exists` (u103): Participant already joined

#### close-reservation
```clarity
(define-public (close-reservation (reservation-id uint)))
```
Closes a reservation, preventing new participants from joining.

**Parameters:**
- `reservation-id`: ID of the reservation to close

**Returns:** `(ok true)` on success

**Errors:**
- `err-not-found` (u101): Reservation does not exist
- `err-unauthorized` (u102): Caller is not the business owner
- `err-already-paid` (u105): Reservation already closed

#### create-invoice
```clarity
(define-public (create-invoice (total-amount uint) (description (string-utf8 256)) (reservation-id (optional uint))))
```
Creates a new invoice, optionally associated with a reservation.

**Parameters:**
- `total-amount`: Total invoice amount in micro-STX
- `description`: Invoice description (UTF-8 string, max 256 characters)
- `reservation-id`: Optional reservation ID to associate

**Returns:** `(ok invoice-id)` on success

**Errors:**
- `err-unauthorized` (u102): Caller is not a registered business
- `err-invalid-amount` (u104): Amount is zero or invalid
- `err-not-found` (u101): Reservation does not exist (if provided)

#### assign-split-bill
```clarity
(define-public (assign-split-bill (invoice-id uint) (participant principal) (amount uint)))
```
Assigns a specific amount of an invoice to a participant.

**Parameters:**
- `invoice-id`: ID of the invoice
- `participant`: Principal address to assign the bill to
- `amount`: Amount owed in micro-STX

**Returns:** `(ok true)` on success

**Errors:**
- `err-not-found` (u101): Invoice does not exist
- `err-unauthorized` (u102): Caller is not the business owner
- `err-invalid-amount` (u104): Amount is zero or invalid
- `err-not-participant` (u107): Participant not in associated reservation

#### pay-split-bill
```clarity
(define-public (pay-split-bill (invoice-id uint) (amount uint)))
```
Pays a participant's portion of a split bill.

**Parameters:**
- `invoice-id`: ID of the invoice
- `amount`: Amount to pay in micro-STX (must be >= amount owed)

**Returns:** `(ok true)` on success

**Errors:**
- `err-not-found` (u101): Invoice or split bill assignment does not exist
- `err-already-paid` (u105): Split bill already paid
- `err-invalid-amount` (u104): Amount less than owed

#### pay-invoice
```clarity
(define-public (pay-invoice (invoice-id uint)))
```
Pays the remaining balance of an invoice in full.

**Parameters:**
- `invoice-id`: ID of the invoice to pay

**Returns:** `(ok true)` on success

**Errors:**
- `err-not-found` (u101): Invoice does not exist
- `err-already-paid` (u105): Invoice already fully paid
- `err-invalid-amount` (u104): No amount due

#### complete-invoice
```clarity
(define-public (complete-invoice (invoice-id uint)))
```
Marks a fully paid invoice as completed. Only callable by the business owner.

**Parameters:**
- `invoice-id`: ID of the invoice to complete

**Returns:** `(ok true)` on success

**Errors:**
- `err-not-found` (u101): Invoice does not exist
- `err-unauthorized` (u102): Caller is not the business owner
- `err-invalid-amount` (u104): Invoice not fully paid

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Operation requires contract owner |
| u101 | err-not-found | Resource not found |
| u102 | err-unauthorized | Unauthorized access |
| u103 | err-already-exists | Resource already exists |
| u104 | err-invalid-amount | Invalid amount provided |
| u105 | err-already-paid | Already paid or completed |
| u106 | err-invalid-split | Invalid split configuration |
| u107 | err-not-participant | Not a reservation participant |
| u108 | err-reservation-closed | Reservation is closed |

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `HostStack_contract/settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p testnet
```

### Mainnet Deployment

1. Configure your mainnet settings in `HostStack_contract/settings/Mainnet.toml`

2. Ensure you have sufficient STX for deployment fees

3. Deploy using Clarinet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply -p mainnet
```

### Post-Deployment

After deployment, note the contract address for integration:
```
<deployer-address>.HostStack
```

## Security Notes

### Access Control
- Only registered businesses can create reservations and invoices
- Only business owners can assign split bills and complete invoices
- Participants can only pay their own assigned split bills
- Reservation closure is restricted to the creating business

### Payment Safety
- All STX transfers are processed using the secure `stx-transfer?` function
- Payments require exact or greater amounts for split bills
- Double-payment prevention through status checks
- Invoice completion requires full payment verification

### Data Validation
- Amount validation prevents zero or negative values
- Reservation association validation before invoice creation
- Participant verification for split bill assignments
- Status checks prevent operations on closed/completed resources

### Best Practices

1. **Always verify reservation status** before adding participants or creating associated invoices
2. **Validate participant lists** before assigning split bills
3. **Check payment status** before attempting to pay again
4. **Close reservations** once all participants have joined to prevent unauthorized additions
5. **Complete invoices** only after verifying all payments received
6. **Monitor blockchain confirmations** for payment transactions
7. **Maintain off-chain records** as a backup to blockchain data
8. **Test thoroughly** on testnet before mainnet deployment

### Known Limitations

- No refund mechanism implemented (payments are final)
- Split bill amounts are not automatically validated against invoice total
- No automatic invoice completion when fully paid via split bills
- Participant removal from reservations is not supported
- Business deregistration is not implemented

## Development

### Project Structure
```
HostStack/
├── HostStack_contract/
│   ├── contracts/
│   │   └── HostStack.clar
│   ├── settings/
│   │   ├── Devnet.toml
│   │   ├── Testnet.toml
│   │   └── Mainnet.toml
│   ├── Clarinet.toml
│   ├── package.json
│   └── tsconfig.json
└── README.md
```

### Testing

Create test files in `HostStack_contract/tests/` directory and run:
```bash
clarinet test
```

### Local Development

Start a local Clarinet console for interactive testing:
```bash
clarinet console
```

## License

This project is available for use under standard open source licensing terms.

## Contributing

Contributions are welcome. Please ensure all tests pass and follow the existing code style.

## Support

For issues, questions, or contributions, please refer to the project repository.

---

Built with Clarity on the Stacks blockchain.
