function New-LegacyDashboardFixture {
    param([Parameter(Mandatory)][string]$Destination)
    [void](New-Item -ItemType Directory -Path $Destination -Force)
    $fixture = Join-Path $PSScriptRoot 'legacy-dashboard'
    foreach ($name in @('main.tf','variables.tf','versions.tf','imports.tf','.terraform.lock.hcl')) {
        $content = [IO.File]::ReadAllText((Join-Path $fixture ($name + '.fixture'))) -replace "`r`n", "`n"
        if ($name -ne '.terraform.lock.hcl') { $content = $content -replace "`n", "`r`n" }
        [IO.File]::WriteAllText((Join-Path $Destination $name), $content, [Text.UTF8Encoding]::new($false))
    }
}
