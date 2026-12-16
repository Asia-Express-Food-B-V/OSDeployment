<#
.SYNOPSIS
    Profielkiezer voor de Autopilot group tag, in de huisstijl van Asia Express Food.

.DESCRIPTION
    Toont een venster waarin de technicus het apparaatprofiel kiest. Na "Doorgaan"
    staat de gekozen group tag in $GroupTag. Een profiel kiezen is verplicht: het
    venster kan niet gesloten of geannuleerd worden zonder keuze.

    Gebruik:
        . .\Select-AEFProfile.ps1          # dot-sourcen: $GroupTag is daarna beschikbaar
        Get-WindowsAutopilotInfo -Online -GroupTag $GroupTag

    Optioneel naast het script (zonder deze bestanden werkt het ook):
        aef-logo.png                       primair logo uit het AEF Design System
        fonts\TiemposHeadline-Bold.otf     (of .ttf) koppen
        fonts\Montserrat-*.ttf             bodytekst (Regular, SemiBold, Bold)
    Ontbreken de fonts, dan valt het script terug op Georgia en Segoe UI.
    Let op: Windows Forms kan geen .woff2 lezen, gebruik .ttf of .otf.
#>
[CmdletBinding()]
param()

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$Root = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }

#region Profielen ----------------------------------------------------------------
# Naam = wat de technicus ziet, Tag = de Autopilot group tag die wordt teruggegeven.
$Profiles = [ordered]@{
    'Asia Express Food' = @(
        @{ Naam = 'Persoonlijk';    Tag = 'Personal' }
        @{ Naam = 'Gedeeld';        Tag = 'Shared-AEF' }
        @{ Naam = 'Kiosk';          Tag = 'Kiosk' }
        @{ Naam = 'Wachtwoordloos'; Tag = 'Passwordless' }
    )
    'Schiava' = @(
        @{ Naam = 'Persoonlijk';    Tag = 'Personal-SCH' }
        @{ Naam = 'Gedeeld';        Tag = 'Shared-SCH' }
    )
    'Brouwer Horeca' = @(
        @{ Naam = 'Persoonlijk';    Tag = 'Personal-HGB' }
        @{ Naam = 'Gedeeld';        Tag = 'Shared-HGB' }
    )
    'Alleen Windows' = @(
        @{ Naam = 'Windows';        Tag = 'Windows' }
    )
}
#endregion

#region Vensterfuncties ------------------------------------------------------------
if (-not ('Win32Functions.Win32ShowWindowAsync' -as [type])) {
    Add-Type -MemberDefinition @"
[DllImport("user32.dll")]
public static extern bool ShowWindowAsync(IntPtr hWnd, int nCmdShow);
"@ -Name 'Win32ShowWindowAsync' -Namespace 'Win32Functions'
}

function Hide-CmdWindow {
    Get-Process -Name cmd -ErrorAction Ignore | ForEach-Object {
        if ($_.MainWindowHandle -ne [IntPtr]::Zero) {
            [void][Win32Functions.Win32ShowWindowAsync]::ShowWindowAsync($_.MainWindowHandle, 2)
        }
    }
}

function Set-PowershellWindow([int]$State) {
    # 2 = minimaliseren, 10 = standaard tonen
    $handle = (Get-Process -Id $PID).MainWindowHandle
    if ($handle -ne [IntPtr]::Zero) {
        [void][Win32Functions.Win32ShowWindowAsync]::ShowWindowAsync($handle, $State)
    }
}
#endregion

#region Huisstijl: kleuren en fonts ------------------------------------------------
$C = @{
    Groen    = [System.Drawing.Color]::FromArgb(0, 83, 61)      # aef-groen
    Oranje   = [System.Drawing.Color]::FromArgb(239, 125, 0)    # aef-oranje
    Creme    = [System.Drawing.Color]::FromArgb(254, 241, 228)  # aef-creme
    Wit      = [System.Drawing.Color]::FromArgb(255, 255, 255)  # aef-wit
    Zwart    = [System.Drawing.Color]::FromArgb(29, 29, 27)     # aef-zwart
    Groen20  = [System.Drawing.Color]::FromArgb(204, 221, 216)  # aef-groen-20
    Oranje20 = [System.Drawing.Color]::FromArgb(252, 229, 204)  # aef-oranje-20
}

$Script:FontCollection = New-Object System.Drawing.Text.PrivateFontCollection
$fontDir = Join-Path $Root 'fonts'
if (Test-Path $fontDir) {
    Get-ChildItem -Path $fontDir -File -Recurse |
        Where-Object { $_.Extension -in '.ttf', '.otf' } |
        ForEach-Object { $Script:FontCollection.AddFontFile($_.FullName) }
}

function New-AefFont {
    param(
        [string[]]$Families,
        [single]$Size,
        [System.Drawing.FontStyle]$Style = [System.Drawing.FontStyle]::Regular
    )
    $installed = [System.Drawing.FontFamily]::Families
    foreach ($name in $Families) {
        $family = $Script:FontCollection.Families | Where-Object Name -eq $name | Select-Object -First 1
        if (-not $family) { $family = $installed | Where-Object Name -eq $name | Select-Object -First 1 }
        if (-not $family) { continue }
        foreach ($s in @($Style, [System.Drawing.FontStyle]::Regular)) {
            if ($family.IsStyleAvailable($s)) {
                return New-Object System.Drawing.Font($family, $Size, $s, [System.Drawing.GraphicsUnit]::Pixel)
            }
        }
    }
    New-Object System.Drawing.Font('Segoe UI', $Size, $Style, [System.Drawing.GraphicsUnit]::Pixel)
}

$Bold = [System.Drawing.FontStyle]::Bold
$F = @{
    Titel      = New-AefFont -Families 'Tiempos Headline', 'Tiempos Headline Bold', 'Georgia' -Size 34 -Style $Bold
    Sectie     = New-AefFont -Families 'Tiempos Headline', 'Tiempos Headline Bold', 'Georgia' -Size 20 -Style $Bold
    Body       = New-AefFont -Families 'Montserrat', 'Segoe UI' -Size 14
    Klein      = New-AefFont -Families 'Montserrat', 'Segoe UI' -Size 13
    Tegel      = New-AefFont -Families 'Montserrat SemiBold', 'Segoe UI Semibold', 'Montserrat' -Size 15 -Style $Bold
    Label      = New-AefFont -Families 'Montserrat', 'Segoe UI' -Size 19 -Style $Bold
    Merk       = New-AefFont -Families 'Montserrat', 'Segoe UI' -Size 13 -Style $Bold
}
#endregion

#region Venster -------------------------------------------------------------------
$Marge      = 40
$FormBreed  = 640
$Binnen     = $FormBreed - 2 * $Marge

$form = New-Object System.Windows.Forms.Form
$form.Text            = 'Asia Express Food - Profiel kiezen'
$form.ClientSize      = New-Object System.Drawing.Size($FormBreed, 760)
$form.StartPosition   = 'CenterScreen'
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox     = $false
$form.MinimizeBox     = $false
$form.BackColor       = $C.Creme
$form.ForeColor       = $C.Zwart
$form.AutoScaleMode   = 'None'
$form.Topmost         = $true
$form.KeyPreview      = $true

function New-AefLabel([string]$Text, $Font, $Color, [int]$X, [int]$Y, [int]$Width) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text      = $Text
    $l.Font      = $Font
    $l.ForeColor = $Color
    $l.BackColor = [System.Drawing.Color]::Transparent
    $l.Location  = New-Object System.Drawing.Point($X, $Y)
    $l.MaximumSize = New-Object System.Drawing.Size($Width, 0)
    $l.AutoSize  = $true
    $l.UseCompatibleTextRendering = $true   # nodig voor fonts uit de map fonts\
    $l
}

# --- Kop: logo (op creme, nooit op groen), titel en uitleg -------------------------
$y = 32
$logoPath = Join-Path $Root 'aef-logo.png'
if (Test-Path $logoPath) {
    $logo = [System.Drawing.Image]::FromFile($logoPath)
    $logoHoogte = 48
    $pic = New-Object System.Windows.Forms.PictureBox
    $pic.Image    = $logo
    $pic.SizeMode = 'Zoom'
    $pic.Size     = New-Object System.Drawing.Size([int]($logo.Width * $logoHoogte / $logo.Height), $logoHoogte)
    $pic.Location = New-Object System.Drawing.Point($Marge, $y)
    $form.Controls.Add($pic)
    $y += $logoHoogte + 28
} else {
    $form.Controls.Add((New-AefLabel 'Asia Express Food' $F.Merk $C.Groen $Marge $y $Binnen))
    $y += 30
}

$titel = New-AefLabel 'Kies een profiel' $F.Titel $C.Groen $Marge $y $Binnen
$form.Controls.Add($titel)
$y += 50

$uitleg = New-AefLabel 'Het profiel bepaalt de Autopilot group tag van dit apparaat. Kies de organisatie en het soort gebruik.' $F.Body $C.Zwart $Marge $y $Binnen
$form.Controls.Add($uitleg)
$y += 52

# --- Voettekst: status en knoppen ---------------------------------------------------
$footer = New-Object System.Windows.Forms.Panel
$footer.Dock      = 'Bottom'
$footer.Height    = 88
$footer.BackColor = $C.Creme

$lijn = New-Object System.Windows.Forms.Panel
$lijn.Dock      = 'Top'
$lijn.Height    = 1
$lijn.BackColor = $C.Groen20
$footer.Controls.Add($lijn)

$status = New-AefLabel 'Nog geen profiel gekozen' $F.Klein $C.Zwart $Marge 35 260
$footer.Controls.Add($status)

$okButton = New-Object System.Windows.Forms.Button
$okButton.Text         = 'Doorgaan'
$okButton.Font         = $F.Label
$okButton.Size         = New-Object System.Drawing.Size(150, 44)
$okButton.Location     = New-Object System.Drawing.Point(($FormBreed - $Marge - 150), 22)
$okButton.FlatStyle    = 'Flat'
$okButton.FlatAppearance.BorderSize = 0
$okButton.BackColor    = $C.Oranje20
$okButton.ForeColor    = $C.Wit
$okButton.Enabled      = $false
$okButton.Cursor       = 'Hand'
$okButton.UseCompatibleTextRendering = $true
$okButton.DialogResult = [System.Windows.Forms.DialogResult]::OK
$footer.Controls.Add($okButton)

$form.AcceptButton = $okButton

# Een profiel kiezen is verplicht: het venster gaat alleen dicht via "Doorgaan"
# met een gekozen profiel. Esc, Alt+F4 en het kruisje doen niets.
$form.ControlBox = $false
$form.Add_FormClosing({
    param($sender, $e)
    $gekozen = $Tiles | Where-Object Checked | Select-Object -First 1
    if ($e.CloseReason -eq [System.Windows.Forms.CloseReason]::UserClosing -and
        ($form.DialogResult -ne [System.Windows.Forms.DialogResult]::OK -or -not $gekozen)) {
        $e.Cancel = $true
        $form.DialogResult = [System.Windows.Forms.DialogResult]::None
        $status.Text = 'Kies eerst een profiel'
    }
})

# --- Profieltegels -------------------------------------------------------------------
# Alle tegels staan in een paneel, zodat er altijd maar een gekozen kan zijn.
$content = New-Object System.Windows.Forms.Panel
$content.Location   = New-Object System.Drawing.Point(0, $y)
$content.Size       = New-Object System.Drawing.Size($FormBreed, ($form.ClientSize.Height - $y - $footer.Height))
$content.AutoScroll = $true
$content.BackColor  = $C.Creme

$TegelGap    = 16
$TegelBreed  = [int](($Binnen - $TegelGap) / 2)
$TegelHoog   = 48
$Tiles       = New-Object System.Collections.Generic.List[System.Windows.Forms.RadioButton]

$onCheckedChanged = {
    $tile = $this
    if ($tile.Checked) {
        $tile.BackColor = $C.Groen
        $tile.ForeColor = $C.Wit
        $tile.FlatAppearance.MouseOverBackColor = $C.Groen
        $status.Text      = "Group tag: $($tile.Tag)"
        $okButton.Enabled   = $true
        $okButton.BackColor = $C.Oranje
    } else {
        $tile.BackColor = $C.Wit
        $tile.ForeColor = $C.Groen
        $tile.FlatAppearance.MouseOverBackColor = $C.Oranje20
    }
}

$cy = 4
foreach ($org in $Profiles.Keys) {
    $content.Controls.Add((New-AefLabel $org $F.Sectie $C.Groen $Marge $cy $Binnen))
    $cy += 36

    $i = 0
    foreach ($p in $Profiles[$org]) {
        $col = $i % 2
        $row = [math]::Floor($i / 2)

        $rb = New-Object System.Windows.Forms.RadioButton
        $rb.Appearance = 'Button'
        $rb.FlatStyle  = 'Flat'
        $rb.FlatAppearance.BorderSize         = 2
        $rb.FlatAppearance.BorderColor        = $C.Groen
        $rb.FlatAppearance.CheckedBackColor   = $C.Groen
        $rb.FlatAppearance.MouseOverBackColor = $C.Oranje20
        $rb.FlatAppearance.MouseDownBackColor = $C.Groen20
        $rb.BackColor = $C.Wit
        $rb.ForeColor = $C.Groen
        $rb.Font      = $F.Tegel
        $rb.Text      = $p.Naam
        $rb.Tag       = $p.Tag
        $rb.TextAlign = 'MiddleLeft'
        $rb.Padding   = New-Object System.Windows.Forms.Padding(14, 0, 0, 0)
        $rb.Size      = New-Object System.Drawing.Size($TegelBreed, $TegelHoog)
        $rb.Location  = New-Object System.Drawing.Point(($Marge + $col * ($TegelBreed + $TegelGap)), ($cy + $row * ($TegelHoog + 12)))
        $rb.Cursor    = 'Hand'
        $rb.UseCompatibleTextRendering = $true
        $rb.Add_CheckedChanged($onCheckedChanged)
        $rb.Add_DoubleClick({ if ($this.Checked) { $form.DialogResult = 'OK' } })

        $content.Controls.Add($rb)
        $Tiles.Add($rb)
        $i++
    }
    $rows = [math]::Ceiling($Profiles[$org].Count / 2)
    $cy += $rows * ($TegelHoog + 12) + 20
}

$form.Controls.Add($content)
$form.Controls.Add($footer)

# Een radioknop wordt gekozen zodra hij focus krijgt; start dus zonder keuze.
$form.ActiveControl = $null
$form.Add_Shown({
    $form.ActiveControl = $null
    foreach ($t in $Tiles) { $t.Checked = $false }
    $okButton.Enabled   = $false
    $okButton.BackColor = $C.Oranje20
    $status.Text        = 'Nog geen profiel gekozen'
    $form.Activate()
})
#endregion

#region Tonen en resultaat -------------------------------------------------------------
Hide-CmdWindow
Set-PowershellWindow 2

$result = $form.ShowDialog()

Set-PowershellWindow 10

$keuze = $Tiles | Where-Object Checked | Select-Object -First 1
if ($result -eq [System.Windows.Forms.DialogResult]::OK -and $keuze) {
    $GroupTag = [string]$keuze.Tag
    Write-Host "Gekozen profiel: $GroupTag" -ForegroundColor Green
} else {
    $GroupTag = $null
    Write-Warning 'Geen profiel gekozen.'
}

if ($logo) { $logo.Dispose() }
$form.Dispose()
#endregion
