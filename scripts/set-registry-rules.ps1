<#
Bootstraps global governance rules on a fresh Apicurio Registry.
Run this once after the registry first comes up (and again if you ever reset it).

Usage:
  powershell -File .\set-registry-rules.ps1
  powershell -File .\set-registry-rules.ps1 -RegistryUrl "http://localhost:8080/apis/registry/v3"
#>

param(
    [string]$RegistryUrl = "http://localhost:8080/apis/registry/v3"
)

$rules = @(
    @{ ruleType = "VALIDITY";      config = "FULL" },     # reject malformed/incomplete OpenAPI specs
    @{ ruleType = "COMPATIBILITY"; config = "BACKWARD" }  # new versions must not break existing consumers
)

foreach ($rule in $rules) {
    $ruleType = $rule.ruleType
    $config = $rule.config
    $body = $rule | ConvertTo-Json

    try {
        Invoke-RestMethod -Uri "$RegistryUrl/admin/rules" -Method Post -ContentType "application/json" -Body $body | Out-Null
        Write-Host "Created global rule $ruleType = $config" -ForegroundColor Green
    } catch {
        $status = $_.Exception.Response.StatusCode.value__
        if ($status -eq 409) {
            $updateBody = @{ config = $config } | ConvertTo-Json
            Invoke-RestMethod -Uri "$RegistryUrl/admin/rules/$ruleType" -Method Put -ContentType "application/json" -Body $updateBody | Out-Null
            Write-Host "Updated existing global rule $ruleType = $config" -ForegroundColor Yellow
        } else {
            Write-Error "Failed to set rule $ruleType : $_"
        }
    }
}
