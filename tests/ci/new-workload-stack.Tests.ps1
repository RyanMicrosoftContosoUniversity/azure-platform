Describe 'Disposable workload stack generator' {
    It 'escapes HCL strings and formats tags for terraform fmt' {
        $name = 'fmt-' + [guid]::NewGuid().ToString('N').Substring(0,8)
        $stack = Join-Path $PSScriptRoot "..\..\stacks\resource-groups\$name"
        try {
            & (Join-Path $PSScriptRoot '..\..\scripts\new-workload-stack.ps1') -Name $name -Location eastus2 -Tags @{ a = '1'; longer = 'x"y\z${q}%{r}' }
            $main = Join-Path $stack 'main.tf'
            $text = Get-Content -Raw -LiteralPath $main
            $text | Should Match '"a"\s+= "1"'
            $text.Contains('"longer" = "x\"y\\z$${q}%%{r}"') | Should Be $true
            terraform fmt -check $main
            $LASTEXITCODE | Should Be 0
        } finally {
            if (Test-Path -LiteralPath $stack) { Remove-Item -LiteralPath $stack -Recurse -Force }
        }
    }
}
