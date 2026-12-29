<#
Pulls the live OpenAPI spec from each running microservice (/v3/api-docs),
diffs it against the last version already registered in Apicurio using
oasdiff (real breaking-change detection - Apicurio's own COMPATIBILITY
rule does NOT meaningfully enforce this for OpenAPI content), and only
registers a new version if no breaking change is found.

The version number is read from each service's own spec (info.version,
which comes from the pom.xml <version> via Spring Boot's build-info) -
so bump <version> in pom.xml whenever you change the API, then re-run.

Prerequisites:
  - Apicurio stack is up (docker compose up -d in C:\Users\admin\Apicurio)
  - Docker is available (oasdiff runs via the tufin/oasdiff image)
  - The microservice(s) you want to register are running locally

Usage:
  powershell -File .\register-openapi.ps1
  powershell -File .\register-openapi.ps1 -SkipBreakingCheck   # force-register anyway
#>

param(
    [string]$RegistryUrl = "http://localhost:8080/apis/registry/v3",
    [string]$GroupId = "microservices",
    [switch]$SkipBreakingCheck
)

$services = @(
    @{ Name = "product-service";      Port = 8088 },
    @{ Name = "cart-service";         Port = 8089 },
    @{ Name = "customer-service";     Port = 8085 },
    @{ Name = "order-service";        Port = 8087 },
    @{ Name = "notification-service"; Port = 8086 }
)

$tempDir = Join-Path $env:TEMP "apicurio-register"
New-Item -ItemType Directory -Force -Path $tempDir | Out-Null
$env:MSYS_NO_PATHCONV = "1"

foreach ($svc in $services) {
    $name = $svc.Name
    $port = $svc.Port
    $specUrl = "http://localhost:$port/v3/api-docs"

    Write-Host ""
    Write-Host "== $name ==" -ForegroundColor Cyan

    try {
        $spec = Invoke-RestMethod -Uri $specUrl -Method Get -ErrorAction Stop
    } catch {
        Write-Warning "$name is not reachable at $specUrl - skipping (start the service and re-run)."
        continue
    }

    $version = $spec.info.version
    $newSpecPath = Join-Path $tempDir "$name-new.json"
    $spec | ConvertTo-Json -Depth 100 | Out-File -FilePath $newSpecPath -Encoding utf8 -Force

    $latestVersion = $null
    try {
        $versionsResp = Invoke-RestMethod -Uri "$RegistryUrl/groups/$GroupId/artifacts/$name/versions?limit=500" -Method Get -ErrorAction Stop
        if ($versionsResp.versions.Count -gt 0) {
            $latestVersion = ($versionsResp.versions | Sort-Object { [datetime]$_.createdOn })[-1]
        }
    } catch {
        $latestVersion = $null
    }

    if ($latestVersion) {
        if ($latestVersion.version -eq $version) {
            Write-Warning "$name@$version is already registered and unchanged. If you changed the API, bump <version> in pom.xml first. Skipping."
            continue
        }

        if (-not $SkipBreakingCheck) {
            $prevContent = Invoke-RestMethod -Uri "$RegistryUrl/groups/$GroupId/artifacts/$name/versions/$($latestVersion.version)/content" -Method Get
            $prevPath = Join-Path $tempDir "$name-prev.json"
            $prevContent | ConvertTo-Json -Depth 100 | Out-File -FilePath $prevPath -Encoding utf8 -Force

            Write-Host "Checking $($latestVersion.version) -> $version for breaking changes (oasdiff)..."
            $output = & docker run --rm -v "${tempDir}:/specs" tufin/oasdiff:latest breaking "/specs/$name-prev.json" "/specs/$name-new.json" --fail-on ERR 2>&1
            $code = $LASTEXITCODE
            $output | ForEach-Object { Write-Host $_ }
            if ($code -ne 0) {
                Write-Error "${name}: BREAKING CHANGE detected between $($latestVersion.version) and $version - registration BLOCKED."
                continue
            }
            Write-Host "No breaking changes." -ForegroundColor Green
        }
    } else {
        Write-Host "No previous version registered - first-time registration."
    }

    $specJson = $spec | ConvertTo-Json -Depth 100 -Compress
    $versionBody = @{
        version = $version
        content = @{ content = $specJson; contentType = "application/json" }
    } | ConvertTo-Json -Depth 20

    try {
        Invoke-RestMethod -Uri "$RegistryUrl/groups/$GroupId/artifacts/$name/versions" -Method Post -ContentType "application/json" -Body $versionBody -ErrorAction Stop | Out-Null
        Write-Host "Registered $name@$version" -ForegroundColor Green
    } catch {
        $status = $_.Exception.Response.StatusCode.value__
        if ($status -eq 404) {
            $createBody = @{
                artifactId   = $name
                artifactType = "OPENAPI"
                name         = $name
                firstVersion = @{ version = $version; content = @{ content = $specJson; contentType = "application/json" } }
            } | ConvertTo-Json -Depth 20
            try {
                Invoke-RestMethod -Uri "$RegistryUrl/groups/$GroupId/artifacts?ifExists=FAIL" -Method Post -ContentType "application/json" -Body $createBody -ErrorAction Stop | Out-Null
                Write-Host "Created artifact and registered $name@$version" -ForegroundColor Green
            } catch {
                Write-Error "Failed to create artifact $name : $_"
            }
        } else {
            Write-Error "Failed to register $name@$version : $_"
        }
    }
}

Write-Host ""
Write-Host "Done. Browse the results at http://localhost:8888/ (group: $GroupId)"
