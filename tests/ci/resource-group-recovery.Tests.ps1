Describe 'Resource group recovery candidates' {
    It 'keeps exported groups inert and protected from destruction' {
        $root = Join-Path $PSScriptRoot '..\..\stacks\resource-groups'
        $candidates = @(Get-ChildItem -LiteralPath $root -Filter 'resource-group.tf.txt' -Recurse -File)
        ($candidates.Count -gt 0) | Should Be $true
        foreach ($candidate in $candidates) {
            $hcl = Get-Content -Raw -LiteralPath $candidate.FullName
            ([regex]::Matches($hcl, '(?m)^resource\s+"azurerm_resource_group"').Count) | Should Be 1
            $hcl | Should Match '(?s)\blifecycle\s*\{\s*prevent_destroy\s*=\s*true\s*\}'
            $hcl | Should Not Match '(?i)\b[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\b'
        }
    }
}
