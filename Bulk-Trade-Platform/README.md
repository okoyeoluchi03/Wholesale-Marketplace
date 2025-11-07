# Tiered Pricing Marketplace Smart Contract

## Overview

A decentralized marketplace smart contract built on the Stacks blockchain that enables merchants to configure volume-based pricing tiers with automatic discount application. The contract supports real-time inventory tracking, secure payment processing, comprehensive transaction history, and multi-product order capabilities.

## Features

### Core Functionality

- **Product Management**: Create, update, and manage product listings with pricing and inventory
- **Volume-Based Discounts**: Configure tiered pricing rules that automatically apply discounts based on purchase quantity
- **Multi-Product Orders**: Process orders containing multiple different products in a single transaction
- **Inventory Tracking**: Real-time stock management with automatic deductions on purchases
- **Transaction History**: Complete purchase records for all customers
- **Revenue Management**: Track and withdraw accumulated marketplace revenue
- **Administrative Controls**: Marketplace suspension, administrator transfer, and operational management

### Security Features

- Role-based access control with administrator privileges
- Comprehensive input validation on all parameters
- Secure payment processing using STX transfers
- Marketplace suspension capability for emergency situations

## Contract Architecture

### Data Structures

#### Product Catalog
Stores all merchant products with the following attributes:
- Product name (1-64 ASCII characters)
- Price per unit (in microSTX)
- Current inventory count
- Availability status

#### Volume Pricing Rules
Defines discount tiers with:
- Product identifier
- Quantity threshold
- Discount percentage (0-100%)
- Active status flag

#### Purchase History
Records every transaction with:
- Buyer address
- Transaction identifier
- Product purchased
- Quantity and total payment
- Block timestamp
- Applied discount percentage

### Constants and Limits

- **Price Range**: 1 to 1,000,000,000 microSTX
- **Order Quantity**: 1 to 1,000,000 units
- **Product Name Length**: 1 to 64 characters
- **Discount Range**: 0% to 100%
- **Maximum Items Per Order**: 10 products

## Public Functions

### Product Management

#### register-new-product
```clarity
(register-new-product (name (string-ascii 64)) (unit-price uint) (starting-inventory uint))
```
Creates a new product listing in the marketplace.

**Access**: Administrator only  
**Returns**: Product identifier (uint)

#### adjust-product-inventory
```clarity
(adjust-product-inventory (product-id uint) (new-inventory uint))
```
Updates the inventory count for an existing product.

**Access**: Administrator only  
**Returns**: Boolean success indicator

#### revise-product-pricing
```clarity
(revise-product-pricing (product-id uint) (updated-price uint))
```
Changes the price for an existing product.

**Access**: Administrator only  
**Returns**: Boolean success indicator

#### disable-product-listing
```clarity
(disable-product-listing (product-id uint))
```
Removes a product from active marketplace listings.

**Access**: Administrator only  
**Returns**: Boolean success indicator

### Discount Configuration

#### configure-volume-discount
```clarity
(configure-volume-discount (product-id uint) (quantity-threshold uint) (discount-percentage uint))
```
Sets up a volume-based discount tier for a specific product and quantity threshold.

**Access**: Administrator only  
**Returns**: Boolean success indicator

#### remove-volume-discount
```clarity
(remove-volume-discount (product-id uint) (quantity-threshold uint))
```
Deletes an existing volume discount configuration.

**Access**: Administrator only  
**Returns**: Boolean success indicator

### Purchase Operations

#### execute-product-purchase
```clarity
(execute-product-purchase (product-id uint) (quantity uint))
```
Processes a single product purchase with automatic discount calculation and application.

**Access**: Any user  
**Returns**: Transaction details including discount applied and remaining inventory

#### execute-multi-product-order
```clarity
(execute-multi-product-order (order-entries (list 10 { product-identifier: uint, quantity: uint })))
```
Processes multiple products in a single consolidated transaction.

**Access**: Any user  
**Returns**: Order summary with total payment and individual item details

### Administrative Functions

#### reassign-platform-administrator
```clarity
(reassign-platform-administrator (new-administrator principal))
```
Transfers contract administration to a new address.

**Access**: Current administrator only  
**Returns**: Boolean success indicator

#### suspend-marketplace-operations
```clarity
(suspend-marketplace-operations)
```
Temporarily halts all marketplace transactions.

**Access**: Administrator only  
**Returns**: Boolean success indicator

#### reactivate-marketplace-operations
```clarity
(reactivate-marketplace-operations)
```
Resumes normal marketplace operations.

**Access**: Administrator only  
**Returns**: Boolean success indicator

#### transfer-platform-revenue
```clarity
(transfer-platform-revenue (withdrawal-amount uint))
```
Withdraws accumulated revenue from the marketplace.

**Access**: Administrator only  
**Returns**: Boolean success indicator

## Read-Only Functions

#### fetch-product-details
```clarity
(fetch-product-details (product-id uint))
```
Retrieves complete information about a specific product.

**Returns**: Product details or none

#### lookup-discount-tier
```clarity
(lookup-discount-tier (product-id uint) (quantity uint))
```
Finds the applicable discount for a product at a given quantity.

**Returns**: Discount information including percentage and active status

#### compute-order-cost
```clarity
(compute-order-cost (product-id uint) (quantity uint))
```
Calculates the total cost for an order including applicable discounts.

**Returns**: Detailed pricing breakdown with subtotal and final amount

#### fetch-purchase-record
```clarity
(fetch-purchase-record (purchase-id uint))
```
Retrieves a specific purchase record for the calling user.

**Returns**: Transaction details or none

#### fetch-platform-administrator
```clarity
(fetch-platform-administrator)
```
Returns the current administrator address.

**Returns**: Principal address

#### fetch-marketplace-analytics
```clarity
(fetch-marketplace-analytics)
```
Provides comprehensive marketplace statistics.

**Returns**: Revenue, transaction count, operational status, and identifier counters

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-UNAUTHORIZED-ACCESS | Caller lacks required permissions |
| u101 | ERR-PRODUCT-EXISTS | Product already exists |
| u102 | ERR-PRODUCT-MISSING | Product not found |
| u103 | ERR-DISCOUNT-TIER-INVALID | Invalid discount configuration |
| u104 | ERR-PRICE-INVALID | Price outside acceptable range |
| u105 | ERR-PAYMENT-INSUFFICIENT | Insufficient funds for purchase |
| u106 | ERR-QUANTITY-INVALID | Order quantity outside limits |
| u107 | ERR-TRANSACTION-EXECUTION-FAILED | Transaction processing failed |
| u108 | ERR-MARKETPLACE-SUSPENDED | Marketplace operations suspended |
| u109 | ERR-ORDER-EMPTY | Order contains no items |
| u110 | ERR-OWNERSHIP-TRANSFER-INVALID | Invalid administrator transfer |
| u111 | ERR-PRODUCT-NAME-INVALID | Product name fails validation |
| u112 | ERR-STOCK-INSUFFICIENT | Not enough inventory available |
| u113 | ERR-PRODUCT-INACTIVE | Product not available for sale |
| u114 | ERR-DISCOUNT-UNCONFIGURED | Discount not configured |
| u115 | ERR-REVENUE-EXCEEDS-BALANCE | Withdrawal exceeds available revenue |
| u116 | ERR-ORDER-SIZE-EXCEEDED | Too many items in order |
| u117 | ERR-PARAMETER-INVALID | Invalid parameter provided |

## Usage Examples

### Creating a Product
```clarity
(contract-call? .marketplace register-new-product "Premium Widget" u1000000 u100)
```

### Setting Up Volume Discounts
```clarity
;; 10% discount for orders of 10 or more
(contract-call? .marketplace configure-volume-discount u1 u10 u10)

;; 20% discount for orders of 50 or more
(contract-call? .marketplace configure-volume-discount u1 u50 u20)
```

### Making a Purchase
```clarity
(contract-call? .marketplace execute-product-purchase u1 u15)
```

### Multi-Product Order
```clarity
(contract-call? .marketplace execute-multi-product-order 
  (list 
    { product-identifier: u1, quantity: u10 }
    { product-identifier: u2, quantity: u5 }
  )
)
```