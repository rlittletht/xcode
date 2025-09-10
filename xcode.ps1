[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [string]$InputFile,

    [Parameter(Mandatory = $false)]
    [string]$InputDir,

    [Parameter(Mandatory = $false)]
    [int]$Cores = 1,

    [Parameter(Mandatory = $false)]
    [int]$MbAllowedToGrow = 25,

    [Parameter(Mandatory = $false)]
    [ValidateSet('top-left', 'top-left-bottom-right', 'top-left-offset', 'bottom-right', 'top-right', 'bottom-right-offset','bottom-left', $null)]
    [string]$BlurLocation = $null,

    [Parameter(Mandatory = $false)]
    [int]$TrimLeading = 0,

    [Parameter(Mandatory = $false)]
    [int]$TargetLength = 0,

    [Parameter(Mandatory = $false)]
    [int]$BlurWidthPercent = 23,

    [Parameter(Mandatory = $false)]
    [int]$BlurHeightPercent = 5,

    [Parameter(Mandatory = $false)]
    [int]$BlurXOffsetPercent = 4,

    [Parameter(Mandatory = $false)]
    [int]$BlurYOffsetPercent = 7,

    [Parameter(Mandatory = $false)]
    [int]$MoveOnCompletion = $true,

    [Parameter(Mandatory = $false)]
    [bool]$Test = $false

)

if (-not $InputFile -and -not $InputDir)
{
    Write-Error "You must specify either -InputFile or -InputDir."
    exit 2
}

if ($Test -eq $true)
{
    $MoveOnCompletion = $false
    $TargetLength = 13
}

function TranscodeFile
{
    param([string]$InputFile, [string]$XcDir, [string]$BiggerDir, [string]$DoneDir, [string]$BlurLocation, [int]$TrimLeading, [int]$MbAllowedToGrow, [int]$TargetLength, [float] $BlurWidthPercent, [float] $BlurHeightPercent, [bool]$MoveOnCompletion, [int]$BlurXOffsetPercent, [int]$BlurYOffsetPercent)

    $blurWidth = $BlurWidthPercent / 100.0
    $blurHeight = $BlurHeightPercent / 100.0
    $blurXOffset = $BlurXOffsetPercent / 100.0
    $blurYOffset = $BlurYOffsetPercent / 100.0

    # Ensure input exists
    if (-not (Test-Path -LiteralPath $InputFile))
    {
        Write-Error "Input file not found: $InputFile"
        exit 2
    }

    Write-Host "Processing file: $InputFile, trim=$TrimLeading, targetlen=$TargetLength, blur=$BlurLocation, bw=$blurWidth, bh=$blurHeight"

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
        '-err_detect', 'ignore_err');

    if ($TrimLeading -gt 0)
    {
        $ffArgs += @('-ss', "$TrimLeading")
    }    

    if ($TargetLength -gt 0)
    {
        $ffArgs += @('-to', "$TargetLength")
    }

    $filter = @()


    if ($BlurLocation -eq 'top-left')
    {
        $filter = @('-filter_complex', "[0:v]crop=w=iw*${blurWidth}:h=ih*${blurHeight}:x=0:y=0,boxblur=luma_radius=10:luma_power=1:chroma_radius=${BlurHeightPercent}:chroma_power=1[blurred];[0:v][blurred]overlay=x=0:y=0")
    }
    elseif ($BlurLocation -eq 'bottom-left')
    {
        $filter = @('-filter_complex', "[0:v]crop=w=iw*${blurWidth}:h=ih*${blurHeight}:x=0:y=ih*(1-${blurHeight}),boxblur=luma_radius=10:luma_power=1:chroma_radius=${BlurHeightPercent}:chroma_power=1[blurred];[0:v][blurred]overlay=x=0:y=main_h*(1-${blurHeight})")
    }
    elseif ($BlurLocation -eq 'top-left-offset')
    {
        $filter = @('-filter_complex', "[0:v]crop=w=iw*${blurWidth}:h=ih*${blurHeight}:x=iw*${blurXOffset}:y=ih*${blurYOffset},boxblur=luma_radius=10:luma_power=1:chroma_radius=${BlurHeightPercent}:chroma_power=1[blurred];[0:v][blurred]overlay=x=main_w*${blurXOffset}:y=main_h*${blurYOffset}")
    }
    elseif ($BlurLocation -eq 'bottom-right')
    {
        $filter = @('-filter_complex', "[0:v]crop=w=iw*${blurWidth}:h=ih*${blurHeight}:x=iw*(1-${blurWidth}):y=ih*(1-${blurHeight}),boxblur=luma_radius=10:luma_power=1:chroma_radius=${BlurHeightPercent}:chroma_power=1[blurred];[0:v][blurred]overlay=x=main_w*(1-${blurWidth}):y=main_h*(1-${blurHeight})")
    }
    elseif ($BlurLocation -eq 'bottom-right-offset')
    {
        $filter = @('-filter_complex', "[0:v]crop=w=iw*${blurWidth}:h=ih*${blurHeight}:x=iw*(1-${blurWidth}):y=ih*(1-${blurHeight}),boxblur=luma_radius=10:luma_power=1:chroma_radius=${BlurHeightPercent}:chroma_power=1[blurred];[0:v][blurred]overlay=x=main_w*(1-${blurWidth} - $blurXOffset):y=main_h*(1-${blurHeight} - $blurYOffset)")
    }
    elseif ($BlurLocation -eq 'top-right')
    {
        $filter = @('-filter_complex', "[0:v]crop=w=iw*${blurWidth}:h=ih*${blurHeight}:x=iw*(1-${blurWidth}):y=0,boxblur=luma_radius=10:luma_power=1:chroma_radius=${BlurHeightPercent}:chroma_power=1[blurred];[0:v][blurred]overlay=x=main_w*(1-${blurWidth}):y=0")
    }
    Write-Host "Filter: $filter"
    $ffArgs += $filter
    $ffArgs += $outPath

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
        return
    }

    # --- Success path: compare sizes and extensions ---
    $origInfo = Get-Item -LiteralPath $inputfile
    $outInfo = Get-Item -LiteralPath $outPath

    $origSize = $origInfo.Length
    $outSize = $outInfo.Length

    $origExt = [IO.Path]::GetExtension($inputfile)
    $outExt = [IO.Path]::GetExtension($outPath)

    $extDifferent = ($origExt.ToLowerInvariant() -ne $outExt.ToLowerInvariant())

    if ($outSize -gt $origSize + ($MbAllowedToGrow * 1024 * 1024) -or $extDifferent)
    {
        $destOut = Join-Path -Path $BiggerDir -ChildPath $outName
        Move-Item -LiteralPath $outPath -Destination $destOut -Force

        $origCopyDest = Join-Path -Path $XcDir -ChildPath ([IO.Path]::GetFileName($inputfile))
        Copy-Item -LiteralPath $inputfile -Destination $origCopyDest -Force

        Write-Host "Output not smaller or extensions different; moved to 'xcode\\bigger' and copied original into 'xcode'."
    }

    if ($MoveOnCompletion -eq $true)
    {
        Move-Item -LiteralPath $inputfile -Destination $DoneDir -Force
    }
}

# Ensure output folders
$xcDir = Join-Path -Path (Get-Location) -ChildPath 'xcode'
$biggerDir = Join-Path -Path $xcDir -ChildPath 'bigger'
$doneDir = Join-Path -Path (Get-Location) -ChildPath 'done'
New-Item -ItemType Directory -Path $xcDir   -Force | Out-Null
New-Item -ItemType Directory -Path $doneDir -Force | Out-Null
New-Item -ItemType Directory -Path $biggerDir -Force | Out-Null

if ($InputDir)
{
    if (-not (Test-Path -LiteralPath $InputDir -PathType Container))
    {
        Write-Error "Input directory not found: $InputDir"
        exit 2
    }
    $files = Get-ChildItem -Path $InputDir -File

    if ($Cores -le 1)
    {
        foreach ($file in $files)
        {
            TranscodeFile -InputFile $file.FullName -XcDir $xcDir -BiggerDir $biggerDir -DoneDir $doneDir -BlurLocation $BlurLocation -TrimLeading $TrimLeading -MbAllowedToGrow $MbAllowedToGrow -TargetLength $TargetLength -BlurWidthPercent $BlurWidthPercent -BlurHeightPercent $BlurHeightPercent -MoveOnCompletion $MoveOnCompletion -BlurXOffsetPercent $BlurXOffsetPercent -BlurYOffsetPercent $BlurYOffsetPercent
        }
        exit 0
    }
    else
    {
        $jobs = @()
        foreach ($file in $files)
        {
            # Wait if we have reached the max number of jobs
            while ($jobs.Count -ge $Cores)
            {
                $finished = Wait-Job -Job $jobs -Any -Timeout 1
                # Display output from finished jobs as they complete
                foreach ($job in $jobs | Where-Object { $_.State -ne 'Running' })
                {
                    Receive-Job -Job $job
                }
                # Remove completed jobs from the list
                $jobs = $jobs | Where-Object { $_.State -eq 'Running' }
            }
            $jobs += Start-Job -ScriptBlock {
                param($f, $xc, $big, $done, $blur, $trim, $mbGrow, $targetLen, $blurWPercent, $blurHPercent, $moveOnComp, $blurXOffsetPercent, $blurYOffsetPercent)
                ${function:TranscodeFile} = ${using:function:TranscodeFile}
                TranscodeFile -InputFile $f -XcDir $xc -BiggerDir $big -DoneDir $done -BlurLocation $blur -TrimLeading $trim -MbAllowedToGrow $mbGrow -TargetLength $targetLen -BlurWidthPercent $blurWPercent -BlurHeightPercent $blurHPercent -MoveOnCompletion $moveOnComp -BlurXOffsetPercent $blurXOffsetPercent -BlurYOffsetPercent $blurYOffsetPercent
            } -ArgumentList $file.FullName, $xcDir, $biggerDir, $doneDir, $BlurLocation, $TrimLeading, $MbAllowedToGrow, $TargetLength, $BlurWidthPercent, $BlurHeightPercent, $MoveOnCompletion, $BlurXOffsetPercent, $BlurYOffsetPercent
        }
        # Wait for all jobs to finish and display their output as they complete
        while ($jobs.Count -gt 0)
        {
            Start-Sleep -Seconds 1
            $finished = Wait-Job -Job $jobs -Any -Timeout 0
            # Output any new output from all jobs (including running)
            Get-Job | Receive-Job
            #        foreach ($job in $jobs)
            #        {
            #            Receive-Job -Job $job -Keep
            #        }
            # Output and remove completed jobs
            foreach ($job in $jobs | Where-Object { $_.State -ne 'Running' })
            {
                # Final output (if any left)
                Receive-Job -Job $job
                Remove-Job -Job $job
            }
            $jobs = $jobs | Where-Object { $_.State -eq 'Running' }
        }
    }
    exit 0
}
elseif ($InputFile)
{
    TranscodeFile -InputFile $InputFile -XcDir $xcDir -BiggerDir $biggerDir -DoneDir $doneDir -BlurLocation $BlurLocation -TrimLeading $TrimLeading -MbAllowedToGrow $MbAllowedToGrow -TargetLength $TargetLength -BlurWidthPercent $BlurWidthPercent -BlurHeightPercent $BlurHeightPercent -MoveOnCompletion $MoveOnCompletion -BlurXOffsetPercent $BlurXOffsetPercent -BlurYOffsetPercent $BlurYOffsetPercent
    exit $exit
}


