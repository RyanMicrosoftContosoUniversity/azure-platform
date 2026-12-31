Describe 'Governance recovery candidate' {
    BeforeEach {
        $root = Join-Path $PSScriptRoot '..\..\stacks\governance'
        $hcl = Get-Content -Raw -LiteralPath (Join-Path $root 'recovery-candidates\policies.tf.txt')
        $blocks = @([regex]::Matches($hcl, '(?ms)^resource\s+"[^"]+"\s+"[^"]+"\s*\{.*?(?=^resource\s+|\z)'))
    }

    It 'protects every exported policy resource against destruction' {
        ($blocks.Count -gt 0) | Should Be $true
        foreach ($block in $blocks) {
            $block.Value | Should Match '(?s)\blifecycle\s*\{\s*prevent_destroy\s*=\s*true\s*\}'
        }

    }

    It 'uses private inputs instead of embedding identifiers or import instructions' {
        $hcl | Should Not Match '(?i)\b[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\b'
        $hcl | Should Match '\$\{var\.recovery_ids\.'
        $hcl | Should Not Match '(?m)^import\s*\{'
    }

    It 'keeps role identities private and avoids conflicting role selectors' {
        $roleRoot = Join-Path $PSScriptRoot '..\..\stacks\governance\recovery-candidates'
        $roleHcl = Get-Content -Raw -LiteralPath (Join-Path $roleRoot 'role-assignments.tf.txt')
        $inputs = Get-Content -Raw -LiteralPath (Join-Path $roleRoot 'role-inputs.tf.txt')
        $roleHcl | Should Match '(?s)\blifecycle\s*\{\s*prevent_destroy\s*=\s*true\s*\}'
        $roleHcl | Should Match 'role_definition_id\s*=\s*var\.recovery_role_assignments\[each\.key\]\.role_definition_id'
        $roleHcl | Should Not Match 'role_definition_name\s*='
        $roleHcl | Should Not Match '(?i)/subscriptions/|\b[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\b'
        $inputs | Should Match '(?s)variable\s+"recovery_role_assignments"\s*\{.*sensitive\s*=\s*true'
        $inputs | Should Match '\^role_\[0-9\]\+\$'
        foreach ($field in @('scope', 'principal_id', 'principal_type', 'condition', 'condition_version', 'description')) {
            $roleHcl | Should Match ("(?m)^[ \t]*$field[ \t]*=[ \t]*var\.recovery_role_assignments\[each\.key\]\.$field[ \t]*\r?`$")
        }
    }
}
