# Peer-to-Peer Marketplace with Escrow Contract

A decentralized marketplace smart contract built on Stacks blockchain that enables direct buyer-seller transactions with built-in escrow protection, automated dispute handling, product ratings, and transparent fee collection.

## Overview

This smart contract eliminates traditional intermediaries while ensuring secure fund custody and transaction integrity through blockchain-based escrow mechanisms. Vendors can list products, buyers can purchase with automatic fund locking, and the platform handles fee collection and dispute resolution.

## Key Features

- **Trustless Escrow System**: Funds are held in escrow until order fulfillment
- **Vendor Management**: Create and manage product listings with inventory tracking
- **Customer Protection**: Cancel orders, request refunds within designated windows
- **Rating System**: Submit reviews and ratings for purchased products
- **Platform Governance**: Configurable fees, pause/unpause functionality
- **Transparent Fee Collection**: Automated fee calculation and withdrawal

## System Parameters

- Maximum listings per vendor: 100
- Maximum purchases per customer: 500
- Maximum platform commission: 10% (1000 basis points)
- Refund window: 100 blocks after order completion
- Rating range: 1-5 stars
- Default platform fee: 2.5% (250 basis points)

## Core Functions

### Vendor Functions

**create-listing**
```clarity
(create-listing name description price stock)
```
Creates a new product listing with specified details. Returns the listing ID.

**update-stock**
```clarity
(update-stock listing-id new-stock)
```
Updates the available stock quantity for a listing.

**update-price**
```clarity
(update-price listing-id new-price)
```
Modifies the price of an existing listing.

**deactivate-listing / activate-listing**
```clarity
(deactivate-listing listing-id)
(activate-listing listing-id)
```
Temporarily disable or re-enable a product listing.

**fulfill-order**
```clarity
(fulfill-order purchase-id)
```
Marks an order as fulfilled and releases escrowed funds to the vendor (minus platform fee).

### Customer Functions

**place-order**
```clarity
(place-order listing-id quantity shipping-address)
```
Creates a purchase order and locks funds in escrow. Returns the purchase ID.

**cancel-order**
```clarity
(cancel-order purchase-id)
```
Cancels a pending order and returns funds to the customer.

**request-refund**
```clarity
(request-refund purchase-id)
```
Requests a refund for a fulfilled order within the refund window.

**submit-review**
```clarity
(submit-review listing-id score comment)
```
Submits a rating (1-5) and review comment for a purchased product.

### Platform Owner Functions

**set-fee-rate**
```clarity
(set-fee-rate new-rate)
```
Updates the platform commission rate (in basis points).

**pause-platform / unpause-platform**
```clarity
(pause-platform)
(unpause-platform)
```
Pauses or resumes all marketplace operations.

**withdraw-fees**
```clarity
(withdraw-fees)
```
Withdraws accumulated platform fees to the owner's address.

**admin-cancel-order**
```clarity
(admin-cancel-order purchase-id)
```
Administrative function to cancel any pending order and refund the customer.

## Read-Only Functions

- `get-listing`: Retrieve listing details by ID
- `get-purchase`: Retrieve purchase details by ID
- `get-customer-history`: Get all purchase IDs for a customer
- `get-vendor-inventory`: Get all listing IDs for a vendor
- `get-fee-rate`: Current platform fee rate
- `get-total-fees`: Total accumulated platform fees
- `is-platform-active`: Platform operational status
- `get-review`: Retrieve a specific product review
- `get-next-listing-id`: Next available listing identifier
- `get-next-purchase-id`: Next available purchase identifier

## Order Lifecycle

1. **Listing Creation**: Vendor creates product listing with price and stock
2. **Order Placement**: Customer places order, funds locked in escrow
3. **Order Fulfillment**: Vendor fulfills order, receives payment minus fee
4. **Review Submission**: Customer can rate and review the product
5. **Optional Refund**: Customer can request refund within 100 blocks of fulfillment

## Error Codes

- `u100`: Not authorized
- `u101`: Invalid price (must be greater than 0)
- `u102`: Invalid quantity
- `u103`: Listing not found
- `u104`: Purchase not found
- `u105`: Insufficient balance
- `u106`: Out of stock
- `u107`: Already completed
- `u108`: Already cancelled
- `u109`: Forbidden action
- `u110`: Invalid status
- `u115`: Marketplace paused
- `u116`: Invalid commission rate
- `u117`: Storage limit exceeded
- `u118`: No fees to withdraw
- `u120`: Listing disabled
- `u121`: Refund window expired

## Security Features

- Owner authorization checks for administrative functions
- Ownership verification for listing and purchase modifications
- Platform pause mechanism for emergency situations
- Escrow-based fund custody preventing unauthorized access
- Refund window limits to prevent abuse
- Stock validation to prevent overselling
- Balance checks before fund transfers

## Fee Structure

Fees are calculated in basis points (1 basis point = 0.01%). The default fee is 250 basis points (2.5%). When an order is fulfilled:

- Customer pays: listing price × quantity
- Vendor receives: total amount - platform fee
- Platform collects: total amount × fee rate / 10000

## Data Storage

The contract maintains the following mappings:

- **listings**: Product information and inventory
- **purchases**: Order details and escrow status
- **customer-purchases**: Purchase history per customer
- **vendor-listings**: Listing inventory per vendor
- **reviews**: Product ratings and comments

## Usage Example

```clarity
;; Vendor creates a listing
(contract-call? .marketplace create-listing "Laptop" "High-performance laptop" u1000000 u10)

;; Customer places an order
(contract-call? .marketplace place-order u1 u1 "123 Main St, City")

;; Vendor fulfills the order
(contract-call? .marketplace fulfill-order u1)

;; Customer submits a review
(contract-call? .marketplace submit-review u1 u5 "Great product, fast shipping!")
```