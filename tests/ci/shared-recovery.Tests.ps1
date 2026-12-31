Describe 'Shared and AzAPI recovery candidates' {
    It 'protects all exported shared workspaces and keeps their tags and group references private' {
        $path = Join-Path $PSScriptRoot '..\..\stacks\shared-observability\recovery-candidates\workspaces.tf.txt'
        $hcl = Get-Content -Raw -LiteralPath $path
        $blocks = @([regex]::Matches($hcl, '(?ms)^resource\s+"[^"]+"\s+"[^"]+"\s*\{.*?(?=^resource\s+|\z)'))
        ($blocks.Count -gt 0) | Should Be $true
        foreach ($block in $blocks) {
            $block.Value | Should Match '(?s)\blifecycle\s*\{\s*prevent_destroy\s*=\s*true\s*\}'
            $block.Value | Should Match '(?m)^\s*resource_group_name\s*=.*var\.recovery_values\.'
            $block.Value | Should Not Match '(?m)^\s*tags\s*=\s*\{'
        }
        $hcl | Should Not Match '(?i)\b[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\b'
        $hcl | Should Match '(?m)^\s*tags\s*=\s*var\.workspace_tags\.'
        $inputs = Get-Content -Raw -LiteralPath (Join-Path (Split-Path $path) 'inputs.tf.txt')
        $inputs | Should Match '(?s)variable\s+"recovery_values"\s*\{[^}]*type\s*=\s*map\(string\)[^}]*sensitive\s*=\s*true'
        $inputs | Should Match '(?s)variable\s+"workspace_tags"\s*\{[^}]*type\s*=\s*map\(map\(string\)\)[^}]*sensitive\s*=\s*true'
    }

    It 'protects AzAPI candidates and parameterizes their private identifiers and endpoints' {
        $root = Join-Path $PSScriptRoot '..\..\stacks'
        $files = @(Get-ChildItem -LiteralPath $root -Filter 'azapi-resources.tf.txt' -Recurse -File)
        ($files.Count -gt 0) | Should Be $true
        foreach ($file in $files) {
            $hcl = Get-Content -Raw -LiteralPath $file.FullName
            $blocks = @([regex]::Matches($hcl, '(?ms)^resource\s+"[^"]+"\s+"[^"]+"\s*\{.*?(?=^resource\s+|\z)'))
            ($blocks.Count -gt 0) | Should Be $true
            foreach ($block in $blocks) {
                $block.Value | Should Match '(?s)\blifecycle\s*\{\s*prevent_destroy\s*=\s*true\s*\}'
            }
            $hcl | Should Not Match '(?i)https?://|/subscriptions/|/providers/|\b[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\b'
        }
    }

    It 'keeps Fabric private links protected, parameterized and free of response-only connections' {
        $root = Join-Path $PSScriptRoot '..\..\stacks\shared-networking\recovery-candidates'
        $hcl = Get-Content -Raw -LiteralPath (Join-Path $root 'fabric-private-links.tf.txt')
        $blocks = @([regex]::Matches($hcl, '(?ms)^resource\s+"azapi_resource"\s+"[^"]+"\s*\{.*?(?=^resource\s+|\z)'))
        $blocks.Count | Should Be 2
        foreach ($block in $blocks) {
            $block.Value | Should Match '(?s)\blifecycle\s*\{\s*prevent_destroy\s*=\s*true\s*\}'
            $block.Value | Should Match 'tenantId\s*=\s*var\.fabric_private_links\.'
            $block.Value | Should Match 'workspaceId\s*=\s*var\.fabric_private_links\.'
            $block.Value | Should Not Match '(?i)privateEndpointConnections|provisioningState|/subscriptions/|\b[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\b'
        }
        $inputs = Get-Content -Raw -LiteralPath (Join-Path $root 'fabric-private-link-inputs.tf.txt')
        $inputs | Should Match '(?s)variable\s+"fabric_private_links"\s*\{.*sensitive\s*=\s*true'
    }

    It 'keeps the management private link protected and its creation inputs private' {
        $root = Join-Path $PSScriptRoot '..\..\stacks\shared-networking\recovery-candidates'
        $hcl = Get-Content -Raw -LiteralPath (Join-Path $root 'management-private-link.tf.txt')
        $hcl | Should Match 'Microsoft\.Authorization/resourceManagementPrivateLinks@2020-05-01'
        $hcl | Should Match '(?s)lifecycle\s*\{\s*prevent_destroy\s*=\s*true\s*\}'
        foreach ($field in @('name', 'parent_id', 'location')) {
            $hcl | Should Match ("(?m)^\s*$field\s*=\s*var\.management_private_link\.$field\s*$")
        }
        $hcl | Should Not Match '(?i)privateEndpointConnections|provisioningState|/subscriptions/|\b[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\b'
        $inputs = Get-Content -Raw -LiteralPath (Join-Path $root 'management-private-link-inputs.tf.txt')
        $inputs | Should Match '(?s)variable\s+"management_private_link"\s*\{.*sensitive\s*=\s*true'
    }
}
