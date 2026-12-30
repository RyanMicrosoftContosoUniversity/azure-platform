function Get-MergedRevisionEvidence {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Repository,
        [Parameter(Mandatory)][int]$PullRequestNumber,
        [Parameter(Mandatory)][string]$ExpectedCommit,
        [Parameter(Mandatory)][string]$RequiredBranch,
        [string]$Token,
        [scriptblock]$GetJson
    )
    $denied=[pscustomobject]@{authenticated=$false;merged=$false}
    if ($Repository -notmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$' -or $PullRequestNumber -lt 1 -or
        $ExpectedCommit -notmatch '^[a-fA-F0-9]{40}$' -or $RequiredBranch -notmatch '^[A-Za-z0-9][A-Za-z0-9._/-]*$' -or
        $RequiredBranch -match '(\.\.|//|/\.|\.$|/$)') { return $denied }
    if (-not $GetJson) {
        if (-not $Token) { return $denied }
        $headers=@{Authorization="Bearer $Token";Accept='application/vnd.github+json';'X-GitHub-Api-Version'='2022-11-28';'User-Agent'='terraform-foundation-merge-check'}
        $GetJson={param($uri) Invoke-RestMethod -Method Get -Uri $uri -Headers $headers -ErrorAction Stop}
    }
    $base="https://api.github.com/repos/$Repository"
    $prUri="$base/pulls/$PullRequestNumber"
    $branchPath=(($RequiredBranch -split '/') | ForEach-Object {[Uri]::EscapeDataString($_)}) -join '/'
    $refUri="$base/git/ref/heads/$branchPath"
    try {
        $first=& $GetJson $prUri
        if ($first.number -ne $PullRequestNumber -or $first.state -cne 'closed' -or $first.merged -isnot [bool] -or -not $first.merged -or
            $first.base.ref -cne $RequiredBranch -or $first.base.repo.full_name -ine $Repository -or $first.head.sha -ine $ExpectedCommit -or
            $first.merge_commit_sha -notmatch '^[a-fA-F0-9]{40}$') { return $denied }
        $head=& $GetJson "$base/commits/$ExpectedCommit"
        $merge=& $GetJson "$base/commits/$($first.merge_commit_sha)"
        $ref=& $GetJson $refUri
        if ($head.sha -ine $ExpectedCommit -or $merge.sha -ine $first.merge_commit_sha -or $ref.object.type -cne 'commit' -or
            $ref.object.sha -notmatch '^[a-fA-F0-9]{40}$') { return $denied }
        $tip=& $GetJson "$base/commits/$($ref.object.sha)"
        $tree=[string]$head.commit.tree.sha
        if ($tree -notmatch '^[a-fA-F0-9]{40}$' -or $merge.commit.tree.sha -ine $tree -or $tip.sha -ine $ref.object.sha -or $tip.commit.tree.sha -ine $tree) { return $denied }
        $last=& $GetJson $prUri
        $lastRef=& $GetJson $refUri
        if ($last.number -ne $first.number -or $last.state -cne 'closed' -or $last.merged -isnot [bool] -or -not $last.merged -or
            $last.head.sha -ine $first.head.sha -or $last.merge_commit_sha -ine $first.merge_commit_sha -or
            $last.base.ref -cne $RequiredBranch -or $last.base.repo.full_name -ine $Repository -or
            $lastRef.object.type -cne 'commit' -or $lastRef.object.sha -ine $ref.object.sha) { return $denied }
        [pscustomobject]@{authenticated=$true;merged=$true;prId=[string]$PullRequestNumber;prCommit=$ExpectedCommit.ToLowerInvariant();targetBranch=$RequiredBranch;promotedTree=$tree.ToLowerInvariant();mergeCommit=([string]$first.merge_commit_sha).ToLowerInvariant();targetCommit=([string]$ref.object.sha).ToLowerInvariant()}
    } catch { $denied }
}
