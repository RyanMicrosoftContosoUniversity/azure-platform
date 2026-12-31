Describe 'Fabric capacity recovery candidates' {
    It 'keeps capacity inputs private and protects every candidate' {
        $root = Join-Path $PSScriptRoot '..\..\stacks\resource-groups'
        foreach ($group in @('fabric-rg', 'test-capacity-pause-app-rg')) {
            $candidate = Join-Path $root "$group\recovery-candidates"
            $hcl = Get-Content -Raw -LiteralPath (Join-Path $candidate 'fabric-capacities.tf.txt')
            $hcl | Should Match 'for_each\s*=\s*toset\(nonsensitive\(keys\(var\.fabric_capacities\)\)\)'
            $hcl | Should Match '(?s)lifecycle\s*\{\s*prevent_destroy\s*=\s*true\s*\}'
            $hcl | Should Not Match '(?i)/subscriptions/|\b[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\b|@'
            $inputs = Get-Content -Raw -LiteralPath (Join-Path $candidate 'fabric-capacity-inputs.tf.txt')
            $inputs | Should Match '(?s)variable\s+"fabric_capacities"\s*\{.*sensitive\s*=\s*true'
            $inputs | Should Match '\^capacity_\[0-9\]\+\$'
        }
    }

    It 'uses the same capacity contract in both provisional stacks' {
        $root = Join-Path $PSScriptRoot '..\..\stacks\resource-groups'
        $first = Join-Path $root 'fabric-rg\recovery-candidates'
        $second = Join-Path $root 'test-capacity-pause-app-rg\recovery-candidates'
        foreach ($name in @('fabric-capacities.tf.txt', 'fabric-capacity-inputs.tf.txt')) {
            (Get-Content -Raw -LiteralPath (Join-Path $first $name)) | Should Be (Get-Content -Raw -LiteralPath (Join-Path $second $name))
        }
    }
}
