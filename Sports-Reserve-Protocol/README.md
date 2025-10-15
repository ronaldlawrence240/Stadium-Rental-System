# Sports Facility Booking Platform Smart Contract

## Overview

A comprehensive decentralized platform built on the Stacks blockchain for managing sports facility reservations, processing payments, scheduling maintenance, and tracking revenue analytics with automated booking workflows and time-slot management.

## Features

### Core Functionality

- **Facility Management**: Register and manage sports facilities with detailed information including amenities, capacity, and pricing
- **Booking System**: Complete reservation workflow with time-slot validation, payment processing, and status tracking
- **Customer Profiles**: Account management with membership tiers and booking history
- **Maintenance Scheduling**: Track facility maintenance work orders with technician assignment
- **Revenue Analytics**: Automated tracking of booking revenue and facility performance metrics
- **Time-Slot Management**: Hourly availability tracking to prevent double-bookings

### Payment Features

- Automated payment distribution between facility owners and platform
- Configurable platform commission (default 2.5%, maximum 10%)
- Refund processing for cancellations (90% refund rate)
- Balance validation before booking confirmation

## Contract Constants

### Platform Configuration

- `default-platform-commission-rate`: 250 (2.5%)
- `maximum-booking-duration-hours`: 12 hours
- `minimum-cancellation-notice-blocks`: 100 blocks advance notice
- `check-in-window-blocks`: 50 block grace period
- `refund-percentage-on-cancellation`: 90%
- `maximum-platform-commission-rate`: 1000 (10%)

### Time Constants

- `seconds-per-hour`: 3600
- `seconds-per-day`: 86400
- `blocks-per-analytics-period`: 144 (approximate blocks per month)

## Error Codes

### Authorization Errors (100-104)

- `ERR-UNAUTHORIZED-ACCESS` (100): User lacks permission for operation
- `ERR-RESOURCE-NOT-FOUND` (101): Requested resource does not exist
- `ERR-RESOURCE-ALREADY-EXISTS` (102): Resource already exists in system
- `ERR-INVALID-PARAMETERS` (103): Invalid input parameters provided
- `ERR-INSUFFICIENT-BALANCE` (104): Insufficient STX balance for transaction

### Booking Errors (105-110)

- `ERR-BOOKING-TIME-CONFLICT` (105): Time slot already booked
- `ERR-BOOKING-ALREADY-EXPIRED` (106): Booking has expired
- `ERR-FACILITY-NOT-AVAILABLE` (107): Facility not operational
- `ERR-INVALID-TIME-SLOT` (108): Invalid time slot specified
- `ERR-USER-ALREADY-CHECKED-IN` (109): User already checked in
- `ERR-USER-NOT-CHECKED-IN` (110): User not checked in

### Validation Errors (111-114)

- `ERR-INVALID-STRING-FORMAT` (111): String format validation failed
- `ERR-INVALID-EMAIL-FORMAT` (112): Email format validation failed
- `ERR-INVALID-PHONE-FORMAT` (113): Phone format validation failed
- `ERR-INVALID-MAINTENANCE-TYPE` (114): Invalid maintenance category

## Data Structures

### Sports Facility

Contains comprehensive venue information:
- Facility name, description, and physical address
- Maximum capacity and hourly pricing
- Owner principal and operational status
- Available amenities (up to 10)
- Registration and update timestamps

### Booking Record

Complete reservation details:
- Facility identifier and customer account
- Start and end blocks for reservation
- Payment amount and status
- Booking status (pending, confirmed, checked-in, completed, cancelled)
- Payment status (pending, paid, refunded)
- Customer notes and timestamps

### Maintenance Schedule

Work order tracking:
- Facility identifier and work category
- Detailed work description
- Scheduled start and completion blocks
- Projected cost and current status
- Technician assignment and creator information

### Customer Account

User profile information:
- Full name, email, and phone contact
- Membership tier (basic, premium, vip)
- Total completed bookings
- Account creation timestamp and active status

## Public Functions

### Facility Management

#### register-new-facility

Registers a new sports facility with complete details.

**Parameters:**
- `facility-name` (string-ascii 100): Name of the facility
- `facility-description` (string-ascii 500): Detailed description
- `physical-address` (string-ascii 200): Physical location
- `maximum-capacity` (uint): Maximum occupancy
- `price-per-hour` (uint): Hourly rental rate in microSTX
- `available-amenities` (list 10): List of available amenities

**Returns:** Facility identifier (uint)

**Validations:**
- Capacity must be greater than 0
- Price must be greater than 0
- Name must be 1-100 characters
- Description must be 0-500 characters
- Address must be 0-200 characters
- All amenities must be valid strings

#### update-facility-details

Updates existing facility information.

**Requirements:** Must be called by facility owner

#### toggle-facility-operational-status

Toggles facility between active and inactive states.

**Requirements:** Must be called by facility owner

### Customer Account Management

#### create-new-customer-account

Creates a new customer profile.

**Parameters:**
- `customer-full-name` (string-ascii 100): Customer's full name
- `contact-email` (string-ascii 100): Valid email address
- `contact-phone` (string-ascii 20): Phone number

**Validations:**
- Account must not already exist
- Email must contain "@" and "."
- Phone must be 1-20 characters

#### update-customer-account-details

Updates existing customer profile information.

**Requirements:** Account must be active

### Booking Operations

#### create-facility-booking

Creates a new booking reservation.

**Parameters:**
- `facility-identifier` (uint): Target facility
- `booking-start-block` (uint): Start block height
- `booking-duration-blocks` (uint): Duration in blocks
- `customer-notes` (string-ascii 300): Optional notes

**Validations:**
- Facility must be operational
- Start block must be in the future
- Duration must be 1-12 hours
- Time slot must be available

**Returns:** Booking identifier (uint)

#### process-booking-payment

Processes payment for a pending booking.

**Requirements:**
- Must be called by booking customer
- Booking payment status must be "pending"
- Sufficient STX balance required

**Payment Distribution:**
- Facility owner receives: total - platform commission
- Platform receives: commission percentage of total

#### cancel-booking-reservation

Cancels a booking with refund processing.

**Requirements:**
- Must be called by booking customer
- Booking must be pending or confirmed
- Must provide minimum cancellation notice (100 blocks)

**Refund:** 90% of payment amount if already paid

#### check-in-to-booking

Checks customer into confirmed booking.

**Requirements:**
- Must be within check-in window (50 blocks before/after start)
- Booking must be confirmed
- Called by booking customer

#### complete-booking-reservation

Marks booking as completed after end time.

**Requirements:**
- Current block must be at or after booking end
- Booking must be checked-in
- Called by booking customer

### Maintenance Management

#### schedule-facility-maintenance

Schedules a maintenance work order.

**Parameters:**
- `facility-identifier` (uint): Target facility
- `work-category` (string-ascii 50): Category of work
- `detailed-work-description` (string-ascii 500): Work description
- `scheduled-start-block` (uint): Scheduled start
- `projected-cost` (uint): Estimated cost

**Valid Work Categories:**
- routine
- repair
- upgrade
- inspection
- cleaning

**Requirements:** Must be facility owner

#### update-maintenance-work-status

Updates maintenance work order status.

**Requirements:** Must be facility owner

### Administrative Functions

#### set-platform-commission-rate

Sets the platform commission rate for all bookings.

**Requirements:**
- Must be contract administrator
- Rate must not exceed maximum (10%)

**Parameter:** `new-commission-rate` (uint) - Rate in basis points

#### authorize-facility-owner-account

Authorizes an account to register facilities.

**Requirements:** Must be contract administrator

## Read-Only Functions

### Information Retrieval

- `get-facility-information`: Retrieve complete facility details
- `get-booking-information`: Retrieve booking details
- `get-maintenance-information`: Retrieve maintenance schedule details
- `get-customer-account-information`: Retrieve customer profile
- `check-facility-owner-authorization`: Check if account is authorized owner
- `get-current-platform-commission-rate`: Get current commission rate

### Availability and Analytics

- `check-time-range-availability`: Check if time slots are available
- `get-facility-revenue-analytics`: Retrieve revenue data for period
- `calculate-total-booking-cost`: Calculate total booking cost including commission

## Usage Examples

### Registering a Facility

```clarity
(contract-call? .sports-facility-booking register-new-facility
    "Downtown Basketball Court"
    "Professional indoor basketball court with AC and LED lighting"
    "123 Main Street, Downtown"
    u20
    u100000
    (list "Basketball Hoops" "LED Lighting" "Air Conditioning" "Locker Rooms" "Parking"))
```

### Creating a Customer Account

```clarity
(contract-call? .sports-facility-booking create-new-customer-account
    "John Doe"
    "john.doe@example.com"
    "+1234567890")
```

### Making a Booking

```clarity
(contract-call? .sports-facility-booking create-facility-booking
    u1
    u1000000
    u2
    "Team practice session")
```

### Processing Payment

```clarity
(contract-call? .sports-facility-booking process-booking-payment u1)
```

## Security Considerations

- All payment functions include balance validation
- Authorization checks on facility management operations
- Time-based validations prevent backdating or invalid bookings
- Input validation on all user-provided strings
- Protected administrative functions (commission rates, owner authorization)

## Integration Guidelines

### For Facility Owners

1. Create or get authorized as facility owner
2. Register facilities with complete details
3. Monitor bookings and revenue analytics
4. Schedule maintenance during low-booking periods
5. Update facility details as needed

### For Customers

1. Create customer account with valid contact information
2. Browse available facilities
3. Check time slot availability
4. Create booking reservation
5. Process payment to confirm
6. Check-in during booking window
7. Complete booking after use

### For Platform Administrators

1. Set appropriate commission rates
2. Authorize trusted facility owners
3. Monitor platform revenue
4. Handle disputes if necessary