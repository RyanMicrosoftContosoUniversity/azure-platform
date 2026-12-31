<#
.SYNOPSIS
Scaffolds a disposable workload stack that holds a resource group.
.DESCRIPTION
Add the group's other resources to main.tf and imports.tf, then add the name to the
pick list in pipelines/workload-lifecycle.yml.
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

$tagBlock = ''
if ($Tags.Count) {
    function ConvertTo-HclString([string]$Value) {
        $escaped = $Value.Replace('\', '\\').Replace('"', '\"').Replace('${', '$${').Replace('%{', '%%{')
        return "`"$escaped`""
    }
    $tagKeys = @($Tags.Keys | Sort-Object)
    $formattedKeys = @{}
    foreach ($tagKey in $tagKeys) { $formattedKeys[$tagKey] = ConvertTo-HclString ([string]$tagKey) }
    $width = (@($formattedKeys.Values | ForEach-Object { $_.Length } | Measure-Object -Maximum).Maximum)
    $lines = $tagKeys | ForEach-Object {
        $key = $formattedKeys[$_]
        $value = ConvertTo-HclString ([string]$Tags[$_])
        "    $($key.PadRight($width)) = $value"
    }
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
Save 'disposable.json' '{ "disposable": true }'
