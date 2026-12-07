# Starts mGBA with the ROM, mutes it and loads remote.lua through UI Automation
# (no keyboard or mouse needed), then minimizes it: minimized, it keeps running
# (pauseOnMinimize=0).  $ToolsMenu is the name of mGBA's Tools menu in your UI
# language ("Tools" in English, "Herramientas" in Spanish).
param(
  [string]$Base = "$env:USERPROFILE\Documents\Github\polished-emulador",
  [string]$Rom = "$Base\work\polishedcrystal-3.2.3.gbc",
  [string]$Mgba = "$Base\mgba\mGBA-0.10.5-win32",
  [string]$ToolsMenu = "Herramientas",
  [int]$Port = 7790
)
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
$A = [System.Windows.Automation.AutomationElement]
$TS = [System.Windows.Automation.TreeScope]
$CT = [System.Windows.Automation.ControlType]
$env:MGBA_REMOTE_PORT = "$Port"
$d = (Resolve-Path $Mgba).Path
$lua = (Resolve-Path "$PSScriptRoot\remote.lua").Path
$rompath = (Resolve-Path $Rom).Path
$p = Start-Process "$d\mGBA.exe" -PassThru -ArgumentList @("-C","mute=1","-C","volume=0","-C","audioSync=0","-C","videoSync=0","-C","pauseOnFocusLost=0","-C","pauseOnMinimize=0","`"$rompath`"")
function Wins() { $A::RootElement.FindAll($TS::Children, (New-Object System.Windows.Automation.PropertyCondition($A::ProcessIdProperty, $p.Id))) }
function Item($root, $name) { $root.FindFirst($TS::Descendants, (New-Object System.Windows.Automation.PropertyCondition($A::NameProperty, $name))) }
$main = $null
for ($i = 0; $i -lt 40 -and -not $main; $i++) { Start-Sleep -Milliseconds 300; $main = Wins | Where-Object { $_.Current.Name -like "mGBA - *" } | Select-Object -First 1 }
$t = Item $main $ToolsMenu
$t.GetCurrentPattern([System.Windows.Automation.ExpandCollapsePattern]::Pattern).Expand()
Start-Sleep -Milliseconds 600
(Item $main "Scripting...").GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
$w = $null
for ($i = 0; $i -lt 40 -and -not $w; $i++) { Start-Sleep -Milliseconds 300; $w = Wins | Where-Object { $_.Current.Name -eq "Scripting" } | Select-Object -First 1 }
$edit = $w.FindFirst($TS::Descendants, (New-Object System.Windows.Automation.PropertyCondition($A::ControlTypeProperty, $CT::Edit)))
$run = Item $w "Run"
$edit.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).SetValue("dofile([[$lua]])")
Start-Sleep -Milliseconds 300
$run.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
Start-Sleep 1
foreach ($v in @($w, $main)) { try { $v.GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern).SetWindowVisualState("Minimized") } catch {} }
Get-Content "$env:TEMP\mgba_remote$Port.log"
