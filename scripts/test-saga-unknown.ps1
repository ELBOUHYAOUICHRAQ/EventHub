
$ErrorActionPreference = "Stop"

$baseUrl = "http://localhost:8080"

$ticketId = "00498f49-e4cf-4d50-bd0e-7c8ff265d884"

function Get-Stock {
    $result = docker exec eventhub-postgres psql `
        -U event_user -d event_db -t -A `
        -c "SELECT available_quantity FROM ticket_types WHERE id='$ticketId';"

    if ($LASTEXITCODE -ne 0 -or -not "$result".Trim()) {
        throw "Cannot retrieve stock"
    }

    return [int]"$result".Trim()
}

$stockBefore = Get-Stock

if ($stockBefore -lt 2) {
    throw "Insufficient stock"
}

$body = @{
    attendeeId = [guid]::NewGuid().ToString()
    eventId = "e1e7f4e9-5427-4e9c-85ea-25540a93aecc"
    items = @(
        @{
            ticketTypeId = $ticketId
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

for ($i = 0; $i -lt 30; $i++) {

    $order = Invoke-RestMethod `
        -Uri "$baseUrl/api/orders/$orderId" `
        -TimeoutSec 5

    if ($order.status -eq "RESERVED") {
        break
    }

    if ($order.status -in @("FAILED","EXPIRED")) {
        throw "Reservation failed"
    }

    Start-Sleep -Seconds 1
}

if ($order.status -ne "RESERVED") {
    throw "Reservation timeout"
}

Invoke-RestMethod `
    -Method Post `
    -Uri "$baseUrl/api/orders/$orderId/pay" `
    -TimeoutSec 15 | Out-Null

for ($i = 0; $i -lt 45; $i++) {

    $order = Invoke-RestMethod `
        -Uri "$baseUrl/api/orders/$orderId" `
        -TimeoutSec 5

    Write-Host "Order status: $($order.status)"

    if ($order.status -in @(
        "PAYMENT_UNKNOWN","CONFIRMED","FAILED"
    )) {
        break
    }

    Start-Sleep -Seconds 1
}

$paymentStatus = docker exec eventhub-postgres psql `
    -U payment_user -d payment_db -t -A `
    -c "SELECT status FROM payments WHERE order_id='$orderId';"

if ($LASTEXITCODE -ne 0) {
    throw "Payment query failed"
}

$reservationStatus = docker exec eventhub-postgres psql `
    -U event_user -d event_db -t -A `
    -c "SELECT status FROM reservations WHERE order_id='$orderId';"

if ($LASTEXITCODE -ne 0) {
    throw "Reservation query failed"
}

$stockAfter = Get-Stock

Write-Host "`n===== UNKNOWN PAYMENT RESULTS ====="

Write-Host "Order: $($order.status)"
Write-Host "Payment: $paymentStatus"
Write-Host "Reservation: $reservationStatus"
Write-Host "Stock before: $stockBefore"
Write-Host "Stock after: $stockAfter"

if ($order.status -eq "PAYMENT_UNKNOWN" -and
    "$paymentStatus".Trim() -eq "UNKNOWN" -and
    "$reservationStatus".Trim() -eq "PAYMENT_PENDING" -and
    $stockAfter -eq ($stockBefore - 2)) {

    Write-Host "PASS: UNKNOWN PAYMENT HANDLING" `
        -ForegroundColor Green

    Write-Host "PASS: RESERVED STOCK PROTECTED" `
        -ForegroundColor Green

} else {
    throw "Unknown payment validation failed"
}
