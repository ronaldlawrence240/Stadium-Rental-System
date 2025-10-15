;; Sports Facility Booking Platform Smart Contract
;; A decentralized platform for managing sports facility reservations, processing payments,
;; scheduling maintenance, tracking revenue analytics, and handling customer profiles with
;; automated booking workflows and time-slot management

(define-constant contract-administrator tx-sender)

;; Authorization and access control errors
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-RESOURCE-NOT-FOUND (err u101))
(define-constant ERR-RESOURCE-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-PARAMETERS (err u103))
(define-constant ERR-INSUFFICIENT-BALANCE (err u104))

;; Booking workflow and scheduling errors
(define-constant ERR-BOOKING-TIME-CONFLICT (err u105))
(define-constant ERR-BOOKING-ALREADY-EXPIRED (err u106))
(define-constant ERR-FACILITY-NOT-AVAILABLE (err u107))
(define-constant ERR-INVALID-TIME-SLOT (err u108))
(define-constant ERR-USER-ALREADY-CHECKED-IN (err u109))
(define-constant ERR-USER-NOT-CHECKED-IN (err u110))

;; Input validation errors
(define-constant ERR-INVALID-STRING-FORMAT (err u111))
(define-constant ERR-INVALID-EMAIL-FORMAT (err u112))
(define-constant ERR-INVALID-PHONE-FORMAT (err u113))
(define-constant ERR-INVALID-MAINTENANCE-TYPE (err u114))

;; Platform configuration constants
(define-constant default-platform-commission-rate u250) ;; 2.5% platform commission
(define-constant maximum-booking-duration-hours u12)
(define-constant minimum-cancellation-notice-blocks u100) ;; 100 blocks advance notice required
(define-constant check-in-window-blocks u50) ;; 50 block grace period for check-in
(define-constant refund-percentage-on-cancellation u90) ;; 90% refund for cancellations
(define-constant maximum-platform-commission-rate u1000) ;; 10% maximum commission
(define-constant seconds-per-hour u3600)
(define-constant seconds-per-day u86400)
(define-constant blocks-per-analytics-period u144) ;; Approximate blocks per month for analytics

;; Global state management
(define-data-var next-facility-identifier uint u1)
(define-data-var next-booking-identifier uint u1)
(define-data-var next-maintenance-identifier uint u1)
(define-data-var current-platform-commission-rate uint default-platform-commission-rate)

;; Sports facility data structure with comprehensive venue information
(define-map sports-facilities
    { facility-identifier: uint }
    {
        facility-name: (string-ascii 100),
        facility-description: (string-ascii 500),
        physical-address: (string-ascii 200),
        maximum-capacity: uint,
        price-per-hour: uint,
        facility-owner: principal,
        operational-status: bool,
        available-amenities: (list 10 (string-ascii 50)),
        registration-timestamp: uint,
        last-update-timestamp: uint
    }
)

;; Booking records with complete reservation details
(define-map booking-records
    { booking-identifier: uint }
    {
        facility-identifier: uint,
        customer-account: principal,
        booking-start-block: uint,
        booking-end-block: uint,
        total-payment-amount: uint,
        current-booking-status: (string-ascii 20), ;; pending, confirmed, checked-in, completed, cancelled
        current-payment-status: (string-ascii 20), ;; pending, paid, refunded
        booking-creation-timestamp: uint,
        last-status-update-timestamp: uint,
        customer-notes: (string-ascii 300)
    }
)

;; Maintenance work orders and scheduling
(define-map maintenance-schedules
    { maintenance-identifier: uint }
    {
        facility-identifier: uint,
        work-category: (string-ascii 50), ;; routine, repair, upgrade, inspection, cleaning
        detailed-work-description: (string-ascii 500),
        scheduled-start-block: uint,
        actual-completion-block: (optional uint),
        projected-cost: uint,
        current-work-status: (string-ascii 20), ;; scheduled, in-progress, completed, cancelled
        technician-assigned: (optional principal),
        schedule-creator: principal,
        schedule-creation-timestamp: uint
    }
)

;; Customer account profiles and membership details
(define-map customer-accounts
    { customer-account: principal }
    {
        customer-full-name: (string-ascii 100),
        contact-email: (string-ascii 100),
        contact-phone: (string-ascii 20),
        account-membership-tier: (string-ascii 20), ;; basic, premium, vip
        total-completed-bookings: uint,
        account-creation-timestamp: uint,
        account-active-status: bool
    }
)

;; Facility ownership authorization tracking
(define-map facility-ownership-registry
    { owner-account: principal }
    { 
        authorization-status: bool, 
        total-facilities-owned: uint 
    }
)

;; Hourly time slot availability tracking per facility
(define-map hourly-availability-tracker
    { facility-identifier: uint, calendar-date: uint, time-hour: uint }
    { 
        slot-available: bool, 
        associated-booking: (optional uint) 
    }
)

;; Revenue tracking and analytics aggregation
(define-map revenue-analytics-data
    { facility-identifier: uint, analytics-period: uint }
    { 
        period-total-revenue: uint, 
        period-booking-count: uint 
    }
)

;; Validates that ASCII string meets length requirements
(define-private (validate-ascii-string (input-text (string-ascii 1000)))
    (let ((text-length (len input-text)))
        (and (> text-length u0)
             (<= text-length u1000))
    )
)

;; Validates phone number format and length
(define-private (validate-phone-number-format (phone-input (string-ascii 20)))
    (and (> (len phone-input) u0)
         (<= (len phone-input) u20)
         (validate-ascii-string phone-input))
)

;; Validates email address format with basic @ and . checks
(define-private (validate-email-address-format (email-input (string-ascii 100)))
    (and (> (len email-input) u4)
         (<= (len email-input) u100)
         (is-some (index-of email-input "@"))
         (is-some (index-of email-input "."))
         (validate-ascii-string email-input))
)

;; Validates maintenance work category is one of allowed types
(define-private (validate-work-category (category-input (string-ascii 50)))
    (or (is-eq category-input "routine")
        (is-eq category-input "repair")
        (is-eq category-input "upgrade")
        (is-eq category-input "inspection")
        (is-eq category-input "cleaning"))
)

;; Validates facility name meets length requirements
(define-private (validate-facility-name-input (name-input (string-ascii 100)))
    (if (and (> (len name-input) u0) (<= (len name-input) u100))
        (ok name-input)
        ERR-INVALID-STRING-FORMAT)
)

;; Validates facility description length
(define-private (validate-facility-description-input (description-input (string-ascii 500)))
    (if (and (>= (len description-input) u0) (<= (len description-input) u500))
        (ok description-input)
        ERR-INVALID-STRING-FORMAT)
)

;; Validates physical address format
(define-private (validate-address-input (address-input (string-ascii 200)))
    (if (and (>= (len address-input) u0) (<= (len address-input) u200))
        (ok address-input)
        ERR-INVALID-STRING-FORMAT)
)

;; Validates phone number input length
(define-private (validate-phone-input (phone-input (string-ascii 20)))
    (if (and (> (len phone-input) u0) (<= (len phone-input) u20))
        (ok phone-input)
        ERR-INVALID-STRING-FORMAT)
)

;; Validates email address input length
(define-private (validate-email-input (email-input (string-ascii 100)))
    (if (and (> (len email-input) u0) (<= (len email-input) u100))
        (ok email-input)
        ERR-INVALID-STRING-FORMAT)
)

;; Validates customer notes length
(define-private (validate-customer-notes-input (notes-input (string-ascii 300)))
    (if (and (>= (len notes-input) u0) (<= (len notes-input) u300))
        (ok notes-input)
        ERR-INVALID-STRING-FORMAT)
)

;; Validates list of amenities meets format requirements
(define-private (validate-amenities-list (amenities-input (list 10 (string-ascii 50))))
    (fold validate-individual-amenity amenities-input true)
)

;; Validates individual amenity string format
(define-private (validate-individual-amenity (amenity-text (string-ascii 50)) (validation-result bool))
    (and validation-result 
         (validate-ascii-string amenity-text) 
         (<= (len amenity-text) u50))
)

;; Retrieves complete facility information by identifier
(define-read-only (get-facility-information (facility-identifier uint))
    (map-get? sports-facilities { facility-identifier: facility-identifier })
)

;; Retrieves complete booking details by identifier
(define-read-only (get-booking-information (booking-identifier uint))
    (map-get? booking-records { booking-identifier: booking-identifier })
)

;; Retrieves maintenance schedule details by identifier
(define-read-only (get-maintenance-information (maintenance-identifier uint))
    (map-get? maintenance-schedules { maintenance-identifier: maintenance-identifier })
)

;; Retrieves customer account profile information
(define-read-only (get-customer-account-information (customer-account principal))
    (map-get? customer-accounts { customer-account: customer-account })
)

;; Checks if account is authorized as facility owner
(define-read-only (check-facility-owner-authorization (owner-account principal))
    (default-to false 
        (get authorization-status 
             (map-get? facility-ownership-registry { owner-account: owner-account })))
)

;; Returns current platform commission rate
(define-read-only (get-current-platform-commission-rate)
    (var-get current-platform-commission-rate)
)

;; Checks availability for specified time slot range
(define-read-only (check-time-range-availability 
                   (facility-identifier uint) 
                   (calendar-date uint) 
                   (start-hour uint) 
                   (end-hour uint))
    (if (and (< start-hour end-hour) (<= end-hour u24))
        (ok (check-hour-slot-availability facility-identifier calendar-date start-hour))
        (ok false))
)

;; Retrieves revenue analytics for specific period
(define-read-only (get-facility-revenue-analytics (facility-identifier uint) (analytics-period uint))
    (default-to { period-total-revenue: u0, period-booking-count: u0 }
        (map-get? revenue-analytics-data 
                 { facility-identifier: facility-identifier, analytics-period: analytics-period }))
)

;; Calculates total booking cost including platform commission
(define-read-only (calculate-total-booking-cost (facility-identifier uint) (booking-duration-hours uint))
    (match (get-facility-information facility-identifier)
        facility-data 
            (let ((hourly-rate (get price-per-hour facility-data))
                  (base-booking-cost (* hourly-rate booking-duration-hours))
                  (platform-commission (/ (* base-booking-cost (var-get current-platform-commission-rate)) u10000)))
                (ok (+ base-booking-cost platform-commission)))
        ERR-RESOURCE-NOT-FOUND)
)

;; Checks if specific hour slot is available for booking
(define-private (check-hour-slot-availability (facility-identifier uint) (calendar-date uint) (time-hour uint))
    (default-to true 
        (get slot-available 
             (map-get? hourly-availability-tracker 
                      { facility-identifier: facility-identifier, 
                        calendar-date: calendar-date, 
                        time-hour: time-hour })))
)

;; Updates time slot availability status and booking reference
(define-private (update-hour-slot-status 
                 (facility-identifier uint) 
                 (calendar-date uint) 
                 (time-hour uint) 
                 (available-status bool) 
                 (booking-reference (optional uint)))
    (map-set hourly-availability-tracker
        { facility-identifier: facility-identifier, 
          calendar-date: calendar-date, 
          time-hour: time-hour }
        { slot-available: available-status, 
          associated-booking: booking-reference })
)

;; Extracts date component from block number for scheduling
(define-private (extract-date-from-block (block-number uint))
    (/ block-number blocks-per-analytics-period)
)

;; Extracts hour component from block number
(define-private (extract-hour-from-block (block-number uint))
    (mod block-number u24)
)

;; Updates revenue analytics with new booking revenue
(define-private (update-facility-revenue-analytics (facility-identifier uint) (booking-revenue uint))
    (let ((current-analytics-period (/ block-height blocks-per-analytics-period))
          (existing-analytics (get-facility-revenue-analytics facility-identifier current-analytics-period)))
        (map-set revenue-analytics-data
            { facility-identifier: facility-identifier, analytics-period: current-analytics-period }
            { 
                period-total-revenue: (+ (get period-total-revenue existing-analytics) booking-revenue),
                period-booking-count: (+ (get period-booking-count existing-analytics) u1)
            }))
)

;; Registers new sports facility with complete details
(define-public (register-new-facility 
                (facility-name (string-ascii 100))
                (facility-description (string-ascii 500))
                (physical-address (string-ascii 200))
                (maximum-capacity uint)
                (price-per-hour uint)
                (available-amenities (list 10 (string-ascii 50))))
    (let ((new-facility-id (var-get next-facility-identifier))
          (current-block-height block-height))
        
        (asserts! (> maximum-capacity u0) ERR-INVALID-PARAMETERS)
        (asserts! (> price-per-hour u0) ERR-INVALID-PARAMETERS)
        (asserts! (> (len facility-name) u0) ERR-INVALID-PARAMETERS)
        (asserts! (<= (len facility-name) u100) ERR-INVALID-PARAMETERS)
        (asserts! (<= (len facility-description) u500) ERR-INVALID-PARAMETERS)
        (asserts! (<= (len physical-address) u200) ERR-INVALID-PARAMETERS)
        (asserts! (validate-amenities-list available-amenities) ERR-INVALID-STRING-FORMAT)
        
        (map-set sports-facilities
            { facility-identifier: new-facility-id }
            {
                facility-name: facility-name,
                facility-description: facility-description,
                physical-address: physical-address,
                maximum-capacity: maximum-capacity,
                price-per-hour: price-per-hour,
                facility-owner: tx-sender,
                operational-status: true,
                available-amenities: available-amenities,
                registration-timestamp: current-block-height,
                last-update-timestamp: current-block-height
            })
        
        (let ((current-ownership-data (default-to { authorization-status: true, total-facilities-owned: u0 } 
                                             (map-get? facility-ownership-registry { owner-account: tx-sender }))))
            (map-set facility-ownership-registry
                { owner-account: tx-sender }
                { 
                    authorization-status: (get authorization-status current-ownership-data),
                    total-facilities-owned: (+ (get total-facilities-owned current-ownership-data) u1)
                }))
        
        (var-set next-facility-identifier (+ new-facility-id u1))
        (ok new-facility-id))
)

;; Updates existing facility information with new details
(define-public (update-facility-details 
                (facility-identifier uint)
                (facility-name (string-ascii 100))
                (facility-description (string-ascii 500))
                (physical-address (string-ascii 200))
                (maximum-capacity uint)
                (price-per-hour uint)
                (available-amenities (list 10 (string-ascii 50))))
    (let ((existing-facility (unwrap! (get-facility-information facility-identifier) ERR-RESOURCE-NOT-FOUND))
          (current-block-height block-height))
        
        (asserts! (is-eq tx-sender (get facility-owner existing-facility)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (> maximum-capacity u0) ERR-INVALID-PARAMETERS)
        (asserts! (> price-per-hour u0) ERR-INVALID-PARAMETERS)
        (asserts! (> (len facility-name) u0) ERR-INVALID-PARAMETERS)
        (asserts! (<= (len facility-name) u100) ERR-INVALID-PARAMETERS)
        (asserts! (<= (len facility-description) u500) ERR-INVALID-PARAMETERS)
        (asserts! (<= (len physical-address) u200) ERR-INVALID-PARAMETERS)
        (asserts! (validate-amenities-list available-amenities) ERR-INVALID-STRING-FORMAT)
        
        (map-set sports-facilities
            { facility-identifier: facility-identifier }
            (merge existing-facility
                {
                    facility-name: facility-name,
                    facility-description: facility-description,
                    physical-address: physical-address,
                    maximum-capacity: maximum-capacity,
                    price-per-hour: price-per-hour,
                    available-amenities: available-amenities,
                    last-update-timestamp: current-block-height
                }))
        (ok true))
)

;; Toggles facility operational status between active and inactive
(define-public (toggle-facility-operational-status (facility-identifier uint))
    (let ((existing-facility (unwrap! (get-facility-information facility-identifier) ERR-RESOURCE-NOT-FOUND))
          (current-block-height block-height))
        
        (asserts! (is-eq tx-sender (get facility-owner existing-facility)) ERR-UNAUTHORIZED-ACCESS)
        
        (map-set sports-facilities
            { facility-identifier: facility-identifier }
            (merge existing-facility
                {
                    operational-status: (not (get operational-status existing-facility)),
                    last-update-timestamp: current-block-height
                }))
        (ok (not (get operational-status existing-facility))))
)

;; Creates new customer account profile with contact information
(define-public (create-new-customer-account 
                (customer-full-name (string-ascii 100))
                (contact-email (string-ascii 100))
                (contact-phone (string-ascii 20)))
    (let ((current-block-height block-height))
        
        (asserts! (is-none (get-customer-account-information tx-sender)) ERR-RESOURCE-ALREADY-EXISTS)
        (asserts! (> (len customer-full-name) u0) ERR-INVALID-PARAMETERS)
        (asserts! (<= (len customer-full-name) u100) ERR-INVALID-PARAMETERS)
        (asserts! (<= (len contact-email) u100) ERR-INVALID-PARAMETERS)
        (asserts! (<= (len contact-phone) u20) ERR-INVALID-PARAMETERS)
        (asserts! (validate-email-address-format contact-email) ERR-INVALID-EMAIL-FORMAT)
        (asserts! (validate-phone-number-format contact-phone) ERR-INVALID-PHONE-FORMAT)
        
        (map-set customer-accounts
            { customer-account: tx-sender }
            {
                customer-full-name: customer-full-name,
                contact-email: contact-email,
                contact-phone: contact-phone,
                account-membership-tier: "basic",
                total-completed-bookings: u0,
                account-creation-timestamp: current-block-height,
                account-active-status: true
            })
        (ok true))
)

;; Updates existing customer account profile information
(define-public (update-customer-account-details 
                (customer-full-name (string-ascii 100))
                (contact-email (string-ascii 100))
                (contact-phone (string-ascii 20)))
    (let ((existing-profile (unwrap! (get-customer-account-information tx-sender) ERR-RESOURCE-NOT-FOUND)))
        
        (asserts! (get account-active-status existing-profile) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (> (len customer-full-name) u0) ERR-INVALID-PARAMETERS)
        (asserts! (<= (len customer-full-name) u100) ERR-INVALID-PARAMETERS)
        (asserts! (<= (len contact-email) u100) ERR-INVALID-PARAMETERS)
        (asserts! (<= (len contact-phone) u20) ERR-INVALID-PARAMETERS)
        (asserts! (validate-email-address-format contact-email) ERR-INVALID-EMAIL-FORMAT)
        (asserts! (validate-phone-number-format contact-phone) ERR-INVALID-PHONE-FORMAT)
        
        (map-set customer-accounts
            { customer-account: tx-sender }
            (merge existing-profile
                {
                    customer-full-name: customer-full-name,
                    contact-email: contact-email,
                    contact-phone: contact-phone
                }))
        (ok true))
)

;; Creates new facility booking reservation with time validation
(define-public (create-facility-booking 
                (facility-identifier uint)
                (booking-start-block uint)
                (booking-duration-blocks uint)
                (customer-notes (string-ascii 300)))
    (let ((target-facility (unwrap! (get-facility-information facility-identifier) ERR-RESOURCE-NOT-FOUND))
          (booking-end-block (+ booking-start-block booking-duration-blocks))
          (new-booking-id (var-get next-booking-identifier))
          (current-block-height block-height)
          (total-payment (unwrap! (calculate-total-booking-cost facility-identifier booking-duration-blocks) ERR-INVALID-PARAMETERS))
          (booking-date (extract-date-from-block booking-start-block))
          (booking-start-hour (extract-hour-from-block booking-start-block)))
        
        (asserts! (get operational-status target-facility) ERR-FACILITY-NOT-AVAILABLE)
        (asserts! (> booking-start-block current-block-height) ERR-INVALID-TIME-SLOT)
        (asserts! (> booking-duration-blocks u0) ERR-INVALID-PARAMETERS)
        (asserts! (<= booking-duration-blocks maximum-booking-duration-hours) ERR-INVALID-PARAMETERS)
        (asserts! (<= (len customer-notes) u300) ERR-INVALID-PARAMETERS)
        
        (asserts! (check-hour-slot-availability facility-identifier booking-date booking-start-hour) ERR-BOOKING-TIME-CONFLICT)
        
        (map-set booking-records
            { booking-identifier: new-booking-id }
            {
                facility-identifier: facility-identifier,
                customer-account: tx-sender,
                booking-start-block: booking-start-block,
                booking-end-block: booking-end-block,
                total-payment-amount: total-payment,
                current-booking-status: "pending",
                current-payment-status: "pending",
                booking-creation-timestamp: current-block-height,
                last-status-update-timestamp: current-block-height,
                customer-notes: customer-notes
            })
        
        (update-hour-slot-status facility-identifier booking-date booking-start-hour false (some new-booking-id))
        
        (var-set next-booking-identifier (+ new-booking-id u1))
        (ok new-booking-id))
)

;; Processes payment for pending booking reservation
(define-public (process-booking-payment (booking-identifier uint))
    (let ((booking-details (unwrap! (get-booking-information booking-identifier) ERR-RESOURCE-NOT-FOUND)))
        
        (asserts! (is-eq tx-sender (get customer-account booking-details)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-eq (get current-payment-status booking-details) "pending") ERR-INVALID-PARAMETERS)
        (asserts! (>= (stx-get-balance tx-sender) (get total-payment-amount booking-details)) ERR-INSUFFICIENT-BALANCE)
        
        (let ((target-facility (unwrap! (get-facility-information (get facility-identifier booking-details)) ERR-RESOURCE-NOT-FOUND))
              (platform-commission (/ (* (get total-payment-amount booking-details) (var-get current-platform-commission-rate)) u10000))
              (facility-owner-payment (- (get total-payment-amount booking-details) platform-commission)))
            
            (try! (stx-transfer? facility-owner-payment tx-sender (get facility-owner target-facility)))
            
            (try! (stx-transfer? platform-commission tx-sender contract-administrator))
            
            (map-set booking-records
                { booking-identifier: booking-identifier }
                (merge booking-details
                    {
                        current-payment-status: "paid",
                        current-booking-status: "confirmed",
                        last-status-update-timestamp: block-height
                    }))
            
            (update-facility-revenue-analytics (get facility-identifier booking-details) (get total-payment-amount booking-details))
            
            (let ((customer-profile (default-to 
                                      { customer-full-name: "", contact-email: "", contact-phone: "", 
                                        account-membership-tier: "basic", total-completed-bookings: u0, 
                                        account-creation-timestamp: u0, account-active-status: true }
                                      (get-customer-account-information tx-sender))))
                (map-set customer-accounts
                    { customer-account: tx-sender }
                    (merge customer-profile
                        { total-completed-bookings: (+ (get total-completed-bookings customer-profile) u1) })))
            
            (ok true)))
)

;; Cancels existing booking reservation with refund processing
(define-public (cancel-booking-reservation (booking-identifier uint))
    (let ((booking-details (unwrap! (get-booking-information booking-identifier) ERR-RESOURCE-NOT-FOUND))
          (current-block-height block-height))
        
        (asserts! (is-eq tx-sender (get customer-account booking-details)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (or (is-eq (get current-booking-status booking-details) "pending") 
                      (is-eq (get current-booking-status booking-details) "confirmed")) ERR-INVALID-PARAMETERS)
        (asserts! (> (get booking-start-block booking-details) 
                     (+ current-block-height minimum-cancellation-notice-blocks)) ERR-INVALID-PARAMETERS)
        
        (let ((booking-date (extract-date-from-block (get booking-start-block booking-details)))
              (booking-start-hour (extract-hour-from-block (get booking-start-block booking-details))))
            (update-hour-slot-status (get facility-identifier booking-details) 
                                   booking-date booking-start-hour true none))
        
        (if (is-eq (get current-payment-status booking-details) "paid")
            (let ((refund-amount (/ (* (get total-payment-amount booking-details) refund-percentage-on-cancellation) u100)))
                (try! (as-contract (stx-transfer? refund-amount tx-sender (get customer-account booking-details))))
                (map-set booking-records
                    { booking-identifier: booking-identifier }
                    (merge booking-details
                        {
                            current-booking-status: "cancelled",
                            current-payment-status: "refunded",
                            last-status-update-timestamp: current-block-height
                        })))
            (map-set booking-records
                { booking-identifier: booking-identifier }
                (merge booking-details
                    {
                        current-booking-status: "cancelled",
                        last-status-update-timestamp: current-block-height
                    })))
        (ok true))
)

;; Checks customer into confirmed booking reservation
(define-public (check-in-to-booking (booking-identifier uint))
    (let ((booking-details (unwrap! (get-booking-information booking-identifier) ERR-RESOURCE-NOT-FOUND))
          (current-block-height block-height))
        
        (asserts! (is-eq tx-sender (get customer-account booking-details)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-eq (get current-booking-status booking-details) "confirmed") ERR-INVALID-PARAMETERS)
        (asserts! (>= current-block-height (- (get booking-start-block booking-details) check-in-window-blocks)) ERR-INVALID-TIME-SLOT)
        (asserts! (<= current-block-height (+ (get booking-start-block booking-details) check-in-window-blocks)) ERR-INVALID-TIME-SLOT)
        
        (map-set booking-records
            { booking-identifier: booking-identifier }
            (merge booking-details
                {
                    current-booking-status: "checked-in",
                    last-status-update-timestamp: current-block-height
                }))
        (ok true))
)

;; Marks checked-in booking as completed after end time
(define-public (complete-booking-reservation (booking-identifier uint))
    (let ((booking-details (unwrap! (get-booking-information booking-identifier) ERR-RESOURCE-NOT-FOUND))
          (current-block-height block-height))
        
        (asserts! (is-eq tx-sender (get customer-account booking-details)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-eq (get current-booking-status booking-details) "checked-in") ERR-INVALID-PARAMETERS)
        (asserts! (>= current-block-height (get booking-end-block booking-details)) ERR-INVALID-TIME-SLOT)
        
        (map-set booking-records
            { booking-identifier: booking-identifier }
            (merge booking-details
                {
                    current-booking-status: "completed",
                    last-status-update-timestamp: current-block-height
                }))
        (ok true))
)

;; Schedules maintenance work order for facility
(define-public (schedule-facility-maintenance 
                (facility-identifier uint)
                (work-category (string-ascii 50))
                (detailed-work-description (string-ascii 500))
                (scheduled-start-block uint)
                (projected-cost uint))
    (let ((target-facility (unwrap! (get-facility-information facility-identifier) ERR-RESOURCE-NOT-FOUND))
          (new-maintenance-id (var-get next-maintenance-identifier))
          (current-block-height block-height))
        
        (asserts! (is-eq tx-sender (get facility-owner target-facility)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (> scheduled-start-block current-block-height) ERR-INVALID-PARAMETERS)
        (asserts! (> (len detailed-work-description) u0) ERR-INVALID-PARAMETERS)
        (asserts! (<= (len detailed-work-description) u500) ERR-INVALID-PARAMETERS)
        (asserts! (validate-work-category work-category) ERR-INVALID-MAINTENANCE-TYPE)
        (asserts! (>= projected-cost u0) ERR-INVALID-PARAMETERS)
        
        (map-set maintenance-schedules
            { maintenance-identifier: new-maintenance-id }
            {
                facility-identifier: facility-identifier,
                work-category: work-category,
                detailed-work-description: detailed-work-description,
                scheduled-start-block: scheduled-start-block,
                actual-completion-block: none,
                projected-cost: projected-cost,
                current-work-status: "scheduled",
                technician-assigned: none,
                schedule-creator: tx-sender,
                schedule-creation-timestamp: current-block-height
            })
        
        (var-set next-maintenance-identifier (+ new-maintenance-id u1))
        (ok new-maintenance-id))
)

;; Updates maintenance work order status and technician assignment
(define-public (update-maintenance-work-status 
                (maintenance-identifier uint)
                (updated-work-status (string-ascii 20))
                (technician-assigned (optional principal)))
    (let ((maintenance-details (unwrap! (get-maintenance-information maintenance-identifier) ERR-RESOURCE-NOT-FOUND))
          (target-facility (unwrap! (get-facility-information (get facility-identifier maintenance-details)) ERR-RESOURCE-NOT-FOUND))
          (current-block-height block-height))
        
        (asserts! (is-eq tx-sender (get facility-owner target-facility)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (> maintenance-identifier u0) ERR-INVALID-PARAMETERS)
        
        (map-set maintenance-schedules
            { maintenance-identifier: maintenance-identifier }
            (merge maintenance-details
                {
                    current-work-status: updated-work-status,
                    technician-assigned: technician-assigned,
                    actual-completion-block: (if (is-eq updated-work-status "completed") 
                                      (some current-block-height) 
                                      (get actual-completion-block maintenance-details))
                }))
        (ok true))
)

;; Sets platform commission rate for all bookings
(define-public (set-platform-commission-rate (new-commission-rate uint))
    (begin
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (<= new-commission-rate maximum-platform-commission-rate) ERR-INVALID-PARAMETERS)
        (var-set current-platform-commission-rate new-commission-rate)
        (ok true))
)

;; Authorizes account as facility owner with registration privileges
(define-public (authorize-facility-owner-account (owner-account principal))
    (begin
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (not (is-eq owner-account 'SP000000000000000000002Q6VF78)) ERR-INVALID-PARAMETERS)
        
        (let ((existing-ownership-data (default-to { authorization-status: false, total-facilities-owned: u0 } 
                                              (map-get? facility-ownership-registry { owner-account: owner-account }))))
            (map-set facility-ownership-registry
                { owner-account: owner-account }
                (merge existing-ownership-data { authorization-status: true })))
        (ok true))
)