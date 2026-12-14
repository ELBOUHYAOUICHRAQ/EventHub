
$ErrorActionPreference = "Stop"

$baseUrl = "http://localhost:8080"

$eventId = "e1e7f4e9-5427-4e9c-85ea-25540a93aecc"

# 1. Create ticket type

Write-Host "`n===== CREATE TICKET TYPE =====" -ForegroundColor Cyan

$ticketBody = @{
    name = "Standard"
    price = 150.00
    capacity = 100
} | ConvertTo-Json

$ticket = Invoke-RestMethod `
    -Method Post `
    -Uri "$baseUrl/api/events/$eventId/ticket-types" `
    -ContentType "application/json" `
    -Body $ticketBody `
    -TimeoutSec 10

$ticket | ConvertTo-Json -Depth 5

# 2. Test invalid publication

Write-Host "`n===== INVALID PUBLICATION TEST =====" -ForegroundColor Cyan

$httpCode = curl.exe -s --max-time 5 `
    -o NUL -w "%{http_code}" `
    -X POST "$baseUrl/api/events/$eventId/publish"

if ($httpCode -ne "409") {
    throw "Expected HTTP 409 but received $httpCode"
}

Write-Host "PASS: Publication before approval rejected" -ForegroundColor Green

# 3. Submit event

Write-Host "`n===== SUBMIT EVENT =====" -ForegroundColor Cyan

$eventResult = Invoke-RestMethod `
    -Method Post `
    -Uri "$baseUrl/api/events/$eventId/submit" `
    -TimeoutSec 10

if ($eventResult.status -ne "PENDING_APPROVAL") {
    throw "Unexpected event status"
}

Write-Host $eventResult.status -ForegroundColor Green

# 4. Approve event

Write-Host "`n===== APPROVE EVENT =====" -ForegroundColor Cyan

$eventResult = Invoke-RestMethod `
    -Method Post `
    -Uri "$baseUrl/api/admin/events/$eventId/approve" `
    -TimeoutSec 10

if ($eventResult.status -ne "APPROVED") {
    throw "Unexpected event status"
}

Write-Host $eventResult.status -ForegroundColor Green

# 5. Publish event

Write-Host "`n===== PUBLISH EVENT =====" -ForegroundColor Cyan

$eventResult = Invoke-RestMethod `
    -Method Post `
    -Uri "$baseUrl/api/events/$eventId/publish" `
    -TimeoutSec 10

if ($eventResult.status -ne "PUBLISHED") {
    throw "Publication failed"
}

$eventResult | ConvertTo-Json -Depth 5

# 6. Get published events

Write-Host "`n===== PUBLISHED EVENTS =====" -ForegroundColor Cyan

$events = Invoke-RestMethod `
    -Uri "$baseUrl/api/events" `
    -TimeoutSec 10

$events | ConvertTo-Json -Depth 5

if ($eventId -notin @($events.id)) {
    throw "Published event not found"
}

# 7. Get ticket types

Write-Host "`n===== TICKET TYPES =====" -ForegroundColor Cyan

$tickets = Invoke-RestMethod `
    -Uri "$baseUrl/api/events/$eventId/ticket-types" `
    -TimeoutSec 10

$tickets | ConvertTo-Json -Depth 5

if ($ticket.id -notin @($tickets.id)) {
    throw "Created ticket type not found"
}

Write-Host "`n===================================="
Write-Host "ALL EVENT API CHECKS PASSED" -ForegroundColor Green
Write-Host "===================================="

Write-Host "Event ID: $eventId"
Write-Host "Ticket Type ID: $($ticket.id)"
