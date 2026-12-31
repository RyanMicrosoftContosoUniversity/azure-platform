<#
.SYNOPSIS
Scaffolds a candidate workload stack that holds a resource group.
.DESCRIPTION
Add the group's other resources to main.tf and imports.tf. Lifecycle eligibility must
be reviewed before adding a disposable marker and the pipeline pick-list entry.
#>
param(
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Name,
    [Parameter(Mandatory)][ValidatePattern('^[a-z0-9]+$')][string]$Location,
    [hashtable]$Tags = @{}
)

$ErrorActionPreference = 'Stop'
$root = Join-Path $PSScriptRoot '..\stacks\resource-groups'
$stack = Join-Path $root $Name
if (Test-Path (Join-Path $stack '*.tf')) { throw "$Name already has Terraform files." }
New-Item -ItemType Directory -Force -Path $stack | Out-Null

function Save($File, $Text) {
    [IO.File]::WriteAllText((Join-Path (Resolve-Path $stack) $File), ($Text -replace "`r`n", "`n") + "`n")
}

function ConvertTo-HclString($Value) {
    $json = ConvertTo-Json -InputObject ([string]$Value) -Compress
    $json = [regex]::Replace($json, '\\(?:\\|b|f)', {
        param($match)
        switch -CaseSensitive ($match.Value) {
            '\b' { '\u0008' }
            '\f' { '\u000c' }
            default { $match.Value }
        }
    })
    $json.Replace('${', '$${').Replace('%{', '%%{')
}

$tagBlock = ''
if ($Tags.Count) {
    $escapedTags = @($Tags.Keys | Sort-Object | ForEach-Object {
        $key = ConvertTo-HclString $_
        $value = ConvertTo-HclString $Tags[$_]
        [pscustomobject]@{ key = $key; value = $value; width = [Globalization.StringInfo]::ParseCombiningCharacters($key).Length }
    })
    $width = ($escapedTags | Measure-Object -Property width -Maximum).Maximum
    $lines = $escapedTags | ForEach-Object { "    $($_.key)$(' ' * ($width - $_.width)) = $($_.value)" }
    $tagBlock = "`n  tags = {`n$($lines -join "`n")`n  }"
}

Save 'main.tf' @"
resource "azurerm_resource_group" "app" {
  name     = "$Name"
  location = "$Location"$tagBlock
}
"@

Save 'imports.tf' @"
locals {
  imports        = var.import_existing ? toset(["this"]) : toset([])
  resource_group = "/subscriptions/`${var.subscription_id}/resourceGroups/$Name"
}

import {
  for_each = local.imports
  to       = azurerm_resource_group.app
  id       = local.resource_group
}
"@

$template = Join-Path $root 'my-first-static-web-app'
foreach ($file in 'versions.tf', 'variables.tf', '.terraform.lock.hcl') {
    Copy-Item -LiteralPath (Join-Path $template $file) -Destination $stack
}
