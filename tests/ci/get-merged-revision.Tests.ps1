. (Join-Path $PSScriptRoot '..\..\scripts\ci\get-merged-revision.ps1')

Describe 'Authenticated GitHub merge evidence' {
    BeforeEach {
        $script:head='a'*40;$script:merge='b'*40;$script:tree='c'*40
        $script:pr=@{number=5;state='closed';merged=$true;merge_commit_sha=$script:merge;head=@{sha=$script:head};base=@{ref='develop';repo=@{full_name='example/repo'}}}
        $script:requests=[System.Collections.Generic.List[string]]::new()
        $script:get={param($uri) $script:requests.Add($uri); if($uri -like '*/pulls/5') { return $script:pr }; if($uri -like '*/git/ref/heads/develop') { return @{object=@{sha=$script:merge;type='commit'}} }; if($uri -like '*/commits/*') { return @{sha=($uri.Split('/')[-1]);commit=@{tree=@{sha=$script:tree}}} }; throw 'Unexpected request.'}
    }
    It 'binds the merged PR, reviewed revision, promoted tree and current target tip' {
        $result=Get-MergedRevisionEvidence -Repository 'example/repo' -PullRequestNumber 5 -ExpectedCommit $script:head -RequiredBranch 'develop' -GetJson $script:get
        $result.authenticated | Should Be $true
        $result.prId | Should Be '5'
        $result.promotedTree | Should Be $script:tree
        $script:requests.Count | Should Be 7
    }
    It 'rejects unmerged, changed, foreign or mismatched PR data' {
        foreach($change in @(@{merged=$false},@{state='open'},@{number=6},@{head=@{sha=('d'*40)}},@{base=@{ref='other';repo=@{full_name='example/repo'}}},@{base=@{ref='develop';repo=@{full_name='other/repo'}}})) {
            $original=$script:pr;$script:pr=$original.Clone();foreach($key in $change.Keys){$script:pr[$key]=$change[$key]}
            (Get-MergedRevisionEvidence -Repository 'example/repo' -PullRequestNumber 5 -ExpectedCommit $script:head -RequiredBranch 'develop' -GetJson $script:get).authenticated | Should Be $false
            $script:pr=$original
        }
    }
    It 'rejects differing merge or target trees and unavailable evidence' {
        $get={param($uri) if($uri -like '*/pulls/5'){return $script:pr};if($uri -like '*/git/ref/heads/develop'){return @{object=@{sha=$script:merge;type='commit'}}};if($uri -like "*/commits/$($script:head)"){return @{sha=$script:head;commit=@{tree=@{sha=$script:tree}}}};return @{sha=$script:merge;commit=@{tree=@{sha=('d'*40)}}}}
        (Get-MergedRevisionEvidence -Repository 'example/repo' -PullRequestNumber 5 -ExpectedCommit $script:head -RequiredBranch 'develop' -GetJson $get).authenticated | Should Be $false
        $get={param($uri) throw 'Forbidden'}
        (Get-MergedRevisionEvidence -Repository 'example/repo' -PullRequestNumber 5 -ExpectedCommit $script:head -RequiredBranch 'develop' -GetJson $get).authenticated | Should Be $false
    }
    It 'rejects a target branch that moves while evidence is collected' {
        $script:refCalls=0
        $get={param($uri) if($uri -like '*/pulls/5'){return $script:pr};if($uri -like '*/git/ref/heads/develop'){$script:refCalls++;if($script:refCalls -eq 1){return @{object=@{sha=$script:merge;type='commit'}}};return @{object=@{sha=('d'*40);type='commit'}}};return @{sha=($uri.Split('/')[-1]);commit=@{tree=@{sha=$script:tree}}}}
        (Get-MergedRevisionEvidence -Repository 'example/repo' -PullRequestNumber 5 -ExpectedCommit $script:head -RequiredBranch 'develop' -GetJson $get).authenticated | Should Be $false
    }
}
