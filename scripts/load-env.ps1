
# EventHub - Environment Loader
# Author: Ichraq Elbouhyaoui

$envFile = Join-Path $PSScriptRoot "../.env"

if (-not (Test-Path $envFile)) {
    throw ".env file not found"
}

Get-Content $envFile | ForEach-Object {

    if ($_ -match '^\s*([^#=\s]+)\s*=(.*)$') {

        $name = $matches[1]
        $value = $matches[2].Trim()

        [Environment]::SetEnvironmentVariable(
            $name,
            $value,
            "Process"
        )
    }
}

Write-Host "EventHub environment loaded successfully" `
    -ForegroundColor Green
