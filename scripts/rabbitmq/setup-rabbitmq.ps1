
# EventHub - RabbitMQ Topology Setup
# Author: Ichraq Elbouhyaoui

$ErrorActionPreference = "Stop"

# Load local environment variables
$root = Join-Path $PSScriptRoot "../.."
$envFile = Join-Path $root ".env"

$config = @{}

Get-Content $envFile | ForEach-Object {
    if ($_ -match '^\s*([^#=\s]+)\s*=(.*)$') {
        $config[$matches[1]] = $matches[2].Trim()
    }
}

$username = $config["RABBITMQ_USER"]
$password = $config["RABBITMQ_PASSWORD"]
$port = $config["RABBITMQ_MANAGEMENT_PORT"]

$baseUrl = "http://localhost:$port/api"
$vhost = "%2F"

$credentials = "${username}:${password}"

$encoded = [Convert]::ToBase64String(
    [Text.Encoding]::UTF8.GetBytes($credentials)
)

$headers = @{
    Authorization = "Basic $encoded"
}

function Invoke-RabbitApi {
    param(
        [string]$Method,
        [string]$Path,
        [hashtable]$Body
    )

    Invoke-RestMethod `
        -Method $Method `
        -Uri "$baseUrl/$Path" `
        -Headers $headers `
        -ContentType "application/json" `
        -Body ($Body | ConvertTo-Json -Depth 10) |
        Out-Null
}

# ==========================================
# 1. Create exchanges
# ==========================================

$exchanges = @(
    "eventhub.commands",
    "eventhub.events",
    "eventhub.dlx"
)

foreach ($exchange in $exchanges) {

    Invoke-RabbitApi -Method PUT `
        -Path "exchanges/$vhost/$exchange" `
        -Body @{
            type = "topic"
            durable = $true
            auto_delete = $false
            internal = $false
            arguments = @{}
        }

    Write-Host "Exchange created: $exchange" `
        -ForegroundColor Green
}

# ==========================================
# 2. Create main queues and DLQs
# ==========================================

$services = @(
    "event",
    "booking",
    "payment",
    "query",
    "ticket-generator",
    "notification"
)

foreach ($service in $services) {

    $queue = "$service.queue"
    $dlq = "$service.dlq"

    # Dead Letter Queue
    Invoke-RabbitApi -Method PUT `
        -Path "queues/$vhost/$dlq" `
        -Body @{
            durable = $true
            auto_delete = $false
            arguments = @{}
        }

    # Main Queue
    Invoke-RabbitApi -Method PUT `
        -Path "queues/$vhost/$queue" `
        -Body @{
            durable = $true
            auto_delete = $false
            arguments = @{
                "x-dead-letter-exchange" = "eventhub.dlx"
                "x-dead-letter-routing-key" = $dlq
            }
        }

    # Bind DLQ to dead letter exchange
    Invoke-RabbitApi -Method POST `
        -Path "bindings/$vhost/e/eventhub.dlx/q/$dlq" `
        -Body @{
            routing_key = $dlq
            arguments = @{}
        }

    Write-Host "Queues created: $queue and $dlq" `
        -ForegroundColor Green
}

# ==========================================
# 3. Binding helper
# ==========================================

function Add-Binding {
    [CmdletBinding()]
    param(
        [string]$Exchange,
        [string]$Queue,
        [string]$RoutingKey
    )

    Invoke-RabbitApi -Method POST `
        -Path "bindings/$vhost/e/$Exchange/q/$Queue" `
        -Body @{
            routing_key = $RoutingKey
            arguments = @{}
        }

    Write-Verbose "$Exchange -> $Queue : $RoutingKey" -Verbose
}

# ==========================================
# 4. Command bindings
# ==========================================

Add-Binding "eventhub.commands" "event.queue" "event.*"

Add-Binding "eventhub.commands" "payment.queue" "payment.*"

# ==========================================
# 5. Booking event bindings
# ==========================================

$bookingKeys = @(
    "reservation.*",
    "payment.*",
    "refund.*",
    "ticket.document.*",
    "event.cancelled"
)

foreach ($key in $bookingKeys) {
    Add-Binding "eventhub.events" "booking.queue" $key
}

# ==========================================
# 6. Query event bindings
# ==========================================

$queryKeys = @(
    "event.*",
    "ticket-type.*",
    "reservation.held",
    "reservation.confirmed",
    "reservation.expired",
    "reservation.released",
    "reservation.sold-restored",
    "payment.succeeded",
    "refund.succeeded",
    "order.created",
    "order.confirmed",
    "order.cancelled",
    "order.refunded",
    "ticket.issued",
    "ticket.checked-in",
    "ticket.cancelled"
)

foreach ($key in $queryKeys) {
    Add-Binding "eventhub.events" "query.queue" $key
}

# ==========================================
# 7. Ticket Generator binding
# ==========================================

Add-Binding `
    "eventhub.events" `
    "ticket-generator.queue" `
    "ticket.issued"

# ==========================================
# 8. Notification bindings
# ==========================================

$notificationKeys = @(
    "order.confirmed",
    "order.failed",
    "order.expired",
    "order.cancelled",
    "order.refunded",
    "event.cancelled"
)

foreach ($key in $notificationKeys) {
    Add-Binding "eventhub.events" "notification.queue" $key
}

Write-Host ""
Write-Host "========================================" `
    -ForegroundColor Green
Write-Host "RabbitMQ topology configured successfully" `
    -ForegroundColor Green
Write-Host "========================================" `
    -ForegroundColor Green
