# herdr 贴图脚本：把剪贴板里的图片存成 PNG，再把文件路径输入到当前焦点窗格
# 由 herdr 的 [[keys.command]]（type = "shell"）调用，按 F8 触发
param(
    [string]$PaneId = $env:HERDR_ACTIVE_PANE_ID
)

$ErrorActionPreference = 'Stop'
$imageDir = Join-Path $env:USERPROFILE 'Pictures\herdr-paste'
$logFile  = Join-Path $PSScriptRoot 'paste-image.log'
$herdr    = if ($env:HERDR_BIN_PATH) { $env:HERDR_BIN_PATH } else { 'C:\herdr\herdr.exe' }

function Write-Log([string]$msg) {
    Add-Content -Path $logFile -Value ("{0:yyyy-MM-dd HH:mm:ss}  {1}" -f (Get-Date), $msg) -Encoding UTF8
}

try {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing

    # 没拿到窗格编号时，从 herdr 查询当前焦点窗格
    if (-not $PaneId) {
        $list = & $herdr pane list | ConvertFrom-Json
        $PaneId = ($list.result.panes | Where-Object focused | Select-Object -First 1).pane_id
    }
    if (-not $PaneId) { throw '找不到当前焦点窗格' }

    $paths = @()
    if ([System.Windows.Forms.Clipboard]::ContainsImage()) {
        # 截图等图片数据：存成 PNG
        New-Item -ItemType Directory -Force -Path $imageDir | Out-Null
        $file = Join-Path $imageDir ("paste-{0:yyyyMMdd-HHmmss-fff}.png" -f (Get-Date))
        $img = [System.Windows.Forms.Clipboard]::GetImage()
        $img.Save($file, [System.Drawing.Imaging.ImageFormat]::Png)
        $img.Dispose()
        $paths += $file
    }
    elseif ([System.Windows.Forms.Clipboard]::ContainsFileDropList()) {
        # 在资源管理器里复制的图片文件：直接用原文件路径
        $exts = '.png', '.jpg', '.jpeg', '.gif', '.webp', '.bmp'
        foreach ($f in [System.Windows.Forms.Clipboard]::GetFileDropList()) {
            if ($exts -contains [IO.Path]::GetExtension($f).ToLower()) { $paths += $f }
        }
    }

    if (-not $paths) { Write-Log "剪贴板里没有图片（窗格 $PaneId）"; exit 0 }

    # 路径里有空格时加引号，末尾留一个空格方便继续输入文字
    $text = ($paths | ForEach-Object { if ($_ -match '\s') { "`"$_`"" } else { $_ } }) -join ' '
    & $herdr pane send-text $PaneId "$text " | Out-Null
    Write-Log "已输入到窗格 ${PaneId}：$text"
}
catch {
    Write-Log "出错：$($_.Exception.Message)"
    exit 1
}
