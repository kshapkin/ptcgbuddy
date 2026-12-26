$ErrorActionPreference = 'Stop'

$sourcePath = Join-Path $PSScriptRoot '..\src\PtcgBuddy\Features\PrizeTracker\PrizeInference.cs'
$inference = Add-Type -Path $sourcePath -PassThru | Where-Object Name -eq 'PrizeInference'
$infer = $inference.GetMethod('Infer', [Reflection.BindingFlags]'NonPublic, Static')
$deck = [Collections.Generic.Dictionary[string, int]]::new()
$deck.Add('A', 3)
$deck.Add('B', 2)
$deck.Add('C', 1)

function Invoke-Inference([string[]] $Accounted, [int] $PrizeCount) {
    $infer.Invoke($null, [object[]] @($deck, $Accounted, $PrizeCount))
}

$result = Invoke-Inference -Accounted @('A', 'B', 'B') -PrizeCount 3
if (($result -join ',') -ne 'A,A,C') {
    throw 'Expected both remaining copies of A and one C, with no slot ordering implied.'
}

if ($null -ne (Invoke-Inference -Accounted @('A', 'B') -PrizeCount 3)) {
    throw 'An incomplete count must not produce inferred prizes.'
}

if ($null -ne (Invoke-Inference -Accounted @('B', 'B', 'B') -PrizeCount 3)) {
    throw 'Accounting for more copies than the deck contains must not produce inferred prizes.'
}

$remove = $inference.GetMethod('RemoveKnownPrize', [Reflection.BindingFlags]'NonPublic, Static')
$cached = [string[]] @('A', 'A', 'C')
$remaining = $remove.Invoke($null, [object[]] @($cached, 'A', 2))
if (($remaining -join ',') -ne 'A,C' -or ($cached -join ',') -ne 'A,A,C') {
    throw 'Taking a known Prize must remove exactly one copy without mutating the original snapshot.'
}

foreach ($case in @(@($null, 2), @('B', 2), @('A', 1))) {
    if ($null -ne $remove.Invoke($null, [object[]] @($cached, $case[0], $case[1]))) {
        throw 'Unknown cards, unexpected cards, and mismatched slot counts must invalidate the snapshot.'
    }
}

$last = $remove.Invoke($null, [object[]] @([string[]] @('C'), 'C', 0))
if ($null -eq $last -or $last.Length -ne 0) {
    throw 'Taking the final known Prize must leave no inferred cards.'
}

Write-Output 'Prize inference checks passed.'
