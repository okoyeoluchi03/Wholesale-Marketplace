;; Tiered Pricing Marketplace: Dynamic Volume Discount System Contract
;; 
;; A decentralized marketplace enabling merchants to configure volume-based pricing tiers
;; that automatically apply discounts when buyers purchase in bulk. Features include real-time
;; inventory tracking, secure payment processing, comprehensive transaction history, and
;; multi-product order capabilities with individual discount calculations per item.

;; Authorization and access control errors
(define-constant ERR-UNAUTHORIZED-ACCESS u100)
(define-constant ERR-OWNERSHIP-TRANSFER-INVALID u110)

;; Product management errors
(define-constant ERR-PRODUCT-EXISTS u101)
(define-constant ERR-PRODUCT-MISSING u102)
(define-constant ERR-PRODUCT-NAME-INVALID u111)
(define-constant ERR-PRODUCT-INACTIVE u113)

;; Pricing and discount errors
(define-constant ERR-DISCOUNT-TIER-INVALID u103)
(define-constant ERR-PRICE-INVALID u104)
(define-constant ERR-DISCOUNT-UNCONFIGURED u114)

;; Transaction and payment errors
(define-constant ERR-PAYMENT-INSUFFICIENT u105)
(define-constant ERR-TRANSACTION-EXECUTION-FAILED u107)
(define-constant ERR-REVENUE-EXCEEDS-BALANCE u115)

;; Inventory and stock errors
(define-constant ERR-STOCK-INSUFFICIENT u112)
(define-constant ERR-QUANTITY-INVALID u106)

;; Marketplace state errors
(define-constant ERR-MARKETPLACE-SUSPENDED u108)

;; Order processing errors
(define-constant ERR-ORDER-EMPTY u109)
(define-constant ERR-ORDER-SIZE-EXCEEDED u116)

;; General validation errors
(define-constant ERR-PARAMETER-INVALID u117)

;; Product name constraints
(define-constant minimum-name-length u1)
(define-constant maximum-name-length u64)

;; Quantity boundaries for orders
(define-constant minimum-order-quantity u1)
(define-constant maximum-order-quantity u1000000)

;; Price limits in microSTX
(define-constant minimum-price-microstx u1)
(define-constant maximum-price-microstx u1000000000)

;; Discount configuration limits
(define-constant minimum-discount-percent u0)
(define-constant maximum-discount-percent u100)
(define-constant default-discount-percent u0)

;; Bulk order processing limits
(define-constant maximum-items-per-order u10)

;; Full product percentage for calculations
(define-constant full-percentage u100)

;; Primary product catalog containing all merchant listings
;; Each product maintains name, pricing, inventory, and availability status
(define-map merchant-products
  { product-identifier: uint }
  {
    product-name: (string-ascii 64),
    price-per-unit: uint,
    inventory-count: uint,
    available-for-sale: bool
  }
)

;; Volume-based pricing rules for bulk purchases
;; Links minimum quantity thresholds to discount percentages
(define-map volume-pricing-rules
  { product-identifier: uint, quantity-threshold: uint }
  { 
    discount-percent: uint,
    tier-active: bool
  }
)

;; Complete purchase history for all customers
;; Tracks every transaction with pricing and discount details
(define-map customer-purchase-history
  { buyer-address: principal, purchase-identifier: uint }
  {
    product-identifier: uint,
    units-purchased: uint,
    total-payment: uint,
    block-timestamp: uint,
    discount-percent-applied: uint
  }
)

;; Contract administrator with full management privileges
(define-data-var platform-administrator principal tx-sender)

;; Global marketplace operational status flag
(define-data-var platform-operational bool true)

;; Auto-incrementing identifier for new products
(define-data-var next-available-product-id uint u1)

;; Auto-incrementing identifier for transactions
(define-data-var next-available-transaction-id uint u1)

;; Cumulative revenue collected by marketplace
(define-data-var accumulated-platform-revenue uint u0)

;; Total number of completed transactions
(define-data-var completed-transaction-count uint u0)

;; Validates product identifier exists in system
(define-private (product-identifier-exists (product-id uint))
  (and 
    (>= product-id u1) 
    (< product-id (var-get next-available-product-id))
  )
)

;; Ensures order quantity falls within acceptable range
(define-private (quantity-within-limits (quantity uint))
  (and 
    (>= quantity minimum-order-quantity) 
    (<= quantity maximum-order-quantity)
  )
)

;; Confirms price meets platform requirements
(define-private (price-within-limits (price uint))
  (and 
    (>= price minimum-price-microstx) 
    (<= price maximum-price-microstx)
  )
)

;; Validates discount percentage is acceptable
(define-private (discount-within-limits (discount uint))
  (and
    (>= discount minimum-discount-percent)
    (<= discount maximum-discount-percent)
  )
)

;; Checks product name meets length requirements
(define-private (name-meets-requirements (name (string-ascii 64)))
  (and 
    (>= (len name) minimum-name-length) 
    (<= (len name) maximum-name-length)
  )
)

;; Determines if marketplace is accepting orders
(define-private (platform-accepting-orders)
  (var-get platform-operational)
)

;; Verifies caller has administrator privileges
(define-private (caller-is-administrator)
  (is-eq tx-sender (var-get platform-administrator))
)

;; Retrieves full product details from catalog
(define-read-only (fetch-product-details (product-id uint))
  (if (product-identifier-exists product-id)
    (map-get? merchant-products { product-identifier: product-id })
    none
  )
)

;; Finds applicable discount for product and quantity combination
(define-read-only (lookup-discount-tier (product-id uint) (quantity uint))
  (if (and (product-identifier-exists product-id) (quantity-within-limits quantity))
    (default-to 
      { discount-percent: default-discount-percent, tier-active: false }
      (map-get? volume-pricing-rules { 
        product-identifier: product-id, 
        quantity-threshold: quantity 
      })
    )
    { discount-percent: default-discount-percent, tier-active: false }
  )
)

;; Computes final order cost with automatic discount application
(define-read-only (compute-order-cost (product-id uint) (quantity uint))
  (if (and (product-identifier-exists product-id) (quantity-within-limits quantity))
    (let ((product-record (fetch-product-details product-id)))
      (if (is-some product-record)
        (let ((product-info (unwrap-panic product-record))
              (unit-cost (get price-per-unit product-info))
              (discount-record (lookup-discount-tier product-id quantity))
              (applicable-discount (get discount-percent discount-record))
              (discount-multiplier (- full-percentage applicable-discount))
              (order-subtotal (* unit-cost quantity))
              (discounted-total (/ (* order-subtotal discount-multiplier) full-percentage)))
          
          (ok { 
            price-per-unit: unit-cost,
            ordered-quantity: quantity,
            discount-percentage: applicable-discount, 
            final-amount: discounted-total,
            subtotal-amount: order-subtotal
          })
        )
        (err ERR-PRODUCT-MISSING)
      )
    )
    (err ERR-PARAMETER-INVALID)
  )
)

;; Retrieves specific purchase record for caller
(define-read-only (fetch-purchase-record (purchase-id uint))
  (map-get? customer-purchase-history { 
    buyer-address: tx-sender, 
    purchase-identifier: purchase-id 
  })
)

;; Returns current platform administrator address
(define-read-only (fetch-platform-administrator)
  (var-get platform-administrator)
)

;; Provides comprehensive marketplace analytics
(define-read-only (fetch-marketplace-analytics)
  {
    total-revenue-collected: (var-get accumulated-platform-revenue),
    total-transactions-completed: (var-get completed-transaction-count),
    platform-operational-status: (var-get platform-operational),
    next-product-identifier: (var-get next-available-product-id),
    next-transaction-identifier: (var-get next-available-transaction-id)
  }
)

;; Confirms product is listed and available for purchase
(define-private (verify-product-available (product-id uint))
  (if (product-identifier-exists product-id)
    (let ((product-record (fetch-product-details product-id)))
      (if (is-some product-record)
        (let ((product-info (unwrap-panic product-record)))
          (if (get available-for-sale product-info)
            (ok true)
            (err ERR-PRODUCT-INACTIVE)
          )
        )
        (err ERR-PRODUCT-MISSING)
      )
    )
    (err ERR-PARAMETER-INVALID)
  )
)

;; Validates sufficient inventory for requested quantity
(define-private (verify-inventory-sufficient (product-id uint) (required-quantity uint))
  (let ((product-record (fetch-product-details product-id)))
    (if (is-some product-record)
      (let ((product-info (unwrap-panic product-record)))
        (if (>= (get inventory-count product-info) required-quantity)
          (ok true)
          (err ERR-STOCK-INSUFFICIENT)
        )
      )
      (err ERR-PRODUCT-MISSING)
    )
  )
)

;; Registers new product in marketplace catalog
(define-public (register-new-product (name (string-ascii 64)) (unit-price uint) (starting-inventory uint))
  (begin
    (asserts! (caller-is-administrator) (err ERR-UNAUTHORIZED-ACCESS))
    (asserts! (platform-accepting-orders) (err ERR-MARKETPLACE-SUSPENDED))
    (asserts! (name-meets-requirements name) (err ERR-PRODUCT-NAME-INVALID))
    (asserts! (price-within-limits unit-price) (err ERR-PRICE-INVALID))
    (asserts! (quantity-within-limits starting-inventory) (err ERR-QUANTITY-INVALID))
    
    (let ((new-product-identifier (var-get next-available-product-id)))
      (map-set merchant-products 
        { product-identifier: new-product-identifier }
        { 
          product-name: name,
          price-per-unit: unit-price,
          inventory-count: starting-inventory,
          available-for-sale: true
        }
      )
      
      (var-set next-available-product-id (+ new-product-identifier u1))
      (ok new-product-identifier)
    )
  )
)

;; Modifies inventory level for existing product
(define-public (adjust-product-inventory (product-id uint) (new-inventory uint))
  (begin 
    (asserts! (caller-is-administrator) (err ERR-UNAUTHORIZED-ACCESS))
    (asserts! (platform-accepting-orders) (err ERR-MARKETPLACE-SUSPENDED))
    (asserts! (product-identifier-exists product-id) (err ERR-PARAMETER-INVALID))
    (asserts! (quantity-within-limits new-inventory) (err ERR-QUANTITY-INVALID))
    
    (let ((product-record (fetch-product-details product-id)))
      (if (is-some product-record)
        (let ((existing-product (unwrap-panic product-record)))
          (if (get available-for-sale existing-product)
            (begin
              (map-set merchant-products
                { product-identifier: product-id }
                (merge existing-product { inventory-count: new-inventory })
              )
              (ok true)
            )
            (err ERR-PRODUCT-INACTIVE)
          )
        )
        (err ERR-PRODUCT-MISSING)
      )
    )
  )
)

;; Updates pricing for existing product
(define-public (revise-product-pricing (product-id uint) (updated-price uint))
  (begin
    (asserts! (caller-is-administrator) (err ERR-UNAUTHORIZED-ACCESS))
    (asserts! (platform-accepting-orders) (err ERR-MARKETPLACE-SUSPENDED))
    (asserts! (product-identifier-exists product-id) (err ERR-PARAMETER-INVALID))
    (asserts! (price-within-limits updated-price) (err ERR-PRICE-INVALID))
    
    (let ((product-record (fetch-product-details product-id)))
      (if (is-some product-record)
        (let ((existing-product (unwrap-panic product-record)))
          (if (get available-for-sale existing-product)
            (begin
              (map-set merchant-products
                { product-identifier: product-id }
                (merge existing-product { price-per-unit: updated-price })
              )
              (ok true)
            )
            (err ERR-PRODUCT-INACTIVE)
          )
        )
        (err ERR-PRODUCT-MISSING)
      )
    )
  )
)

;; Removes product from active marketplace listings
(define-public (disable-product-listing (product-id uint))
  (begin
    (asserts! (caller-is-administrator) (err ERR-UNAUTHORIZED-ACCESS))
    (asserts! (platform-accepting-orders) (err ERR-MARKETPLACE-SUSPENDED))
    (asserts! (product-identifier-exists product-id) (err ERR-PARAMETER-INVALID))
    
    (let ((product-record (fetch-product-details product-id)))
      (if (is-some product-record)
        (let ((existing-product (unwrap-panic product-record)))
          (if (get available-for-sale existing-product)
            (begin
              (map-set merchant-products
                { product-identifier: product-id }
                (merge existing-product { available-for-sale: false })
              )
              (ok true)
            )
            (err ERR-PRODUCT-INACTIVE)
          )
        )
        (err ERR-PRODUCT-MISSING)
      )
    )
  )
)

;; Configures volume discount tier for product
(define-public (configure-volume-discount 
  (product-id uint) 
  (quantity-threshold uint) 
  (discount-percentage uint))
  (begin
    (asserts! (caller-is-administrator) (err ERR-UNAUTHORIZED-ACCESS))
    (asserts! (platform-accepting-orders) (err ERR-MARKETPLACE-SUSPENDED))
    (asserts! (product-identifier-exists product-id) (err ERR-PARAMETER-INVALID))
    (asserts! (quantity-within-limits quantity-threshold) (err ERR-QUANTITY-INVALID))
    (asserts! (discount-within-limits discount-percentage) (err ERR-DISCOUNT-TIER-INVALID))
    
    (try! (verify-product-available product-id))
    
    (map-set volume-pricing-rules
      { product-identifier: product-id, quantity-threshold: quantity-threshold }
      { discount-percent: discount-percentage, tier-active: true }
    )
    
    (ok true)
  )
)

;; Deletes existing volume discount configuration
(define-public (remove-volume-discount (product-id uint) (quantity-threshold uint))
  (begin
    (asserts! (caller-is-administrator) (err ERR-UNAUTHORIZED-ACCESS))
    (asserts! (platform-accepting-orders) (err ERR-MARKETPLACE-SUSPENDED))
    (asserts! (product-identifier-exists product-id) (err ERR-PARAMETER-INVALID))
    (asserts! (quantity-within-limits quantity-threshold) (err ERR-QUANTITY-INVALID))
    
    (map-delete volume-pricing-rules 
      { product-identifier: product-id, quantity-threshold: quantity-threshold })
    
    (ok true)
  )
)

;; Executes single product purchase with discount calculation
(define-public (execute-product-purchase (product-id uint) (quantity uint))
  (begin
    (asserts! (platform-accepting-orders) (err ERR-MARKETPLACE-SUSPENDED))
    (asserts! (product-identifier-exists product-id) (err ERR-PARAMETER-INVALID))
    (asserts! (quantity-within-limits quantity) (err ERR-QUANTITY-INVALID))
    
    (try! (verify-product-available product-id))
    (try! (verify-inventory-sufficient product-id quantity))
    
    (let ((product-record (fetch-product-details product-id)))
      (if (is-some product-record)
        (let ((product-info (unwrap-panic product-record))
              (cost-calculation (compute-order-cost product-id quantity)))
          
          (if (is-ok cost-calculation)
            (let ((pricing-info (unwrap-panic cost-calculation))
                  (payment-required (get final-amount pricing-info))
                  (transaction-identifier (var-get next-available-transaction-id))
                  (available-inventory (get inventory-count product-info)))
              
              (try! (stx-transfer? payment-required tx-sender (var-get platform-administrator)))
              
              (map-set merchant-products
                { product-identifier: product-id }
                (merge product-info { inventory-count: (- available-inventory quantity) })
              )
              
              (map-set customer-purchase-history
                { buyer-address: tx-sender, purchase-identifier: transaction-identifier }
                {
                  product-identifier: product-id,
                  units-purchased: quantity,
                  total-payment: payment-required,
                  block-timestamp: block-height,
                  discount-percent-applied: (get discount-percentage pricing-info)
                }
              )
              
              (var-set accumulated-platform-revenue (+ (var-get accumulated-platform-revenue) payment-required))
              (var-set completed-transaction-count (+ (var-get completed-transaction-count) u1))
              (var-set next-available-transaction-id (+ transaction-identifier u1))
              
              (ok {
                transaction-identifier: transaction-identifier,
                product-identifier: product-id,
                product-name: (get product-name product-info),
                quantity-purchased: quantity,
                amount-paid: payment-required,
                discount-applied: (get discount-percentage pricing-info),
                inventory-remaining: (- available-inventory quantity)
              })
            )
            (err ERR-TRANSACTION-EXECUTION-FAILED)
          )
        )
        (err ERR-PRODUCT-MISSING)
      )
    )
  )
)

;; Handles individual item within multi-product order
(define-private (process-single-order-item
  (order-entry { product-identifier: uint, quantity: uint })
  (transaction-identifier uint))
  
  (let ((item-product-id (get product-identifier order-entry))
        (item-quantity (get quantity order-entry)))
    
    (if (and 
          (product-identifier-exists item-product-id)
          (quantity-within-limits item-quantity))
      
      (let ((product-record (fetch-product-details item-product-id)))
        (if (is-some product-record)
          (let ((product-info (unwrap-panic product-record))
                (cost-calculation (compute-order-cost item-product-id item-quantity)))
            
            (if (is-ok cost-calculation)
              (let ((pricing-info (unwrap-panic cost-calculation))
                    (item-name (get product-name product-info))
                    (available-inventory (get inventory-count product-info))
                    (payment-amount (get final-amount pricing-info))
                    (discount-applied (get discount-percentage pricing-info)))
                
                (map-set merchant-products
                  { product-identifier: item-product-id }
                  (merge product-info { inventory-count: (- available-inventory item-quantity) })
                )
                
                (map-set customer-purchase-history
                  { buyer-address: tx-sender, purchase-identifier: transaction-identifier }
                  {
                    product-identifier: item-product-id,
                    units-purchased: item-quantity,
                    total-payment: payment-amount,
                    block-timestamp: block-height,
                    discount-percent-applied: discount-applied
                  }
                )
                
                (var-set accumulated-platform-revenue (+ (var-get accumulated-platform-revenue) payment-amount))
                (var-set completed-transaction-count (+ (var-get completed-transaction-count) u1))
                
                {
                  transaction-identifier: transaction-identifier,
                  product-identifier: item-product-id,
                  product-name: item-name,
                  quantity-purchased: item-quantity,
                  amount-paid: payment-amount,
                  discount-applied: discount-applied
                }
              )
              {
                transaction-identifier: u0,
                product-identifier: u0,
                product-name: "",
                quantity-purchased: u0,
                amount-paid: u0,
                discount-applied: u0
              }
            )
          )
          {
            transaction-identifier: u0,
            product-identifier: u0,
            product-name: "",
            quantity-purchased: u0,
            amount-paid: u0,
            discount-applied: u0
          }
        )
      )
      {
        transaction-identifier: u0,
        product-identifier: u0,
        product-name: "",
        quantity-purchased: u0,
        amount-paid: u0,
        discount-applied: u0
      }
    )
  )
)

;; Aggregates costs across all items in multi-product order
(define-private (sum-order-total
  (order-entries (list 10 { product-identifier: uint, quantity: uint })))
  
  (fold accumulate-item-price order-entries u0)
)

;; Adds individual item cost to running order total
(define-private (accumulate-item-price
  (order-entry { product-identifier: uint, quantity: uint })
  (accumulated-total uint))
  
  (if (and 
        (product-identifier-exists (get product-identifier order-entry))
        (quantity-within-limits (get quantity order-entry)))
    (let ((item-product-id (get product-identifier order-entry))
          (item-quantity (get quantity order-entry)))
      
      (let ((cost-calculation (compute-order-cost item-product-id item-quantity)))
        (if (is-ok cost-calculation)
          (let ((pricing-info (unwrap-panic cost-calculation))
                (item-total (get final-amount pricing-info)))
            (+ accumulated-total item-total))
          accumulated-total
        )
      )
    )
    accumulated-total
  )
)

;; Validates all items in multi-product order can be fulfilled
(define-private (validate-entire-order
  (order-entries (list 10 { product-identifier: uint, quantity: uint })))
  
  (fold verify-item-fulfillable order-entries true)
)

;; Confirms individual item availability and validity
(define-private (verify-item-fulfillable
  (order-entry { product-identifier: uint, quantity: uint })
  (all-items-valid bool))
  
  (if (not all-items-valid)
    false
    (if (and 
          (product-identifier-exists (get product-identifier order-entry))
          (quantity-within-limits (get quantity order-entry)))
      (let ((item-product-id (get product-identifier order-entry))
            (item-quantity (get quantity order-entry)))
        
        (let ((product-record (fetch-product-details item-product-id)))
          (if (is-some product-record)
            (let ((product-info (unwrap-panic product-record))
                  (current-inventory (get inventory-count product-info))
                  (is-available (get available-for-sale product-info)))
              
              (if (and is-available (>= current-inventory item-quantity))
                (let ((cost-calculation (compute-order-cost item-product-id item-quantity)))
                  (is-ok cost-calculation)
                )
                false
              )
            )
            false
          )
        )
      )
      false
    )
  )
)

;; Executes processing for all items in multi-product order
(define-private (process-all-order-items
  (order-entries (list 10 { product-identifier: uint, quantity: uint }))
  (starting-transaction-id uint))
  
  (fold process-with-incremental-id 
        order-entries 
        { 
          current-transaction-id: starting-transaction-id, 
          completed-items: (list)
        })
)

;; Processes order item with automatically incremented transaction ID
(define-private (process-with-incremental-id
  (order-entry { product-identifier: uint, quantity: uint })
  (processing-context { 
    current-transaction-id: uint, 
    completed-items: (list 10 { 
      transaction-identifier: uint, 
      product-identifier: uint, 
      product-name: (string-ascii 64), 
      quantity-purchased: uint, 
      amount-paid: uint, 
      discount-applied: uint 
    })
  }))
  
  (let ((current-transaction-id (get current-transaction-id processing-context))
        (existing-items (get completed-items processing-context))
        (processed-result (process-single-order-item order-entry current-transaction-id)))
    
    {
      current-transaction-id: (+ current-transaction-id u1),
      completed-items: (default-to 
                        existing-items
                        (as-max-len? 
                          (append existing-items processed-result)
                          u10))
    }
  )
)

;; Processes multiple products in single consolidated transaction
(define-public (execute-multi-product-order 
  (order-entries (list 10 { product-identifier: uint, quantity: uint })))
  (begin
    (asserts! (platform-accepting-orders) (err ERR-MARKETPLACE-SUSPENDED))
    (asserts! (> (len order-entries) u0) (err ERR-ORDER-EMPTY))
    (asserts! (<= (len order-entries) maximum-items-per-order) (err ERR-ORDER-SIZE-EXCEEDED))
    
    (asserts! (validate-entire-order order-entries) (err ERR-TRANSACTION-EXECUTION-FAILED))
    
    (let ((consolidated-payment (sum-order-total order-entries)))
      (try! (stx-transfer? consolidated-payment tx-sender (var-get platform-administrator)))
      
      (let ((starting-transaction-id (var-get next-available-transaction-id))
            (processing-result (process-all-order-items order-entries starting-transaction-id)))
        
        (var-set next-available-transaction-id (+ starting-transaction-id (len order-entries)))
        
        (ok { 
          total-amount-paid: consolidated-payment,
          items-in-order: (len order-entries),
          transaction-details: (get completed-items processing-result),
          order-success: true
        })
      )
    )
  )
)

;; Reassigns contract administration to new address
(define-public (reassign-platform-administrator (new-administrator principal))
  (begin
    (asserts! (caller-is-administrator) (err ERR-UNAUTHORIZED-ACCESS))
    (asserts! (not (is-eq new-administrator tx-sender)) (err ERR-OWNERSHIP-TRANSFER-INVALID))
    (var-set platform-administrator new-administrator)
    (ok true)
  )
)

;; Suspends all marketplace transactions temporarily
(define-public (suspend-marketplace-operations)
  (begin
    (asserts! (caller-is-administrator) (err ERR-UNAUTHORIZED-ACCESS))
    (var-set platform-operational false)
    (ok true)
  )
)

;; Reactivates marketplace for normal operations
(define-public (reactivate-marketplace-operations)
  (begin
    (asserts! (caller-is-administrator) (err ERR-UNAUTHORIZED-ACCESS))
    (var-set platform-operational true)
    (ok true)
  )
)

;; Transfers accumulated revenue to administrator
(define-public (transfer-platform-revenue (withdrawal-amount uint))
  (begin
    (asserts! (caller-is-administrator) (err ERR-UNAUTHORIZED-ACCESS))
    (asserts! (price-within-limits withdrawal-amount) (err ERR-PRICE-INVALID))
    (asserts! (<= withdrawal-amount (var-get accumulated-platform-revenue)) (err ERR-REVENUE-EXCEEDS-BALANCE))
    
    (try! (stx-transfer? withdrawal-amount (var-get platform-administrator) tx-sender))
    (var-set accumulated-platform-revenue (- (var-get accumulated-platform-revenue) withdrawal-amount))
    (ok true)
  )
)