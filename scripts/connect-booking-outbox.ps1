
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$path = Join-Path $root `
    "backend/booking-service/src/main/java/com/eventhub/booking/application/usecase/BookingApplicationService.java"

$content = Get-Content $path -Raw

if ($content.Contains("reservationProducer.send(order)")) {
    Write-Host "Already connected"
    exit
}

$content = $content.Replace(
    "private final EventStorePort eventStore;",
    "private final EventStorePort eventStore;`n    private final ReservationCommandProducer reservationProducer;"
)

$content = [regex]::Replace(
    $content,
    'EventStorePort eventStore\s*\)',
    "EventStorePort eventStore,`n        ReservationCommandProducer reservationProducer`n    )"
)

$content = $content.Replace(
    "this.eventStore = eventStore;",
    "this.eventStore = eventStore;`n        this.reservationProducer = reservationProducer;"
)

$content = $content.Replace(
    "orders.save(order);",
@'
if (order.getItems().size() != 1) {
            throw new DomainException(
                "Only one ticket type is supported for now"
            );
        }

        orders.save(order);
        reservationProducer.send(order);
'@
)

if (-not $content.Contains("this.reservationProducer = reservationProducer;") -or
    -not $content.Contains("reservationProducer.send(order);")) {
    throw "Cannot connect Booking Service"
}

Set-Content -Path $path -Value $content -Encoding ASCII

Write-Host "Booking Service connected to Outbox" `
    -ForegroundColor Green
