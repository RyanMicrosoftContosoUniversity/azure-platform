Describe 'User-assigned identity recovery template' {
    It 'protects candidates and keeps their inputs private' {
        $root = Join-Path $PSScriptRoot '..\..\stacks\resource-groups\recovery-templates'
        $hcl = Get-Content -Raw -LiteralPath (Join-Path $root 'user-assigned-identities.tf.txt')
        $hcl | Should Match 'for_each\s*=\s*toset\(nonsensitive\(keys\(var\.recovery_identities\)\)\)'
        $hcl | Should Match '(?s)lifecycle\s*\{\s*prevent_destroy\s*=\s*true\s*\}'
        $hcl | Should Not Match '(?i)/subscriptions/|\b[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\b'
        $inputs = Get-Content -Raw -LiteralPath (Join-Path $root 'user-assigned-identity-inputs.tf.txt')
        $inputs | Should Match '(?s)variable\s+"recovery_identities"\s*\{.*sensitive\s*=\s*true'
        $inputs | Should Match '\^identity_\[0-9\]\+\$'
    }
}
