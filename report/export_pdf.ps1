param(
    [string]$Docx = "",
    [string]$Pdf  = ""
)
$ErrorActionPreference = "Stop"
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
if ([string]::IsNullOrWhiteSpace($Docx)) { $Docx = Join-Path $Here "System-Management-Bank-Report.docx" }
if ([string]::IsNullOrWhiteSpace($Pdf))  { $Pdf  = Join-Path $Here "System-Management-Bank-Report.pdf" }
if (-not (Test-Path $Docx)) { throw "DOCX not found: $Docx" }

function Invoke-WordPass {
    param([string]$Path, [string]$PdfOut, [switch]$FillToc, [switch]$Export)
    $word = New-Object -ComObject Word.Application
    $word.Visible = $false
    $word.DisplayAlerts = 0
    try {
        $doc = $word.Documents.Open($Path, $false, $false)
        if ($FillToc) {
            # Pass 1: update all fields + TOC, repaginate, repeat (page numbers can shift)
            $doc.Fields.Update() | Out-Null
            for ($i = 1; $i -le $doc.TablesOfContents.Count; $i++) {
                $doc.TablesOfContents.Item($i).Update() | Out-Null
            }
            $doc.Repaginate()
            $doc.Fields.Update() | Out-Null
            for ($i = 1; $i -le $doc.TablesOfContents.Count; $i++) {
                $doc.TablesOfContents.Item($i).Update() | Out-Null
            }
        }
        $doc.Repaginate()
        $doc.Save()
        if ($Export) {
            $doc.ExportAsFixedFormat($PdfOut, 17)
        }
        $pages = $doc.ComputeStatistics(2)
        $tocCount = $doc.TablesOfContents.Count
        $doc.Close($false)
        return @{ Pages = $pages; Toc = $tocCount }
    }
    finally {
        $word.Quit()
        [System.Runtime.InteropServices.Marshal]::ReleaseComObject($word) | Out-Null
        [GC]::Collect()
        [GC]::WaitForPendingFinalizers()
    }
}

# Pass 1: fill the TOC field and page numbers with Word
$r1 = Invoke-WordPass -Path $Docx -FillToc
# Make the generated TOC entries RTL (Word generates them LTR)
& python (Join-Path $Here "fix_toc.py") $Docx
if ($LASTEXITCODE -ne 0) { throw "fix_toc.py failed with exit code $LASTEXITCODE" }
# Pass 2: repaginate and export the PDF without regenerating the TOC
$r2 = Invoke-WordPass -Path $Docx -PdfOut $Pdf -Export
Write-Output "OK docx=$Docx pdf=$Pdf pages=$($r2.Pages) tocFields=$($r2.Toc)"
