
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$source = Join-Path $root `
    "backend/booking-service/src/main/java/com/eventhub/booking"

$target = Join-Path $root `
    "backend/payment-service/src/main/java/com/eventhub/payment"

$files = @(
    "application/port/out/MessageEnvelope.java",
    "application/port/out/OutboxPort.java",
    "application/port/out/ProcessedMessagePort.java",
    "infrastructure/adapter/out/messaging/PostgresOutboxAdapter.java",
    "infrastructure/adapter/out/messaging/PostgresProcessedMessageAdapter.java",
    "infrastructure/adapter/out/messaging/OutboxPublisher.java",
    "infrastructure/config/MessagingConfig.java"
)

foreach ($file in $files) {

    $sourceFile = Join-Path $source $file
    $targetFile = Join-Path $target $file

    if (-not (Test-Path $sourceFile)) {
        throw "Source file missing: $sourceFile"
    }

    if (Test-Path $targetFile) {
        Write-Host "Already exists: $file"
        continue
    }

    New-Item `
        -ItemType Directory `
        -Path (Split-Path $targetFile) `
        -Force | Out-Null

    $content = Get-Content $sourceFile -Raw

    $content = $content.Replace(
        "com.eventhub.booking",
        "com.eventhub.payment"
    )

    Set-Content `
        -Path $targetFile `
        -Value $content `
        -Encoding ASCII

    Write-Host "Created: $file" -ForegroundColor Green
}

Write-Host ""
Write-Host "Payment messaging infrastructure generated successfully" `
    -ForegroundColor Green
