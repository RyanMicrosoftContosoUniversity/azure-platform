$path = Join-Path $PSScriptRoot '..\..\scripts\ci\write-plan-metadata.ps1'
if (Test-Path $path) { . $path }

Describe 'Protected plan metadata' {
    BeforeEach {
        $script:plan = Join-Path $TestDrive 'plan.tfplan'
        $script:rendering = Join-Path $TestDrive 'plan.txt'
        $script:output = Join-Path $TestDrive 'metadata.json'
        $script:baseline = Join-Path $TestDrive 'baseline.json'
        [IO.File]::WriteAllText($script:plan, 'saved plan fixture')
        [IO.File]::WriteAllText($script:rendering, 'readable plan fixture')
        [IO.File]::WriteAllText($script:baseline, '{}')
        $script:parameters = @{PlanPath=$script:plan;RenderingPath=$script:rendering;BaselinePath=$script:baseline;OutputPath=$script:output;RunId='42';PrId='5';Commit=('a'*40);Tree=('b'*40);Stack='pilot';Environment='production';State='pilot-key';InputIdentity='dashboard-template-v1';InputDigest=('c'*64);Context='context';ArtifactLocation='protected/run-42'}
    }
    It 'records generated metadata without overwriting or inventing approval' {
        Write-PlanMetadata @script:parameters
        $metadata=Get-Content -Raw -LiteralPath $script:output | ConvertFrom-Json
        $metadata.digest | Should Be ((Get-FileHash -LiteralPath $script:plan -Algorithm SHA256).Hash.ToLowerInvariant())
        $metadata.renderingDigest | Should Be ((Get-FileHash -LiteralPath $script:rendering -Algorithm SHA256).Hash.ToLowerInvariant())
        $metadata.baselineDigest | Should Be ((Get-FileHash -LiteralPath $script:baseline -Algorithm SHA256).Hash.ToLowerInvariant())
        $metadata.rendering | Should Be 'plan.txt'
        $metadata.inputIdentity | Should Be 'dashboard-template-v1'
        $metadata.status | Should Be 'generated'
        $metadata.artifactKind | Should Be 'deployable'
        $metadata.approval | Should BeNullOrEmpty
        $blocked=$false; try { Write-PlanMetadata @script:parameters } catch { $blocked=$true }; $blocked | Should Be $true
    }
    It 'does not write metadata for missing artifacts or invalid identities' {
        $script:output=Join-Path $TestDrive 'invalid-metadata.json'; $script:parameters.OutputPath=$script:output
        $script:parameters.PlanPath=Join-Path $TestDrive 'missing.tfplan'
        $blocked=$false; try { Write-PlanMetadata @script:parameters } catch { $blocked=$true }; $blocked | Should Be $true
        Test-Path -LiteralPath $script:output | Should Be $false
        $script:parameters.PlanPath=$script:plan; $script:parameters.InputDigest='missing'
        $blocked=$false; try { Write-PlanMetadata @script:parameters } catch { $blocked=$true }; $blocked | Should Be $true
        Test-Path -LiteralPath $script:output | Should Be $false
        $script:parameters.InputDigest=('c'*64);$script:parameters.RunId='not-a-run'
        $blocked=$false; try { Write-PlanMetadata @script:parameters } catch { $blocked=$true }; $blocked | Should Be $true
        Test-Path -LiteralPath $script:output | Should Be $false
    }
    It 'refuses a metadata destination inside the repository' {
        $script:parameters.OutputPath=Join-Path $PSScriptRoot '..\..\metadata-should-not-exist.json'
        $blocked=$false; try { Write-PlanMetadata @script:parameters } catch { $blocked=$true }
        $blocked | Should Be $true
        Test-Path -LiteralPath $script:parameters.OutputPath | Should Be $false
    }
}
