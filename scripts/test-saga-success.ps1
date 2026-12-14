
$ErrorActionPreference = "Stop"

$baseUrl = "http://localhost:8080"

# ==========================================
# 1. Verify infrastructure
# ==========================================

Write-Host "===== HEALTH CHECK =====" -ForegroundColor Cyan

$ports = @(8080, 8081, 8082, 8083)

foreach ($port in $ports) {

    $health = Invoke-RestMethod `
        -Uri "http://localhost:$port/actuator/health" `
        -TimeoutSec 5

    if ($health.status -ne "UP") {
        throw "Service $port is not UP"
    }

    Write-Host "Port ${port}: UP" -ForegroundColor Green
}

$provider = Invoke-RestMethod `
    -Uri "http://127.0.0.1:8090/health" `
    -TimeoutSec 5

if ($provider.status -ne "UP") {
    throw "Mock Provider unavailable"
}

Write-Host "Mock Provider: UP" -ForegroundColor Green

$queues = docker exec eventhub-rabbitmq rabbitmqctl list_queues name messages consumers

if ($LASTEXITCODE -ne 0) {
    throw "RabbitMQ verification failed"
}

if (-not ($queues -match '^payment\.queue\s+\d+\s+[1-9]\d*\s*$')) {
    throw "Payment queue has no consumer"
}

$root = (Resolve-Path "$PSScriptRoot/..").Path

$outbox = Get-ChildItem `
    "$root/backend/payment-service/src/main/java" `
    -Recurse -Filter *.java |
    Select-String -Pattern 'eventProducer\.publish\(saved\)'

if (-not $outbox) {
    throw "Payment Outbox connection is missing"
}

# ==========================================
# 2. Create order
# ==========================================

Write-Host "`n===== CREATE ORDER =====" -ForegroundColor Cyan

$body = @{
    attendeeId = [guid]::NewGuid().ToString()
    eventId = "e1e7f4e9-5427-4e9c-85ea-25540a93aecc"
    items = @(
        @{
            ticketTypeId = "00498f49-e4cf-4d50-bd0e-7c8ff265d884"
            quantity = 2
        }
    )
} | ConvertTo-Json -Depth 10

$order = Invoke-RestMethod `
    -Method Post `
    -Uri "$baseUrl/api/orders" `
    -ContentType "application/json" `
    -Body $body `
    -TimeoutSec 15

$orderId = $order.id

Write-Host "Order ID: $orderId"
Write-Host "Initial status: $($order.status)"

# ==========================================
# 3. Wait for reservation
# ==========================================

Write-Host "`n===== RESERVATION =====" -ForegroundColor Cyan

for ($i = 0; $i -lt 30; $i++) {

    $order = Invoke-RestMethod `
        -Uri "$baseUrl/api/orders/$orderId" `
        -TimeoutSec 5

    Write-Host "Order status: $($order.status)"

    if ($order.status -eq "RESERVED") {
        break
    }

    if ($order.status -in @("FAILED", "EXPIRED")) {
        throw "Reservation failed"
    }

    Start-Sleep -Seconds 1
}

if ($order.status -ne "RESERVED") {
    throw "Reservation timeout"
}

Write-Host "PASS: Reservation created" -ForegroundColor Green

# ==========================================
# 4. Start payment
# ==========================================

Write-Host "`n===== START PAYMENT =====" -ForegroundColor Cyan

Invoke-RestMethod `
    -Method Post `
    -Uri "$baseUrl/api/orders/$orderId/pay" `
    -TimeoutSec 15 | Out-Null

# ==========================================
# 5. Wait for Saga completion
# ==========================================

Write-Host "`n===== SAGA EXECUTION =====" -ForegroundColor Cyan

for ($i = 0; $i -lt 45; $i++) {

    $order = Invoke-RestMethod `
        -Uri "$baseUrl/api/orders/$orderId" `
        -TimeoutSec 5

    Write-Host "Saga status: $($order.status)"

    if ($order.status -in @(
        "CONFIRMED",
        "FAILED",
        "PAYMENT_UNKNOWN"
    )) {
        break
    }

    Start-Sleep -Seconds 1
}

# ==========================================
# 6. Verify final results
# ==========================================

Write-Host "`n===== BOOKING RESULT =====" -ForegroundColor Cyan

$order | Select-Object id,status,paymentId,totalAmount |
    Format-List

Write-Host "===== PAYMENT DATABASE =====" -ForegroundColor Cyan

docker exec eventhub-postgres psql `
    -U payment_user -d payment_db -P pager=off `
    -c "SELECT order_id,amount,status FROM payments WHERE order_id='$orderId';"

Write-Host "===== EVENT DATABASE =====" -ForegroundColor Cyan

docker exec eventhub-postgres psql `
    -U event_user -d event_db -P pager=off `
    -c "SELECT order_id,quantity,status FROM reservations WHERE order_id='$orderId';"

$paymentStatus = docker exec eventhub-postgres psql `
    -U payment_user -d payment_db -t -A `
    -c "SELECT status FROM payments WHERE order_id='$orderId';"

$reservationStatus = docker exec eventhub-postgres psql `
    -U event_user -d event_db -t -A `
    -c "SELECT status FROM reservations WHERE order_id='$orderId';"

if ($order.status -eq "CONFIRMED" -and
    "$paymentStatus".Trim() -eq "SUCCEEDED" -and
    "$reservationStatus".Trim() -eq "CONFIRMED") {

    Write-Host "`n========================================"
    Write-Host "PASS: DISTRIBUTED SAGA SUCCESS" `
        -ForegroundColor Green
    Write-Host "========================================"

} else {

    throw "Saga validation failed for order $orderId"
}
