;; Distributed Network Infrastructure Monitor Smart Contract
;; A comprehensive blockchain-based monitoring system for distributed network infrastructure.
;; Tracks real-time performance metrics including latency, bandwidth, CPU, memory, and uptime.
;; Automatically validates metrics against configurable thresholds and generates alerts.
;; Provides health scoring, historical analytics, and system-wide health assessment.

;; Access control and validation error codes
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INVALID-METRIC-DATA (err u101))
(define-constant ERR-NODE-NOT-FOUND (err u102))
(define-constant ERR-INVALID-THRESHOLD-VALUES (err u103))
(define-constant ERR-ALERT-NOT-FOUND (err u104))
(define-constant ERR-DUPLICATE-NODE-ID (err u105))

;; System configuration constants
(define-constant maximum-percentage u100)
(define-constant health-score-per-metric u20)
(define-constant maximum-health-score u100)
(define-constant healthy-threshold u80)
(define-constant warning-threshold u50)
(define-constant alert-severity-multiplier u5)
(define-constant time-interval-block u300)

;; Administrative access control
(define-constant contract-administrator tx-sender)

;; Core node registry storing configuration and metadata for each monitored node
(define-map network-node-registry
  { node-identifier: (string-ascii 64) }
  {
    node-display-name: (string-ascii 128),
    node-ip-address: (string-ascii 45),
    operational-status: (string-ascii 16),
    registration-timestamp: uint,
    last-update-timestamp: uint
  }
)

;; Time-series database for storing node performance measurements
(define-map node-performance-metrics
  { node-identifier: (string-ascii 64), measurement-timestamp: uint }
  {
    network-latency-milliseconds: uint,
    packet-loss-percentage: uint,
    bandwidth-megabits-per-second: uint,
    cpu-utilization-percentage: uint,
    memory-utilization-percentage: uint,
    system-uptime-seconds: uint
  }
)

;; Configurable alert threshold definitions per node
(define-map alert-threshold-configuration
  { node-identifier: (string-ascii 64) }
  {
    maximum-latency-threshold: uint,
    maximum-packet-loss-threshold: uint,
    minimum-bandwidth-threshold: uint,
    maximum-cpu-threshold: uint,
    maximum-memory-threshold: uint,
    minimum-uptime-threshold: uint
  }
)

;; Alert tracking and management system
(define-map system-alert-registry
  { alert-identifier: uint }
  {
    associated-node-id: (string-ascii 64),
    alert-category: (string-ascii 32),
    severity-level: (string-ascii 16),
    alert-description: (string-ascii 256),
    creation-timestamp: uint,
    is-resolved: bool,
    resolution-timestamp: (optional uint)
  }
)

;; System-wide state tracking variables
(define-data-var next-available-alert-id uint u1)
(define-data-var total-registered-nodes uint u0)
(define-data-var total-alerts-generated uint u0)

;; Retrieves complete registration information for a specific node
(define-read-only (get-node-details (node-identifier (string-ascii 64)))
  (map-get? network-node-registry { node-identifier: node-identifier })
)

;; Returns the most recent performance metrics recorded for a node
(define-read-only (get-current-node-metrics (node-identifier (string-ascii 64)))
  (let ((current-block-height block-height))
    (map-get? node-performance-metrics { 
      node-identifier: node-identifier, 
      measurement-timestamp: current-block-height 
    })
  )
)

;; Retrieves historical metrics at a specific point in time
(define-read-only (get-historical-metrics (node-identifier (string-ascii 64)) (target-timestamp uint))
  (map-get? node-performance-metrics { 
    node-identifier: node-identifier, 
    measurement-timestamp: target-timestamp 
  })
)

;; Gets the configured alert thresholds for a specific node
(define-read-only (get-node-thresholds (node-identifier (string-ascii 64)))
  (map-get? alert-threshold-configuration { node-identifier: node-identifier })
)

;; Retrieves complete information about a specific alert
(define-read-only (get-alert-details (alert-identifier uint))
  (map-get? system-alert-registry { alert-identifier: alert-identifier })
)

;; Returns aggregate statistics about the monitoring system
(define-read-only (get-monitoring-system-statistics)
  {
    total-nodes: (var-get total-registered-nodes),
    total-alerts: (var-get total-alerts-generated),
    next-alert-id: (var-get next-available-alert-id)
  }
)

;; Verifies if the caller has administrative privileges
(define-read-only (is-authorized-administrator (caller-principal principal))
  (is-eq caller-principal contract-administrator)
)

;; Creates and stores a new alert in the system registry
(define-private (generate-system-alert 
    (node-identifier (string-ascii 64)) 
    (alert-category (string-ascii 32)) 
    (severity-level (string-ascii 16)) 
    (alert-description (string-ascii 256)))
  (let (
    (new-alert-id (var-get next-available-alert-id))
    (current-block-height block-height)
  )
    (begin
      (map-set system-alert-registry
        { alert-identifier: new-alert-id }
        {
          associated-node-id: node-identifier,
          alert-category: alert-category,
          severity-level: severity-level,
          alert-description: alert-description,
          creation-timestamp: current-block-height,
          is-resolved: false,
          resolution-timestamp: none
        }
      )
      (var-set next-available-alert-id (+ new-alert-id u1))
      (var-set total-alerts-generated (+ (var-get total-alerts-generated) u1))
      (ok new-alert-id)
    )
  )
)

;; Validates performance metrics against configured thresholds and generates alerts
(define-private (validate-metrics-against-thresholds 
    (node-identifier (string-ascii 64)) 
    (performance-metrics {
      network-latency-milliseconds: uint,
      packet-loss-percentage: uint,
      bandwidth-megabits-per-second: uint,
      cpu-utilization-percentage: uint,
      memory-utilization-percentage: uint,
      system-uptime-seconds: uint
    }))
  (let (
    (threshold-config (unwrap! (get-node-thresholds node-identifier) (err u0)))
  )
    (begin
      ;; Validate network latency against threshold
      (if (> (get network-latency-milliseconds performance-metrics) 
             (get maximum-latency-threshold threshold-config))
        (begin 
          (unwrap-panic (generate-system-alert node-identifier "high-network-latency" "critical" 
            "Network latency has exceeded the configured threshold"))
          u0)
        u0)
      
      ;; Validate packet loss percentage against threshold
      (if (> (get packet-loss-percentage performance-metrics) 
             (get maximum-packet-loss-threshold threshold-config))
        (begin
          (unwrap-panic (generate-system-alert node-identifier "excessive-packet-loss" "critical"
            "Packet loss percentage has exceeded the configured threshold"))
          u0)
        u0)
      
      ;; Validate bandwidth against minimum threshold
      (if (< (get bandwidth-megabits-per-second performance-metrics) 
             (get minimum-bandwidth-threshold threshold-config))
        (begin
          (unwrap-panic (generate-system-alert node-identifier "insufficient-bandwidth" "warning"
            "Network bandwidth has fallen below the minimum threshold"))
          u0)
        u0)
      
      ;; Validate CPU utilization against threshold
      (if (> (get cpu-utilization-percentage performance-metrics) 
             (get maximum-cpu-threshold threshold-config))
        (begin
          (unwrap-panic (generate-system-alert node-identifier "high-cpu-utilization" "warning"
            "CPU utilization has exceeded the configured threshold"))
          u0)
        u0)
      
      ;; Validate memory utilization against threshold
      (if (> (get memory-utilization-percentage performance-metrics) 
             (get maximum-memory-threshold threshold-config))
        (begin
          (unwrap-panic (generate-system-alert node-identifier "high-memory-utilization" "warning"
            "Memory utilization has exceeded the configured threshold"))
          u0)
        u0)
      
      ;; Validate system uptime against minimum requirement
      (if (< (get system-uptime-seconds performance-metrics) 
             (get minimum-uptime-threshold threshold-config))
        (begin
          (unwrap-panic (generate-system-alert node-identifier "insufficient-uptime" "warning"
            "System uptime has fallen below the minimum threshold"))
          u0)
        u0)
      
      (ok true)
    )
  )
)

;; Registers a new node in the monitoring system
(define-public (add-monitored-node 
    (node-identifier (string-ascii 64)) 
    (node-display-name (string-ascii 128)) 
    (node-ip-address (string-ascii 45)))
  (let ((current-block-height block-height))
    (begin
      (asserts! (is-authorized-administrator tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (> (len node-identifier) u0) ERR-INVALID-METRIC-DATA)
      (asserts! (> (len node-display-name) u0) ERR-INVALID-METRIC-DATA)
      (asserts! (> (len node-ip-address) u0) ERR-INVALID-METRIC-DATA)
      (asserts! (is-none (get-node-details node-identifier)) ERR-DUPLICATE-NODE-ID)
      
      (map-set network-node-registry
        { node-identifier: node-identifier }
        {
          node-display-name: node-display-name,
          node-ip-address: node-ip-address,
          operational-status: "active",
          registration-timestamp: current-block-height,
          last-update-timestamp: current-block-height
        }
      )
      (var-set total-registered-nodes (+ (var-get total-registered-nodes) u1))
      (ok node-identifier)
    )
  )
)

;; Updates the operational status of a registered node
(define-public (modify-node-status 
    (node-identifier (string-ascii 64)) 
    (new-operational-status (string-ascii 16)))
  (let ((current-block-height block-height))
    (begin
      (asserts! (is-authorized-administrator tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (> (len node-identifier) u0) ERR-INVALID-METRIC-DATA)
      (asserts! (> (len new-operational-status) u0) ERR-INVALID-METRIC-DATA)
      
      (let ((existing-node-info (unwrap! (get-node-details node-identifier) ERR-NODE-NOT-FOUND)))
        (begin
          (map-set network-node-registry
            { node-identifier: node-identifier }
            {
              node-display-name: (get node-display-name existing-node-info),
              node-ip-address: (get node-ip-address existing-node-info),
              operational-status: new-operational-status,
              registration-timestamp: (get registration-timestamp existing-node-info),
              last-update-timestamp: current-block-height
            }
          )
          (ok true)
        )
      )
    )
  )
)

;; Configures alert thresholds for a specific node
(define-public (configure-alert-thresholds 
    (node-identifier (string-ascii 64))
    (maximum-latency uint) 
    (maximum-packet-loss uint) 
    (minimum-bandwidth uint)
    (maximum-cpu uint) 
    (maximum-memory uint) 
    (minimum-uptime uint))
  (begin
    (asserts! (is-authorized-administrator tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-some (get-node-details node-identifier)) ERR-NODE-NOT-FOUND)
    (asserts! (and (<= maximum-packet-loss maximum-percentage) 
                   (<= maximum-cpu maximum-percentage)
                   (<= maximum-memory maximum-percentage)) ERR-INVALID-THRESHOLD-VALUES)
    (asserts! (> maximum-latency u0) ERR-INVALID-THRESHOLD-VALUES)
    (asserts! (> minimum-bandwidth u0) ERR-INVALID-THRESHOLD-VALUES)
    (asserts! (> minimum-uptime u0) ERR-INVALID-THRESHOLD-VALUES)
    
    (map-set alert-threshold-configuration
      { node-identifier: node-identifier }
      {
        maximum-latency-threshold: maximum-latency,
        maximum-packet-loss-threshold: maximum-packet-loss,
        minimum-bandwidth-threshold: minimum-bandwidth,
        maximum-cpu-threshold: maximum-cpu,
        maximum-memory-threshold: maximum-memory,
        minimum-uptime-threshold: minimum-uptime
      }
    )
    (ok true)
  )
)

;; Records new performance metrics and triggers automatic threshold validation
(define-public (submit-performance-metrics 
    (node-identifier (string-ascii 64))
    (network-latency uint) 
    (packet-loss uint) 
    (bandwidth uint)
    (cpu-usage uint) 
    (memory-usage uint) 
    (uptime uint))
  (let (
    (current-block-height block-height)
    (metric-snapshot {
      network-latency-milliseconds: network-latency,
      packet-loss-percentage: packet-loss,
      bandwidth-megabits-per-second: bandwidth,
      cpu-utilization-percentage: cpu-usage,
      memory-utilization-percentage: memory-usage,
      system-uptime-seconds: uptime
    })
  )
    (begin
      (asserts! (is-authorized-administrator tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (is-some (get-node-details node-identifier)) ERR-NODE-NOT-FOUND)
      (asserts! (and (<= packet-loss maximum-percentage)
                     (<= cpu-usage maximum-percentage)
                     (<= memory-usage maximum-percentage)) ERR-INVALID-METRIC-DATA)
      
      (map-set node-performance-metrics
        { node-identifier: node-identifier, measurement-timestamp: current-block-height }
        metric-snapshot
      )
      
      ;; Automatically validate thresholds if configured
      (if (is-some (get-node-thresholds node-identifier))
        (try! (validate-metrics-against-thresholds node-identifier metric-snapshot))
        true)
      
      (ok current-block-height)
    )
  )
)

;; Marks an alert as resolved with timestamp
(define-public (mark-alert-resolved (alert-identifier uint))
  (let (
    (existing-alert-info (unwrap! (get-alert-details alert-identifier) ERR-ALERT-NOT-FOUND))
    (current-block-height block-height)
  )
    (begin
      (asserts! (is-authorized-administrator tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (is-eq (get is-resolved existing-alert-info) false) ERR-ALERT-NOT-FOUND)
      
      (map-set system-alert-registry
        { alert-identifier: alert-identifier }
        (merge existing-alert-info {
          is-resolved: true,
          resolution-timestamp: (some current-block-height)
        })
      )
      (ok true)
    )
  )
)

;; Removes a node from the monitoring system
(define-public (remove-monitored-node (node-identifier (string-ascii 64)))
  (begin
    (asserts! (is-authorized-administrator tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-some (get-node-details node-identifier)) ERR-NODE-NOT-FOUND)
    
    (map-delete network-node-registry { node-identifier: node-identifier })
    (map-delete alert-threshold-configuration { node-identifier: node-identifier })
    (var-set total-registered-nodes (- (var-get total-registered-nodes) u1))
    (ok true)
  )
)

;; Calculates a health score based on threshold compliance (0-100 scale)
(define-public (calculate-node-health-score (node-identifier (string-ascii 64)))
  (let (
    (current-metrics (unwrap! (get-current-node-metrics node-identifier) ERR-NODE-NOT-FOUND))
    (threshold-config (unwrap! (get-node-thresholds node-identifier) ERR-NODE-NOT-FOUND))
  )
    (let (
      (latency-health-score (if (<= (get network-latency-milliseconds current-metrics) 
            (get maximum-latency-threshold threshold-config)) 
            health-score-per-metric u0))
      (packet-loss-health-score (if (<= (get packet-loss-percentage current-metrics) 
            (get maximum-packet-loss-threshold threshold-config)) 
            health-score-per-metric u0))
      (bandwidth-health-score (if (>= (get bandwidth-megabits-per-second current-metrics) 
            (get minimum-bandwidth-threshold threshold-config)) 
            health-score-per-metric u0))
      (cpu-health-score (if (<= (get cpu-utilization-percentage current-metrics) 
            (get maximum-cpu-threshold threshold-config)) 
            health-score-per-metric u0))
      (memory-health-score (if (<= (get memory-utilization-percentage current-metrics) 
            (get maximum-memory-threshold threshold-config)) 
            health-score-per-metric u0))
    )
      (ok (+ latency-health-score packet-loss-health-score bandwidth-health-score 
             cpu-health-score memory-health-score))
    )
  )
)

;; Counts the number of unresolved alerts for a specific node
(define-public (count-unresolved-alerts-for-node (node-identifier (string-ascii 64)))
  (begin
    (asserts! (is-some (get-node-details node-identifier)) ERR-NODE-NOT-FOUND)
    (ok (fold accumulate-node-alert-count 
         (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20) 
         { node-identifier: node-identifier, alert-count: u0 }))
  )
)

;; Helper function to accumulate unresolved alerts for a node
(define-private (accumulate-node-alert-count 
    (alert-identifier uint) 
    (accumulator { node-identifier: (string-ascii 64), alert-count: uint }))
  (let ((alert-data (map-get? system-alert-registry { alert-identifier: alert-identifier })))
    (match alert-data
      alert-record (if (and (is-eq (get associated-node-id alert-record) 
                                   (get node-identifier accumulator))
                           (is-eq (get is-resolved alert-record) false))
                      (merge accumulator { alert-count: (+ (get alert-count accumulator) u1) })
                      accumulator)
      accumulator)
  )
)

;; Retrieves metrics within a specified time range
(define-public (fetch-metrics-in-range 
    (node-identifier (string-ascii 64)) 
    (range-start-time uint) 
    (range-end-time uint))
  (begin
    (asserts! (is-some (get-node-details node-identifier)) ERR-NODE-NOT-FOUND)
    (asserts! (> range-end-time range-start-time) ERR-INVALID-METRIC-DATA)
    (ok (fold collect-metrics-in-time-range 
         (list range-start-time (+ range-start-time time-interval-block) 
               (+ range-start-time (* time-interval-block u2)) 
               (+ range-start-time (* time-interval-block u3)) 
               (+ range-start-time (* time-interval-block u4)) 
               (+ range-start-time (* time-interval-block u5)) 
               (+ range-start-time (* time-interval-block u6)) 
               (+ range-start-time (* time-interval-block u7)))
         { node-identifier: node-identifier, collected-metrics: (list), 
           range-end-time: range-end-time }))
  )
)

;; Helper function to collect metrics within a time range
(define-private (collect-metrics-in-time-range 
    (measurement-timestamp uint) 
    (accumulator { 
      node-identifier: (string-ascii 64), 
      collected-metrics: (list 10 (optional {
        network-latency-milliseconds: uint, 
        packet-loss-percentage: uint, 
        bandwidth-megabits-per-second: uint,
        cpu-utilization-percentage: uint, 
        memory-utilization-percentage: uint, 
        system-uptime-seconds: uint
      })), 
      range-end-time: uint 
    }))
  (if (<= measurement-timestamp (get range-end-time accumulator))
    (let ((metric-data (map-get? node-performance-metrics 
          { node-identifier: (get node-identifier accumulator), 
            measurement-timestamp: measurement-timestamp })))
      (merge accumulator { 
        collected-metrics: (unwrap-panic (as-max-len? 
          (append (get collected-metrics accumulator) metric-data) u10))
      }))
    accumulator)
)

;; Provides comprehensive system-wide health assessment
(define-public (assess-system-wide-health)
  (let (
    (total-nodes (var-get total-registered-nodes))
    (total-alerts (var-get total-alerts-generated))
  )
    (if (> total-nodes u0)
      (let (
        (active-alert-count (fold count-all-unresolved-alerts 
             (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20 
                   u21 u22 u23 u24 u25 u26 u27 u28 u29 u30 u31 u32 u33 u34 u35 u36 u37 u38 u39 u40
                   u41 u42 u43 u44 u45 u46 u47 u48 u49 u50) u0))
        (system-health-percentage (if (> active-alert-count u0)
                           (if (>= (* active-alert-count maximum-health-score) 
                                   (* total-nodes health-score-per-metric))
                             u0
                             (- maximum-health-score 
                                (/ (* active-alert-count maximum-health-score) 
                                   (* total-nodes alert-severity-multiplier))))
                           maximum-health-score))
      )
        (ok {
          total-nodes: total-nodes,
          total-alerts: total-alerts,
          active-alerts: active-alert-count,
          health-percentage: system-health-percentage,
          system-status: (if (>= system-health-percentage healthy-threshold) "healthy" 
                    (if (>= system-health-percentage warning-threshold) "warning" "critical"))
        }))
      (ok {
        total-nodes: u0,
        total-alerts: u0,
        active-alerts: u0,
        health-percentage: maximum-health-score,
        system-status: "no-nodes-registered"
      }))
  )
)

;; Helper function to count all unresolved alerts across the system
(define-private (count-all-unresolved-alerts (alert-identifier uint) (current-count uint))
  (let ((alert-data (map-get? system-alert-registry { alert-identifier: alert-identifier })))
    (match alert-data
      alert-record (if (is-eq (get is-resolved alert-record) false)
                      (+ current-count u1)
                      current-count)
      current-count)
  )
)

;; Retrieves complete alert history for a specific node
(define-public (fetch-node-alert-history (node-identifier (string-ascii 64)))
  (begin
    (asserts! (is-some (get-node-details node-identifier)) ERR-NODE-NOT-FOUND)
    (ok (fold collect-alerts-for-node 
         (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20
               u21 u22 u23 u24 u25 u26 u27 u28 u29 u30)
         { node-identifier: node-identifier, alert-history: (list) }))
  )
)

;; Helper function to collect all alerts associated with a node
(define-private (collect-alerts-for-node 
    (alert-identifier uint) 
    (accumulator { node-identifier: (string-ascii 64), alert-history: (list 30 uint) }))
  (let ((alert-data (map-get? system-alert-registry { alert-identifier: alert-identifier })))
    (match alert-data
      alert-record (if (is-eq (get associated-node-id alert-record) 
                              (get node-identifier accumulator))
                      (merge accumulator { 
                        alert-history: (unwrap-panic (as-max-len? 
                          (append (get alert-history accumulator) alert-identifier) u30))
                      })
                      accumulator)
      accumulator)
  )
)

;; Batch updates operational status for multiple nodes
(define-public (batch-update-node-status 
    (node-identifier-list (list 10 (string-ascii 64))) 
    (new-operational-status (string-ascii 16)))
  (let ((current-block-height block-height))
    (begin
      (asserts! (is-authorized-administrator tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (> (len new-operational-status) u0) ERR-INVALID-METRIC-DATA)
      (ok (fold apply-status-update-to-node node-identifier-list 
           { status: new-operational-status, 
             nodes-updated: u0, 
             block-height: current-block-height }))
    )
  )
)

;; Helper function for applying status updates in batch operations
(define-private (apply-status-update-to-node 
    (node-identifier (string-ascii 64)) 
    (accumulator { 
      status: (string-ascii 16), 
      nodes-updated: uint, 
      block-height: uint 
    }))
  (let ((existing-node-info (map-get? network-node-registry { node-identifier: node-identifier })))
    (match existing-node-info
      node-info (begin
        (map-set network-node-registry
          { node-identifier: node-identifier }
          (merge node-info {
            operational-status: (get status accumulator),
            last-update-timestamp: (get block-height accumulator)
          })
        )
        (merge accumulator { nodes-updated: (+ (get nodes-updated accumulator) u1) }))
      accumulator)
  )
)

;; Calculates average metrics over a specified time period
(define-public (compute-average-metrics 
    (node-identifier (string-ascii 64)) 
    (time-period-blocks uint))
  (let (
    (current-block-height block-height)
    (period-start-time (- current-block-height time-period-blocks))
  )
    (begin
      (asserts! (is-some (get-node-details node-identifier)) ERR-NODE-NOT-FOUND)
      (ok (fold accumulate-metrics-for-average
           (list period-start-time (+ period-start-time time-interval-block) 
                 (+ period-start-time (* time-interval-block u2)) 
                 (+ period-start-time (* time-interval-block u3)) 
                 (+ period-start-time (* time-interval-block u4)) 
                 (+ period-start-time (* time-interval-block u5)) 
                 (+ period-start-time (* time-interval-block u6)) 
                 (+ period-start-time (* time-interval-block u7)) 
                 (+ period-start-time (* time-interval-block u8)) 
                 (+ period-start-time (* time-interval-block u9)))
           { 
             node-identifier: node-identifier, 
             total-latency: u0, 
             total-cpu: u0, 
             total-memory: u0, 
             measurement-count: u0,
             period-end-time: current-block-height
           }))
    )
  )
)

;; Helper function to accumulate metrics for averaging calculations
(define-private (accumulate-metrics-for-average 
    (measurement-timestamp uint) 
    (accumulator { 
      node-identifier: (string-ascii 64), 
      total-latency: uint, 
      total-cpu: uint, 
      total-memory: uint, 
      measurement-count: uint, 
      period-end-time: uint 
    }))
  (if (<= measurement-timestamp (get period-end-time accumulator))
    (let ((metric-data (map-get? node-performance-metrics 
          { node-identifier: (get node-identifier accumulator), 
            measurement-timestamp: measurement-timestamp })))
      (match metric-data
        metrics (merge accumulator {
          total-latency: (+ (get total-latency accumulator) 
                           (get network-latency-milliseconds metrics)),
          total-cpu: (+ (get total-cpu accumulator) 
                       (get cpu-utilization-percentage metrics)),
          total-memory: (+ (get total-memory accumulator) 
                          (get memory-utilization-percentage metrics)),
          measurement-count: (+ (get measurement-count accumulator) u1)
        })
        accumulator))
    accumulator)
)