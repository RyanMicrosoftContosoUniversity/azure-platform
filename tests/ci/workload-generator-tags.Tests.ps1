BeforeAll {
    $script:root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
}

Describe 'Workload generator tags' {
    BeforeEach {
        $script:scratch = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $scripts = Join-Path $script:scratch 'scripts'
        $template = Join-Path $script:scratch 'stacks/resource-groups/my-first-static-web-app'
        New-Item -ItemType Directory -Force -Path $scripts, $template | Out-Null
        Copy-Item (Join-Path $script:root 'scripts/new-workload-stack.ps1') $scripts
        foreach ($file in @('versions.tf', 'variables.tf', '.terraform.lock.hcl')) {
            Copy-Item -LiteralPath (Join-Path $script:root "stacks/resource-groups/my-first-static-web-app/$file") -Destination $template
        }
    }

    It 'generates aligned and escaped tag keys and values without authorizing the stack' {
        $tags = @{
            a = '1'
            longer = 'x"y\z${literal}%{directive}'
            'key"${x}%{\path' = "line1`nline2`tend"
        }
        & (Join-Path $script:scratch 'scripts/new-workload-stack.ps1') -Name candidate -Location eastus2 -Tags $tags
        $stack = Join-Path $script:scratch 'stacks/resource-groups/candidate'
        $main = Get-Content -Raw (Join-Path $stack 'main.tf')
        $main | Should -Match '(?m)^    "a"\s+= "1"$'
        $main | Should -Match ([regex]::Escape('"longer"'))
        $main | Should -Match ([regex]::Escape('"x\"y\\z$${literal}%%{directive}"'))
        $main | Should -Match ([regex]::Escape('"key\"$${x}%%{\\path"'))
        $main | Should -Match ([regex]::Escape('"line1\nline2\tend"'))
        Test-Path (Join-Path $stack 'disposable.json') | Should -BeFalse
    }

    It 'passes Terraform formatting and evaluates the original tag strings' -Skip:(-not (Get-Command terraform -ErrorAction SilentlyContinue)) {
        $tags = @{
            a = '1'
            longer = 'x"y\z${literal}%{directive}'
            'key"${x}%{\path' = "line1`nline2`tend"
            'longest-中文标签-😀😀' = '你好'
            "e$([char]0x301)e$([char]0x301)" = '$${already}%{for}%%{if}'
            '👨‍👩‍👧‍👦' = "control$([char]1)$([char]8)$([char]12)\b\f"
        }
        & (Join-Path $script:scratch 'scripts/new-workload-stack.ps1') -Name candidate -Location eastus2 -Tags $tags
        $mainPath = Join-Path $script:scratch 'stacks/resource-groups/candidate/main.tf'
        & terraform fmt -check $mainPath
        $LASTEXITCODE | Should -Be 0
        $main = Get-Content -Raw $mainPath
        $tagBlock = [regex]::Match($main, '(?s)  tags = \{.*?\n  \}').Value
        $tagBlock | Should -Not -BeNullOrEmpty
        $expressionRoot = Join-Path $script:scratch 'expression'
        New-Item -ItemType Directory -Path $expressionRoot | Out-Null
        [IO.File]::WriteAllText((Join-Path $expressionRoot 'main.tf'), "locals {`n$tagBlock`n}`n")
        $json = ConvertTo-Json -InputObject $tags -Compress
        $encoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($json))
        $result = "local.tags == jsondecode(base64decode(`"$encoded`"))" | & terraform "-chdir=$expressionRoot" console -no-color
        $LASTEXITCODE | Should -Be 0
        $result.Trim() | Should -BeExactly 'true'
    }
}
