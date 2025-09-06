[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$InputFile
)

function TranscodeFile
{
    param([string]$InputFile, [string]$XcDir, [string]$BiggerDir, [string]$DoneDir)

    # Ensure input exists
    if (-not (Test-Path -LiteralPath $InputFile))
    {
        Write-Error "Input file not found: $InputFile"
        exit 2
    }


    # Build output name
    $outBase = [IO.Path]::GetFileNameWithoutExtension($InputFile)
    $outName = "$outBase.mp4"
    $outPath = Join-Path -Path $XcDir -ChildPath $outName

    Write-Host "FNAME=$InputFile"
    Write-Host "OUT=$outName"

    # Run ffmpeg
    $ffArgs = @(
        '-i', $InputFile
        '-vcodec', 'libx265'
        '-b:v', '922k'
        '-maxrate', '10M'
        '-bufsize', '10M'
        '-err_detect', 'ignore_err'
        $outPath
    )
    & ffmpeg @ffArgs
    $exit = $LASTEXITCODE

    if ($exit -ne 0) 
    {
        # Delete the (possibly partial) output file on failure
        if (Test-Path -LiteralPath $outPath)
        {
            try
            {
                Remove-Item -LiteralPath $outPath -Force -ErrorAction Stop
            }
            catch
            {
                Write-Warning "Failed to remove failed output '$outPath': $_"
            }
        }
        exit $exit
    }

    # --- Success path: compare sizes and extensions ---
    $origInfo = Get-Item -LiteralPath $inputfile
    $outInfo = Get-Item -LiteralPath $outPath

    $origSize = $origInfo.Length
    $outSize = $outInfo.Length

    $origExt = [IO.Path]::GetExtension($inputfile)
    $outExt = [IO.Path]::GetExtension($outPath)

    $extDifferent = ($origExt.ToLowerInvariant() -ne $outExt.ToLowerInvariant())

    if ($outSize -gt $origSize -or -not $extDifferent)
    {
        $destOut = Join-Path -Path $BiggerDir -ChildPath $outName
        Move-Item -LiteralPath $outPath -Destination $destOut -Force

        $origCopyDest = Join-Path -Path $XcDir -ChildPath ([IO.Path]::GetFileName($inputfile))
        Copy-Item -LiteralPath $inputfile -Destination $origCopyDest -Force

        Write-Host "Output not smaller and extension same; moved to 'xcode\\bigger' and copied original into 'xcode'."
    }

    Move-Item -LiteralPath $inputfile -Destination $DoneDir -Force
}

# Ensure output folders
$xcDir = Join-Path -Path (Get-Location) -ChildPath 'xcode'
$biggerDir = Join-Path -Path $xcDir -ChildPath 'bigger'
$doneDir = Join-Path -Path (Get-Location) -ChildPath 'done'
New-Item -ItemType Directory -Path $xcDir   -Force | Out-Null
New-Item -ItemType Directory -Path $doneDir -Force | Out-Null
New-Item -ItemType Directory -Path $biggerDir -Force | Out-Null

TranscodeFile -InputFile $InputFile -XcDir $xcDir -BiggerDir $biggerDir -DoneDir $doneDir
exit $exit


