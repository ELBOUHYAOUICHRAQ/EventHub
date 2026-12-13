
$ErrorActionPreference = "Stop"

$ticketTypeId = "00498f49-e4cf-4d50-bd0e-7c8ff265d884"
$url = "http://localhost:8080/api/events/reservations"

$eventId = "e1e7f4e9-5427-4e9c-85ea-25540a93aecc"

$tickets = Invoke-RestMethod `
    -Uri "http://localhost:8080/api/events/$eventId/ticket-types" `
    -TimeoutSec 10

$ticket = $tickets | Where-Object {
    $_.id -eq $ticketTypeId
}

$available = [int]$ticket.availableQuantity

if ($available -lt 1) {
    throw "No available seats for concurrency test"
}

$quantity = [int][Math]::Floor($available / 2) + 1

Write-Host "Available seats: $available"
Write-Host "Quantity per request: $quantity"

$jobs = @()
$startAt = [DateTime]::UtcNow.AddSeconds(8)

for ($i = 1; $i -le 2; $i++) {

    $jobs += Start-Job `
        -ArgumentList $url,$ticketTypeId,$i,$quantity,$startAt `
        -ScriptBlock {

        param($url, $ticketTypeId, $number, $quantity, $startAt)

        $body = @{
            orderId = [guid]::NewGuid().ToString()
            ticketTypeId = $ticketTypeId
            quantity = $quantity
        } | ConvertTo-Json

        while ([DateTime]::UtcNow -lt $startAt) {
            Start-Sleep -Milliseconds 20
        }

        try {
            $result = Invoke-RestMethod `
                -Method Post `
                -Uri $url `
                -ContentType "application/json" `
                -Body $body `
                -TimeoutSec 30 `
                -ErrorAction Stop

            [PSCustomObject]@{
                Request = $number
                HttpStatus = 201
                ReservationId = $result.id
                Status = $result.status
            }
        }
        catch {
            $status = 0

            if ($_.Exception.Response) {
                $status = [int]$_.Exception.Response.StatusCode
            }

            [PSCustomObject]@{
                Request = $number
                HttpStatus = $status
                ReservationId = ""
                Status = $_.Exception.Message
            }
        }
    }
}

$jobs | Wait-Job | Out-Null

$results = @($jobs | Receive-Job)

$results | Format-Table -AutoSize

$jobs | Remove-Job

$success = @($results | Where-Object {
    $_.HttpStatus -eq 201
})

$conflict = @($results | Where-Object {
    $_.HttpStatus -eq 409
})

foreach ($item in $success) {
    Invoke-RestMethod `
        -Method Post `
        -Uri "$url/$($item.ReservationId)/release" `
        -TimeoutSec 10 | Out-Null
}

$ticketsAfter = Invoke-RestMethod `
    -Uri "http://localhost:8080/api/events/$eventId/ticket-types" `
    -TimeoutSec 10

$ticketAfter = $ticketsAfter | Where-Object {
    $_.id -eq $ticketTypeId
}

Write-Host "Available seats after cleanup: $($ticketAfter.availableQuantity)"

if ($success.Count -eq 1 -and
    $conflict.Count -eq 1 -and
    $ticketAfter.availableQuantity -eq $available) {

    Write-Host "PASS: Concurrent reservation test" `
        -ForegroundColor Green

    Write-Host "PASS: Inventory restored" `
        -ForegroundColor Green
}
else {
    throw "FAIL: Unexpected concurrency result"
}
