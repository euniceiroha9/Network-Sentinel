# Distributed Network Infrastructure Monitor Smart Contract

## Overview

A comprehensive blockchain-based monitoring system for distributed network infrastructure built on the Stacks blockchain using Clarity smart contract language. This contract tracks real-time performance metrics, validates them against configurable thresholds, generates automated alerts, and provides health scoring and analytics capabilities.

## Features

### Core Functionality

- **Node Registry Management**: Register, update, and remove network nodes from the monitoring system
- **Real-time Metrics Collection**: Track six critical performance indicators per node
- **Automated Alert Generation**: Threshold-based automatic alert creation with severity levels
- **Health Scoring**: Calculate individual node and system-wide health scores (0-100 scale)
- **Historical Analytics**: Query historical metrics and calculate averages over time periods
- **Alert Management**: Track, query, and resolve system alerts

### Performance Metrics Tracked

1. Network Latency (milliseconds)
2. Packet Loss Percentage (0-100%)
3. Bandwidth (Mbps)
4. CPU Utilization (0-100%)
5. Memory Utilization (0-100%)
6. System Uptime (seconds)

## Architecture

### Data Structures

#### Network Node Registry
Stores configuration and metadata for each monitored node:
- Node identifier (64-character ASCII string)
- Display name (128-character ASCII string)
- IP address (45-character ASCII string, supports IPv6)
- Operational status (16-character ASCII string)
- Registration timestamp
- Last update timestamp

#### Node Performance Metrics
Time-series database storing performance measurements:
- Node identifier
- Measurement timestamp (block height)
- All six performance metrics

#### Alert Threshold Configuration
Per-node configurable thresholds:
- Maximum latency threshold
- Maximum packet loss threshold
- Minimum bandwidth threshold
- Maximum CPU threshold
- Maximum memory threshold
- Minimum uptime threshold

#### System Alert Registry
Tracks all generated alerts:
- Alert identifier (unique uint)
- Associated node ID
- Alert category (32-character ASCII string)
- Severity level ("critical" or "warning")
- Alert description (256-character ASCII string)
- Creation timestamp
- Resolution status (boolean)
- Resolution timestamp (optional)

## Error Codes

- **ERR-UNAUTHORIZED-ACCESS (u100)**: Caller lacks administrative privileges
- **ERR-INVALID-METRIC-DATA (u101)**: Provided metric data is invalid
- **ERR-NODE-NOT-FOUND (u102)**: Specified node does not exist
- **ERR-INVALID-THRESHOLD-VALUES (u103)**: Threshold configuration is invalid
- **ERR-ALERT-NOT-FOUND (u104)**: Specified alert does not exist
- **ERR-DUPLICATE-NODE-ID (u105)**: Node identifier already exists

## Public Functions

### Node Management

#### add-monitored-node
```clarity
(add-monitored-node (node-identifier (string-ascii 64)) 
                    (node-display-name (string-ascii 128)) 
                    (node-ip-address (string-ascii 45)))
```
Registers a new node in the monitoring system. Returns the node identifier on success.

**Requirements**: Administrator privileges

#### modify-node-status
```clarity
(modify-node-status (node-identifier (string-ascii 64)) 
                    (new-operational-status (string-ascii 16)))
```
Updates the operational status of a registered node.

**Requirements**: Administrator privileges, node must exist

#### remove-monitored-node
```clarity
(remove-monitored-node (node-identifier (string-ascii 64)))
```
Removes a node from the monitoring system and deletes associated configurations.

**Requirements**: Administrator privileges, node must exist

#### batch-update-node-status
```clarity
(batch-update-node-status (node-identifier-list (list 10 (string-ascii 64))) 
                         (new-operational-status (string-ascii 16)))
```
Updates operational status for multiple nodes simultaneously (up to 10 nodes).

**Requirements**: Administrator privileges

### Threshold Configuration

#### configure-alert-thresholds
```clarity
(configure-alert-thresholds (node-identifier (string-ascii 64))
                           (maximum-latency uint) 
                           (maximum-packet-loss uint) 
                           (minimum-bandwidth uint)
                           (maximum-cpu uint) 
                           (maximum-memory uint) 
                           (minimum-uptime uint))
```
Configures alert thresholds for a specific node. Percentage values must be between 0-100.

**Requirements**: Administrator privileges, node must exist

### Metrics Submission

#### submit-performance-metrics
```clarity
(submit-performance-metrics (node-identifier (string-ascii 64))
                           (network-latency uint) 
                           (packet-loss uint) 
                           (bandwidth uint)
                           (cpu-usage uint) 
                           (memory-usage uint) 
                           (uptime uint))
```
Records new performance metrics for a node. Automatically validates against configured thresholds and generates alerts if violations are detected. Returns the measurement timestamp (block height).

**Requirements**: Administrator privileges, node must exist, percentage values must be 0-100

### Alert Management

#### mark-alert-resolved
```clarity
(mark-alert-resolved (alert-identifier uint))
```
Marks an alert as resolved with the current timestamp.

**Requirements**: Administrator privileges, alert must exist and be unresolved

### Health Assessment

#### calculate-node-health-score
```clarity
(calculate-node-health-score (node-identifier (string-ascii 64)))
```
Calculates a health score (0-100) for a node based on threshold compliance. Each metric contributes 20 points to the total score.

**Requirements**: Node must exist with configured thresholds and current metrics

#### assess-system-wide-health
```clarity
(assess-system-wide-health)
```
Provides comprehensive system-wide health assessment including:
- Total registered nodes
- Total alerts generated
- Active unresolved alerts
- Overall health percentage
- System status ("healthy", "warning", "critical", or "no-nodes-registered")

**Health Status Thresholds**:
- Healthy: 80% or above
- Warning: 50-79%
- Critical: Below 50%

### Analytics Functions

#### count-unresolved-alerts-for-node
```clarity
(count-unresolved-alerts-for-node (node-identifier (string-ascii 64)))
```
Returns the count of unresolved alerts for a specific node.

**Requirements**: Node must exist

#### fetch-node-alert-history
```clarity
(fetch-node-alert-history (node-identifier (string-ascii 64)))
```
Retrieves complete alert history (up to 30 alerts) for a specific node.

**Requirements**: Node must exist

#### fetch-metrics-in-range
```clarity
(fetch-metrics-in-range (node-identifier (string-ascii 64)) 
                        (range-start-time uint) 
                        (range-end-time uint))
```
Retrieves metrics within a specified time range (up to 8 data points).

**Requirements**: Node must exist, end time must be greater than start time

#### compute-average-metrics
```clarity
(compute-average-metrics (node-identifier (string-ascii 64)) 
                        (time-period-blocks uint))
```
Calculates average latency, CPU, and memory metrics over a specified time period (up to 10 data points).

**Requirements**: Node must exist

## Read-Only Functions

### get-node-details
```clarity
(get-node-details (node-identifier (string-ascii 64)))
```
Returns complete registration information for a node.

### get-current-node-metrics
```clarity
(get-current-node-metrics (node-identifier (string-ascii 64)))
```
Returns the most recent performance metrics for a node.

### get-historical-metrics
```clarity
(get-historical-metrics (node-identifier (string-ascii 64)) (target-timestamp uint))
```
Retrieves metrics at a specific timestamp.

### get-node-thresholds
```clarity
(get-node-thresholds (node-identifier (string-ascii 64)))
```
Returns configured alert thresholds for a node.

### get-alert-details
```clarity
(get-alert-details (alert-identifier uint))
```
Returns complete information about a specific alert.

### get-monitoring-system-statistics
```clarity
(get-monitoring-system-statistics)
```
Returns aggregate statistics about the monitoring system.

### is-authorized-administrator
```clarity
(is-authorized-administrator (caller-principal principal))
```
Verifies if a principal has administrative privileges.

## Constants and Configuration

- **maximum-percentage**: 100 (for percentage validations)
- **health-score-per-metric**: 20 (each metric contributes 20 points)
- **maximum-health-score**: 100
- **healthy-threshold**: 80 (health percentage threshold)
- **warning-threshold**: 50 (health percentage threshold)
- **alert-severity-multiplier**: 5 (used in system health calculations)
- **time-interval-block**: 300 (standard time interval in blocks)

## Access Control

All write operations require administrator privileges. The contract administrator is set to the transaction sender who deploys the contract. Only the administrator can:
- Register and remove nodes
- Update node status
- Configure thresholds
- Submit metrics
- Resolve alerts

## Alert Categories and Severity Levels

### Alert Categories
- high-network-latency
- excessive-packet-loss
- insufficient-bandwidth
- high-cpu-utilization
- high-memory-utilization
- insufficient-uptime

### Severity Levels
- **critical**: For network-related issues (latency, packet loss)
- **warning**: For resource utilization issues (CPU, memory, bandwidth, uptime)

## Usage Examples

### Register a New Node
```clarity
(contract-call? .network-monitor add-monitored-node 
  "node-001" 
  "Production Server 1" 
  "192.168.1.100")
```

### Configure Thresholds
```clarity
(contract-call? .network-monitor configure-alert-thresholds 
  "node-001" 
  u200      ;; max latency (ms)
  u5        ;; max packet loss (%)
  u100      ;; min bandwidth (Mbps)
  u80       ;; max CPU (%)
  u90       ;; max memory (%)
  u3600)    ;; min uptime (seconds)
```

### Submit Performance Metrics
```clarity
(contract-call? .network-monitor submit-performance-metrics 
  "node-001" 
  u150      ;; latency
  u2        ;; packet loss
  u500      ;; bandwidth
  u65       ;; CPU usage
  u75       ;; memory usage
  u86400)   ;; uptime
```

### Check Node Health
```clarity
(contract-call? .network-monitor calculate-node-health-score "node-001")
```

### Get System Status
```clarity
(contract-call? .network-monitor assess-system-wide-health)
```

## Limitations

- Maximum 10 nodes can be batch-updated simultaneously
- Alert history limited to 30 alerts per node
- Metrics range queries limited to 8 data points
- Average calculations limited to 10 data points
- Unresolved alert counting limited to 50 alerts system-wide
- All operations are timestamped using block height