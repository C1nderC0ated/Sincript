@echo off
echo off
rem  Capture the script's location before any shift renumbers argument zero, with delayed
rem  expansion off so an exclamation mark survives. Later read both only with delayed expansion,
rem  and pass values built from them in a variable, never as a call argument.
setlocal DisableDelayedExpansion
set "SCRIPT_DIR=%~dp0"
set "_SELFPATH=%~f0"
rem  Backup folder too, while delayed expansion is off. Resolves OneDrive-redirected Documents.
set "DOCS=%USERPROFILE%\Documents"
rem  Read it with the console on UTF-8: the pipe converts reg's output to the console code page,
rem  which turns letters it lacks into "?". :Utf8On needs delayed expansion, so this is inline.
set "_cpDocs="
for /f "tokens=2 delims=:" %%p in ('chcp') do for /f "delims=. " %%q in ("%%p") do set "_cpDocs=%%q"
if defined _cpDocs for /f "eol=0 delims=0123456789" %%c in ("%_cpDocs%") do set "_cpDocs="
if defined _cpDocs chcp 65001 >nul
for /f "tokens=2,*" %%a in ('reg query "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders" /v Personal 2^>nul ^| findstr /I "Personal"') do set "DOCS=%%b"
if defined _cpDocs chcp %_cpDocs% >nul
set "_cpDocs="
rem  call set expands a registry value stored unexpanded. Only such a value goes through it:
rem  call re-parses its arguments and would mangle a percent sign or caret in a real path.
if "%DOCS:~0,1%"=="%%" call set "DOCS=%DOCS%"
if "%DOCS:~-1%"==" " set "DOCS=%DOCS:~0,-1%"
rem  Windows forbids ? in a path, so one here means the read was damaged: keep the default.
if not "%DOCS:?=%"=="%DOCS%" set "DOCS=%USERPROFILE%\Documents"
set "BACKUP_DIR=%DOCS%\PerfTweaks_Backups"
rem =====================================================================================
rem  PerfTweaks - a curated, reversible Windows 10/11 optimizer with a category menu.
rem  Every registry change is backed up first as a .reg file. Backups and status makes a
rem  restore point and a full registry export - do that first.
rem =====================================================================================
rem ---------- Command line ----------
rem  Parsed before the elevation probe: a command-line run never self-elevates, so the caller
rem  gets the exit code of the work. Parsed with delayed expansion off: with it on, a "!" in an
rem  argument is lost and !NAME! expanded before any check sees the value. No argument is read
rem  with set "_a=%~1": cmd pairs the quotes inside /preset:"a&b" with the outer ones, and the
rem  text after the "&" ran as a command. :_ArgRead takes it from an echo capture instead.
set "_CLIPRESET=" & set "_CLIDNS=" & set "_CLINORP=" & set "_CLIHELP=" & set "_CLIBAD=" & set "_CLIPLAN="
set "_RELAUNCHED=" & set "_CLIANY=" & set "_RELSID="
rem  The preset "!" check's findstr patterns, set while delayed expansion is off so they keep their
rem  "!" and "^": read later as !_PBP1! they are inserted as they are.
set "_PBP0=^"
set "_PBP1=^[^#;].*!"
set "_PBP2=^!"
rem  Every argument as given, quotes kept, for the 64-bit rerun below (shift does not change %*).
rem  jeb's capture: with echo on, a rem line prints its text as given and runs none of it.
set "_ARGF=%TEMP%\pt_args_%RANDOM%%RANDOM%.txt"
del "%_ARGF%" >nul 2>&1
setlocal
set "prompt=#"
> "%_ARGF%" (
    echo on
    for %%# in (1) do rem @%*@
    @echo off
)
endlocal
call :_ArgRead _ALLARGS keep
if not defined _ARGOK set "_ALLARGS=%*"

:_argLoop
if not defined _ARGF set "_ARGF=%TEMP%\pt_args_%RANDOM%%RANDOM%.txt"
del "%_ARGF%" >nul 2>&1
setlocal
set "prompt=#"
> "%_ARGF%" (
    echo on
    for %%# in (1) do rem @%1@
    @echo off
)
endlocal
rem  Quotes around only the value (/preset:"light") go, as quotes around the whole option do.
call :_ArgRead _a strip
if defined _ARGOK goto _argHave
rem  No writable TEMP: the plain read, which a quote inside the argument can still break.
set "_a=%~1"
if not defined _a goto _argDone
set "_a=%_a:"=%"

:_argHave
rem  Nothing left means no argument, or an empty one, which ends the list as "%~1"=="" does.
if not defined _a goto _argDone
shift
rem  /elevated is the relaunch marker, not a command-line request, so it does not set _CLIANY.
rem  It carries the starting account's SID (/elevated:S-1-5-...) for the account check.
if /i "%_a:~0,9%"=="/elevated" set "_RELAUNCHED=1" & set "_RELSID=%_a:~10%" & goto _argLoop
rem  Any other argument means command-line mode, even an empty option: :CliRun then reports it.
set "_CLIANY=1"
if /i "%_a%"=="/?"          set "_CLIHELP=1" & goto _argLoop
if /i "%_a%"=="/help"       set "_CLIHELP=1" & goto _argLoop
if /i "%_a%"=="/norestore"  set "_CLINORP=1" & goto _argLoop
if /i "%_a:~0,8%"=="/preset:" goto _argPreset
if /i "%_a:~0,5%"=="/dns:"    goto _argDns
if /i "%_a:~0,6%"=="/plan:"   goto _argPlan
set "_CLIBAD=%_a%"
goto _argLoop
rem  One label per value: chaining the empty check and goto on one line makes the goto conditional.
:_argPreset
set "_CLIPRESET=%_a:~8%"
if not defined _CLIPRESET set "_CLIBAD=%_a%"
goto _argLoop

:_argDns
set "_CLIDNS=%_a:~5%"
if not defined _CLIDNS set "_CLIBAD=%_a%"
goto _argLoop

:_argPlan
set "_CLIPLAN=%_a:~6%"
if not defined _CLIPLAN set "_CLIBAD=%_a%"
goto _argLoop

:_ArgRead
rem  %1 = variable to set from the capture in _ARGF, %2 = keep (quotes stay) or strip. Sets _ARGOK
rem  when the capture could be read. The line is "#rem @ARG@ ": cut to the first @, then the space
rem  and the last @. The value comes back through for /f, which keeps "!", "&" and quotes as text.
set "_ARGOK=" & set "%~1=" & set "_rawarg="
if not exist "%_ARGF%" goto :eof
set "_ARGOK=1"
for /f "usebackq delims=" %%L in ("%_ARGF%") do set "_rawarg=%%L"
del "%_ARGF%" >nul 2>&1
setlocal EnableDelayedExpansion
if defined _rawarg set "_rawarg=!_rawarg:*@=!"
if defined _rawarg if "!_rawarg:~-1!"==" " set "_rawarg=!_rawarg:~0,-1!"
if defined _rawarg if "!_rawarg:~-1!"=="@" set "_rawarg=!_rawarg:~0,-1!"
if /i not "%~2"=="keep" if defined _rawarg set "_rawarg=!_rawarg:"=!"
if not defined _rawarg goto :eof
for /f delims^=^ eol^= %%V in ("!_rawarg!") do endlocal & set "%~1=%%V"
goto :eof

:_argDone
setlocal EnableDelayedExpansion
rem  Windows' own tools first: a PATH with a Git or MSYS bin folder ahead of System32 hands the
rem  script GNU find, sort and timeout, and GNU find reads the line count find /c /v "" as a
rem  search of the C: drive and walks it. This process only; nothing outside the script changes.
rem  Read late: a percent read pastes PATH into the line, where a quoted entry holding & splits it
rem  and every entry after it is lost. Nothing above runs a tool Git or MSYS ship.
set "PATH=!SystemRoot!\System32;!PATH!"
cd /d "!SCRIPT_DIR!" 2>nul
rem  A 32-bit cmd (started by a 32-bit program) sees SysWOW64 as System32 and writes HKLM\SOFTWARE
rem  under WOW6432Node, where 64-bit Windows never reads it. Run again in the 64-bit cmd instead.
if not defined PROCESSOR_ARCHITEW6432 goto _is64
if not exist "!SystemRoot!\Sysnative\cmd.exe" goto _is64
"!SystemRoot!\Sysnative\cmd.exe" /d /s /c ""!_SELFPATH!" !_ALLARGS!"
exit /b !errorlevel!

:_is64
rem  Help needs nothing below: no backup folder, no log, no probes.
if defined _CLIHELP goto CliHelp
rem ---------- Self-elevate to Administrator (robust, cannot loop) ----------
rem  net session needs the Server service, so fall back to fltmc, then a service-free reg query.
set "_ELEV="
net session >nul 2>&1 || fltmc >nul 2>&1 || reg query "HKU\S-1-5-19" >nul 2>&1
if not errorlevel 1 ( set "_ELEV=1" & goto AdminOK )
rem  A command-line run never relaunches: :CliRun reports why and returns a usable exit code.
rem  Test _CLIANY, not _CLIPRESET: every option, even a typo, is a command-line request.
if defined _CLIANY ( set "_ELEV=0" & goto AdminOK )
if defined _RELAUNCHED goto AdminWarn
echo Requesting Administrator privileges...
rem  Use _SELFPATH: after the argument loop's shift, argument zero no longer names this script.
set "PT_SELF=!_SELFPATH!"
rem  cmd.exe /d /s /c ""path" /elevated:SID": with /s the quoted path stays whole, so & @ ^ ( , ; =
rem  in it are safe; the runas verb of a .cmd file splits on them. No -WorkingDirectory: brackets
rem  in it are wildcards to Start-Process, and the elevated copy changes folder itself. An elevated
rem  window cannot see mapped drive letters, so that case exits 3. The SID lets the elevated copy
rem  tell whether the prompt was answered with another account's password.
rem  -ErrorAction Stop plus try/catch: a declined UAC prompt exits 1. Only 0 means started and only 3
rem  the network drive: no powershell.exe (9009) or a crash (a negative code) is a failure too.
rem  It runs in this window: PowerShell started while a classic console is at 65001 (the "Use Unicode
rem  UTF-8" option) switches it to a raster font, so it starts at 437 and the page goes back after.
set "_elcp="
for /f "tokens=2 delims=:" %%p in ('chcp') do set "_elcp=%%p"
if defined _elcp set "_elcp=!_elcp: =!"
if defined _elcp set "_elcp=!_elcp:.=!"
if not "!_elcp!"=="65001" set "_elcp="
if defined _elcp chcp 437 >nul
powershell -NoProfile -Command "try{ if($env:PT_SELF -match '^[A-Za-z]:' -and (New-Object IO.DriveInfo $env:PT_SELF.Substring(0,1)).DriveType -eq 'Network'){ exit 3 }; $u=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value; Start-Process -FilePath ($env:SystemRoot+'\System32\cmd.exe') -ArgumentList ('/d /s /c \"\"'+$env:PT_SELF+'\" /elevated:'+$u+'\"') -Verb RunAs -ErrorAction Stop }catch{ exit 1 }" >nul 2>&1
set "_elrc=!errorlevel!"
if defined _elcp chcp 65001 >nul <nul
set "_elcp="
if "!_elrc!"=="3" (
    set "PT_SELF="
    echo.
    echo [WARN] sincript is on a mapped network drive, which an elevated window cannot see.
    echo        Copy the sincript folder to a local drive, for example Downloads, and run it there.
    set "_SPREFUSED=mapped network drive"
    goto AdminWarn
)
if "!_elrc!"=="0" exit /b 0
set "PT_SELF="
echo.
echo [WARN] The elevation prompt did not go through - either it was declined, or PowerShell
echo        is blocked / unavailable on this machine.
goto AdminWarn

:OtherAccountCheck
rem  In: _RELSID, the SID of the account that started the relaunch. whoami's CSV fields are not
rem  translated. Sets _OAQUIT when the user stops rather than change another account.
set "_mysid="
for /f "tokens=2 delims=," %%s in ('whoami /user /fo csv /nh 2^>nul') do set "_mysid=%%~s"
if not defined _mysid goto :eof
if /i "!_mysid!"=="!_RELSID!" goto :eof
echo.
echo [WARN] This window runs as another account: the one whose password was typed at the UAC
echo        prompt ^(!USERNAME!^). Per-user tweaks, Cleanup's user folders, the Recycle Bin and
echo        the backups would all belong to THAT account, not to the one that started sincript.
echo        To change your own settings, make your account an administrator first.
set "_oa="
set /p "_oa=Continue as !USERNAME!? (Y/N): "
if /i not "!_oa!"=="Y" set "_OAQUIT=1"
set "_LOGMSG=Elevated as another account (!USERNAME!) - answer: !_oa!" & call :LogVar _LOGMSG
goto :eof

:InteractiveSid
rem  A window that was already elevated when sincript started (right-click, Run as administrator)
rem  carries no /elevated:SID. The account that clicked owns this session's Explorer: its SID stands
rem  in, so :OtherAccountCheck can tell whether another account's password answered the UAC prompt.
rem  No Explorer in this session (a service, a custom shell), or no answer: no SID, so no check.
set "_isres=!TEMP!\pt_isid_%RANDOM%.txt"
del "!_isres!" >nul 2>&1
set "PT_IS_RES=!_isres!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $sid=''; try { $s=(Get-Process -Id $PID).SessionId; $e=@(Get-CimInstance -ClassName Win32_Process -Filter ('Name=''explorer.exe'' and SessionId=' + $s)); if($e.Count -gt 0){ $o=Invoke-CimMethod -InputObject $e[0] -MethodName GetOwnerSid; if($o.ReturnValue -eq 0 -and $o.Sid){ $sid=[string]$o.Sid } } } catch { $sid='' }; $sid | Out-File -LiteralPath $env:PT_IS_RES -Encoding ASCII"
set "PT_IS_RES="
if exist "!_isres!" for /f "usebackq delims=" %%s in ("!_isres!") do set "_RELSID=%%s"
del "!_isres!" >nul 2>&1
goto :eof

:QeHop
rem  The startup hop, for an elevated menu run. cmd keeps the console input mode it started with and puts
rem  it back before every program it runs, so a mode set once in this cmd comes back on with the next
rem  command, while a cmd started after a PowerShell set the mode keeps that mode by itself. So one
rem  PowerShell (:_qeRun) saves the console's input mode, sets it to (mode OR 0x80) AND NOT 0x50, starts
rem  the session cmd in this console, waits, puts the saved mode back and exits with the session's code.
rem  Both 0x40 (QuickEdit) and 0x10 (mouse input) go: mouse input on with QuickEdit off puts Windows
rem  Terminal into mouse tracking, and its wheel and its own selection stop. The PowerShell deletes the
rem  result file once the session runs, or writes into it why it did not; a file that stays means the
rem  session never started, and this cmd runs it itself.
rem  In: _SELFPATH, _RELSID. Out: _QEHOPRC, the session's exit code, or _QEHOPNO, why there was no hop.
set "PT_QEHOP=1"
rem  No hop when the session cmd could not start: the script's own path names no file when the script was
rem  started by a quoted name that cmd found through PATH (it resolves the name against the current folder)
rem  or by a quoted name without its extension, and with no powershell.exe on PATH cmd would print its "not
rem  recognized" error into this window. Both are checked before the result file is made; this cmd then
rem  runs the session itself.
if not exist "!_SELFPATH!" set "_QEHOPNO=script path not found" & goto :eof
for %%x in (powershell.exe) do if "%%~$PATH:x"=="" set "_QEHOPNO=no powershell.exe" & goto :eof
rem  The hundredths too: cmd seeds RANDOM from the clock in seconds, so two windows started in the
rem  same second would draw the same name.
set "_qeres=!TEMP!\pt_qehop_!RANDOM!!RANDOM!!time:~-2!.txt"
copy /y nul "!_qeres!" >nul 2>&1
if not exist "!_qeres!" set "_QEHOPNO=TEMP is not writable" & goto :eof
rem  As the self-elevation relaunch does: PowerShell started while a classic console is at 65001 switches
rem  it to a raster font, so it starts at 437. It puts 65001 back itself before the session starts.
set "_qecp="
for /f "tokens=2 delims=:" %%p in ('chcp') do set "_qecp=%%p"
if defined _qecp set "_qecp=!_qecp: =!"
if defined _qecp set "_qecp=!_qecp:.=!"
if not "!_qecp!"=="65001" set "_qecp="
if defined _qecp chcp 437 >nul
rem  COMPlus_JITMinOpts=1 has .NET Framework compile this PowerShell's code without optimising it, which
rem  shortens its start where .NET has no native images (the test laptop: about 1.8 s to 1.1 s). It is an
rem  unsupported runtime switch: a runtime that ignores it loses nothing. It is for the hop's PowerShell
rem  only. PT_QE_JIT keeps the user's own value (or none), the PowerShell hands that to the session cmd, and
rem  this cmd puts it back right after the call and the page, so no other .NET program runs with the switch
rem  (chcp, which puts the page back first, is native code).
set "PT_QE_RES=!_qeres!" & set "PT_QE_SELF=!_SELFPATH!" & set "PT_QE_SID=!_RELSID!" & set "PT_QE_CP=!_qecp!" & set "PT_QE_MP=!PSModulePath!" & set "PT_QE_JIT=!COMPlus_JITMinOpts!" & set "COMPlus_JITMinOpts=1"
rem  This cmd sees each Ctrl+C and Ctrl+Break of the session too, and would ask "Terminate batch job
rem  (Y/N)?" once more when the session ends, so the window would wait for a second answer. That
rem  question reads the input of the routine it is asked in, takes the end of input as N, and prints to
rem  the routine's output: _qeRun runs with both from nul, and its PowerShell gets this window's input
rem  and output back through handles 3 and 4.
rem  This block, :_qeRun's block and the gate's call line in :AdminOK hold everything this cmd runs once
rem  the session has ended. cmd reads each of them whole before it runs it, so this cmd reads no command
rem  of the file after the session: a file replaced while the session ran (a new version, a merge) would
rem  otherwise be read at the old offsets, and whatever sits there would run, a second session too. Each
rem  goto :eof and exit /b after the session still opens the file to seek to its end, so a script removed
rem  meanwhile prints "The batch file cannot be found." and the run ends with 1.
(
    call :_qeRun 3<&0 4>&1 <nul >nul
    if defined _qecp chcp 65001 >nul <nul
    set "COMPlus_JITMinOpts=!PT_QE_JIT!" & set "PT_QE_RES=" & set "PT_QE_SELF=" & set "PT_QE_SID=" & set "PT_QE_CP=" & set "PT_QE_MP=" & set "PT_QE_JIT=" & set "_qecp="
    if not exist "!_qeres!" set "_QEHOPRC=!_qerc!" & goto :eof
    set "_QEHOPNO=PowerShell exit !_qerc!"
    for /f "usebackq delims=" %%w in ("!_qeres!") do set "_QEHOPNO=%%w, PowerShell exit !_qerc!"
    del "!_qeres!" >nul 2>&1
    goto :eof
)

:_qeRun
rem  The hop's PowerShell, on this window's own input and output. No Add-Type compile and no cmdlet
rem  (New-Object alone loads a module, about half a second): mscorlib's internal Win32Native P/Invokes,
rem  reached by reflection, read and set the mode. It ignores Ctrl+C only after the session started,
rem  since a child inherits that, and it hands Ctrl+Break to Convert.ToBoolean as its control handler,
rem  which keeps the key from PowerShell's debugger. The session cmd is quoted as the relaunch quotes
rem  it, with /elevated:SID exactly when this copy has a SID; anything else there stops the hop. Before the
rem  start it gives the session the user's own PSModulePath and COMPlus_JITMinOpts (or none) back, removes the
rem  PT_QE_ hand-off and drops SeDebugPrivilege: PowerShell enables that in its own token while it starts (.NET
rem  Framework's ProcessManager), and the session cmd would inherit it enabled. LeaveDebugMode has a try of its
rem  own: it throws where the token does not hold the privilege at all (an account whose Debug programs right a
rem  policy removed), and the catch around the start would then stop every hop there.
rem  A block, for the reason :QeHop gives before its own: nothing of it is read again after the session.
(
    powershell -NoProfile -NonInteractive -Command "$r=$env:PT_QE_RES;$q=[char]34;$x='';$p=$null;$m0=$null;$why='no console input mode';$f=[Reflection.BindingFlags]'NonPublic,Static';try{$w=[object].Assembly.GetType('Microsoft.Win32.Win32Native');$ch=$w.GetMethod('SetConsoleCtrlHandler',$f);$d=[Delegate]::CreateDelegate($w.GetNestedType('ConsoleCtrlHandlerRoutine',$f),[Convert].GetMethod('ToBoolean',[type[]]@([int])));[void]$ch.Invoke($null,@($d,$true));$sm=$w.GetMethod('SetConsoleMode',$f);$h=$w.GetMethod('GetStdHandle',$f).Invoke($null,@(-10));$a=@($h,0);if(-not $w.GetMethod('GetConsoleMode',$f).Invoke($null,$a)){throw $why};if(-not $sm.Invoke($null,@($h,(($a[1] -bor 0x80) -band -81)))){throw $why};$m0=$a[1];if($env:PT_QE_CP){$c=[uint32]$env:PT_QE_CP;[void]$w.GetMethod('SetConsoleCP',$f).Invoke($null,@($c));[void]$w.GetMethod('SetConsoleOutputCP',$f).Invoke($null,@($c))};$why='not a SID';$s=$env:PT_QE_SID;if($s){if($s -notmatch '\AS-[0-9-]+\z'){throw $why};$x=' /elevated:'+$s};$why='cmd did not start';$i=[Diagnostics.ProcessStartInfo]::new(($env:SystemRoot+'\System32\cmd.exe'),('/d /s /c '+$q+$q+$env:PT_QE_SELF+$q+$x+$q));$i.UseShellExecute=$false;[Environment]::SetEnvironmentVariable('PSModulePath',$env:PT_QE_MP);[Environment]::SetEnvironmentVariable('COMPlus_JITMinOpts',$env:PT_QE_JIT);foreach($n in 'RES','SELF','SID','CP','MP','JIT'){[Environment]::SetEnvironmentVariable('PT_QE_'+$n,$null)};try{[Diagnostics.Process]::LeaveDebugMode()}catch{};$p=[Diagnostics.Process]::Start($i)}catch{try{[IO.File]::WriteAllText($r,$why)}catch{}}finally{if($null -ne $p){try{[IO.File]::Delete($r)}catch{};if([IO.File]::Exists($r)){[Threading.Thread]::Sleep(100);try{[IO.File]::Delete($r)}catch{}};[void]$ch.Invoke($null,@($null,$true));$p.WaitForExit()};if($null -ne $m0){[void]$sm.Invoke($null,@($h,$m0))}};if($null -eq $p){exit 1};exit $p.ExitCode" 0<&3 1>&4
    set "_qerc=!errorlevel!"
    goto :eof
)

:AdminWarn
rem  Reached when a relaunch left us unelevated or could not start. Sets _ELEV=0 so results are
rem  reported honestly, and asks before continuing in limited mode.
set "_ELEV=0"
echo.
echo [WARN] Not running as Administrator. HKLM / service / boot / hosts changes WILL fail;
echo        only per-user (HKCU) tweaks and the read-only status screens can work in this mode.
echo        For the full toolset, close this window, start sincript again and approve the prompt.
echo.
set "_lc="
set /p "_lc=Continue anyway in limited (per-user only) mode? (Y/N): "
if /i not "!_lc!"=="Y" exit /b

:AdminOK
if not defined _ELEV set "_ELEV=1"
rem  Use SCRIPT_DIR: argument zero no longer names this script after the argument loop's shift.
cd /d "!SCRIPT_DIR!" 2>nul
rem  The startup hop: the menu session runs in a second cmd that starts with QuickEdit and mouse input
rem  off, so a stray click cannot start a selection that pauses all output (:QeHop says how). Here,
rem  before anything that asks a question, so nothing is asked twice. Elevated menu runs only: a command
rem  line never hops, and in limited mode the second cmd would ask for elevation again. PT_QEHOP marks
rem  the session cmd, which goes on from here; this cmd then ends with the session's exit code, on the
rem  call's own line, so that it reads no command of this file once the session has run (see :QeHop).
rem  Only :QeHop sets PT_QEHOP and only this gate clears it: a session cmd that lost it would hop again.
set "_QEHOPRC=" & set "_QEHOPNO=" & set "_QEHOPIN=!PT_QEHOP!"
if not defined _CLIANY if not "!_ELEV!"=="1" set "_QEHOPNO=limited mode"
if not defined _CLIANY if "!_ELEV!"=="1" if not defined PT_QEHOP call :QeHop & if defined _QEHOPRC exit /b !_QEHOPRC!
set "PT_QEHOP="
rem  Answered with another account's password, UAC starts this copy as that account. A window that
rem  was elevated before sincript started carries no SID: the owner of this session's Explorer, the
rem  account that clicked, stands in. Not for command-line runs, which must never prompt.
if not defined _RELSID if not defined _CLIANY if "!_ELEV!"=="1" call :InteractiveSid
if defined _RELSID call :OtherAccountCheck
if defined _OAQUIT exit /b
rem ---------- Globals ----------
rem  Plain UI tokens also serve command-line paths and isolated screen drivers.
set "_VT=" & set "_VTCAP="
set "_cAccent="
set "_cEm="
set "_cMuted="
set "_cWarn="
set "_cGood="
set "_cReset="
set "_lIn="
set "_lOut="
set "_ruleH==================================================================================================="
set "_ruleL=--------------------------------------------------------------------------------------------------"
set "_ruleB=!_cAccent!!_lIn!!_ruleH:~0,64!!_lOut!!_cMuted! Type a number and press Enter !_cAccent!!_lIn!!_ruleH:~0,3!!_lOut!!_cReset!"
rem  _FAILS counts failed registry writes since the last reset. :SafeRegAdd and :SafeRegDelete
rem  bump it across their endlocal; :Summary reads it to report the real outcome.
set "_FAILS=0"
rem  cmd seeds %RANDOM% from the clock in seconds, so two windows started in the same second draw the
rem  same numbers. Skip a count of draws taken from the hundredths, so their sequences part.
set "_rndskip=0"
set /a "_rndskip=1!time:~-2!-100" 2>nul
for /l %%i in (1,1,!_rndskip!) do set "_rndx=!RANDOM!"
set "_rndskip=" & set "_rndx="
rem  LOGFILE is built from BACKUP_DIR by a late read, which keeps special characters intact.
set "_fnT=!BACKUP_DIR!\PerfTweaks_?.log" & call :FreshName LOGFILE
if not exist "!BACKUP_DIR!" md "!BACKUP_DIR!" >nul 2>&1
rem  Verify the folder: :SafeRegAdd refuses any tweak whose .reg backup did not land. Use delayed
rem  expansion in the block: a closing paren in the path would end the if-block early.
set "_BAKOK=1"
if not exist "!BACKUP_DIR!\" set "_BAKOK=0"
if "%_BAKOK%"=="0" (
    echo.
    echo [WARN] The backup folder could not be created:
    echo          !BACKUP_DIR!
    echo        Every registry tweak refuses to run without a per-value undo file, so nearly
    echo        all actions will report [FAIL] until this is fixed, and no log can be written.
    echo        Usual causes: Controlled Folder Access, a read-only or offline OneDrive
    echo        Documents folder, Documents on a mapped network drive ^(an elevated window
    echo        cannot see mapped drives^), or a full disk.
    echo.
)
rem  Ask only interactively: unattended, set /p returns at once; :CliRun reports this instead.
if "%_BAKOK%"=="0" if not defined _CLIANY (
    set "_lb="
    rem  No caret escaping: the double quotes already protect the parens inside this block.
    set /p "_lb=Continue anyway (status screens and file cleanup still work)? (Y/N): "
    if /i not "!_lb!"=="Y" exit /b
)
rem ---------- OS build / Win11 / GPU detection ----------
set "WIN_BUILD="
for /f "tokens=3" %%B in ('reg query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v CurrentBuildNumber 2^>nul ^| findstr /I "CurrentBuildNumber"') do set "WIN_BUILD=%%B"
set "IS_WIN11=0"
if defined WIN_BUILD if !WIN_BUILD! GEQ 22000 set "IS_WIN11=1"
rem  NVIDIA and AMD are tracked separately, since one machine can have both. GPU is one word for
rem  the header and log; actions branch on GPU_NV and GPU_AMD. One recursive reg query, read twice.
set "GPU=unknown"
set "GPU_NV=" & set "GPU_AMD="
set "_gpuf=!TEMP!\pt_gpu_%RANDOM%%RANDOM%.txt"
reg query "HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}" /s /v DriverDesc >"!_gpuf!" 2>nul
rem  Redirected input, not a file name: findstr opens a named file through the ANSI code page, so a
rem  TEMP in another alphabet would fail to open and read as "no GPU".
if exist "!_gpuf!" (findstr /I "nvidia" <"!_gpuf!") >nul 2>&1 && set "GPU_NV=1"
if exist "!_gpuf!" (findstr /I "radeon" <"!_gpuf!") >nul 2>&1 && set "GPU_AMD=1"
del "!_gpuf!" >nul 2>&1
if defined GPU_NV set "GPU=nvidia"
if defined GPU_AMD set "GPU=amd"
if defined GPU_NV if defined GPU_AMD set "GPU=nvidia+amd"
rem ---------- CPU vendor ----------
rem  VendorIdentifier is filled in by Windows at boot: GenuineIntel or AuthenticAMD.
set "CPU=unknown"
set "_cpuv="
for /f "tokens=2,*" %%A in ('reg query "HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor\0" /v VendorIdentifier 2^>nul ^| findstr /I "VendorIdentifier"') do set "_cpuv=%%B"
if defined _cpuv set "CPU=other"
if /i "!_cpuv!"=="GenuineIntel" set "CPU=intel"
if /i "!_cpuv!"=="AuthenticAMD" set "CPU=amd"
rem ---------- Machine class (laptop / desktop / unknown) ----------
rem  CmBatt Enum Count is nonzero exactly when an internal battery is present. Warning-only use.
set "MACHINE=unknown"
set "_bat="
for /f "tokens=3" %%M in ('reg query "HKLM\SYSTEM\CurrentControlSet\Services\CmBatt\Enum" /v Count 2^>nul ^| findstr /I "Count"') do set "_bat=%%M"
if not defined _bat ( reg query "HKLM\SYSTEM\CurrentControlSet\Services\CmBatt" >nul 2>&1 && set "_bat=0x0" )
if "%_bat%"=="0x0" set "MACHINE=desktop"
if defined _bat if not "%_bat%"=="0x0" set "MACHINE=laptop"
rem ---------- Virtual machine (firmware strings) ----------
rem  Windows copies the firmware's system, board and BIOS strings into the registry at boot, and
rem  every hypervisor names itself there. One reg query, no WMI/PowerShell. Warning-only use.
call :VmDetect
call :Log "PerfTweaks start - build %WIN_BUILD% win11=%IS_WIN11% cpu=%CPU% gpu=%GPU% machine=%MACHINE% vm=%VM%"
if defined _SPREFUSED call :Log "Self-elevation refused - !_SPREFUSED!"
if defined _QEHOPNO call :Log "Startup hop not used - !_QEHOPNO!: this window keeps its own QuickEdit and mouse input"
if defined _QEHOPIN if not defined _CLIANY call :Log "Startup hop: QuickEdit and mouse input are off for this session"
rem ---------- Management (Active Directory domain / Entra ID / MDM) ----------
rem  Warning-only, like the probes above: the service prompts print an [ADVISORY] when it is set.
rem  Here, before the command-line branch, so a /preset: run logs it as well.
call :MgmtCheck
rem  The command-line path branches here, after the probes it needs. It exits; it never returns.
if defined _CLIANY goto CliRun
rem  A virtual machine is a fine place to look at sincript and a poor one for hardware tweaks:
rem  say so once and let the user decide. Interactive only: a command-line run never reaches this.
rem  Asked before the colour, title and size change: a no leaves the window as it was.
if not "!VM!"=="no" if not "!VM!"=="unknown" (
    echo.
    echo [i] It appears that you're currently using a virtual machine ^(!VM!^).
    echo     Most tweaks here target real hardware: inside a VM they change little, and the
    echo     power, timer, GPU and network ones can misbehave or be undone by the hypervisor.
    set "_vmq="
    set /p "_vmq=Proceed anyway? (Y/N): "
    if /i not "!_vmq!"=="Y" exit /b
)
rem  Colour, title and size only for the menu: a command-line run leaves the caller's window as it
rem  was. The size only in a classic console, which holds 300 lines or more; mode con clears its
rem  scrollback. Windows Terminal hosts sincript in a pseudo console that holds just the tab's rows
rem  and ignores a size request: mode con would only make that console disagree with the tab, and
rem  once a screen fills the tab the rain lands on the text below the logo. mode con lists the line
rem  count first, so the first number after a colon is it.
set "_NOMODE="
set "_conl="
for /f "tokens=1,* delims=:" %%a in ('mode con 2^>nul') do if not defined _conl for /f "tokens=1" %%c in ("%%b") do (
    set "_conl=%%c"
    for /f "delims=0123456789" %%d in ("%%c") do set "_conl="
)
if defined _conl if !_conl! LSS 300 set "_NOMODE=1"
set "_conl="
call :UiInit
title Sincript - Windows 10/11 Optimizer
if not defined _NOMODE (
    mode con: cols=100 lines=36 >nul 2>&1
)
rem  The logo rains while a menu waits for a choice. :AnimInit decides once per session.
call :AnimInit
call :PickInit
rem =====================================================================================
rem  MAIN MENU
rem =====================================================================================
:MainMenu
cls
call :Logo
echo !_cAccent!!_lIn!!_ruleH:~0,3!!_lOut! !_cEm!MAIN MENU !_cAccent!!_lIn!!_ruleH:~0,84!!_lOut!!_cReset!
rem  Cached after the first call, so this is one probe per session, not per menu draw.
call :DetectSysDisk
call :DetectUndervolt
rem  Non-blocking: starts a background worker once; later draws only check for its answer.
call :DetectRefresh
call :Header
echo !_cMuted!!_lIn!!_ruleL:~0,98!!_lOut!!_cReset!
echo    !_cAccent! 1.!_cReset!  !_cEm!Cleanup ^& repair!_cReset!      temp/logs, DISM/SFC, Windows Update, Store, WinSxS!_cReset!
echo    !_cAccent! 2.!_cReset!  !_cEm!Performance tweaks!_cReset!    GameDVR off, priorities, snappier UI!_cReset!
echo    !_cAccent! 3.!_cReset!  !_cEm!Privacy ^& telemetry!_cReset!   telemetry, ads, Cortana, location off!_cReset!
echo    !_cAccent! 4.!_cReset!  !_cEm!Power plan!_cReset!            fast plan, optional no-sleep!_cReset!
echo    !_cAccent! 5.!_cReset!  !_cEm!Network ^& DNS!_cReset!         TCP tweaks, DNS, reset stack!_cReset!
echo    !_cAccent! 6.!_cReset!  !_cEm!Apps ^& files!_cReset!          OpenAsar, boot.config, hosts, SteamLight, startup!_cReset!
echo    !_cAccent! 7.!_cReset!  !_cEm!Advanced!_cReset!              !_cWarn!at your own risk:!_cReset! mitigations, timers, IPv6, GPU, WU drivers!_cReset!
echo    !_cAccent! 8.!_cReset!  !_cEm!Backups ^& status!_cReset!      restore point, registry backup, current status !_cGood![start here]!_cReset!
echo !_cMuted!!_lIn!!_ruleL:~0,3!!_lOut! ONE-CLICK, INFO AND TOOLS !_lIn!!_ruleL:~0,68!!_lOut!!_cReset!
echo    !_cAccent! 9.!_cReset!  !_cEm!Recommended safe set!_cReset!  one click: the core tweaks of 1-5, no prompts!_cReset!
echo    !_cAccent!10.!_cReset!  !_cEm!Presets!_cReset!               light, moderate, heavy or custom; restore a preset backup!_cReset!
echo    !_cAccent!11.!_cReset!  !_cEm!What was excluded!_cReset!     tweaks left out on purpose, and why!_cReset!
echo    !_cAccent!12.!_cReset!  !_cEm!System tools!_cReset!          PATH editor, file locks, crash and hardware-error report!_cReset!
echo    !_cAccent! 0.!_cReset!  !_cEm!Exit!_cReset!
if defined _PK if not defined _PKWAIT if not exist "!_PKDIR!\ready" set "_PK="
if not defined _PK if defined _ruleBtyped set "_ruleB=!_ruleBtyped!"
echo !_ruleB!

:MainMenu_ask
set "sel="
if defined _AN call :AnimGo
call :Pick
if defined _AN call :AnimStop
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto MainMenu_ask
if "!sel!"=="1" goto MenuCleanup
if "!sel!"=="2" goto Performance
if "!sel!"=="3" goto Privacy
if "!sel!"=="4" goto Power
if "!sel!"=="5" goto MenuNetwork
if "!sel!"=="6" goto MenuApps
if "!sel!"=="7" goto MenuAdvanced
if "!sel!"=="8" goto MenuBackups
if "!sel!"=="9" goto ApplyRecommended
if "!sel!"=="10" goto MenuPresets
if "!sel!"=="11" goto Excluded
if "!sel!"=="12" goto MenuTools
if "!sel!"=="0" goto ExitScript
goto MainMenu

:Pick
set "sel="
if not defined _PK goto _pickPlain
if defined _PKWAIT call :_pickWait
if not exist "!_PKDIR!\ready" goto _pickPlain
<nul set /p "=Choose: "
rem  An Enter default (the call's first word, an answer a row gives) is what Enter alone answers while the helper serves.
if not "%~1"=="" (>"!_PKDIR!\enter" echo %~1) 2>nul
call :_pickPipe 2>nul
if exist "!_PKDIR!\enter" del "!_PKDIR!\enter" 2>nul
if defined sel goto :eof
rem  The helper gave nothing: it is off for the rest of the session. The prompt text is on screen.
set "_PK="
set /p "sel="
goto :eof
:_pickPlain
set /p "sel=Choose: "
goto :eof
:_pickPipe
set /p "sel=" <"\\.\pipe\!_PK!"
goto :eof
:_pickWait
rem  First prompt only (and the 65001 start): wait for the helper's ready, then carry on either way. A failed
rem  file, which the loader's catch writes, ends the wait and turns the helper off for the session. A time
rem  variable set in the environment stands in for cmd's clock, which :_pickSeen reads, and holds it still,
rem  so that the wait ended after 100 passes, before the helper was up: it goes first.
set "_PKWAIT="
if exist "!_PKDIR!\ready" exit /b 0
set "time="
call :_pickSeen
if errorlevel 2 set "_PK="
exit /b 0
:_pickSeen
rem  Exit code 0 when ready appears, 2 when failed does, 1 once the clock says 15 s (the wait ends 15.0 to
rem  16.1 s in, by where the last one-second step falls). The bound is a time: one look took about 20 us on
rem  the old VM and 100 to 110 us on the test laptop, where 60000 of them took 6.0 to 6.7 s at about 16
rem  percent load (26.11.2026; 7.9 to 12 s under heavier load on 18.11). It must stay longer than the
rem  helper's start on a slow PC (2.3 to 2.7 s on the test laptop on 25.11, 2.9 to 4.7 s under load on
rem  18.11): at the next menu without ready the mouse goes off for the session. Looks back to back, one core
rem  busy, for the first 6 s, where the helper comes up, then a look a second (ping, since timeout fails
rem  with redirected input), so a ready or failed after 6 s is seen within about a second. A clock that
rem  cannot be read means no wait, and one that has not moved after 100 passes ends it (a backstop:
rem  :_pickWait removes a time variable, which would hold the clock still). The 30000 passes are a backstop
rem  too: a pass took about 20 ms on the test laptop. Loops in loops with a flag: cmd counts out every pass
rem  a for /l has left after exit /b, so a hit stops the passes that are left itself.
set "_pkh=" & set "_pkt=0" & call :_pickNow
set "_pkt0=!_pkn!"
if "!_pkt0!"=="-1" set "_pkh=1"
for /l %%w in (1,1,300) do if not defined _pkh for /l %%x in (1,1,100) do if not defined _pkh (
    for /l %%y in (1,1,100) do if not defined _pkh if exist "!_PKDIR!\ready" set "_pkh=0"
    if not defined _pkh if exist "!_PKDIR!\failed" set "_pkh=2"
    if not defined _pkh call :_pickNow
    if not defined _pkh set /a "_pkt=(_pkn-_pkt0+8640000)%%8640000"
    if not defined _pkh if %%x==100 if !_pkt!==0 set "_pkh=1"
    if not defined _pkh if !_pkt! GEQ 1500 set "_pkh=1"
    if not defined _pkh if !_pkt! GEQ 600 ping -n 2 127.0.0.1 >nul
)
if not defined _pkh set "_pkh=1"
exit /b !_pkh!
:_pickNow
rem  _pkn: hundredths of a second since midnight, read from cmd's TIME. The digits stand at the same places
rem  whatever the separators (18:26:03.12, 18:26:03,12), a space stands before an hour under 10, and the 1
rem  in front keeps 08 and 09 from reading as octal. -1 when the time does not read as one.
set "_pkn=!time: =0!"
set /a "_pkn=((1!_pkn:~0,2!-100)*60+1!_pkn:~3,2!-100)*6000+(1!_pkn:~6,2!-100)*100+1!_pkn:~9,2!-100" 2>nul || set "_pkn=-1"
goto :eof

:Pause
set "_pzE=!errorlevel!"
set "_pz="
if not defined _PK goto _pausePlain
if not exist "!_PKDIR!\ready" goto _pausePlain
call :_pausePipe 2>nul
if defined _pz exit /b !_pzE!
rem  The helper gave nothing and is off for this session. Wipe its hint, then ask as before.
set "_PK="
<nul set /p "=!_pzW!"
:_pausePlain
pause
exit /b !_pzE!
:_pausePipe
set /p "_pz=" <"\\.\pipe\!_PK!w"
goto :eof

:Ask
rem  Asks the question held in _askQ. The answer lands in the variable named by %1: cleared first,
rem  or set to the default in %2, which Enter alone and end of input keep (as set /p keeps it).
rem  -redo means the helper lost the typed text: a line break, the default again, and the same question.
set "%~1=%~2"
set "_ask="
if not defined _PK goto _askPlain
if not exist "!_PKDIR!\ready" goto _askPlain
<nul set /p "=!_askQ!"
call :_askPipe 2>nul
if defined _ask goto _askGot
rem  The helper gave nothing: it is off for this session. Wipe what it drew after the prompt.
set "_PK="
<nul set /p "=!_askW!"
set /p "%~1="
goto :eof
:_askGot
if "!_ask!"=="-redo" (
    echo.
    goto :Ask
)
if not "!_ask!"=="-nil" set "%~1=!_ask!"
goto :eof
:_askPlain
set /p "%~1=!_askQ!"
goto :eof
:_askPipe
set /p "_ask=" <"\\.\pipe\!_PK!y"
goto :eof

:Header
rem  Display words never replace the raw probe values used by actions and the log.
set "_osWord=Windows 10"
if "!IS_WIN11!"=="1" set "_osWord=Windows 11"
set "_cpuWord=unknown"
if /i "!CPU!"=="intel" set "_cpuWord=Intel"
if /i "!CPU!"=="amd" set "_cpuWord=AMD"
if /i "!CPU!"=="other" set "_cpuWord=other"
call :UiGpuWord
set "_machineWord=Machine type unknown"
if /i "!MACHINE!"=="desktop" set "_machineWord=Desktop"
if /i "!MACHINE!"=="laptop" set "_machineWord=Laptop"
set "_uvhdr=none found"
if defined UVTOOL set "_uvhdr=!UVTOOL!"
set "_badge=!_cWarn!Limited mode, not elevated: system-wide changes will fail"
if "!_ELEV!"=="1" set "_badge=!_cGood!Running as Administrator"
echo   !_cEm!!_osWord!!_cReset!, !_cMuted!build !_cEm!!WIN_BUILD!!_cReset!   !_cMuted!CPU !_cEm!!_cpuWord!!_cReset!   !_cMuted!GPU !_cEm!!_gpuWord!!_cReset!   !_cMuted!Disk !_cEm!!SYSDISK!!_cReset!   !_cMuted!Refresh !_cEm!!REFRESH!!_cReset!
echo   !_badge!!_cReset!   !_machineWord!   Undervolt tool: !_uvhdr!!_cReset!
goto :eof

:UiGpuWord
set "_gpuWord=unknown"
if /i "!GPU!"=="nvidia" set "_gpuWord=NVIDIA"
if /i "!GPU!"=="amd" set "_gpuWord=AMD"
if /i "!GPU!"=="nvidia+amd" set "_gpuWord=NVIDIA + AMD"
goto :eof

:UiInit
rem  Called once, only after the VM question and the console-size probe.
set "_VTCAP="
if not defined WIN_BUILD goto _uiPlain
if !WIN_BUILD! LSS 17763 goto _uiPlain
set "_uiLegacy="
for /f "tokens=3" %%v in ('reg query "HKCU\Console" /v ForceV2 2^>nul ^| findstr /i /c:"ForceV2"') do if /i "%%v"=="0x0" set "_uiLegacy=1"
if defined _NOMODE if defined WT_SESSION set "_uiLegacy="
if defined _uiLegacy goto _uiPlain
set "_uiesc="
for /f %%e in ('echo prompt $E^| cmd') do set "_uiesc=%%e"
if not defined _uiesc goto _uiPlain
set "_VTCAP=1"
if defined NO_COLOR goto _uiPlain
if defined SINCRIPT_NOCOLOR goto _uiPlain
set "_VT=1"
set "_cAccent=!_uiesc![0;95m"
set "_cEm=!_uiesc![0;1m"
set "_cMuted=!_uiesc![0;90m"
set "_cWarn=!_uiesc![0;33m"
set "_cGood=!_uiesc![0;32m"
set "_cReset=!_uiesc![0m"
set "_lIn=!_uiesc!(0"
set "_lOut=!_uiesc!(B"
set "_ruleH=qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq"
set "_ruleL=!_ruleH!"
set "_ruleB=!_cAccent!!_lIn!!_ruleH:~0,64!!_lOut!!_cMuted! Type a number and press Enter !_cAccent!!_lIn!!_ruleH:~0,3!!_lOut!!_cReset!"
rem  The accent is the console's own bright magenta (palette slot 13; #B4009E in Windows' default
rem  colours). Round 1 lifted the slot to a lighter #D060D0 for this window, for contrast; the user
rem  preferred the console's own colour (2026-11-15), so the palette is left alone.
<nul set /p "=!_cReset!"
exit /b 0

:_uiPlain
color 0D
exit /b 0

:PickInit
rem  Starts the click-picker helper once per interactive session. Off when SINCRIPT_NOMOUSE is set,
rem  the console cannot do VT, stdin is redirected, no powershell.exe is on PATH, or the session folder
rem  cannot be created.
set "_PK=" & set "_PKDIR=" & set "_PKWAIT="
set "_ruleB=!_cAccent!!_lIn!!_ruleH:~0,64!!_lOut!!_cMuted! Type a number and press Enter !_cAccent!!_lIn!!_ruleH:~0,3!!_lOut!!_cReset!"
if defined SINCRIPT_NOMOUSE goto :eof
if not defined _VTCAP goto :eof
rem  timeout fails at once when input is redirected, and the helper then stays off; it costs 0.15 s here.
rem  Every session that gets here runs it, hopped or not. It also empties the console's input, on purpose:
rem  keys typed before the first menu appears are dropped (Mari, 2026-11-26), as an Esc typed before a
rem  question appears is ignored (Mari, 2026-11-18). Keys typed after this line, while the menu is drawn,
rem  are kept.
timeout /t 0 /nobreak >nul 2>&1 || goto :eof
rem  With no powershell.exe on PATH (the lookup :QeHop makes) the helper stays off for the session, before
rem  anything is made or started: cmd's start of a program it cannot find shows Windows' own message box
rem  and waits on it, and the first prompt would then wait out its bound.
for %%x in (powershell.exe) do if "%%~$PATH:x"=="" goto :eof
:_pkDraw
set "_PKDIR=!TEMP!\pt_pick_!RANDOM!!RANDOM!"
if exist "!_PKDIR!" goto _pkDraw
md "!_PKDIR!" >nul 2>&1 || set "_PKDIR="
if not exist "!_PKDIR!\" set "_PKDIR="
if not defined _PKDIR goto :eof
set "_PK=pt_pick_!RANDOM!!RANDOM!"
set "_PKWAIT=1"
set "_ruleBtyped=!_ruleB!"
set "_ruleB=!_cAccent!!_lIn!!_ruleH:~0,42!!_lOut!!_cMuted! Click an option, or type its number and press Enter !_cAccent!!_lIn!!_ruleH:~0,3!!_lOut!!_cReset!"
set "_pzW=!_uiesc![2K!_uiesc![1G"
set "_askW=!_uiesc![0J"
set "_pkcp="
for /f "tokens=2 delims=:" %%p in ('chcp') do set "_pkcp=%%p"
if defined _pkcp set "_pkcp=!_pkcp: =!"
if defined _pkcp set "_pkcp=!_pkcp:.=!"
if not "!_pkcp!"=="65001" set "_pkcp="
if defined _pkcp chcp 437 >nul
set "_pkmp=!PSModulePath!"
set "PSModulePath="
set "PT_PK_SOURCE=!_SELFPATH!"
set "PT_PK_PREFIX=::PK~"
set "PT_PK_DIR=!_PKDIR!"
set "PT_PK_PIPE=!_PK!"
rem  F at a press-any-key screen saves that screen as a Screen_*.txt file in the backup folder.
set "PT_PK_SAVE=!BACKUP_DIR!"
rem  A start that fails before the helper serves (the read, the compile, the type) writes failed into the
rem  session folder from the catch, so the first prompt stops waiting for it. Under Constrained Language
rem  Mode (an App Control or AppLocker policy) the read fails and [IO.File] cannot be called either, so the
rem  catch falls back to Set-Content, a cmdlet that mode allows.
start "" /b powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "try{$ErrorActionPreference='Stop';$s=[IO.File]::ReadAllLines($env:PT_PK_SOURCE);$p=$env:PT_PK_PREFIX;if($p){$s=@($s|Where-Object {$_.StartsWith($p)}|ForEach-Object {$_.Substring($p.Length)})};if([Text.Encoding]::Default.GetString([Text.Encoding]::Default.GetBytes([IO.Path]::GetTempPath())) -ne [IO.Path]::GetTempPath()){$env:TMP=$env:SystemRoot+'\Temp';$env:TEMP=$env:TMP};Add-Type -TypeDefinition ($s -join [Environment]::NewLine);[PtPick]::Serve()}catch{try{[IO.File]::WriteAllText($env:PT_PK_DIR+'\failed','')}catch{try{Set-Content -LiteralPath ($env:PT_PK_DIR+'\failed') -Value ''}catch{}}}" <nul >nul 2>&1
set "PT_PK_SOURCE="
set "PT_PK_PREFIX="
set "PT_PK_DIR="
set "PT_PK_PIPE="
set "PT_PK_SAVE="
set "PSModulePath=!_pkmp!"
set "_pkmp="
if defined _pkcp call :_pickCpBack
goto :eof

:_pickCpBack
call :_pickWait
chcp 65001 >nul <nul
set "_pkcp="
goto :eof

:PickQuit
if exist "!_PKDIR!\" type nul >"!_PKDIR!\quit"
call :_pickGone
if not exist "!_PKDIR!\ready" rd /s /q "!_PKDIR!" >nul 2>&1
set "_PK=" & set "_PKDIR=" & set "_PKWAIT="
goto :eof

:_pickGone
rem  The helper looks for quit every 75 ms and takes ready away last (13 to 101 ms after quit on the test
rem  laptop). The bound is a count, 60000 looks: about a second on the old VM, 6.2 to 6.6 s on the test
rem  laptop (26.11.2026). Loops in loops with a flag, as in :_pickSeen, so the hit ends the counting.
set "_pkh="
for /l %%x in (1,1,600) do if not defined _pkh for /l %%y in (1,1,100) do if not defined _pkh if not exist "!_PKDIR!\ready" set "_pkh=0"
if defined _pkh exit /b 0
exit /b 1
rem =====================================================================================
rem  LOGO ANIMATION - rain behind the logo while the main menu or a category menu waits
rem =====================================================================================
rem  Kept beside the main menu: a call scans the file forward from the caller, and each prompt
rem  makes two. From a category menu the scan wraps round the file, about 15 ms a call.
rem  Nothing here prints, reads input or moves the cursor.
:AnimInit
rem  Sets _AN, this session's animation folder, or leaves it undefined: animation off. Off when
rem  SINCRIPT_NOANIM is set, the PC has one logical processor, no powershell.exe is on PATH, or the folder
rem  cannot be made.
set "_AN="
if defined SINCRIPT_NOANIM goto :eof
set /a "_ancpu=NUMBER_OF_PROCESSORS+0" 2>nul
if !_ancpu! LSS 2 goto :eof
rem  :AnimGo starts the animator with start at the first menu, and cmd's start of a program it cannot find
rem  shows Windows' own message box and waits on it: with no powershell.exe on PATH (the lookup :QeHop
rem  makes) the animation stays off.
for %%x in (powershell.exe) do if "%%~$PATH:x"=="" goto :eof
rem  A window closed with X, or a batch stopped with Ctrl+C in a prompt kept open, leaves its folder:
rem  remove those dated before today (forfiles /d compares dates, not hours). A window still open from
rem  then can lose its files too; its next prompt makes them again. From inside the folder: /p "R:\"
rem  ends in an escaped quote and fails; with no TEMP at all, pushd would stay in this folder.
if defined TEMP pushd "!TEMP!" 2>nul && (forfiles /m pt_anim_* /d -1 /c "cmd /c if @isdir==TRUE rd /s /q @path" >nul 2>&1 & forfiles /m pt_pick_* /d -1 /c "cmd /c if @isdir==TRUE rd /s /q @path" >nul 2>&1 & popd)
rem  A folder no other window uses: drawn until free, and only this window's own md counts.
:_anDraw
set "_AN=!TEMP!\pt_anim_!RANDOM!!RANDOM!"
if exist "!_AN!" goto _anDraw
md "!_AN!" >nul 2>&1 || set "_AN="
if not exist "!_AN!\" set "_AN="
set "_AG=0"
if not defined _AN goto :eof
rem  The rain is the console's bright cyan, set to #00FFFF here for this window (OSC 4, slot 14);
rem  sincript draws nothing else in cyan. _anrst puts the window's own colour back at the end in
rem  two steps: the default from HKCU\Console (Campbell's #61D6D6 when that holds none) for the
rem  classic console, then OSC 104 for Windows Terminal, which resets to its scheme; the classic
rem  console ignores OSC 104. Not chosen by WT_SESSION: a window started from a Terminal tab
rem  inherits it.
set "_anesc=" & set "_anrst="
for /f %%e in ('echo prompt $E^| cmd') do set "_anesc=%%e"
if not defined _anesc goto :eof
set "_anct=0xd6d661"
for /f "tokens=3" %%v in ('reg query "HKCU\Console" /v ColorTable11 2^>nul ^| findstr /i /c:"ColorTable11"') do set "_anct=%%v"
set "_anhx=0123456789abcdef"
set "_anrgb="
for %%s in (0 8 16) do (
    set /a "_anv=(_anct >> %%s) & 255, _anh=_anv >> 4, _anl=_anv & 15"
    for /f "tokens=1,2" %%h in ("!_anh! !_anl!") do set "_anrgb=!_anrgb!/!_anhx:~%%h,1!!_anhx:~%%i,1!"
)
set "_anrst=!_anesc!]4;14;rgb:!_anrgb:~1!!_anesc!\!_anesc!]104;14!_anesc!\"
<nul set /p "=!_anesc!]4;14;rgb:00/ff/ff!_anesc!\"
goto :eof

:AnimGo
rem  Before a menu prompt: round _AG goes into go, and the animator starts unless it is
rem  alive or starting - once per session, again only after it ended itself for lack of prompts.
rem  A start that never comes up, or ends on an error, leaves starting behind: one try per session.
rem  The animator is one quiet low-priority PowerShell sharing this console. It finds the logo
rem  on screen from :Logo's own echo lines and writes rain into the cells around it with
rem  RawUI.SetBufferContents: no cursor move, no input read, no console mode change. It draws
rem  only between go and the matching sN, holds still after 3 minutes of one prompt, ends after
rem  5 minutes without one or as soon as this cmd is gone, and does nothing in a remote session.
if not exist "!_AN!\" md "!_AN!" >nul 2>&1
if not exist "!_AN!\" set "_AN=" & goto :eof
set /a _AG+=1
>"!_AN!\go" echo !_AG!
if exist "!_AN!\alive" goto :eof
if exist "!_AN!\starting" goto :eof
type nul >"!_AN!\starting"
rem  PowerShell started while the console is at 65001 (the "Use Unicode UTF-8" option) switches a
rem  classic console to a raster font: start it at 437, and go back once it is up.
set "_ancp="
for /f "tokens=2 delims=:" %%p in ('chcp') do set "_ancp=%%p"
if defined _ancp set "_ancp=!_ancp: =!"
if defined _ancp set "_ancp=!_ancp:.=!"
if not "!_ancp!"=="65001" set "_ancp="
if defined _ancp chcp 437 >nul
set "PT_AN_DIR=!_AN!"
set "PT_AN_GEN=!_AG!"
start "" /b /low powershell -NoProfile -NonInteractive -Command "$d=$env:PT_AN_DIR;if (-not $d){exit};$g0=0;[void][int]::TryParse($env:PT_AN_GEN,[ref]$g0);try{[IO.File]::WriteAllText($d+'\u'+$g0,'')}catch{};function AnHold($p){return New-Object IO.FileStream($p,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::ReadWrite,1,[IO.FileOptions]::DeleteOnClose)};try{$alive=AnHold ($d+'\alive')}catch{exit};$fgo=$d+'\go';$fq=$d+'\quit';$pp=$null;$fw=$null;try{$fw=New-Object IO.FileSystemWatcher $d;$fw.EnableRaisingEvents=$true}catch{$fw=$null};function AnWait($ms){if ($null -ne $fw){[void]$fw.WaitForChanged([IO.WatcherChangeTypes]::All,[int]$ms)}else{[Threading.Thread]::Sleep([int]$ms)}};function AnGone{return [IO.File]::Exists($fq) -or (($null -ne $pp) -and $pp.HasExited)};function AnLim{if ($global:moved -and -not [IO.File]::Exists($d+'\s'+$last)){return 20};return 300};$buf=New-Object byte[] 16;function AnRead{if (-not [IO.File]::Exists($fgo)){return -1};$v=-1;try{$s=[IO.File]::Open($fgo,'Open','Read','ReadWrite, Delete');try{$n=$s.Read($buf,0,16)}finally{$s.Dispose()};$t=0;if ([int]::TryParse([Text.Encoding]::ASCII.GetString($buf,0,$n).Trim(),[ref]$t)){$v=$t}}catch{};return $v};$CC=@{};function AnCell([char]$ch,[ConsoleColor]$fg,[ConsoleColor]$bg){$k=([int]$ch -shl 8) -bor ([int]$fg -shl 4) -bor [int]$bg;$c=$CC[$k];if ($null -eq $c){$c=New-Object Management.Automation.Host.BufferCell($ch,$fg,$bg,'Complete');$CC[$k]=$c};return $c};function AnSame{$nw=$ui.GetBufferContents($rect);for ($i=0;$i -lt $ay.Count;$i++){if ($nw[$ay[$i],$ax[$i]].Character -ne $lw[$ay[$i],$ax[$i]].Character){return $false}};return $true};function AnShift{if ([Object]::ReferenceEquals($lw,$base)){return};$q=$rect;$q.Top--;$q.Bottom--;if ($q.Top -lt 0){return};$nw=$ui.GetBufferContents($q);for ($i=0;$i -lt $ay.Count;$i++){if ($nw[$ay[$i],$ax[$i]].Character -ne $lw[$ay[$i],$ax[$i]].Character){return}};$o=$org;$o.Y--;$ui.SetBufferContents($o,$base)};function AnRun($g){try{$run=AnHold ($d+'\r'+$g)}catch{return};try{$sg=$d+'\s'+$g;if ([IO.File]::Exists($sg) -or (AnGone)){return};$cy=$ui.CursorPosition.Y;$global:moved=$false;$W=$ui.BufferSize.Width;$H=$ui.WindowSize.Height;$top=$ui.WindowPosition.Y;$all=$ui.GetBufferContents((New-Object Management.Automation.Host.Rectangle(0,$top,($W - 1),($top+$H - 1))));$n=$T.Count;$r=-1;for ($y=0;$y -le $H - $n;$y++){if ($all[$y,$k0].Character -ne $c0){continue};$ok=$true;for ($i=0;$ok -and ($i -lt $n);$i++){$s=$T[$i];if ($s.Length -gt $W){$ok=$false;break};for ($x=0;$x -lt $s.Length;$x++){$ch=$all[($y+$i),$x].Character;if ($s[$x] -ne $sp){if ($ch -ne $s[$x]){$ok=$false;break}}elseif (($ch -ne $sp) -and ($FXC.IndexOf($ch) -lt 0)){$ok=$false;break}}};if ($ok){$r=$y}};if ($r -lt 0){return};$x0=[Math]::Max(0,$lc - 2);$x1=[Math]::Min([Math]::Min($W - 1,$rc+2),$x0+250);$y0=[Math]::Max(0,$r - 1);$y1=[Math]::Min($H - 1,$r+$n - 1+1);$bw=$x1 - $x0+1;$bh=$y1 - $y0+1;if (($top+$y0 -lt 1) -and ($ui.CursorPosition.Y -ge $top+$H - 1)){return};$rect=New-Object Management.Automation.Host.Rectangle($x0,($top+$y0),$x1,($top+$y1));$org=New-Object Management.Automation.Host.Coordinates($x0,($top+$y0));$base=$ui.GetBufferContents($rect);$isL=New-Object 'bool[,]' $bh,$bw;$ay=New-Object Collections.Generic.List[int];$ax=New-Object Collections.Generic.List[int];for ($by=0;$by -lt $bh;$by++){$ty=$y0+$by - $r;$la=-1;$cnt=@{};$q=$null;if ($x0 -gt 0){$q=$all[($y0+$by),($x0 - 1)]};for ($bx=0;$bx -lt $bw;$bx++){$tc=$sp;if (($ty -ge 0) -and ($ty -lt $n) -and ($x0+$bx -lt $T[$ty].Length)){$tc=$T[$ty][$x0+$bx]};$c=$base[$by,$bx];if ($tc -ne $sp){$isL[$by,$bx]=$true;$cnt[[int]$c.ForegroundColor]+=1;if ($la -lt 0){$ay.Add($by);$ax.Add($bx)};$la=$bx}elseif ($c.Character -ne $sp){if ($FXC.IndexOf($c.Character) -lt 0){return};if ($null -ne $q){$c=$q};$base[$by,$bx]=AnCell $sp $c.ForegroundColor $c.BackgroundColor}};if ($la -ge 0){$ay.Add($by);$ax.Add($la);$mf=-1;$mv=0;foreach ($e in $cnt.GetEnumerator()){if ($e.Value -gt $mv){$mv=$e.Value;$mf=$e.Key}};for ($bx=0;$bx -lt $bw;$bx++){$c=$base[$by,$bx];if ($isL[$by,$bx] -and ([int]$c.ForegroundColor -ne $mf)){$base[$by,$bx]=AnCell $c.Character $mf $c.BackgroundColor}}}};$bg=$base[0,0].BackgroundColor;$lw=$base;$rnd=New-Object Random;$sw=[Diagnostics.Stopwatch]::StartNew();$live=$true;$rc3=@((AnCell '|' 'Cyan' $bg),(AnCell ':' 'Cyan' $bg),(AnCell '.' 'Cyan' $bg));$rsp=@((AnCell '.' 'Cyan' $bg),(AnCell '_' 'Cyan' $bg));$fl=New-Object 'Management.Automation.Host.BufferCell[,]' $bh,$bw;for ($by=0;$by -lt $bh;$by++){for ($bx=0;$bx -lt $bw;$bx++){if ($isL[$by,$bx]){$c=$base[$by,$bx];$fl[$by,$bx]=AnCell $c.Character 'White' $c.BackgroundColor}}};$mx=10;$sx=New-Object int[] $mx;$sy=New-Object double[] $mx;$sv=New-Object double[] $mx;$ss=New-Object int[] $mx;$yb=$bh - 1;while ($true){if ([IO.File]::Exists($sg) -or (AnGone) -or ($sw.Elapsed.TotalSeconds -gt 180)){break};if ($ui.CursorPosition.Y -ne $cy){$global:moved=$true;break};if (-not (AnSame)){$live=$false;$global:moved=$true;break};$wk=$base.Clone();if ($rnd.Next(76) -lt $bw){for ($i=0;$i -lt $mx;$i++){if ($ss[$i] -eq 0){$ss[$i]=1;$sx[$i]=$rnd.Next($bw);$sy[$i]=-1;$sv[$i]=0.5+0.5 * $rnd.Next(2);break}}};for ($i=0;$i -lt $mx;$i++){$st=$ss[$i];if ($st -eq 0){continue};$xx=$sx[$i];if ($st -eq 1){$sy[$i]+=$sv[$i];$hy=[int][Math]::Floor($sy[$i]);if ($hy -ge $yb){$ss[$i]=3;continue};for ($k=0;$k -lt 3;$k++){$yy=$hy - $k;if ($yy -lt 0){break};if ($isL[$yy,$xx]){if ($k -eq 0){$wk[$yy,$xx]=$fl[$yy,$xx]}}else{$wk[$yy,$xx]=$rc3[$k]}}}else{if (-not $isL[$yb,$xx]){$wk[$yb,$xx]=$rsp[$st - 2]};$ss[$i]=$st - 1;if ($st -eq 2){$ss[$i]=0}}};if ([IO.File]::Exists($sg)){break};$ui.SetBufferContents($org,$wk);$lw=$wk;AnWait 100};if ($live -and (AnSame)){$ui.SetBufferContents($org,$base)}else{AnShift}}catch{}finally{$run.Dispose()}};$last=$g0 - 1;$why='error';try{$gs=[Microsoft.Win32.Registry]::GetValue('HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Terminal Server','GlassSessionId',$null);if (($null -ne $gs) -and ([int]$gs -ne [Diagnostics.Process]::GetCurrentProcess().SessionId)){exit};try{$pp=[Diagnostics.Process]::GetProcessById(([wmi]('Win32_Process.Handle='+[char]39+$PID+[char]39)).ParentProcessId);[void]$pp.HasExited}catch{$pp=$null};$ui=$Host.UI.RawUI;$src=[IO.File]::ReadAllLines($env:_SELFPATH,[Text.Encoding]::UTF8);$k=[Array]::IndexOf($src,':Logo')+1;$T=New-Object Collections.Generic.List[string];$pc=[string][char]37;while (($k -gt 0) -and ($k -lt $src.Length) -and -not ($src[$k].StartsWith('goto ') -or $src[$k].StartsWith('exit '))){if ($src[$k].StartsWith('echo ')){$T.Add(($src[$k].Substring(5) -replace ('['+$pc+'][a-z0-9]+['+$pc+']'),''))};$k++};if ($T.Count -lt 1){exit};$sp=[char]32;$lc=9999;$rc=0;foreach ($s in $T){$f=$s.Length - $s.TrimStart().Length;if ($f -lt $lc){$lc=$f};if ($s.Length - 1 -gt $rc){$rc=$s.Length - 1}};$k0=$T[0].Length - $T[0].TrimStart().Length;if ($k0 -ge $T[0].Length){exit};$c0=$T[0][$k0];$nz=[string][char]0x2593+[char]0x2592+[char]0x2591;$FXC='|:._'+$nz;try{[IO.File]::Delete($d+'\starting')}catch{};$idle=[Diagnostics.Stopwatch]::StartNew();while (-not (AnGone)){$g=AnRead;if ($g -gt $last){$last=$g;AnRun $g;$idle.Restart()}elseif ($idle.Elapsed.TotalSeconds -gt (AnLim)){$why='idle';break};AnWait 1000};if (($why -ne 'idle') -and ($null -ne $pp) -and $pp.HasExited){$why='gone'}}catch{}finally{$quit=[IO.File]::Exists($fq) -or ($why -eq 'gone');if (($why -eq 'error') -and -not $quit){try{[IO.File]::WriteAllText($d+'\starting','')}catch{}};if ($null -ne $fw){try{$fw.Dispose()}catch{}};$alive.Dispose();if (($why -eq 'idle') -and ((AnLim) -lt 300) -and ((AnRead) -le $last)){$quit=$true};if ($quit){$hi=[Math]::Max($last,(AnRead));foreach ($f in 'go','starting','quit'){try{[IO.File]::Delete($d+'\'+$f)}catch{}};for ($i=1;$i -le $hi;$i++){foreach ($f in 's','u'){try{[IO.File]::Delete($d+'\'+$f+$i)}catch{}}};try{[IO.Directory]::Delete($d)}catch{}}}" <nul >nul 2>&1
set "PT_AN_DIR="
set "PT_AN_GEN="
if defined _ancp call :_animCpBack
goto :eof

:AnimStop
rem  Right after the prompt, before anything prints: sN asks the animator to put the logo back
rem  and let go; rN exists while it may still draw. It answers within milliseconds; the wait
rem  gives up after about a third of a second.
if exist "!_AN!\" type nul >"!_AN!\s!_AG!"
call :_animWait r!_AG!
goto :eof

:_animWait
rem  Returns once the named file is gone from the animation folder, or after 3000 looks.
for /l %%i in (1,1,3000) do if not exist "!_AN!\%~1" exit /b 0
exit /b 1

:_animCpBack
rem  Back to 65001 once the animator made u<round>, its first statement: a switch before that still
rem  flips the font. Looks for about 0.3 s, then waits up to 4 s more in 1 s steps.
set "_anu=!_AN!\u!_AG!"
call :_animSeen
if errorlevel 1 for /l %%n in (1,1,4) do if not exist "!_anu!" ping -n 2 127.0.0.1 >nul
chcp 65001 >nul <nul
set "_anu=" & set "_ancp="
goto :eof

:_animSeen
rem  Returns 0 once _anu exists, 1 after 3000 looks.
for /l %%i in (1,1,3000) do if exist "!_anu!" exit /b 0
exit /b 1

:AnimQuit
rem  On exit: the window's own cyan comes back, and quit ends the animator, which removes the folder
rem  on its way out. The batch removes it only once it has claimed the name alive as a folder: an
rem  animator still starting then cannot take it and ends at once, and one that holds alive keeps
rem  its quit.
if defined _anrst <nul set /p "=!_anrst!"
if exist "!_AN!\" type nul >"!_AN!\quit"
call :_animWait alive
md "!_AN!\alive" 2>nul && rd /s /q "!_AN!" >nul 2>&1
set "_AN="
goto :eof

:ExitScript
if defined _AN call :AnimQuit
if defined _PKDIR call :PickQuit
rem  Back to the console's own colours, for a window that stays open after the script.
if not defined _VT color
cls
call :Logo
rem  Why a run ended on closed input, printed after the cls that would have wiped it.
if defined _NOINEXIT (
    echo [ERROR] No input after !_NOIN! empty reads - stdin looks empty or closed.
    echo         sincript is an interactive menu: run it from a console window, or
    echo         double-click it. It cannot be driven from a pipe or a redirected file.
    echo.
)
rem  Only name files that exist.
if exist "!LOGFILE!" (echo   Log saved to: !LOGFILE!) else (echo   No log file could be written this session.)
if exist "!BACKUP_DIR!\" (echo   Backups in:   !BACKUP_DIR!) else (echo   No backup folder could be created.)
rem  Remove a refresh-rate answer and its marker files still left in TEMP.
if defined _hzres del "!_hzres!" "!_hzres!.run" "!_hzres!.tmp" >nul 2>&1
if defined _hzold del "!_hzold!" "!_hzold!.run" "!_hzold!.tmp" >nul 2>&1
echo.
echo   Bye.
rem  Silence stderr too: timeout refuses redirected input and prints an error there.
timeout /t 2 >nul 2>&1
exit /b
rem =====================================================================================
rem  SUBMENU: Cleanup & repair
rem =====================================================================================
:MenuCleanup
cls
call :Logo
echo !_cAccent!!_lIn!!_ruleH:~0,3!!_lOut! !_cEm!CLEANUP ^& REPAIR !_cAccent!!_lIn!!_ruleH:~0,77!!_lOut!!_cReset!
call :Tip cleanup
echo    !_cAccent! 1.!_cReset!  !_cEm!Clean temp / logs / caches!_cReset!  + optional: shaders, Recycle Bin, Event Viewer, Disk Cleanup!_cReset!
echo    !_cAccent! 2.!_cReset!  !_cEm!DISM + SFC system integrity!_cReset!
echo    !_cAccent! 3.!_cReset!  !_cEm!Reset Windows Update components!_cReset!
echo    !_cAccent! 4.!_cReset!  !_cEm!Re-register Microsoft Store / apps!_cReset!
echo    !_cAccent! 5.!_cReset!  !_cEm!Compact WinSxS!_cReset!              free disk space!_cReset!
echo    !_cAccent! 6.!_cReset!  !_cEm!Remove Windows.old!_cReset!          the previous Windows; ends the way back to it!_cReset!
echo    !_cAccent! 7.!_cReset!  !_cEm!Reserved Storage on / off!_cReset!   space Windows keeps for updates!_cReset!
echo    !_cAccent! 8.!_cReset!  !_cEm!Undo CompactOS!_cReset!              decompress the system binaries!_cReset!
echo    !_cAccent! 0.!_cReset!  !_cEm!Back!_cReset!
if defined _PK if not defined _PKWAIT if not exist "!_PKDIR!\ready" set "_PK="
if not defined _PK if defined _ruleBtyped set "_ruleB=!_ruleBtyped!"
echo !_ruleB!

:MenuCleanup_ask
set "sel="
if defined _AN call :AnimGo
call :Pick
if defined _AN call :AnimStop
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto MenuCleanup_ask
if "!sel!"=="1" goto Cleanup
if "!sel!"=="2" goto SfcDism
if "!sel!"=="3" goto WUReset
if "!sel!"=="4" goto StoreRepair
if "!sel!"=="5" goto CompactWinSxS
if "!sel!"=="6" goto WinOldRemove
if "!sel!"=="7" goto ReservedStorage
if "!sel!"=="8" goto CompactOSUndo
if "!sel!"=="0" goto MainMenu
goto MenuCleanup
rem =====================================================================================
rem  SUBMENU: Network & DNS
rem =====================================================================================
:MenuNetwork
cls
call :Logo
echo !_cAccent!!_lIn!!_ruleH:~0,3!!_lOut! !_cEm!NETWORK ^& DNS !_cAccent!!_lIn!!_ruleH:~0,80!!_lOut!!_cReset!
call :Tip network
echo    !_cAccent! 1.!_cReset!  !_cEm!Apply TCP tweaks!_cReset!        autotuning/heuristics/RSS/RSC, optional low-latency!_cReset!
echo    !_cAccent! 2.!_cReset!  !_cEm!Set DNS!_cReset!                 Cloudflare / Google / Quad9 / automatic!_cReset!
echo    !_cAccent! 3.!_cReset!  !_cEm!Reset network stack!_cReset!     winsock / ip / dns!_cReset!
echo    !_cAccent! 4.!_cReset!  !_cEm!Flush DNS cache!_cReset!         just the resolver cache - no stack changes!_cReset!
echo    !_cAccent! 5.!_cReset!  !_cEm!NetBIOS + LLMNR off/on!_cReset!  old LAN name lookups that others can answer!_cReset!
echo    !_cAccent! 0.!_cReset!  !_cEm!Back!_cReset!
if defined _PK if not defined _PKWAIT if not exist "!_PKDIR!\ready" set "_PK="
if not defined _PK if defined _ruleBtyped set "_ruleB=!_ruleBtyped!"
echo !_ruleB!

:MenuNetwork_ask
set "sel="
if defined _AN call :AnimGo
call :Pick
if defined _AN call :AnimStop
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto MenuNetwork_ask
if "!sel!"=="1" goto NetworkApply
if "!sel!"=="2" goto MenuDns
if "!sel!"=="3" goto NetReset
if "!sel!"=="4" goto FlushDns
if "!sel!"=="5" goto NetLegacyNames
if "!sel!"=="0" goto MainMenu
goto MenuNetwork

:MenuDns
cls
call :Logo
echo !_cAccent!!_lIn!!_ruleH:~0,3!!_lOut! !_cEm!SET DNS !_cAccent!!_lIn!!_ruleH:~0,86!!_lOut!!_cReset!
echo  Changes every PHYSICAL adapter, connected or not - VPN and other virtual adapters are
echo  left alone - and flushes the DNS cache. Options 1-3 set IPv4 + IPv6; option 5 IPv4 only.
echo  Undo is option 4, and it goes back to automatic ^(DHCP^): a server you typed in yourself -
echo  your router, a Pi-hole - is NOT saved by sincript. Write it down from the list below first.
call :ShowCurrentDns
echo    !_cAccent! 1.!_cReset!  !_cEm!Cloudflare!_cReset!     1.1.1.1 / 1.0.0.1!_cReset!
echo    !_cAccent! 2.!_cReset!  !_cEm!Google!_cReset!         8.8.8.8 / 8.8.4.4!_cReset!
echo    !_cAccent! 3.!_cReset!  !_cEm!Quad9!_cReset!          9.9.9.9 / 149.112.112.112   blocks known-malicious domains!_cReset!
echo    !_cAccent! 4.!_cReset!  !_cEm!Revert to automatic (DHCP)!_cReset!
echo    !_cAccent! 5.!_cReset!  !_cEm!Custom server!_cReset!  enter your own resolver!_cReset!
echo    !_cAccent! 0.!_cReset!  !_cEm!Back!_cReset!
if defined _PK if not defined _PKWAIT if not exist "!_PKDIR!\ready" set "_PK="
if not defined _PK if defined _ruleBtyped set "_ruleB=!_ruleBtyped!"
echo !_ruleB!

:MenuDns_ask
set "sel="
if defined _AN call :AnimGo
call :Pick
if defined _AN call :AnimStop
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto MenuDns_ask
if "!sel!"=="1" goto DnsCloudflare
if "!sel!"=="2" goto DnsGoogle
if "!sel!"=="3" goto DnsQuad9
if "!sel!"=="4" goto DnsAuto
if "!sel!"=="5" goto DnsCustom
if "!sel!"=="0" goto MenuNetwork
goto MenuDns
rem =====================================================================================
rem  SUBMENU: Apps & files
rem =====================================================================================
:MenuApps
cls
call :Logo
echo !_cAccent!!_lIn!!_ruleH:~0,3!!_lOut! !_cEm!APPS ^& FILES !_cAccent!!_lIn!!_ruleH:~0,81!!_lOut!!_cReset!
call :Tip apps
echo    !_cAccent! 1.!_cReset!  !_cEm!Install OpenAsar into Discord!_cReset!
echo    !_cAccent! 2.!_cReset!  !_cEm!Place Unity boot.config into a game folder!_cReset!
echo    !_cAccent! 3.!_cReset!  !_cEm!Apply custom hosts file!_cReset!  ad/telemetry blocklist!_cReset!
echo    !_cAccent! 4.!_cReset!  !_cEm!Restore / reset hosts!_cReset!
echo    !_cAccent! 5.!_cReset!  !_cEm!Steam!_cReset!                    SteamLight launcher, client settings, web-view switches!_cReset!
echo    !_cAccent! 6.!_cReset!  !_cEm!Apply timer resolution!_cReset!   SetTimerResolution autostart!_cReset!
echo    !_cAccent! 7.!_cReset!  !_cEm!Remove timer resolution!_cReset!
echo    !_cAccent! 8.!_cReset!  !_cEm!Remove built-in apps (debloat)!_cReset!
echo    !_cAccent! 9.!_cReset!  !_cEm!Manage startup programs!_cReset!  enable / disable, reversible!_cReset!
echo    !_cAccent!10.!_cReset!  !_cEm!Shortcut arrows!_cReset!          hide or show the arrow on shortcut icons!_cReset!
echo    !_cAccent! 0.!_cReset!  !_cEm!Back!_cReset!
if defined _PK if not defined _PKWAIT if not exist "!_PKDIR!\ready" set "_PK="
if not defined _PK if defined _ruleBtyped set "_ruleB=!_ruleBtyped!"
echo !_ruleB!

:MenuApps_ask
set "sel="
if defined _AN call :AnimGo
call :Pick
if defined _AN call :AnimStop
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto MenuApps_ask
if "!sel!"=="1" goto OpenAsar
if "!sel!"=="2" goto UnityBoot
if "!sel!"=="3" goto ApplyHosts
if "!sel!"=="4" goto RestoreHosts
if "!sel!"=="5" goto MenuSteam
if "!sel!"=="6" goto TimerResApply
if "!sel!"=="7" goto TimerResRemove
if "!sel!"=="8" goto Debloat
if "!sel!"=="9" set "_suload=" & goto StartupMgr
if "!sel!"=="10" goto ShortcutArrows
if "!sel!"=="0" goto MainMenu
goto MenuApps
rem =====================================================================================
rem  SUBMENU: Advanced
rem =====================================================================================
:MenuAdvanced
cls
call :UiGpuWord
call :Logo
echo !_cAccent!!_lIn!!_ruleH:~0,3!!_lOut! !_cEm!ADVANCED  -  AT YOUR OWN RISK !_cAccent!!_lIn!!_ruleH:~0,64!!_lOut!!_cReset!
call :Tip advanced
echo  !_cWarn!Never part of "Apply recommended". Most need a reboot. Not every item has a full undo:!_cReset!
echo  !_cWarn!BCD timers only go back to Windows defaults, and memory compression has no in-app undo.!_cReset!
echo    !_cAccent! 1.!_cReset!  !_cEm!Disable CPU mitigations!_cReset!         faster, LESS secure!_cReset!
echo    !_cAccent! 2.!_cReset!  !_cEm!Re-enable CPU mitigations!_cReset!       secure default!_cReset!
echo    !_cAccent! 3.!_cReset!  !_cEm!BCDEdit timer tweaks!_cReset!
echo    !_cAccent! 4.!_cReset!  !_cEm!Revert BCDEdit timer tweaks!_cReset!
echo    !_cAccent! 5.!_cReset!  !_cEm!Experimental NVMe driver flags!_cReset!
echo    !_cAccent! 6.!_cReset!  !_cEm!Disable IPv6 (all adapters)!_cReset!
echo    !_cAccent! 7.!_cReset!  !_cEm!Disable memory compression / page combining!_cReset!
echo    !_cAccent! 8.!_cReset!  !_cEm!!_gpuWord! telemetry / tasks, Intel and AMD usage reports off!_cReset!
echo    !_cAccent! 9.!_cReset!  !_cEm!GPU hardware scheduling (HAGS) on/off!_cReset!
echo    !_cAccent!10.!_cReset!  !_cEm!Set permanent process priority!_cReset!  per .exe, e.g. a game!_cReset!
echo    !_cAccent!11.!_cReset!  !_cEm!Windows Update driver installs on/off!_cReset!
echo    !_cAccent!12.!_cReset!  !_cEm!Remove stale system actions!_cReset!     queued disk check, boot-menu leftovers!_cReset!
echo    !_cAccent! 0.!_cReset!  !_cEm!Back!_cReset!
if defined _PK if not defined _PKWAIT if not exist "!_PKDIR!\ready" set "_PK="
if not defined _PK if defined _ruleBtyped set "_ruleB=!_ruleBtyped!"
echo !_ruleB!

:MenuAdvanced_ask
set "sel="
if defined _AN call :AnimGo
call :Pick
if defined _AN call :AnimStop
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto MenuAdvanced_ask
if "!sel!"=="1" goto DisableMitigations
if "!sel!"=="2" goto EnableMitigations
if "!sel!"=="3" goto BcdTimers
if "!sel!"=="4" goto BcdRevert
if "!sel!"=="5" goto NvmeFlags
if "!sel!"=="6" goto DisableIPv6
if "!sel!"=="7" goto MemCompress
if "!sel!"=="8" goto GpuTelemetry
if "!sel!"=="9" goto HagsToggle
if "!sel!"=="10" goto ProcPriority
if "!sel!"=="11" goto WuDrivers
if "!sel!"=="12" goto StaleActions
if "!sel!"=="0" goto MainMenu
goto MenuAdvanced
rem =====================================================================================
rem  SUBMENU: Backups & status
rem =====================================================================================
:MenuBackups
cls
call :Logo
echo !_cAccent!!_lIn!!_ruleH:~0,3!!_lOut! !_cEm!BACKUPS ^& STATUS !_cAccent!!_lIn!!_ruleH:~0,77!!_lOut!!_cReset!
call :Tip backups
echo    !_cAccent! 1.!_cReset!  !_cEm!Create System Restore Point!_cReset!
echo    !_cAccent! 2.!_cReset!  !_cEm!Full registry backup!_cReset!    HKLM + HKCU export!_cReset!
echo    !_cAccent! 3.!_cReset!  !_cEm!Show current status / what's applied!_cReset!
echo    !_cAccent! 4.!_cReset!  !_cEm!Restore from a preset backup (JSON)!_cReset!
echo    !_cAccent! 5.!_cReset!  !_cEm!Restore a single value backup (.reg)!_cReset!
echo    !_cAccent! 6.!_cReset!  !_cEm!Revert power settings!_cReset!   from a power backup!_cReset!
echo    !_cAccent! 7.!_cReset!  !_cEm!Revert a telemetry, maintenance or startup undo!_cReset!
echo    !_cAccent! 8.!_cReset!  !_cEm!Manage / open backup folder!_cReset!
echo    !_cAccent! 9.!_cReset!  !_cEm!Revert service changes!_cReset!  from a Services backup!_cReset!
echo    !_cAccent! 0.!_cReset!  !_cEm!Back!_cReset!
if defined _PK if not defined _PKWAIT if not exist "!_PKDIR!\ready" set "_PK="
if not defined _PK if defined _ruleBtyped set "_ruleB=!_ruleBtyped!"
echo !_ruleB!

:MenuBackups_ask
set "sel="
if defined _AN call :AnimGo
call :Pick
if defined _AN call :AnimStop
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto MenuBackups_ask
if "!sel!"=="1" goto DoRestorePoint
if "!sel!"=="2" goto DoRegBackup
if "!sel!"=="3" goto Status
if "!sel!"=="4" goto RestorePresetJson
if "!sel!"=="5" goto RestoreRegBackup
if "!sel!"=="6" goto RestorePowerBackup
if "!sel!"=="7" goto RestoreTelemetryBackup
if "!sel!"=="8" goto ManageBackups
if "!sel!"=="9" goto RestoreServicesBackup
if "!sel!"=="0" goto MainMenu
goto MenuBackups
rem =====================================================================================
rem  HINTS - one fact about Windows under a category menu's title
rem =====================================================================================
:Tip
rem  Arg 1 = the menu's topic. Prints a random hint from this file's ::TIP~ lines for it, never the one
rem  shown there last time, and the line under it; prints nothing when the topic has none.
if not defined _tipN_%~1 call :_tipLoad %~1
set "_tipK=!_tipN_%~1!"
if "!_tipK!"=="0" goto :eof
set /a "_tipI=!RANDOM! %% _tipK + 1"
if "!_tipI!"=="!_tipL_%~1!" set /a "_tipI=_tipI %% _tipK + 1"
set "_tipL_%~1=!_tipI!"
for %%i in (!_tipI!) do (
    echo   !_cAccent!Tip:!_cReset! !_tipA_%~1_%%i!!_cReset!
    if defined _tipB_%~1_%%i echo        !_tipB_%~1_%%i!
)
echo !_cMuted!!_lIn!!_ruleL:~0,98!!_lOut!!_cReset!
goto :eof

:_tipLoad
rem  Reads the topic's ::TIP~topic~line~line lines into _tipA_ and _tipB_<topic>_<n>, their count into
rem  _tipN_<topic>, once per session. The file goes to findstr as redirected input: findstr opens a file
rem  named on its command line through the ANSI code page, which a user folder in another script defeats.
set "_tipN_%~1=0"
for /f "tokens=2-4 delims=~" %%a in ('^(findstr /b /c:"::TIP~%~1~" ^<"%%_SELFPATH%%"^) 2^>nul') do (
    set /a "_tipN_%~1+=1"
    set "_tipA_%~1_!_tipN_%~1!=%%b"
    set "_tipB_%~1_!_tipN_%~1!=%%c"
)
goto :eof
rem =====================================================================================
rem  ACTION: Cleanup
rem =====================================================================================
:Cleanup
cls
call :Logo
echo ===========================================  CLEANUP  ============================================
echo  Deletes temp files, Windows logs, thumbnail cache, crash dumps and error reports older than
echo  a week, the Delivery Optimization cache; flushes DNS. Optional: shader and browser caches,
echo  NVIDIA's driver downloads, Recycle Bin, Windows Update download cache, memory dumps, Event
echo  Viewer, Disk Cleanup / Storage Sense. Files and folders they leave empty go, per age floor.
echo ==================================================================================================
set "_c="
echo   S at any question skips the rest.
set "_ynskip=" & set "_ynsaid="
set "_askQ=Proceed? (Y/N): "
call :Ask _c
if /i "!_c!"=="S" call :YnSkip
if /i not "!_c!"=="Y" goto MenuCleanup
rem  Outer free-space bracket: measure before core + optionals, report once at the end.
set "_CLEAN_OUTER=1"
call :FreeSpaceSnap
set "_FREE_BEFORE=%_FREE_BYTES%"
rem  The cleanup workers add up the files they kept for their age floor and the folders that did not
rem  report back; the end of this screen reports both.
set "_clyoung=0" & set "_clfail=0"
call :DoCleanupCore
set "_sh="
echo   The next game launch may hitch once while the caches rebuild.
set "_askQ=Also clear the DirectX and NVIDIA shader caches? (Y/N): "
call :Ask _sh
if /i "!_sh!"=="S" call :YnSkip
if defined _ynskip goto _clSsDone
if /i not "!_sh!"=="Y" goto _clShDone
rem  Handed to :RunVar by name: in a call argument a "%" in the user name was lost. NVIDIA writes its
rem  DXCache / GLCache under both Local\NVIDIA and LocalLow\NVIDIA (seen with driver 621.01); each
rem  only where it exists.
if defined _cleanLocalAppData if exist "!LocalAppData!\D3DSCache\" (set "_runcmd=del /f /s /q "!LocalAppData!\D3DSCache\*.*"" & call :RunVar _runcmd)
if defined _cleanLocalAppData if exist "!LocalAppData!\NVIDIA\DXCache\" (set "_runcmd=del /f /s /q "!LocalAppData!\NVIDIA\DXCache\*.*"" & call :RunVar _runcmd)
if defined _cleanLocalAppData if exist "!LocalAppData!\NVIDIA\GLCache\" (set "_runcmd=del /f /s /q "!LocalAppData!\NVIDIA\GLCache\*.*"" & call :RunVar _runcmd)
if defined _cleanLocalAppData if exist "!USERPROFILE!\AppData\LocalLow\NVIDIA\DXCache\" (set "_runcmd=del /f /s /q "!USERPROFILE!\AppData\LocalLow\NVIDIA\DXCache\*.*"" & call :RunVar _runcmd)
if defined _cleanLocalAppData if exist "!USERPROFILE!\AppData\LocalLow\NVIDIA\GLCache\" (set "_runcmd=del /f /s /q "!USERPROFILE!\AppData\LocalLow\NVIDIA\GLCache\*.*"" & call :RunVar _runcmd)

:_clShDone
set "_nvd="
rem  Installers, not caches: the NVIDIA app keeps the driver packages it downloaded here. Asked on
rem  its own, and only where the folder exists.
if not exist "%ProgramData%\NVIDIA Corporation\Downloader\" goto _clNvdDone
echo   The NVIDIA app keeps the driver packages it downloaded under ProgramData. They are
echo   installers, not caches: the app downloads a package again when it next installs one.
set "_askQ=Also delete NVIDIA's downloaded driver packages? (Y/N): "
call :Ask _nvd
if /i "!_nvd!"=="S" call :YnSkip
if defined _ynskip goto _clSsDone
if /i not "!_nvd!"=="Y" goto _clNvdDone
set "_cleanProgramData="
call :CleanRoot ProgramData
if defined _cleanProgramData call :Run "del /f /s /q ""%ProgramData%\NVIDIA Corporation\Downloader\*.*"""

:_clNvdDone
set "_bc="
rem  CLEAN-09: asked only where one of the browsers of the ::BCACHE~ rows keeps its data.
call :BrowserFind
if not defined _bcany goto _clBcDone
echo   History, cookies, passwords and sessions stay; sites load slower once while the caches
echo   refill. Crash reports over 7 days old go too. A running browser is skipped.
set "_bcshown="
call :BrowserShow
set "_askQ=Also clear these browser caches? (Y/N): "
call :Ask _bc
if /i "!_bc!"=="S" call :YnSkip
if defined _ynskip goto _clSsDone
if /i not "!_bc!"=="Y" goto _clBcDone
call :BrowserCaches

:_clBcDone
set "_rb="
set "_askQ=Also empty the Recycle Bin (irreversible)? (Y/N): "
call :Ask _rb
if /i "!_rb!"=="S" call :YnSkip
if defined _ynskip goto _clSsDone
if /i not "!_rb!"=="Y" goto _clRbDone
echo   ^> Emptying Recycle Bin...
call :Log "EXEC-PS: Clear-RecycleBin"
rem  Clear-RecycleBin in Windows PowerShell 5.1 can report an error after emptying the bin (it reads a stale
rem  Windows error code), so the bin's own item count decides. The worker answers "before after"; -1 = unread.
set "_rbres=!TEMP!\pt_rb_%RANDOM%%RANDOM%.txt"
del "!_rbres!" >nul 2>&1
set "PT_RBRES=!_rbres!"
start "" /min /wait powershell -NoProfile -Command "function N{ try{ (New-Object -ComObject Shell.Application).Namespace(10).Items().Count }catch{ -1 } }; $n0=N; try{ Clear-RecycleBin -Force -ErrorAction SilentlyContinue }catch{}; $n1=N; ('' + $n0 + ' ' + $n1) | Out-File -LiteralPath $env:PT_RBRES -Encoding ASCII"
set "PT_RBRES="
set "_rb0=" & set "_rb1="
if exist "!_rbres!" for /f "usebackq tokens=1,2" %%a in ("!_rbres!") do ( set "_rb0=%%a" & set "_rb1=%%b" )
del "!_rbres!" >nul 2>&1
call :Log "Recycle Bin items before=!_rb0! after=!_rb1!"
if not defined _rb1 goto _clRbUnk
if "!_rb1!"=="-1" goto _clRbUnk
if not "!_rb1!"=="0" (
    echo   [WARN] Recycle Bin: !_rb1! item^(s^) could not be deleted - a program may still be using them.
    goto _clRbDone
)
if "!_rb0!"=="0" ( echo   [OK] Recycle Bin was already empty. ) else ( echo   [OK] Recycle Bin emptied. )
goto _clRbDone

:_clRbUnk
echo   [WARN] Recycle Bin: its item count could not be read, so emptying it is unconfirmed.

:_clRbDone
rem  The Windows Update download cache and the memory dumps: asked only in an elevated window with
rem  SystemRoot proven, each only when there is something to delete, with its size shown first.
if "%_ELEV%"=="0" goto _clDmpDone
if not defined _cleanSystemRoot goto _clDmpDone
set "_wu="
call :WuCacheProbe
if errorlevel 1 goto _clWuDone
echo   Windows Update download cache: !_wumb! MB. Updates not yet installed download again.
echo   Windows Update and BITS stop meanwhile; only those that ran are started again.
set "_askQ=Also empty the Windows Update download cache? (Y/N): "
call :Ask _wu
if /i "!_wu!"=="S" call :YnSkip
if defined _ynskip goto _clSsDone
if /i not "!_wu!"=="Y" goto _clWuDone
call :WuCacheClean

:_clWuDone
set "_dmp="
call :DumpSizes _dmpmb _lkrmb
if errorlevel 1 goto _clDmpDone
echo   Memory dumps found: !_dmpdesc!.
echo   Keep them while a driver vendor or Microsoft support may still ask for them.
set "_askQ=Also delete these memory dumps? (Y/N): "
call :Ask _dmp
if /i "!_dmp!"=="S" call :YnSkip
if defined _ynskip goto _clSsDone
if /i not "!_dmp!"=="Y" goto _clDmpDone
call :DumpClean

:_clDmpDone
set "_ev="
echo   Clearing the event logs also erases the history the crash ^& hardware-error report reads.
set "_askQ=Also clear ALL Event Viewer logs, including the Security/audit log (irreversible and slow)? (Y/N): "
call :Ask _ev
if /i "!_ev!"=="S" call :YnSkip
if defined _ynskip goto _clSsDone
if /i not "!_ev!"=="Y" goto _clEvDone
rem  Count what was actually cleared - this is the one irreversible step on this screen. wevtutil el
rem  lists every channel name (about 1,200 on Windows 11), most of them empty, so the report also says
rem  how many held records, and names the channels Windows refused: the Microsoft account (LiveId)
rem  channels are off limits even for Administrators.
set "_evok=0" & set "_evbad=0" & set "_evrec=?" & set "_evnames="
set "_evres=!TEMP!\pt_ev_%RANDOM%.txt"
del "!_evres!" >nul 2>&1
set "PT_EV_RES=!_evres!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; $n=@(Get-WinEvent -ListLog * -Force | Where-Object { $_.RecordCount -gt 0 }).Count; ('' + $n) | Out-File -LiteralPath $env:PT_EV_RES -Encoding ASCII"
set "PT_EV_RES="
if exist "!_evres!" for /f "usebackq" %%n in ("!_evres!") do set "_evrec=%%n"
del "!_evres!" >nul 2>&1
for /f "tokens=*" %%G in ('wevtutil el') do (
    call :Run "wevtutil cl ""%%G"""
    if "!_runrc!"=="0" (set /a _evok+=1) else (set /a _evbad+=1)
    if not "!_runrc!"=="0" if !_evbad! LEQ 2 set "_evnames=!_evnames! %%G"
    if not "!_runrc!"=="0" if !_evbad! EQU 3 set "_evnames=!_evnames! ..."
)
set /a _evtot=_evok+_evbad
if "!_evok!"=="0" (
    echo   [FAIL] No event log could be cleared ^(!_evbad! refused^) - see the log.
    set /a _FAILS+=1
    set /a _clfail+=1
) else if not "!_evbad!"=="0" (
    echo   [WARN] Cleared !_evok! of !_evtot! log channels ^(!_evrec! held records^); !_evbad! refused:
    echo         !_evnames!
    echo          Windows keeps some channels off limits even for Administrators, the Microsoft account
    echo          ^(LiveId^) ones among them. The log file lists each one.
) else (
    echo   [OK] Cleared all !_evtot! log channels; !_evrec! of them held records, the rest were already empty.
)
call :Log "Event logs: cleared !_evok! of !_evtot! channels (!_evrec! held records), failed !_evbad!:!_evnames!"

:_clEvDone
set "_cm="
echo   Cleanup opens in its own window; Sincript does not wait for it.
set "_askQ=Also open Windows Disk Cleanup (cleanmgr) for the system drive? (Y/N): "
call :Ask _cm
if /i "!_cm!"=="S" call :YnSkip
if defined _ynskip goto _clSsDone
if /i not "!_cm!"=="Y" goto _clCmDone
set "_drv=%SystemDrive:~0,1%"
start "" cleanmgr.exe /d %_drv%
call :Log "LAUNCH: cleanmgr /d %_drv%"
echo   [OK] Disk Cleanup launched for %_drv%:.

:_clCmDone
set "_ss="
set "_askQ=Also open Storage Sense settings (configure / run from Windows Settings)? (Y/N): "
call :Ask _ss
if /i "!_ss!"=="S" call :YnSkip
if defined _ynskip goto _clSsDone
if /i not "!_ss!"=="Y" goto _clSsDone
start "" ms-settings:storagesense
call :Log "LAUNCH: ms-settings:storagesense"
echo   [OK] Storage Sense settings opened.

:_clSsDone
call :FreeSpaceSnap
set "_FREE_AFTER=%_FREE_BYTES%"
call :FreeSpaceReport
set "_CLEAN_OUTER="
rem  Files under their folder's age floor stay on purpose: say how many, so a small gain is not read
rem  as a failure.
if not "!_clyoung!"=="0" echo   [i] !_clyoung! file^(s^) were newer than their folder's age floor; a later cleanup removes them.
rem  Deletes are best-effort, so claim no more than the measured free-space figures show. A step
rem  that failed - a folder whose cleanup worker did not report back, the Windows Update cache's
rem  services not put back - already has its [FAIL] above: no [OK] after that.
if not "!_clfail!"=="0" goto _clVerdictFail
if "%_ELEV%"=="0" (
    echo [WARN] Cleanup ran without Administrator rights: the Windows folders - and the event
    echo        logs, if you chose them - could not be cleaned. Re-run as Administrator for those.
) else (
    echo [OK] Cleanup finished. Files that were in use stay in place; the free-space figures above
    echo      are what it recovered.
)
call :Pause
goto MenuCleanup

:_clVerdictFail
if "%_ELEV%"=="0" (
    echo [WARN] Cleanup ran without Administrator rights: the Windows folders - and the event
    echo        logs, if you chose them - could not be cleaned. Re-run as Administrator for those.
)
echo [WARN] Cleanup finished, but !_clfail! step^(s^) failed - see the [FAIL] line^(s^)
echo        above. The free-space figures above are what it recovered.
call :Pause
goto MenuCleanup

:DoCleanupCore
rem  An unset root variable would turn a delete into one from the drive root, so :CleanRoot proves
rem  each root and every delete is gated on it. _CLEAN_OUTER=1: the caller reports free space.
if defined _CLEAN_OUTER goto _clCoreBody
call :FreeSpaceSnap
set "_FREE_BEFORE=%_FREE_BYTES%"

:_clCoreBody
set "_cleanTEMP=" & set "_cleanSystemRoot=" & set "_cleanLocalAppData="
call :CleanRoot TEMP
call :CleanRoot SystemRoot
call :CleanRoot LocalAppData
rem  Deletes under the user profile go to :RunVar by name: a call argument loses a percent sign.
rem  TEMP is usually LocalAppData\Temp, often under its 8.3 short name: clean that folder once.
set "_tmpsame="
if defined _cleanTEMP if defined _cleanLocalAppData for %%A in ("!TEMP!") do for %%B in ("!LocalAppData!\Temp") do if /i "%%~fsA"=="%%~fsB" set "_tmpsame=1"
rem  Each folder goes to :CleanWorker through :_clAged, by the NAME of its root variable, and with an
rem  age floor: a file goes only once it is that many days old, so an installer's payload that waits
rem  for a restart, and a fresh crash dump, stay. Temp folders 1 day (SystemRoot\Temp leaves its CBS
rem  folder to the 14-day line); crash dumps 7, the evidence behind a crash that the crash and
rem  hardware-error report lists; servicing and setup logs 14; the thumbnail and Delivery
rem  Optimization caches, which only rebuild, any age. cleanup_minage in a custom preset replaces
rem  every floor (_clminage, set by :PresetApplyDirectives). Hidden and system files stay, as the del
rem  lines without /a left them; the thumbnail caches' line takes them, as its del /a did.
if defined _cleanTEMP if not defined _tmpsame call :_clAged TEMP - 1
if defined _cleanSystemRoot set "PT_CL_SKIP=CBS" & call :_clAged SystemRoot Temp 1
if defined _cleanLocalAppData call :_clAged LocalAppData Temp 1
rem  Prefetch is intentionally not cleared: Windows rebuilds it and launches get slower.
if defined _cleanLocalAppData set "PT_CL_HIDDEN=1" & call :_clAged LocalAppData Microsoft\Windows\Explorer 0 *.db
if defined _cleanSystemRoot call :_clAged SystemRoot Logs\CBS 14 * norec
if defined _cleanSystemRoot call :_clAged SystemRoot Logs\DISM 14 * norec
if defined _cleanSystemRoot call :_clAged SystemRoot Temp\CBS 14
if defined _cleanSystemRoot if exist "%SystemRoot%\setup*.log" call :_clAged SystemRoot - 14 "setupact.log|setuperr.log" norec
if defined _cleanSystemRoot call :_clAged SystemRoot Panther 14 * norec
if defined _cleanLocalAppData call :_clAged LocalAppData CrashDumps 7
if defined _cleanSystemRoot call :_clAged SystemRoot Minidump 7 * norec
if defined _cleanSystemRoot call :_clAged SystemRoot SoftwareDistribution\DeliveryOptimization\Cache 0
rem  Windows Error Reporting's queues, the machine's and this user's (CLEAN-04): only report and
rem  dump files, by BoosterX's masks (with a mask the worker removes no folder), and only past the
rem  crash dumps' 7-day floor, so the latest crash keeps its report. ProgramData is proven, as the
rem  other roots are, before anything under it goes.
set "_cleanProgramData="
call :CleanRoot ProgramData
if defined _cleanProgramData call :_clAged ProgramData Microsoft\Windows\WER\ReportArchive 7 "*.dmp|*.hdmp|*.mdmp|*.wer|*.xml|*.tmp"
if defined _cleanProgramData call :_clAged ProgramData Microsoft\Windows\WER\ReportQueue 7 "*.dmp|*.hdmp|*.mdmp|*.wer|*.xml|*.tmp"
if defined _cleanProgramData call :_clAged ProgramData Microsoft\Windows\WER\Temp 7 "*.dmp|*.hdmp|*.mdmp|*.wer|*.xml|*.tmp"
if defined _cleanLocalAppData call :_clAged LocalAppData Microsoft\Windows\WER\ReportArchive 7 "*.dmp|*.hdmp|*.mdmp|*.wer|*.xml|*.tmp"
if defined _cleanLocalAppData call :_clAged LocalAppData Microsoft\Windows\WER\ReportQueue 7 "*.dmp|*.hdmp|*.mdmp|*.wer|*.xml|*.tmp"
rem  A report folder whose newest file is past the floor goes with the folder. A link is skipped.
if defined _cleanProgramData call :WerReportDirs ProgramData
if defined _cleanLocalAppData call :WerReportDirs LocalAppData
rem  No path, nothing to collapse - never gated.
call :Run "ipconfig /flushdns"
if defined _CLEAN_OUTER goto :eof
call :FreeSpaceSnap
set "_FREE_AFTER=%_FREE_BYTES%"
call :FreeSpaceReport
goto :eof
rem =====================================================================================
rem  ACTION: DISM + SFC
rem =====================================================================================
:SfcDism
cls
call :Logo
echo =====================================  DISM + SFC integrity  =====================================
echo  Repairs the component store (DISM RestoreHealth) then verifies system files (SFC).
echo  Takes several minutes; progress streams below - let it finish.
echo ==================================================================================================
set "_c="
set "_askQ=Run DISM + SFC now? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuCleanup
call :RunLive "dism /online /cleanup-image /restorehealth"
set "_dismrc=!_runrc!"
call :RunLive "sfc /scannow"
echo.
if "%_ELEV%"=="0" (
    echo [WARN] Not elevated - DISM/SFC could not run. Re-run as Administrator.
    goto _sdDone
)
rem  DISM exit code: 0 = healthy or repaired, 3010 = repaired but needs a restart, else failed.
if "!_dismrc!"=="0" (
    echo [OK] DISM: the component store is healthy, or was repaired.
) else if "!_dismrc!"=="3010" (
    echo [OK] DISM: the component store was repaired - restart Windows to finish.
) else (
    echo [FAIL] DISM RestoreHealth did not complete ^(exit code !_dismrc!^). SFC repairs from that
    echo        store, so its result may be incomplete as well. DISM's output above says why.
)
rem  SFC exit codes are undocumented, so defer to the verdict it prints last.
echo        SFC reports its own result: the last message it printed above.
if "!_dismrc!"=="3010" call :RestartNote

:_sdDone
call :Pause
goto MenuCleanup
rem =====================================================================================
rem  ACTION: Reset Windows Update
rem =====================================================================================
:WUReset
cls
call :Logo
echo ===============================  Reset Windows Update components  ================================
echo  Stops update services, renames SoftwareDistribution and catroot2, restarts them. Fixes most
echo  stuck-update problems. Also empties the BITS download queue, as Microsoft's manual reset does:
echo  background downloads ^(Store, Edge updates^) are cancelled and their apps start them again.
echo  The renamed folders stay as a rollback copy and are NOT deleted automatically; the copies
echo  left by PREVIOUS resets are offered for deletion first - each reset leaves one, often 1-5 GB.
echo ==================================================================================================
set "_c="
set "_askQ=Reset Windows Update now? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuCleanup
call :WUPruneOld
rem  A running service that depends on CryptSvc makes net stop ask about it - AppLocker's AppIDSvc, which
rem  runs protected since Windows 10, so no stop reaches it. :Run's child answers from nul, CryptSvc keeps
rem  running, and the catroot2 check below reports the folder as not renamed.
for %%S in (wuauserv bits cryptSvc msiserver appidsvc) do call :Run "net stop %%S"
call :Run "ren ""%SystemRoot%\SoftwareDistribution"" SoftwareDistribution.bak_%RANDOM%"
call :Run "ren ""%SystemRoot%\System32\catroot2"" catroot2.bak_%RANDOM%"
rem  Microsoft's step: set aside qmgr*.dat while BITS is stopped. Renamed here, never deleted.
rem  Windows 10 and 11 keep the queue in qmgr.db, which bitsadmin empties below, so none is normal.
set "_qmn=0"
for %%F in ("%ALLUSERSPROFILE%\Microsoft\Network\Downloader\qmgr*.dat") do (
    ren "%%~fF" "%%~nxF.bak_%RANDOM%" >nul 2>&1 && set /a _qmn+=1
)
rem  Check the renames before restarting services: wuauserv and cryptSvc recreate the folders.
set "_wufail="
if exist "%SystemRoot%\SoftwareDistribution\" set "_wufail=SoftwareDistribution"
if exist "%SystemRoot%\System32\catroot2\" set "_wufail=!_wufail! catroot2"
for %%S in (wuauserv bits cryptSvc msiserver appidsvc) do call :Run "net start %%S"
rem  Then clear the queue the documented way (bitsadmin, deprecated but still shipped): exit code only.
set "_bitsrc=skip"
if exist "%SystemRoot%\System32\bitsadmin.exe" (
    "%SystemRoot%\System32\bitsadmin.exe" /reset /allusers >nul 2>&1
    set "_bitsrc=!errorlevel!"
)
call :Log "WUReset BITS: bitsadmin=!_bitsrc! qmgr_renamed=!_qmn!"
if "%_ELEV%"=="0" (
    echo [WARN] Not elevated - Windows Update reset could not run. Re-run as Administrator.
    goto _wuDone
)
if defined _wufail (
    echo [FAIL] Windows Update was NOT fully reset - still in place: !_wufail!. A service came
    echo        back or a file was in use. Restart Windows, then run this again.
    call :Log "FAIL: WUReset - not renamed: !_wufail!"
    goto _wuDone
)
echo [OK] Windows Update reset: SoftwareDistribution and catroot2 were renamed beside the
echo      originals as a rollback copy, and Windows builds fresh ones. Once Windows Update works
echo      again the copies are dead weight - re-run this action, or delete them from %%SystemRoot%%.
if "!_bitsrc!"=="0" echo      BITS: download queue cleared ^(!_qmn! old qmgr*.dat file^(s^) set aside^).
if "!_bitsrc!"=="skip" echo      BITS: bitsadmin is not on this Windows, so the BITS queue was left as it is.
if not "!_bitsrc!"=="0" if not "!_bitsrc!"=="skip" echo      [WARN] BITS: the download queue could not be cleared ^(bitsadmin exit !_bitsrc!^).

:_wuDone
call :Pause
goto MenuCleanup

:WUPruneOld
rem  Reports and offers to delete the .bak_ folders left by earlier resets; deletion is opt-in.
set "_wpres=!TEMP!\pt_wuprune_%RANDOM%%RANDOM%.txt"
set "PT_WP_RES=!_wpres!"
set "PT_WP_MODE=count"
call :WUPruneWorker
set "_wpn=0" & set "_wpmb=0"
if exist "!_wpres!" for /f "usebackq tokens=1,2" %%a in ("!_wpres!") do ( set "_wpn=%%a" & set "_wpmb=%%b" )
del "!_wpres!" >nul 2>&1
if "!_wpn!"=="0" goto :eof
echo.
echo   [i] !_wpn! folder^(s^) from previous Windows Update resets are still on disk,
echo       using about !_wpmb! MB in %SystemRoot%. Deleting them is safe once Windows
echo       Update is working; keeping them only helps if you need to roll a reset back.
set "_wpc="
set "_askQ=  Delete those older leftovers now? (Y/N): "
call :Ask _wpc
if /i not "!_wpc!"=="Y" (
    echo   [SKIP] Leftovers kept.
    call :Log "WUReset: kept !_wpn! old leftover folder(s), ~!_wpmb! MB"
    goto :eof
)
set "PT_WP_RES=!_wpres!"
set "PT_WP_MODE=delete"
call :WUPruneWorker
set "_wpd=0" & set "_wpfree=0"
if exist "!_wpres!" for /f "usebackq tokens=1,2" %%a in ("!_wpres!") do ( set "_wpd=%%a" & set "_wpfree=%%b" )
del "!_wpres!" >nul 2>&1
if "!_wpd!"=="0" (
    echo         [FAIL] None could be removed - they may be in use, or this window is not elevated.
    call :Log "FAIL: WUReset prune removed 0 of !_wpn!"
    goto :eof
)
echo   [OK] Removed !_wpd! of !_wpn! old leftover folder^(s^), about !_wpfree! MB.
call :Log "OK: WUReset prune removed !_wpd!/!_wpn! (~!_wpfree! MB)"
goto :eof

:WUPruneWorker
rem  PT_WP_MODE = count or delete, PT_WP_RES = result file. Matches only the .bak_ folders this
rem  script creates, under two hardcoded parents. Sizes are measured before removal.
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; $del=($env:PT_WP_MODE -eq 'delete'); $t=@(); $t+=@(Get-ChildItem -LiteralPath $env:SystemRoot -Directory -Filter 'SoftwareDistribution.bak_*' -ErrorAction SilentlyContinue); $t+=@(Get-ChildItem -LiteralPath (Join-Path $env:SystemRoot 'System32') -Directory -Filter 'catroot2.bak_*' -ErrorAction SilentlyContinue); $n=0; $mb=0; foreach($d in $t){ $sz=0; try{ $sz=[int64]((Get-ChildItem -LiteralPath $d.FullName -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum) }catch{}; if($del){ try{ Remove-Item -LiteralPath $d.FullName -Recurse -Force -ErrorAction Stop; $n++; $mb+=[math]::Round($sz/1MB) }catch{} } else { $n++; $mb+=[math]::Round($sz/1MB) } }; (''+$n+' '+$mb) | Out-File -LiteralPath $env:PT_WP_RES -Encoding ASCII"
set "PT_WP_RES=" & set "PT_WP_MODE="
goto :eof
rem =====================================================================================
rem  ACTION: Re-register Store / apps
rem =====================================================================================
:StoreRepair
cls
call :Logo
echo ==============================  Re-register Microsoft Store / apps  ==============================
echo  Re-registers the Store package for the current user. Fixes a broken Store.
echo ==================================================================================================
set "_c="
set "_askQ=Re-register the Store now? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuCleanup
if "%_ELEV%"=="0" (
    echo [WARN] Not elevated - the Store re-register needs Administrator. Re-run as Administrator.
    call :Pause
    goto MenuCleanup
)
echo   ^> Re-registering Microsoft Store (separate window)...
call :Log "EXEC-PS (isolated): Store re-register"
rem  The current user's Store package, else the newest one staged: an older one staged for another
rem  account fails as a downgrade, which aborted the whole run. Each package is tried on its own;
rem  exit 0 when one registered, 1 when none did, 2 when no Store package exists.
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $p=@(Get-AppxPackage Microsoft.WindowsStore); if ($p.Count -eq 0) { $p=@(Get-AppxPackage -AllUsers Microsoft.WindowsStore | Sort-Object Version -Descending | Select-Object -First 1) }; if ($p.Count -eq 0) { exit 2 }; $ok=0; foreach ($x in $p) { try { Add-AppxPackage -DisableDevelopmentMode -Register ($x.InstallLocation + '\AppXManifest.xml'); $ok++ } catch { } }; if ($ok -gt 0) { exit 0 }; exit 1"
set "_strc=%errorlevel%"
if "%_strc%"=="2" (
    echo [WARN] This Windows edition has no Microsoft Store package - nothing to re-register.
    call :Log "SKIP: Store re-register - no Microsoft.WindowsStore package present"
) else if not "%_strc%"=="0" (
    echo [ERROR] Store re-registration failed. Reboot and re-run if the Store still misbehaves.
    call :Log "FAIL: Store re-register"
) else (
    echo [OK] Store re-registration finished. If the Store still misbehaves, reboot and re-run.
    call :Log "OK: Store re-register"
)
call :Pause
goto MenuCleanup
rem =====================================================================================
rem  ACTION: Compact WinSxS
rem =====================================================================================
:CompactWinSxS
cls
call :Logo
echo ========================================  Compact WinSxS  ========================================
echo  Removes superseded component-store versions via the supported DISM method, then
echo  optionally compresses system binaries (CompactOS). Frees disk space. The cleanup cannot
echo  be undone - it deletes old component versions now instead of after Windows' 30-day wait.
echo  CompactOS can: Cleanup option 8 decompresses the binaries again.
echo ==================================================================================================
set "_c="
set "_askQ=Run component cleanup now? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuCleanup
rem  Both steps need Administrator: say so before running either, or asking about the second.
if "%_ELEV%"=="0" (
    echo [WARN] Not elevated - component cleanup and CompactOS need Administrator. Nothing was run.
    echo        Re-run as Administrator.
    goto _cwDone
)
call :Run "dism /online /cleanup-image /startcomponentcleanup"
set "_cwrc=!_runrc!"
set "_co="
set "_askQ=Also compress OS binaries with CompactOS (slower, more space saved)? (Y/N): "
call :Ask _co
set "_corc="
if /i "!_co!"=="Y" call :Run "compact.exe /compactos:always"
if /i "!_co!"=="Y" set "_corc=!_runrc!"
rem  Report each step's own exit code; 3010 is DISM's done, restart to finish.
if "!_cwrc!"=="0" (
    echo [OK] Component cleanup finished.
) else if "!_cwrc!"=="3010" (
    echo [OK] Component cleanup finished - restart Windows to complete it.
) else (
    echo [FAIL] DISM component cleanup did not complete ^(exit code !_cwrc!^) - see the log.
)
if defined _corc if "!_corc!"=="0" echo [OK] CompactOS: the system binaries are compressed.
if defined _corc if not "!_corc!"=="0" echo [FAIL] CompactOS did not complete ^(exit code !_corc!^) - see the log.
if "!_cwrc!"=="3010" call :RestartNote

:_cwDone
call :Pause
goto MenuCleanup
rem =====================================================================================
rem  ACTION: Remove Windows.old (the previous Windows installation)
rem =====================================================================================
:WinOldRemove
cls
call :Logo
echo ======================================  Remove Windows.old  ======================================
echo  Windows.old holds the previous Windows after an upgrade, so Settings can go back to it.
echo  Windows deletes it itself when the go-back period ends ^(10 days unless changed^).
echo  Removing it frees the space now, and the way back is gone for good: there is no undo.
echo  Uses Microsoft's DISM /Remove-OSUninstall, then checks that the folder is really gone.
echo ==================================================================================================
if not exist "%SystemDrive%\Windows.old\" (
    echo   [i] There is no Windows.old on %SystemDrive% - nothing to remove.
    call :Pause
    goto MenuCleanup
)
if "%_ELEV%"=="0" (
    echo [WARN] Not elevated - Windows.old cannot be removed. Re-run as Administrator.
    call :Pause
    goto MenuCleanup
)
set "_c="
set "_askQ=Remove Windows.old and the way back to the previous Windows now? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuCleanup
call :FreeSpaceSnap
set "_FREE_BEFORE=%_FREE_BYTES%"
call :RunLive "dism /online /Remove-OSUninstall"
set "_worc=!_runrc!"
call :FreeSpaceSnap
set "_FREE_AFTER=%_FREE_BYTES%"
rem  Judge by the folder, not the exit code: DISM documents the rollback, not the files.
if not exist "%SystemDrive%\Windows.old\" (
    echo [OK] Windows.old is gone; Windows can no longer go back to the previous version.
    call :Log "OK: Windows.old removed (dism exit !_worc!)"
) else if "!_worc!"=="0" (
    echo [WARN] DISM removed the way back, but the Windows.old folder is still there.
    call :Log "WARN: Remove-OSUninstall ok, Windows.old still present"
) else (
    echo [WARN] DISM could not remove it ^(exit code !_worc!^) - often because this Windows.old
    echo        is not an upgrade that Windows can go back to.
    call :Log "FAIL: Remove-OSUninstall exit !_worc!, Windows.old still present"
)
if exist "%SystemDrive%\Windows.old\" (
    echo        Remove it the supported way: Settings ^> System ^> Storage ^> Temporary files ^>
    echo        Previous Windows installation^(s^).
)
call :FreeSpaceReport
call :Pause
goto MenuCleanup
rem =====================================================================================
rem  ACTION: Reserved Storage on / off (DISM, Windows 10 2004+)
rem =====================================================================================
:ReservedStorage
cls
call :Logo
echo =======================================  Reserved Storage  =======================================
echo  Windows keeps some disk space aside, usually several GB, so updates can download and
echo  install without you freeing space first. Turning it off gives that space back; updates
echo  may then ask you to free some. Microsoft's DISM switch, for Windows 10 2004 and later.
echo  Option 2 here turns it back on.
echo ==================================================================================================
if defined WIN_BUILD if !WIN_BUILD! LSS 19041 (
    echo   [i] Build !WIN_BUILD! is older than Windows 10 2004, which this switch needs - nothing changed.
    call :Pause
    goto MenuCleanup
)
if "%_ELEV%"=="0" (
    echo [WARN] Not elevated - DISM cannot read or change Reserved Storage. Re-run as Administrator.
    call :Pause
    goto MenuCleanup
)
echo   Current state, as DISM reports it:
call :RunLive "dism /online /Get-ReservedStorageState"
echo.
echo     1.  Turn Reserved Storage OFF
echo     2.  Turn Reserved Storage ON ^(the Windows default^)
echo     0.  Back

:ReservedStorage_ask
set "sel="
call :Pick
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto ReservedStorage_ask
if "!sel!"=="0" goto MenuCleanup
if not "!sel!"=="1" if not "!sel!"=="2" goto ReservedStorage_ask
set "_rsto=off"
if "!sel!"=="2" set "_rsto=on"
set "_c="
set "_askQ=Turn Reserved Storage !_rsto!? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto ReservedStorage
call :FreeSpaceSnap
set "_FREE_BEFORE=%_FREE_BYTES%"
if "!sel!"=="1" call :RunLive "dism /online /Set-ReservedStorageState /State:Disabled"
if "!sel!"=="2" call :RunLive "dism /online /Set-ReservedStorageState /State:Enabled"
set "_rsrc=!_runrc!"
call :FreeSpaceSnap
set "_FREE_AFTER=%_FREE_BYTES%"
if "!_rsrc!"=="0" (
    echo [OK] Reserved Storage is now !_rsto!.
    call :Log "OK: Reserved Storage !_rsto!"
) else (
    echo [FAIL] DISM could not turn Reserved Storage !_rsto! ^(exit code !_rsrc!^). If it said the
    echo        storage is in use, let pending updates finish or restart Windows, then try again.
    call :Log "FAIL: Reserved Storage !_rsto! exit !_rsrc!"
)
if "!sel!"=="2" set "PT_FSUSE=1"
call :FreeSpaceReport
call :Pause
goto MenuCleanup
rem =====================================================================================
rem  ACTION: Undo CompactOS (compact /compactos:never)
rem =====================================================================================
:CompactOSUndo
cls
call :Logo
echo ========================================  Undo CompactOS  ========================================
echo  CompactOS runs Windows from compressed system files to save space ^(option 5 can turn
echo  it on^). This decompresses them with Microsoft's compact /compactos:never, so the space
echo  it saved, usually a few GB, is used again. It takes several minutes; compact shows its
echo  own progress meanwhile and cannot be stopped from here.
echo ==================================================================================================
if "%_ELEV%"=="0" (
    echo [WARN] Not elevated - compact cannot change CompactOS. Re-run as Administrator.
    call :Pause
    goto MenuCleanup
)
echo   Current state, as compact reports it:
rem  The query's exit code is the state, not success (101 = not compact on build 26100), so it
rem  bypasses :RunLive, which would log the answer as a failure.
compact.exe /compactos:query
set "_c="
set "_askQ=Decompress the system binaries now? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuCleanup
call :FreeSpaceSnap
set "_FREE_BEFORE=%_FREE_BYTES%"
call :RunLive "compact.exe /compactos:never"
set "_curc=!_runrc!"
call :FreeSpaceSnap
set "_FREE_AFTER=%_FREE_BYTES%"
if "!_curc!"=="0" (
    echo [OK] CompactOS is off: the system binaries are decompressed.
    call :Log "OK: compact /compactos:never"
) else (
    echo [FAIL] compact did not finish ^(exit code !_curc!^) - see its messages above and the log.
    call :Log "FAIL: compact /compactos:never exit !_curc!"
)
set "PT_FSUSE=1"
call :FreeSpaceReport
call :Pause
goto MenuCleanup
rem =====================================================================================
rem  ACTION: Performance
rem =====================================================================================
:Performance
cls
call :Logo
echo ======================================  PERFORMANCE TWEAKS  ======================================
echo  GameDVR off, MMCSS High scheduling for games, faster startup/menus/shutdown, long-path support,
echo  Explorer opens "This PC", unhide core-parking options; it offers the visual effects dialog.
echo  Legacy "memory optimization" values and CPU-mitigation changes are NOT here (Advanced).
echo  Trade-off: "faster shutdown" includes AutoEndTasks=1, so Windows force-closes apps at shutdown
echo  instead of naming the app that blocks it, and unsaved work in those apps is lost. Undo it
echo  from the value backup like any other tweak.
echo ==================================================================================================
set "_c="
echo   S at any question skips the rest.
set "_ynskip=" & set "_ynsaid="
set "_askQ=Apply performance tweaks? (Y/N): "
call :Ask _c
if /i "!_c!"=="S" call :YnSkip
if /i not "!_c!"=="Y" goto MainMenu
rem  _RUNTRACK lets :Run count a failed sc, schtasks or powercfg call when not elevated.
set "_FAILS=0" & set "_RUNTRACK=1"
call :DoPerformanceCore
set "_q1=" & set "_q2=" & set "_q3=" & set "_q4=" & set "_q5=" & set "_q6=" & set "_q7="
set "_q8=" & set "_q9=" & set "_q10=" & set "_q12=" & set "_q15="
rem  The records of the three choices below once answered (:_perfRec), printed again where it clears the screen.
set "_pqn=0"
echo.
echo Optional knobs (small / unproven gains, or plain preference - your call):
rem  10, not 0: Windows clamps values below 10 to 20, its default, so 0 changes nothing.
set "_askQ=  SystemResponsiveness=10 (less CPU held back for background)? (Y/N): "
call :Ask _q1
if /i "!_q1!"=="S" call :YnSkip
if defined _ynskip goto _perfEnd
if /i "!_q1!"=="Y" call :DoSysResp
set "_askQ=  Disable network throttling (may affect media playback)? (Y/N): "
call :Ask _q2
if /i "!_q2!"=="S" call :YnSkip
if defined _ynskip goto _perfEnd
if /i "!_q2!"=="Y" call :SafeRegAdd "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" "NetworkThrottlingIndex" REG_DWORD 0xffffffff "Network throttling off"
rem  One exclusive choice, so a value and a reset in one pass cannot corrupt the value backup.
rem  42 = short fixed quantum, shown by Windows as background services, the radio whose OK writes
rem  24 (0x18) over it; 38 = the value the Programs radio writes.
rem  The three choices below (round 7) are rows, asked through :Pick with N as Enter's default (what Enter alone
rem  meant at their typed prompts), and each is collapsed into one line once answered (:_perfRec): 1 at the next
rem  choice means another setting, so no row of an answered one may stay in the window (R4).
:_perfQ3
echo   Win32PrioritySeparation ^(processor scheduling^):
echo     1.  42 ^(0x2A: short FIXED quantum, the classic "42" tweak. The Windows dialog shows
echo             it as "background services": a fixed quantum treats all apps equally. OK in
echo             that dialog writes its own 24 over 42, so close it with Cancel.^)
echo     2.  38 ^(0x26: short VARIABLE quantum, strong foreground boost - the value the
echo             Windows "Programs" radio writes.^)
echo     3.  2  ^(the Windows default - switches back from 42 or 38; the exact value you
echo             had before is in its .reg backup^)
echo     N.  Leave unchanged
call :Pick N
set "_q3=!sel!"
call :_perfRec 10 88 "Win32PrioritySeparation (processor scheduling)" 1 "42, short fixed quantum" 2 "38, short variable quantum" 3 "2, the Windows default"
if /i "!_q3!"=="S" call :YnSkip
if defined _ynskip goto _perfEnd
if "!_q3!"=="1" call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl" "Win32PrioritySeparation" REG_DWORD 42 "Win32PrioritySeparation = 42 (0x2A, short fixed quantum)"
if "!_q3!"=="2" call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl" "Win32PrioritySeparation" REG_DWORD 38 "Win32PrioritySeparation = 38 (0x26, short variable quantum, foreground)"
if "!_q3!"=="3" call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl" "Win32PrioritySeparation" REG_DWORD 2 "Win32PrioritySeparation default (2)"

:_perfQ4
call :DesktopAdvisory
echo     LargeSystemCache=1 keeps more files cached in RAM. Big fps gain seen on an 8 GB HDD
echo     laptop with integrated graphics; little on SSDs; can hurt when a game fills RAM.
rem  Its 0 is a value, so the row is never labelled Back or Cancel: Esc, which picks such a 0, must not write it.
echo   LargeSystemCache:
echo     1.  On
echo     0.  Windows default ^(Windows' own value^)
echo     N.  Leave unchanged
call :Pick N
set "_q4=!sel!"
call :_perfRec 5 45 "LargeSystemCache" 1 "on" 0 "0, the Windows default" Y "on"
if /i "!_q4!"=="S" call :YnSkip
if defined _ynskip goto _perfEnd
if /i "!_q4!"=="Y" set "_q4=1"
if "!_q4!"=="1" call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" "LargeSystemCache" REG_DWORD 1 "LargeSystemCache on"
if "!_q4!"=="0" call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" "LargeSystemCache" REG_DWORD 0 "LargeSystemCache back to 0 (Windows default)"
set "_askQ=  Disable Windows Game Mode (contested; some titles run smoother without it)? (Y/N): "
call :Ask _q5
if /i "!_q5!"=="S" call :YnSkip
if defined _ynskip goto _perfEnd
if /i "!_q5!"=="Y" call :SafeRegAdd "HKCU\Software\Microsoft\GameBar" "AutoGameModeEnabled" REG_DWORD 0 "Game Mode off"
if /i "!_q5!"=="Y" call :SafeRegAdd "HKCU\Software\Microsoft\GameBar" "AllowAutoGameMode" REG_DWORD 0 "Auto Game Mode off"
echo     Recording is already off from the core pass - this is the overlay chrome.
echo     It does not uninstall Xbox.
set "_askQ=  Disable Game Bar / Xbox Game Bar overlay leftovers? (Y/N): "
call :Ask _q12
if /i "!_q12!"=="S" call :YnSkip
if defined _ynskip goto _perfEnd
if /i "!_q12!"=="Y" call :DoGameBarOff
echo     Raw 1:1 mouse movement. Takes effect after you sign out and back in.
set "_askQ=  Disable mouse acceleration / Enhance pointer precision? (Y/N): "
call :Ask _q6
if /i "!_q6!"=="S" call :YnSkip
if defined _ynskip goto _perfEnd
if /i "!_q6!"=="Y" call :SafeRegAdd "HKCU\Control Panel\Mouse" "MouseSpeed" REG_SZ 0 "Mouse acceleration off"
if /i "!_q6!"=="Y" call :SafeRegAdd "HKCU\Control Panel\Mouse" "MouseThreshold1" REG_SZ 0 "Mouse accel threshold1 off"
if /i "!_q6!"=="Y" call :SafeRegAdd "HKCU\Control Panel\Mouse" "MouseThreshold2" REG_SZ 0 "Mouse accel threshold2 off"

:_perfQ15
rem  Asked only where Windows has the background Raw Input throttle: :RawInputIntro explains the
rem  choice and prints its rows there, and elsewhere says why not and returns 1, which leaves _rawOk unset.
set "_rawOk="
call :RawInputIntro && set "_rawOk=1"
if defined _rawOk call :Pick N
if defined _rawOk set "_q15=!sel!"
if defined _rawOk call :_perfRec 5 26 "Background mouse input" 1 "every 20 ms" 2 "the Windows default"
if /i "!_q15!"=="S" call :YnSkip
if defined _ynskip goto _perfEnd
if "!_q15!"=="1" call :DoRawInputThrottle
if "!_q15!"=="2" call :RawInputDefault
set "_askQ=  Show file extensions in Explorer (safer, see real file types)? (Y/N): "
call :Ask _q7
if /i "!_q7!"=="S" call :YnSkip
if defined _ynskip goto _perfEnd
if /i "!_q7!"=="Y" call :SafeRegAdd "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "HideFileExt" REG_DWORD 0 "Show file extensions"
echo     Stops Windows auto-deleting temp files and the recycle bin.
echo     Cleanup does the same thing on demand instead.
set "_askQ=  Turn off Storage Sense? (Y/N): "
call :Ask _q8
if /i "!_q8!"=="S" call :YnSkip
if defined _ynskip goto _perfEnd
rem  Machine policy only: AllowStorageSenseGlobal is device scope, so an HKCU copy does nothing.
if /i "!_q8!"=="Y" call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\StorageSense" "AllowStorageSenseGlobal" REG_DWORD 0 "Storage Sense off (policy)"
echo     Windows Search indexes your libraries and desktop unless Enhanced search is on; to switch it
echo     back, open Settings, search for "Searching Windows" and set Find my files to Classic.
echo     Windows applies visual effects only from its own dialog: pick "Adjust for best performance".
set "_qv="
set "_askQ=  Open the Visual Effects dialog now? (Y/N): "
call :Ask _qv
if /i "!_qv!"=="S" call :YnSkip
if defined _ynskip goto _perfEnd
if /i "!_qv!"=="Y" start "" "%SystemRoot%\System32\SystemPropertiesPerformance.exe"
call :DetectSysDisk
call :DiskAdvisory
echo     Less background disk and CPU on an SSD.
echo     Keep it ON for a mechanical HDD.
set "_askQ=  Disable SysMain / Superfetch? (Y/N): "
call :Ask _q10
if /i "!_q10!"=="S" call :YnSkip
if defined _ynskip goto _perfEnd
if /i "!_q10!"=="Y" call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Services\SysMain" "Start" REG_DWORD 4 "SysMain (Superfetch) disabled"
if /i "!_q10!"=="Y" call :Run "sc stop SysMain"
echo     A diagnostic that names each startup step, so you can SEE what is slow.
echo     It is not a speed-up itself.
set "_q11=" & set "_askQ=  Show verbose boot/logon messages? (Y/N): " & call :Ask _q11
if /i "!_q11!"=="S" call :YnSkip
if defined _ynskip goto _perfEnd
if /i "!_q11!"=="Y" call :SafeRegAdd "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" "verbosestatus" REG_DWORD 1 "Verbose startup/logon status messages" && call :VerboseStatusNote
echo     Shift five times, a held right Shift or a held Num Lock opens an accessibility
echo     prompt - and pulls you out of a game. The features stay in Settings.
set "_q13=" & set "_askQ=  Turn off the Sticky / Filter / Toggle Keys shortcut pop-ups? (Y/N): " & call :Ask _q13
if /i "!_q13!"=="S" call :YnSkip
if defined _ynskip goto _perfEnd
if /i "!_q13!"=="Y" call :AccessKeysOff

:_perfEnd
call :PageWipeAsk
call :Summary "Performance tweaks applied."
call :Pause
goto MainMenu

:DoPerformanceCore
call :SafeRegAdd "HKCU\System\GameConfigStore" "GameDVR_Enabled" REG_DWORD 0 "GameDVR off"
rem  GameDVR_FSEBehaviorMode is not written: undocumented, and on its own not the fullscreen-optimizations switch.
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR" "AllowGameDVR" REG_DWORD 0 "GameDVR off (policy)"
rem  Of the Games task's values only Scheduling Category acts: Microsoft documents GPU Priority and
rem  SFIO Priority as unused, and Priority as read as 2 once the category is High.
call :SafeRegAdd "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games" "Scheduling Category" REG_SZ High "Games scheduling High"
call :SafeRegAdd "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize" "StartupDelayInMSec" REG_DWORD 0 "No startup delay"
call :SafeRegAdd "HKCU\Control Panel\Desktop" "MenuShowDelay" REG_SZ 50 "Menu show delay 50ms"
call :SafeRegAdd "HKCU\Control Panel\Desktop" "AutoEndTasks" REG_SZ 1 "Auto-end hung tasks"
call :SafeRegAdd "HKCU\Control Panel\Desktop" "WaitToKillAppTimeout" REG_SZ 5000 "WaitToKill app 5s"
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control" "WaitToKillServiceTimeout" REG_SZ 5000 "WaitToKill service 5s"
rem  No VisualFXSetting: it only records which radio button the Visual Effects dialog last showed;
rem  the dialog itself applies the effects. The Performance screen offers to open the dialog.
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\FileSystem" "LongPathsEnabled" REG_DWORD 1 "Enable long paths"
call :SafeRegAdd "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "LaunchTo" REG_DWORD 1 "Explorer opens This PC"
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\54533251-82be-4824-96c1-47b60b740d00\0cc5b647-c1df-4637-891a-dec35c318583" "Attributes" REG_DWORD 0 "Unhide core-parking min cores"
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\54533251-82be-4824-96c1-47b60b740d00\3b04d4fd-1cc7-4f23-ab1c-d1337819c4bb" "Attributes" REG_DWORD 0 "Unhide allow-throttle-states option"
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\54533251-82be-4824-96c1-47b60b740d00\ea062031-0e34-4ff1-9b6d-eb1059334028" "Attributes" REG_DWORD 0 "Unhide core-parking max cores"
goto :eof

:PageWipeAsk
if defined _ynskip goto :eof
rem  The one page-file setting sincript may change, and only to the Windows default (0). Asked
rem  only while it is a DWORD 1. Microsoft: no restart needed; a security policy may set it back.
rem  The policy note follows only a write that worked: :SafeRegAdd exits 1 on a failure.
set "_pwv="
for /f "tokens=1-3" %%a in ('reg query "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" /v ClearPageFileAtShutdown 2^>nul') do if /i "%%a"=="ClearPageFileAtShutdown" if /i "%%b"=="REG_DWORD" set "_pwv=%%c"
if /i not "!_pwv!"=="0x1" goto :eof
echo     Windows wipes the page file at every shutdown, which can add minutes to it. The wipe keeps
echo     what was in memory off a drive someone takes out of the PC while it is off; with BitLocker
echo     on, the page file is encrypted there anyway. It takes effect without a restart.
set "_q14=" & set "_askQ=  Stop wiping the page file at shutdown (the Windows default)? (Y/N): " & call :Ask _q14
if /i "!_q14!"=="S" call :YnSkip
if /i not "!_q14!"=="Y" goto :eof
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" "ClearPageFileAtShutdown" REG_DWORD 0 "Page file no longer wiped at shutdown" || goto :eof
echo     If a security policy sets it ^(secpol.msc, or a work or school policy^), Windows may
echo     write the 1 back; change it there.
goto :eof

:AccessKeysOff
rem  Clears only the shortcut bit (0x4, *_HOTKEYACTIVE in the Win32 STICKYKEYS / FILTERKEYS /
rem  TOGGLEKEYS flags) of each Flags value, so every other choice stays. Next sign-in applies it.
set "_akdid="
call :_akOne "StickyKeys" "Sticky Keys"
call :_akOne "Keyboard Response" "Filter Keys"
call :_akOne "ToggleKeys" "Toggle Keys"
if defined _akdid echo     The shortcut pop-ups stop after you sign out and back in.
goto :eof

:_akOne
rem  %1 = key under HKCU\Control Panel\Accessibility, %2 = its name on screen.
set "_akk=HKCU\Control Panel\Accessibility\%~1"
set "_akn=%~2"
set "_akv="
for /f "tokens=1,2,*" %%a in ('reg query "!_akk!" /v Flags 2^>nul') do if /i "%%a"=="Flags" if /i "%%b"=="REG_SZ" set "_akv=%%c"
set "_akbad="
if not defined _akv set "_akbad=1"
if defined _akv for /f "eol=0 delims=0123456789" %%x in ("!_akv!") do set "_akbad=1"
if defined _akv if not "!_akv:~6!"=="" set "_akbad=1"
if defined _akv if "!_akv:~0,1!"=="0" if not "!_akv:~1!"=="" set "_akbad=1"
if defined _akbad echo   [SKIP] !_akn!: its Flags value could not be read - left alone.
if defined _akbad goto :eof
set /a "_akx=_akv & 4, _aky=_akv & ~4"
if "!_akx!"=="0" echo   [SKIP] !_akn!: the shortcut is already off.
if "!_akx!"=="0" goto :eof
call :SafeRegAdd "!_akk!" "Flags" REG_SZ !_aky! "!_akn! shortcut off (Flags !_akv! to !_aky!)" && set "_akdid=1"
goto :eof

:YnSkip
rem  S at a Y/N question: the rest of this screen is answered N. Said once.
if defined _ynsaid goto :eof
set "_ynsaid=1"
set "_ynskip=1"
echo   Skipped the rest.
goto :eof

:_perfRec
rem  A Performance choice once answered (round 7, decision L3(a)): its heading, rows and Choose: line (%1 lines)
rem  are taken back and one line records the choice, so no row of it is left in the window when the next pick
rem  round starts (R4). %2 is the narrowest window, in columns, in which none of those lines wraps (the widest one
rem  plus one), %3 the heading, then up to three pairs of a row's answer and what it does; the answer is sel, the
rem  pick that has just answered. Only while the click helper could serve a round (_PK; round 7's part 4c): with
rem  redirected input, SINCRIPT_NOMOUSE or the helper gone no row can be clicked, and a redirected set /p ends its
rem  line with no line break, so the move would take back the line above the choice. And only with VT.
if not defined _uiesc goto :eof
if not defined _PK goto :eof
set "_pqr=left unchanged"
if /i "!sel!"=="S" set "_pqr=skipped, with the rest"
if not "%~4"=="" if /i "!sel!"=="%~4" set "_pqr=%~5"
if not "%~6"=="" if /i "!sel!"=="%~6" set "_pqr=%~7"
if not "%~8"=="" if /i "!sel!"=="%~8" set "_pqr=%~9"
set /a _pqn+=1
set "_pqh!_pqn!=  %~3: !_pqr!"
rem  The move goes up by screen rows, and a line that wraps takes more than one (part 4c): the window's width is
rem  read now, and only where it is %2 or more, and the answer typed after Choose: (8 cells) is at most
rem  (width - 9) / 8 characters (eight cells each at most, a tab), is the count of lines the count of rows.
rem  Elsewhere, and when the width cannot be read, the screen is cleared and the records so far are printed
rem  again, which cannot miss.
call :_perfCols
set "_pqcls=1"
set /a _pqm=0
if defined _pqw if !_pqw! GEQ %~2 set "_pqcls="
if defined _pqw set /a "_pqm=(_pqw-9)/8"
if defined sel if not "!sel:~%_pqm%!"=="" set "_pqcls=1"
if defined _pqcls goto _perfRecCls
<nul set /p "=!_uiesc![%~1F!_uiesc![0J"
echo   %~3: !_pqr!
goto :eof
:_perfRecCls
cls
echo  PERFORMANCE TWEAKS, the optional knobs so far:
echo   S at any question skips the rest.
for /l %%i in (1,1,!_pqn!) do echo !_pqh%%i!
rem  The clear took the [FAIL] lines of what was applied before it off the screen, which :Summary points to as
rem  "above" (round 7's part 5): say so, and where they still are. The log holds a FAIL line for each (FAIL backup,
rem  FAIL regadd); it is named only where it exists (round 7's part 6): without a backup folder none can be written.
if not defined _FAILS goto :eof
if "!_FAILS!"=="0" goto :eof
if exist "!LOGFILE!" echo   !_FAILS! change(s) so far could NOT be applied: the log in the backup folder has a FAIL line for each.
if not exist "!LOGFILE!" echo   !_FAILS! change(s) so far could NOT be applied, and no log could be written to say which.
goto :eof

:_perfCols
rem  The console's width in columns, for :_perfRec (round 7's part 4c): mode con lists the line count first, then the
rem  columns, so the value right after the first all-digit value after a colon is it, and it is used only when it is
rem  all digits too (round 7's part 6). Values before the line count that are not all digits are passed over (round 7's
rem  part 5: a header that carries text after its colon, as a translated one may, would otherwise make the line count
rem  the width), and a Columns value that is not all digits leaves the width empty, so the screen clears: the value
rem  after it (the keyboard rate) is never taken for the width. Empty when not read.
set "_pqw="
set "_pqk=0"
for /f "tokens=1,* delims=:" %%a in ('mode con 2^>nul') do for /f "tokens=1" %%c in ("%%b") do (
    set "_pqv=%%c"
    for /f "delims=0123456789" %%d in ("%%c") do set "_pqv="
    if !_pqk!==1 if defined _pqv set "_pqw=%%c"
    if !_pqk!==1 set "_pqk=2"
    if !_pqk!==0 if defined _pqv set "_pqk=1"
)
goto :eof
rem =====================================================================================
rem  ACTION: Privacy
rem =====================================================================================
:Privacy
rem  One telemetry undo file per visit, so a second pass does not bury the first capture.
set "_TLBAK_FILE="
cls
call :Logo
echo =====================================  PRIVACY ^& TELEMETRY  ======================================
echo  Turns off diagnostic telemetry and CEIP (by policy), advertising ID, suggested apps,
echo  feedback, activity and location. Stops DiagTrack and dmwappushservice. Quiets the
echo  Widgets feed and Start app-launch tracking.
echo  OneDrive, Recall and the diagnostics services are separate questions.
echo --------------------------------------------------------------------------------------------------
echo  Notes: Home/Pro keep Basic (1). Enterprise and Education honor 0. Stopping DiagTrack
echo  stops Xbox achievement sync and the Feedback Hub. On a work or school PC, leave this action alone.
echo ==================================================================================================
set "_c="
echo   S at any question skips the rest.
set "_ynskip=" & set "_ynsaid="
set "_askQ=Apply privacy / telemetry hardening? (Y/N): "
call :Ask _c
if /i "!_c!"=="S" call :YnSkip
if /i not "!_c!"=="Y" goto MainMenu
set "_FAILS=0" & set "_RUNTRACK=1"
call :DoPrivacyCore
echo   Per-user sync services: disables their six templates and stops the copies running now. It
echo   first lists what else needs them and writes an undo file ^(Backups ^& status ^> 9^).
call :MgmtAdvisory
set "_svc="
set "_askQ=Also disable per-user sync services (breaks Mail/Calendar/People sync)? (Y/N): "
call :Ask _svc
if /i "!_svc!"=="S" call :YnSkip
if defined _ynskip goto _privSum
if /i not "!_svc!"=="Y" goto _privSvcDone
rem  :SvcGroupOff refuses what Windows needs, lists dependents, writes the Services_*.bat undo file,
rem  then runs sc config and sc stop: a Start=4 write alone left them running until a restart.
rem  S: S at its dependency question skips the rest of this screen too.
set "_psvList=CDPUserSvc|OneSyncSvc|PimIndexMaintenanceSvc|UnistoreSvc|UserDataSvc|MessagingService"
call :SvcGroupOff _psvList "Per-user sync services" S
if defined _ynskip goto _privSum

:_privSvcDone
set "_dgs="
echo   Visual Studio's Diagnostic Tools and profiler need the Diagnostics Hub collector, and some
echo   Get Help troubleshooters run on the Diagnostic Execution Service. Both start only on demand.
set "_askQ=Also disable the Diagnostic Execution Service and the Diagnostics Hub? (Y/N): "
call :Ask _dgs
if /i "!_dgs!"=="S" call :YnSkip
if defined _ynskip goto _privSum
if /i "!_dgs!"=="Y" call :DoDiagSvcOff
set "_fw="
echo   Belt-and-braces: keeps it blocked if an update re-enables the service.
set "_askQ=Also block the telemetry service in Windows Firewall? (Y/N): "
call :Ask _fw
if /i "!_fw!"=="S" call :YnSkip
if defined _ynskip goto _privSum
if /i "!_fw!"=="Y" call :DiagTrackFirewall
set "_edge="
echo   Edge no longer starts at sign-in or runs when closed: extensions and web-app notifications
echo   stop then. A profile signed in with a Microsoft account keeps its sidebar and shopping.
set "_askQ=Also reduce Edge nudges and turn off Startup Boost and background mode? (Y/N): "
call :Ask _edge
if /i "!_edge!"=="S" call :YnSkip
if defined _ynskip goto _privSum
if /i "!_edge!"=="Y" call :DoEdgeNudgesOff
set "_od="
echo   This STOPS OneDrive syncing entirely - not just its telemetry.
set "_askQ=Also block OneDrive file sync by policy? (Y/N): "
call :Ask _od
if /i "!_od!"=="S" call :YnSkip
if defined _ynskip goto _privSum
if /i "!_od!"=="Y" call :DoOneDriveSyncOff
set "_rcl="
echo   Recall exists only on Copilot+ PCs. Turning it off by policy DELETES every snapshot it has
echo   saved and removes Recall after a restart. Undo restores the policy, not the snapshots.
set "_askQ=Also turn off Recall by policy? (Y/N): "
call :Ask _rcl
if /i "!_rcl!"=="S" call :YnSkip
if defined _ynskip goto _privSum
if /i "!_rcl!"=="Y" call :DoRecallOff
set "_clip="
echo   Clipboard sync sends what you copy through Microsoft's cloud to your other devices.
echo   Both choices below are policies, which Microsoft documents for Pro and higher editions.
set "_askQ=Also stop clipboard sync across your devices (Win+V history stays)? (Y/N): "
call :Ask _clip
if /i "!_clip!"=="S" call :YnSkip
if defined _ynskip goto _privSum
if /i "!_clip!"=="Y" call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\System" "AllowCrossDeviceClipboard" REG_DWORD 0 "Clipboard sync across devices off (policy)"
set "_cliph="
set "_askQ=Also turn off clipboard history (Win+V) altogether? (Y/N): "
call :Ask _cliph
if /i "!_cliph!"=="S" call :YnSkip
if defined _ynskip goto _privSum
if /i "!_cliph!"=="Y" call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\System" "AllowClipboardHistory" REG_DWORD 0 "Clipboard history off (policy)"

:_privSum
call :Summary "Privacy tweaks applied."
call :Pause
goto MainMenu

:DoPrivacyCore
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection" "AllowTelemetry" REG_DWORD 0 "Diagnostic telemetry (policy)"
call :SafeRegAdd "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection" "AllowTelemetry" REG_DWORD 0 "Diagnostic telemetry (HKLM)"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat" "AITEnable" REG_DWORD 0 "App inventory off"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat" "DisableInventory" REG_DWORD 1 "Inventory collection off"
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\AdvertisingInfo" "Enabled" REG_DWORD 0 "Advertising ID off"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo" "DisabledByGroupPolicy" REG_DWORD 1 "Advertising ID off (policy)"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent" "DisableWindowsConsumerFeatures" REG_DWORD 1 "Suggested apps off (policy, Enterprise/Education only)"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Dsh" "AllowNewsAndInterests" REG_DWORD 0 "Widgets / News and Interests off"
rem  Windows 10's News and interests has its own policy; the Dsh one above is Windows 11's Widgets.
if defined WIN_BUILD if !WIN_BUILD! LSS 22000 call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds" "EnableFeeds" REG_DWORD 0 "News and interests off (Windows 10 policy)"
rem  Unverified: no ADMX defines this value; kept because it is harmless, and labelled so.
call :SafeRegAdd "HKCU\SOFTWARE\Policies\Microsoft\Windows\CloudContent" "DisableWindowsSpotlightOnLockScreen" REG_DWORD 1 "Windows Spotlight on lock screen off (unverified)"
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SystemPaneSuggestionsEnabled" REG_DWORD 0 "Start suggestions off"
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-338389Enabled" REG_DWORD 0 "Tips/tricks off"
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-338387Enabled" REG_DWORD 0 "Get tips/suggestions off"
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-338393Enabled" REG_DWORD 0 "Content Delivery 338393 off"
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-353694Enabled" REG_DWORD 0 "Content Delivery 353694 off"
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-353696Enabled" REG_DWORD 0 "Content Delivery 353696 off"
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SilentInstalledAppsEnabled" REG_DWORD 0 "Silent app install off"
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SoftLandingEnabled" REG_DWORD 0 "Soft Landing tips off"
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "PreInstalledAppsEnabled" REG_DWORD 0 "Preinstalled app suggestions off"
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "OemPreInstalledAppsEnabled" REG_DWORD 0 "OEM preinstalled app suggestions off"
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "RotatingLockScreenEnabled" REG_DWORD 0 "Rotating lock screen off"
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "RotatingLockScreenOverlayEnabled" REG_DWORD 0 "Lock screen overlay fun facts off"
call :SafeRegAdd "HKCU\SOFTWARE\Policies\Microsoft\Windows\Explorer" "DisableSearchBoxSuggestions" REG_DWORD 1 "Search box suggestions off (user policy)"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer" "DisableSearchBoxSuggestions" REG_DWORD 1 "Search box suggestions off (machine copy of a user policy)"
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Privacy" "TailoredExperiencesWithDiagnosticDataEnabled" REG_DWORD 0 "Tailored experiences off"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent" "DisableTailoredExperiencesWithDiagnosticData" REG_DWORD 1 "Tailored experiences off (machine copy of a user policy)"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search" "AllowCortana" REG_DWORD 0 "Cortana off"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search" "DisableWebSearch" REG_DWORD 1 "Web search in Start off"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search" "ConnectedSearchUseWeb" REG_DWORD 0 "Connected web search off (policy, Enterprise/Education only)"
call :SafeRegAdd "HKCU\Software\Microsoft\Windows\CurrentVersion\Search" "BingSearchEnabled" REG_DWORD 0 "Bing in search off"
call :SafeRegAdd "HKCU\Software\Microsoft\Siuf\Rules" "NumberOfSIUFInPeriod" REG_DWORD 0 "Feedback prompts off"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection" "DoNotShowFeedbackNotifications" REG_DWORD 1 "Feedback notifications off"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\System" "EnableActivityFeed" REG_DWORD 0 "Activity feed off"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\System" "PublishUserActivities" REG_DWORD 0 "Activity history publish off"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\System" "UploadUserActivities" REG_DWORD 0 "Activity history upload off"
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "Start_TrackProgs" REG_DWORD 0 "App-launch tracking off"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors" "DisableLocation" REG_DWORD 1 "Location off"
rem  --- Windows AI - policy off, reversible. Recall is :DoRecallOff, opt-in: it deletes snapshots. ---
rem  TurnOffWindowsCopilot is the legacy sidebar's user policy. Microsoft documents no machine
rem  policy for it, and it does not remove or block the Copilot app that replaced the sidebar.
call :SafeRegAdd "HKCU\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot" "TurnOffWindowsCopilot" REG_DWORD 1 "Legacy Copilot sidebar off (user policy; the Copilot app stays)"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI" "DisableClickToDo" REG_DWORD 1 "Click to Do off"
rem  --- inking / typing / speech personalization off ---
rem  The HKLM AllowInputPersonalization policy is "Allow users to enable online speech recognition".
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\InputPersonalization" "AllowInputPersonalization" REG_DWORD 0 "Online speech recognition off (policy)"
call :SafeRegAdd "HKCU\Software\Microsoft\InputPersonalization" "RestrictImplicitTextCollection" REG_DWORD 1 "Implicit text collection off"
call :SafeRegAdd "HKCU\Software\Microsoft\InputPersonalization" "RestrictImplicitInkCollection" REG_DWORD 1 "Implicit ink collection off"
call :SafeRegAdd "HKCU\Software\Microsoft\InputPersonalization\TrainedDataStore" "HarvestContacts" REG_DWORD 0 "Contact harvesting off"
call :SafeRegAdd "HKCU\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy" "HasAccepted" REG_DWORD 0 "Online speech recognition off"
rem  Capture first: sc config and schtasks leave no .reg, so :TelemetryBackup writes the undo.
call :TelemetryBackup
call :Run "sc config DiagTrack start= disabled"
call :Run "sc stop DiagTrack"
call :Run "sc config dmwappushservice start= disabled"
call :Run "sc stop dmwappushservice"
rem  The tasks go by full path through :DisableTelemetryTasks, which reports found / disabled /
rem  checked and counts a task this build lacks (24H2 dropped the CEIP ones) as not on this build.
call :DisableTelemetryTasks
rem  --- CEIP and feedback. CEIPEnable=0 is the documented "Turn off Windows Customer Experience
rem  Improvement Program" policy (ICM.admx). NumberOfSIUFInPeriod=0 is written above.
rem  PeriodInNanoSeconds is left alone: Windows stores it as a REG_QWORD, which these backups
rem  cannot hold, and a count of 0 starts no prompt. ---
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\SQMClient\Windows" "CEIPEnable" REG_DWORD 0 "CEIP off (policy, Pro and higher)"
rem  --- The rest of Start/lock Content Delivery and Spotlight. 310093 is the welcome experience
rem  after updates and 338388 suggestions in Start, both live on Windows 11; the six others exist on
rem  Windows 10 only. RemediationRequired is Content Delivery's own state, not a setting: not written. ---
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "ContentDeliveryAllowed" REG_DWORD 0 "Content Delivery master switch off"
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContentEnabled" REG_DWORD 0 "Subscribed suggestions off"
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-310093Enabled" REG_DWORD 0 "Welcome experience after updates off"
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-338388Enabled" REG_DWORD 0 "Suggestions in Start off (Content Delivery 338388)"
if defined WIN_BUILD if !WIN_BUILD! LSS 22000 for %%v in (314559 280815 314563 280810 280811 202914) do call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-%%vEnabled" REG_DWORD 0 "Content Delivery %%v off (Windows 10)"
rem  Editions from Microsoft's Experience policy CSP: Enterprise and Education (IoT Enterprise too)
rem  honour these; Pro honours only the third-party one.
call :SafeRegAdd "HKCU\SOFTWARE\Policies\Microsoft\Windows\CloudContent" "DisableWindowsSpotlightFeatures" REG_DWORD 1 "All Spotlight features off (user policy, Enterprise/Education only)"
call :SafeRegAdd "HKCU\SOFTWARE\Policies\Microsoft\Windows\CloudContent" "DisableWindowsSpotlightWindowsWelcomeExperience" REG_DWORD 1 "Spotlight welcome experience off (user policy, Enterprise/Education only)"
call :SafeRegAdd "HKCU\SOFTWARE\Policies\Microsoft\Windows\CloudContent" "DisableWindowsSpotlightOnActionCenter" REG_DWORD 1 "Spotlight in notifications off (user policy, Enterprise/Education only)"
call :SafeRegAdd "HKCU\SOFTWARE\Policies\Microsoft\Windows\CloudContent" "DisableWindowsSpotlightOnSettings" REG_DWORD 1 "Spotlight in Settings off (user policy, Enterprise/Education only)"
call :SafeRegAdd "HKCU\SOFTWARE\Policies\Microsoft\Windows\CloudContent" "DisableThirdPartySuggestions" REG_DWORD 1 "Third-party Spotlight suggestions off (user policy, Pro and higher)"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent" "DisableSoftLanding" REG_DWORD 1 "Windows tips off (policy, Enterprise/Education only)"
call :SafeRegAdd "HKCU\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement" "ScoobeSystemSettingEnabled" REG_DWORD 0 "Finish-setting-up suggestions off"
call :SafeRegAdd "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel" "{2cc5ca98-6485-489a-920e-b3e88a6ccce3}" REG_DWORD 1 "Learn about this picture desktop icon hidden"
goto :eof
rem =====================================================================================
rem  ACTION: Power plan
rem =====================================================================================
:Power
cls
call :Logo
echo ==========================================  POWER PLAN  ==========================================
echo  Pick a power plan below, then optionally set monitor/standby/disk sleep timeouts to never.
echo  Ultimate Performance is the aggressive one, best kept for a plugged-in desktop.
echo  To return to exactly the plan you had: Backups ^& status ^> Revert power settings.
echo  Declining the plan switch does NOT end here: every other change on this screen still
echo  applies to the plan you are already on.
echo --------------------------------------------------------------------------------------------------
echo  Your current plan:
for /f "tokens=*" %%i in ('powercfg /getactivescheme') do echo    %%i
echo ==================================================================================================
call :LaptopAdvisory
rem  Warning-only, changes no default: sustained max clocks can break a stable laptop undervolt.
if /i "%MACHINE%"=="laptop" echo   [ADVISORY] Option 1 especially: if you run an undervolt ^(ThrottleStop / XTU / vendor tuning^),
if /i "%MACHINE%"=="laptop" echo              sustained max clocks are where an otherwise-stable undervolt fails ^(BSOD^), and
if /i "%MACHINE%"=="laptop" echo              the CPU reports it as an uncorrectable machine check.
echo.
echo   Power plan:
echo     1.  Ultimate Performance  ^(workstation plan. Pins the minimum processor state at
echo             100%%, disables core parking and PCIe link power management: max clocks, no
echo             idle states. Windows hides this plan on battery-powered machines.^)
echo     2.  High Performance      ^(the long-standing fast plan; still parks cores and
echo             still lets PCIe links idle - the safer of the two^)
echo     3.  Balanced              ^(the Windows default - switches back from 1 or 2^)
echo     N.  Leave the plan alone  ^(you can still apply the individual items below^)
rem  Rows since round 7, asked through :Pick with N as Enter's default, what Enter alone meant at the typed prompt.
set "_c="
call :Pick N
set "_c=!sel!"
set "_PWPLAN="
if "!_c!"=="1" set "_PWPLAN=ultimate"
if "!_c!"=="2" set "_PWPLAN=high"
if "!_c!"=="3" set "_PWPLAN=balanced"
if defined _PWPLAN goto _pwApply
rem  Only the plan switch is plan-level; the rest acts on the active scheme, so still offer it.
set "_c2="
set "_askQ=Apply individual power changes to your CURRENT plan instead? (Y/N): "
call :Ask _c2
if /i not "!_c2!"=="Y" goto MainMenu

:_pwApply
rem  One undo file per visit, not per routine: :DoPowerCore calls both halves.
set "_PWBAK_FILE=" & set "_PWBAKFAIL="
rem  _PWHBOFF: set below when hibernation is turned off with no capture landed on this visit.
set "_PWHBOFF="
set "_FAILS=0" & set "_RUNTRACK=1"
if defined _PWPLAN call :DoPowerPlanSwitch
rem  The never-sleep timeouts are asked for on every path, a plan pick included: picking a plan
rem  is not a yes to them. Presets and the command line keep power=1 = plan + timeouts.
set "_tmo="
echo   Costs battery on a laptop: the -dc values are the on-battery ones.
set "_askQ=Set monitor / standby / disk timeouts to NEVER, plugged in and on battery? (Y/N): "
call :Ask _tmo
if /i "!_tmo!"=="Y" call :DoPowerTimeouts

:_pwOptional
set "_hb="
if /i "%MACHINE%"=="laptop" (
    echo   [ADVISORY] On a laptop this also stops Windows hibernating a sleeping PC before the battery
    echo              runs out: a laptop left asleep can then lose its open work when the battery empties.
)
echo   It goes into the power undo file first ^(Backups ^& status ^> Revert power settings^).
set "_askQ=Also disable hibernation (frees disk space, removes Fast Startup)? (Y/N): "
call :Ask _hb
rem  Capture first: :PowerBackup records hibernation so its undo file can turn it back on.
if /i "!_hb!"=="Y" call :PowerBackup
if /i "!_hb!"=="Y" call :Run "powercfg /hibernate off"
rem  No capture landed: _PWHBOFF makes a retried capture call the earlier state unknown.
if /i "!_hb!"=="Y" if not defined _PWBAK_FILE set "_PWHBOFF=1"
set "_mp="
echo   The CPU idles to save power, with no FPS loss.
echo   Undo: Backups ^& status ^> Revert power settings, or Windows Power Options.
set "_askQ=Set minimum processor state to 5%%? (Y/N): "
call :Ask _mp
if /i "!_mp!"=="Y" call :SetMinProcState
set "_pwt="
echo   Background apps then run at full speed - more heat, more battery drain.
set "_askQ=Also disable CPU power throttling? (Y/N): "
call :Ask _pwt
if /i "!_pwt!"=="Y" call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling" "PowerThrottlingOff" REG_DWORD 1 "CPU power throttling off"
set "_usb="
echo   USB devices then stay powered while plugged in, which can cure mouse or audio dropouts.
echo   Microsoft advises keeping selective suspend on; on battery Windows still uses it.
set "_askQ=Turn off USB selective suspend on AC power, for the active plan? (Y/N): "
call :Ask _usb
if /i "!_usb!"=="Y" call :UsbSuspendOffAc
rem  Declining every question changed nothing, so it must not end in "[OK] ... applied".
if not defined _PWPLAN if /i not "!_tmo!"=="Y" if /i not "!_hb!"=="Y" if /i not "!_mp!"=="Y" if /i not "!_pwt!"=="Y" if /i not "!_usb!"=="Y" goto _pwNone
call :Summary "Power settings applied."
call :Pause
goto MainMenu

:_pwNone
echo [SKIP] Nothing was chosen - no power setting was changed.
set "_RUNTRACK="
call :Pause
goto MainMenu

:DoPowerCore
rem  Aggregate for presets and the recommended set: switch the plan and set the timeouts.
call :DoPowerPlanSwitch
rem  /plan:balanced means put it back, so it skips the never-sleep timeouts.
if /i not "%_PWPLAN%"=="balanced" call :DoPowerTimeouts
goto :eof

:DoPowerPlanSwitch
rem  The only part that changes which scheme is active; everything else tunes the active one.
call :PowerBackup
rem  _PWPLAN = ultimate, high or balanced; unset means ultimate, as presets and the recommended
rem  set expect. Resolve into _pwsel and never write back: _PWPLAN is an input.
set "_pwsel=%_PWPLAN%"
if not defined _pwsel set "_pwsel=ultimate"
if /i "%_pwsel%"=="balanced" goto _pwPlanBalanced
if /i "%_pwsel%"=="high" goto _pwPlanHigh
call :Log "Power plan -> Ultimate (fallback High)"
rem  Duplicate Ultimate onto its canonical GUID so re-runs do not pile up unused clones.
powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 e9a42b02-d5df-448d-aa00-03f14749eb61 >nul 2>&1
powercfg /setactive e9a42b02-d5df-448d-aa00-03f14749eb61 >nul 2>&1
set "_pwswrc=%errorlevel%"
if "%_pwswrc%"=="0" goto :eof
rem  Ultimate could not be activated, so fall back to High Performance and say so.
powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c >nul 2>&1
set "_pwswrc=%errorlevel%"
if not "%_pwswrc%"=="0" call :_pwSwitchFailed "Ultimate Performance (and the High Performance fallback)"
if not "%_pwswrc%"=="0" goto :eof
echo   [WARN] Ultimate Performance could not be activated here, so High Performance was
echo          activated instead.
call :Log "Power plan: Ultimate unavailable - High Performance activated instead"
goto :eof

:_pwPlanHigh
rem  No -duplicatescheme: High Performance ships with Windows. A Modern Standby PC offers only
rem  Balanced, so there the switch fails and :_pwSwitchFailed says why.
call :Log "Power plan -> High Performance"
powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c >nul 2>&1
set "_pwswrc=%errorlevel%"
if not "%_pwswrc%"=="0" call :_pwSwitchFailed "High Performance"
goto :eof

:_pwPlanBalanced
call :Log "Power plan -> Balanced (Windows default)"
powercfg /setactive 381b4222-f694-41f0-9685-ff5bb260df2e >nul 2>&1
set "_pwswrc=%errorlevel%"
if not "%_pwswrc%"=="0" call :_pwSwitchFailed "Balanced"
goto :eof

:_pwSwitchFailed
rem  Arg 1 = plan name, echoed late so it is never re-parsed.
set "_pwname=%~1"
echo [WARN] Could not switch to !_pwname! - this Windows does not offer that plan ^(a Modern
echo        Standby PC offers only Balanced^). Your current plan was left as it is; everything else
echo        on this screen still applied.
call :Log "FAIL: power plan -> !_pwname! (setactive returned nonzero)"
set "_SUMNOTE=One of them is the power plan, which was not switched - this PC does not offer it."
set /a _FAILS+=1
goto :eof

:DoPowerTimeouts
rem  powercfg -change targets the active scheme, so this works on any plan.
call :PowerBackup
call :Log "Power timeouts -> never (active scheme)"
call :Run "powercfg -change -monitor-timeout-ac 0"
call :Run "powercfg -change -monitor-timeout-dc 0"
call :Run "powercfg -change -standby-timeout-ac 0"
call :Run "powercfg -change -standby-timeout-dc 0"
call :Run "powercfg -change -disk-timeout-ac 0"
call :Run "powercfg -change -disk-timeout-dc 0"
goto :eof

:PowerBackup
rem  Captures the active scheme, idle timeouts, minimum CPU state, USB selective suspend and
rem  hibernation into an undo .bat
rem  once per visit: _PWBAK_FILE is the guard. After a failed capture _PWBAKFAIL stops any retry
rem  in that visit: by then the plan may have changed, and a later capture would record the new state
rem  as the one to go back to. Reads the registry, not localized powercfg text; powercfg /query only
rem  for its two last lines, the current AC and DC index, taken only when they end in hex. With
rem  _PWHBOFF set, the earlier hibernation state is written as unknown. A failed capture only warns.
if defined _PWBAK_FILE goto :eof
if defined _PWBAKFAIL goto :eof
set "_fnT=!BACKUP_DIR!\PowerPlan_?.bat" & call :FreshName _PWBAK_FILE
set "PT_PWBAK=!_PWBAK_FILE!"
set "PT_HBOFF=!_PWHBOFF!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; $g=[regex]::Match(((powercfg /getactivescheme) -join ' '),'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}').Value; if(-not $g){exit 1}; $q=[char]34; $defs=@(@('7516b95f-f776-4464-8c53-06167f40cc99','3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e','monitor idle timeout'),@('238c9fa8-0aad-41ed-83f4-97be242c8f20','29f6c1db-86da-48c5-9fdb-f2b67b1f44da','standby idle timeout'),@('0012ee47-9041-4b5d-9b77-535fba8b1442','6738e2c4-e8a5-4a42-b16a-e040e769756e','disk idle timeout'),@('54533251-82be-4824-96c1-47b60b740d00','893dee8e-2bef-41e0-89c6-b55d0929964c','minimum processor state'),@('2a737441-1930-4402-8d77-b2bebba308a3','48e6b7a6-50f5-4782-a5d4-53bb8f07e226','USB selective suspend')); $L=@('@echo off','setlocal',('set '+$q+'PT_OK=0'+$q),('set '+$q+'PT_FAIL=0'+$q),'rem  Sincript power-settings undo.','rem  Restores the power scheme that was active before sincript changed it, and the','rem  monitor / standby / disk idle timeouts, the minimum processor state and USB selective','rem  suspend it had, each in its own unit (seconds, percent, 0 or 1 for USB suspend).','rem  Values are read back from the registry, so this is locale-independent.','rem  A setting this plan never stored explicitly is restored from the plan default','rem  (PowerSettings\...\DefaultPowerSchemeValues), or failing that from the value','rem  that was in effect (powercfg /query, read as hex so it does not depend on the','rem  display language). Without that, sincript''s explicit 0 simply stayed put.','rem  Safe to run more than once - from sincript or an elevated prompt.','',('rem  scheme: '+$g),'','rem  The plan itself goes back FIRST, on purpose. It is the single line that matters most','rem  in this file, so a partial run - a crash, a closed window, a failed write below -','rem  still leaves you on the plan you started from instead of stranded on the new one.',('call :pt_do powercfg -setactive '+$g),''); foreach($d in $defs){ $p='HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\'+$g+'\'+$d[0]+'\'+$d[1]; $v=Get-ItemProperty -LiteralPath $p -ErrorAction SilentlyContinue; $dp='HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\'+$d[0]+'\'+$d[1]+'\DefaultPowerSchemeValues\'+$g; $dv=Get-ItemProperty -LiteralPath $dp -ErrorAction SilentlyContinue; $qc=$null; foreach($s in @(@('ACSettingIndex','-setacvalueindex','on AC',0),@('DCSettingIndex','-setdcvalueindex','on battery',1))){ $n=$s[0]; $val=$null; $note=''; if($null -ne $v -and $null -ne $v.$n){ $val=[int]$v.$n } elseif($null -ne $dv -and $null -ne $dv.$n){ $val=[int]$dv.$n; $note=' - never set explicitly on this plan; this is the plan default' } else { if($null -eq $qc){ $qc=@(@((powercfg /query $g $d[0] $d[1]) | Where-Object { $_.Trim() }) | Select-Object -Last 2 | ForEach-Object { if($_ -match '(0x[0-9a-fA-F]{8})\s*$'){ $Matches[1] } else { '' } }) }; if($qc.Count -eq 2 -and $qc[$s[3]]){ $val=[Convert]::ToInt64($qc[$s[3]].Substring(2),16); $note=' - not stored on this plan; this is the value that was in effect' } } if($null -ne $val){ $L+=('rem  '+$d[2]+', '+$s[2]+$note); $L+=('call :pt_do powercfg '+$s[1]+' '+$g+' '+$d[0]+' '+$d[1]+' '+$val) } else { $L+=('rem  '+$d[2]+' '+$s[2]+' could not be read at backup time - left alone') } } }; $hb=Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -ErrorAction SilentlyContinue; $hv=$null; $hd=$false; if($null -ne $hb){ if($null -ne $hb.HibernateEnabled){ $hv=$hb.HibernateEnabled } elseif($null -ne $hb.HibernateEnabledDefault){ $hv=$hb.HibernateEnabledDefault; $hd=$true } }; $L+=''; if($null -ne $hv){ if($hd){ $L+='rem  HibernateEnabled was not set, so this is the Windows default (HibernateEnabledDefault).' }; if([int]$hv -eq 1){ $L+='rem  hibernation was on before sincript - turn it back on'; $L+='call :pt_do powercfg /hibernate on' } elseif($env:PT_HBOFF){ $L+='rem  sincript turned hibernation off before this file could be written, so whether it was'; $L+='rem  on before is unknown - left alone. If it was on, turn it back on from an elevated'; $L+='rem  prompt with:  powercfg /hibernate on' } else { $L+='rem  hibernation was already off before sincript - left alone' } } else { $L+='rem  hibernation state could not be read at backup time - left alone. If it was on before,'; $L+='rem  turn it back on from an elevated prompt with:  powercfg /hibernate on' }; $L+=@('','rem  Re-activate once more: powercfg only applies changed values to the active scheme','rem  when the scheme is (re)activated, so this is what makes the writes above take effect.',('call :pt_do powercfg -setactive '+$g),'','rem  Report what actually landed. This file used to print a flat restored line whatever','rem  happened, so a run that could not write anything - not elevated, or the scheme since','rem  deleted - still read as success. Generated output is real cmd, so it gets the same','rem  honesty rule as the script that wrote it.',('if '+$q+'%%PT_FAIL%%'+$q+'=='+$q+'0'+$q+' echo [OK] Restored %%PT_OK%% power setting(s).'),('if not '+$q+'%%PT_FAIL%%'+$q+'=='+$q+'0'+$q+' echo [WARN] %%PT_OK%% restored, %%PT_FAIL%% FAILED - see the [FAIL] lines above.'),('if not '+$q+'%%PT_FAIL%%'+$q+'=='+$q+'0'+$q+' echo        Re-run this file from an elevated prompt.'),('if '+$q+'%%~1'+$q+'=='+$q+$q+' pause'),'exit /b %%PT_FAIL%%','','rem  Flat on purpose: no ( ) block, so nothing here depends on delayed expansion.',':pt_do','%%*','if errorlevel 1 goto :pt_bad','set /a PT_OK+=1','exit /b',':pt_bad','set /a PT_FAIL+=1','echo   [FAIL] %%*','exit /b'); Set-Content -LiteralPath $env:PT_PWBAK -Value $L -Encoding ASCII"
set "PT_PWBAK="
set "PT_HBOFF="
if not exist "!_PWBAK_FILE!" (
    echo   [WARN] Could not save a power-settings undo file - continuing anyway. The plan and its
    echo          timeouts stay reachable in Control Panel ^> Power Options; hibernation comes back
    echo          only with  powercfg /hibernate on  in an elevated prompt.
    call :CfaHint
    call :Log "WARN: power backup not written"
    set "_PWBAK_FILE="
    set "_PWBAKFAIL=1"
    goto :eof
)
echo   [BACKUP] Power settings -^> !_PWBAK_FILE!
set "_LOGMSG=POWERBACKUP -> !_PWBAK_FILE!" & call :LogVar _LOGMSG
goto :eof

:SetMinProcState
rem  Capture first: this is reachable without the plan switch or the timeouts.
call :PowerBackup
call :Log "Min processor state -> 5 percent"
call :Run "powercfg /setacvalueindex scheme_current sub_processor PROCTHROTTLEMIN 5"
call :Run "powercfg /setdcvalueindex scheme_current sub_processor PROCTHROTTLEMIN 5"
call :Run "powercfg /setactive scheme_current"
goto :eof

:UsbSuspendOffAc
rem  AC value only (USB settings subgroup, USB selective suspend setting, 0 = disabled).
rem  Captured first, so Revert power settings puts the old AC and battery values back.
call :PowerBackup
call :Log "USB selective suspend (AC) -> disabled"
call :Run "powercfg /setacvalueindex scheme_current 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0"
call :Run "powercfg /setactive scheme_current"
goto :eof
rem =====================================================================================
rem  BACKUP: telemetry services + scheduled tasks
rem =====================================================================================
:TelemetryBackup
rem  Captures the telemetry services and tasks :DoPrivacyCore disables into an undo .bat, once per
rem  visit; a failure only warns. Reads the registry, not localized text. Already-disabled: skipped.
rem  Automatic (Delayed Start) comes back as delayed-auto. Each task by its full path, as
rem  :DisableTelemetryTasks looks it up; one this build lacks is noted as not on this build.
rem  Arg 1 = diag, arg 2 = NAME of the variable that lists the installed diagnostics services: only
rem  those, into a Telemetry_diag_<n>.bat, so neither file restores what the other change never
rem  touched. _tldiag=ok only when that file landed or none was needed - :DoDiagSvcOff needs it.
if /i "%~1"=="diag" goto _tlbDiag
if defined _TLBAK_FILE goto :eof
if not exist "!BACKUP_DIR!\" goto _tlbNoFolder
set "_fnT=!BACKUP_DIR!\Telemetry_?.bat" & call :FreshName _TLBAK_FILE
set "_tlout=!_TLBAK_FILE!" & set "_tlwhat=telemetry services and tasks"
set "PT_TL_SVC=DiagTrack|dmwappushservice"
set "PT_TL_TASKS=\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser|\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser Exp|\Microsoft\Windows\Application Experience\ProgramDataUpdater|\Microsoft\Windows\Customer Experience Improvement Program\Consolidator|\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip|\Microsoft\Windows\Windows Error Reporting\QueueReporting|\Microsoft\Windows\Application Experience\MareBackup|\Microsoft\Windows\Application Experience\StartupAppTask|\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector|\Microsoft\Windows\Maps\MapsToastTask|\Microsoft\Windows\Customer Experience Improvement Program\KernelCeipTask|\Microsoft\Windows\Application Experience\AitAgent|\Microsoft\Windows\Autochk\Proxy|\Microsoft\Windows\Device Information\Device|\Microsoft\Windows\Device Information\Device User|\Microsoft\Windows\Feedback\Siuf\DmClient|\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload"
goto _tlbRun

:_tlbDiag
rem  Cleared first, so a path that does not end in a written file (or exit 3) never leaves it ok.
set "_tldiag="
if not exist "!BACKUP_DIR!\" goto _tlbNoFolder
set "_fnT=!BACKUP_DIR!\Telemetry_diag_?.bat" & call :FreshName _tlout
set "_tlwhat=installed diagnostics services"
set "PT_TL_SVC=!%~2!" & set "PT_TL_TASKS="
if defined PT_TL_SVC set "PT_TL_SVC=!PT_TL_SVC: =|!"

:_tlbRun
set "PT_TLBAK=!_tlout!"
start "" /min /wait powershell -NoProfile -Command "$q=[char]34; $map=@{0='boot';1='system';2='auto';3='demand';4='disabled'}; $L=@('@echo off','setlocal',('set '+$q+'PT_OK=0'+$q),('set '+$q+'PT_FAIL=0'+$q),'rem  Sincript telemetry undo.','rem  Puts back the start type of the services and the enabled state of the scheduled','rem  tasks that sincript disabled - each one only if it was in that state beforehand.','rem  Read from the registry and from Get-ScheduledTask, so nothing here depends on the','rem  display language. Safe to run more than once - from sincript or an elevated prompt.',''); foreach($s in @($env:PT_TL_SVC -split '\|')){ $p='HKLM:\SYSTEM\CurrentControlSet\Services\'+$s; $v=Get-ItemProperty -LiteralPath $p -ErrorAction SilentlyContinue; if($null -eq $v -or $null -eq $v.Start){ $L+=('rem  service '+$s+' is not on this machine - nothing to put back'); continue }; $kw=$map[[int]$v.Start]; if(-not $kw){ $L+=('rem  service '+$s+' had start type '+[int]$v.Start+', which has no sc keyword - left alone'); continue }; if($kw -eq 'auto' -and [int]$v.DelayedAutostart -eq 1){ $kw='delayed-auto' }; if($kw -eq 'disabled'){ $L+=('rem  service '+$s+' was already disabled when this file was written - left alone'); continue }; $L+=('rem  '+$s+': start type before sincript'); $L+=('call :pt_do sc config '+$s+' start= '+$kw); if((Get-Service -Name $s -ErrorAction SilentlyContinue).Status -eq 'Running'){ $L+=('rem  '+$s+' was running at the time, so start it again'); $L+=('call :pt_start '+$s) } }; $bad=0; foreach($t in @($env:PT_TL_TASKS -split '\|')){ if(-not $t){ continue }; $i=$t.LastIndexOf('\'); try{ $o=@(Get-ScheduledTask -TaskPath $t.Substring(0,$i+1) -TaskName $t.Substring($i+1) -ErrorAction Stop) }catch{ if($_.CategoryInfo.Category -eq 'ObjectNotFound'){ $L+=('rem  task '+$t+' is not on this build') } else { $L+=('rem  task '+$t+' could not be read - Task Scheduler did not answer, so it is not restored here'); $bad++ }; continue }; if($o.Count -eq 0){ $L+=('rem  task '+$t+' is not on this build'); continue }; foreach($x in $o){ $f=$x.TaskPath+$x.TaskName; if($x.State -eq 'Disabled'){ $L+=('rem  task '+$f+' was already disabled when this file was written - left alone') } else { $L+=('call :pt_do schtasks /Change /TN '+$q+$f+$q+' /Enable') } } }; $L+=@('',('if '+$q+'%%PT_FAIL%%'+$q+'=='+$q+'0'+$q+' echo [OK] Restored %%PT_OK%% item(s).'),('if not '+$q+'%%PT_FAIL%%'+$q+'=='+$q+'0'+$q+' echo [WARN] %%PT_OK%% restored, %%PT_FAIL%% FAILED - see the [FAIL] lines above.'),('if not '+$q+'%%PT_FAIL%%'+$q+'=='+$q+'0'+$q+' echo        Re-run this file from an elevated prompt.'),('if '+$q+'%%~1'+$q+'=='+$q+$q+' pause'),'exit /b %%PT_FAIL%%','','rem  Flat on purpose: no ( ) block, so nothing here depends on delayed expansion.',':pt_do','%%*','if errorlevel 1 goto :pt_bad','set /a PT_OK+=1','exit /b',':pt_bad','set /a PT_FAIL+=1','echo   [FAIL] %%*','exit /b','','rem  sc start exits 1056 for a service that is already running, which is the state wanted.',':pt_start','sc start %%1',('set '+$q+'PT_RC=%%errorlevel%%'+$q),('if '+$q+'%%PT_RC%%'+$q+'=='+$q+'1056'+$q+' goto :pt_started'),('if not '+$q+'%%PT_RC%%'+$q+'=='+$q+'0'+$q+' goto :pt_nostart'),':pt_started','set /a PT_OK+=1','exit /b 0',':pt_nostart','set /a PT_FAIL+=1','echo   [FAIL] sc start %%1 - exit %%PT_RC%%','exit /b'); if($bad -eq 0 -and @($L | Where-Object { $_ -like 'call :pt_*' }).Count -eq 0){ exit 3 }; Set-Content -LiteralPath $env:PT_TLBAK -Value $L -Encoding ASCII; if($bad -gt 0){ exit 2 }"
set "_tlrc=%errorlevel%"
set "PT_TLBAK=" & set "PT_TL_SVC=" & set "PT_TL_TASKS="
rem  Exit 3: everything was already disabled, so a file would restore nothing yet report [OK]. None is
rem  written; for the core capture the "-" keeps this visit from trying again.
if "%_tlrc%"=="3" (
    echo   [i] The !_tlwhat! were already disabled - no undo file needed. An older
    echo       Telemetry_*.bat, if there is one, holds the state from before.
    call :Log "TELEMETRY backup: nothing to capture"
    if /i not "%~1"=="diag" set "_TLBAK_FILE=-"
    if /i "%~1"=="diag" set "_tldiag=ok"
    goto :eof
)
if not exist "!_tlout!" goto _tlbFailed
if /i "%~1"=="diag" set "_tldiag=ok"
echo   [i] Telemetry undo file: !_tlout!
rem  Exit 2: a task lookup failed for another reason than "no such task", so that task's state is
rem  not in the file. "Not on this build" would be false, and Revert could not put it back.
if "%_tlrc%"=="2" echo   [WARN] Task Scheduler did not answer for some telemetry tasks: their state is not in
if "%_tlrc%"=="2" echo          the undo file, so Revert cannot put those back. Task Scheduler can, by hand.
if "%_tlrc%"=="2" call :Log "WARN: telemetry backup - some task states could not be read"
set "_LOGMSG=TELEMETRY backup -> !_tlout!" & call :LogVar _LOGMSG
goto :eof

rem  The core goes on without its undo file; the diag capture's caller changes nothing instead.
:_tlbNoFolder
echo   [WARN] No backup folder, so no telemetry undo file was written.
if /i not "%~1"=="diag" echo          Services.msc and Task Scheduler can still put these back by hand.
call :Log "WARN: telemetry backup skipped - no backup folder"
if /i not "%~1"=="diag" set "_TLBAK_FILE="
goto :eof

:_tlbFailed
echo   [WARN] The telemetry undo file could not be written.
if /i not "%~1"=="diag" echo          Continuing: services.msc and Task Scheduler can still put these back by hand.
call :CfaHint
call :Log "WARN: telemetry backup not written"
if /i not "%~1"=="diag" set "_TLBAK_FILE="
goto :eof

:CfaHint
rem  After a PowerShell writer left no file in the backup folder. When cmd can still write there, the
rem  likely cause is Controlled Folder Access: it never trusts a script engine like PowerShell unless
rem  it is an allowed app (Microsoft). Prints nothing when cmd cannot write either.
set "_cfap=!BACKUP_DIR!\pt_cfa_!RANDOM!.tmp"
break>"!_cfap!" 2>nul
if not exist "!_cfap!" goto :eof
del "!_cfap!" >nul 2>&1
echo          cmd can still write there, so if Controlled Folder Access is on, that is the likely
echo          cause: it blocks PowerShell, which writes this file, unless powershell.exe is allowed
echo          in Windows Security ^> Ransomware protection.
goto :eof
rem =====================================================================================
rem  ACTION: Network TCP tweaks
rem =====================================================================================
:NetworkApply
cls
call :Logo
echo =======================================  APPLY TCP TWEAKS  =======================================
echo  Receive-side autotuning = normal, heuristics off, RSS on, RSC on (sane defaults). The
echo  previous netsh values are NOT saved: to note them first, run  netsh int tcp show global
echo  and  netsh int tcp show heuristics  ^(show global does not list the heuristics setting^).
echo  Optionally disable Nagle / delayed-ACK on current adapters (lower latency), and
echo  stop Delivery Optimization uploading Windows Update files to other PCs ^(both backed up^).
echo ==================================================================================================
set "_c="
set "_askQ=Apply TCP tweaks? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuNetwork
set "_FAILS=0" & set "_RUNTRACK=1"
call :DoNetworkCore
set "_nag="
set "_askQ=Also disable Nagle/delayed-ACK on current adapters? (Y/N): "
call :Ask _nag
if /i not "!_nag!"=="Y" goto _netNagDone
call :DoNagleOff

:_netNagDone
set "_dopt="
set "_askQ=Also stop sharing Windows Update downloads with other PCs (Delivery Optimization)? (Y/N): "
call :Ask _dopt
if /i "!_dopt!"=="Y" call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization" "DODownloadMode" REG_DWORD 0 "Delivery Optimization: no peer sharing"
call :Summary "TCP tweaks applied."
call :Pause
goto MenuNetwork

:DoNetworkCore
call :RunMust "netsh int tcp set global autotuninglevel=normal"
call :RunMust "netsh int tcp set heuristics disabled"
call :RunMust "netsh int tcp set global rss=enabled"
call :RunMust "netsh int tcp set global rsc=enabled"
goto :eof
rem =====================================================================================
rem  ACTION: Reset network stack
rem =====================================================================================
:NetReset
cls
call :Logo
echo =====================================  Reset network stack  ======================================
echo  Resets TCP/IP and Winsock, flushes DNS, releases/renews IP. Brief connectivity loss.
echo  The TCP/IP reset rewrites the Tcpip and DHCP parameter keys: hand-tuned values ^(MaxUserPort,
echo  DefaultTTL, per-adapter Nagle settings^) and static IP settings go back to defaults. Both
echo  keys are saved to the backup folder first, with a netsh dump of the interfaces, and nothing
echo  is reset if that fails. The Winsock reset cannot be undone: custom Winsock providers
echo  ^(some VPN / security software^) may need a repair.
echo ==================================================================================================
set "_c="
set "_askQ=Proceed? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuNetwork
call :NetResetBackup || goto _nrRefused
set "_FAILS=0" & set "_RUNTRACK=1"
call :RunMust "ipconfig /flushdns"
call :RunMust "netsh winsock reset"
call :RunMust "netsh int ip reset"
call :Run "ipconfig /release"
call :Run "ipconfig /renew"
call :Summary "Network stack reset. Reboot recommended."
call :RestartNote
call :Pause
goto MenuNetwork

:_nrRefused
echo          Nothing was reset.
call :Pause
goto MenuNetwork

:NetResetBackup
rem  Saves what netsh int ip reset rewrites - Tcpip\Parameters and DHCP\Parameters, per Microsoft -
rem  as .reg files, plus a netsh dump of the interface settings. One stamp per run, drawn until no
rem  file of the set has it, so /y never overwrites an older set. Exit 1 when a key was not saved:
rem  the caller must not reset.
:_nrDraw
set "_nrStamp=!RANDOM!!RANDOM!"
if exist "!BACKUP_DIR!\NetReset_Tcpip_!_nrStamp!.reg" goto _nrDraw
if exist "!BACKUP_DIR!\NetReset_Dhcp_!_nrStamp!.reg" goto _nrDraw
set "_nrTcp=!BACKUP_DIR!\NetReset_Tcpip_!_nrStamp!.reg"
set "_nrDhcp=!BACKUP_DIR!\NetReset_Dhcp_!_nrStamp!.reg"
set "_nrDump=!BACKUP_DIR!\NetReset_netsh_!_nrStamp!.txt"
reg export "HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters" "!_nrTcp!" /y >nul 2>&1
if errorlevel 1 goto _nrBakFail
if not exist "!_nrTcp!" goto _nrBakFail
reg export "HKLM\SYSTEM\CurrentControlSet\Services\Dhcp\Parameters" "!_nrDhcp!" /y >nul 2>&1
if errorlevel 1 goto _nrBakFail
if not exist "!_nrDhcp!" goto _nrBakFail
set "_nrDumpOK=1"
netsh -c interface dump >"!_nrDump!" 2>nul || set "_nrDumpOK="
if not defined _nrDumpOK del "!_nrDump!" >nul 2>&1
echo  [OK] Saved first, in !BACKUP_DIR!:
echo         NetReset_Tcpip_!_nrStamp!.reg and NetReset_Dhcp_!_nrStamp!.reg - double-click one
echo         to put that key back as it was
if defined _nrDumpOK echo         NetReset_netsh_!_nrStamp!.txt - netsh -f "that file" re-applies the interfaces
if not defined _nrDumpOK echo  [WARN] The netsh interface dump failed; the two .reg files hold what the reset rewrites.
echo  Put a file back only for values you set by hand: it brings back the whole key, including
echo  what the reset is meant to clear.
set "_LOGMSG=OK: network reset backup -> !_nrTcp! , !_nrDhcp!" & call :LogVar _LOGMSG
exit /b 0

:_nrBakFail
echo  [ERROR] The TCP/IP settings could not be saved to:
echo          !BACKUP_DIR!
echo          Make sure this window is elevated and that the folder is writable.
call :Log "FAIL: network reset backup (Tcpip/DHCP parameters export)"
exit /b 1
rem =====================================================================================
rem  ACTION: DNS options
rem =====================================================================================
:FlushDns
cls
call :Logo
echo ===================================  Flush DNS resolver cache  ===================================
echo  Clears cached name lookups only - no adapter, stack or DNS-server change. It fixes a site that
echo  moved while Windows still uses its old address; try it before a full stack reset.
echo ==================================================================================================
set "_FAILS=0" & set "_RUNTRACK=1"
call :RunMust "ipconfig /flushdns"
call :Summary "DNS resolver cache flushed."
call :Pause
goto MenuNetwork
rem =====================================================================================
rem  ACTION: NetBIOS over TCP/IP and LLMNR off / on
rem =====================================================================================
:NetLegacyNames
cls
call :Logo
echo ======================================  NetBIOS and LLMNR  =======================================
echo  Two old ways Windows finds names on the local network without DNS. Anyone on the same
echo  network can answer them and collect sign-in hashes ^(LLMNR / NBT-NS poisoning^), which is
echo  why security baselines turn them off. DNS and mDNS keep working. An old NAS or printer
echo  found only by name may stop showing up: use its IP address, or turn them back on here.
echo  Off writes the LLMNR policy and NetbiosOptions=2 on every adapter, each value backed up;
echo  on puts the Windows defaults back. Both take full effect after a restart.
echo ==================================================================================================
echo     1.  Turn both OFF
echo     2.  Turn both back ON ^(the Windows defaults^)
echo     0.  Back

:NetLegacyNames_ask
set "sel="
call :Pick
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto NetLegacyNames_ask
if "!sel!"=="0" goto MenuNetwork
if not "!sel!"=="1" if not "!sel!"=="2" goto NetLegacyNames_ask
set "_nlto=off"
if "!sel!"=="2" set "_nlto=back on"
set "_c="
set "_askQ=Turn NetBIOS and LLMNR !_nlto!? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto NetLegacyNames
set "_FAILS=0"
set "_nbv=2" & set "_nbw=off"
if "!sel!"=="2" set "_nbv=0" & set "_nbw=default (from DHCP)"
if "!sel!"=="1" call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient" "EnableMulticast" REG_DWORD 0 "LLMNR off (policy)"
if "!sel!"=="2" call :SafeRegDelete "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient" "EnableMulticast" "LLMNR policy removed (Windows default)"
set "_nbn=0"
for /f "delims=" %%K in ('reg query "HKLM\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces" 2^>nul') do call :_nlAdapter "%%K"
if "!_nbn!"=="0" echo   [i] No adapter is listed under NetBT\Parameters\Interfaces - NetBIOS left as it is.
if "!sel!"=="1" call :Summary "NetBIOS and LLMNR turned off. Reboot recommended."
if "!sel!"=="2" call :Summary "NetBIOS and LLMNR back to the Windows defaults. Reboot recommended."
if "!sel!"=="1" echo      Adapters added later start with the Windows default again.
call :RestartNote
call :Pause
goto MenuNetwork

:_nlAdapter
rem  %1 = one line of the Interfaces listing; only its Tcpip_{GUID} subkeys are adapters.
set "_nbk=%~1"
set "_nbs=!_nbk:*\Interfaces\=!"
if "!_nbs!"=="!_nbk!" goto :eof
if /i not "!_nbs:~0,6!"=="Tcpip_" goto :eof
set /a _nbn+=1
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces\!_nbs!" "NetbiosOptions" REG_DWORD !_nbv! "NetBIOS over TCP/IP !_nbw! (!_nbs!)"
goto :eof

:ShowCurrentDns
rem  Lists hand-typed DNS servers per adapter, since no undo file keeps them. Reads the Tcpip keys,
rem  not localized netsh text; values with no current adapter are counted. No IPv4 key path means
rem  the read failed, so warn rather than claim none. reg only: this runs on every menu draw.
set "_scdAny=" & set "_scdSeen=" & set "_scdSkip=0"
call :Utf8On
set "_scdFam=IPv4"
set "_scdRoot=HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces"
call :_scdScan
rem  _scdKey is defined only if the IPv4 scan printed at least one key path.
if defined _scdKey set "_scdSeen=1"
set "_scdFam=IPv6"
set "_scdRoot=HKLM\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters\Interfaces"
call :_scdScan
if not defined _scdSeen echo  [WARN] Could not read the IPv4 DNS settings from the registry, so they are not listed.
if not defined _scdSeen echo         Note your DNS servers in Windows' network settings before changing anything.
if defined _scdSeen if not defined _scdAny if "!_scdSkip!"=="0" echo  DNS servers typed in by hand: none - every adapter gets its DNS from DHCP.
if defined _scdSeen if not defined _scdAny if not "!_scdSkip!"=="0" echo  DNS servers typed in by hand: none on a current adapter. Not shown: !_scdSkip! stored for no
if defined _scdSeen if not defined _scdAny if not "!_scdSkip!"=="0" echo  adapter in Network Connections now ^(removed adapters, per-network records^).
if defined _scdAny if not "!_scdSkip!"=="0" echo    ^(not shown: !_scdSkip! stored for no adapter in Network Connections now^)
set "_scdRoot=" & set "_scdFam=" & set "_scdKey=" & set "_scdVal=" & set "_scdGuid=" & set "_scdName=" & set "_scdT1="
set "_scdAny=" & set "_scdSeen=" & set "_scdSkip=" & set "_SCDLOG="
call :Utf8Off
goto :eof

:_scdScan
rem  In: _scdRoot, _scdFam. The last key path printed owns the next NameServer line. The value
rem  is registry data: pass it in a variable, never as a call argument.
set "_scdKey="
for /f "tokens=1,2,*" %%A in ('reg query "!_scdRoot!" /s /v NameServer 2^>nul') do (
    set "_scdT1=%%A"
    if /i "!_scdT1:~0,5!"=="HKEY_" set "_scdKey=%%A"
    if /i "%%A"=="NameServer" if /i "%%B"=="REG_SZ" if not "%%C"=="" (
        set "_scdVal=%%C"
        call :_scdShow
    )
)
goto :eof

:_scdShow
rem  In: _scdKey, _scdVal, _scdFam. Prints family, servers and adapter name; a key with no
rem  Network Connections name is counted in _scdSkip instead.
if not defined _scdKey goto :eof
call :_scdTrim
if not defined _scdVal goto :eof
set "_scdGuid=!_scdKey:*\Interfaces\=!"
set "_scdName="
rem  The name is printed straight from the read, with delayed expansion off for the echo only:
rem  copied into a variable with it on, a "!" in the name was lost.
for /f "tokens=1,2,*" %%A in ('reg query "HKLM\SYSTEM\CurrentControlSet\Control\Network\{4D36E972-E325-11CE-BFC1-08002BE10318}\!_scdGuid!\Connection" /v Name 2^>nul') do if /i "%%A"=="Name" if /i "%%B"=="REG_SZ" (
    set "_scdName=1"
    if not defined _scdAny echo  DNS servers typed in by hand, per adapter - write down any you want to keep:
    set "_scdAny=1"
    for /f "delims=" %%F in ("!_scdFam!  !_scdVal!") do (
        setlocal DisableDelayedExpansion
        echo    %%F   ^(%%C^)
        endlocal
    )
)
if not defined _scdName set /a _scdSkip+=1
if defined _scdName if defined _SCDLOG set "_LOGMSG=DNS before the change: !_scdFam! !_scdVal! on adapter !_scdGuid!" & call :LogVar _LOGMSG
goto :eof

:_scdTrim
rem  Drops trailing spaces so the adapter name follows the addresses.
if not defined _scdVal goto :eof
if not "!_scdVal:~-1!"==" " goto :eof
set "_scdVal=!_scdVal:~0,-1!"
goto _scdTrim

:Utf8On
rem  Console to UTF-8 while reg output or a worker's UTF-8 file is read, so non-ASCII names survive;
rem  echo shows them either way. Saves the code page for :Utf8Off; does nothing if chcp is unreadable.
if defined _cpSaved goto :eof
set "_cpRaw="
for /f "tokens=2 delims=:" %%p in ('chcp') do set "_cpRaw=%%p"
if defined _cpRaw set "_cpRaw=!_cpRaw: =!"
if defined _cpRaw set "_cpRaw=!_cpRaw:.=!"
if not defined _cpRaw goto :eof
set "_cpBad="
for /f "eol=0 delims=0123456789" %%c in ("!_cpRaw!") do set "_cpBad=1"
if defined _cpBad goto :eof
if "!_cpRaw!"=="65001" goto :eof
set "_cpSaved=!_cpRaw!"
chcp 65001 >nul
goto :eof

:Utf8Off
if not defined _cpSaved goto :eof
chcp !_cpSaved! >nul
set "_cpSaved="
goto :eof

:_ip4_ok
rem  Validates !_IPCHK! as a dotted-quad IPv4 address; errorlevel 1 if it is not one.
rem  Pure batch only: never pipe the value into findstr, since a pipe re-parses it.
rem  eol must be an allowed character: with the default semicolon a crafted value skips the loop.
set "_ipbad="
for /f "eol=0 delims=0123456789." %%X in ("!_IPCHK!") do set "_ipbad=1"
if defined _ipbad exit /b 1
rem  Reject zero-padded octets before the range test: IF reads them as octal or as text.
set "_ipz="
for /f "tokens=1-4 delims=." %%a in ("!_IPCHK!") do for %%o in (%%a %%b %%c %%d) do (
    set "_ipoct=%%o"
    if not "!_ipoct!"=="0" if "!_ipoct:~0,1!"=="0" set "_ipz=1"
)
if defined _ipz exit /b 1
set "_ipok="
rem  Test the fourth token for empty first, or 1.2.3. would rebuild to itself and pass.
for /f "tokens=1-4 delims=." %%a in ("!_IPCHK!") do if not "%%d"=="" if "%%a.%%b.%%c.%%d"=="!_IPCHK!" if %%a LEQ 255 if %%b LEQ 255 if %%c LEQ 255 if %%d LEQ 255 set "_ipok=1"
if not defined _ipok exit /b 1
exit /b 0

:DnsCustom
cls
call :Logo
echo ======================================  Custom DNS server  =======================================
echo  Enter an IPv4 resolver of your own - a router, a Pi-hole, NextDNS, a corporate
echo  server, or a provider not listed on the previous screen.
echo.
echo  IPv4 only. With IPv6 active, Windows may also send some lookups to an IPv6 DNS server.
echo  Option 4 on the previous screen returns to DHCP; it does not bring back servers you
echo  typed in before. Old servers go into the session log in the backup folder.
echo  To restore them, re-enter them manually from that log.
echo ==================================================================================================
call :ShowCurrentDns
echo.
set "_dns1="
set /p "_dns1=Primary resolver (blank = cancel): "
if not defined _dns1 goto MenuDns
set "_IPCHK=!_dns1!"
call :_ip4_ok || (
    echo.
    echo [FAIL] Not an IPv4 address. Four numbers 0-255 separated by dots, e.g. 192.168.1.1
    call :Pause
    goto DnsCustom
)
set "_dns2="
set /p "_dns2=Secondary resolver (optional, blank = none): "
if not defined _dns2 goto _dnsCustGo
set "_IPCHK=!_dns2!"
call :_ip4_ok || (
    echo.
    echo [FAIL] Not an IPv4 address. Leave it blank if you only want one resolver.
    call :Pause
    goto DnsCustom
)

:_dnsCustGo
set "_SCDLOG=1"
call :ShowCurrentDns >nul
rem  Built only from values that passed :_ip4_ok, so DNSSRV is safe in the PowerShell call.
if defined _dns2 set "DNSSRV='!_dns1!','!_dns2!'"
if not defined _dns2 set "DNSSRV='!_dns1!'"
echo.
call :ApplyDns "Custom (!_dns1!)"
call :Pause
goto MenuDns

:DnsCloudflare
cls
call :Logo
echo  Sets Cloudflare IPv4/IPv6 DNS on every physical adapter. Undo: option 4 ^(DHCP^).
echo  On Y, old custom servers go into the session log in the backup folder.
echo  To restore them, re-enter them manually from that log.
call :ShowCurrentDns
echo.
set "_c="
set "_askQ=Set DNS to Cloudflare? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuDns
set "_SCDLOG=1"
call :ShowCurrentDns >nul
set "DNSSRV='1.1.1.1','1.0.0.1','2606:4700:4700::1111','2606:4700:4700::1001'"
call :ApplyDns "Cloudflare"
call :Pause
goto MenuDns

:DnsGoogle
cls
call :Logo
echo  Sets Google IPv4/IPv6 DNS on every physical adapter. Undo: option 4 ^(DHCP^).
echo  On Y, old custom servers go into the session log in the backup folder.
echo  To restore them, re-enter them manually from that log.
call :ShowCurrentDns
echo.
set "_c="
set "_askQ=Set DNS to Google? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuDns
set "_SCDLOG=1"
call :ShowCurrentDns >nul
set "DNSSRV='8.8.8.8','8.8.4.4','2001:4860:4860::8888','2001:4860:4860::8844'"
call :ApplyDns "Google"
call :Pause
goto MenuDns

:DnsQuad9
cls
call :Logo
echo  Sets Quad9 IPv4/IPv6 DNS on every physical adapter. Undo: option 4 ^(DHCP^).
echo  On Y, old custom servers go into the session log in the backup folder.
echo  To restore them, re-enter them manually from that log.
call :ShowCurrentDns
echo.
set "_c="
set "_askQ=Set DNS to Quad9? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuDns
set "_SCDLOG=1"
call :ShowCurrentDns >nul
set "DNSSRV='9.9.9.9','149.112.112.112','2620:fe::fe','2620:fe::9'"
call :ApplyDns "Quad9"
call :Pause
goto MenuDns

:DnsAuto
cls
call :Logo
echo  Resets DNS to automatic ^(DHCP^) on every physical adapter.
echo  On Y, old custom servers go into the session log in the backup folder.
echo  Undo: re-enter those servers manually from the log, or pick their provider again.
call :ShowCurrentDns
echo.
set "_c="
set "_askQ=Reset DNS to automatic (DHCP)? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuDns
set "_SCDLOG=1"
call :ShowCurrentDns >nul
echo Reverting DNS to automatic (DHCP) on every physical adapter...
call :Log "DNS -> automatic (DHCP)"
set "_dnsres=!TEMP!\pt_dnsres_%RANDOM%.txt"
del "!_dnsres!" >nul 2>&1
set "PT_DNSRES=!_dnsres!"
start "" /min /wait powershell -NoProfile -Command "$ok=0;$fail=0;try{ $ad=@(Get-NetAdapter -Physical -ErrorAction Stop) }catch{ 'E 0' | Out-File -LiteralPath $env:PT_DNSRES -Encoding ASCII; exit 2 }; $ad | ForEach-Object { try { Set-DnsClientServerAddress -InterfaceIndex $_.ifIndex -ResetServerAddresses -ErrorAction Stop; $ok++ } catch { $fail++ } }; ('' + $ok + ' ' + $fail) | Out-File -LiteralPath $env:PT_DNSRES -Encoding ASCII; if($ok -gt 0){exit 0}else{exit 1}"
set "_dnsrc=%errorlevel%"
set "PT_DNSRES="
ipconfig /flushdns >nul 2>&1
call :DnsResult "%_dnsrc%" "DNS reset to automatic (DHCP)"
call :Pause
goto MenuDns
rem =====================================================================================
rem  ACTION: OpenAsar
rem =====================================================================================
:OpenAsar
cls
call :Logo
echo =======================================  Install OpenAsar  =======================================
echo  Replaces Discord's app.asar in app-VERSION\resources\. Uses the bundled app.asar
echo  next to this script, or downloads the latest nightly. If a mod renamed the original
echo  to _app.asar / app.orig.asar / app.asar.orig, THAT is replaced (OpenAsar loads under
echo  the mod). Handles Discord / PTB / Canary. A Discord update can revert it - re-run.
echo ==================================================================================================
set "_SRC="
if exist "!SCRIPT_DIR!app.asar" set "_SRC=!SCRIPT_DIR!app.asar"
if defined _SRC goto OA_HaveSrc
echo Local app.asar not found next to this script.
set "_dl="
set "_askQ=Download the latest OpenAsar (nightly) from GitHub instead? (Y/N): "
call :Ask _dl
if /i not "!_dl!"=="Y" goto MenuApps
echo Downloading OpenAsar nightly...
rem  Per-run filename, so two windows downloading at once never share a partial file.
set "_OADL=!TEMP!\openasar_nightly_%RANDOM%%RANDOM%.asar"
set "PT_OADL=!_OADL!"
start "" /min /wait powershell -NoProfile -Command "try{Invoke-WebRequest -Uri 'https://github.com/GooseMod/OpenAsar/releases/download/nightly/app.asar' -OutFile $env:PT_OADL -UseBasicParsing}catch{exit 1}"
rem  Capture the exit code before anything else runs: del always resets errorlevel to 0.
set "_dlrc=%errorlevel%"
set "PT_OADL="
if not "%_dlrc%"=="0" del "!_OADL!" >nul 2>&1
if not "%_dlrc%"=="0" goto OA_DlFail
if not exist "!_OADL!" goto OA_DlFail
set "_SRC=!_OADL!"

:OA_HaveSrc
call :OaCheckSrc || goto OA_BadSrc
set "_c="
set "_askQ=Close Discord and continue? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" (
    if defined _OADL del /f /q "!_OADL!" >nul 2>&1
    set "_OADL="
    goto MenuApps
)
call :OaRunning
taskkill /f /im Discord.exe       >nul 2>&1
taskkill /f /im DiscordPTB.exe    >nul 2>&1
taskkill /f /im DiscordCanary.exe >nul 2>&1
timeout /t 3 >nul 2>&1
set "_DONE=0"
set "_OAFAIL=0"
for %%F in (Discord DiscordPTB DiscordCanary) do if exist "!LocalAppData!\%%F\" call :InstallAsarInto "%%F"
rem  Delete only the downloaded nightly; a bundled app.asar is the user's file and must stay.
if defined _OADL if exist "!_OADL!" del /f /q "!_OADL!" >nul 2>&1
set "_OADL="
if "%_DONE%"=="0" (
    echo [ERROR] No Discord install was updated. Either none has a resources\app.asar ^(Store
    echo         version unsupported^), or Discord was still running - fully quit it and re-run.
    call :Pause
    goto MenuApps
)
echo.
rem  _DONE means at least one flavor succeeded, so report any that failed.
if not "%_OAFAIL%"=="0" echo [WARN] %_OAFAIL% Discord install^(s^) could NOT be updated - see the lines above.
call :OaRelaunch
echo Check Settings at the bottom of the left sidebar for an "OpenAsar" entry.
echo To revert: restore the .bak file over the replaced .asar, or reinstall Discord.
call :Pause
goto MenuApps

:OA_BadSrc
echo [ERROR] !_SRC! is not an OpenAsar app.asar ^(empty, or not an asar archive - a proxy or captive
echo         portal can answer a download with a web page^). Discord was not touched.
if defined _OADL del /f /q "!_OADL!" >nul 2>&1
set "_OADL="
call :Pause
goto MenuApps

:OA_DlFail
echo [ERROR] Download failed (no internet, or GitHub is blocked here).
echo         Put OpenAsar's app.asar next to this script and re-run (openasar.dev).
call :Pause
goto MenuApps
rem =====================================================================================
rem  ACTION: Unity boot.config
rem =====================================================================================
:UnityBoot
cls
call :Logo
echo ======================================  Unity boot.config  =======================================
echo  Copies the bundled boot.config into a Unity game's *_Data folder, tuned for your
echo  CPU (job-worker-count). Per-game; restore boot.config.bak from that folder if needed.
echo ==================================================================================================
call :RequireBundledFile boot.config "Unity engine boot configuration"
if errorlevel 1 goto MenuApps
call :DetectUnityJobWorkers
echo.
echo   Detected: !_CORESRC!
echo   Setting job-worker-count / job-worker-maximum-count to !_JWCOUNT! (!_JWNOTE!).
echo.
echo Paste the game's *_Data folder path (or drag the folder here), then Enter:
set "_gd="
set /p "_gd=Path: "
rem  Test if defined first: substituting on an unset _gd leaves junk text in it.
if defined _gd set "_gd=!_gd:"=!"
if not defined _gd (
    echo.
    echo [ERROR] No folder path entered.
    echo         Paste the full path to the game's *_Data folder and try again.
    call :Log "ABORT: Unity boot.config - empty path"
    call :Pause
    goto MenuApps
)
rem  * and ? are wildcards to pushd, which would enter the first match; Windows forbids both in names.
set "_gdbad="
for /f "tokens=1* delims=*?" %%a in ("x!_gd!x") do if not "%%b"=="" set "_gdbad=1"
if defined _gdbad (
    echo.
    echo [ERROR] The path holds a * or ? - type or drag the game's own *_Data folder, not a pattern.
    call :Log "ABORT: Unity boot.config - wildcard in the path"
    call :Pause
    goto MenuApps
)
if "!_gd:~-1!"=="\" set "_gd=!_gd:~0,-1!"
rem  A drive root, trimmed to "C:" or (typed as \) to nothing, would mean the current folder.
set "_gdroot="
if not defined _gd set "_gdroot=1"
if defined _gd if "!_gd:~1!"==":" set "_gdroot=1"
if defined _gdroot (
    echo.
    echo [ERROR] That is a drive, not a game's *_Data folder.
    call :Log "ABORT: Unity boot.config - drive root"
    call :Pause
    goto MenuApps
)
set "_boottmp=!TEMP!\PerfTweaks_boot_%RANDOM%.config"
set "PT_SRC=!SCRIPT_DIR!boot.config"
set "PT_OUT=!_boottmp!"
set "PT_JW=!_JWCOUNT!"
call :PrepareBootConfig
if errorlevel 1 (
    echo.
    echo [ERROR] Could not prepare boot.config with job-worker-count=!_JWCOUNT!.
    echo   Check that the bundled boot.config is readable and not blank, then try again.
    call :Log "FAIL: PrepareBootConfig workers=!_JWCOUNT!"
    if exist "!_boottmp!" del /f /q "!_boottmp!" >nul 2>&1
    call :Pause
    goto MenuApps
)
rem  pushd into the folder and copy to the bare name, so no command gets a path with spaces.
pushd "!_gd!" 2>nul
if errorlevel 1 (
    echo.
    echo [ERROR] Folder not found or not accessible:
    echo         "!_gd!"
    echo   Check the path and make sure you selected the game's *_Data folder.
    call :Log "ABORT: Unity boot.config - cannot enter path"
    if exist "!_boottmp!" del /f /q "!_boottmp!" >nul 2>&1
    call :Pause
    goto MenuApps
)
rem  What pushd entered may still be a drive root ("\\") or sincript's own folder ("."), whose
rem  boot.config is the template every game's copy is made from: refuse both.
set "_gdhere="
if "!cd:~-1!"=="\" set "_gdhere=a drive, not a game's *_Data folder"
if /i "!cd!\"=="!SCRIPT_DIR!" set "_gdhere=sincript's own folder - its boot.config is the template"
if defined _gdhere (
    popd
    del /f /q "!_boottmp!" >nul 2>&1
    echo.
    echo [ERROR] That is !_gdhere!.
    call :Log "ABORT: Unity boot.config - a drive root or sincript's own folder"
    call :Pause
    goto MenuApps
)
rem  Show the folder pushd entered and ask: nothing is written or backed up before the Y.
echo.
echo   Folder: !cd!
set "_gdn="
for %%F in ("!cd!") do set "_gdn=%%~nxF"
if /i not "!_gdn:~-5!"=="_Data" echo   [WARN] The name does not end in _Data: Unity reads boot.config only from *_Data.
set "_c="
set "_askQ=Put the tuned boot.config in this folder? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" (
    popd
    del /f /q "!_boottmp!" >nul 2>&1
    echo   Nothing was changed.
    call :Pause
    goto MenuApps
)
set "_ubbak=0"
if exist "boot.config" (
    rem  Write-once backup; the check below aborts if none landed, so the original survives.
    if not exist "boot.config.bak" copy /y "boot.config" "boot.config.bak" >nul 2>&1
    if exist "boot.config.bak" set "_ubbak=1"
)
if exist "boot.config" if "!_ubbak!"=="0" (
    popd
    del /f /q "!_boottmp!" >nul 2>&1
    echo.
    echo [ERROR] Could not back up the existing boot.config in:
    echo         "!_gd!"
    echo   Aborting so the game's original is NOT overwritten without a backup. The folder
    echo   may be read-only, or the game is running.
    call :Log "ABORT: Unity boot.config - no backup landed, original left intact"
    call :Pause
    goto MenuApps
)
copy /y "!_boottmp!" "boot.config" >nul
set "_copyerr=!errorlevel!"
popd
del /f /q "!_boottmp!" >nul 2>&1
if !_copyerr! geq 1 goto _ubCopyFail
echo [OK] boot.config placed with job-worker-count=!_JWCOUNT! ^(!_CORESRC!^).
if "!_ubbak!"=="1" echo      The original boot.config is saved beside it as boot.config.bak
call :Log "OK: Unity boot.config -> !_gd! workers=!_JWCOUNT!"
call :Pause
goto MenuApps

:_ubCopyFail
echo.
echo [ERROR] Could not write boot.config into:
echo         "!_gd!"
echo   The folder may be read-only, or boot.config is locked by the running game.
echo   Close the game, run PerfTweaks as administrator, then try again.
call :Log "FAIL: Unity boot.config copy to !_gd!"
call :Pause
goto MenuApps
rem =====================================================================================
:SteamLight
cls
call :Logo
echo ==========================================  SteamLight  ==========================================
echo  Finds your Steam folder, adds a "SteamLight.bat" launcher there and a Desktop shortcut.
echo  It starts Steam with flags that cut RAM/CPU use: single core, no shaders, no Big Picture, etc.
echo  Undo: delete SteamLight.bat from the Steam folder and the SteamLight shortcut from the Desktop.
echo  Run it again to change its start options: each run writes the launcher anew.
echo ==================================================================================================
rem  --- the Steam install folder: :FindSteamDir, shared with the Steam client settings ---
call :FindSteamDir
if errorlevel 1 goto MenuSteam
echo Steam folder: "!_STEAMDIR!"
echo.
set "_c="
set "_askQ=Install SteamLight here and add a Desktop shortcut? [Y/N]: "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuSteam
rem  Steam launch flags. -cef-single-process disables the sandbox too: keep it in the opt-in below.
set "_SLFLAGS=-dev -console -nofriendsui -no-dwrite -nointro -nobigpicture -nofasthtml -nocrashmonitor -noshaders -no-shared-textures -disablehighdpi -cef-in-process-gpu -single_core -cef-disable-d3d11 -disable-winh264 -vrdisable -cef-disable-breakpad"
echo.
echo  One more option saves the most memory: running Steam's web pages in a single process.
echo  It also turns off the sandbox that keeps a compromised store or community page away
echo  from the rest of your PC, so it stays off unless you choose it.
set "_slsp="
set "_askQ=Run Steam's web pages in one process, without the sandbox? (Y/N): "
call :Ask _slsp
if /i "!_slsp!"=="Y" set "_SLFLAGS=!_SLFLAGS! -cef-single-process -cef-disable-sandbox -no-cef-sandbox"
rem  Three more start options, each its own question and left out on anything but Y. They change how
rem  Steam starts, not how games run. -no-browser and -vgui are not offered: what they still do in
rem  current Steam is not established.
echo.
echo  Three more start options, each left out unless you choose it:
set "_slsl="
set "_askQ=Start Steam in the tray, without its main window (-silent)? (Y/N): "
call :Ask _slsl
if /i "!_slsl!"=="Y" set "_SLFLAGS=!_SLFLAGS! -silent"
set "_slus="
set "_askQ=Ask which saved account to use at every start (-userchooser)? (Y/N): "
call :Ask _slus
if /i "!_slus!"=="Y" set "_SLFLAGS=!_SLFLAGS! -userchooser"
echo  Offline mode: online games, the store, downloads, cloud saves and friends may not work.
set "_slof="
set "_askQ=Try to start Steam in offline mode (-offlinemode)? (Y/N): "
call :Ask _slof
if /i "!_slof!"=="Y" set "_SLFLAGS=!_SLFLAGS! -offlinemode"
rem  The launcher lives in the Steam folder and starts the steam.exe beside it. The old one goes
rem  first: a failed write would leave it, old flags and all, behind an [OK].
if exist "!_STEAMDIR!\SteamLight.bat" del /f /q "!_STEAMDIR!\SteamLight.bat" >nul 2>&1
if exist "!_STEAMDIR!\SteamLight.bat" goto _slOldStuck
rem  One redirect for all three lines, so the file cannot end half written.
(
    echo @echo off
    echo taskkill /f /im steam.exe ^>nul 2^>^&1
    echo start "" "%%~dp0steam.exe" !_SLFLAGS!
) > "!_STEAMDIR!\SteamLight.bat"
if exist "!_STEAMDIR!\SteamLight.bat" goto _slWritten
echo [ERROR] Could not write SteamLight.bat - is the Steam folder writable? Run as administrator.
call :Log "FAIL: SteamLight.bat could not be written to !_STEAMDIR!"
call :Pause
goto MenuSteam

:_slOldStuck
echo [ERROR] The old SteamLight.bat could not be replaced ^(read-only, in use, or held by antivirus^):
echo         "!_STEAMDIR!\SteamLight.bat"
echo         It keeps its old flags. Delete it yourself, then run this again.
call :Log "FAIL: old SteamLight.bat could not be deleted in !_STEAMDIR!"
call :Pause
goto MenuSteam

:_slWritten
call :Log "SteamLight written to !_STEAMDIR!\SteamLight.bat"
rem  The flags SteamLight.bat runs, so the log says what each launch does.
set "_LOGMSG=SteamLight flags: !_SLFLAGS!" & call :LogVar _LOGMSG
echo   ^> Creating Desktop shortcut...
rem  Path goes in via env var so an apostrophe cannot break the PS string; exit 1 if no .lnk.
set "PT_SLDIR=!_STEAMDIR!"
start "" /min /wait powershell -NoProfile -Command "$sd=$env:PT_SLDIR; $d=[Environment]::GetFolderPath('Desktop'); $lnk=Join-Path $d 'SteamLight.lnk'; $w=New-Object -ComObject WScript.Shell; $s=$w.CreateShortcut($lnk); $s.TargetPath=(Join-Path $sd 'SteamLight.bat'); $s.WorkingDirectory=$sd; $s.WindowStyle=7; $s.IconLocation=((Join-Path $sd 'steam.exe')+',0'); $s.Description='Launch Steam in lightweight mode'; $s.Save(); if(-not (Test-Path -LiteralPath $lnk)){ exit 1 }"
rem  Capture errorlevel before the next set: in a .cmd a successful set resets it to 0.
set "_slrc=%errorlevel%"
set "PT_SLDIR="
if not "%_slrc%"=="0" (
    echo [OK] SteamLight installed in the Steam folder.
    echo [WARN] Desktop shortcut was not created ^(COM / Desktop redirect / permissions^).
    call :Log "SteamLight: bat OK, Desktop shortcut failed"
) else (
    echo [OK] SteamLight installed in the Steam folder, and a shortcut was placed on your Desktop.
    call :Log "SteamLight desktop shortcut created"
)
if /i "!_slsl!"=="Y" echo      With -silent Steam starts in the tray: open its window from the tray icon.
echo      First launch restarts Steam, so it may take a moment.
call :Pause
goto MenuSteam
rem =====================================================================================
rem  ACTION: Apply hosts
rem =====================================================================================
:ApplyHosts
cls
call :Logo
echo ===================================  Apply custom hosts file  ====================================
echo  Replaces the system hosts file with the bundled blocklist (entries point to 0.0.0.0).
echo  The current hosts is copied into the backup folder first, and kept beside it as hosts.bak
echo  when no hosts.bak is there yet; later runs never overwrite that one. DNS is flushed.
echo  Microsoft Defender may flag a hosts file that blocks Microsoft hosts ^(HostsFileHijack^) and
echo  reset it to the default; allow the detection in Windows Security to keep the list.
echo ==================================================================================================
set "_HOSTS=%SystemRoot%\System32\drivers\etc\hosts"
call :RequireBundledFile hosts "ad/telemetry blocklist for the system hosts file"
if errorlevel 1 goto MenuApps
set "_c="
set "_askQ=Proceed? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuApps
set "_hbak=0"
if exist "%_HOSTS%" (
    set "_fnT=!BACKUP_DIR!\hosts_?.bak" & call :FreshName _hbakdoc
    rem  hosts.bak is write-once, the pristine original; the backup-folder copy is per run.
    rem  Either one satisfies _hbak on purpose: an existing pristine hosts.bak is the better undo.
    if not exist "%_HOSTS%.bak" copy /y "%_HOSTS%" "%_HOSTS%.bak" >nul 2>&1 && call :HostsBakMark
    copy /y "%_HOSTS%" "!_hbakdoc!" >nul 2>&1 && set "_hbak=1"
    if exist "%_HOSTS%.bak" set "_hbak=1"
    call :Log "hosts backup made (hbak=!_hbak!)"
)
if exist "%_HOSTS%" if "!_hbak!"=="0" (
    echo.
    echo [ERROR] Could not back up the current hosts file ^(AV / Controlled Folder Access / read-only^).
    echo         Aborting so your existing hosts is NOT overwritten without a backup. Allow writes to
    echo         hosts or the backup folder, then re-run this action.
    call :Log "ABORT: hosts apply - no backup written, existing hosts left intact"
    call :Pause
    goto MenuApps
)
copy /y "!SCRIPT_DIR!hosts" "%_HOSTS%" >nul
if errorlevel 1 (
    echo.
    echo [ERROR] Could not replace the system hosts file:
    echo         "%_HOSTS%"
    echo   Common causes: Microsoft Defender's hosts-hijack detection ^(Windows Security ^>
    echo   Protection history^), a third-party AV web-shield, or a read-only file. Allow the
    echo   edit there, then re-run this action.
    call :Log "FAIL: apply hosts -> %_HOSTS%"
) else (
    echo [OK] hosts replaced. The original is backed up ^(hosts.bak beside it, and/or the backup folder^).
    set "_LOGMSG=OK: hosts applied from !SCRIPT_DIR!hosts" & call :LogVar _LOGMSG
    call :Run "ipconfig /flushdns"
)
call :Pause
goto MenuApps
rem =====================================================================================
rem  ACTION: Restore / reset hosts
rem =====================================================================================
:RestoreHosts
cls
call :Logo
echo ====================================  Restore / reset hosts  =====================================
echo     1.  Restore from backup (hosts.bak, or Documents hosts_*.bak)
echo     2.  Reset to a clean Windows default (un-blocks everything)
echo     0.  Back
if defined _PK if not defined _PKWAIT if not exist "!_PKDIR!\ready" set "_PK="
if not defined _PK if defined _ruleBtyped set "_ruleB=!_ruleBtyped!"
echo !_ruleB!
set "_HOSTS=%SystemRoot%\System32\drivers\etc\hosts"

:RestoreHosts_ask
set "sel="
call :Pick
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto RestoreHosts_ask
if "!sel!"=="1" goto RestoreHostsBak
if "!sel!"=="2" goto ResetHostsDefault
if "!sel!"=="0" goto MenuApps
goto RestoreHosts

:RestoreHostsBak
rem  hosts.bak counts as the original only when sincript wrote it: the mark holds its size and time.
rem  Otherwise the oldest backup-folder snapshot is closer to the original than a file another tool
rem  left, and a foreign hosts.bak alone is restored only after a Y.
set "_hsrc=" & set "_hswhy=" & set "_hbmk=" & set "_hbsig=" & set "_hbforeign="
if exist "%_HOSTS%.bak" if exist "!BACKUP_DIR!\hostsbak_written.txt" (
    set /p "_hbmk=" <"!BACKUP_DIR!\hostsbak_written.txt"
    for %%F in ("%_HOSTS%.bak") do set "_hbsig=%%~zF %%~tF"
)
if defined _hbmk if "!_hbmk!"=="!_hbsig!" set "_hsrc=%_HOSTS%.bak" & set "_hswhy=the original, kept beside hosts by sincript's first change"
if not defined _hsrc (
    rem  Oldest snapshot by creation time is closest to the original; copy keeps last-write time.
    for /f "delims=" %%F in ('dir /b /od /tc "%%BACKUP_DIR%%\hosts_*.bak" 2^>nul') do (
        if not defined _hsrc set "_hsrc=!BACKUP_DIR!\%%F" & set "_hswhy=the oldest copy in the backup folder"
    )
)
if defined _hsrc if exist "%_HOSTS%.bak" if not "!_hsrc!"=="%_HOSTS%.bak" set "_hbforeign=1"
if not defined _hsrc if exist "%_HOSTS%.bak" goto _rhbForeign
if not defined _hsrc (
    echo [ERROR] No hosts backup found at "%_HOSTS%.bak" or in "!BACKUP_DIR!\hosts_*.bak".
    echo         Use option 2 to reset to a clean Windows default.
    call :Pause
    goto RestoreHosts
)
echo   Backup to restore: !_hsrc!
echo   Why this one:      !_hswhy!
if defined _hbforeign echo   hosts.bak beside hosts is not used: sincript did not write it.
echo   It replaces the hosts file in use now, which is copied to the backup folder first.
set "_c="
set "_askQ=Restore hosts from this backup? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto RestoreHosts
goto _rhbCopy

:_rhbForeign
echo   [WARN] hosts.bak was not written by sincript ^(another tool, or an older version^), so it
echo          may not be your original. Look at it first: "%_HOSTS%.bak"
set "_c="
set "_askQ=Restore it anyway? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto RestoreHosts
set "_hsrc=%_HOSTS%.bak"
echo   Restoring from: !_hsrc!

:_rhbCopy
rem  Snapshot the live file first, as Reset does: entries added since the change survive in it.
set "_hbakdoc="
if exist "%_HOSTS%" set "_fnT=!BACKUP_DIR!\hosts_?.bak" & call :FreshName _hbakdoc
if defined _hbakdoc copy /y "%_HOSTS%" "!_hbakdoc!" >nul 2>&1 || set "_hbakdoc=-"
if "!_hbakdoc!"=="-" (
    echo [ERROR] Could not copy the current hosts file first ^(AV / Controlled Folder Access^).
    echo         Aborting so it is NOT overwritten without a copy.
    call :Log "ABORT: hosts restore - no snapshot of the current hosts"
    call :Pause
    goto RestoreHosts
)
copy /y "!_hsrc!" "%_HOSTS%" >nul
if errorlevel 1 goto _rhbFail
echo [OK] hosts restored from backup.
if defined _hbakdoc echo      The hosts it replaced is saved as !_hbakdoc!
call :Run "ipconfig /flushdns"
call :Pause
goto MenuApps

:_rhbFail
echo [WARN] Restore failed ^(AV tamper protection?^).
call :Pause
goto MenuApps

:HostsBakMark
rem  Records the hosts.bak sincript just wrote (size and last-write time): Restore trusts only that one.
for %%F in ("%_HOSTS%.bak") do >"!BACKUP_DIR!\hostsbak_written.txt" echo %%~zF %%~tF
goto :eof

:ResetHostsDefault
echo   Every entry in hosts goes, blocks included. The file in use now is saved first.
set "_c="
set "_askQ=Reset hosts to the Windows default? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto RestoreHosts
rem  Never overwrite without a landed backup; clear stale _hbakdoc/_hbnew for the final message.
set "_hbakdoc="
set "_hbnew="
set "_hbak=0"
if exist "%_HOSTS%" (
    rem  hosts.bak stays write-once; the backup-folder snapshot keeps a reset recoverable.
    set "_fnT=!BACKUP_DIR!\hosts_?.bak" & call :FreshName _hbakdoc
    if not exist "%_HOSTS%.bak" copy /y "%_HOSTS%" "%_HOSTS%.bak" >nul 2>&1 && set "_hbnew=1"
    if defined _hbnew call :HostsBakMark
    copy /y "%_HOSTS%" "!_hbakdoc!" >nul 2>&1 && set "_hbak=1"
    if exist "%_HOSTS%.bak" set "_hbak=1"
    if "!_hbak!"=="0" (
        echo.
        echo [ERROR] Could not back up the current hosts file ^(AV / Controlled Folder Access / read-only^).
        echo         Aborting so your existing hosts is NOT overwritten without a backup.
        call :Log "ABORT: hosts reset - no backup written, existing hosts left intact"
        call :Pause
        goto RestoreHosts
    )
)
rem  A failed redirect leaves errorlevel alone, so write a temp file and judge the copy.
set "_hdef=!TEMP!\pt_hosts_%RANDOM%%RANDOM%.txt"
(
echo # Copyright ^(c^) 1993-2009 Microsoft Corp.
echo #
echo # This is a sample HOSTS file used by Microsoft TCP/IP for Windows.
echo #
echo # This file contains the mappings of IP addresses to host names. Each
echo # entry should be kept on an individual line. The IP address should
echo # be placed in the first column followed by the corresponding host name.
echo #
echo # localhost name resolution is handled within DNS itself.
echo #	127.0.0.1       localhost
echo #	::1             localhost
) > "!_hdef!"
copy /y "!_hdef!" "%_HOSTS%" >nul 2>&1
set "_hrc=!errorlevel!"
del "!_hdef!" >nul 2>&1
if not "!_hrc!"=="0" (
    echo [WARN] Reset failed - hosts was NOT changed ^(not elevated, or AV tamper protection^).
) else (
    echo [OK] hosts reset to Windows default.
    if defined _hbakdoc if exist "!_hbakdoc!" echo      The file it replaced is saved as !_hbakdoc!
    if defined _hbakdoc if not exist "!_hbakdoc!" if defined _hbnew echo      The file it replaced is saved as hosts.bak, beside it.
    if defined _hbakdoc if not exist "!_hbakdoc!" if not defined _hbnew echo      The file it replaced could NOT be saved - only the oldest original, hosts.bak, remains.
    if exist "%_HOSTS%.bak" echo      The oldest original is kept as hosts.bak ^(Restore / reset hosts ^> 1 brings it back^).
    call :Run "ipconfig /flushdns"
)
call :Pause
goto MenuApps
rem =====================================================================================
rem  ACTION: Disable / enable CPU mitigations
rem =====================================================================================
:DisableMitigations
cls
call :Logo
echo ===============================  Disable CPU mitigations (RISKY)  ================================
echo  Disables Spectre/Meltdown/MDS/SSBD/L1TF ^(bits 0-1^) AND Downfall/GDS ^(bit 25^).
echo  Can improve CPU performance but REDUCES security. Undo: option 2 ^(the secure default^).
echo  For the exact values you had: Backups ^& status ^> Restore a single value backup, the two
echo  ...Memory_Management_*.reg files written at this step - other changes share that name, so
echo  open one in Notepad to see which value it holds.
echo  Writes 0x2000003 to FeatureSettingsOverride and its mask. Bit 25 ^(Downfall^) is no longer
echo  documented by Microsoft ^(KB5029778 dropped it in 2023^); a 24H2 PC tested still honoured it.
echo  Verify after reboot, in an admin PowerShell ^(KB4074629^): Install-Module SpeculationControl,
echo  then Get-SpeculationControlSettings.
echo ==================================================================================================
set "_c="
set "_askQ=Disable mitigations now? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuAdvanced
rem  The restore point is asked after the go-ahead: a side question is not the Y, and declining
rem  the change must not leave a restore point or System Protection switched on behind it.
call :RpNote
set "_rp=Y"
set "_askQ=Create a restore point first? (Y/N): "
call :Ask _rp Y
if /i "!_rp!"=="Y" call :CreateRestorePoint
set "_FAILS=0"
:: 0x2000003 = bits 0-1 Spectre/Meltdown/MDS/SSBD/L1TF + bit 25 Downfall/GDS. KB4073119 documents
:: a mask of 3; it is widened to the same bits so bit 25 is covered. Decimal, as :SafeRegAdd uses set /a.
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" "FeatureSettingsOverride" REG_DWORD 33554435 "Disable CPU mitigations (Spectre/Meltdown + Downfall)"
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" "FeatureSettingsOverrideMask" REG_DWORD 33554435 "Mitigations override mask (covers Downfall bit)"
call :Summary "Mitigations disabled (incl. Downfall/GDS). REBOOT required."
call :RestartNote
call :Pause
goto MenuAdvanced

:EnableMitigations
cls
call :Logo
echo ==============================  Re-enable CPU mitigations (secure)  ==============================
echo  Re-enables CPU mitigations, including Downfall/GDS, to the secure default. REBOOT required.
echo  Undo: Backups ^& status ^> Restore a single value backup ^(Memory_Management_*.reg files^).
set "_c="
set "_askQ=Re-enable CPU mitigations? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuAdvanced
set "_FAILS=0"
:: Override=0 turns all mitigations back on; the mask still covers the Downfall bit 25.
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" "FeatureSettingsOverride" REG_DWORD 0 "Re-enable CPU mitigations (incl. Downfall)"
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" "FeatureSettingsOverrideMask" REG_DWORD 33554435 "Mitigations override mask (covers Downfall bit)"
call :Summary "Mitigations restored to secure default (incl. Downfall/GDS). REBOOT required."
call :RestartNote
call :Pause
goto MenuAdvanced
rem =====================================================================================
rem  ACTION: BCDEdit timer tweaks
rem =====================================================================================
:BcdTimers
cls
call :Logo
echo =====================================  BCDEdit timer tweaks  =====================================
echo  Removes the forced platform clock, forces the platform tick, disables dynamic tick
echo  and sets TSC sync = enhanced. Can help timer-sensitive workloads. REBOOT required.
echo  Option 4 restores all four Windows defaults; values you had set yourself are not saved.
echo ==================================================================================================
call :LaptopAdvisory bcd
set "_c="
set "_askQ=Apply timer tweaks? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuAdvanced
set "_FAILS=0" & set "_RUNTRACK=1"
call :Run "bcdedit /deletevalue useplatformclock"
call :RunMust "bcdedit /set useplatformtick yes"
call :RunMust "bcdedit /set disabledynamictick yes"
call :RunMust "bcdedit /set tscsyncpolicy enhanced"
call :Summary "Timer tweaks applied. REBOOT required."
call :RestartNote
call :Pause
goto MenuAdvanced

:BcdRevert
cls
call :Logo
echo ====================================  Revert BCDEdit timers  =====================================
echo  Restores four Windows timer defaults. REBOOT required. Custom values are NOT saved.
echo  Undo: option 3 reapplies Sincript's tweaks; re-enter any custom values manually.
set "_c="
set "_askQ=Restore Windows timer defaults? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuAdvanced
set "_FAILS=0" & set "_RUNTRACK=1"
call :Run "bcdedit /deletevalue useplatformclock"
call :Run "bcdedit /deletevalue useplatformtick"
call :Run "bcdedit /deletevalue disabledynamictick"
call :Run "bcdedit /deletevalue tscsyncpolicy"
call :Summary "Timer settings reverted to defaults. REBOOT required."
call :RestartNote
call :Pause
goto MenuAdvanced
rem =====================================================================================
rem  ACTION: NVMe flags
rem =====================================================================================
:NvmeFlags
cls
call :Logo
echo ================================  Experimental NVMe driver flags  ================================
echo  Moves NVMe SSDs to Windows' native NVMe driver ^(nvmedisk, Windows 11 24H2 and later^). The four
echo  feature flags no longer do that on patched PCs; EnableNVMeInterface on each controller below is
echo  reported to ^(found by reverse engineering, undocumented^). If a disk switches, Windows may not
echo  start, BitLocker may ask for its recovery key, and drive tools may lose the drive. Back up and
echo  have the BitLocker key first. More, and how to recover: Sincript README, Notes ^& caveats.
echo  Undo: Backups ^& status ^> Restore a single value backup: ...FeatureManagement_Overrides_*.reg
echo  ^(one per flag^) and each controller's ...Device_Parameters_StorPort_*.reg, then reboot.
rem  The controllers are looked up and listed before the question, so a No leaves nothing behind. Where
rem  the lookup finds the switch unsafe on this PC, nothing is offered at all.
call :NvmeCtlList
if defined _nvmeUnsafe echo  Nothing is written on this PC: neither the four flags nor EnableNVMeInterface.
echo ==================================================================================================
if defined _nvmeUnsafe call :Pause
if defined _nvmeUnsafe goto MenuAdvanced
set "_c="
set "_askQ=Apply NVMe flags? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuAdvanced
rem  The restore point is asked after the go-ahead: a side question is not the Y, and declining
rem  the change must not leave a restore point or System Protection switched on behind it.
call :RpNote
set "_rp=Y"
set "_askQ=Create a restore point first? (Y/N): "
call :Ask _rp Y
if /i "!_rp!"=="Y" call :CreateRestorePoint
set "_FAILS=0"
call :NvmeWrite
call :Summary "NVMe flags written. REBOOT required."
call :RestartNote
call :Pause
goto MenuAdvanced

:NvmeCtlList
rem  Looks up the NVMe controllers Microsoft's StorNVMe driver runs and prints them. Out: _nvmeN and
rem  _nvmeId1.._nvmeIdN (their device instance IDs), _nvmeBad (the lookup failed), _nvmeSkip (present
rem  controllers left out for their ID), _nvmeWhy (why EnableNVMeInterface is not written here: old,
rem  nodrv, nostart, kill or vc) and _nvmeUnsafe (nostart or vc: nothing at all may be written, since on a
rem  build where the four flags still work they switch the disk just as well). Used by the menu before its
rem  question and by the presets before they write.
rem  EnableNVMeInterface is read per controller, from Device Parameters\StorPort under the controller's
rem  own Enum key: the "INSTANCE" in the published reg add line stands for that key. Undocumented, found
rem  by reverse engineering storport.sys (revoconner/Windows-11-24h2-nvmedriver and
rem  St1ckyNew/25H2-NVMe-Native-Stack-Support on GitHub). The controllers are the present devices whose
rem  service is stornvme, as St1cky's tool finds them: Intel RST/VMD and vendor NVMe drivers are other
rem  services, so they are never listed. A device Windows keeps for an unplugged controller is not
rem  present and is skipped: a value written there would switch that drive when it comes back. An ID
rem  is kept only when each character passes a call as text; a present controller left out for that
rem  is counted in the .skip file, said before the question and counted as a failure after a yes, so
rem  the screen never says "no controller" while one was dropped. The names, stripped of control
rem  characters and falling back to the ID, go to a file of their own and are only typed, never parsed:
rem  UTF-16 with a BOM, which type converts whole, where UTF-8 reaches the console in raw chunks and can
rem  split a character. Old files of this name are deleted first, and all four must come back, or the
rem  lookup counts as failed: a stale or partial set would list one thing and write another.
rem  The worker also checks, into the .why file, what the sources ask for before the switch: Windows 11
rem  24H2 or later (build 26100) with its nvmedisk.sys (old, nodrv); that driver starting at boot, since a
rem  system disk moved to a driver that does not load at boot cannot start (nostart); no
rem  DisableNativeNVMeStack=1, which overrides the switch (kill); and no VeraCrypt disk filter (vc): it is
rem  registered on the DiskDrive class only, so it does not follow a disk to the native driver, and
rem  revoconner lists VeraCrypt system encryption as making the machine unbootable.
set "_nvmeN=0" & set "_nvmeBad=" & set "_nvmeSkip=0" & set "_nvmeWhy=" & set "_nvmeUnsafe="
set "_nvmeF=!TEMP!\pt_nvme_%RANDOM%%RANDOM%"
del "!_nvmeF!.ids" "!_nvmeF!.txt" "!_nvmeF!.skip" "!_nvmeF!.why" >nul 2>&1
set "PT_NVF=!_nvmeF!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; try{ $c=@(Get-CimInstance -ClassName Win32_PnPEntity -Filter ('Service='+[char]39+'stornvme'+[char]39)) }catch{ exit 2 }; $i=@(); $n=@(); $k=0; foreach($d in $c){ if($d.Present -eq $false){ continue }; $p=[string]$d.PNPDeviceID; if($p -match '^[A-Za-z0-9_&.{}#-]+(\\[A-Za-z0-9_&.{}#-]+)+$'){ $m=([string]$d.Name) -replace '[\x00-\x1f\x7f]',' '; if([string]::IsNullOrWhiteSpace($m)){ $m=$p }; $i+=$p; $n+=('    - '+$m) } else { $k++ } }; $w=''; if([Environment]::OSVersion.Version.Build -lt 26100){ $w='old' } elseif(-not (Test-Path -LiteralPath ($env:SystemRoot+'\System32\drivers\nvmedisk.sys'))){ $w='nodrv' } elseif((Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\nvmedisk' -Name Start -ErrorAction SilentlyContinue).Start -ne 0){ $w='nostart' } elseif((Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\StorPort' -Name DisableNativeNVMeStack -ErrorAction SilentlyContinue).DisableNativeNVMeStack -eq 1){ $w='kill' } else { $f=Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e967-e325-11ce-bfc1-08002be10318}' -ErrorAction SilentlyContinue; if((@($f.UpperFilters)+@($f.LowerFilters)) -contains 'veracrypt'){ $w='vc' } }; [IO.File]::WriteAllLines($env:PT_NVF+'.txt',[string[]]$n,[Text.Encoding]::Unicode); [IO.File]::WriteAllText($env:PT_NVF+'.skip',[string]$k); [IO.File]::WriteAllText($env:PT_NVF+'.why',$w); [IO.File]::WriteAllLines($env:PT_NVF+'.ids',[string[]]$i,(New-Object Text.UTF8Encoding $false))"
set "PT_NVF="
if not exist "!_nvmeF!.ids" set "_nvmeBad=1"
if not exist "!_nvmeF!.txt" set "_nvmeBad=1"
if not exist "!_nvmeF!.skip" set "_nvmeBad=1"
if not exist "!_nvmeF!.why" set "_nvmeBad=1"
if not defined _nvmeBad for /f "usebackq delims=" %%I in ("!_nvmeF!.ids") do (
    set /a _nvmeN+=1
    set "_nvmeId!_nvmeN!=%%I"
)
if not defined _nvmeBad set /p "_nvmeSkip=" <"!_nvmeF!.skip"
if not defined _nvmeBad set /p "_nvmeWhy=" <"!_nvmeF!.why"
if "!_nvmeWhy!"=="nostart" set "_nvmeUnsafe=1"
if "!_nvmeWhy!"=="vc" set "_nvmeUnsafe=1"
echo.
if defined _nvmeBad echo  [WARN] The NVMe controllers could not be listed: only the four flags can be written.
if not "!_nvmeSkip!"=="0" echo  [WARN] !_nvmeSkip! StorNVMe controller^(s^) left out: a character in its device path cannot pass cmd.
if not defined _nvmeBad if not defined _nvmeUnsafe if "!_nvmeN!"=="0" if "!_nvmeSkip!"=="0" echo  No NVMe controller here runs on StorNVMe: only the four flags can be written.
if not "!_nvmeN!"=="0" if not defined _nvmeWhy echo  NVMe controllers on StorNVMe, each to get EnableNVMeInterface:
if not "!_nvmeN!"=="0" if defined _nvmeWhy echo  NVMe controllers on StorNVMe:
if not "!_nvmeN!"=="0" type "!_nvmeF!.txt" 2>nul
if "!_nvmeWhy!"=="old" echo  [i] No native NVMe driver before Windows 11 24H2: EnableNVMeInterface is not written here.
if "!_nvmeWhy!"=="nodrv" echo  [i] nvmedisk.sys, the native NVMe driver, is not on this PC: EnableNVMeInterface is not written.
if "!_nvmeWhy!"=="kill" echo  [i] DisableNativeNVMeStack=1 blocks the native driver here: EnableNVMeInterface is not written.
if "!_nvmeWhy!"=="nostart" echo  [WARN] The nvmedisk driver is not set to start at boot: a switched system disk could not start.
if "!_nvmeWhy!"=="vc" echo  [WARN] VeraCrypt is installed: its disk filter would not follow a disk to the native driver,
if "!_nvmeWhy!"=="vc" echo         and a VeraCrypt system disk would not start.
del "!_nvmeF!.ids" "!_nvmeF!.txt" "!_nvmeF!.skip" "!_nvmeF!.why" >nul 2>&1
goto :eof

:NvmeWrite
rem  The four flags, then EnableNVMeInterface under each controller :NvmeCtlList found, at its own key.
rem  Nothing at all where :NvmeCtlList found that unsafe (_nvmeUnsafe), and no EnableNVMeInterface where
rem  it cannot apply (_nvmeWhy). A failed lookup or a controller it left out is a failure here, counted in
rem  _FAILS and named in _SUMNOTE (else :Summary blames a protected key), not only a warning: the menu
rem  reaches this after its yes, a preset with no question at all.
if defined _nvmeUnsafe echo   [SKIP] NVMe flags - nothing written on this PC, see the [WARN] above.
if defined _nvmeUnsafe call :Log "  SKIP NVMe flags - !_nvmeWhy!"
if defined _nvmeUnsafe goto :eof
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Policies\Microsoft\FeatureManagement\Overrides" "1176759950" REG_DWORD 1 "NVMe flag 1"
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Policies\Microsoft\FeatureManagement\Overrides" "1853569164" REG_DWORD 1 "NVMe flag 2"
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Policies\Microsoft\FeatureManagement\Overrides" "156965516" REG_DWORD 1 "NVMe flag 3"
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Policies\Microsoft\FeatureManagement\Overrides" "735209102" REG_DWORD 1 "NVMe flag 4"
if defined _nvmeWhy echo   [SKIP] EnableNVMeInterface - not written on this PC, see the [i] line above.
if defined _nvmeWhy call :Log "  SKIP EnableNVMeInterface - !_nvmeWhy!"
if not defined _nvmeWhy for /l %%i in (1,1,!_nvmeN!) do call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Enum\!_nvmeId%%i!\Device Parameters\StorPort" "EnableNVMeInterface" REG_DWORD 1 "EnableNVMeInterface on NVMe controller %%i"
if defined _nvmeBad echo         [FAIL] EnableNVMeInterface was NOT written - the NVMe controllers could not be listed.
if defined _nvmeBad call :Log "  FAIL NVMe controller list - EnableNVMeInterface not written"
if defined _nvmeBad if not defined _SUMNOTE set "_SUMNOTE=One of them is EnableNVMeInterface: the NVMe controllers could not be listed."
if defined _nvmeBad set /a _FAILS+=1
if not defined _nvmeWhy if not "!_nvmeSkip!"=="0" echo         [FAIL] EnableNVMeInterface was NOT written for the !_nvmeSkip! controller^(s^) left out above.
if not defined _nvmeWhy if not "!_nvmeSkip!"=="0" call :Log "  FAIL NVMe controllers left out for their device path - !_nvmeSkip!"
if not defined _nvmeWhy if not "!_nvmeSkip!"=="0" if not defined _SUMNOTE set "_SUMNOTE=One of them is EnableNVMeInterface, left out for !_nvmeSkip! controller(s) above."
if not defined _nvmeWhy if not "!_nvmeSkip!"=="0" set /a _FAILS+=_nvmeSkip
goto :eof
rem =====================================================================================
rem  ACTION: Disable IPv6
rem =====================================================================================
:DisableIPv6
cls
call :Logo
echo =========================================  Disable IPv6  =========================================
echo  Sets DisabledComponents=0xFF (disables IPv6 on all interfaces). Do this only if you
echo  know you don't need IPv6. REBOOT needed. To revert: Backups ^& status ^> Restore a
echo  single value backup ^(it holds the DisabledComponents value you had^), or set it to 0.
echo ==================================================================================================
set "_c="
set "_askQ=Disable IPv6? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuAdvanced
set "_FAILS=0"
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters" "DisabledComponents" REG_DWORD 255 "Disable IPv6 (0xFF)"
call :Summary "IPv6 disabled. REBOOT required."
call :RestartNote
call :Pause
goto MenuAdvanced
rem =====================================================================================
rem  ACTION: Memory compression
rem =====================================================================================
:MemCompress
cls
call :Logo
echo ============================  Disable memory compression / combining  ============================
echo  Turns off RAM compression and page combining. Frees a little CPU at the cost of more
echo  RAM pressure on low-memory PCs.
echo  Re-enable both: PowerShell ^> Enable-MMAgent -MemoryCompression -PageCombining
echo ==================================================================================================
set "_c="
set "_askQ=Disable memory compression and page combining? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuAdvanced
rem  PowerShell runs in a separate minimized window: inside this one it changes the console font.
if "%_ELEV%"=="0" (
    echo [WARN] Not elevated - memory compression was NOT changed. Re-run as Administrator.
    call :Pause
    goto MenuAdvanced
)
echo   ^> Disabling memory compression and page combining...
call :Log "EXEC-PS (isolated): Disable-MMAgent -MemoryCompression / -PageCombining"
rem  One try per switch; exit code 1 = memory compression failed, 2 = page combining, 3 = both.
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $e=0; try{ Disable-MMAgent -MemoryCompression }catch{ $e+=1 }; try{ Disable-MMAgent -PageCombining }catch{ $e+=2 }; exit $e"
set "_mmrc=%errorlevel%"
if "%_mmrc%"=="0" (
    echo [OK] Memory compression and page combining disabled. REBOOT to fully apply.
    call :Log "OK: Disable-MMAgent"
) else if "%_mmrc%"=="1" (
    echo [WARN] Page combining was disabled, but memory compression could NOT be. REBOOT to apply
    echo        the change that worked.
    call :Log "FAIL: Disable-MMAgent -MemoryCompression (page combining OK)"
) else if "%_mmrc%"=="2" (
    echo [WARN] Memory compression was disabled, but page combining could NOT be. REBOOT to apply
    echo        the change that worked.
    call :Log "FAIL: Disable-MMAgent -PageCombining (memory compression OK)"
) else (
    echo [ERROR] Memory compression / page combining could not be disabled. Reboot and re-run as Administrator.
    call :Log "FAIL: Disable-MMAgent"
)
set "_mmok=" & for %%r in (0 1 2) do if "%_mmrc%"=="%%r" set "_mmok=1"
if defined _mmok call :RestartNote
call :Pause
goto MenuAdvanced
rem =====================================================================================
rem  ACTION: GPU telemetry off
rem =====================================================================================
:GpuTelemetry
cls
call :Logo
echo ==================================  GPU telemetry / tasks off  ===================================
rem  Test the vendor flags, not GPU, so a machine with both vendors is offered both.
if defined GPU_NV goto GpuNvidia
if defined GPU_AMD goto GpuAmd
echo  No NVIDIA/AMD GPU detected (or detection failed) - no GPU opt-out to offer.
goto GpuVendorSvc

:GpuNvidia
echo  Detected NVIDIA. Disables NVIDIA telemetry tasks and background reporting only. The
echo  large undocumented GPU registry tweaks are NOT applied (they can cause crashes).
echo  Undo: Backups ^& status ^> Revert a telemetry, maintenance or startup undo. The
echo  NVIDIA file is Telemetry_nvidia_*.bat. Registry values: Restore a single value backup.
set "_c="
set "_askQ=Apply NVIDIA telemetry-off? (Y/N): "
call :Ask _c
rem  Declining NVIDIA must not skip AMD on a machine that has both.
if /i not "!_c!"=="Y" goto _gpuNvDone
set "_FAILS=0"
call :DisableNvidiaTelemetryTasks
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Services\nvlddmkm\Global\Startup" "SendTelemetryData" REG_DWORD 0 "NVIDIA telemetry off"
call :SafeRegAdd "HKLM\SOFTWARE\NVIDIA Corporation\NvControlPanel2\Client" "OptInOrOutPreference" REG_DWORD 0 "NVIDIA opt-out"
call :Summary "NVIDIA telemetry / tasks disabled."

:_gpuNvDone
if defined GPU_AMD (
    echo.
    echo  This machine also has an AMD adapter - its opt-out is offered next.
    echo.
    goto GpuAmd
)
goto GpuVendorSvc

:GpuAmd
echo  Detected AMD. Writes the AMD User Experience Program telemetry opt-out, with a backup.
echo  No bulk undocumented AMD register tweaks are applied; those can cause instability.
echo  Undo: Backups ^& status ^> Restore a single value backup ^(HKLM_SOFTWARE_AMD_CN_*.reg^).
set "_c="
set "_askQ=Apply AMD telemetry opt-out? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto GpuVendorSvc
set "_FAILS=0"
call :SafeRegAdd "HKLM\SOFTWARE\AMD\CN" "UserExperienceProgram" REG_DWORD 0 "AMD User Experience Program opt-out"
echo.
call :Summary "AMD User Experience Program opt-out written."
echo      AMD has no single guaranteed switch across driver versions, so to be sure also open
echo      AMD Software ^> Settings ^> Preferences and turn OFF: AMD User Experience Program,
echo      AMD Image Inspector, and Game Adjustment Tracking and Notifications.
goto GpuVendorSvc

:GpuVendorSvc
rem  Intel's System Usage Report (Computing Improvement Program) and AMD's User Experience
rem  Program services, found by the program they run: their service names vary by version
rem  and are not documented. Disabled through :SvcGroupOff, which writes the undo file first.
set "_vsn=0" & set "_vsk="
for /f "delims=" %%L in ('reg query "HKLM\SYSTEM\CurrentControlSet\Services" /s /v ImagePath 2^>nul') do (
    set "_ln=%%L"
    if "!_ln:~0,5!"=="HKEY_" (
        set "_vsk=!_ln:*\Services\=!"
        if not "!_vsk:\=!"=="!_vsk!" set "_vsk="
    ) else if defined _vsk (
        set "_hit="
        if not "!_ln:\Intel\SUR\=!"=="!_ln!" set "_hit=1"
        if not "!_ln:\AUEP=!"=="!_ln!" set "_hit=1"
        if defined _hit (
            set /a _vsn+=1
            set "_vs!_vsn!=!_vsk!"
        )
        set "_vsk="
    )
)
echo.
if "!_vsn!"=="0" (
    echo   [i] No Intel or AMD usage-report service found on this PC.
    call :Pause
    goto MenuAdvanced
)
echo  Usage-report services found: Intel System Usage Report ^(Computing Improvement Program^)
echo  or AMD User Experience Program. Disabling stops their collection; a driver or Intel
echo  Driver ^& Support Assistant update may turn them back on.
echo  Undo: Backups ^& status ^> Revert service changes ^(a Services_*.bat file, written first^).
for /l %%i in (1,1,!_vsn!) do echo     - !_vs%%i!
call :MgmtAdvisory
set "_c="
set "_askQ=Disable these services? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuAdvanced
set "_FAILS=0"
set "_gvsList="
for /l %%i in (1,1,!_vsn!) do call :_gvsOff %%i
rem  Exit 1 means declined, nothing to change or no undo file: nothing changed, and :SvcGroupOff said
rem  why, so only a run that changed something ends with the summary. No S argument: this screen
rem  does not say that S skips the rest, so S at the dependency question is a plain No.
call :SvcGroupOff _gvsList "Intel / AMD usage-report services"
if not errorlevel 1 call :Summary "Intel / AMD usage-report services disabled."
call :Pause
goto MenuAdvanced

:_gvsOff
rem  %1 = index into _vs1.._vsN, each a service name: adds it to _gvsList for :SvcGroupOff, which
rem  checks what depends on it and writes the undo file before it disables and stops it.
set "_gvsList=!_gvsList!|!_vs%~1!"
goto :eof
rem =====================================================================================
rem  ACTION: Shortcut arrows (menu only; HKLM Shell Icons value 29)
rem =====================================================================================
:ShortcutArrows
cls
call :Logo
echo =======================================  Shortcut arrows  ========================================
echo  The small arrow marks an icon as a shortcut. Hiding it applies to every user of this PC.
echo  Hide writes a transparent blank.ico in Sincript's Program Files folder and points HKLM's
echo  Explorer\Shell Icons value 29 at it. Show deletes that value: the Windows default.
echo  The old value is saved to the backup folder first; types other than REG_SZ or REG_DWORD
echo  can only be noted there. The icon file stays, so a saved value can still point at it.
echo  Either change shows after Explorer restarts or at the next sign-in.
echo.
call :ShortcutArrowsRead
call :ShortcutArrowsState
echo.
echo     1.  Hide the arrows
echo     2.  Show the arrows again  (delete the value: the Windows default)
echo     0.  Back
if defined _PK if not defined _PKWAIT if not exist "!_PKDIR!\ready" set "_PK="
if not defined _PK if defined _ruleBtyped set "_ruleB=!_ruleBtyped!"
echo !_ruleB!

:ShortcutArrows_ask
set "sel="
call :Pick
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto ShortcutArrows_ask
if "!sel!"=="1" goto ShortcutArrowsHide
if "!sel!"=="2" goto ShortcutArrowsShow
if "!sel!"=="0" goto MenuApps
goto ShortcutArrows_ask

:ShortcutArrowsRead
set "_saDir=!ProgramW6432!\Sincript"
if not defined ProgramW6432 set "_saDir=!ProgramFiles!\Sincript"
set "_saIcon=!_saDir!\blank.ico"
set "_saType="
set "_saData="
set "_saState=unset"
rem  Keep the whole path, including Program Files, rather than just its first word.
for /f "tokens=2,*" %%a in ('reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons" /v 29 2^>nul ^| findstr /I /C:"REG_"') do (set "_saType=%%a" & set "_saData=%%b")
if not defined _saType goto :eof
set "_saState=other"
if /i not "!_saType!"=="REG_SZ" goto :eof
if /i not "!_saData!"=="!_saIcon!,0" goto :eof
set "_saState=missing"
if exist "!_saIcon!" set "_saState=hidden"
goto :eof

:ShortcutArrowsState
if "!_saState!"=="unset" echo   Currently: not set - arrows are shown ^(Windows default^).
if "!_saState!"=="hidden" echo   Currently: set to Sincript's icon - arrows are hidden.
if "!_saState!"=="missing" echo   Currently: set to Sincript's icon, but the icon file is missing. Hide writes it again.
if "!_saState!"=="other" echo   Currently: set to something else: !_saType! = !_saData!
if defined _saType if /i not "!_saType!"=="REG_SZ" if /i not "!_saType!"=="REG_DWORD" echo   [WARN] The backup can only note this type; it cannot restore this value.
echo   This is the stored setting; Explorer must restart to show a change.
goto :eof

:ShortcutArrowsHide
set "_c="
set "_askQ=Hide the shortcut arrows? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto ShortcutArrows
set "_FAILS=0"
if "!_ELEV!"=="0" (
    echo [WARN] Not elevated - shortcut arrows were NOT changed. Re-run as Administrator.
    call :Pause
    goto MenuApps
)
call :ShortcutArrowsRead
if not exist "!_saDir!" md "!_saDir!" >nul 2>&1
set "PT_SA_ICON=!_saIcon!"
start "" /min /wait powershell -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop'; try{ $sizes = 16,24,32,48,64,128,256; $ms = New-Object IO.MemoryStream; $bw = New-Object IO.BinaryWriter($ms); $bw.Write([UInt16]0); $bw.Write([UInt16]1); $bw.Write([UInt16]$sizes.Count); $offset = 6 + 16 * $sizes.Count; foreach ($s in $sizes) {; $row = [int]([Math]::Ceiling($s / 32) * 4); $len = 40 + $s * $s * 4 + $row * $s; $b = if ($s -ge 256) { 0 } else { $s }; $bw.Write([byte]$b); $bw.Write([byte]$b); $bw.Write([byte]0); $bw.Write([byte]0); $bw.Write([UInt16]1); $bw.Write([UInt16]32); $bw.Write([UInt32]$len); $bw.Write([UInt32]$offset); $offset += $len; }; foreach ($s in $sizes) {; $row = [int]([Math]::Ceiling($s / 32) * 4); $bw.Write([UInt32]40); $bw.Write([Int32]$s); $bw.Write([Int32]($s * 2)); $bw.Write([UInt16]1); $bw.Write([UInt16]32); $bw.Write([UInt32]0); $bw.Write([UInt32]($s * $s * 4 + $row * $s)); $bw.Write([Int32]0); $bw.Write([Int32]0); $bw.Write([UInt32]0); $bw.Write([UInt32]0); $bw.Write((New-Object byte[] ($s * $s * 4))); $mask = New-Object byte[] ($row * $s); for ($i = 0; $i -lt $mask.Length; $i++) { $mask[$i] = 0xFF }; $bw.Write($mask); }; $bw.Flush(); [IO.File]::WriteAllBytes($env:PT_SA_ICON, $ms.ToArray()); $bw.Dispose(); $ms.Dispose(); exit 0 }catch{ exit 1 }"
set "_saRc=!errorlevel!"
set "PT_SA_ICON="
set "_saSize="
if exist "!_saIcon!" for %%F in ("!_saIcon!") do set "_saSize=%%~zF"
if not "!_saRc!"=="0" goto _saIconFail
if not "!_saSize!"=="372526" goto _saIconFail
call :SafeRegAdd "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons" "29" REG_SZ "!_saIcon!,0" "Hide shortcut arrows"
call :ShortcutArrowsRead
if "!_FAILS!"=="0" if not "!_saState!"=="hidden" (
    echo         [FAIL] Value 29 did not read back as Sincript's icon; hiding is not confirmed.
    set /a _FAILS+=1
)
call :Summary "Shortcut arrow setting saved: hidden."
if "!_FAILS!"=="0" call :ShortcutArrowsChanged
call :Pause
goto MenuApps

:_saIconFail
echo         [FAIL] The transparent icon was not written correctly. The registry was left alone.
set /a _FAILS+=1
call :Summary "Shortcut arrows were NOT hidden."
call :Pause
goto MenuApps

:ShortcutArrowsShow
set "_c="
set "_askQ=Show the shortcut arrows again? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto ShortcutArrows
set "_FAILS=0"
if "!_ELEV!"=="0" (
    echo [WARN] Not elevated - shortcut arrows were NOT changed. Re-run as Administrator.
    call :Pause
    goto MenuApps
)
call :SafeRegDelete "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons" "29" "Show shortcut arrows again"
if defined _SRD_ABSENT (
    echo   The value is not set - Windows already uses its default arrow.
    call :Pause
    goto MenuApps
)
call :ShortcutArrowsRead
if "!_FAILS!"=="0" if not "!_saState!"=="unset" (
    echo         [FAIL] Value 29 is still set; showing the arrows is not confirmed.
    set /a _FAILS+=1
)
echo   The icon file stays in Sincript's folder so a backup can still use it.
call :Summary "Shortcut arrow setting removed: Windows default."
if "!_FAILS!"=="0" call :ShortcutArrowsChanged
call :Pause
goto MenuApps

:ShortcutArrowsChanged
set "_saRestart="
set "_askQ=Restart Explorer now so the change shows? Open folder windows will close. (Y/N): "
call :Ask _saRestart
if /i "!_saRestart!"=="Y" goto _saRestartYes
echo   The change shows after the next sign-in.
goto :eof

:_saRestartYes
echo   Restarting this session's Explorer; waiting up to ten seconds for Windows to bring it back...
rem  The worker reports only an exit code, so its minimized window cannot swallow the result.
rem  Explorer is the interactive shell: a fallback start intentionally opens it normally.
start "" /min /wait powershell -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop'; $refreshRc=0; $stage=3; try {; $sid=(Get-Process -Id $PID -ErrorAction Stop).SessionId; function SaExplorers { Get-Process -ErrorAction Stop | Where-Object { $_.ProcessName -eq 'explorer' -and $_.SessionId -eq $sid } }; $old=@(SaExplorers); $oldIds=@($old | ForEach-Object { $_.Id }); try { $refresh=Join-Path $env:SystemRoot 'System32\ie4uinit.exe'; if (Test-Path -LiteralPath $refresh -PathType Leaf) {; $r=Start-Process -FilePath $refresh -ArgumentList '-show' -WindowStyle Hidden -Wait -PassThru -ErrorAction Stop; if ($r.ExitCode -ne 0) { $refreshRc=16 }; }; } catch { $refreshRc=16 }; $stage=4; foreach ($p in $old) { Stop-Process -InputObject $p -Force -ErrorAction Stop }; $stage=3; for ($i=0; $i -le 10; $i++) {; $now=@(SaExplorers); $remaining=@($now | Where-Object { $oldIds -contains $_.Id }); if ($now.Count -gt 0 -and $remaining.Count -eq 0) { exit ($refreshRc + 0) }; if ($i -lt 10) { Start-Sleep -Seconds 1 }; }; if ($remaining.Count -gt 0) { exit ($refreshRc + 4) }; $stage=6; Start-Process -FilePath (Join-Path $env:SystemRoot 'explorer.exe') -ErrorAction Stop; $stage=3; for ($i=0; $i -le 5; $i++) {; if (@(SaExplorers).Count -gt 0) { exit ($refreshRc + 2) }; if ($i -lt 5) { Start-Sleep -Seconds 1 }; }; exit ($refreshRc + 5); } catch { exit ($refreshRc + $stage) }"
set "_saRestartRc=!errorlevel!"
rem  Exit codes 16 + result carry a refresh warning independently of the restart result.
for %%R in (16 18 19 20 21 22) do if "!_saRestartRc!"=="%%R" (
    echo   [WARN] The icon-cache refresh failed; the requested Explorer restart was still attempted.
    set /a _saRestartRc-=16
)
if "!_saRestartRc!"=="0" (
    echo   [OK] Explorer restarted automatically in this session.
    goto :eof
)
if "!_saRestartRc!"=="2" (
    echo   [OK] Explorer restarted: Sincript started it in this session.
    echo   [WARN] Explorer started from this elevated window may run with administrator rights
    echo          until the next sign-in.
    goto :eof
)
if "!_saRestartRc!"=="3" echo   [FAIL] Explorer restart not confirmed: could not read this session's processes.
if "!_saRestartRc!"=="4" echo   [FAIL] Explorer not restarted: could not end this session's old Explorer processes.
if "!_saRestartRc!"=="5" (
    echo   [FAIL] Explorer was started but did not appear in this session within five seconds.
    echo   [WARN] If it appears later, it may run with administrator rights until the next sign-in.
)
if "!_saRestartRc!"=="6" echo   [FAIL] Explorer not restarted: Windows did not accept the request to start it.
if not "!_saRestartRc!"=="3" if not "!_saRestartRc!"=="4" if not "!_saRestartRc!"=="5" if not "!_saRestartRc!"=="6" echo   [FAIL] Explorer restart worker failed or could not start.
echo   The change shows after the next sign-in.
goto :eof


rem =====================================================================================
rem  ACTION: GPU hardware scheduling (HAGS)
rem =====================================================================================
:HagsToggle
cls
call :Logo
echo ================================  GPU hardware scheduling (HAGS)  ================================
echo  HwSchMode in GraphicsDrivers: 2 = on, 1 = off, not set = the driver's default. Takes effect after
echo  a REBOOT.
echo  Needs Windows 10 2004+ and a GPU/driver that supports it; otherwise it is ignored. The
echo  difference is usually small: OFF can help some capture/overlay stutter, but DISABLES features
echo  that need it ON, notably NVIDIA Frame Generation (DLSS 3). Backed up, so it stays reversible.
echo.
rem  Plain reg query, no PowerShell, so this draws instantly. Absent means the driver's default, which
rem  Microsoft documents as off unless the GPU maker turns it on - only Settings shows the live state.
set "_hags="
for /f "tokens=3" %%H in ('reg query "HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" /v HwSchMode 2^>nul ^| findstr /I "HwSchMode"') do set "_hags=%%H"
if not defined _hags        echo   Currently: not set - the driver's default ^(Settings ^> Display ^> Graphics shows which^)
if /i "!_hags!"=="0x2"      echo   Currently: HAGS is ON   ^(HwSchMode = 2^)
if /i "!_hags!"=="0x1"      echo   Currently: HAGS is OFF  ^(HwSchMode = 1^)
if defined _hags if /i not "!_hags!"=="0x1" if /i not "!_hags!"=="0x2" echo   Currently: HwSchMode = !_hags! ^(not a value Windows documents^)
echo   That is the stored value - a change reaches the GPU only after a REBOOT.
echo.
echo     1.  Turn HAGS OFF  (HwSchMode = 1)
echo     2.  Turn HAGS ON   (HwSchMode = 2)
echo     3.  Back to the driver's default  (remove HwSchMode)
echo     0.  Back
if defined _PK if not defined _PKWAIT if not exist "!_PKDIR!\ready" set "_PK="
if not defined _PK if defined _ruleBtyped set "_ruleB=!_ruleBtyped!"
echo !_ruleB!

:HagsToggle_ask
set "sel="
call :Pick
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto HagsToggle_ask
if "!sel!"=="1" goto HagsOff
if "!sel!"=="2" goto HagsOn
if "!sel!"=="3" goto HagsDefault
if "!sel!"=="0" goto MenuAdvanced
goto HagsToggle_ask

:HagsOff
set "_c="
set "_askQ=Turn HAGS off? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto HagsToggle
set "_FAILS=0"
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" "HwSchMode" REG_DWORD 1 "HAGS off"
call :Summary "HAGS set OFF. Reboot for the change to take effect."
call :RestartNote
call :Pause
goto MenuAdvanced

:HagsOn
set "_c="
set "_askQ=Turn HAGS on? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto HagsToggle
set "_FAILS=0"
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" "HwSchMode" REG_DWORD 2 "HAGS on"
call :Summary "HAGS set ON. Reboot for the change to take effect."
call :RestartNote
call :Pause
goto MenuAdvanced

:HagsDefault
set "_c="
set "_askQ=Set HAGS back to the driver's default? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto HagsToggle
set "_FAILS=0"
call :SafeRegDelete "HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" "HwSchMode" "HAGS back to the driver's default"
if defined _SRD_ABSENT (
    call :Pause
    goto MenuAdvanced
)
call :Summary "HwSchMode removed - the driver's default applies after a reboot."
call :RestartNote
call :Pause
goto MenuAdvanced
rem =====================================================================================
rem  ACTION: Windows Update driver installs (one documented policy, on/off)
rem =====================================================================================
:WuDrivers
cls
call :Logo
echo ================================  Windows Update driver installs  ================================
echo  Policy "Do not include drivers with Windows Updates" ^(ExcludeWUDriversInQualityUpdate^).
echo  Blocking stops Windows Update OFFERING drivers - GPU, Wi-Fi, chipset - and the PC maker's
echo  BIOS/UEFI firmware, sent as driver packages and able to carry security fixes. Microsoft
echo  recommends leaving driver updates on. Blocking does not remove what is installed, and
echo  drivers inside Windows' own updates or a feature update still come. Drivers you install
echo  yourself are not affected.
echo  Group Policy Editor ^(gpedit.msc^) writes its own value back. This choice is written there too.
echo.
rem  Plain reg queries only; :WuDrvGpCheck starts PowerShell, so it runs only after a change.
call :WuDrvRead
call :WuDrvStateLine
echo   That is the stored value. Windows Update rereads policy when it restarts: reboot after a change.
call :WuDrvEditionNote
rem  The Policy CSP lists this policy from Windows 10 1607 (build 14393) on. Warning-only.
if defined WIN_BUILD if !WIN_BUILD! LSS 14393 echo   [ADVISORY] Microsoft lists this policy from Windows 10 1607 ^(build 14393^); this is build !WIN_BUILD!.
call :WuDrvFirmwareAdvisory
echo.
echo     1.  Block driver updates   (ExcludeWUDriversInQualityUpdate = 1)
echo     2.  Allow driver updates   (delete the value: "Not configured", the Windows default)
echo     0.  Back
if defined _PK if not defined _PKWAIT if not exist "!_PKDIR!\ready" set "_PK="
if not defined _PK if defined _ruleBtyped set "_ruleB=!_ruleBtyped!"
echo !_ruleB!

:WuDrivers_ask
set "sel="
call :Pick
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto WuDrivers_ask
if "!sel!"=="1" goto WuDrvOff
if "!sel!"=="2" goto WuDrvOn
if "!sel!"=="0" goto MenuAdvanced
goto WuDrivers_ask

:WuDrvOff
set "_c="
set "_askQ=Block driver updates from Windows Update? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto WuDrivers
set "_FAILS=0"
rem  _wdgpc is set only by :WuDrvGpCheck, which skips a failed write: clear any stale value.
set "_wdgpc="
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" "ExcludeWUDriversInQualityUpdate" REG_DWORD 1 "Windows Update driver installs blocked (policy)"
rem  Read the value back: only a DWORD 1 blocks, so anything else, unread included, is a failure.
call :WuDrvRead
if "%_FAILS%"=="0" if not "!_wdst!"=="blocked" (
    echo         [FAIL] The value did not read back as a DWORD 1, so the block is not confirmed.
    set /a _FAILS+=1
)
rem  Once written, check whether the Group Policy Editor sets it too: it would silently undo this.
if "%_FAILS%"=="0" call :WuDrvGpCheck blocked
rem  gpedit override first; unlisted edition, old build or MDM ignoring GP: unverified summary.
if defined _wdgpc goto _wdOffGp
if defined _wdign goto _wdOffIgnored
if not "!_wdedc!"=="listed" goto _wdOffUnverified
if defined WIN_BUILD if !WIN_BUILD! LSS 14393 goto _wdOffUnverified
call :Summary "Windows Update will stop offering drivers once it rereads its policy - restart Windows."
goto _wdOffDone

:_wdOffUnverified
call :Summary "Policy written, but its effect on this edition or build is unverified - restart Windows."
goto _wdOffDone

:_wdOffIgnored
call :Summary "Policy written, but Windows Update is set to ignore Group Policy here - effect unverified."
goto _wdOffDone

:_wdOffGp
set "_SUMCAUSE=Not a failed write: the change was made and read back. The [WARN] above is the reason."
call :Summary "Block written, but the Group Policy Editor will override it - change it in gpedit.msc."

:_wdOffDone
if "%_FAILS%"=="0" call :RestartNote
call :Pause
goto MenuAdvanced

:WuDrvOn
rem  Allow deletes the value, back to Not configured, rather than writing 0, the Disabled state.
set "_c="
set "_askQ=Allow driver updates from Windows Update again? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto WuDrivers
set "_FAILS=0"
set "_wdgpc="
call :SafeRegDelete "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" "ExcludeWUDriversInQualityUpdate" "Windows Update driver installs allowed again (policy removed)"
call :WuDrvRead
if "%_FAILS%"=="0" if not "!_wdst!"=="unset" (
    echo         [FAIL] The value did not read back as deleted, so the default is not confirmed.
    set /a _FAILS+=1
)
if "%_FAILS%"=="0" call :WuDrvGpCheck unset
rem  gpedit value 1 brings the block back; another DWORD keeps drivers allowed but configured.
if "!_wdgpc!"=="keep" goto _wdOnGpKeep
if "!_wdgpc!"=="block" goto _wdOnGpBlock
if defined _wdgpc goto _wdOnGp
if defined _wdign goto _wdOnIgnored
rem  MDM's 1 excludes drivers: with the local value gone, the organization's block is what applies.
if "!_wdst!"=="unset" if /i "!_wdmdm!"=="0x1" set /a _FAILS+=1 & goto _wdOnMdmBlock
call :Summary "Driver updates back to the Windows default - restart Windows so Windows Update rereads it."
goto _wdOnDone

:_wdOnMdmBlock
set "_SUMCAUSE=Not a failed write: the local value is gone. MDM's 1 means blocked - ask your IT."
call :Summary "Policy value removed, but your organization's MDM policy keeps driver updates blocked."
goto _wdOnDone

:_wdOnIgnored
call :Summary "Policy value removed; Windows Update is set to ignore Group Policy here, so MDM decides."
goto _wdOnDone

:_wdOnGpKeep
set "_SUMCAUSE=Not a failed write: the change was made and read back. The [WARN] above is the reason."
call :Summary "Drivers stay allowed, but the Group Policy Editor will put its own value back."
goto _wdOnDone

:_wdOnGpBlock
set "_SUMCAUSE=Not a failed write: the change was made and read back. The [WARN] above is the reason."
call :Summary "Value deleted, but the Group Policy Editor will put its 1 (block) back - change it there."
goto _wdOnDone

:_wdOnGp
set "_SUMCAUSE=Not a failed write: the change was made and read back. The [WARN] above is the reason."
call :Summary "Value deleted, but the Group Policy Editor will put its own value back - change it there."

:_wdOnDone
rem  MDM applies only when no Group Policy value is left and gpedit will not write one back.
if defined _wdmdm if "!_wdst!"=="unset" if not defined _wdgpc echo   [i] Your organization's MDM policy sets this to !_wdmdm! - that value now applies.
if "%_FAILS%"=="0" call :RestartNote
call :Pause
goto MenuAdvanced

:WuDrvRead
rem  Reads the driver policy state with plain reg queries, no PowerShell. Sets:
rem    _wdst  = unset | blocked | allow0 | other | badtype | unread   (the Group Policy value)
rem    _wdtype, _wdraw = its registry type and data as reg query printed them
rem    _wdmdm = data of the MDM (work/school) value when one is configured, else undefined
rem    _wdign = 1 when MDM tells Windows Update to ignore Group Policy, else undefined
rem    _wded  = EditionID ;  _wdedc = listed | home | other | unread
rem  Only DWORD 1 blocks; type is checked first. No EditionID means reg failed: unread, not unset.
rem  For MDM read only the current device key: the default key holds metadata on every PC.
set "_wdst=unset" & set "_wdtype=" & set "_wdraw=" & set "_wdln=" & set "_wdmdm="
set "_wded=" & set "_wdedc=unread" & set "_wdign=" & set "_wdigv="
for /f "delims=" %%L in ('reg query "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" /v ExcludeWUDriversInQualityUpdate 2^>nul ^| findstr /I /C:"REG_"') do set "_wdln=%%L"
if not defined _wdln goto _wdrMdm
set "_wdtd=REG_!_wdln:*REG_=!"
for /f "tokens=1,*" %%a in ("!_wdtd!") do ( set "_wdtype=%%a" & set "_wdraw=%%b" )
set "_wdst=badtype"
if /i not "!_wdtype!"=="REG_DWORD" goto _wdrMdm
set "_wdst=other"
if not defined _wdraw goto _wdrMdm
set "_wdnum="
set /a _wdnum=_wdraw 2>nul
if "!_wdnum!"=="1" set "_wdst=blocked"
if "!_wdnum!"=="0" set "_wdst=allow0"

:_wdrMdm
for /f "tokens=3" %%M in ('reg query "HKLM\SOFTWARE\Microsoft\PolicyManager\current\device\Update" /v ExcludeWUDriversInQualityUpdate 2^>nul ^| findstr /I /C:"REG_"') do set "_wdmdm=%%M"
for /f "tokens=3" %%G in ('reg query "HKLM\SOFTWARE\Microsoft\PolicyManager\current\device\Update" /v IgnoreWindowsUpdateGroupPolicies 2^>nul ^| findstr /I /C:"REG_"') do set "_wdigv=%%G"
if /i "!_wdigv!"=="0x1" set "_wdign=1"
for /f "tokens=3" %%E in ('reg query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v EditionID 2^>nul ^| findstr /I /C:"REG_SZ"') do set "_wded=%%E"
if not defined _wded if "!_wdst!"=="unset" set "_wdst=unread"
if not defined _wded goto :eof
set "_wdedc=other"
if /i "!_wded:~0,4!"=="Core" set "_wdedc=home"
if /i "!_wded:~0,12!"=="Professional" set "_wdedc=listed"
if /i "!_wded:~0,10!"=="Enterprise" set "_wdedc=listed"
if /i "!_wded:~0,9!"=="Education" set "_wdedc=listed"
if /i "!_wded:~0,13!"=="IoTEnterprise" set "_wdedc=listed"
goto :eof

:WuDrvStateLine
rem  One wording for the stored state, shared by this screen and Status. Branch with goto,
rem  never parenthesized blocks: it prints registry text. Group Policy beats MDM by default.
if "!_wdst!"=="blocked" goto _wdslBlocked
if "!_wdst!"=="unset" goto _wdslUnset
if "!_wdst!"=="allow0" goto _wdslAllow0
if "!_wdst!"=="badtype" goto _wdslBad
if "!_wdst!"=="unread" goto _wdslUnread
echo   Currently: ALLOWED  ^(value !_wdraw! - Windows documents only 1 as "exclude drivers"^)
goto _wdslMdm

:_wdslBlocked
echo   Currently: BLOCKED  ^(ExcludeWUDriversInQualityUpdate = 1^)
goto _wdslMdm

:_wdslUnset
if defined _wdmdm goto _wdslMdmOnly
echo   Currently: ALLOWED  ^(not set - the Windows default^)
goto _wdslIgn

:_wdslMdmOnly
if /i "!_wdmdm!"=="0x1" echo   Currently: BLOCKED by your organization  ^(no local value; its MDM policy sets 1^)
if /i not "!_wdmdm!"=="0x1" echo   Currently: ALLOWED  ^(no local value; your organization's MDM policy sets !_wdmdm!^)
goto _wdslIgn

:_wdslAllow0
rem  0 is what the Group Policy Editor writes for "Disabled" - the hint names it.
echo   Currently: ALLOWED  ^(0 = "Disabled", as the Group Policy Editor writes it; same as not set^)
goto _wdslMdm

:_wdslBad
echo   Currently: UNKNOWN  ^(not a DWORD: !_wdtype! - only DWORD 1 is documented^)
goto _wdslMdm

:_wdslUnread
echo   Currently: UNKNOWN - the registry could not be read.
goto :eof

:_wdslMdm
if not defined _wdmdm goto _wdslIgn
echo   [i] Your organization also sets this policy to !_wdmdm!, via work/school management ^(MDM^).
if defined _wdign goto _wdslIgn
echo       By default Group Policy wins over MDM for Windows Update - on a managed PC, ask IT first.

:_wdslIgn
if not defined _wdign goto :eof
echo   [i] Your organization set Windows Update to ignore Group Policy: a local value does nothing.
goto :eof

:WuDrvEditionNote
rem  Warning-only. Long EditionIDs get a line of their own so text stays within console width.
if "!_wdedc!"=="listed" goto _wdenListed
if "!_wdedc!"=="home" goto _wdenHome
if "!_wdedc!"=="unread" goto _wdenUnread
echo   [i] Windows edition: !_wded!
echo       Microsoft does not list it for this policy ^(Pro, Enterprise, Education, IoT^). The
echo       value can be written; whether it takes effect cannot be verified here.
goto :eof

:_wdenListed
echo   [i] Windows edition: !_wded! - Microsoft documents this policy for it.
goto :eof

:_wdenHome
echo   [ADVISORY] Windows edition: !_wded! - a Home edition.
echo              Microsoft documents this policy for Pro, Enterprise, Education and IoT only;
echo              on Home the value can be written, but its effect cannot be verified.
goto :eof

:_wdenUnread
echo   [i] The Windows edition could not be read. Microsoft documents this policy for Pro,
echo       Enterprise, Education and IoT editions.
goto :eof

:WuDrvFirmwareAdvisory
rem  Warning-only. The driver block also holds back laptop firmware sent as driver packages.
if /i not "%MACHINE%"=="laptop" goto :eof
echo   [ADVISORY] This machine looks like a laptop. Laptop makers can ship BIOS/UEFI, battery and
echo              embedded-controller firmware through Windows Update - this blocks that too.
echo              While it is on, check the maker's support site or update tool yourself.
goto :eof

:WuDrvGpCheck
rem  Arg 1 = the state the caller just wrote: blocked or unset. Write path only: starts PowerShell.
rem  Checks whether gpedit's Registry.pol also sets this value; Group Policy would reapply it.
rem  The worker reports the LAST matching entry, set, **del. or **DelVals, since order decides.
rem  A matching end state gets an [i]; anything else a [WARN] counted into _FAILS. Sets _wdgpc:
rem    keep  = after Allow, a DWORD other than 1 - drivers stay allowed, but the value returns ;
rem    block = after Allow, a DWORD 1 - the block returns ;  replace = anything else.
rem  From a 32-bit window System32 redirects to SysWOW64, so Sysnative is used there.
set "_wdgp=" & set "_wdgpd=" & set "_wdgpok=" & set "_wdgpc="
set "_wdpolf=!TEMP!\pt_wdpol_%RANDOM%%RANDOM%.txt"
set "_wdpolsrc=!SystemRoot!\System32\GroupPolicy\Machine\Registry.pol"
if defined PROCESSOR_ARCHITEW6432 set "_wdpolsrc=!SystemRoot!\Sysnative\GroupPolicy\Machine\Registry.pol"
set "PT_WDPOL=!_wdpolf!"
set "PT_WDPOLSRC=!_wdpolsrc!"
start "" /min /wait powershell -NoProfile -Command "$r='unread'; try { $b=$null; try { $b=[IO.File]::ReadAllBytes($env:PT_WDPOLSRC) } catch [IO.FileNotFoundException] { } catch [IO.DirectoryNotFoundException] { }; $r='none'; if ($null -ne $b -and $b.Length -gt 8) { $L=[Text.Encoding]::GetEncoding(28591); $u=[Text.Encoding]::Unicode; $s=$L.GetString($b); $k='[Software\Policies\Microsoft\Windows\WindowsUpdate'+[char]0+';'; $n='ExcludeWUDriversInQualityUpdate'+[char]0+';'; $ps=$L.GetString($u.GetBytes($k+$n)); $pd=$L.GetString($u.GetBytes($k+'**del.'+$n)); $pv=$L.GetString($u.GetBytes($k+'**delvals')); $c=[StringComparison]::OrdinalIgnoreCase; $i=$s.LastIndexOf($ps,$c); $j=[Math]::Max($s.LastIndexOf($pd,$c),$s.LastIndexOf($pv,$c)); if ($j -gt $i) { $r='del' } elseif ($i -ge 0) { $o=$i+$ps.Length; $r='set ?'; if ($b.Length -ge ($o+16) -and [BitConverter]::ToUInt32($b,$o) -eq 4 -and [BitConverter]::ToUInt32($b,$o+6) -eq 4) { $r='set '+[BitConverter]::ToUInt32($b,$o+12) } } } } catch { $r='unread' }; $r | Out-File -LiteralPath $env:PT_WDPOL -Encoding ASCII"
set "PT_WDPOL=" & set "PT_WDPOLSRC="
if exist "!_wdpolf!" for /f "usebackq tokens=1,2" %%a in ("!_wdpolf!") do ( set "_wdgp=%%a" & set "_wdgpd=%%b" )
del "!_wdpolf!" >nul 2>&1
if "!_wdgp!"=="none" goto :eof
if not "!_wdgp!"=="set" if not "!_wdgp!"=="del" goto _wdgcUnread
if "%~1"=="blocked" if "!_wdgp!"=="set" if "!_wdgpd!"=="1" set "_wdgpok=1"
if "%~1"=="unset" if "!_wdgp!"=="del" set "_wdgpok=1"
if defined _wdgpok goto _wdgcSame
set "_wdgpc=replace"
if "%~1"=="unset" if "!_wdgp!"=="set" if "!_wdgpd!"=="1" set "_wdgpc=block"
if "%~1"=="unset" if "!_wdgp!"=="set" if not "!_wdgpd!"=="1" if not "!_wdgpd!"=="?" set "_wdgpc=keep"
call :_wdPolAlign %~1
if "!_lxprc!"=="0" goto :eof
set "_wdlog=WARN: Registry.pol (gpedit.msc) holds ExcludeWUDriversInQualityUpdate as: !_wdgp! !_wdgpd! - Group Policy will re-apply that over this change (%~1)"
call :LogVar _wdlog
if "!_wdgpd!"=="?" set "_wdgpd=a non-DWORD value"
if "!_wdgp!"=="del" echo   [WARN] The Group Policy Editor ^(gpedit.msc^) is set to delete this policy value.
if "!_wdgp!"=="set" echo   [WARN] The Group Policy Editor ^(gpedit.msc^) also sets this policy, to !_wdgpd!.
echo          Group Policy re-applies it at its next refresh or restart - change it in gpedit.msc.
set /a _FAILS+=1
goto :eof

:_wdgcSame
echo   [i] The Group Policy Editor ^(gpedit.msc^) configures this value the same way, so it stays.
goto :eof

:_wdgcUnread
set "_wdlog=INFO: could not read Registry.pol to check whether gpedit.msc also sets ExcludeWUDriversInQualityUpdate"
call :LogVar _wdlog
echo   [i] Could not check whether the Group Policy Editor also sets this policy ^(Registry.pol^).
goto :eof

:_wdPolAlign
rem  %1 = blocked or unset, the choice just written. Make the local policy file match it, after the
rem  same one-time copy the Leftover check uses. A missing backup folder leaves the warning in place.
set "_lxprc=1"
if defined MANAGED goto :eof
if not defined BACKUP_DIR goto :eof
if "!_ELEV!"=="0" goto :eof
if not exist "!BACKUP_DIR!\" goto :eof
set "_lxnm=ExcludeWUDriversInQualityUpdate"
set "_lxpk=SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate"
set "_lxps=!_wdpolsrc!"
if defined _lxpolrdy goto _wdPolWrite
call :_lcPolGo bak
if not "!_lxprc!"=="0" goto :eof
call :_lcPolBat
if not exist "!BACKUP_DIR!\Registry_undo.bat" goto :eof
set "_lxpolrdy=1"

:_wdPolWrite
if "%~1"=="blocked" (call :_lcPolGo set) else (call :_lcPolGo add)
if not "!_lxprc!"=="0" goto :eof
echo   [OK] The local Group Policy now matches this choice.
if not defined _lxpolsaid echo   Undo: Backups ^& status ^> 7 ^(Registry_undo.bat^).
set "_lxpolsaid=1"
set "_wdgpc="
set "_lxprc=0"
goto :eof
rem =====================================================================================
rem  ACTION: Remove stale system actions (reads first; every fix is its own question)
rem =====================================================================================
:StaleActions
cls
call :Logo
echo ================================  Remove stale system actions  ===================================
echo  Finds what Windows still has queued to run at the next start: a disk check ^(chkdsk^), boot-time
echo  programs whose files are gone, and a boot menu that keeps appearing - a leftover Windows entry
echo  or the text-mode menu switched on. Everything is read first and each
echo  fix is its own question. Undo: a .reg backup of the value, and for the boot menu a copy of the
echo  boot configuration in the backup folder ^(bcdedit /import puts it back^). If BitLocker is on, a
echo  boot configuration change can ask for the recovery key at the next start - suspend it first.
echo ==================================================================================================
set "_san=0" & set "_sadid=" & set "_sapart=" & set "_sabak=" & set "_sabdel="
echo.
echo  [Disk check at the next start]
call :_saBoot
echo.
echo  [Boot menu]
if "%_ELEV%"=="0" echo   [i] Skipped: reading the boot configuration needs Administrator.
if "%_ELEV%"=="0" set "_sapart=1"
if not "%_ELEV%"=="0" call :_saBcd
echo.
echo  [Restart pending]
call :_saPending
echo.
if "!_san!"=="0" if not defined _sapart echo [OK] Nothing stale among the actions this checks.
if "!_san!"=="0" if defined _sapart echo [OK] Nothing stale in what could be read - see the [i] lines for what was not.
if "!_san!"=="0" goto _saEnd
if "%_ELEV%"=="0" echo [WARN] Not elevated - nothing can be removed from here. Re-run as Administrator.
if "%_ELEV%"=="0" goto _saEnd
set "_FAILS=0" & set "_RUNTRACK=1"

:_saFixBoot
if "!_saq!"=="0" if "!_sag!"=="0" if defined _sadef goto _saFixBcd
rem  The rewrite passes the kept entries through call and reg add, which drop a double quote and split
rem  at a space after one, so an entry holding one (an antivirus boot scan) would come back changed.
set "_saq2=!_sakeep:"=!"
if defined _sakeep if not "!_saq2!"=="!_sakeep!" (
    echo   [i] A kept start-up entry holds a double quote, which this rewrite cannot carry intact - the
    echo       start-up list is left as it is.
    goto _saFixBcd
)
set "_c="
set "_askQ=Fix the start-up list (drop queued checks and gone programs, keep the default)? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto _saFixBcd
rem  The kept entries in their old order; the default check goes first when it was missing.
set "_sanew=!_sakeep!"
if not defined _sadef if defined _sanew set "_sanew=autocheck autochk *\0!_sanew!"
if not defined _sadef if not defined _sanew set "_sanew=autocheck autochk *"
set "_sadid=1"
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager" "BootExecute" REG_MULTI_SZ "!_sanew!" "Start-up program list without the stale entries"

:_saFixBcd
if not defined _sabok goto _saFixDone
set "_saremain=!_sabn!"
if "!_sabstn!"=="0" goto _saFixMenu
set "_c="
set "_askQ=Delete the !_sabstn! leftover boot menu entry/entries? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto _saFixMenu
call :_saBcdBackup || goto _saFixDone
set "_sadid=1"
rem  A stale default would leave the menu pointing nowhere: hand the default to {current} first.
if defined _sabdefstale call :Run "bcdedit /default {current}"
if defined _sabdefstale if not "!_runrc!"=="0" set /a _FAILS+=1
for %%e in (!_sabstale!) do call :_saBcdDel %%e
set /a _saremain=_sabn-_sabstn
set "_sabdel=1"

:_saFixMenu
if not defined _sabmenuon goto _saFixSeq
set "_c="
set "_askQ=Switch the text-mode boot menu off again (displaybootmenu)? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto _saFixSeq
call :_saBcdBackup || goto _saFixDone
set "_sadid=1"
call :Run "bcdedit /deletevalue {bootmgr} displaybootmenu"
if not "!_runrc!"=="0" set /a _FAILS+=1

:_saFixSeq
if not defined _sabseqon goto _saFixTimeout
set "_c="
set "_askQ=Clear the one-time boot order (bootsequence)? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto _saFixTimeout
call :_saBcdBackup || goto _saFixDone
set "_sadid=1"
call :Run "bcdedit /deletevalue {bootmgr} bootsequence"
if not "!_runrc!"=="0" set /a _FAILS+=1

:_saFixTimeout
rem  Only after leftover entries went: a healthy multi-boot menu is not stale, and timeout 0 would hide it.
if not defined _sabdel goto _saFixDone
if !_saremain! LEQ 1 goto _saFixDone
if "!_sabto!"=="0" goto _saFixDone
echo   !_saremain! entries stay in the menu. A timeout of 0 starts the default one at once, normally
echo   with no menu; Advanced startup ^(Shift+Restart^) still offers the others. The timeout now
echo   ^(!_sabto! s^) is in the saved copy.
set "_c="
set "_askQ=Skip the choice of operating system at start (timeout 0)? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto _saFixDone
call :_saBcdBackup || goto _saFixDone
set "_sadid=1"
call :Run "bcdedit /timeout 0"
if not "!_runrc!"=="0" set /a _FAILS+=1

:_saFixDone
if defined _sadid call :Summary "Stale actions removed - in force from the next start."
if defined _sadid call :RestartNote

:_saEnd
call :Pause
goto MenuAdvanced

:_saBoot
rem  BootExecute is what Session Manager runs first at start-up: the default "autocheck autochk *"
rem  (check the volumes marked dirty), a check queued by chkdsk or chkntfs (/p or /r and a \??\
rem  volume), an exclusion (/k:X, a setting) or another program, a native image in System32.
set "_saq=0" & set "_sag=0" & set "_sakeep=" & set "_sadef=" & set "_saln="
for /f "delims=" %%L in ('reg query "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager" /v BootExecute 2^>nul ^| findstr /I /C:"REG_MULTI_SZ"') do set "_saln=%%L"
if not defined _saln (
    echo   [i] The start-up program list could not be read - nothing judged here.
    set "_sapart=1" & set "_sadef=1"
    goto _saBootDirty
)
set "_sabe=!_saln:*REG_MULTI_SZ=!"
for /f "tokens=*" %%a in ("!_sabe!") do set "_sabe=%%a"
if "!_sabe: =!"=="" set "_sabe="
rem  reg query joins the strings with \0; a | never occurs in them, so it stands in as the separator.
if defined _sabe set "_sabe=!_sabe:\0=|!"

:_saBootNext
if not defined _sabe goto _saBootSum
for /f "tokens=1* delims=|" %%a in ("!_sabe!") do ( set "_sae=%%a" & set "_sabe=%%b" )
call :_saBootOne
goto _saBootNext

:_saBootSum
if not defined _sadef (
    echo   [STALE] The default entry "autocheck autochk *" is missing: a volume marked dirty would not
    echo           be checked at start. The fix below puts it back.
    set /a _san+=1
)
if "!_saq!"=="0" if "!_sag!"=="0" if defined _sadef echo   [OK] No disk check is queued and every boot-time program is in place.

:_saBootDirty
rem  Read-only: Win32_Volume.DirtyBitSet per fixed volume. A dirty volume is checked at the next
rem  start whatever is queued, and only a completed chkdsk clears that - reported, not removed.
set "_sadf=!TEMP!\pt_sadirty_%RANDOM%%RANDOM%.txt"
set "PT_SA_DIRTY=!_sadf!"
del "!_sadf!" >nul 2>&1
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $r=New-Object System.Collections.Generic.List[string]; try{ foreach($v in @(Get-CimInstance Win32_Volume -Filter 'DriveType=3')){ if(-not $v.DriveLetter){ continue }; $d='-'; if($null -ne $v.DirtyBitSet){ $d=[int][bool]$v.DirtyBitSet }; $r.Add('VOL|'+$v.DriveLetter+'|'+$d) }; $r.Add('END|ok') }catch{ $r.Clear(); $r.Add('VOL|unreadable') }; Set-Content -LiteralPath $env:PT_SA_DIRTY -Value $r -Encoding ASCII"
set "PT_SA_DIRTY="
set "_sadok=" & set "_sadn=0"
if exist "!_sadf!" for /f "usebackq tokens=1-3 delims=|" %%a in ("!_sadf!") do (
    if "%%a"=="END" set "_sadok=1"
    if "%%a"=="VOL" if "%%c"=="1" call :_saDirtyVol "%%b"
)
del "!_sadf!" >nul 2>&1
if not defined _sadok echo   [i] Whether a volume is marked dirty could not be read.
if defined _sadok if "!_sadn!"=="0" echo   [OK] No volume is marked dirty.
goto :eof

:_saDirtyVol
set /a _sadn+=1
echo   [i] Volume %~1 is marked dirty: Windows checks it at the next start whatever is queued, and
echo       only a completed chkdsk clears that. Nothing to remove here.
goto :eof

:_saBootOne
rem  _sae = one entry, "autocheck <program> <args>" or "<program> <args>"; the program is a native
rem  image under System32, usually written without .exe. Kept entries are collected in _sakeep.
set "_sat1=" & set "_sat2=" & set "_sar="
for /f "tokens=1,2,*" %%p in ("!_sae!") do ( set "_sat1=%%p" & set "_sat2=%%q" & set "_sar=%%r" )
if not defined _sat1 goto :eof
set "_saprog=!_sat1!" & set "_saargs=!_sat2!"
if defined _sar set "_saargs=!_sat2! !_sar!"
if /i "!_sat1!"=="autocheck" ( set "_saprog=!_sat2!" & set "_saargs=!_sar!" )
if not defined _saargs set "_saargs=-"
if /i not "!_saprog!"=="autochk" goto _saBootProg
rem  A queued check names a volume (\??\X:) or carries /p, /r or /m (chkdsk, chkntfs /c; Windows NT wrote
rem  /m:D); /k: is an exclusion (chkntfs /x); any other form ending in * is the default (chkntfs also
rem  writes /q /v *).
rem  Substitution tests, not a for over the text: a plain for would read the * as a wildcard.
set "_saqd=" & set "_sap= !_saargs! "
if not "!_sap:\??\=!"=="!_sap!" set "_saqd=1"
if not "!_sap: /p=!"=="!_sap!" set "_saqd=1"
if not "!_sap: /r=!"=="!_sap!" set "_saqd=1"
if not "!_sap: /m=!"=="!_sap!" set "_saqd=1"
if defined _saqd (
    echo   [STALE] A disk check is queued for the next start: autochk !_saargs!
    set /a _saq+=1, _san+=1
    goto :eof
)
rem  chkntfs /x writes its exclusion in place of the default ("autochk /k:C *"): ending in *, it still
rem  checks every other dirty volume, so it counts as the default too.
if not "!_sap: /k:=!"=="!_sap!" (
    echo   [i] Excluded from the start-up check ^(chkntfs /x^): autochk !_saargs! - a setting, kept.
    if "!_saargs:~-1!"=="*" set "_sadef=1"
    call :_saKeep
    goto :eof
)
if "!_saargs:~-1!"=="*" ( set "_sadef=1" & call :_saKeep & goto :eof )
echo   [i] Start-up check entry in a form this check does not judge: autochk !_saargs! - kept.
call :_saKeep
goto :eof

:_saBootProg
if not defined _saprog goto :eof
set "_sabad="
for /f "eol=a delims=abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-" %%c in ("!_saprog!") do set "_sabad=1"
if defined _sabad ( echo   [i] Boot-time entry with an unusual name, not judged: !_sae! - kept. & call :_saKeep & goto :eof )
set "_safile=!_saprog!"
if "!_safile:.=!"=="!_safile!" set "_safile=!_safile!.exe"
if exist "%SystemRoot%\System32\!_safile!" ( echo   [i] Boot-time program !_saprog! is installed ^(System32^): kept. & call :_saKeep & goto :eof )
echo   [STALE] Boot-time program !_saprog!: its file is gone from System32, so Windows fails to start it.
set /a _sag+=1, _san+=1
goto :eof

:_saKeep
if defined _sakeep (set "_sakeep=!_sakeep!\0!_sae!") else (set "_sakeep=!_sae!")
goto :eof

:_saBcd
rem  Read-only worker on the BCD WMI provider, so no localized bcdedit text is parsed. For each
rem  entry in the boot manager's display order it tests the entry's own device and loader through
rem  the NT path (\\?\GLOBALROOT\Device\HarddiskVolumeN): novol = the partition or disk is gone, noload =
rem  no loader at its path, nowin = no Windows at its system root, setup = it lives under Windows
rem  Setup's $WINDOWS.~BT work folder (an upgrade leftover), unknown = a device it cannot judge
rem  (ramdisk, VHD, a locked volume) - kept. Only "not found" is gone: a volume that is there but
rem  cannot be read (BitLocker-locked) throws another error. The running entry is always ok. UTF-8 names.
set "_sabf=!TEMP!\pt_sabcd_%RANDOM%%RANDOM%.txt"
set "PT_SA_BCD=!_sabf!"
del "!_sabf!" >nul 2>&1
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $r=New-Object System.Collections.Generic.List[string]; function GetEl($o,$t){ try{ $g=Invoke-CimMethod -InputObject $o -MethodName GetElement -Arguments @{Type=[uint32]$t}; if($g.ReturnValue){ $g.Element } }catch{} }; function San($x){ ([string]$x) -replace '[^\p{L}\p{N} ._()-]','?' }; function State($dev,$path){ if($null -eq $dev){ return 'unknown' }; if($dev.CimClass.CimClassName -eq 'BcdDeviceUnknownData'){ return 'novol' }; if($dev.CimClass.CimClassName -ne 'BcdDevicePartitionData'){ return 'unknown' }; $root='\\?\GLOBALROOT'+$dev.Path+'\'; try{ [void][IO.Directory]::GetFileSystemEntries($root) }catch [IO.DirectoryNotFoundException]{ return 'novol' }catch{ return 'unknown' }; if($path -and -not [IO.File]::Exists($root.TrimEnd('\')+$path)){ return 'noload' }; 'ok' }; try{ $st=(Invoke-CimMethod -Namespace root\wmi -ClassName BcdStore -MethodName OpenStore -Arguments @{File=''}).Store; $bm=Invoke-CimMethod -InputObject $st -MethodName OpenObject -Arguments @{Id='{9dea862c-5cdd-4e70-acc1-f32b344d4795}'}; if(-not $bm.ReturnValue){ throw 'no boot manager' }; $cur=Invoke-CimMethod -InputObject $st -MethodName OpenObject -Arguments @{Id='{fa926493-6f1c-4193-a414-58f0b2456d1e}'}; $curId=''; if($cur.ReturnValue){ $curId=[string]$cur.Object.Id }; $e=GetEl $bm.Object 0x25000004; $r.Add('BM|timeout|'+$(if($e){ [uint64]$e.Integer }else{ '-' })); $e=GetEl $bm.Object 0x26000020; $r.Add('BM|menu|'+$(if($e){ [int][bool]$e.Boolean }else{ '-' })); $e=GetEl $bm.Object 0x23000003; $r.Add('BM|default|'+$(if($e){ [string]$e.Id }else{ '-' })); $e=GetEl $bm.Object 0x24000002; $r.Add('BM|seq|'+$(if($e){ (@($e.Ids) -join ';') }else{ '-' })); $e=GetEl $bm.Object 0x24000001; $ids=@(); if($e){ $ids=@($e.Ids) }; foreach($id in $ids){ $o=Invoke-CimMethod -InputObject $st -MethodName OpenObject -Arguments @{Id=$id}; if(-not $o.ReturnValue){ $r.Add('OS|'+$id+'|unknown|?'); continue }; $d=GetEl $o.Object 0x12000004; $desc='(no name)'; if($d){ $desc=San $d.String }; if($id -eq $curId){ $r.Add('OS|'+$id+'|ok|'+$desc); continue }; $dev=GetEl $o.Object 0x11000001; $pth=GetEl $o.Object 0x12000002; $pts=''; if($pth){ $pts=[string]$pth.String }; $sr=GetEl $o.Object 0x22000002; $srs=''; if($sr){ $srs=[string]$sr.String }; $s=State $(if($dev){ $dev.Device }) $pts; if($s -eq 'ok' -and $srs){ $od=GetEl $o.Object 0x21000001; if($od){ $s2=State $od.Device ($srs.TrimEnd('\')+'\System32\ntoskrnl.exe'); if($s2 -eq 'novol'){ $s='novol' } elseif($s2 -eq 'noload'){ $s='nowin' } } }; if(($pts+'|'+$srs) -match '(?i)\\\$WINDOWS\.~(BT|WS)\\'){ $s='setup' }; $r.Add('OS|'+$id+'|'+$s+'|'+$desc) }; $r.Add('END|ok') }catch{ $r.Clear(); $r.Add('BM|unreadable') }; [IO.File]::WriteAllLines($env:PT_SA_BCD,$r,(New-Object Text.UTF8Encoding $false))"
set "PT_SA_BCD="
set "_sabok=" & set "_sabn=0" & set "_sabstale=" & set "_sabstn=0" & set "_sabto=-" & set "_sabmenu=-" & set "_sabdef=" & set "_sabdefstale=" & set "_sabmenuon=" & set "_sabseq=-" & set "_sabseqon="
call :Utf8On
if exist "!_sabf!" for /f "usebackq tokens=1-4 delims=|" %%a in ("!_sabf!") do (
    if "%%a"=="END" set "_sabok=1"
    if "%%a"=="BM" call :_saBmRec "%%b" "%%c"
    if "%%a"=="OS" call :_saOsRec "%%b" "%%c" "%%d"
)
call :Utf8Off
del "!_sabf!" >nul 2>&1
if not defined _sabok (
    echo   [i] The boot configuration could not be read - nothing judged here.
    set "_sapart=1"
    goto :eof
)
if "!_sabto!"=="-" set "_sabto=30"
if "!_sabmenu!"=="1" (
    echo   [STALE] The text-mode boot menu is switched on ^(displaybootmenu yes^): it shows at every start.
    set /a _san+=1
    set "_sabmenuon=1"
)
if not "!_sabseq!"=="-" (
    echo   [STALE] A one-time boot order is still set ^(bootsequence^): the next start begins with !_sabseq!.
    set /a _san+=1
    set "_sabseqon=1"
)
if "!_sabn!"=="0" echo   [i] No entry is in the boot menu's display order.
if !_sabn! GTR 1 if not "!_sabto!"=="0" echo   [i] !_sabn! entries are offered for !_sabto! s at every start ^(the choice of operating system^).
if !_sabn! GTR 1 if "!_sabto!"=="0" echo   [OK] !_sabn! entries, timeout 0: the default one starts at once, no menu.
if "!_sabn!"=="1" if not "!_sabmenu!"=="1" echo   [OK] One entry and the text-mode menu is off: no boot menu is shown.
goto :eof

:_saBmRec
rem  %1 = timeout, menu or default; %2 = its value from the worker (- when the element is not set).
if "%~1"=="timeout" set "_sabto=%~2"
if "%~1"=="menu" set "_sabmenu=%~2"
if "%~1"=="default" set "_sabdef=%~2"
if "%~1"=="seq" set "_sabseq=%~2"
goto :eof

:_saOsRec
rem  %1 = the entry's id, %2 = ok / novol / noload / nowin / setup / unknown, %3 = its name (sanitized).
set /a _sabn+=1
set "_said=%~1" & set "_sast=%~2" & set "_sads=%~3" & set "_satag=" & set "_sas="
if "!_said!"=="!_sabdef!" set "_satag= (default)"
if "!_sast!"=="ok" echo   [OK] "!_sads!"!_satag! !_said! - its Windows is in place.
if "!_sast!"=="unknown" echo   [i] "!_sads!"!_satag! !_said! - starts from a device this check cannot judge. Kept.
if "!_sast!"=="novol" ( echo   [STALE] "!_sads!"!_satag! !_said! - its disk or partition is no longer here. & set "_sas=1" )
if "!_sast!"=="noload" ( echo   [STALE] "!_sads!"!_satag! !_said! - no Windows loader at its path any more. & set "_sas=1" )
if "!_sast!"=="nowin" ( echo   [STALE] "!_sads!"!_satag! !_said! - no Windows at its system root any more. & set "_sas=1" )
if "!_sast!"=="setup" ( echo   [STALE] "!_sads!"!_satag! !_said! - a leftover of a Windows upgrade ^(it lives under $WINDOWS.~BT^). & set "_sas=1" )
if not defined _sas goto :eof
set /a _sabstn+=1, _san+=1
set "_sabstale=!_sabstale! !_said!"
if "!_said!"=="!_sabdef!" set "_sabdefstale=1"
goto :eof

:_saBcdBackup
rem  One copy of the whole store per visit, before the first change: bcdedit /import puts it back.
if defined _sabak exit /b 0
set "_fnT=!BACKUP_DIR!\BCD_?.bak" & call :FreshName _sabak
set "_sacmd=bcdedit /export "!_sabak!""
call :RunVar _sacmd
if not "!_runrc!"=="0" (
    echo   [FAIL] The boot configuration could not be saved first - the boot menu was left alone.
    set /a _FAILS+=1
    set "_sabak="
    exit /b 1
)
echo   [BACKUP] Boot configuration -^> !_sabak!
exit /b 0

:_saBcdDel
call :Run "bcdedit /delete %~1"
if not "!_runrc!"=="0" set /a _FAILS+=1
goto :eof

:_saPending
rem  Read-only: Windows' own "restart to finish" markers, cleared by the restart that finishes
rem  them - reported, never removed by hand.
set "_sapn=0"
reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending" >nul 2>&1 && ( echo   [i] Windows servicing reports a restart is pending ^(an update waits to finish^). & set /a _sapn+=1 )
reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired" >nul 2>&1 && ( echo   [i] Windows Update reports a restart is pending. & set /a _sapn+=1 )
reg query "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager" /v PendingFileRenameOperations >nul 2>&1 && ( echo   [i] File replacements wait for the next restart ^(PendingFileRenameOperations^). & set /a _sapn+=1 )
if "!_sapn!"=="0" echo   [OK] Windows reports no pending restart.
if not "!_sapn!"=="0" echo       A restart finishes these; nothing here is removed by hand.
goto :eof
rem =====================================================================================
rem  ACTION: Permanent process priority (per .exe)
rem =====================================================================================
:ProcPriority
rem  _ppre is set once the priority list is shown: a no to its question draws this screen again
rem  with the same .exe instead of asking for the name again.
set "_ppre="

:_ppScreen
cls
call :Logo
echo ============================  PERMANENT PROCESS PRIORITY (per .exe)  =============================
echo  Pins a CPU priority that Windows re-applies every time that program starts, via
echo  Image File Execution Options (CpuPriorityClass). Backed up, so it stays reversible.
echo  Use the .exe that ACTUALLY runs (Task Manager -^> Details tab), not a launcher -
echo  High / Above-normal do NOT pass down to child processes. Realtime is not offered
echo  (it can starve Windows and freeze the machine).
echo ==================================================================================================
if defined _ppre goto _ppList
set "_exe="
set /p "_exe=.exe name (e.g. game.exe), blank = cancel: "
if not defined _exe goto MenuAdvanced
set "_exe=!_exe:"=!"
if not defined _exe goto MenuAdvanced
rem  ! and ^ are consumed by delayed expansion, * and ? expand as wildcards in the for below and
rem  call expands a percent sign again: each would put the priority on another program's name.
set "_xb="
for /f "tokens=1* delims=*?%%!" %%a in ("x!_exe!x") do if not "%%b"=="" set "_xb=1"
if not "!_exe:^=!"=="!_exe!" set "_xb=1"
if defined _xb (echo   Use the plain .exe name - no wildcards, percent signs, carets or exclamation marks. & call :Pause & goto MenuAdvanced)
for %%I in ("!_exe!") do set "_exe=%%~nxI"
if not defined _exe goto MenuAdvanced
if /i not "!_exe:~-4!"==".exe" set "_exe=!_exe!.exe"
if /i "!_exe!"==".exe" (echo   Please enter a real .exe name. & call :Pause & goto MenuAdvanced)

:_ppList
set "_ppre=1"
rem  A name too long for one question line is called "this .exe" there; the list names it in full.
set "_ppq=!_exe!"
if not "!_ppq:~48!"=="" set "_ppq=this .exe"
echo.
echo  Priority for !_exe!:
echo     1.  High            (demanding games; use sparingly)
echo     2.  Above normal    (a gentler boost than High)
echo     3.  Normal          (Windows default)
echo     4.  Below normal
echo     5.  Low / Idle      (background apps you want out of the way)
echo     6.  Remove override (delete the setting -^> back to default)
echo     0.  Cancel

:_ppAsk
set "_plv="
set "_pln="
rem  Blank cancels, as on the .exe question; closed input then ends at the Advanced menu's guard. Since round 7
rem  the rows take a click and 0 is Enter's default, so Enter alone still cancels while the click helper serves.
set "sel="
call :Pick 0
if not defined sel goto MenuAdvanced
if "!sel!"=="0" goto MenuAdvanced
if "!sel!"=="6" goto _ppRemove
if "!sel!"=="1" (set "_plv=3" & set "_pln=High")
if "!sel!"=="2" (set "_plv=6" & set "_pln=Above normal")
if "!sel!"=="3" (set "_plv=2" & set "_pln=Normal")
if "!sel!"=="4" (set "_plv=5" & set "_pln=Below normal")
if "!sel!"=="5" (set "_plv=1" & set "_pln=Low/Idle")
rem  Anything else asks again, under the list printed again (round 7's part 4c, R4: a run of wrong answers never
rem  scrolls the rows out of the window): the .exe typed above is kept.
if not defined _plv (echo   [ERROR] Pick a number from 0 to 6. & goto _ppList)
set "_c="
set "_askQ=Set !_ppq! to !_pln! priority? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto _ppScreen
set "_FAILS=0"
call :SafeRegAdd "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\!_exe!\PerfOptions" "CpuPriorityClass" REG_DWORD !_plv! "Priority !_pln! for !_exe!"
echo.
call :Summary "!_exe! priority set to !_pln!. Close and reopen the program for it to take effect."
call :Pause
goto MenuAdvanced

:_ppRemove
set "_c="
set "_askQ=Remove the priority setting for !_ppq!? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto _ppScreen
set "_FAILS=0"
call :SafeRegDelete "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\!_exe!\PerfOptions" "CpuPriorityClass" "Remove priority override for !_exe!"
echo.
if defined _SRD_ABSENT (
    echo [SKIP] No priority override exists for !_exe! - check the exact .exe name in Task Manager ^> Details.
    call :Pause
    goto MenuAdvanced
)
call :Summary "Priority override for !_exe! removed (back to Windows default)."
call :Pause
goto MenuAdvanced
rem =====================================================================================
rem  ACTION: Backups & status
rem =====================================================================================
:DoRestorePoint
cls
call :Logo
echo =====================================  Create restore point  =====================================
rem  Turning System Protection on is a lasting change of its own: when it would happen, ask.
call :RpNote
if /i "!_rpst!"=="on" goto _drpGo
set "_c="
set "_askQ=Create the restore point anyway? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuBackups

:_drpGo
call :CreateRestorePoint
call :Pause
goto MenuBackups

:DoRegBackup
cls
call :Logo
echo =====================================  Full registry backup  =====================================
call :CreateRegBackup
call :Pause
goto MenuBackups

:Status
cls
call :Logo
echo ========================================  CURRENT STATUS  ========================================
rem  Same header as the main menu, so the two screens never disagree about the machine.
call :DetectSysDisk
call :DetectUndervolt
rem  Collects the session's one refresh-rate measurement; it does not start a new one.
call :DetectRefresh
call :Header
echo --------------------------------------------------------------------------------------------------
echo [Hardware probes]  (these drive the [ADVISORY] lines, and nothing else)
echo   Machine class = %MACHINE%   ^(ACPI battery present = laptop^)
echo   Windows disk  = %SYSDISK%   ^(seek-penalty probe; feeds the SysMain advisory^)
if defined UVTOOL echo   Undervolt    = !UVTOOL! found - a tool that CAN undervolt is installed.
if defined UVTOOL echo                  This cannot read the actual offset, only that the tool is here.
if not defined UVTOOL echo   Undervolt    = no known tool found ^(ThrottleStop / Intel XTU / Ryzen Master^)
if not defined UVTOOL echo                  That is NOT proof you are not undervolted - a BIOS/EFI offset
if not defined UVTOOL echo                  leaves no trace this can see. Treat it as "unknown", not "no".
call :_hzShow
call :MgmtShow
echo [Disk]  system drive free space
call :FreeSpaceSnap
if defined _FREE_HUMAN ( echo   !_FREE_HUMAN! ) else ( echo   could not measure )
echo [Power plan]
for /f "tokens=*" %%i in ('powercfg /getactivescheme') do echo   %%i
echo [Hibernation]  (0x0 = off, 0x1 = on)
call :ShowReg "HKLM\SYSTEM\CurrentControlSet\Control\Power" "HibernateEnabled"
echo [Min processor state]  (this script can set 5%%)
rem  Per-call temp file names, so two open sincript windows cannot read or delete each other's.
set "_mps=!TEMP!\pt_mps_%RANDOM%%RANDOM%.txt"
set "PT_MPS=!_mps!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; $g=[regex]::Match(((powercfg /getactivescheme) -join ' '),'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}').Value; $p='HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\'+$g+'\54533251-82be-4824-96c1-47b60b740d00\893dee8e-2bef-41e0-89c6-b55d0929964c'; $ac=(Get-ItemProperty -Path $p).ACSettingIndex; $dc=(Get-ItemProperty -Path $p).DCSettingIndex; if($ac -eq $null -and $dc -eq $null){ $s='  (using scheme default)' } else { $sa=if($ac -ne $null){'AC='+$ac+'%%'}else{'AC=scheme default'}; $sd=if($dc -ne $null){'DC='+$dc+'%%'}else{'DC=scheme default'}; $s='  '+$sa+'   '+$sd }; $s | Out-File -LiteralPath $env:PT_MPS -Encoding ASCII"
set "PT_MPS="
if exist "!_mps!" ( type "!_mps!" & del "!_mps!" >nul 2>&1 )
echo [DNS - adapters with DNS configured]
set "_dnsf=!TEMP!\pt_dns_%RANDOM%%RANDOM%.txt"
set "PT_DNSF=!_dnsf!"
start "" /min /wait powershell -NoProfile -Command "function Wu8($p){ [IO.File]::WriteAllLines($p,[string[]]@($input),(New-Object Text.UTF8Encoding $false)) }; try{ $r=@(Get-DnsClientServerAddress -AddressFamily IPv4 -ErrorAction Stop) }catch{ @('  (could not read the DNS settings - the DNS client did not answer)') | Wu8 $env:PT_DNSF; exit }; $l=@($r | Where-Object {$_.ServerAddresses} | ForEach-Object { '  ' + $_.InterfaceAlias + ': ' + ($_.ServerAddresses -join ', ') }); if($l.Count -eq 0){ $l=@('  (no adapter has a DNS server set)') }; $l | Wu8 $env:PT_DNSF"
set "PT_DNSF="
call :Utf8On
if exist "!_dnsf!" type "!_dnsf!"
call :Utf8Off
del "!_dnsf!" >nul 2>&1
echo [Key tweaks]
call :ShowReg "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" "NetworkThrottlingIndex"
call :ShowReg "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" "SystemResponsiveness"
call :ShowReg "HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl" "Win32PrioritySeparation"
call :ShowReg "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" "LargeSystemCache"
call :ShowReg "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" "FeatureSettingsOverride"
call :ShowReg "HKCU\System\GameConfigStore" "GameDVR_Enabled"
call :ShowReg "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\GameDVR" "AppCaptureEnabled"
call :ShowReg "HKCU\SOFTWARE\Policies\Microsoft\Windows\Explorer" "DisableSearchBoxSuggestions"
call :ShowReg "HKLM\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters" "DisabledComponents"
echo [GPU scheduling / HAGS]  (0x2 = on, 0x1 = off, not set = the driver's default; Advanced ^> 9)
call :ShowReg "HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" "HwSchMode"
echo [Shortcut arrows]  (all users; Apps ^& files ^> 10)
call :ShortcutArrowsRead
call :ShortcutArrowsState
echo [Windows Update drivers]  (ExcludeWUDriversInQualityUpdate policy; toggle under Advanced ^> 11)
call :WuDrvRead
call :WuDrvStateLine
if "!_wdst!"=="blocked" if not "!_wdedc!"=="listed" call :WuDrvEditionNote
echo [TCP global]
netsh int tcp show global | findstr ":"
echo [CPU mitigations] FeatureSettingsOverride above: 0x2000003 ^(33554435^)=all off incl.
echo                   Downfall; 0x3=Spectre/Meltdown off only; 0/^(not set^)=all on.
echo                   Detail, in an admin PowerShell: Install-Module SpeculationControl, then
echo                   Get-SpeculationControlSettings ^(KB4074629^).
echo [Memory compression]  (True = on, the default; False = off - Advanced, a preset or another tool)
rem  Get-MMAgent refuses a non-administrator, with an error that does not stop it: ask for Stop.
if "%_ELEV%"=="0" echo   (needs administrator rights to read)
if "%_ELEV%"=="0" goto _stMmaDone
set "_mma=!TEMP!\pt_mma_%RANDOM%%RANDOM%.txt"
set "PT_MMA=!_mma!"
start "" /min /wait powershell -NoProfile -Command "try{ $m=Get-MMAgent -ErrorAction Stop; if(-not $m){ throw 'none' }; $s='  MemoryCompression=' + $m.MemoryCompression + '   PageCombining=' + $m.PageCombining }catch{ $s='  (MMAgent not available on this system)' }; $s | Out-File -LiteralPath $env:PT_MMA -Encoding ASCII"
set "PT_MMA="
if exist "!_mma!" ( type "!_mma!" & del "!_mma!" >nul 2>&1 )

:_stMmaDone
call :PageFileStatus
echo [hosts file]
rem  Kept flat: the escaped redirect in the find line would need different escaping in a block.
set "_hostsf=%SystemRoot%\System32\drivers\etc\hosts"
set "_hlines="
if exist "%_hostsf%" for /f %%c in ('find /c /v "" ^< "%_hostsf%"') do set "_hlines=%%c"
if defined _hlines echo   !_hlines! lines total
if not defined _hlines echo   ^(hosts file not found or unreadable^)
echo [OpenAsar]  (newest app-* of each Discord; a mod keeps the original as _app.asar and loads it)
set "_asarf=!TEMP!\pt_asar_%RANDOM%%RANDOM%.txt"
set "PT_ASARF=!_asarf!"
start "" /min /wait powershell -NoProfile -Command "$out=@(); foreach($f in 'Discord','DiscordPTB','DiscordCanary'){ $b=Join-Path $env:LOCALAPPDATA $f; if(-not (Test-Path -LiteralPath $b)){ continue }; $d=Get-ChildItem -LiteralPath $b -Directory -Filter 'app-*' -ErrorAction SilentlyContinue | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'resources') } | Sort-Object { try{[version]($_.Name -replace '^app-','')}catch{[version]'0.0'} } -Descending | Select-Object -First 1; if(-not $d){ $out+=('  '+$f+': no app-*\resources folder'); continue }; $r=Join-Path $d.FullName 'resources'; $mod=$false; foreach($n in '_app.asar','app.orig.asar','app.asar.orig'){ if(Test-Path -LiteralPath (Join-Path $r $n)){ $mod=$true } }; $parts=@(); foreach($n in 'app.asar','_app.asar','app.orig.asar','app.asar.orig'){ $p=Join-Path $r $n; if(-not (Test-Path -LiteralPath $p)){ continue }; $len=(Get-Item -LiteralPath $p).Length; if(($n -eq 'app.asar' -and $mod) -or $len -lt 8KB){ $v='mod loader' } elseif($len -lt 1MB){ $v='OpenAsar' } else { $v='stock Discord' }; $parts+=($n+' '+[math]::Round($len/1KB)+' KB ('+$v+')') }; if($parts.Count -eq 0){ $parts+='no app.asar' }; $out+=('  '+$f+' '+$d.Name+': '+($parts -join ', ')) }; if($out.Count -eq 0){ $out+='  (no Discord install found)' }; $out | Out-File -LiteralPath $env:PT_ASARF -Encoding ASCII"
set "PT_ASARF="
if exist "!_asarf!" ( type "!_asarf!" & del "!_asarf!" >nul 2>&1 )
echo ==================================================================================================
call :Pause
goto MenuBackups
rem =====================================================================================
rem  ACTION: Apply recommended safe set
rem =====================================================================================
:ApplyRecommended
cls
call :Logo
echo ==================================  Apply recommended safe set  ==================================
echo  Runs Cleanup + Privacy + Performance + Power + Network core tweaks with no prompts.
echo  The power core switches to Ultimate Performance ^(High if Ultimate is missing^) and sets
echo  sleep to never. On a laptop, or if you undervolt, use menu 4 and pick High or Balanced.
echo  Optional/risky items are NOT included. A restore point first is strongly advised.
echo ==================================================================================================
call :LaptopAdvisory
set "_c="
set "_askQ=Proceed with the recommended set? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MainMenu
rem  The restore point is asked after the go-ahead: a side question is not the Y, and declining
rem  the change must not leave a restore point or System Protection switched on behind it.
call :RpNote
set "_rp=Y"
set "_askQ=Create a System Restore Point now? (Y/N): "
call :Ask _rp Y
if /i "!_rp!"=="Y" call :CreateRestorePoint
rem  _RUNTRACK on: this path runs all five cores, the most sc/schtasks/powercfg calls of any.
set "_PWBAK_FILE=" & set "_PWBAKFAIL="
set "_TLBAK_FILE="
rem  Clear _PWPLAN so a plan picked on menu 4 earlier in the session is not inherited.
set "_PWPLAN="
set "_FAILS=0" & set "_RUNTRACK=1"
call :DoCleanupCore
call :DoPrivacyCore
call :DoPerformanceCore
call :DoPowerCore
call :DoNetworkCore
echo.
call :Summary "Recommended set applied. Reboot recommended."
call :RestartNote
call :Pause
goto MainMenu
rem =====================================================================================
rem  INFO: What was excluded
rem =====================================================================================
:Excluded
cls
call :Logo
echo =================================  What was left out (and why) - 1 of 3  =========================
echo  This script intentionally does NOT include, by category:
echo.
echo  Security-weakening (excluded):
echo    - Disabling Windows Defender, Firewall, UAC or SmartScreen
echo    - Removing the "downloaded from the Internet" warning on executables
echo    - Fully disabling Windows Update or faking its server (Advanced ^> 11 stops only DRIVER installs)
echo    - Disabling VBS / HVCI via buggy boot edits
echo    - Boot flags that turn off DEP, anti-malware early launch, or the hypervisor
echo      (those also break WSL2 / Hyper-V / Sandbox)
echo    - Regrouping svchost services (SvcHostSplitThresholdInKB) - Microsoft splits them
echo      on purpose for isolation and reliability, and documents the RAM saved as modest.
echo.
call :Pause
:_excludedPage2
cls
call :Logo
echo =================================  What was left out (and why) - 2 of 3  =========================
echo  Placebo / obsolete / harmful (excluded):
echo    - XP-era "memory optimization" registry values (fixed pool/cache sizes etc.)
echo    - Forcing the large system file cache on by default (it is opt-in under Performance)
echo    - Turning ON the page-file wipe at shutdown as a tweak: it is a security setting that
echo      only slows shutdown ^(Performance tweaks offers to turn it back OFF^)
echo    - Clearing the Prefetch folder (Windows rebuilds it; first launches just get slower)
echo    - Disabling the prefetcher itself (EnablePrefetcher=0) - same cost as above, made
echo      permanent, and near zero gain on an SSD (SysMain on/off is offered separately)
echo    - Lowering ServicesPipeTimeout to 30000 - 30 s already IS the Windows default, so
echo      it changes nothing, and it would silently undo a 60000 fix if you ever needed one
echo    - Firewall rules that block Google/YouTube IP ranges to "stop throttling" (a myth)
echo    - Deprecated TCP options (Chimney/NetDMA) removed by Microsoft years ago
echo    - Hardcoded MTU and other link-specific values copied from another PC
echo    - Uninstalling old Windows 7/8.1 "telemetry" updates (irrelevant on 10/11)
echo    - Bulk undocumented GPU registry dumps (only vendor telemetry-off is kept, in Advanced)
echo    - Raising TdrDelay or setting TdrLevel=0 to "fix" display driver resets (driver-testing keys)
echo.
call :Pause
:_excludedPage3
cls
call :Logo
echo =================================  What was left out (and why) - 3 of 3  =========================
echo  From the gaming optimization guide (left out on purpose):
echo    - Windows activation scripts (MAS) - licensing/trust, not a performance tweak
echo    - Replacing Defender with a third-party AV (e.g. Panda) - no FPS gain, changes security
echo    - Aggressive RAM / standby "cleaners" (ISLC empty-standby-list) - placebo to harmful
echo    - Forcing MSI mode, and NIC edits (jumbo frames, offloads) - the guide advises against these
echo.
echo  Note: disabling CPU mitigations, the large system cache, and SteamLight's single-process
echo  mode (it turns off Steam's browser sandbox) ARE available, but only as explicit opt-in
echo  choices (Advanced / Performance / Apps ^& files) - never in the recommended set.
echo  If another tool set the svchost, prefetcher or 30000 timeout values, System tools ^> 4 finds them.
echo ==================================================================================================
call :Pause
goto MainMenu
rem =====================================================================================
rem  HELPERS
rem =====================================================================================
:Logo
rem  Every screen draw clears the :NoInput empty-read counter, so only repeats of one prompt count.
set "_NOIN=0"
echo.
if defined _VT <nul set /p "=!_cAccent!"
echo                                         SSSS   III   N   N
echo                                         S       I    NN  N
echo                                         SSSS    I    N N N
echo                                             S   I    N  NN
echo                                         SSSS   III   N   N
if defined _VT <nul set /p "=!_cReset!"
echo.
exit /b 0
rem =====================================================================================
rem  COMMAND LINE:  PerfTweaks.cmd /preset:NAME [/dns:VALUE] [/plan:VALUE] [/norestore]
rem =====================================================================================
:CliHelp
echo.
echo  sincript - Windows 10/11 optimizer
echo.
echo  Run with no arguments for the interactive menu, or drive one preset unattended:
echo.
echo     PerfTweaks.cmd /preset:NAME [/dns:VALUE] [/plan:VALUE] [/norestore]
echo.
echo     /preset:light      cleanup + privacy + network cores
echo     /preset:moderate   the recommended safe set (cleanup, privacy, performance,
echo                        power, network)
echo     /preset:heavy      the safe set plus the aggressive extras
echo                        ^(with the native NVMe switch: see the README, Notes ^& caveats^)
echo     /preset:NAME       any NAME.preset file in sincript_presets\
echo.
echo     /dns:VALUE         cloudflare ^| google ^| quad9 ^| an IPv4 address.
echo                        Omit it and DNS is left as it is: an unattended run does not guess.
echo     /plan:VALUE        ultimate ^| high ^| balanced - which power scheme a preset
echo                        containing power=1 activates. Unset means ultimate.
echo                        ON A LAPTOP RUNNING AN UNDERVOLT, PASS high OR balanced: ultimate
echo                        pins sustained max clocks, where a stable undervolt can fail with a
echo                        machine check (bugcheck 0x124). An unattended run does not ask.
echo     /norestore         skip the System Restore Point (it is created by default).
echo     /?                 this help.
echo.
echo  Requires an elevated window: unlike the menu, a /preset: run never relaunches itself, so its
echo  exit code is the work's. Run it from an elevated prompt or a task with highest privileges,
echo  as your own account: as SYSTEM it is refused. A custom preset with any problem line is refused.
echo.
echo  Exit codes:  0 applied cleanly   1 applied with failures   3 not elevated
echo               2 bad usage, or no writable backup folder
echo.
exit /b 0

:CliRun
rem  One preset, no prompts, a real exit code; same routines as the menu so they cannot drift.
if defined _CLIBAD (
    echo [ERROR] Unrecognized option, or an option with no value: !_CLIBAD!
    echo         Run  PerfTweaks.cmd /?  for the accepted options.
    exit /b 2
)
if not defined _CLIPRESET (
    echo [ERROR] No preset given. The command line needs /preset:NAME - on its own,
    echo         an option like /norestore has nothing to apply.
    echo         Run  PerfTweaks.cmd /?  for the accepted options.
    exit /b 2
)
rem  Validate /dns: with the menu's checker before anything is applied.
if defined _CLIDNS (
    set "_dnsok="
    if /i "!_CLIDNS!"=="cloudflare" set "_dnsok=1"
    if /i "!_CLIDNS!"=="google"     set "_dnsok=1"
    if /i "!_CLIDNS!"=="quad9"      set "_dnsok=1"
    if not defined _dnsok set "_IPCHK=!_CLIDNS!" & call :_ip4_ok && set "_dnsok=1"
    if not defined _dnsok (
        echo [ERROR] /dns:!_CLIDNS! is not valid - use cloudflare, google, quad9 or an IPv4 address.
        exit /b 2
    )
)
if defined _CLIPLAN (
    set "_planok="
    if /i "!_CLIPLAN!"=="ultimate" set "_planok=1"
    if /i "!_CLIPLAN!"=="high"     set "_planok=1"
    if /i "!_CLIPLAN!"=="balanced" set "_planok=1"
    if not defined _planok (
        echo [ERROR] /plan:!_CLIPLAN! is not valid - use ultimate, high or balanced.
        exit /b 2
    )
)
rem  ---- resolve and fully validate the preset BEFORE anything is changed ----
rem  Read-only until the validated marker below: a typo must abort before anything changes.
set "_CLIKIND=builtin"
if /i "!_CLIPRESET!"=="light"    goto _cliResolved
if /i "!_CLIPRESET!"=="moderate" goto _cliResolved
if /i "!_CLIPRESET!"=="heavy"    goto _cliResolved
set "_CLIKIND=custom"
rem  NAME becomes a path, so it is whitelisted: letters, digits, _ . -; double dots checked apart.
rem  No pipe: a piped child re-parses it. eol=A closes the semicolon hole; A itself is allowed.
set "_pnbad="
for /f "eol=A delims=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_.-" %%X in ("!_CLIPRESET!") do set "_pnbad=1"
if defined _pnbad goto _cliBadName
if not "!_CLIPRESET!"=="!_CLIPRESET:..=!" goto _cliBadName
set "_pfile=!SCRIPT_DIR!sincript_presets\!_CLIPRESET!.preset"
if not exist "!_pfile!" (
    echo [ERROR] No such preset: !_CLIPRESET!
    echo         Expected a built-in ^(light / moderate / heavy^) or this file:
    echo           !_pfile!
    set "_LOGMSG=CLI abort: preset file not found - !_pfile!" & call :LogVar _LOGMSG
    exit /b 2
)
rem  A "!" on a directive line would be dropped by the line loop below, so it is refused.
call :PresetBangCheck
if errorlevel 2 (
    echo [ERROR] Could not read !_CLIPRESET!.preset - nothing to apply.
    set "_LOGMSG=CLI abort: preset file unreadable - !_pfile!" & call :LogVar _LOGMSG
    exit /b 2
)
if errorlevel 1 (
    echo [ERROR] !_CLIPRESET!.preset has an exclamation mark on a directive line - sincript cannot
    echo         read that character from a preset. Nothing was applied.
    set "_LOGMSG=CLI abort: exclamation mark in preset - !_pfile!" & call :LogVar _LOGMSG
    exit /b 2
)
rem  Parse and validate the file now - this only fills in _P_* variables, it changes nothing.
set "_perr=0" & set "_pgood=0"
set "_perrfile=!TEMP!\sincript_cli_err_%RANDOM%%RANDOM%.txt"
break>"!_perrfile!"
for %%K in (CLEANUP PRIVACY PERFORMANCE POWER PWTIMEOUTS PWPLAN NETWORK OPENASAR GAMEMODE GAMEBAR RAWINPUT EDGE ONEDRIVE RECALL SYSRESP NETTHROTTLE LARGECACHE MINPROC BCDTIMERS IPV6 MEMCOMPRESS NVME GPUTEL NAGLE WIN32 DNS MINAGE) do set "_P_%%K="
rem  Through type, which converts a UTF-16 file that has a BOM; :PresetCheckLine drops a UTF-8 one.
set "_pfirst=1"
for /f "eol=# tokens=1,* delims==" %%A in ('type "%%_pfile%%" 2^>nul') do (
    set "_k=%%A"
    set "_v=%%B"
    call :PresetCheckLine
)
set "_pfirst="
rem  power_plan only picks the plan power=1 switches to.
if defined _P_PWPLAN if not defined _P_POWER call :PChkPlanAlone
if defined _P_MINAGE if not defined _P_CLEANUP call :PChkMinageAlone
echo  Recognized directives: !_pgood!    Problems: !_perr!
if %_perr% gtr 0 type "!_perrfile!"
rem  Unattended there is nobody to ask, so any problem line aborts: a typo in power_plan= would
rem  otherwise fall back to Ultimate Performance. The problems go to the log too.
if %_perr% gtr 0 for /f "usebackq delims=" %%E in ("!_perrfile!") do (
    set "_LOGMSG=CLI preset problem:%%E" & call :LogVar _LOGMSG
)
del "!_perrfile!" >nul 2>&1
if %_perr% gtr 0 (
    echo [ERROR] !_perr! problem line^(s^) in !_CLIPRESET!.preset - nothing was applied. Fix them, or
    echo         turn them into # comments, and run it again.
    set "_LOGMSG=CLI abort: !_perr! problem line(s) in !_pfile!" & call :LogVar _LOGMSG
    exit /b 2
)
if %_pgood% lss 1 (
    echo [ERROR] No directive lines in !_CLIPRESET!.preset, or it is not plain text ^(save it as
    echo         ANSI or UTF-8^) - nothing to apply.
    set "_LOGMSG=CLI abort: no valid directives in !_pfile!" & call :LogVar _LOGMSG
    exit /b 2
)

:_cliResolved
rem  ---- the command line is valid; now check the environment can honour it ----
rem  Argument errors are reported before environment errors, so one mistake is one round trip.
if "%_ELEV%"=="0" (
    echo [ERROR] /preset: needs an elevated window - almost every tweak writes to HKLM.
    echo         Nothing was attempted. A /preset: run never self-elevates: re-run it from an
    echo         elevated prompt, or set the scheduled task to run with highest privileges.
    call :Log "CLI abort: /preset:!_CLIPRESET! without elevation"
    exit /b 3
)
rem  SYSTEM (a task "run whether the user is signed in or not", an RMM or Intune script) passes the
rem  elevation check, but every per-user change would land in the SYSTEM profile and the backups in
rem  its systemprofile folder, where no restore menu looks. whoami's CSV fields are not translated.
set "_clisid="
for /f "tokens=2 delims=," %%s in ('whoami /user /fo csv /nh 2^>nul') do set "_clisid=%%~s"
if "!_clisid!"=="S-1-5-18" (
    echo [ERROR] /preset: is running as SYSTEM. Its per-user changes would go to the SYSTEM profile,
    echo         not to anyone's account, and its backups to a folder no restore menu shows.
    echo         Nothing was attempted. Run the task as the account whose settings you want,
    echo         with highest privileges.
    call :Log "CLI abort: /preset:!_CLIPRESET! as SYSTEM"
    exit /b 2
)
if "%_BAKOK%"=="0" (
    echo [ERROR] The backup folder is not writable, and every registry tweak refuses to run
    echo         without a per-value undo file. Nothing was attempted.
    echo           !BACKUP_DIR!
    call :Log "CLI abort: /preset:!_CLIPRESET! with no writable backup folder"
    exit /b 2
)
rem  ---- validated; from here on the machine is actually changed ----
echo.
echo  sincript - applying preset "!_CLIPRESET!" unattended.
echo.
call :Log "CLI start: preset=!_CLIPRESET! kind=!_CLIKIND! dns=!_CLIDNS! plan=!_CLIPLAN! norestore=!_CLINORP!"
rem  The typed-in servers /dns: or dns= replaces go to the screen and the log: no undo keeps them.
set "_clidnsto="
if defined _CLIDNS set "_clidnsto=1"
if /i "!_CLIKIND!"=="custom" if defined _P_DNS set "_clidnsto=1"
if defined _clidnsto set "_SCDLOG=1"
if defined _clidnsto call :ShowCurrentDns
rem  Laptop advisory here too, warning-only: unattended, it is the only record of the risk.
call :LaptopAdvisory
if /i "%MACHINE%"=="laptop" if not defined _CLIPLAN (
    echo   [ADVISORY] No /plan: given, so a preset containing power=1 will activate ULTIMATE
    echo              PERFORMANCE - the plan Windows hides on battery-powered machines. If this
    echo              laptop runs an undervolt, pass /plan:high or /plan:balanced: sustained max
    echo              clocks are where a stable undervolt fails with an uncorrectable machine check.
)
call :Log "CLI advisory: machine=%MACHINE% plan=!_CLIPLAN!"
rem  heavy and nvme_flags=1 write the native NVMe switch: unattended, this line is its only warning.
set "_clinv="
if /i "!_CLIPRESET!"=="heavy" set "_clinv=1"
if /i "!_CLIKIND!"=="custom" if defined _P_NVME set "_clinv=1"
if defined _clinv echo   [ADVISORY] This preset writes EnableNVMeInterface: where a disk switches to Windows' native
if defined _clinv echo              NVMe driver at the next restart, Windows may not start and BitLocker may ask for
if defined _clinv echo              its recovery key. See the README, Notes ^& caveats.
if defined _clinv call :Log "CLI advisory: the preset writes the native NVMe switch"
if not defined _CLINORP call :CreateRestorePoint
set "_FAILS=0"
if /i "!_CLIKIND!"=="custom" goto _cliCustom
call :PresetBegin !_CLIPRESET!
if errorlevel 1 exit /b 2
rem  Only after :PresetBegin, which clears _PWPLAN; set before it, the plan would be wiped.
if defined _CLIPLAN set "_PWPLAN=!_CLIPLAN!"
if /i "!_CLIPRESET!"=="light"    call :PresetBodyLight
if /i "!_CLIPRESET!"=="moderate" call :PresetBodyModerate
if /i "!_CLIPRESET!"=="heavy"    call :PresetBodyHeavy
if defined _CLIDNS call :PresetDnsByName "!_CLIDNS!"
call :PresetEnd
goto _cliDone

:_cliBadName
echo [ERROR] /preset:!_CLIPRESET! - a custom preset is a plain file name from
echo         sincript_presets\, with no path separators, wildcards or "..".
call :Log "CLI abort: rejected preset name !_CLIPRESET!"
exit /b 2

:_cliCustom
set "_pbase=!_CLIPRESET: =_!"
call :PresetBegin custom_!_pbase!
if errorlevel 1 exit /b 2
rem  Write _P_PWPLAN, not _PWPLAN: :PresetApplyDirectives would put the file's plan back over it.
if defined _CLIPLAN set "_P_PWPLAN=!_CLIPLAN!"
call :PresetApplyDirectives
rem  An explicit /dns: overrides the file's key, which :PresetApplyDirectives already applied.
if defined _CLIDNS call :PresetDnsByName "!_CLIDNS!"
call :PresetEnd

:_cliDone
echo.
rem  Never pass the preset name to :Summary: it parses its argument, so an ampersand would run.
call :Summary "Preset applied."
echo      Preset:          !_CLIPRESET!
if defined PRESET_LAST (echo      Registry backup: !PRESET_LAST!) else (echo      Registry backup: none - it could not be written, see the [WARN] above.)
echo      A reboot is recommended.
call :RestartNote
call :Log "CLI end: preset=!_CLIPRESET! fails=%_FAILS%"
if not "%_FAILS%"=="0" exit /b 1
exit /b 0

:PresetBangCheck
rem  In: _pfile. errorlevel 0 = no "!" on a directive line, 1 = one has it, 2 = the file could not
rem  be read. The preset line loop copies values with delayed expansion on, which drops a "!" and
rem  the text between two, so a malformed value would pass. Comment lines (# or ;) do not count.
call :_pbScan
if "%_pbrc%"=="0" exit /b 1
if "%_pbrc%"=="1" exit /b 0
exit /b 2

:_pbScan
rem  The patterns come from _PBP0-2 (set at the top with delayed expansion off), so this line holds
rem  no literal "!" or "^" for the delayed pass to eat. findstr reads redirected input: a file named on
rem  its command line goes through the ANSI code page, so a path in another alphabet would fail to
rem  open, which findstr reports as "no match". 2 = unreadable, 1 = readable, 0 = a "!".
set "_pbrc=2"
for %%z in ("!_pfile!") do if "%%~zz"=="0" set "_pbrc=1"
if "!_pbrc!"=="1" goto :eof
(findstr /r /c:"!_PBP0!" <"!_pfile!") >nul 2>&1 && set "_pbrc=1"
if "!_pbrc!"=="2" goto :eof
(findstr /r /c:"!_PBP1!" /c:"!_PBP2!" <"!_pfile!") >nul 2>&1 && set "_pbrc=0"
goto :eof

:NonAsciiCheck
rem  Sets _naData=1 when _rd holds a non-printable-ASCII char; runs in :SafeRegAdd's setlocal.
rem  for /f yields a token only for a char outside the delims whitelist; a quote counts as one.
rem  Space must be the last delimiter; eol must be an allowed char, A, or a semicolon hides data.
rem  Not findstr: its ranges follow collation order, not character codes.
if not defined _rd goto :eof
for /f "eol=A delims=^!#$%%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\]^_`abcdefghijklmnopqrstuvwxyz{|}~ " %%c in ("!_rd!") do set "_naData=1"
goto :eof

:NoInput
rem  Called when a prompt read back empty. Returns 0 = ask again, 1 = give up.
rem  Caps consecutive empty reads so a closed stdin cannot loop forever.
rem  Returns, never jumps: the caller does the goto, which keeps the call stack balanced.
if not defined _NOIN set "_NOIN=0"
set /a _NOIN+=1
if !_NOIN! lss 100 exit /b 0
rem  Every caller then jumps to :ExitScript, whose cls would wipe a message printed here, so
rem  :ExitScript prints it after the redraw.
set "_NOINEXIT=1"
call :Log "ABORT: input exhausted after !_NOIN! empty reads"
exit /b 1

:Log
rem  Read with delayed expansion off, echoed with it on, so special characters stay data. The
rem  timestamp is read late too: a date or time variable from the parent would be parsed as code.
rem  Written one call deeper so stderr goes to nul on the call, hiding a failed redirection.
rem  Not a parenthesized block: a closing paren in LOGFILE or the message would end it early.
setlocal DisableDelayedExpansion
set "_LOGLN=%~1"
setlocal EnableDelayedExpansion
call :_LogWrite 2>nul
goto :eof

:_LogWrite
>>"!LOGFILE!" echo [!date! !time!] !_LOGLN!
goto :eof

:LogVar
rem  Arg 1 = the NAME of a variable holding the message. Use it for paths under the profile or
rem  script folder: call re-parses its arguments and loses percent signs; by name it is read once.
setlocal EnableDelayedExpansion
set "_LOGLN=!%~1!"
call :_LogWrite 2>nul
goto :eof

:TimerResApply
cls
call :Logo
echo ====================================  Apply timer resolution  ====================================
echo  Installs SetTimerResolution to run hidden at every logon (Task Scheduler) and hold
echo  a higher Windows timer resolution. Since Windows 10 2004 a raised resolution reaches
echo  only the programs that ask for one. On Windows 11 this also sets the undocumented
echo  GlobalTimerResolutionRequests=1, which makes it system-wide again (needs a REBOOT).
echo  Reversible via option 7 (Remove timer resolution).
echo ==================================================================================================
call :LaptopAdvisory timer
rem  GlobalTimerResolutionRequests exists from build 20348 (Server 2022, Windows 11); before 19041
rem  the resolution is global anyway. An unreadable build gets the write: it is harmless if unused.
set "_trglobal="
if not defined WIN_BUILD set "_trglobal=1"
if defined WIN_BUILD if !WIN_BUILD! GEQ 20348 set "_trglobal=1"
if not defined _trglobal if !WIN_BUILD! GEQ 19041 (
    echo   [ADVISORY] Build !WIN_BUILD! is Windows 10 2004 or later, which has no switch to make a
    echo              raised resolution system-wide: only the helper gets it. The CPU still wakes
    echo              more often, so here this costs power for little gain.
)
call :RequireBundledFile SetTimerResolution.exe "raises the Windows timer resolution (autostart helper)"
if errorlevel 1 goto MenuApps
echo.
echo  Resolution is in 100ns units. The TimerResolution tool's MeasureSleep can find the best value
echo  for your PC.
rem  Rows since round 7 (decision L7(a)): Enter alone still means 5000, the default 1 while the click helper
rem  serves and the empty answer without it; C asks the typed value as before, with its digits check. An answer
rem  no row has comes back here and prints the rows again, so a run of them never scrolls the rows away.

:_trAsk
echo     1.  5000 ^(0.5 ms, typical best^)
echo     2.  10000 ^(1 ms^)
echo     C.  Another value ^(type it next^)
echo     0.  Cancel
set "_res="
call :Pick 1
if not defined sel set "_res=5000"
if "!sel!"=="1" set "_res=5000"
if "!sel!"=="2" set "_res=10000"
if "!sel!"=="0" goto MenuApps
if /i "!sel!"=="C" goto _trType
if not defined _res call :NoInput || goto ExitScript
if not defined _res goto _trAsk
goto _trCheck

:_trType
set "_res="
set /p "_res=Resolution in 100ns units [Enter = 5000]: "
if not defined _res set "_res=5000"

:_trCheck
set "_bad="
rem  eol=0 closes the semicolon hole. Read _res late so a quote or exclamation mark stays data.
for /f "eol=0 delims=0123456789" %%x in ("!_res!") do set "_bad=1"
if defined _bad (
    echo [ERROR] "!_res!" must be a whole number ^(100ns units^). Aborting.
    call :Pause
    goto MenuApps
)
set "_c="
set "_askQ=Install the timer-resolution autostart with resolution !_res!? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuApps
rem  Program Files, not ProgramData: a standard user can create a ProgramData folder first, own
rem  it and swap the exe this highest-privilege logon task runs. The 64-bit one even from a 32-bit
rem  cmd, whose %ProgramFiles% is the (x86) folder; :TimerResRemove looks in both.
set "_TRDIR=%ProgramW6432%\Sincript"
if not defined ProgramW6432 set "_TRDIR=%ProgramFiles%\Sincript"
if not exist "%_TRDIR%" md "%_TRDIR%" >nul 2>&1
rem  Stop the helper before copying: Windows will not overwrite a running exe.
taskkill /f /im SetTimerResolution.exe >nul 2>&1
copy /y "!SCRIPT_DIR!SetTimerResolution.exe" "%_TRDIR%\SetTimerResolution.exe" >nul
if errorlevel 1 (
    echo [ERROR] Could not copy SetTimerResolution.exe to "%_TRDIR%".
    call :Log "TIMERRES copy failed"
    call :Pause
    goto MenuApps
)
call :Log "TIMERRES helper copied to %_TRDIR%"
set "_FAILS=0" & set "_trgok="
if defined _trglobal call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel" "GlobalTimerResolutionRequests" REG_DWORD 1 "Global timer resolution requests on" && set "_trgok=1"
rem  \" quotes the exe inside /TR: the path has a space.
schtasks /Create /F /TN "Sincript Timer Resolution" /SC ONLOGON /RL HIGHEST /TR "\"%_TRDIR%\SetTimerResolution.exe\" --resolution !_res! --no-console" >nul 2>&1
if errorlevel 1 (
    echo         [FAIL] Could not create the scheduled task ^(schtasks failed^).
    if defined _trgok echo         GlobalTimerResolutionRequests=1 was already written: Remove timer resolution undoes it.
    call :Log "TIMERRES schtasks create failed"
    set /a _FAILS+=1
    call :Summary "Timer-resolution autostart NOT installed."
    call :Pause
    goto MenuApps
)
call :Log "TIMERRES task created res=!_res!"
rem  Older installs used ProgramData: drop that copy, the task no longer runs it.
if exist "%ProgramData%\Sincript\SetTimerResolution.exe" del /f /q "%ProgramData%\Sincript\SetTimerResolution.exe" >nul 2>&1
rd "%ProgramData%\Sincript" >nul 2>&1
schtasks /Run /TN "Sincript Timer Resolution" >nul 2>&1
rem  Prove the helper runs: Smart App Control or antivirus can block the unsigned exe at every start,
rem  and then the task holds nothing. ping, not timeout: timeout exits at once on redirected input.
ping -n 3 127.0.0.1 >nul 2>&1
tasklist /fi "imagename eq SetTimerResolution.exe" /nh 2>nul | find /i "SetTimerResolution.exe" >nul
if errorlevel 1 (
    echo         [FAIL] The helper did not start - Smart App Control or antivirus may block the
    echo                unsigned SetTimerResolution.exe. The task stays, but it holds no resolution.
    call :Log "TIMERRES helper not running after schtasks /Run"
    set /a _FAILS+=1
)
echo.
call :Summary "Timer-resolution autostart installed (resolution !_res!). Runs hidden at logon."
if defined _trgok echo      REBOOT for the system-wide effect (GlobalTimerResolutionRequests) to take hold.
if defined _trgok call :RestartNote
if not defined _trglobal if !WIN_BUILD! LSS 19041 echo      Before Windows 10 2004 the resolution is system-wide already; no switch was needed.
if not defined _trglobal if !WIN_BUILD! GEQ 19041 echo      On this build it reaches the helper only - see the advisory above.
call :Pause
goto MenuApps

:TimerResRemove
cls
call :Logo
echo ===================================  Remove timer resolution  ====================================
echo  Removes the SetTimerResolution autostart: deletes the scheduled task, stops the
echo  hidden helper and deletes the copied file. You can also revert the system-wide
echo  registry switch (that revert needs a REBOOT).
echo ==================================================================================================
set "_c="
set "_askQ=Remove the timer-resolution autostart? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuApps
schtasks /Delete /F /TN "Sincript Timer Resolution" >nul 2>&1
taskkill /f /im SetTimerResolution.exe >nul 2>&1
rem  Every home: Program Files of either bitness now - a 32-bit cmd names the (x86) one in
rem  %ProgramFiles% - and ProgramData before.
set "_trw="
if defined ProgramW6432 set "_trw=%ProgramW6432%\Sincript"
for %%D in ("%ProgramFiles%\Sincript" "%ProgramData%\Sincript" "!_trw!") do if not "%%~D"=="" if exist "%%~D\SetTimerResolution.exe" del /f /q "%%~D\SetTimerResolution.exe" >nul 2>&1
for %%D in ("%ProgramFiles%\Sincript" "%ProgramData%\Sincript" "!_trw!") do if not "%%~D"=="" rd "%%~D" >nul 2>&1
rem  Report what is actually gone: every command above hides its output and exit code.
set "_trleft=0"
schtasks /Query /TN "Sincript Timer Resolution" >nul 2>&1 && set "_trleft=1"
for %%D in ("%ProgramFiles%\Sincript" "%ProgramData%\Sincript" "!_trw!") do if not "%%~D"=="" if exist "%%~D\SetTimerResolution.exe" set "_trleft=1"
if "%_trleft%"=="0" (
    call :Log "TIMERRES removed (task + helper)"
    echo [OK] Autostart removed and the helper stopped.
) else (
    call :Log "TIMERRES remove incomplete - task and/or helper still present"
    echo [WARN] Not fully removed - the scheduled task and/or the helper file are still there.
    echo        Removing either needs Administrator, so re-run this elevated.
)
echo.
set "_c2="
set "_askQ=Also revert GlobalTimerResolutionRequests to default (off)? (Y/N): "
call :Ask _c2
if /i not "!_c2!"=="Y" goto MenuApps
set "_FAILS=0"
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel" "GlobalTimerResolutionRequests" REG_DWORD 0 "Global timer resolution requests off"
echo.
call :Summary "GlobalTimerResolutionRequests reverted to off."
echo      REBOOT to fully apply.
call :RestartNote
call :Pause
goto MenuApps

:Debloat
cls
call :Logo
echo =====================================  Remove built-in apps  =====================================
echo  Removes built-in Microsoft Store apps (telemetry / ads / rarely-used) for every account on
echo  this PC. Each group is opt-in below. This is NOT covered by the .reg backups: most removed
echo  apps can be reinstalled from the Microsoft Store ^(LTSC editions have no Store^). Apps you
echo  actually use, just answer N.
echo ==================================================================================================
rem  Check elevation here: without it -AllUsers finds nothing and every group reports none.
if "%_ELEV%"=="0" (
    echo [WARN] Not elevated - listing packages for all users needs Administrator, so nothing
    echo        could be removed. Close this window and use "Run as administrator".
    call :Pause
    goto MenuApps
)
echo.
echo  The standard set removes these 15 apps:
echo     Copilot                Bing Weather            Bing News
echo     Bing Search            Microsoft Teams         Office hub
echo     Outlook for Windows    Clipchamp               Solitaire Collection
echo     Quick Assist           Feedback Hub            Microsoft Family
echo     Sticky Notes           To Do                   Clock and Alarms
echo.
echo  Sticky Notes takes its notes with it if they were never synced to an account.
rem  _dbdid: set where something was actually removed; the closing line depends on it.
set "_dbdid="
set "_c="
set "_askQ=Remove the 15 standard apps listed above? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto DebloatOpt
call :Log "DEBLOAT standard set"
call :DebloatRun "MicrosoftCorporationII.QuickAssist|Microsoft.WindowsFeedbackHub|Microsoft.Copilot|Microsoft.BingWeather|MicrosoftCorporationII.MicrosoftFamily|Microsoft.MicrosoftOfficeHub|Microsoft.BingSearch|Clipchamp.Clipchamp|MSTeams|Microsoft.Todos|Microsoft.MicrosoftStickyNotes|Microsoft.BingNews|Microsoft.OutlookForWindows|Microsoft.WindowsAlarms|Microsoft.MicrosoftSolitaireCollection" "Standard bloat"

:DebloatOpt
echo.
set "_c2="
echo  Optional set: Camera, Sound Recorder, Snipping Tool, Power Automate, the Xbox app, and
echo  Xbox TCUI - the Xbox screens games open for profiles, friends and achievements. Game Bar
echo  itself is not removed.
set "_askQ=Also remove those 6 optional apps? (Y/N): "
call :Ask _c2
if /i not "!_c2!"=="Y" goto DebloatOneDrive
call :Log "DEBLOAT optional apps"
call :DebloatRun "Microsoft.WindowsCamera|Microsoft.WindowsSoundRecorder|Microsoft.ScreenSketch|Microsoft.PowerAutomateDesktop|Microsoft.Xbox.TCUI|Microsoft.GamingApp" "Optional apps"

:DebloatOneDrive
echo.
rem  Desktop or Documents kept in OneDrive (folder backup): its online-only files go with the sync
rem  app - they stop opening, or leave this PC; the copies on OneDrive.com stay.
set "_odkfm="
for %%V in (Desktop Personal) do for /f "tokens=2,*" %%a in ('reg query "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders" /v %%V 2^>nul ^| findstr /I /C:"REG_"') do (
    set "_odv=%%b"
    if not "!_odv:OneDrive=!"=="!_odv!" set "_odkfm=1"
)
set "_odv="
if defined _odkfm (
    echo  Your Desktop or Documents is kept in OneDrive. Its online-only files ^(cloud icon^) stop
    echo  opening, or leave this PC, once the sync app is gone; the copies on OneDrive.com stay.
    echo  First: OneDrive settings ^> Download all files, then stop the folder backup.
)
set "_c4="
set "_askQ=Also remove OneDrive (uninstall it and remove the sync app)? (Y/N): "
call :Ask _c4
if /i not "!_c4!"=="Y" goto DebloatDone
call :Log "DEBLOAT OneDrive"
echo Removing OneDrive (a minimized window may flash)...
rem  Look for OneDriveSetup.exe in SysWOW64 too: on 64-bit Windows it often lives only there.
set "_odres=!TEMP!\pt_od_%RANDOM%.txt"
del "!_odres!" >nul 2>&1
set "PT_OD_RES=!_odres!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; $ok=0; foreach($q in @(Get-AppxPackage -AllUsers Microsoft.OneDriveSync -ErrorAction SilentlyContinue)){ try{ $q | Remove-AppxPackage -AllUsers -ErrorAction Stop; $ok++ }catch{} }; $s=(Join-Path $env:SystemRoot 'System32\OneDriveSetup.exe'); if(-not (Test-Path -LiteralPath $s)){ $s=(Join-Path $env:SystemRoot 'SysWOW64\OneDriveSetup.exe') }; $rc=-1; if(Test-Path -LiteralPath $s){ $pr=Start-Process -FilePath $s -ArgumentList '/uninstall' -NoNewWindow -Wait -PassThru -ErrorAction SilentlyContinue; if($pr){ $rc=$pr.ExitCode } }; (''+$ok+' '+$rc) | Out-File -LiteralPath $env:PT_OD_RES -Encoding ASCII"
set "PT_OD_RES="
if not exist "!_odres!" (
    echo   [FAIL] OneDrive: PowerShell returned no answer - nothing was checked.
    call :Log "FAIL: DEBLOAT OneDrive - no worker answer"
    set /a _FAILS+=1
    goto DebloatDone
)
set "_odok=0" & set "_odrc=-1"
if exist "!_odres!" for /f "usebackq tokens=1,2" %%a in ("!_odres!") do ( set "_odok=%%a" & set "_odrc=%%b" )
del "!_odres!" >nul 2>&1
rem  Only exit 0 counts as uninstalled; the uninstaller's other codes are undocumented.
if "!_odrc!"=="-1" (
    echo   [WARN] OneDrive: the sync app removal ran ^(!_odok! package^(s^)^), but OneDriveSetup.exe
    echo          was not found in System32 or SysWOW64 - OneDrive itself was NOT uninstalled.
    call :Log "DEBLOAT OneDrive: setup not found, appx=!_odok!"
) else if not "!_odrc!"=="0" (
    echo   [WARN] OneDrive's uninstaller exited with code !_odrc!, so it may not have finished -
    echo          check Settings ^> Apps. ^(!_odok! sync package^(s^) removed.^)
    call :Log "DEBLOAT OneDrive: appx=!_odok! setup rc=!_odrc! - not 0"
) else (
    echo   [OK] OneDrive uninstalled ^(!_odok! sync package^(s^) removed^).
    call :Log "DEBLOAT OneDrive: appx=!_odok! setup rc=0"
)
if not "!_odok!"=="0" set "_dbdid=1"
if "!_odrc!"=="0" set "_dbdid=1"

:DebloatDone
echo.
rem  Declining every group, or groups with nothing installed, removed nothing: say so instead.
if not defined _dbdid (
    echo Nothing was removed.
    call :Pause
    goto MenuApps
)
echo Done. Most removed apps can be reinstalled from the Microsoft Store ^(LTSC editions, IoT
echo LTSC included, have no Store^). OneDrive comes back from Microsoft's OneDrive download page.
call :Pause
goto MenuApps

:DebloatRun
rem  %1 = pipe-separated package list   %2 = group label
rem  Removes each package for every account (-AllUsers on both the lookup and the removal: a per-user
rem  removal of another account's copy throws); counts removed / failed / not-installed separately,
rem  since debloat has no undo. The package list goes by environment variable, so cmd never re-parses a name.
set "_dbres=!TEMP!\pt_debloat_%RANDOM%.txt"
del "!_dbres!" >nul 2>&1
set "PT_DB_RES=!_dbres!"
set "PT_DB_PKGS=%~1"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; $rm=0;$fail=0;$absent=0;$err=0; foreach($x in @($env:PT_DB_PKGS -split '\|')){ if(-not $x){ continue }; try{ $pk=@(Get-AppxPackage -AllUsers $x -ErrorAction Stop) }catch{ $err++; continue }; if($pk.Count -eq 0){ $absent++; continue }; foreach($q in $pk){ try{ $q | Remove-AppxPackage -AllUsers -ErrorAction Stop; $rm++ }catch{ $fail++ } } }; (''+$rm+' '+$fail+' '+$absent+' '+$err) | Out-File -LiteralPath $env:PT_DB_RES -Encoding ASCII"
set "PT_DB_RES=" & set "PT_DB_PKGS="
if not exist "!_dbres!" (
    echo         [FAIL] %~2: PowerShell returned no answer - nothing was checked.
    call :Log "FAIL: DEBLOAT %~2 - no worker answer"
    set /a _FAILS+=1
    goto :eof
)
set "_dbrm=0" & set "_dbf=0" & set "_dba=0" & set "_dbe=0"
if exist "!_dbres!" for /f "usebackq tokens=1,2,3,4" %%a in ("!_dbres!") do ( set "_dbrm=%%a" & set "_dbf=%%b" & set "_dba=%%c" & set "_dbe=%%d" )
del "!_dbres!" >nul 2>&1
if not "!_dbrm!"=="0" set "_dbdid=1"
rem  A lookup that threw was not "not installed": a found-nothing query raises no error.
if not "!_dbe!"=="0" (
    echo         [FAIL] %~2: !_dbe! app^(s^) could not be looked up - the app deployment service did not answer.
    call :Log "FAIL: DEBLOAT %~2 - !_dbe! lookups failed"
)
if not "!_dbf!"=="0" goto _dbFail
if "!_dbrm!"=="0" if "!_dbe!"=="0" goto _dbNone
if "!_dbrm!"=="0" goto :eof
echo   [OK] %~2: removed !_dbrm! package^(s^); !_dba! were not installed.
call :Log "OK: DEBLOAT %~2 removed=!_dbrm! absent=!_dba!"
goto :eof

:_dbNone
echo   [SKIP] %~2: none of these apps are installed - nothing to remove.
call :Log "SKIP: DEBLOAT %~2 - none present"
goto :eof

:_dbFail
echo         [FAIL] %~2: removed !_dbrm!, but !_dbf! could NOT be removed ^(!_dba! not installed^).
echo                Some in-box apps are provisioned by Windows and refuse removal; a few come
echo                back after a feature update. Re-running is safe.
call :Log "FAIL: DEBLOAT %~2 removed=!_dbrm! failed=!_dbf! absent=!_dba!"
goto :eof
rem =====================================================================================
rem  ACTION: Manage startup programs (the reversible Task Manager switch, with backups)
rem =====================================================================================
:StartupMgr
cls
call :Logo
echo ===================================  MANAGE STARTUP PROGRAMS  ====================================
echo  Run keys, Startup folders, sign-in / boot tasks and third-party services; nothing is deleted.
echo  Each switch saves the prior state first and can be switched back on this screen.
echo ==================================================================================================
set "_sulist=!TEMP!\pt_startup_%RANDOM%%RANDOM%.txt"
set "_sures=!TEMP!\pt_sures_%RANDOM%%RANDOM%.txt"
set "_susigf=!TEMP!\pt_susig_%RANDOM%%RANDOM%.txt"
set "_stlist=!TEMP!\pt_stlist_%RANDOM%%RANDOM%.txt"
set "_ststat=!TEMP!\pt_ststat_%RANDOM%%RANDOM%.txt"
set "_svstat=!TEMP!\pt_svstat_%RANDOM%%RANDOM%.txt"
set "_stsigf=!TEMP!\pt_stsig_%RANDOM%%RANDOM%.txt"
del "!_sulist!" >nul 2>&1
set "_susigv="
call :StartupWorker list 0
if not exist "!_sulist!" (
    echo [ERROR] Could not enumerate startup entries ^(PowerShell blocked or unavailable^).
    call :Pause
    goto MenuApps
)
rem  Fingerprint of the list shown; the toggle pass refuses (exit 3) if the set changed since,
rem  or if no fingerprint came back.
rem  _susigf and _susigv must differ by more than case: cmd variable names ignore case.
if exist "!_susigf!" for /f "usebackq delims=" %%S in ("!_susigf!") do set "_susigv=%%S"
del "!_susigf!" >nul 2>&1
set "_sn=0"
call :Utf8On
for /f "usebackq tokens=1,2,3,* delims=|" %%a in ("!_sulist!") do (
    set /a _sn+=1
    set "_sst[!_sn!]=%%b"
    set "_ssc[!_sn!]=%%c"
    set "_snm[!_sn!]=%%d"
)
call :Utf8Off
del "!_sulist!" >nul 2>&1
rem  The Run keys and Startup folders come first, under the numbers :StartupWorker's toggle pass
rem  takes. Tasks and services follow, each row with its kind (A / T / S) and its worker's index.
for /l %%I in (1,1,!_sn!) do set "_skd[%%I]=A" & set "_skx[%%I]=%%I" & set "_sup[%%I]=-"
rem  The first screen is the Run keys and Startup folders. T loads tasks and services together;
rem  once loaded, a redraw in this visit loads them again so a switch still shows the whole list.
if defined _suload goto _suLoad
goto _suHave

:_suLoad
if not defined _suload (
    cls
    call :Logo
    echo ===================================  MANAGE STARTUP PROGRAMS  ====================================
    echo  Run keys, Startup folders, sign-in / boot tasks and third-party services; nothing is deleted.
    echo  Each switch saves the prior state first and can be switched back on this screen.
    echo ==================================================================================================
)
echo  Reading scheduled tasks and services. This takes a few seconds.
rem  Scheduled tasks and services, from two more workers into one list: a task is switched by index
rem  in its worker, against the fingerprint of the task list read here; a service by name, through
rem  :SafeRegAdd. A source that did not answer is said, never shown as an empty section.
del "!_stlist!" >nul 2>&1
del "!_ststat!" >nul 2>&1
del "!_svstat!" >nul 2>&1
set "_stsigv=" & set "_sttok=" & set "_svsok=" & set "_stpart="
call :StartupTaskWorker list 0
call :StartupSvcWorker
if exist "!_stsigf!" for /f "usebackq delims=" %%S in ("!_stsigf!") do set "_stsigv=%%S"
del "!_stsigf!" >nul 2>&1
if exist "!_ststat!" for /f "usebackq tokens=1" %%a in ("!_ststat!") do set "_sttok=%%a"
if exist "!_svstat!" for /f "usebackq tokens=1" %%a in ("!_svstat!") do set "_svsok=%%a"
del "!_ststat!" >nul 2>&1
del "!_svstat!" >nul 2>&1
if not defined _sttok set "_stpart=1"
if not defined _sttok echo  [FAIL] Scheduled tasks: PowerShell returned no answer - they are not listed.
if "!_sttok!"=="0" set "_stpart=1"
if "!_sttok!"=="0" echo  [FAIL] Scheduled tasks: Task Scheduler did not answer - they are not listed.
if not defined _svsok set "_stpart=1"
if not defined _svsok echo  [FAIL] Services: PowerShell returned no answer - they are not listed.
if "!_svsok!"=="0" set "_stpart=1"
if "!_svsok!"=="0" echo  [FAIL] Services: the service list could not be read - they are not listed.
call :Utf8On
if exist "!_stlist!" for /f "usebackq tokens=1-7,* delims=|" %%a in ("!_stlist!") do (
    set /a _sn+=1
    set "_skd[!_sn!]=%%a"
    set "_skx[!_sn!]=%%b"
    set "_sst[!_sn!]=%%c"
    set "_ssc[!_sn!]=%%d"
    set "_sup[!_sn!]=%%e"
    set "_ssv[!_sn!]=%%f"
    set "_sstv[!_sn!]=%%g"
    set "_snm[!_sn!]=%%h"
)
call :Utf8Off
del "!_stlist!" >nul 2>&1
set "_suload=1"
goto _suHave

:_suNone
if defined _stpart echo  No startup entries found in what could be read.
if not defined _stpart echo  No startup entries found: the Run keys and Startup folders are empty, no task or service starts.
call :Pause
goto MenuApps

:_suHave
if "!_sn!"=="0" if defined _suload goto _suNone
if "!_sn!"=="0" goto _suEmpty
echo     #   State      Source           Name
echo --------------------------------------------------------------------------------------------------
set "_suFrom=1"
call :_suPage
echo --------------------------------------------------------------------------------------------------
echo  Names show letters of any alphabet; a few symbols ^(such as ^& and %%^) show as "?". Entries
echo  switched off here stay listed. [updater] keeps its program up to date, security fixes included.
goto _suFoot

:_suEmpty
echo  No startup programs in the Run keys or Startup folders.

:_suFoot
if not defined _suload echo     T.  Load scheduled tasks and services too - that takes a few seconds
echo     0.  Back
if not "!_sn!"=="0" echo   S at any question skips the rest.
if not "!_sn!"=="0" echo  Pick an entry to switch it on or off.

:StartupMgr_ask
set "sel="
call :Pick
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto StartupMgr_ask
if "!sel!"=="0" goto MenuApps
if /i "!sel!"=="T" if not defined _suload goto _suLoad
if /i "!sel!"=="T" goto StartupMgr_ask
if /i "!sel!"=="M" goto _suMore
set "_sok="
for /l %%I in (1,1,%_sn%) do if "!sel!"=="%%I" set "_sok=1"
if not defined _sok goto StartupMgr_ask
if "!_skd[%sel%]!"=="T" goto _suTask
if "!_skd[%sel%]!"=="S" goto _suSvc
echo.
echo  About to flip:  [!_sst[%sel%]!]  !_ssc[%sel%]!  -  !_snm[%sel%]!
set "_cc="
set "_ynskip=" & set "_ynsaid="
set "_askQ=Proceed? (Y/N): "
call :Ask _cc
if /i "!_cc!"=="S" call :YnSkip
if defined _ynskip goto StartupMgr_ask
if /i not "!_cc!"=="Y" goto StartupMgr_ask
del "!_sures!" >nul 2>&1
call :StartupWorker toggle %sel%
set "_surc=%errorlevel%"
echo.
call :Utf8On
if exist "!_sures!" type "!_sures!"
call :Utf8Off
del "!_sures!" >nul 2>&1
if "%_surc%"=="0" (
    echo [OK] Flipped. Takes effect at the next sign-in; flip it again any time to undo.
    call :Log "STARTUP flip #%sel% ok"
) else if "%_surc%"=="3" (
    call :Log "STARTUP flip #%sel% refused - the list changed or could not be checked"
) else (
    echo [ERROR] The flip failed - nothing was changed. If it is an HKLM / Common entry,
    echo         make sure this window is elevated, then try again.
    call :Log "STARTUP flip #%sel% FAILED"
)
call :Pause
goto StartupMgr

:_suMore
echo --------------------------------------------------------------------------------------------------
echo     #   State      Source           Name
call :_suPage
rem  The footer's rows again, so that the newest page ends with them too (a :_suFoot runs on into the prompt).
if not defined _suload echo     T.  Load scheduled tasks and services too - that takes a few seconds
echo     0.  Back
goto StartupMgr_ask

:_suTask
rem  A scheduled task, by its index in the task worker's list: the worker checks that the list is
rem  still the one shown, writes the Startup_<n>.bat undo file and only then switches the task.
echo.
echo  About to switch:  [!_sst[%sel%]!]  !_ssc[%sel%]!  -  !_snm[%sel%]!
if "!_sst[%sel%]!"=="Enabled" echo  Switched off, what it does at sign-in or boot ^(tray icon, hardware control, sync^) stops.
if "!_sst[%sel%]!"=="Enabled" if "!_sup[%sel%]!"=="U" echo  [ADVISORY] An updater: switched off, that program stops getting updates, security fixes too.
set "_cc="
set "_ynskip=" & set "_ynsaid="
set "_askQ=Proceed? (Y/N): "
call :Ask _cc
if /i "!_cc!"=="S" call :YnSkip
if defined _ynskip goto StartupMgr_ask
if /i not "!_cc!"=="Y" goto StartupMgr_ask
set "_suundo="
if exist "!BACKUP_DIR!\" set "_fnT=!BACKUP_DIR!\Startup_?.bat" & call :FreshName _suundo
del "!_sures!" >nul 2>&1
call :StartupTaskWorker toggle !_skx[%sel%]!
set "_surc=!errorlevel!"
echo.
call :Utf8On
if exist "!_sures!" type "!_sures!"
call :Utf8Off
del "!_sures!" >nul 2>&1
rem  1 = Task Scheduler refused, or the new state did not read back (the worker says which);
rem  2 = the undo file did not land; 3 = the list changed; 4 = nothing could record the undo.
if "!_surc!"=="0" echo [OK] Switched. Takes effect at the next sign-in or start; switch it again to undo.
if "!_surc!"=="1" echo [ERROR] Not switched, or not confirmed - see the line above.
if "!_surc!"=="1" if "%_ELEV%"=="0" echo         This window is not elevated; a task of the system or another account needs that.
if "!_surc!"=="2" call :CfaHint
if "!_surc!"=="4" echo [ERROR] Nothing was changed - see the line above.
set "_suok="
for %%c in (0 1 2 3 4) do if "!_surc!"=="%%c" set "_suok=1"
if not defined _suok echo [ERROR] PowerShell gave no clear answer - look at the task in Task Scheduler.
if "!_surc!"=="0" set "_LOGMSG=STARTUP task #!sel! switched, undo file !_suundo!" & call :LogVar _LOGMSG
if not "!_surc!"=="0" call :Log "STARTUP task #!sel! not switched - exit !_surc!"
call :Pause
goto StartupMgr

:_suSvc
rem  A service, by its name: :SafeRegAdd backs up Start, then writes it. Start is read again first,
rem  so a service that changed or went since the list was drawn is left alone. Manual is the first
rem  offer; Disabled only when Manual is declined. The service is not stopped or started here.
set "_susv=!_ssv[%sel%]!"
echo.
if "!_susv!"=="-" echo  About to change:  [!_sst[%sel%]!]  Service  -  !_snm[%sel%]!
if "!_susv!"=="-" goto _suSvcOdd
echo  About to change:  [!_sst[%sel%]!]  Service  -  !_snm[%sel%]!  ^(!_susv!^)
set "_sucur="
for /f "tokens=1-3" %%a in ('reg query "HKLM\SYSTEM\CurrentControlSet\Services\!_susv!" /v Start 2^>nul') do if /i "%%a"=="Start" if /i "%%b"=="REG_DWORD" set "_sucur=%%c"
if /i not "!_sucur!"=="!_sstv[%sel%]!" goto _suSvcGone
if /i "!_sucur!"=="0x2" goto _suSvcOff
rem  Manual or Disabled is listed only when sincript's own backup shows it was Automatic before.
set "_cc="
set "_ynskip=" & set "_ynsaid="
set "_askQ=Set it back to Automatic? (Y/N): "
call :Ask _cc
if /i "!_cc!"=="S" call :YnSkip
if defined _ynskip goto StartupMgr_ask
if /i not "!_cc!"=="Y" goto StartupMgr_ask
set "_susnew=2" & set "_susword=Automatic"
goto _suSvcGo

:_suSvcOff
rem  Reached only while Start is Automatic, so both warnings are about switching it off.
if "!_sup[%sel%]!"=="U" echo  [ADVISORY] An updater: switched off, that program stops getting updates, security fixes too.
echo  What it does for its program ^(tray icon, hardware control, sync^) may stop until it is started.
echo  Manual: it starts only when a program or Windows asks for it. Disabled: it cannot start at all.
set "_cc="
set "_ynskip=" & set "_ynsaid="
set "_askQ=Set it to Manual? (Y/N): "
call :Ask _cc
set "_susnew=3" & set "_susword=Manual"
if /i "!_cc!"=="S" call :YnSkip
if defined _ynskip goto StartupMgr_ask
if /i "!_cc!"=="Y" goto _suSvcGo
set "_cc="
set "_askQ=Set it to Disabled instead? (Y/N): "
call :Ask _cc
if /i "!_cc!"=="S" call :YnSkip
if /i not "!_cc!"=="Y" goto StartupMgr_ask
set "_susnew=4" & set "_susword=Disabled"

:_suSvcGo
set "_FAILS=0" & set "_RUNTRACK=1"
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Services\!_susv!" "Start" REG_DWORD !_susnew! "!_susv! start type: !_susword!"
call :Summary "Start type of !_susv! set to !_susword! - it applies from the next restart."
if "!_FAILS!"=="0" if "!_susnew!"=="2" echo  It starts with Windows again from then on; services.msc can start it now.
if "!_FAILS!"=="0" if not "!_susnew!"=="2" echo  Until then a running service keeps running; services.msc can stop it now.
if "!_FAILS!"=="0" call :RestartNote
call :Pause
goto StartupMgr

:_suSvcOdd
echo  [i] Its service name holds characters sincript will not pass through cmd; use services.msc.
goto StartupMgr_ask

:_suSvcGone
echo  The service changed, or is gone, since the list was shown - nothing was changed. Pick again.
call :Pause
goto StartupMgr

:_suShow
rem %1 = 1-based index into the _sst/_ssc/_snm listing arrays; prints one aligned row in the shape the click
rem  helper reads: four spaces before a number up to 9 and three from 10, the number, a dot and two spaces, then
rem  the state, the source and the name (8+11+17+58 = 94 cells). The state is never blank: a label that starts
rem  with a space is no row.
set "_p1=   %1"
if %1 LSS 10 set "_p1=    %1"
set "_p2=!_sst[%1]!"
if not defined _p2 set "_p2=?"
set "_p2=!_p2!            "
set "_p2=!_p2:~0,11!"
set "_p3=!_ssc[%1]!                 "
set "_p3=!_p3:~0,17!"
set "_p4=!_snm[%1]!"
echo !_p1!.  !_p2!!_p3!!_p4:~0,58!
goto :eof

:StartupWorker
rem %1 = list | toggle   %2 = 1-based entry index (toggle mode; ignored for list)
rem PowerShell worker, minimized. Enumerates Run keys and Startup folders in a fixed sorted order,
rem so the listed number addresses the same entry on toggle; names never round-trip through cmd.
rem A flip writes a .reg backup of the prior state first, then the StartupApproved value.
rem Keep literal-path / .NET registry calls: a name with [ ] * ? must not match another value.
rem PT_SU_SIG / PT_SU_SIGIN: the toggle pass re-checks the list fingerprint and refuses (exit 3) on
rem a change or a missing fingerprint.
set "PT_SU_MODE=%~1"
set "PT_SU_IDX=%~2"
set "PT_SU_LIST=!_sulist!"
set "PT_SU_RES=!_sures!"
set "PT_SU_BAK=!BACKUP_DIR!"
set "PT_SU_SIG=!_susigf!"
set "PT_SU_SIGIN=%_susigv%"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; function Wu8($p){ [IO.File]::WriteAllLines($p,[string[]]@($input),(New-Object Text.UTF8Encoding $false)) }; $srcs=@(@('HKCU:\Software\Microsoft\Windows\CurrentVersion\Run','HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run','HKCU-Run'),@('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run','HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run','HKLM-Run'),@('HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run','HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32','HKLM-Run32')); $E=@(); foreach($s in $srcs){ $k=Get-Item -LiteralPath $s[0] -ErrorAction SilentlyContinue; if($k){ foreach($n in ($k.GetValueNames() | Sort-Object)){ if($n -ne ''){ $E+=,@($s[2],$s[1],$n) } } } }; $dirs=@(@([Environment]::GetFolderPath('Startup'),'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder','User-Startup'),@([Environment]::GetFolderPath('CommonStartup'),'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder','Common-Startup')); foreach($s in $dirs){ if($s[0] -and (Test-Path -LiteralPath $s[0])){ foreach($f in (Get-ChildItem -LiteralPath $s[0] -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'desktop.ini' } | Sort-Object Name)){ $E+=,@($s[2],$s[1],$f.Name) } } }; function S($a,$n){ $k=Get-Item -LiteralPath $a -ErrorAction SilentlyContinue; if($k){ $v=$k.GetValue($n); if($v -and $v.Length -ge 1 -and (($v[0] -band 1) -eq 1)){ return 'Disabled' } }; return 'Enabled' }; $sg=[BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::Unicode.GetBytes((($E | ForEach-Object { $_[0]+'\'+$_[2]+'='+(S $_[1] $_[2]) }) -join ';')))).Replace('-',''); if($env:PT_SU_MODE -eq 'list'){ $i=0; $o=@(); foreach($x in $E){ $i++; $dn=$x[2] -replace '[\x00-\x1f\x7f]','?' -replace '[\x21\x22\x25\x26\x3c\x3e\x5e\x7c]','?'; $o+=(''+$i+'|'+(S $x[1] $x[2])+'|'+$x[0]+'|'+$dn) }; $o | Wu8 $env:PT_SU_LIST; if($env:PT_SU_SIG){ $sg | Out-File -LiteralPath $env:PT_SU_SIG -Encoding ASCII }; exit 0 }; if(-not $env:PT_SU_SIGIN -or $env:PT_SU_SIGIN -ne $sg){ 'The startup list changed since it was displayed, or it could not be checked. Nothing was modified. The refreshed list is shown below; pick again.' | Wu8 $env:PT_SU_RES; exit 3 }; $n=0; try{ $n=[int]$env:PT_SU_IDX }catch{ $n=0 }; if($n -lt 1 -or $n -gt $E.Count){ 'Entry not found - the startup list changed. Nothing was modified.' | Wu8 $env:PT_SU_RES; exit 3 }; $x=$E[$n-1]; $appr=$x[1]; $name=$x[2]; $cur=S $appr $name; $had=$false; $raw=$null; $k=Get-Item -LiteralPath $appr -ErrorAction SilentlyContinue; if($k){ $raw=$k.GetValue($name); if($null -ne $raw){ $had=$true } }; $rk=$appr.Replace('HKCU:','HKEY_CURRENT_USER').Replace('HKLM:','HKEY_LOCAL_MACHINE'); $q=[char]34; $en=$name.Replace('\','\\').Replace([string]$q,'\'+$q); $bak=Join-Path $env:PT_SU_BAK ('StartupApproved_'+(Get-Random)+'.reg'); $body=@('Windows Registry Editor Version 5.00','','['+$rk+']'); if($had -and ($raw -is [byte[]])){ $hex=(($raw | ForEach-Object { $_.ToString('x2') }) -join ','); $body+=($q+$en+$q+'=hex:'+$hex) } elseif($had){ $body+=('; original value was not REG_BINARY - not auto-restorable from this file') } else { $body+=($q+$en+$q+'=-') }; $body | Out-File -LiteralPath $bak -Encoding Unicode; if(-not (Test-Path -LiteralPath $bak)){ 'Could not write the undo backup - antivirus or Controlled Folder Access may be blocking the backup folder. The startup entry was NOT changed.' | Wu8 $env:PT_SU_RES; exit 1 }; if($cur -eq 'Enabled'){ $new=[byte[]](3,0,0,0)+[BitConverter]::GetBytes([DateTime]::Now.ToFileTime()); $ns='Disabled' } else { $new=[byte[]](2,0,0,0,0,0,0,0,0,0,0,0); $ns='Enabled' }; try{ [Microsoft.Win32.Registry]::SetValue($rk,$name,[byte[]]$new,[Microsoft.Win32.RegistryValueKind]::Binary) }catch{ Remove-Item -LiteralPath $bak -ErrorAction SilentlyContinue; ('Could not write the new state: '+$_.Exception.Message) | Wu8 $env:PT_SU_RES; exit 1 }; $dn=$name -replace '[\x00-\x1f\x7f]','?'; ((''+$dn+' : '+$cur+' -> '+$ns),('Backup of the previous state: '+$bak)) | Wu8 $env:PT_SU_RES; exit 0"
set "_swrc=%errorlevel%"
set "PT_SU_MODE=" & set "PT_SU_IDX=" & set "PT_SU_LIST=" & set "PT_SU_RES=" & set "PT_SU_BAK="
set "PT_SU_SIG=" & set "PT_SU_SIGIN="
exit /b %_swrc%

:RequireBundledFile
rem %1 = filename beside PerfTweaks.cmd   %2 = short description for messages/log
rem Returns 0 = present and non-empty, 1 = missing or empty. The caller must check it and abort.
rem Never goto a menu from here: only goto :eof or exit /b pops the call frame.
set "_bundled=!SCRIPT_DIR!%~1"
set "_bundled_sz="
if exist "!_bundled!" for %%F in ("!_bundled!") do set "_bundled_sz=%%~zF"
if exist "!_bundled!" if defined _bundled_sz if not "!_bundled_sz!"=="0" exit /b 0
echo.
if not exist "!_bundled!" (
    echo [ERROR] Bundled file not found: %~1
) else (
    echo [ERROR] Bundled file is empty: %~1
)
echo.
echo   Expected location:
echo     !_bundled!
echo.
echo   Used for: %~2
echo.
echo   Fix: copy %~1 into the same folder as PerfTweaks.cmd, then run this option again.
echo        It is listed under "Optional bundled files" in the Sincript README.
call :Log "ABORT: missing/empty bundled %~1 (%~2)"
call :Pause
exit /b 1

:DetectUnityJobWorkers
rem Sets _JWCOUNT, _CORESRC and _JWNOTE (how the count was chosen, for the screen).
rem Logical processors (threads) - 1 when detectable; else prompt.
setlocal EnableDelayedExpansion
set "_JWCOUNT="
set "_CORESRC="
set "_JWNOTE=logical CPUs minus one"
set "_LOGI=0"
rem  A separate minimized PowerShell window keeps this console's font intact.
set "_coresf=!TEMP!\pt_cores_%RANDOM%%RANDOM%.txt"
set "PT_CORESF=!_coresf!"
start "" /min /wait powershell -NoProfile -Command "try{$s=(Get-CimInstance Win32_Processor|Measure-Object -Property NumberOfLogicalProcessors -Sum).Sum;if(-not $s){$s=0}}catch{$s=0}; $s | Out-File -LiteralPath $env:PT_CORESF -Encoding ASCII"
set "PT_CORESF="
if exist "!_coresf!" for /f "usebackq tokens=1 delims= " %%N in ("!_coresf!") do set "_LOGI=%%N"
del "!_coresf!" >nul 2>&1
if !_LOGI! gtr 0 (
    set /a "_JWCOUNT=!_LOGI!-1"
    set "_CORESRC=!_LOGI! logical processors"
    goto DetectUnityJobWorkers_clamp
)
for /f "tokens=2 delims==" %%C in ('wmic cpu get NumberOfLogicalProcessors /value 2^>nul ^| findstr /I "NumberOfLogicalProcessors"') do set /a "_LOGI+=%%C" 2>nul
if !_LOGI! gtr 0 (
    set /a "_JWCOUNT=!_LOGI!-1"
    set "_CORESRC=!_LOGI! logical processors (WMIC)"
    goto DetectUnityJobWorkers_clamp
)
if defined NUMBER_OF_PROCESSORS (
    set /a "_JWCOUNT=%NUMBER_OF_PROCESSORS%-1"
    set "_CORESRC=%NUMBER_OF_PROCESSORS% logical processors"
    goto DetectUnityJobWorkers_clamp
)
echo.
echo [WARN] Could not detect CPU core count automatically.

:DetectUnityJobWorkers_ask
set "_in="
set /p "_in=Enter job-worker count for Unity (usually logical CPUs minus 1, e.g. 7 for 8 threads): "
if not defined _in call :NoInput || goto DetectUnityJobWorkers_giveup
if not defined _in goto DetectUnityJobWorkers_ask
rem  No pipe: a pipe re-parses the typed text, so an ampersand in it would run a command.
rem  for /f yields a token only for a non-digit; eol=0 so a leading semicolon is not skipped.
set "_inbad="
for /f "eol=0 delims=0123456789" %%X in ("!_in!") do set "_inbad=1"
rem  One or two digits, no leading zero: IF reads 010 as octal 8, and compares 08 as text, below 1.
if not "!_in:~2!"=="" set "_inbad=1"
if "!_in:~0,1!"=="0" set "_inbad=1"
if defined _inbad (
    echo [ERROR] Enter a whole number between 1 and 32.
    goto DetectUnityJobWorkers_ask
)
set "_JWCOUNT=!_in!"
set "_CORESRC=user specified"
set "_JWNOTE=the count you entered"
goto DetectUnityJobWorkers_clamp

:DetectUnityJobWorkers_giveup
rem  Reached only when stdin is exhausted. A called routine must not goto a menu, as that leaves
rem  a call frame pending; return a safe default and let the caller unwind.
set "_JWCOUNT=1"
set "_CORESRC=no input available - defaulted to 1"
set "_JWNOTE=the default"

:DetectUnityJobWorkers_clamp
rem  Kept to 1..32; the note then says the count was moved, not how it was worked out.
if !_JWCOUNT! lss 1 set "_JWCOUNT=1" & set "_JWNOTE=raised to the minimum, 1"
if !_JWCOUNT! gtr 32 set "_JWCOUNT=32" & set "_JWNOTE=capped at 32"
set "_DJW=!_JWCOUNT!"
set "_DCS=!_CORESRC!"
set "_DJN=!_JWNOTE!"
endlocal & set "_JWCOUNT=%_DJW%" & set "_CORESRC=%_DCS%" & set "_JWNOTE=%_DJN%"
goto :eof

:PrepareBootConfig
rem  In: PT_SRC = source boot.config, PT_OUT = output path, PT_JW = count for both worker keys.
rem  Set by the caller, not passed as call arguments, so special characters in the path survive.
rem  A blank source raises no read error, so the worker refuses it; a worker key the source lacks
rem  is added, so the file always carries the counts the screen reports.
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop';try{$n=$env:PT_JW;$src=@(Get-Content -LiteralPath $env:PT_SRC);if(-not ($src -match '\S')){exit 1};$out=@();$c=0;$m=0;foreach($line in $src){if($line -match '^job-worker-count='){$out+='job-worker-count='+$n;$c++}elseif($line -match '^job-worker-maximum-count='){$out+='job-worker-maximum-count='+$n;$m++}else{$out+=$line}};if($c -eq 0){$out+='job-worker-count='+$n};if($m -eq 0){$out+='job-worker-maximum-count='+$n};Set-Content -LiteralPath $env:PT_OUT -Value $out -Encoding ASCII;exit 0}catch{exit 1}"
set "_pbc=%errorlevel%"
set "_pbout=!PT_OUT!"
set "PT_SRC=" & set "PT_OUT=" & set "PT_JW="
if "%_pbc%"=="1" exit /b 1
if not exist "!_pbout!" exit /b 1
rem  An empty result means the source could not be read; never install it.
for %%F in ("!_pbout!") do if %%~zF EQU 0 exit /b 1
exit /b 0
rem =====================================================================================
rem  SUBMENU: System tools
rem =====================================================================================
:MenuTools
cls
call :Logo
rem  PT_PE_SCOPE picks the hive the PATH worker reads and writes. Cleared on entry so the editor
rem  only acts on a scope chosen this visit.
set "PT_PE_SCOPE="
echo !_cAccent!!_lIn!!_ruleH:~0,3!!_lOut! !_cEm!SYSTEM TOOLS !_cAccent!!_lIn!!_ruleH:~0,81!!_lOut!!_cReset!
call :Tip tools
echo  General-purpose tools, not tweaks. Each one reads first; the crash report only reads.
echo  A PATH edit is backed up first; closing a process cannot be undone ^(its unsaved work is lost^).
echo    !_cAccent! 1.!_cReset!  !_cEm!Edit PATH!_cReset!                      System / User environment variable!_cReset!
echo    !_cAccent! 2.!_cReset!  !_cEm!Find what is locking a file!_cReset!    and optionally close it!_cReset!
echo    !_cAccent! 3.!_cReset!  !_cEm!Crash ^& hardware-error report!_cReset!  read-only, from the event logs!_cReset!
echo    !_cAccent! 4.!_cReset!  !_cEm!Leftover settings check!_cReset!        drift sections, services by symptom; fixes if asked!_cReset!
echo    !_cAccent! 5.!_cReset!  !_cEm!What depends on a service!_cReset!      read-only!_cReset!
echo    !_cAccent! 0.!_cReset!  !_cEm!Back!_cReset!
if defined _PK if not defined _PKWAIT if not exist "!_PKDIR!\ready" set "_PK="
if not defined _PK if defined _ruleBtyped set "_ruleB=!_ruleBtyped!"
echo !_ruleB!

:MenuTools_ask
set "sel="
if defined _AN call :AnimGo
call :Pick
if defined _AN call :AnimStop
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto MenuTools_ask
if "!sel!"=="1" goto PathEditor
if "!sel!"=="2" goto LockFinder
if "!sel!"=="3" goto CrashReport
if "!sel!"=="4" goto LeftoverCheck
if "!sel!"=="5" goto SvcDepends
if "!sel!"=="0" goto MainMenu
goto MenuTools
rem =====================================================================================
rem  ACTION: Leftover settings check (read-only; every fix is its own question)
rem =====================================================================================
:LeftoverCheck
cls
call :Logo
echo ===================================  Leftover settings check  ====================================
echo  Reads leftovers other tools leave: boot flags, UAC, maintenance, Windows Update,
echo  Windows Security, excluded tweaks, scheduler and memory, and services grouped by
echo  what stops working without them. Nothing changes until a fix question is answered.
echo  A setting you chose on purpose is fine to keep.
echo ==================================================================================================
set "_lcn=0" & set "_lccap=" & set "_lcuac=" & set "_lcsvn=0" & set "_lcdid=" & set "_lcpart=" & set "_ynskip=" & set "_ynsaid=" & set "_FAILS=0"
rem  What sincript itself changed, from its own backups, so a check can tell a leftover from its work.
call :_lcOwnedScan
echo.
echo  [Boot configuration]
if "%_ELEV%"=="0" echo   [i] Skipped: reading it needs Administrator.
if "%_ELEV%"=="0" set "_lcpart=1"
if not "%_ELEV%"=="0" call :_lcBcd
echo.
echo  [User Account Control]
call :_lcUac
rem  Maintenance, Windows Update, Windows Security, excluded tweaks, scheduler and memory: the
rem  ::LCV~ rows at the end of this file, read by one worker in :_lcDrift and judged by :_lcVal.
call :_lcDrift
echo.
echo  [Core services]
call :_lcSvcAll
echo.
echo  [Services by symptom]
call :_lcSvcGroups
echo.
rem  A service table that could not be read is no all-clear: the verdict points to its [i] line.
if "!_lcn!"=="0" if defined _lcgun echo [OK] Nothing left behind in what could be read - see the [i] lines above.
if "!_lcn!"=="0" if defined _lcgun goto _lcEnd
if "!_lcn!"=="0" if not defined _lcpart if not defined _lxpart echo [OK] Nothing left behind among the settings this checks.
if "!_lcn!"=="0" if defined _lcpart if not defined _lxpart echo [OK] Nothing left behind in what could be read - the boot flags were not checked.
if "!_lcn!"=="0" if defined _lcpart if defined _lxpart echo [OK] Nothing left behind in what could be read - the boot flags were not checked, and see the [i] lines above.
if "!_lcn!"=="0" if not defined _lcpart if defined _lxpart echo [OK] Nothing left behind in what could be read - see the [i] lines above.
rem  Fix questions follow only where a fix is queued, in an elevated window: these are the gates of
rem  the fix phase below (boot caps, UAC, a drift section, core services, a service group). What is
rem  only reported asks nothing. Then the S hint comes before the save question, and S there saves
rem  nothing and skips them all; otherwise S is a No.
set "_lcfixq="
if defined _lccap set "_lcfixq=1"
if defined _lcuac set "_lcfixq=1"
for %%t in (mnt wu sec exc sch mem) do if defined _lxq_%%t set "_lcfixq=1"
if not "!_lcsvn!"=="0" set "_lcfixq=1"
if defined _lcgn if not "!_lcgn!"=="0" set "_lcfixq=1"
if "%_ELEV%"=="0" set "_lcfixq="
if defined _lcfixq echo   S at any question skips the rest.
set "_lcsav="
set "_askQ=Save this report to a text file? (Y/N): "
call :Ask _lcsav
if defined _lcfixq if /i "!_lcsav!"=="S" call :YnSkip
if defined _ynskip goto _lcFixDone
if /i "!_lcsav!"=="Y" call :LeftoverSave
if "!_lcn!"=="0" goto _lcEnd
if "%_ELEV%"=="0" echo [WARN] Not elevated - nothing can be fixed from here. Re-run as Administrator.
if "%_ELEV%"=="0" goto _lcEnd
set "_RUNTRACK=1"

:_lcFixCaps
if not defined _lccap goto _lcFixUac
set "_c="
set "_askQ=Remove the processor / memory limits from the boot configuration? (Y/N): "
call :Ask _c
if /i "!_c!"=="S" call :YnSkip
if defined _ynskip goto _lcFixDone
if /i not "!_c!"=="Y" goto _lcFixUac
rem  A copy of the whole store first: bcdedit /import puts it back.
set "_fnT=!BACKUP_DIR!\BCD_?.bak" & call :FreshName _lcbak
set "_lccmd=bcdedit /export "!_lcbak!""
call :RunVar _lccmd
if not "!_runrc!"=="0" (
    echo   [FAIL] The boot configuration could not be saved first - the limits were left alone.
    set /a _FAILS+=1
    goto _lcFixUac
)
echo   [BACKUP] Boot configuration -^> !_lcbak!
set "_lcdid=1"
for %%e in (!_lccap!) do call :_lcCapDel %%e

:_lcFixUac
if not defined _lcuac goto _lcFixDrift
set "_c="
set "_askQ=Turn UAC back on (EnableLUA=1, the Windows default)? (Y/N): "
call :Ask _c
if /i "!_c!"=="S" call :YnSkip
if defined _ynskip goto _lcFixDone
if /i not "!_c!"=="Y" goto _lcFixDrift
set "_lcdid=1"
call :SafeRegAdd "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" "EnableLUA" REG_DWORD 1 "UAC back on (EnableLUA=1)"

:_lcFixDrift
rem  One question per drift section that has something to fix (:_lcDrFix), then the services.
call :_lcDrFix

:_lcFixSvc
if defined _ynskip set "_lcsvn=0"
if "!_lcsvn!"=="0" goto _lcFixGroups
rem  The names first: the symptom groups after this ask the same question about other services.
set "_lcsvd="
for /l %%i in (1,1,!_lcsvn!) do for /f "delims=:" %%a in ("!_lcsv%%i!") do set "_lcsvd=!_lcsvd! %%a"
echo.
echo   Core services:!_lcsvd!
set "_c="
set "_askQ=Set these services back to their Windows start type? (Y/N): "
call :Ask _c
if /i "!_c!"=="S" call :YnSkip
if /i not "!_c!"=="Y" goto _lcFixGroups
set "_lcdid=1"
for /l %%i in (1,1,!_lcsvn!) do call :_lcSvcFix %%i

:_lcFixGroups
rem  One question per symptom group that has a Disabled service; :_lcSvcFixGroup asks and writes.
if not defined _lcgn goto _lcFixDone
set "_lcgi=0"

:_lcFixGroupNext
if defined _ynskip goto _lcFixDone
set /a _lcgi+=1
if !_lcgi! GTR !_lcgn! goto _lcFixDone
call :_lcSvcFixGroup !_lcgi!
goto _lcFixGroupNext

:_lcFixDone
if defined _lcdid call :Summary "Selected leftovers fixed. Reboot recommended."
if defined _lcdid call :RestartNote

:_lcEnd
if defined _lcown del "!_lcown!" >nul 2>&1
set "_lcown="
call :Pause
goto MenuTools

:LeftoverSave
rem  The read already ran on screen. A second pass writes the same sections to a text file for
rem  a console with no scrollback. setlocal so the second pass cannot change the fix queues.
if not defined BACKUP_DIR goto _lcSaveNoDir
if not exist "!BACKUP_DIR!\" goto _lcSaveNoDir
set "_fnT=!BACKUP_DIR!\Leftovers_?.txt" & call :FreshName _lcf
call :LeftoverSaveBody > "!_lcf!"
if not exist "!_lcf!" goto _lcSaveFail
for %%F in ("!_lcf!") do if %%~zF EQU 0 goto _lcSaveFail
echo   Saved: !_lcf!
goto :eof

:_lcSaveNoDir
echo   [FAIL] No backup folder - the report was not saved.
set /a _FAILS+=1
goto :eof

:_lcSaveFail
echo   [FAIL] The report was not saved.
set /a _FAILS+=1
goto :eof

:LeftoverSaveBody
setlocal EnableDelayedExpansion
set "_lcn=0" & set "_lccap=" & set "_lcuac=" & set "_lcsvn=0" & set "_lcpart=" & set "_lxpart=" & set "_lcgun="
echo Leftover settings check
echo.
echo  [Boot configuration]
if "%_ELEV%"=="0" echo   [i] Skipped: reading it needs Administrator.
if "%_ELEV%"=="0" set "_lcpart=1"
if not "%_ELEV%"=="0" call :_lcBcd
echo.
echo  [User Account Control]
call :_lcUac
call :_lcDrift
echo.
echo  [Core services]
call :_lcSvcAll
echo.
echo  [Services by symptom]
call :_lcSvcGroups
echo.
if "!_lcn!"=="0" if defined _lcgun echo [OK] Nothing left behind in what could be read - see the [i] lines above.
if "!_lcn!"=="0" if not defined _lcgun if not defined _lcpart if not defined _lxpart echo [OK] Nothing left behind among the settings this checks.
if "!_lcn!"=="0" if not defined _lcgun if defined _lcpart if not defined _lxpart echo [OK] Nothing left behind in what could be read - the boot flags were not checked.
if "!_lcn!"=="0" if not defined _lcgun if defined _lcpart if defined _lxpart echo [OK] Nothing left behind in what could be read - the boot flags were not checked, and see the [i] lines above.
if "!_lcn!"=="0" if not defined _lcgun if not defined _lcpart if defined _lxpart echo [OK] Nothing left behind in what could be read - see the [i] lines above.
endlocal
goto :eof

:_lcBcd
rem  Read-only worker: the BCD WMI provider, so no localized bcdedit text is parsed. It opens
rem  {current} by its well-known ID; an element that is not set throws and is skipped.
set "_lcres=!TEMP!\pt_lc_%RANDOM%%RANDOM%.txt"
set "PT_LC_RES=!_lcres!"
del "!_lcres!" >nul 2>&1
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $r=New-Object System.Collections.Generic.List[string]; try{ $st=(Invoke-CimMethod -Namespace root\wmi -ClassName BcdStore -MethodName OpenStore -Arguments @{File=''}).Store; $o=Invoke-CimMethod -InputObject $st -MethodName OpenObject -Arguments @{Id='{fa926493-6f1c-4193-a414-58f0b2456d1e}'}; if(-not $o.ReturnValue){throw 'no current entry'}; foreach($e in @(@('testsigning',0x16000049),@('nointegritychecks',0x16000048),@('nx',0x25000020),@('numproc',0x25000061),@('onecpu',0x26000060),@('truncatememory',0x15000007),@('removememory',0x25000031))){ try{ $g=Invoke-CimMethod -InputObject $o.Object -MethodName GetElement -Arguments @{Type=[uint32]$e[1]} }catch{ continue }; if(-not $g.ReturnValue){continue}; $p=$g.Element.CimInstanceProperties; if($p['Boolean']){ $v=[int][bool]$p['Boolean'].Value } elseif($p['Integer']){ $v=[uint64]$p['Integer'].Value } else { continue }; $r.Add('BCD|'+$e[0]+'|'+$v) }; $r.Add('END|ok') }catch{ $r.Clear(); $r.Add('BCD|unreadable') }; Set-Content -LiteralPath $env:PT_LC_RES -Value $r -Encoding ASCII"
set "PT_LC_RES="
set "_lcok=" & set "_lcbcdn=0"
if exist "!_lcres!" for /f "usebackq tokens=1-3 delims=|" %%a in ("!_lcres!") do (
    if "%%a"=="END" set "_lcok=1"
    if "%%a"=="BCD" call :_lcBcdRec "%%b" "%%c"
)
del "!_lcres!" >nul 2>&1
if not defined _lcok echo   [i] The boot configuration could not be read - nothing judged here.
if not defined _lcok set "_lcpart=1"
if defined _lcok if "!_lcbcdn!"=="0" echo   [OK] No leftover boot flags.
goto :eof

:_lcBcdRec
rem  %1 = element, %2 = its value from the worker; booleans arrive as 0 or 1.
set "_lce=%~1" & set "_lcv=%~2"
if "!_lce!"=="testsigning" if "!_lcv!"=="1" goto _lcTest
if "!_lce!"=="nointegritychecks" if "!_lcv!"=="1" goto _lcNoInt
if "!_lce!"=="nx" if "!_lcv!"=="2" goto _lcNx
if "!_lce!"=="onecpu" if "!_lcv!"=="1" goto _lcCap
if "!_lce!"=="numproc" goto _lcCap
if "!_lce!"=="truncatememory" goto _lcCap
if "!_lce!"=="removememory" goto _lcCap
goto :eof

:_lcTest
set /a _lcn+=1, _lcbcdn+=1
echo   [ADVISORY] Test Mode is on ^(testsigning^): Windows loads test-signed drivers. Unless you
echo              need it for driver work:  bcdedit /set {current} testsigning off
echo              If BitLocker is on, suspend it first: this flag is one it checks at boot.
goto :eof

:_lcNoInt
set /a _lcn+=1, _lcbcdn+=1
echo   [ADVISORY] Driver signature checks are off ^(nointegritychecks^). To turn them back on:
echo                bcdedit /deletevalue {current} nointegritychecks
echo              If BitLocker is on, suspend it first: this flag is one it checks at boot.
goto :eof

:_lcNx
set /a _lcn+=1, _lcbcdn+=1
echo   [ADVISORY] DEP is off for every program ^(nx AlwaysOff^), which drops a basic exploit
echo              protection. The Windows default:  bcdedit /set {current} nx OptIn
echo              If BitLocker is on, suspend it first: this flag is one it checks at boot.
goto :eof

:_lcCap
rem  Processor and memory caps: BitLocker does not check these by default, so they are fixable here.
set /a _lcn+=1, _lcbcdn+=1
set "_lccap=!_lccap! !_lce!"
if "!_lce!"=="numproc" echo   [ADVISORY] numproc=!_lcv!: Windows starts at most !_lcv! logical processors.
if "!_lce!"=="onecpu" echo   [ADVISORY] onecpu: Windows starts only the first processor.
if "!_lce!"=="truncatememory" echo   [ADVISORY] truncatememory=!_lcv!: Windows ignores memory above that address.
if "!_lce!"=="removememory" echo   [ADVISORY] removememory=!_lcv!: Windows ignores that many MB of memory.
goto :eof

:_lcCapDel
call :Run "bcdedit /deletevalue {current} %~1"
if not "!_runrc!"=="0" set /a _FAILS+=1
goto :eof

:_lcUac
set "_lcl="
for /f "tokens=1,3" %%a in ('reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" /v EnableLUA 2^>nul') do if /i "%%a"=="EnableLUA" set "_lcl=%%b"
if /i not "!_lcl!"=="0x0" echo   [OK] UAC is on.
if /i not "!_lcl!"=="0x0" goto :eof
set /a _lcn+=1
set "_lcuac=1"
echo   [ADVISORY] UAC is off ^(EnableLUA=0^): every program you start runs with full administrator
echo              rights, and Store apps may refuse to open. The Windows default is 1.
goto :eof

:_lcSvcAll
rem  name:start type Windows ships:display name. Start types from Microsoft's service guidance
rem  (2 Automatic, 3 Manual). Only Disabled (4) is reported; a missing service is skipped.
for %%s in (Dnscache:2:DNS_Client Dhcp:2:DHCP_Client nsi:2:Network_Store_Interface NlaSvc:2:Network_Location_Awareness BFE:2:Base_Filtering_Engine MpsSvc:2:Windows_Firewall EventLog:2:Windows_Event_Log Schedule:2:Task_Scheduler Winmgmt:2:Windows_Management_Instrumentation SystemEventsBroker:2:System_Events_Broker BrokerInfrastructure:2:Background_Tasks Appinfo:3:Application_Information BITS:3:Background_Transfer msiserver:3:Windows_Installer TrustedInstaller:3:Windows_Modules_Installer) do call :_lcSvc %%s
if "!_lcsvn!"=="0" echo   [OK] None of the core services checked here is disabled.
goto :eof

:_lcSvc
for /f "tokens=1-3 delims=:" %%a in ("%~1") do set "_lcs=%%a" & set "_lcd=%%b" & set "_lcdn=%%c"
set "_lcdn=!_lcdn:_= !"
set "_lcst="
for /f "tokens=1,3" %%a in ('reg query "HKLM\SYSTEM\CurrentControlSet\Services\!_lcs!" /v Start 2^>nul') do if /i "%%a"=="Start" set "_lcst=%%b"
if /i not "!_lcst!"=="0x4" goto :eof
set /a _lcn+=1, _lcsvn+=1
set "_lcsv!_lcsvn!=!_lcs!:!_lcd!"
set "_lctn=Automatic"
if "!_lcd!"=="3" set "_lctn=Manual"
echo   [ADVISORY] !_lcdn! ^(!_lcs!^) is Disabled; default: !_lctn!.
goto :eof

:_lcSvcFix
rem  %1 = index into _lcsv1.._lcsvN, each name:start type.
for /f "tokens=1,2 delims=:" %%a in ("!_lcsv%~1!") do call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Services\%%a" "Start" REG_DWORD %%b "%%a start type back to %%b"
goto :eof

:_lcOwnedScan
rem  Once per Leftover check: lists what sincript itself changed, read from its own backup folder, so a
rem  check reports "set by sincript" instead of a leftover. Sources: the per-value .reg backups (one
rem  [key] section, written in ANSI by :_BakWrite), every entry of the Preset_*.json files (a finished
rem  one holds them all on one line), and the Telemetry_* / Services_* undo files. Whole-registry and
rem  NetReset exports are skipped: they hold everything.
rem  Result lines: value|HKLM\key|name, service|name, task|\path\name - looked up by :_lcOwned.
set "_lcown=!TEMP!\pt_lcown_%RANDOM%.txt"
del "!_lcown!" >nul 2>&1
set "PT_LCO_DIR=!BACKUP_DIR!" & set "PT_LCO_RES=!_lcown!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; $o=New-Object System.Collections.Generic.List[string]; $d=$env:PT_LCO_DIR; $map=@(@('HKEY_LOCAL_MACHINE\','HKLM\'),@('HKEY_CURRENT_USER\','HKCU\'),@('HKEY_CLASSES_ROOT\','HKCR\'),@('HKEY_USERS\','HKU\'),@('HKEY_CURRENT_CONFIG\','HKCC\')); if(Test-Path -LiteralPath $d){ foreach($f in @(Get-ChildItem -LiteralPath $d -File)){ $n=$f.Name; if($n -like 'FullReg_*' -or $n -like 'NetReset_*'){ continue }; if($n -like '*.reg'){ $ls=[IO.File]::ReadAllLines($f.FullName); $keys=@($ls | Where-Object { $_ -match '^\[.+\]$' }); if($keys.Count -ne 1){ continue }; $k=$keys[0].Substring(1,$keys[0].Length-2); foreach($m in $map){ if($k.StartsWith($m[0])){ $k=$m[1]+$k.Substring($m[0].Length) } }; foreach($l in $ls){ if($l -match '^\x22([^\x22]+)\x22='){ $o.Add('value|'+$k+'|'+$matches[1]) } } } elseif($n -like 'Preset_*.json'){ foreach($l in [IO.File]::ReadAllLines($f.FullName)){ foreach($x in [regex]::Matches($l,'\x22key\x22:\x22([^\x22]+)\x22,\x22name\x22:\x22([^\x22]+)\x22')){ $o.Add('value|'+$x.Groups[1].Value.Replace('\\','\')+'|'+$x.Groups[2].Value) } } } elseif($n -like 'Telemetry_*.bat' -or $n -like 'Services_*.bat'){ foreach($l in [IO.File]::ReadAllLines($f.FullName)){ if($l -match '^call :pt_do sc config (?:\x22([^\x22]+)\x22|(\S+)) start='){ $s=$matches[1]; if(-not $s){ $s=$matches[2] }; $o.Add('service|'+$s) } elseif($l -match '^call :pt_do schtasks /Change /TN \x22([^\x22]+)\x22'){ $o.Add('task|'+$matches[1]) } } } } }; $o | Sort-Object -Unique | Out-File -LiteralPath $env:PT_LCO_RES -Encoding ASCII"
set "PT_LCO_DIR=" & set "PT_LCO_RES="
if not exist "!_lcown!" set "_lcown="
goto :eof

:_lcOwned
rem  %1 = value, service or task; %2 = key (HKLM\... as :SafeRegAdd takes it), service name or task
rem  path; %3 = value name. errorlevel 0 and _lcOwnBy=sincript when sincript's backups show it made
rem  the change; errorlevel 1 otherwise, including when the scan did not run.
set "_lcOwnBy="
if not defined _lcown exit /b 1
set "_lcoq=%~1|%~2"
if not "%~3"=="" set "_lcoq=!_lcoq!|%~3"
(findstr /i /x /l /c:"!_lcoq!" <"!_lcown!") >nul 2>&1 || exit /b 1
set "_lcOwnBy=sincript"
exit /b 0
rem =====================================================================================
rem  ACTION: PATH editor  (System Manager\Environment or HKCU\Environment)
rem =====================================================================================
:PathEditor
cls
call :Logo
echo ======================================  EDIT PATH VARIABLE  ======================================
echo  Edits the raw registry value, so %%VAR%% references stay intact; it is saved as REG_EXPAND_SZ.
echo  It never uses setx (which silently crops at 1024 chars and freezes %%VAR%% into literal paths).
echo  Each edit backs up the whole Environment key first; new programs see it without a sign-out.
echo --------------------------------------------------------------------------------------------------
echo  Which PATH?
echo     1.  System  (HKLM - affects all users, needs Administrator)
echo     2.  User    (HKCU - just you)
echo     0.  Back
rem  Since round 7 the rows take a click and 0 is Enter's default, so Enter alone still goes back while the click
rem  helper serves; without it the empty answer does, as before.
set "sel="
call :Pick 0
if not defined sel goto MenuTools
if "!sel!"=="1" ( set "PT_PE_SCOPE=machine" & goto PathEditor_show )
if "!sel!"=="2" ( set "PT_PE_SCOPE=user" & goto PathEditor_show )
if "!sel!"=="0" goto MenuTools
goto PathEditor

:PathEditor_show
if /i "%PT_PE_SCOPE%"=="machine" if "%_ELEV%"=="0" (
    echo.
    echo  [WARN] The System PATH needs Administrator: a save from this non-elevated window would fail.
    echo         Re-launch with Run as administrator, or pick User PATH instead.
    echo.
    call :Pause
    goto PathEditor
)
set "_pelist=!TEMP!\pt_path_%RANDOM%.txt"
set "_peres=!TEMP!\pt_pathres_%RANDOM%.txt"
set "_pesigf=!TEMP!\pt_pathsig_%RANDOM%%RANDOM%.txt"
del "!_pelist!" >nul 2>&1
set "_pesigv="
call :PathWorker list ""
if not exist "!_pelist!" (
    echo [ERROR] Could not read the PATH value ^(PowerShell blocked or unavailable^).
    call :Pause
    goto MenuTools
)
rem  Fingerprint of the PATH shown; remove-by-number refuses if PATH changed since, or if no
rem  fingerprint came back.
rem  _pesigf and _pesigv must differ by more than case: cmd variable names ignore case.
if exist "!_pesigf!" for /f "usebackq delims=" %%S in ("!_pesigf!") do set "_pesigv=%%S"
del "!_pesigf!" >nul 2>&1
set "_pen=0"
call :Utf8On
for /f "usebackq tokens=1,2,* delims=|" %%a in ("!_pelist!") do (
    set /a _pen+=1
    set "_pest[!_pen!]=%%b"
    set "_penm[!_pen!]=%%c"
)
call :Utf8Off
del "!_pelist!" >nul 2>&1
rem  Drawn anew (round 7): the click helper takes any row in the window, so neither the scope menu's rows
rem  nor a list shown before an edit, whose numbers may now name other entries, may stand above this one.
cls
echo ======================================  EDIT PATH VARIABLE  ======================================
if /i "%PT_PE_SCOPE%"=="machine" ( echo  System PATH - %_pen% entry^(ies^): ) else ( echo  User PATH - %_pen% entry^(ies^): )
echo     #   State     Folder
echo --------------------------------------------------------------------------------------------------
set "_peFrom=1"
call :_pePage
echo --------------------------------------------------------------------------------------------------
echo  [missing] = the folder does not exist on disk ^(a dead PATH entry^).
echo  Letters of any alphabet show as they are; control characters, ^^! and ^^^^ show as "?". An edit
echo  still targets the exact entry.

:PathEditor_ask
rem  The menu's rows are printed by every way back here (round 7's part 4b), so a no, a cancel or an answer no
rem  row has leaves them standing under what it printed and never scrolls them out of the window.
echo.
echo     A.  Add a folder
echo     R.  Remove an entry by number
echo     D.  Remove all dead ^(missing^) entries
echo     C.  Clean duplicate entries
echo     0.  Back
set "sel="
call :Pick
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto PathEditor_ask
if /i "!sel!"=="0" goto MenuTools
if /i "!sel!"=="A" goto PathEditor_add
if /i "!sel!"=="R" goto PathEditor_remove
if /i "!sel!"=="D" goto _peDead
if /i "!sel!"=="C" goto _peDedupe
if /i "!sel!"=="M" goto _peMore
goto _peRow

:_peDead
echo.
echo  Every entry marked [missing] goes, also one on a drive that is not plugged in right now.
set "_c="
set "_askQ=Remove all dead (missing) entries from PATH? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto PathEditor_show
set "PT_PE_ARG="
call :PathEditor_run dropdead ""
goto PathEditor_show

:_peDedupe
echo.
echo  The first copy of each folder stays where it is; the later copies go.
set "_c="
set "_askQ=Remove duplicate entries from PATH? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto PathEditor_show
set "PT_PE_ARG="
call :PathEditor_run dedupe ""
goto PathEditor_show

:_peMore
rem  The next page under the one shown, as :ListPage's lists stack theirs, then the menu's rows again
rem  (:PathEditor_ask prints them), so that the newest page ends with them too.
echo --------------------------------------------------------------------------------------------------
echo     #   State     Folder
call :_pePage
echo --------------------------------------------------------------------------------------------------
goto PathEditor_ask

:PathEditor_add
echo.
echo  Type or paste the folder to add ^(it is added at the END of PATH^).
set "_pfolder="
set /p "_pfolder=Folder (blank = cancel): "
if not defined _pfolder goto PathEditor_ask
rem  Strip quotes, as Explorer's Copy as path adds them.
set "_pfolder=!_pfolder:"=!"
if not defined _pfolder goto PathEditor_ask
rem  ; separates PATH entries: a folder whose name holds one would land as two entries, neither of
rem  them the folder. Quoting it helps cmd only, not the other programs that read PATH.
if not "!_pfolder:;=!"=="!_pfolder!" (
    echo  [ERROR] A folder whose name holds ; cannot go on PATH: Windows would read it as two.
    goto PathEditor_ask
)
rem  Pass the folder in PT_PE_ARG, not as a call argument: each call re-expands percent signs.
set "PT_PE_ARG=!_pfolder!"
call :PathEditor_run add ""
goto PathEditor_show

:PathEditor_remove
rem  Since round 7 the entry is picked from the PATH rows above (design D): its number, typed or clicked. The
rem  menu's rows stand in the window too and keep their meaning (A, R, D, C, M), and 0 goes back to the menu, as
rem  its Back says; 0 is Enter's default, so Enter alone still cancels while the click helper serves. _prm takes
rem  the loop's own counter, never a copy of sel (R5).
echo.
echo  Pick the entry to remove, or 0 to cancel.
set "sel="
call :Pick 0
if not defined sel goto PathEditor_ask
if "!sel!"=="0" goto PathEditor_ask
if /i "!sel!"=="A" goto PathEditor_add
if /i "!sel!"=="R" goto PathEditor_remove
if /i "!sel!"=="D" goto _peDead
if /i "!sel!"=="C" goto _peDedupe
if /i "!sel!"=="M" goto _peMore
set "_prm="
for /l %%I in (1,1,%_pen%) do if "!sel!"=="%%I" set "_prm=%%I"
rem  Guarded like every prompt: each backward jump's cycle passes through a NoInput guard. An answer no row has
rem  goes back to the menu (round 7's part 4c), which prints its rows again, as every way back to it does, so a run
rem  of them never scrolls those rows out of the window; a PATH row's number picked there asks its remove question.
if not defined _prm call :NoInput || goto ExitScript
if not defined _prm goto PathEditor_ask

:_peRmAsk
echo.
echo  About to remove:  !_penm[%_prm%]!
set "_pc="
set "_askQ=Proceed? (Y/N): "
call :Ask _pc
if /i not "!_pc!"=="Y" goto PathEditor_ask
call :PathEditor_run removeidx "%_prm%"
goto PathEditor_show

:_peRow
rem  A PATH row's number answered at the menu (decision L6(a), round 7): that entry's remove question, as
rem  R asks it. _prm takes the loop's own counter, never a copy of sel (R5); a number no row has asks again.
set "_prm="
for /l %%I in (1,1,%_pen%) do if "!sel!"=="%%I" set "_prm=%%I"
if not defined _prm goto PathEditor_ask
goto _peRmAsk

:PathEditor_run
rem  %1 = verb (add|removeidx|dropdead|dedupe)   %2 = argument (folder or index)
rem  Backs up the Environment key first, runs the PS worker, then reports from its result file.
set "_pverb=%~1"
set "_parg=%~2"
if /i "%PT_PE_SCOPE%"=="machine" (
    set "_pekey=HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Environment"
) else (
    set "_pekey=HKCU\Environment"
)
rem  No backup, no edit: if the Environment key export fails, PATH is not touched.
set "_BSV_OK="
call :BackupSingleValue "!_pekey!" "Path" "PATH (before %_pverb%)"
if not defined _BSV_OK (
    echo.
    echo  [ABORT] PATH was NOT changed - no backup could be written. Check that the backup folder
    echo          is writable, then try again.
    echo.
    call :Pause
    goto :eof
)
del "!_peres!" >nul 2>&1
call :PathWorker "%_pverb%" "%_parg%"
set "_perc=%errorlevel%"
echo.
call :Utf8On
if exist "!_peres!" type "!_peres!"
call :Utf8Off
del "!_peres!" >nul 2>&1
if "%_perc%"=="0" (
    call :Log "PATH %PT_PE_SCOPE% %_pverb% ok"
) else if "%_perc%"=="3" (
    echo  After a key the screen is cleared and the list read again: pick again there.
    call :Log "PATH %PT_PE_SCOPE% %_pverb% refused - PATH changed since it was listed, or could not be checked"
) else (
    echo [ERROR] The PATH edit failed - nothing was changed. If this is the System PATH,
    echo         make sure the window is elevated, then try again.
    call :Log "PATH %PT_PE_SCOPE% %_pverb% FAILED rc=%_perc%"
)
call :Pause
goto :eof

:_pePage
rem  One page of the PATH list: 18 rows from _peFrom, and an M row while there is more. After mode con a
rem  classic console keeps no scrollback, so a long PATH would push its first rows off the screen for good
rem  (as :ListPage): a page, its M row and the menu's rows fit the 36-row window.
set /a "_peTo=_peFrom+17"
if !_peTo! gtr !_pen! set "_peTo=!_pen!"
for /l %%I in (!_peFrom!,1,!_peTo!) do call :_peShow %%I
if !_pen! gtr 18 echo     M.  More ^(!_peFrom!-!_peTo! of !_pen! shown^)
set /a "_peFrom=_peTo+1"
if !_peFrom! gtr !_pen! set "_peFrom=1"
goto :eof

:_peShow
rem %1 = 1-based index; prints one aligned row in the shape the click helper reads (round 7): four spaces
rem  before a number up to 9 and three from 10, the number, a dot and two spaces, then the state and the
rem  folder (8+10+64 = 82 cells). The state is never blank: a label that starts with a space is no row.
set "_q1=   %1"
if %1 LSS 10 set "_q1=    %1"
set "_q2=!_pest[%1]!"
if not defined _q2 set "_q2=?"
set "_q2=!_q2!          "
set "_q2=!_q2:~0,10!"
set "_q3=!_penm[%1]!"
echo !_q1!.  !_q2!!_q3:~0,64!
goto :eof

:PathWorker
rem  %1 = list | add | removeidx | dropdead | dedupe     %2 = folder (add) or index (removeidx)
rem  PS worker, minimized. Reads the raw REG_EXPAND_SZ PATH so VAR references stay intact, edits
rem  it in .NET, writes it back as REG_EXPAND_SZ and broadcasts WM_SETTINGCHANGE. Entry text never
rem  round-trips through cmd: the listed number maps to the same split index.
set "PT_PE_MODE=%~1"
rem  Overwrite PT_PE_ARG only when an argument is passed: add sets it directly, the rest clear it.
if not "%~2"=="" set "PT_PE_ARG=%~2"
set "PT_PE_LIST=!_pelist!"
set "PT_PE_RES=!_peres!"
set "PT_PE_SIG=!_pesigf!"
set "PT_PE_SIGIN=!_pesigv!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; function Wu8($p){ [IO.File]::WriteAllLines($p,[string[]]@($input),(New-Object Text.UTF8Encoding $false)) }; function UQ($x){ $t=$x.Trim(); if($t.Length -ge 2 -and $t[0] -eq [char]34 -and $t[-1] -eq [char]34){ $t=$t.Substring(1,$t.Length-2) }; $t }; function NP($x){ $t=(UQ $x).TrimEnd('\'); if($t -match '\A[A-Za-z]:\z'){ $t=$t+'\' }; $t }; $scope=$env:PT_PE_SCOPE; if($scope -eq 'machine'){ $root=[Microsoft.Win32.Registry]::LocalMachine; $sub='SYSTEM\CurrentControlSet\Control\Session Manager\Environment' } else { $root=[Microsoft.Win32.Registry]::CurrentUser; $sub='Environment' }; $k=$root.OpenSubKey($sub,$false); $raw=''; if($k){ $raw=[string]$k.GetValue('Path',$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames); $k.Close() }; $parts=@(); if($raw){ foreach($p in ($raw -split ';')){ if($p -ne ''){ $parts+=$p } } }; $sg=[BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::Unicode.GetBytes([string]$raw))).Replace('-',''); $mode=$env:PT_PE_MODE; if($mode -eq 'list'){ $i=0; $o=@(); foreach($p in $parts){ $i++; $exp=[Environment]::ExpandEnvironmentVariables((UQ $p)); $state=if(Test-Path -LiteralPath $exp -PathType Container){'ok'}else{'[missing]'}; $dn=$p -replace '[\x00-\x1f\x7f]','?' -replace '[\x21\x5e]','?'; $o+=(''+$i+'|'+$state+'|'+$dn) }; $o | Wu8 $env:PT_PE_LIST; if($env:PT_PE_SIG){ $sg | Out-File -LiteralPath $env:PT_PE_SIG -Encoding ASCII }; exit 0 }; $orig=$parts.Count; $changed=$false; $note=''; if($mode -eq 'add'){ $f=$env:PT_PE_ARG; if($f){ $f=NP $f }; if($f){ $exists=$false; foreach($p in $parts){ if((NP $p) -ieq $f){ $exists=$true } }; if($exists){ $note='That folder is already in PATH - nothing added.' } else { $parts+=$f; $changed=$true; $note='Added: '+($f -replace '[\x00-\x1f\x7f]','?') } } } elseif($mode -eq 'removeidx'){ if(-not $env:PT_PE_SIGIN -or $env:PT_PE_SIGIN -ne $sg){ 'PATH changed since it was listed, or it could not be checked - nothing was removed. The refreshed list is shown below; pick again.' | Wu8 $env:PT_PE_RES; exit 3 }; $n=0; try{ $n=[int]$env:PT_PE_ARG }catch{ $n=0 }; if($n -ge 1 -and $n -le $parts.Count){ $rm=$parts[$n-1]; $keep=@(); for($j=0;$j -lt $parts.Count;$j++){ if($j -ne ($n-1)){ $keep+=$parts[$j] } }; $parts=$keep; $changed=$true; $note='Removed: '+($rm -replace '[\x00-\x1f\x7f]','?') } else { $note='That number is not in the list - nothing removed.' } } elseif($mode -eq 'dropdead'){ $keep=@(); $drop=0; foreach($p in $parts){ $exp=[Environment]::ExpandEnvironmentVariables((UQ $p)); if(Test-Path -LiteralPath $exp -PathType Container){ $keep+=$p } else { $drop++ } }; if($drop -gt 0){ $parts=$keep; $changed=$true }; $note='Removed '+$drop+' dead entry(ies).' } elseif($mode -eq 'dedupe'){ $seen=@{}; $keep=@(); $drop=0; foreach($p in $parts){ $key=(NP $p).ToLowerInvariant(); if($seen.ContainsKey($key)){ $drop++ } else { $seen[$key]=$true; $keep+=$p } }; if($drop -gt 0){ $parts=$keep; $changed=$true }; $note='Removed '+$drop+' duplicate entry(ies).' }; if(-not $changed){ $note | Wu8 $env:PT_PE_RES; exit 0 }; $new=($parts -join ';'); if($scope -eq 'machine'){ $kw=$root.OpenSubKey($sub,$true) } else { $kw=$root.OpenSubKey($sub,$true) }; if(-not $kw){ ('Could not open PATH for writing.') | Wu8 $env:PT_PE_RES; exit 1 }; try{ $kw.SetValue('Path',$new,[Microsoft.Win32.RegistryValueKind]::ExpandString); $kw.Close() }catch{ ('Write failed: '+$_.Exception.Message) | Wu8 $env:PT_PE_RES; exit 1 }; try{ $sig='using System;using System.Runtime.InteropServices;namespace PTB{public static class N{[DllImport(\"user32.dll\",CharSet=CharSet.Auto)]public static extern IntPtr SendMessageTimeout(IntPtr h,uint m,IntPtr w,string l,uint f,uint t,out UIntPtr r);}}'; $nt=$null;if([Text.Encoding]::Default.GetString([Text.Encoding]::Default.GetBytes([IO.Path]::GetTempPath())) -ne [IO.Path]::GetTempPath()){$nt=$env:SystemRoot+'\Temp\pt_cs_'+[guid]::NewGuid().ToString('N');[void][IO.Directory]::CreateDirectory($nt);$env:TMP=$nt;$env:TEMP=$nt}; try{ Add-Type -TypeDefinition $sig -Language CSharp }finally{ if($nt){ $env:TMP=$env:SystemRoot+'\Temp';$env:TEMP=$env:TMP; try{ [IO.Directory]::Delete($nt,$true) }catch{} } }; $r=[UIntPtr]::Zero; [void][PTB.N]::SendMessageTimeout([IntPtr]0xffff,0x1A,[IntPtr]::Zero,'Environment',2,5000,[ref]$r) }catch{}; ($note+[Environment]::NewLine+'PATH updated. New programs and shells see it now; already-open ones keep the old value until restarted.') | Wu8 $env:PT_PE_RES; exit 0"
set "_pwrc=%errorlevel%"
set "PT_PE_MODE=" & set "PT_PE_ARG=" & set "PT_PE_LIST=" & set "PT_PE_RES=" & set "PT_PE_SIG=" & set "PT_PE_SIGIN="
exit /b %_pwrc%
rem =====================================================================================
rem  ACTION: Find what is locking a file  (Restart Manager)
rem =====================================================================================
:LockFinder
cls
call :Logo
echo =================================  FIND WHAT IS LOCKING A FILE  ==================================
echo  Uses the Windows Restart Manager to list every process holding the file open, and marks the
echo  ones Windows flags as critical system processes ^(which must never be force-closed^).
echo  Listing is always safe; closing a process is opt-in, one at a time, and confirmed.
echo --------------------------------------------------------------------------------------------------
echo  Type or paste the full path to the file ^(e.g. a DLL or document you cannot delete^).
set "_lfpath="
set /p "_lfpath=File path (blank = back): "
if not defined _lfpath goto MenuTools
rem  Strip quotes, as Explorer's Copy as path adds them.
if defined _lfpath set "_lfpath=!_lfpath:"=!"
if not defined _lfpath goto MenuTools
rem  One file only: if exist accepts a folder or a wildcard, and the Restart Manager refuses both.
rem  A folder is told by its d attribute: if exist "path\" also matched a plain file in testing.
set "_lfbad=" & set "_lfat="
for /f "tokens=1* delims=*?" %%a in ("x!_lfpath!x") do if not "%%b"=="" set "_lfbad=1"
if not defined _lfbad for %%F in ("!_lfpath!") do set "_lfat=%%~aF"
if defined _lfat if /i "!_lfat:~0,1!"=="d" set "_lfbad=1"
if defined _lfbad (
    echo.
    echo  [ERROR] That is a folder or a wildcard pattern: !_lfpath!
    echo          Give the full path to one file.
    echo.
    call :Pause
    goto LockFinder
)
rem  Print the path late, with delayed expansion: at parse time a paren in it ends the block.
if not exist "!_lfpath!" (
    echo.
    echo  [ERROR] No such file: !_lfpath!
    echo          Give the full path to an existing file.
    echo.
    call :Pause
    goto LockFinder
)
set "_lflist=!TEMP!\pt_lock_%RANDOM%.txt"
set "_lfres=!TEMP!\pt_lockres_%RANDOM%.txt"
del "!_lflist!" >nul 2>&1
set "PT_LF_FILE=!_lfpath!"
call :LockWorker list
if not exist "!_lflist!" (
    echo [ERROR] Could not query the file ^(PowerShell blocked, or the Restart Manager
    echo         service is unavailable^).
    call :Pause
    goto MenuTools
)
set "_lfn=0"
call :Utf8On
for /f "usebackq tokens=1,2,3,4,* delims=|" %%a in ("!_lflist!") do (
    set /a _lfn+=1
    set "_lfpid[!_lfn!]=%%b"
    set "_lfcrit[!_lfn!]=%%c"
    set "_lfnm[!_lfn!]=%%d"
)
call :Utf8Off
del "!_lflist!" >nul 2>&1
echo.
if "%_lfn%"=="0" (
    echo  Nothing is holding that file open - it is free. If Explorer still refuses to
    echo  delete it, try refreshing the folder ^(F5^) or closing an Explorer preview pane.
    echo.
    call :Pause
    goto MenuTools
)
echo  %_lfn% process^(es^) holding this file:
echo     #   PID     Type        Process
echo --------------------------------------------------------------------------------------------------
for /l %%I in (1,1,%_lfn%) do call :_lfShow %%I
echo --------------------------------------------------------------------------------------------------
echo  [critical] = a core Windows process. Sincript will NOT close these - a reboot is
echo  the only safe way to release a file they hold.
echo     0.  Back
echo  Pick a process to close it.

:LockFinder_ask
echo.
set "sel="
call :Pick
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto LockFinder_ask
if "!sel!"=="0" goto MenuTools
rem  The loop sets _lfi to the number of the row picked, its own counter, never to the typed text: _lfi then
rem  indexes inside blocks with no raw input percent-expanded there, and sel itself is not copied (R5).
set "_lfi="
for /l %%I in (1,1,%_lfn%) do if "!sel!"=="%%I" set "_lfi=%%I"
if not defined _lfi goto LockFinder_ask
if /i "!_lfcrit[%_lfi%]!"=="critical" (
    echo.
    echo  [BLOCKED] !_lfnm[%_lfi%]! is a critical Windows process. Closing it would crash
    echo            or freeze Windows. Reboot to release the file instead.
    goto LockFinder_ask
)
echo.
echo  About to force-close:  PID !_lfpid[%_lfi%]!  -  !_lfnm[%_lfi%]!
echo  Any unsaved work in that program will be LOST. This does not delete the file.
set "_lc="
set "_askQ=Proceed? (Y/N): "
call :Ask _lc
if /i not "!_lc!"=="Y" goto LockFinder_ask
rem  Windows reuses a PID once its process ends: list the holders again, close only a PID on it.
del "!_lflist!" >nul 2>&1
set "PT_LF_FILE=!_lfpath!"
call :LockWorker list
if not exist "!_lflist!" goto _lfRecheckFail
set "_lfstill="
for /f "usebackq tokens=2 delims=|" %%a in ("!_lflist!") do if "%%a"=="!_lfpid[%_lfi%]!" set "_lfstill=1"
del "!_lflist!" >nul 2>&1
if not defined _lfstill goto _lfGone
call :Run "taskkill /PID !_lfpid[%_lfi%]! /F"
if not "!_runrc!"=="0" goto _lfKillFail
echo.
echo  It closed, so the file should now be free. Re-checking...
echo.
del "!_lflist!" >nul 2>&1
set "PT_LF_FILE=!_lfpath!"
call :LockWorker list
set "_lfn2=0"
if not exist "!_lflist!" goto _lfRecheckFail
for /f "usebackq tokens=1 delims=|" %%a in ("!_lflist!") do set /a _lfn2+=1
del "!_lflist!" >nul 2>&1
if "%_lfn2%"=="0" (
    echo  [OK] Nothing is holding the file now.
) else (
    echo  [NOTE] %_lfn2% process^(es^) still hold it - it may have relaunched, or another
    echo         program opened it. Re-run to see the current list.
)
call :Pause
goto MenuTools

:_lfGone
echo.
echo  [NOTE] PID !_lfpid[%_lfi%]! no longer holds the file, so nothing was closed. Run the lock
echo         finder again to see the current list.
call :Pause
goto MenuTools

:_lfKillFail
rem  Protected processes (antivirus, anti-cheat) refuse taskkill /F even from an elevated window.
echo.
echo  [FAIL] PID !_lfpid[%_lfi%]! could not be closed ^(taskkill exit !_runrc!: a protected process, or
echo         access denied^). The file is still held; a reboot releases it.
call :Log "FAIL: lock finder - taskkill exit !_runrc!"
call :Pause
goto MenuTools

:_lfRecheckFail
rem  No list means the worker's query failed - not that the file is free.
echo  [WARN] The file could not be checked again ^(the Restart Manager query failed^). Run the
echo         lock finder again to see whether it is free now.
call :Pause
goto MenuTools

:_lfShow
rem %1 = 1-based index; prints one aligned row (# / pid / type / name) in the shape the click helper reads:
rem  four spaces before a number up to 9 and three from 10, the number, a dot and two spaces, then the PID,
rem  never blank (a label that starts with a space is no row), the type and the name (8+8+12+52 = 80 cells).
set "_r1=   %1"
if %1 LSS 10 set "_r1=    %1"
set "_r2=!_lfpid[%1]!"
if not defined _r2 set "_r2=?"
set "_r2=!_r2!        "
set "_r2=!_r2:~0,8!"
set "_r3=!_lfcrit[%1]!            "
set "_r3=!_r3:~0,12!"
set "_r4=!_lfnm[%1]!"
echo !_r1!.  !_r2!!_r3!!_r4:~0,52!
goto :eof

:LockWorker
rem  Arg 1 = list. The path comes in PT_LF_FILE, set by the caller, so special characters survive.
rem  Restart Manager lists the holders; critical ones are never closed. The PID drives any close.
rem  A failed query exits 4 and writes NO list, so it never reads as nothing holds the file.
set "PT_LF_LIST=!_lflist!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; function Wu8($p){ [IO.File]::WriteAllLines($p,[string[]]@($input),(New-Object Text.UTF8Encoding $false)) }; $sig='using System;using System.Runtime.InteropServices;namespace PTR{[StructLayout(LayoutKind.Sequential)]public struct RUP{public int pid;public System.Runtime.InteropServices.ComTypes.FILETIME ft;}public enum AT{Unknown=0,MainWindow=1,OtherWindow=2,Service=3,Explorer=4,Console=5,Critical=1000}[StructLayout(LayoutKind.Sequential,CharSet=CharSet.Unicode)]public struct PI{public RUP Process;[MarshalAs(UnmanagedType.ByValTStr,SizeConst=256)]public string app;[MarshalAs(UnmanagedType.ByValTStr,SizeConst=64)]public string svc;public AT AppType;public uint Status;public uint Sess;[MarshalAs(UnmanagedType.Bool)]public bool restart;}public static class Rm{[DllImport(\"rstrtmgr.dll\",CharSet=CharSet.Unicode)]public static extern int RmStartSession(out uint h,int f,string k);[DllImport(\"rstrtmgr.dll\")]public static extern int RmEndSession(uint h);[DllImport(\"rstrtmgr.dll\",CharSet=CharSet.Unicode)]public static extern int RmRegisterResources(uint h,uint nf,string[] fs,uint na,RUP[] a,uint ns,string[] s);[DllImport(\"rstrtmgr.dll\")]public static extern int RmGetList(uint h,out uint need,ref uint have,[In,Out]PI[] arr,ref uint reason);}}'; try{ $nt=$null;if([Text.Encoding]::Default.GetString([Text.Encoding]::Default.GetBytes([IO.Path]::GetTempPath())) -ne [IO.Path]::GetTempPath()){$nt=$env:SystemRoot+'\Temp\pt_cs_'+[guid]::NewGuid().ToString('N');[void][IO.Directory]::CreateDirectory($nt);$env:TMP=$nt;$env:TEMP=$nt}; try{ Add-Type -TypeDefinition $sig -Language CSharp }finally{ if($nt){ $env:TMP=$env:SystemRoot+'\Temp';$env:TEMP=$env:TMP; try{ [IO.Directory]::Delete($nt,$true) }catch{} } } }catch{ exit 3 }; $file=$env:PT_LF_FILE; $key=[Guid]::NewGuid().ToString(); $h=0; if([PTR.Rm]::RmStartSession([ref]$h,0,$key) -ne 0){ exit 4 }; $out=@(); $bad=$false; try{ if([PTR.Rm]::RmRegisterResources($h,1,@($file),0,$null,0,$null) -ne 0){ throw }; [uint32]$need=0;[uint32]$have=0;[uint32]$reason=0; $rc=[PTR.Rm]::RmGetList($h,[ref]$need,[ref]$have,$null,[ref]$reason); if($rc -ne 0 -and $rc -ne 234){ throw }; if($need -gt 0){ $arr=[PTR.PI[]]::new($need); $have=$need; $rc=[PTR.Rm]::RmGetList($h,[ref]$need,[ref]$have,$arr,[ref]$reason); if($rc -ne 0){ throw }; if($rc -eq 0){ $i=0; for($j=0;$j -lt [int]$have;$j++){ $p=$arr[$j]; $i++; $nm=$p.app; if(-not $nm){ $nm='(pid '+$p.Process.pid+')' }; $dn=$nm -replace '[\x00-\x1f\x7f]','?' -replace '[\x21\x5e]','?'; $crit=if($p.AppType -eq [PTR.AT]::Critical){'critical'}else{'normal'}; $out+=(''+$i+'|'+$p.Process.pid+'|'+$crit+'|'+$dn+'|') } } } }catch{ $bad=$true }; [PTR.Rm]::RmEndSession($h) | Out-Null; if($bad){ exit 4 }; $out | Wu8 $env:PT_LF_LIST; exit 0"
set "_lwrc=%errorlevel%"
set "PT_LF_LIST=" & set "PT_LF_FILE="
exit /b %_lwrc%
rem =====================================================================================
rem  ACTION: Crash & hardware-error report  (read-only: reads two event logs, changes nothing)
rem =====================================================================================
:CrashReport
rem  Recent crashes and hardware, disk, driver and memory errors from the System and Application
rem  logs. Reads provider, event ID, level and named fields only - never the localized message text.
rem  Uses EventLogReader, not Get-WinEvent: that one reports an unreadable log as no events. A log
rem  is proven readable by reading its oldest record first; an unreadable one never counts as none
rem  found, and each none found is bounded by the days the log still holds. Three workers, as cmd
rem  caps a line at 8191 characters; the normalized events file between them is also the test input.
cls
call :Logo
echo ================================  CRASH ^& HARDWARE-ERROR REPORT  =================================
echo  Reads the System and Application event logs: which Windows component logged which event,
echo  at what level, and when. Never the message text. Read-only - nothing is changed.
echo --------------------------------------------------------------------------------------------------
echo  Reading the event logs ^(about 10 seconds, no input accepted^)...
call :DetectUndervolt
rem  The day window is set only here; the workers read it from PT_CR_DAYS.
set "_crdays=30"
set "_crcsv=!TEMP!\pt_crev_%RANDOM%%RANDOM%.txt"
set "_crsum=!TEMP!\pt_crsum_%RANDOM%%RANDOM%.txt"
set "_crstat=!TEMP!\pt_crstat_%RANDOM%%RANDOM%.txt"
set "_crlt=!TEMP!\pt_crlt_%RANDOM%%RANDOM%.txt"
set "_crtl=!TEMP!\pt_crtl_%RANDOM%%RANDOM%.txt"
set "_crhnt=!TEMP!\pt_crhnt_%RANDOM%%RANDOM%.txt"
call :_crCleanup
call :CrashCollect
if not exist "!_crcsv!" goto _crNoRead
call :CrashSummary
call :CrashTimeline
del "!_crcsv!" >nul 2>&1
if not exist "!_crsum!" goto _crNoRead
if not exist "!_crlt!" goto _crNoRead
call :_crReadStat
if not defined _cr_sys goto _crNoRead
rem  Hints are written one call level down, so the stderr redirect here covers a failed open.
rem  A missing hints file is reported, never shown as no hints.
set "_crnh=0"
set "_crhbad="
call :_crHintsFile 2>nul
if not exist "!_crhnt!" set "_crhbad=1"
set "_LOGMSG=CRASHREPORT system=!_cr_sys! !_cr_sysdays!d application=!_cr_app! !_cr_appdays!d hints=!_crnh!" & call :LogVar _LOGMSG

:CrashReport_show
cls
echo ================================  CRASH ^& HARDWARE-ERROR REPORT  =================================
type "!_crsum!"
echo.
type "!_crlt!"
echo --------------------------------------------------------------------------------------------------
call :_crVerdict
if defined _crhbad echo  [WARN] The hints could not be prepared - their temp file could not be written.
if not defined _crhbad if not "!_crnh!"=="0" echo  [i] !_crnh! hint^(s^) about what was found - press H to read them.
echo     H.  Read the hints
echo     S.  Save this report to the backup folder
echo     0.  Back

:CrashReport_ask
set "sel="
call :Pick
if not defined sel call :NoInput || goto _crQuit
if not defined sel goto CrashReport_ask
if /i "!sel!"=="H" goto _crHints
if /i "!sel!"=="S" goto _crSave
if "!sel!"=="0" goto _crLeave
goto CrashReport_ask

:_crHints
cls
echo ================================  CRASH ^& HARDWARE-ERROR REPORT  =================================
if defined _crhbad echo  [WARN] The hints could not be prepared - their temp file could not be written.
if not defined _crhbad if "!_crnh!"=="0" echo  No hints: nothing in this report matches a case with documented advice.
if exist "!_crhnt!" type "!_crhnt!"
echo --------------------------------------------------------------------------------------------------
call :Pause
goto CrashReport_show

:_crSave
rem  Saves plain ASCII: summary, timeline, final line and hints. Never message text, file paths or
rem  user names - a service command line can hold a secret. The stamp is checked to be digits and _.
if not exist "!BACKUP_DIR!\" goto _crSaveFail
set "_crbad="
if not defined _cr_stamp set "_crbad=1"
if defined _cr_stamp for /f "eol=_ delims=0123456789_" %%X in ("!_cr_stamp!") do set "_crbad=1"
if defined _crbad set "_cr_stamp=report"
set "_crout=!BACKUP_DIR!\CrashReport_!_cr_stamp!_%RANDOM%.txt"
call :_crWrite 2>nul
if not exist "!_crout!" goto _crSaveFail
echo.
echo  [OK] Saved: !_crout!
set "_LOGMSG=CRASHREPORT saved -> !_crout!" & call :LogVar _LOGMSG
call :Pause
goto CrashReport_show

:_crSaveFail
echo.
echo  [FAIL] The report could not be written to the backup folder:
echo           !BACKUP_DIR!
call :Log "FAIL: CRASHREPORT could not be saved"
call :Pause
goto CrashReport_show

:_crNoRead
call :_crCleanup
echo.
echo  [FAIL] The event logs could not be read: PowerShell is blocked or unavailable, or its output
echo         could not be written to the temp folder. Nothing was checked - this is NOT a clean
echo         bill of health.
call :Log "FAIL: CRASHREPORT workers produced no output"
call :Pause
goto MenuTools

:_crLeave
call :_crCleanup
goto MenuTools

:_crQuit
call :_crCleanup
goto ExitScript

:_crWrite
rem  One call level down so the caller's stderr redirect covers a file that cannot be opened.
rem  Carries the same final line as the screen, so a saved failed or partial read says so itself.
> "!_crout!" echo sincript - crash and hardware-error report
>>"!_crout!" echo Generated !_cr_gen!. Window: the last !_cr_days! days. Read by provider, event ID,
>>"!_crout!" echo level and named data fields only - no message text, no file paths, no user names.
>>"!_crout!" echo.
type "!_crsum!" >>"!_crout!"
>>"!_crout!" echo.
if exist "!_crtl!" type "!_crtl!" >>"!_crout!"
>>"!_crout!" echo.
>>"!_crout!" (call :_crVerdict)
>>"!_crout!" echo.
if defined _crhbad >>"!_crout!" echo  [WARN] The hints could not be prepared - their temp file could not be written.
if exist "!_crhnt!" type "!_crhnt!" >>"!_crout!"
goto :eof

:_crHintsFile
rem  One call level down so the caller's stderr redirect covers a file that cannot be opened.
>"!_crhnt!" (call :CrashHints)
goto :eof

:_crVerdict
rem  Reports the READ, not the machine: FAIL for an unreadable log, WARN for a capped or short
rem  read, OK only when both were read in full. Flat gotos: the text has parens. Echo only.
if /i "!_cr_sys!"=="fail" goto _crvFail
if /i "!_cr_app!"=="fail" goto _crvAppFail
if not "!_cr_capped!"=="0" goto _crvCap
if /i not "!_cr_sys!"=="ok" goto _crvShort
if /i not "!_cr_app!"=="ok" goto _crvShort
echo  [OK] Both logs were read and cover the full !_cr_days! days.
goto :eof

:_crvShort
echo  [WARN] Read, but not all !_cr_days! days of both logs - each "none found" above only covers
echo         the days its log still holds ^(see the first lines^).
goto :eof

:_crvCap
echo  [WARN] Reading stopped at !_cr_capped! matching events ^(newest first^): the counts above are a
echo         minimum, and each "none found" only covers the days that were read.
goto :eof

:_crvAppFail
echo  [FAIL] The Application log could not be read, so app crashes were NOT checked. Open Event
echo         Viewer, or run sincript from an elevated window and try again.
goto :eof

:_crvFail
echo  [FAIL] The System log could not be read, so nothing above rules out a crash. Open Event
echo         Viewer, or run sincript from an elevated window and try again.
goto :eof

:_crReadStat
rem  Takes only whitelisted KEY=VALUE lines, into _cr_* variables. Counts default to 0, so a missing
rem  key can only drop a hint, never invent one.
set "_crkeys=sys app sysdays appdays days gen stamp capped hw mce nocode vm46 disk ntfs rex tdr drvdate sin drv"
for %%K in (!_crkeys!) do set "_cr_%%K="
if not exist "!_crstat!" goto :eof
for /f "usebackq tokens=1,* delims==" %%a in ("!_crstat!") do for %%K in (!_crkeys!) do if /i "%%a"=="%%K" set "_cr_%%K=%%b"
for %%K in (capped hw mce nocode vm46 disk ntfs rex tdr) do if not defined _cr_%%K set "_cr_%%K=0"
if not defined _cr_days set "_cr_days=!_crdays!"
goto :eof

:_crCleanup
del "!_crcsv!" "!_crsum!" "!_crstat!" "!_crlt!" "!_crtl!" "!_crhnt!" >nul 2>&1
goto :eof

:CrashHints
rem  Warning-only advice, each hint gated on its own evidence; a tool not found adds nothing.
rem  Undervolt hint needs a machine check: WHEA Processor Core ids 18 19 28 29, or bugcheck 0x124.
rem  _crnh counts the hints shown; the caller zeroes it. Never write TdrDelay / TdrLevel here.
if "!_cr_hw!"=="0" goto _crh1
set /a _crnh+=1
echo   [i] Uncorrected hardware error or bugcheck 0x124: Microsoft names heat, failing hardware,
echo       memory or a failing CPU, and says to turn off over-clocking. Check the cooling and
echo       test the memory ^(Windows Memory Diagnostic^).

:_crh1
if not defined UVTOOL goto _crh2
if "!_cr_mce!"=="0" goto _crh2
set /a _crnh+=1
echo   [i] Undervolt tool found: !UVTOOL!
echo       Microsoft's 0x124 advice is to turn over-clocking off; an undervolt also runs the CPU
echo       off its stock settings, so retest at stock settings before suspecting the hardware.

:_crh2
if "!_cr_nocode!"=="0" goto _crh3
set /a _crnh+=1
echo   [i] Restart with no bugcheck code and no power-button press: Microsoft lists power loss,
echo       an underpowered or faulty power supply, overheating and over-clocking as the causes
echo       to check.

:_crh3
if "!_cr_vm46!"=="0" goto _crh4
set /a _crnh+=1
echo   [i] volmgr 46: crash-dump setup failed at that boot, so a crash then leaves no dump and no
echo       bugcheck code. Microsoft points at the page file configuration.

:_crh4
if "!_cr_disk!"=="0" goto _crh5
set /a _crnh+=1
echo   [i] Disk retries, resets or bad blocks: Microsoft points at the disk subsystem, storage
echo       drivers and firmware. chkdsk /scan is the read-only first check.

:_crh5
if "!_cr_ntfs!"=="0" goto _crh6
set /a _crnh+=1
echo   [i] NTFS reported corruption: run chkdsk /scan first ^(it only reads^). Microsoft ties these
echo       events to bad sectors or to disk requests that did not complete.

:_crh6
if "!_cr_rex!"=="0" goto _crh7
set /a _crnh+=1
echo   [i] Low virtual memory: RAM plus page file nearly ran out. Microsoft's memory-leak guidance
echo       starts from repeated 2004 events and the Commit size column in Task Manager.

:_crh7
if "!_cr_tdr!"=="0" goto _crh8
set /a _crnh+=1
echo   [i] Display driver resets ^(TDR^): Microsoft points at the display driver first, then at
echo       over-clocked parts, cooling and power. TdrLevel=0 turns detection off, and Microsoft
echo       says end users should not change the TdrDelay / TdrLevel keys.

:_crh8
if not defined _cr_drv goto _crh9
set /a _crnh+=1
echo   [i] A driver was installed less than a week before the first crash or unexpected restart:
echo       !_cr_drv!, on !_cr_drvdate!.
echo       Microsoft suggests checking drivers installed just before crashes began.

:_crh9
if not defined _cr_sin goto :eof
set /a _crnh+=1
echo   [i] sincript made changes on !_cr_sin!, before the first crash or unexpected restart here.
echo       The undo files that session wrote can be restored under Backups ^& status.
goto :eof

:CrashCollect
rem  Worker 1 of 3 - reads the logs into CSV PT_CR_OUT, columns K,T,Log,Prov,Id,Lvl,A,B,C: an L
rem  row per log, E per event, S per sincript session, one W row. EventLogReader: no message
rem  rendering, and failures are exceptions. Fields by name, never localized text like ServiceType.
rem  WHEA is classed by event ID, not level; an unknown ID counts as uncorrected, so the query
rem  reads levels 1-3 only. Newest first to a shared 30,000-event cap; covered days shrink to fit.
rem  SCM 7045 ImagePath is only tested for .sys, never written: it can hold a secret.
rem  Helper names carry an x prefix: PowerShell aliases beat functions, e.g. R and Rd.
set "PT_CR_OUT=!_crcsv!"
set "PT_CR_BAK=!BACKUP_DIR!"
set "PT_CR_DAYS=!_crdays!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; if(-not $env:PT_CR_OUT){ exit 2 }; $days=30; try{ $days=[int]$env:PT_CR_DAYS }catch{ $days=30 }; if($days -lt 1 -or $days -gt 365){ $days=30 }; $now=Get-Date; $from=$now.AddDays(-$days); $ic=[Globalization.CultureInfo]::InvariantCulture; $ap=[char]39; $rows=New-Object System.Collections.Generic.List[object]; function xR($k,$t,$l,$p,$i,$v,$x,$y,$z){ $rows.Add([pscustomobject]@{K=$k;T=$t;Log=$l;Prov=$p;Id=$i;Lvl=$v;A=$x;B=$y;C=$z}) }; function xS($s){ if($null -eq $s){ return '' }; $s=([string]$s) -replace '[^\x20-\x7e]','?' -replace '[\x21\x22\x25\x26\x2c\x3c\x3e\x5e\x7c]','?'; if($s.Length -gt 40){ $s=$s.Substring(0,40) }; return $s.Trim() }; function xRd($l,$x,$v){ $q=New-Object System.Diagnostics.Eventing.Reader.EventLogQuery($l,[System.Diagnostics.Eventing.Reader.PathType]::LogName,$x); if($v){ $q.ReverseDirection=$true }; return (New-Object System.Diagnostics.Eventing.Reader.EventLogReader($q)) }; function xWhy($e){ $x=$e.Exception; while($x.InnerException){ $x=$x.InnerException }; if($x -is [UnauthorizedAccessException]){ return 'denied' }; if($x -is [System.Diagnostics.Eventing.Reader.EventLogNotFoundException]){ return 'missing' }; return 'error' }; function xD($x,$n){ foreach($d in @($x.Event.EventData.Data)){ if($d -isnot [string] -and $d.Name -eq $n){ return [string]$d.InnerText } }; return '' }; function xP($x,$i){ $v=@($x.Event.EventData.Data); if($v.Count -gt $i){ if($v[$i] -is [string]){ return $v[$i] }; return [string]$v[$i].InnerText }; return '' }; function xAll($x){ return ((@($x.Event.EventData.Data) | ForEach-Object { if($_ -is [string]){ $_ } else { $_.InnerText } }) -join ' ') }; function xPv($p,$ids){ return ('(Provider[@Name='+$ap+$p+$ap+'] and ('+((@($ids) | ForEach-Object { 'EventID='+$_ }) -join ' or ')+'))') }; $st=@{}; $old=@{}; foreach($l in @('System','Application')){ $st[$l]='ok'; try{ $r=xRd $l '*'; $e=$r.ReadEvent(); if($null -ne $e){ $old[$l]=$e.TimeCreated; $e.Dispose() } else { $st[$l]='empty' } }catch{ $st[$l]=xWhy $_ } }; $clr=@{}; if($st['System'] -eq 'ok'){ try{ $r=xRd 'System' ('*[System['+(xPv 'Microsoft-Windows-Eventlog' @(104))+']]'); while($null -ne ($e=$r.ReadEvent())){ $ch=[string]([xml]$e.ToXml()).Event.UserData.LogFileCleared.Channel; if($ch -eq 'System' -or $ch -eq 'Application'){ $clr[$ch]=$e.TimeCreated.ToString('yyyy-MM-dd HH:mm',$ic) }; $e.Dispose() } }catch{} }; $w='TimeCreated[timediff(@SystemTime) <= '+([int64]$days*86400000)+']'; $sel=@((xPv 'Microsoft-Windows-Kernel-Power' @(41)),(xPv 'EventLog' @(6008)),(xPv 'Microsoft-Windows-WER-SystemErrorReporting' @(1001)),('(Provider[@Name='+$ap+'Microsoft-Windows-WHEA-Logger'+$ap+'] and (Level=1 or Level=2 or Level=3))'),(xPv 'Display' @(4101)),(xPv 'disk' @(7,153)),(xPv 'storahci' @(129)),(xPv 'stornvme' @(129)),(xPv 'Ntfs' @(55)),(xPv 'Microsoft-Windows-Ntfs' @(55,98)),(xPv 'Microsoft-Windows-Resource-Exhaustion-Detector' @(2004)),(xPv 'volmgr' @(46)),(xPv 'Service Control Manager' @(7045))); $bn=@{'A'='IRQL_NOT_LESS_OR_EQUAL';'1A'='MEMORY_MANAGEMENT';'3B'='SYSTEM_SERVICE_EXCEPTION';'50'='PAGE_FAULT_IN_NONPAGED_AREA';'7E'='SYSTEM_THREAD_EXCEPTION_NOT_HANDLED';'9F'='DRIVER_POWER_STATE_FAILURE';'D1'='DRIVER_IRQL_NOT_LESS_OR_EQUAL';'EF'='CRITICAL_PROCESS_DIED';'101'='CLOCK_WATCHDOG_TIMEOUT';'116'='VIDEO_TDR_FAILURE';'124'='WHEA_UNCORRECTABLE_ERROR';'133'='DPC_WATCHDOG_VIOLATION';'139'='KERNEL_SECURITY_CHECK_FAILURE'}; function xBn($s){ $k=$s.Substring(2).TrimStart('0'); if($bn.ContainsKey($k)){ return $bn[$k] }; return '' }; $wco=@(2,17,19,21,23,25,27,28,41,43,45,47,49); $wcpu=@(18,19,28,29); $cap=30000; $n=0; $cp=@{}; $lt=$now; if($st['System'] -eq 'ok'){ try{ $r=xRd 'System' ('*[System[('+($sel -join ' or ')+') and '+$w+']]') 1; while($null -ne ($e=$r.ReadEvent())){ if($n -ge $cap){ $cp['System']=$lt; $e.Dispose(); break }; $n++; $lt=$e.TimeCreated; $p=$e.ProviderName; $id=[int]$e.Id; $A=''; $B=''; $C=''; if($p -eq 'Microsoft-Windows-WHEA-Logger'){ $A='uncorrected'; if($wco -contains $id){ $A='corrected' }; if($wcpu -contains $id){ $B='cpu' } } elseif($p -ne 'EventLog' -and $p -ne 'volmgr'){ $x=[xml]$e.ToXml(); if($id -eq 41){ $v=xD $x 'BugcheckCode'; if($v -match '^[0-9]{1,10}$' -and $v -ne '0'){ $A='0x{0:X8}' -f [uint32]$v; $C=xBn $A }; $B=xD $x 'PowerButtonTimestamp' } elseif($id -eq 1001){ $m=[regex]::Match((xD $x 'param1'),'^0x([0-9A-Fa-f]{1,8})'); if($m.Success){ $A='0x{0:X8}' -f [Convert]::ToUInt32($m.Groups[1].Value,16); $C=xBn $A } } elseif($id -eq 4101){ $A=xP $x 0 } elseif($id -eq 7 -or $id -eq 153 -or $id -eq 129){ $A=[regex]::Match((xAll $x),'(Harddisk|RaidPort)[0-9]+').Value } elseif($id -eq 55){ $A=xD $x 'DriveName' } elseif($id -eq 98){ $A=xD $x 'CorruptionActionState'; $B=xD $x 'DriveName' } elseif($id -eq 2004){ $A=xD $x 'SystemCommitCharge'; $B=xD $x 'SystemCommitLimit' } elseif($id -eq 7045){ $A=xD $x 'ServiceName'; $ip=(xD $x 'ImagePath').Trim(); $B='service'; if($ip -match '\.sys\W*$'){ $B='driver'; if($A -match '^MpKsl[0-9a-fA-F]{8}$' -or $ip -match '(?i)\\Windows Defender\\Definition Updates\\'){ $B='defender' } } } }; xR 'E' $e.TimeCreated.ToString('yyyy-MM-dd HH:mm:ss',$ic) 'System' $p $id ([int]$e.Level) (xS $A) (xS $B) (xS $C); $e.Dispose() } }catch{ $st['System']=xWhy $_ } }; $lt=$now; if($st['Application'] -eq 'ok'){ try{ $r=xRd 'Application' ('*[System['+(xPv 'Application Error' @(1000))+' and '+$w+']]') 1; while($null -ne ($e=$r.ReadEvent())){ if($n -ge $cap){ $cp['Application']=$lt; $e.Dispose(); break }; $n++; $lt=$e.TimeCreated; $x=[xml]$e.ToXml(); $A=xD $x 'AppName'; if(-not $A){ $A=xP $x 0 }; $B=xD $x 'ModuleName'; if(-not $B){ $B=xP $x 3 }; $C=xD $x 'ExceptionCode'; if(-not $C){ $C=xP $x 6 }; xR 'E' $e.TimeCreated.ToString('yyyy-MM-dd HH:mm:ss',$ic) 'Application' $e.ProviderName ([int]$e.Id) ([int]$e.Level) (xS $A) (xS $B) (xS $C); $e.Dispose() } }catch{ $st['Application']=xWhy $_ } }; foreach($l in @('System','Application')){ $cov=0; $o=''; $s=$st[$l]; if($old.ContainsKey($l)){ $o=$old[$l].ToString('yyyy-MM-dd HH:mm',$ic); if($old[$l] -le $from){ $cov=$days } else { $cov=[int][Math]::Floor(($now-$old[$l]).TotalDays) } }; if($s -eq 'ok' -and $cp.ContainsKey($l)){ $s='capped'; $c2=[int][Math]::Floor(($now-$cp[$l]).TotalDays); if($c2 -lt $cov){ $cov=$c2 } }; xR 'L' $o $l '' '' '' $s $cov ([string]$clr[$l]) }; if($env:PT_CR_BAK -and (Test-Path -LiteralPath $env:PT_CR_BAK)){ $fs=@(Get-ChildItem -LiteralPath $env:PT_CR_BAK -File); $bk=@($fs | Where-Object { ($_.Name -match '_[0-9]+\.reg$' -and $_.Name -notlike 'FullReg_*') -or $_.Name -like 'Preset_*.json' -or $_.Name -like 'PowerPlan_*.bat' -or $_.Name -like 'Telemetry_*.bat' -or $_.Name -like 'Maintenance_*.bat' -or $_.Name -like 'Services_*.bat' -or $_.Name -like 'Startup_*.bat' -or $_.Name -eq 'Registry_undo.bat' -or $_.Name -like 'hosts_*.bak' -or $_.Name -like 'BCD_*.bak' -or $_.Name -like 'Discord*.bak' -or $_.Name -like 'Steam_localconfig_*.vdf' -or $_.Name -like 'NetReset_netsh_*.txt' }); foreach($f in @($fs | Where-Object { $_.Name -like 'PerfTweaks_*.log' -and $_.CreationTime -ge $from })){ $s0=$f.CreationTime; $s1=$f.LastWriteTime.AddMinutes(1); $nb=@($bk | Where-Object { $_.CreationTime -ge $s0 -and $_.CreationTime -le $s1 }).Count; xR 'S' $s0.ToString('yyyy-MM-dd HH:mm:ss',$ic) '' 'sincript' '' '' ([string]$nb) '' '' } }; $wc='0'; if($cp.Count -gt 0){ $wc=[string]$cap }; xR 'W' $now.ToString('yyyy-MM-dd HH:mm',$ic) '' '' '' '' ([string]$days) $now.ToString('yyyyMMdd_HHmm',$ic) $wc; $rows | Export-Csv -LiteralPath $env:PT_CR_OUT -NoTypeInformation -Encoding ASCII; exit 0"
set "PT_CR_OUT=" & set "PT_CR_BAK=" & set "PT_CR_DAYS="
goto :eof

:CrashSummary
rem  Worker 2 of 3 - classifies. Reads PT_CR_IN, writes the summary PT_CR_SUM and KEY=VALUE counts
rem  to PT_CR_STAT. A Kernel-Power 41 paired with its WER 1001 or EventLog 6008 counts once.
rem  Events are grouped in one pass; a Where-Object per category is far too slow.
rem  Wrap every collection in an array subexpression: a single object has no .Count in PS 5.1.
rem  A capped Application log with no event read says NOT READ, never none found.
set "PT_CR_IN=!_crcsv!"
set "PT_CR_SUM=!_crsum!"
set "PT_CR_STAT=!_crstat!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; if(-not $env:PT_CR_IN -or -not $env:PT_CR_SUM -or -not $env:PT_CR_STAT){ exit 2 }; $ic=[Globalization.CultureInfo]::InvariantCulture; $rows=@(Import-Csv -LiteralPath $env:PT_CR_IN); $W=$null; $L=@{}; $g=@{}; foreach($r in $rows){ if($r.K -eq 'W'){ $W=$r } elseif($r.K -eq 'L'){ $L[$r.Log]=$r } elseif($r.K -eq 'E'){ $k=$r.Log+' '+$r.Prov+' '+$r.Id; if(-not $g.ContainsKey($k)){ $g[$k]=New-Object System.Collections.ArrayList }; [void]$g[$k].Add($r) } }; if(-not $W){ exit 3 }; $days=[int]$W.A; if($days -lt 1){ exit 3 }; $cq='0'; if($W.C -match '^[1-9][0-9]{0,5}$'){ $cq=$W.C }; function xTm($s){ try{ return ([datetime]::ParseExact($s,'yyyy-MM-dd HH:mm:ss',$ic).Ticks/10000000) }catch{ return 0 } }; function xSt($n){ $r=$L[$n]; if(-not $r){ return 'fail' }; if($r.A -ne 'ok' -and $r.A -ne 'empty' -and $r.A -ne 'capped'){ return 'fail' }; if([int]$r.B -ge $days -and $r.A -ne 'capped'){ return 'ok' }; return 'short' }; $ss=xSt 'System'; $as=xSt 'Application'; $sd=[int]$L['System'].B; $ad=[int]$L['Application'].B; $M='Microsoft-Windows-'; function xG($p,$ids){ return @(foreach($i in $ids){ $v=$g['System '+$p+' '+$i]; if($v){ $v } }) }; $kp=@(xG ($M+'Kernel-Power') @(41)); $el=@(xG 'EventLog' @(6008)); $wer=@(xG ($M+'WER-SystemErrorReporting') @(1001)); $wh=@(foreach($k in @($g.Keys)){ if($k -like ('System '+$M+'WHEA-Logger *')){ $g[$k] } }); $whf=@($wh.Where({ $_.A -ne 'corrected' })); $whc=@($wh.Where({ $_.A -eq 'corrected' })); $tdr=@(xG 'Display' @(4101)); $sto=@(@(xG 'disk' @(153))+@(xG 'storahci' @(129))+@(xG 'stornvme' @(129))); $bad=@(xG 'disk' @(7)); $ntf=@(@(@(xG 'Ntfs' @(55))+@(xG ($M+'Ntfs') @(55,98))).Where({ [int]$_.Id -ne 98 -or ($_.A -match '^[0-9]+$' -and $_.A -ne '0') })); $rex=@(xG ($M+'Resource-Exhaustion-Detector') @(2004)); $vm=@(xG 'volmgr' @(46)); $ae=@(foreach($v in @($g['Application Application Error 1000'])){ if($v){ $v } }); $anr=($L['Application'].A -eq 'capped' -and $ae.Count -eq 0); function xBc($s){ if($s -match '^0x[0-9A-F]{8}$' -and $s -ne '0x00000000'){ return $s }; return '' }; function xAd($h,$c,$t){ $k=$c+' '+[Math]::Floor($t/1800); if(-not $h.ContainsKey($k)){ $h[$k]=New-Object System.Collections.ArrayList }; [void]$h[$k].Add($t) }; function xNr($h,$c,$t){ $b=[Math]::Floor($t/1800); foreach($j in @(($b-1),$b,($b+1))){ foreach($u in @($h[$c+' '+$j])){ if($null -ne $u -and [Math]::Abs($u-$t) -le 1800){ return $true } } }; return $false }; $bc=New-Object System.Collections.Generic.List[object]; $hk=@{}; $wt=@(foreach($r in $wer){ $v=xBc $r.A; $t=xTm $r.T; $bc.Add(@($v,$t,$r.C)); ,@($v,$t) }); $wu=@{}; $k1=0; $k2=0; foreach($r in @($kp | Sort-Object { xTm $_.T })){ $t=xTm $r.T; xAd $hk '' $t; $v=xBc $r.A; $p=$null; $pj=-1; $pd=601; for($j=0; $j -lt $wt.Count; $j++){ $d=$wt[$j][1]-$t; if(-not $wu.ContainsKey($j) -and $d -ge -60 -and $d -lt $pd){ $pd=$d; $pj=$j } }; if($pj -ge 0){ $wu[$pj]=1; $p=$wt[$pj][0] }; if($v -and -not ($null -ne $p -and ($p -eq $v -or $p -eq ''))){ $bc.Add(@($v,$t,$r.C)) }; if($v -or $p){ $k1++ } elseif($r.B -match '^[1-9][0-9]*$'){ $k2++ } }; $un=@($el.Where({ -not (xNr $hk '' (xTm $_.T)) })).Count; $k3=$kp.Count-$k1-$k2; $o=New-Object System.Collections.Generic.List[string]; function xO($s){ if($s.Length -gt 96){ $s=$s.Substring(0,96) }; $o.Add($s) }; function xLn($a,$n,$d){ return ('  {0,-30}{1,4}  {2}' -f $a,$n,$d) }; function xCn($li){ return ((@($li) | Group-Object | Sort-Object Count -Descending | ForEach-Object { if($_.Count -gt 1){ $_.Name+' x'+$_.Count } else { $_.Name } }) -join ', ') }; function xCv($n){ $r=$L[$n]; $s=xSt $n; if($s -eq 'fail'){ $y='the read failed'; if($r.A -eq 'denied'){ $y='access refused' } elseif($r.A -eq 'missing'){ $y='no such log' }; xO ('  '+$n+' log: COULD NOT BE READ ('+$y+') - finding nothing there proves nothing.'); return }; if($r.A -eq 'empty'){ xO ('  '+$n+' log: EMPTY - nothing has been logged since it was last cleared.') } elseif($n -eq 'Application' -and $anr){ xO ('  '+$n+' log: NOT READ - the System log used up the shared '+$cq+'-event cap.') } elseif($r.A -eq 'capped'){ xO ('  '+$n+' log: stopped at the shared '+$cq+'-event cap (newest first) - covers '+$r.B+' day(s).') } elseif($s -eq 'ok'){ xO ('  '+$n+' log: read, covers the full '+$days+' days.') } else { xO ('  '+$n+' log: read, but covers only '+$r.B+' day(s) - its oldest event is from '+$r.T+'.') }; if($r.C){ xO ('    It was cleared '+$r.C+': anything logged before that is gone.') } elseif($n -eq 'Application' -and $L['System'].C -and $r.T -and [Math]::Abs((xTm ($r.T+':00'))-(xTm ($L['System'].C+':00'))) -le 60){ xO ('    Probably cleared with the System log at '+$L['System'].C+' (only System records a clear).') } }; xCv 'System'; xCv 'Application'; xO ''; $none=@(); if($ss -eq 'fail'){ xO '  Restart, bugcheck, hardware, display, disk and memory checks: NOT DONE (log unreadable).' } else { $n=$kp.Count+$un; if($n -gt 0){ $pt=@(); if($k1){ $pt+=(''+$k1+' bugcheck') }; if($k2){ $pt+=(''+$k2+' power button held') }; if($k3){ $pt+=(''+$k3+' no code') }; if($un){ $pt+=(''+$un+' lone 6008') }; xO (xLn 'Unexpected restarts' $n ($pt -join ', ')) } else { $none+='unexpected restarts' }; if($bc.Count -gt 0){ xO (xLn 'Bugchecks (blue screens)' $bc.Count (xCn @(foreach($v in $bc){ if($v[0]){ ($v[0]+' '+$v[2]).Trim() } else { 'code not recorded' } }))) } else { $none+='bugchecks' }; if($whf.Count -gt 0){ xO (xLn 'Hardware errors, UNCORRECTED' $whf.Count ('WHEA-Logger '+(xCn @($whf.ForEach({ 'id '+$_.Id }))))) } else { $none+='uncorrected hardware errors' }; if($whc.Count -gt 0){ xO (xLn 'Hardware errors, corrected' $whc.Count ('WHEA-Logger '+(xCn @($whc.ForEach({ 'id '+$_.Id }))))) } else { $none+='corrected hardware errors' }; if($tdr.Count -gt 0){ xO (xLn 'Display driver resets (TDR)' $tdr.Count ('Display 4101: '+(xCn @($tdr.ForEach({ if($_.A){ $_.A } else { 'driver not named' } }))))) } else { $none+='display driver resets' }; if($sto.Count -gt 0){ xO (xLn 'Disk retries / resets' $sto.Count (xCn @($sto.ForEach({ ($_.Prov+' '+$_.Id+' '+$_.A).Trim() })))) } else { $none+='disk retries or resets (Windows storage drivers only; not a disk on nvmedisk)' }; if($bad.Count -gt 0){ xO (xLn 'Disk bad blocks' $bad.Count ('disk 7: '+(xCn @($bad.ForEach({ $_.A }))))) } else { $none+='bad blocks (not a disk on nvmedisk)' }; if($ntf.Count -gt 0){ xO (xLn 'NTFS corruption reported' $ntf.Count (xCn @($ntf.ForEach({ 'Ntfs '+$_.Id })))) } else { $none+='NTFS corruption' }; if($rex.Count -gt 0){ xO (xLn 'Low virtual memory' $rex.Count 'Resource-Exhaustion-Detector 2004') } else { $none+='low virtual memory' }; if($vm.Count -gt 0){ xO (xLn 'Crash-dump setup failed' $vm.Count 'volmgr 46') } else { $none+='crash-dump setup failures' }; if($none.Count -gt 0){ $t='  None found in the '+$sd+' day(s) the System log covers: '+($none -join ', ')+'.'; while($t.Length -gt 94){ $c=$t.LastIndexOf(' ',94); xO $t.Substring(0,$c); $t='    '+$t.Substring($c+1) }; xO $t } }; if($as -eq 'fail'){ xO (xLn 'App crashes (Application log)' '-' 'NOT READ - that log could not be read') } elseif($anr){ xO (xLn 'App crashes (Application log)' '-' 'NOT READ - the event cap was reached first') } elseif($ae.Count -gt 0){ xO (xLn 'App crashes (Application log)' $ae.Count (xCn @($ae.ForEach({ $_.A+' / '+$_.B })))) } else { xO (xLn 'App crashes (Application log)' 0 ('none in the '+$ad+' day(s) that log covers')) }; $has=@($bc.Where({ $_[0] -eq '0x00000124' })).Count; $f=[ordered]@{sys=$ss;app=$as;sysdays=$sd;appdays=$ad;days=$days;gen=$W.T;stamp=$W.B;capped=$cq;hw=($whf.Count+$has);mce=(@($wh.Where({ $_.B -eq 'cpu' })).Count+$has);nocode=$k3;vm46=$vm.Count;disk=($sto.Count+$bad.Count);ntfs=$ntf.Count;rex=$rex.Count;tdr=$tdr.Count}; $o | Out-File -LiteralPath $env:PT_CR_SUM -Encoding ASCII; @($f.Keys | ForEach-Object { $_+'='+$f[$_] }) | Out-File -LiteralPath $env:PT_CR_STAT -Encoding ASCII; exit 0"
set "PT_CR_IN=" & set "PT_CR_SUM=" & set "PT_CR_STAT="
goto :eof

:CrashTimeline
rem  Worker 3 of 3 - the timeline. Writes the latest five events to PT_CR_LT and all to PT_CR_TL,
rem  newest first, same-day repeats collapsed; appends drv / drvdate / sin to PT_CR_STAT.
rem  Group by hashtable, not Group-Object: it is quadratic in PowerShell 5.1.
set "PT_CR_IN=!_crcsv!"
set "PT_CR_LT=!_crlt!"
set "PT_CR_TL=!_crtl!"
set "PT_CR_STAT=!_crstat!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; if(-not $env:PT_CR_IN -or -not $env:PT_CR_LT -or -not $env:PT_CR_TL){ exit 2 }; $ic=[Globalization.CultureInfo]::InvariantCulture; $rows=@(Import-Csv -LiteralPath $env:PT_CR_IN); $M='Microsoft-Windows-'; function xTm($s){ try{ return [datetime]::ParseExact($s,'yyyy-MM-dd HH:mm:ss',$ic) }catch{ return [datetime]::MinValue } }; function xLb($r){ $p=$r.Prov -replace ('^'+$M),''; if($p -eq 'Service Control Manager'){ $p='SCM' } elseif($p -eq 'WER-SystemErrorReporting'){ $p='WER' } elseif($p -eq 'Resource-Exhaustion-Detector'){ $p='Resource-Exh' } elseif($p -eq 'Application Error'){ $p='App Error' }; return ($p+' '+$r.Id) }; function xDt($r){ $i=[int]$r.Id; $p=$r.Prov; $b=($r.A -match '^0x[0-9A-F]{8}$' -and $r.A -ne '0x00000000'); if($p -eq ($M+'Kernel-Power')){ if($b){ return ('bugcheck '+$r.A) }; if($r.B -match '^[1-9][0-9]*$'){ return 'power button held' }; return 'no bugcheck code recorded' }; if($i -eq 6008){ return 'unexpected shutdown, logged at the next boot' }; if($i -eq 1001){ if($b){ return ('bugcheck '+$r.A) }; return 'bugcheck, code not recorded' }; if($p -eq ($M+'WHEA-Logger')){ if($r.A -eq 'corrected'){ return 'corrected hardware error' }; return 'UNCORRECTED hardware error' }; if($i -eq 4101){ return ('display driver reset '+$r.A) }; if($i -eq 98){ return ('volume '+$r.B+' state '+$r.A) }; if($i -eq 55){ return ('corruption on '+$r.A) }; if($i -eq 2004){ if($r.A -match '^[0-9]+$' -and $r.B -match '^[1-9][0-9]*$'){ return ('commit '+([double]$r.A/1GB).ToString('0.0',$ic)+' of '+([double]$r.B/1GB).ToString('0.0',$ic)+' GB') }; return 'low virtual memory' }; if($i -eq 46){ return 'crash-dump setup failed' }; if($i -eq 1000){ return ($r.A+' / '+$r.B+' '+$r.C) }; if($i -eq 7045){ return ($r.A+' ('+$r.B+')') }; return $r.A }; $h=@{}; $lx=@{}; $m0=''; $ins=New-Object System.Collections.ArrayList; foreach($r in $rows.Where({ ($_.K -eq 'E' -or $_.K -eq 'S') -and ([int]$_.Id -ne 98 -or ($_.A -match '^[0-9]+$' -and $_.A -ne '0')) })){ $k=$r.K+'|'+$r.Log+'|'+$r.Prov+'|'+$r.Id+'|'+$r.A+'|'+$r.B+'|'+$r.C; if(-not $lx.ContainsKey($k)){ if($r.K -eq 'S'){ $lx[$k]=@('sincript session',('started; '+$r.A+' undo file(s) written')) } else { $lx[$k]=@((xLb $r),(xDt $r)) } }; $y=$lx[$k]; $d=$r.T.Substring(0,10)+'|'+$y[0]+'|'+$y[1]; $q=$h[$d]; if($q){ $q[0]++; if($r.T -lt $q[1]){ $q[1]=$r.T }; if($r.T -gt $q[2]){ $q[2]=$r.T } } else { $h[$d]=@(1,$r.T,$r.T,$y[0],$y[1]) }; if($r.K -eq 'E' -and $r.Log -eq 'System'){ if($r.Prov -eq 'Service Control Manager' -and $r.Id -eq '7045'){ [void]$ins.Add($r) }; if((($r.Prov -eq ($M+'Kernel-Power') -and $r.Id -eq '41') -or ($r.Prov -eq 'EventLog' -and $r.Id -eq '6008') -or ($r.Prov -eq ($M+'WER-SystemErrorReporting') -and $r.Id -eq '1001') -or ($r.Prov -eq ($M+'WHEA-Logger') -and $r.A -ne 'corrected')) -and ($m0 -eq '' -or $r.T -lt $m0)){ $m0=$r.T } } }; $gr=@(@(foreach($q in $h.Values){ $c=''; if($q[0] -gt 1){ $c=' x'+$q[0]+' (first '+$q[1].Substring(11,5)+')' }; $s='  '+$q[2].Substring(0,16)+'  '+$q[3].PadRight(22)+' '+$q[4]+$c; if($s.Length -gt 96){ $s=$s.Substring(0,96) }; [pscustomobject]@{ T=$q[2]; S=$s } }) | Sort-Object T -Descending); $dn=''; $dd=''; $sn=''; $hd=@(); function xCn($li){ return ((@($li) | Group-Object | Sort-Object Count -Descending | ForEach-Object { if($_.Count -gt 1){ $_.Name+' x'+$_.Count } else { $_.Name } }) -join ', ') }; if($ins.Count -gt 0){ $d1=xCn @($ins | Where-Object { $_.B -eq 'driver' } | ForEach-Object { $_.A+' (driver)' }); $d2=xCn @($ins | Where-Object { $_.B -ne 'driver' } | ForEach-Object { $_.A }); $s=('  {0,-30}{1,4}  {2}' -f 'Drivers/services installed',$ins.Count,((@($d1,$d2) | Where-Object { $_ }) -join '; ')); if($s.Length -gt 96){ $s=$s.Substring(0,96) }; $hd=@($s,'') }; $lt=$hd+@('  Latest events, newest first (a saved report lists them all):'); $all=$hd+@('  Timeline, newest first:'); if($gr.Count -eq 0){ $lt+='  (nothing to list)'; $all+='  (nothing to list)' } else { $lt+=@($gr | Select-Object -First 5 | ForEach-Object { $_.S }); $all+=@($gr | ForEach-Object { $_.S }) }; if($m0){ $f0=xTm $m0; $dr=@($ins | Where-Object { $_.B -eq 'driver' -and (xTm $_.T) -le $f0 -and (xTm $_.T) -ge $f0.AddDays(-7) } | Sort-Object T); if($dr.Count -gt 0){ $dn=$dr[$dr.Count-1].A; $dd=$dr[$dr.Count-1].T.Substring(0,10) }; $se=@($rows.Where({ $_.K -eq 'S' -and $_.A -match '^[1-9][0-9]*$' -and (xTm $_.T) -le $f0 }) | Sort-Object T); if($se.Count -gt 0){ $sn=$se[$se.Count-1].T.Substring(0,10) } }; if($env:PT_CR_STAT){ @(('drvdate='+$dd),('sin='+$sn),('drv='+$dn)) | Out-File -LiteralPath $env:PT_CR_STAT -Encoding ASCII -Append }; $lt | Out-File -LiteralPath $env:PT_CR_LT -Encoding ASCII; $all | Out-File -LiteralPath $env:PT_CR_TL -Encoding ASCII; exit 0"
set "PT_CR_IN=" & set "PT_CR_LT=" & set "PT_CR_TL=" & set "PT_CR_STAT="
goto :eof

:BackupSingleValue
rem  %1 = key  %2 = value  %3 = description
rem  Whole-key .reg backup via reg export for the PATH editor; sets _BSV_OK=1 only if it landed.
rem  Not :BackupValueLine: that writer handles only REG_DWORD and REG_SZ, and PATH is REG_EXPAND_SZ.
setlocal EnableDelayedExpansion
set "_key=%~1"
set "_val=%~2"
set "_desc=%~3"
set "_safe=!_key:\=_!"
set "_safe=!_safe::=!"
set "_safe=!_safe: =_!"
set "_safe=!_safe:/=_!"
set "_fnT=!BACKUP_DIR!\!_safe!_?.reg" & call :FreshName _bkp
set "_rk=!_key!"
rem  Map all five hive abbreviations, not only the ones used today.
set "_rk=!_rk:HKLM\=HKEY_LOCAL_MACHINE\!"
set "_rk=!_rk:HKCU\=HKEY_CURRENT_USER\!"
set "_rk=!_rk:HKCR\=HKEY_CLASSES_ROOT\!"
set "_rk=!_rk:HKU\=HKEY_USERS\!"
set "_rk=!_rk:HKCC\=HKEY_CURRENT_CONFIG\!"
reg export "!_rk!" "!_bkp!" /y >nul 2>&1
if errorlevel 1 goto _bsvFail
if not exist "!_bkp!" goto _bsvFail
echo   [BACKUP] !_desc! -^> !_bkp!
set "_LOGMSG=PATHBACKUP !_key! !_val! -> !_bkp!" & call :LogVar _LOGMSG
endlocal & set "_BSV_OK=1" & goto :eof

:_bsvFail
echo   [ERROR] Could not write a backup of !_key!.
call :Log "FAIL: PATHBACKUP !_key! !_val!"
endlocal & set "_BSV_OK=" & goto :eof
rem =====================================================================================
rem  HARDWARE PROBE: system disk media type (for the SysMain advisory)
rem =====================================================================================
:DetectSysDisk
rem  Sets SYSDISK=ssd, hdd or unknown; the if defined SYSDISK guard keeps it to one probe a session.
rem  Asks the volume via IOCTL_STORAGE_QUERY_PROPERTY, StorageDeviceSeekPenaltyProperty, opened with
rem  0 access. Do not switch to Get-PhysicalDisk / Get-Partition: one broken vendor storage provider
rem  makes them all throw. Failure leaves unknown, and the advisory it feeds only warns.
if defined SYSDISK goto :eof
set "SYSDISK=unknown"
rem  ---- tier 1: the answer this machine already gave, if the hardware has not changed ----
rem  Add-Type compiles C# for the probe, which is slow, so the answer is cached per machine, keyed
rem  on the device instance path of every internal disk: Windows moved or cloned to another disk
rem  changes the list, where disk 0 alone could be a data disk that stays. Each disk is listed under
rem  the driver that runs it: disk, or nvmedisk once EnableNVMeInterface has moved an NVMe disk to
rem  Windows' native NVMe driver (its path then starts NVME\, not SCSI\). disk is read first, so a
rem  PC with no disk on nvmedisk keeps the key it had; a disk that changes driver re-probes once.
rem  USB mass-storage disks (USBSTOR) are left out, so plugging one in does not re-probe; a USB 3
rem  disk in UAS mode lists as SCSI\Disk, like an internal one, so it re-probes once. Delete the
rem  file to re-probe.
set "_sdkey="
for %%S in (disk nvmedisk) do for /f "tokens=1,2,*" %%A in ('reg query "HKLM\SYSTEM\CurrentControlSet\Services\%%S\Enum" 2^>nul ^| findstr /I /C:"REG_SZ"') do (
    set "_sdv=%%C"
    if /i not "!_sdv:~0,8!"=="USBSTOR\" set "_sdkey=!_sdkey!%%C;"
)
set "_sddir=!LOCALAPPDATA!\Sincript"
set "_sdcache=!_sddir!\sysdisk.cache"
if not defined LOCALAPPDATA goto _sdProbe
if not defined _sdkey goto _sdProbe
if not exist "!_sdcache!" goto _sdProbe
set "_sdck=" & set "_sdcv="
for /f "usebackq tokens=1,* delims=|" %%A in ("!_sdcache!") do ( set "_sdck=%%A" & set "_sdcv=%%B" )
if not defined _sdcv goto _sdProbe
if not "!_sdck!"=="!_sdkey!" goto _sdProbe
rem  Only ssd or hdd are valid answers; anything else means the file was altered, so re-probe.
if /i not "!_sdcv!"=="ssd" if /i not "!_sdcv!"=="hdd" goto _sdProbe
set "SYSDISK=!_sdcv!"
call :Log "System disk media type: !SYSDISK! (cached)"
goto :eof

:_sdProbe
set "_sdres=!TEMP!\pt_sdisk_%RANDOM%.txt"
del "!_sdres!" >nul 2>&1
set "PT_SD_RES=!_sdres!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; $t='unknown'; $dl=if($env:SystemDrive){ $env:SystemDrive.Substring(0,1) }else{ 'C' }; try{ $sig='using System;using System.Runtime.InteropServices;namespace PTDisk{[StructLayout(LayoutKind.Sequential)]public struct SPQ{public uint PropertyId;public uint QueryType;[MarshalAs(UnmanagedType.ByValArray,SizeConst=1)]public byte[] AdditionalParameters;}[StructLayout(LayoutKind.Sequential)]public struct DSPD{public uint Version;public uint Size;[MarshalAs(UnmanagedType.U1)]public bool IncursSeekPenalty;}public static class N{[DllImport(\"kernel32.dll\",SetLastError=true,CharSet=CharSet.Auto)]public static extern IntPtr CreateFile(string n,uint a,uint s,IntPtr sec,uint d,uint f,IntPtr t);[DllImport(\"kernel32.dll\",SetLastError=true)]public static extern bool DeviceIoControl(IntPtr h,uint c,ref SPQ i,uint isz,ref DSPD o,uint osz,ref uint r,IntPtr ov);[DllImport(\"kernel32.dll\",SetLastError=true)]public static extern bool CloseHandle(IntPtr h);}}'; $nt=$null;if([Text.Encoding]::Default.GetString([Text.Encoding]::Default.GetBytes([IO.Path]::GetTempPath())) -ne [IO.Path]::GetTempPath()){$nt=$env:SystemRoot+'\Temp\pt_cs_'+[guid]::NewGuid().ToString('N');[void][IO.Directory]::CreateDirectory($nt);$env:TMP=$nt;$env:TEMP=$nt}; try{ Add-Type -TypeDefinition $sig -Language CSharp }finally{ if($nt){ $env:TMP=$env:SystemRoot+'\Temp';$env:TEMP=$env:TMP; try{ [IO.Directory]::Delete($nt,$true) }catch{} } }; $h=[PTDisk.N]::CreateFile('\\.\'+$dl+':',0,3,[IntPtr]::Zero,3,0,[IntPtr]::Zero); if($h -ne [IntPtr]::new(-1)){ $q=New-Object PTDisk.SPQ; $q.PropertyId=7; $q.QueryType=0; $q.AdditionalParameters=New-Object byte[] 1; $d=New-Object PTDisk.DSPD; $ret=0; if([PTDisk.N]::DeviceIoControl($h,0x2D1400,[ref]$q,[uint32][Runtime.InteropServices.Marshal]::SizeOf($q),[ref]$d,[uint32][Runtime.InteropServices.Marshal]::SizeOf($d),[ref]$ret,[IntPtr]::Zero)){ if($d.IncursSeekPenalty){ $t='hdd' }else{ $t='ssd' } }; [void][PTDisk.N]::CloseHandle($h) } }catch{}; if($t -eq 'unknown'){ try{ $n=(Get-Partition -DriveLetter $dl -ErrorAction Stop).DiskNumber; $pd=@(Get-PhysicalDisk -ErrorAction Stop | Where-Object { [string]$_.DeviceId -eq [string]$n }); if($pd.Count -ge 1){ $m=[string]$pd[0].MediaType; if($m -eq 'SSD'){ $t='ssd' } elseif($m -eq 'HDD'){ $t='hdd' } } }catch{} }; $t | Out-File -LiteralPath $env:PT_SD_RES -Encoding ASCII"
set "PT_SD_RES="
rem  The MediaType fallback runs only if the IOCTL fails, so it can only turn unknown into a result.
if exist "!_sdres!" for /f "usebackq tokens=1" %%T in ("!_sdres!") do set "SYSDISK=%%T"
del "!_sdres!" >nul 2>&1
call :Log "System disk media type: %SYSDISK%"
rem  Cache a real answer only: a cached unknown would make one failed probe permanent. Written with
rem  delayed expansion, as the device path holds special characters; the escaped bar separates.
if /i "%SYSDISK%"=="unknown" goto :eof
if not defined LOCALAPPDATA goto :eof
if not defined _sdkey goto :eof
if not exist "!_sddir!\" md "!_sddir!" >nul 2>&1
if not exist "!_sddir!\" goto :eof
> "!_sdcache!" echo !_sdkey!^|!SYSDISK!
set "_LOGMSG=System disk media type cached -> !_sdcache!" & call :LogVar _LOGMSG
goto :eof

:DetectUndervolt
rem  Sets UVTOOL to the CPU voltage or tuning tools found, or leaves it empty; UVPROBED caches it.
rem  Reports a TOOL, never a voltage; none found proves nothing, so it only strengthens a warning.
rem  Plain reg queries of known keys, no PowerShell: it runs at startup. Every tool found is listed.
if defined UVPROBED goto :eof
set "UVPROBED=1"
set "UVTOOL="
rem  Intel XTU installs a driver service under one of these names.
set "_uvhit="
reg query "HKLM\SYSTEM\CurrentControlSet\Services\XTU3SERVICE" >nul 2>&1 && set "_uvhit=1"
if not defined _uvhit reg query "HKLM\SYSTEM\CurrentControlSet\Services\XtuAcpiDriver" >nul 2>&1 && set "_uvhit=1"
if defined _uvhit call :_uvAdd "Intel XTU"
rem  AMD Ryzen Master ships a versioned driver service (V19, V20, V22 ...): match any version by name.
set "_uvhit="
reg query "HKLM\SYSTEM\CurrentControlSet\Services" /k /f "AMDRyzenMasterDriver" 2>nul | findstr /I /C:"AMDRyzenMasterDriver" >nul && set "_uvhit=1"
if defined _uvhit call :_uvAdd "AMD Ryzen Master"
rem  ThrottleStop is portable, so look for its autostart: a Run entry, a Startup-folder shortcut, or a
rem  Task Scheduler logon task - the usual way, since it needs administrator rights.
set "_uvhit="
reg query "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" 2>nul | findstr /I "ThrottleStop" >nul && set "_uvhit=1"
if not defined _uvhit reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run" 2>nul | findstr /I "ThrottleStop" >nul && set "_uvhit=1"
if not defined _uvhit if exist "!APPDATA!\Microsoft\Windows\Start Menu\Programs\Startup\ThrottleStop.lnk" set "_uvhit=1"
if not defined _uvhit if exist "%ProgramData%\Microsoft\Windows\Start Menu\Programs\Startup\ThrottleStop.lnk" set "_uvhit=1"
if not defined _uvhit reg query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\TaskCache\Tree" /s /k /f "ThrottleStop" 2>nul | findstr /I /C:"ThrottleStop" >nul && set "_uvhit=1"
if defined _uvhit call :_uvAdd "ThrottleStop"
set "_uvhit="
if defined UVTOOL call :Log "Undervolt tool(s) detected: !UVTOOL!"
if not defined UVTOOL call :Log "Undervolt tool: none of the known ones found"
goto :eof

:_uvAdd
if not defined UVTOOL ( set "UVTOOL=%~1" ) else ( set "UVTOOL=!UVTOOL! + %~1" )
goto :eof
rem =====================================================================================
rem  HARDWARE PROBE: display refresh rate (main-menu header and Status; nothing acts on it)
rem =====================================================================================
:ProbeRefresh
rem  Starts one background measurement of every display's refresh rate, never waiting; REFRESH, the
rem  header value of at most 14 columns, and REFRESH_ALL read pending until :DetectRefresh collects.
rem  Never cached across sessions: a refresh rate is a setting the user changes.
rem  Reads WinRT DisplayManager: an exact rate per display path, rounded to whole hertz.
rem  Not Win32_VideoController - per adapter, truncated - nor a user32 shim: a C# compile per run.
rem  Files in TEMP: .run marks a started worker; .tmp is renamed to the answer once complete.
rem  Records: S n = a display, R = remote session, E = failed, N = no display; n is 0-9999 or ?.
rem  If restarted while pending, the old path is kept in _hzold and its files deleted later.
if "!HZSTATE!"=="pending" set "_hzold=!_hzres!"
set "_hzres=!TEMP!\pt_hz_%RANDOM%%RANDOM%.txt"
del "!_hzres!" "!_hzres!.run" "!_hzres!.tmp" >nul 2>&1
set "HZSTATE=pending"
set "_hzdraws=0"
set "REFRESH=pending"
set "REFRESH_ALL=pending"
set "PT_HZ_RES=!_hzres!"
start "" /min powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $f=$env:PT_HZ_RES; if(-not $f){ exit 1 }; Set-Content -LiteralPath ($f+'.run') -Value 'run' -Encoding ASCII; $o=@(); try{ $g=(Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' -Name GlassSessionId -ErrorAction SilentlyContinue).GlassSessionId; if(($null -ne $g) -and ([int]$g -ne [Diagnostics.Process]::GetCurrentProcess().SessionId)){ $o+='R' }; $null=[Windows.Devices.Display.Core.DisplayManager, Windows.Devices.Display.Core, ContentType=WindowsRuntime]; $m=[Windows.Devices.Display.Core.DisplayManager]::Create([Windows.Devices.Display.Core.DisplayManagerOptions]::None); try{ $r=$m.TryReadCurrentStateForAllTargets(); if([string]$r.ErrorCode -ne 'Success'){ throw 'read failed' }; foreach($v in $r.State.Views){ foreach($p in $v.Paths){ $q=$p.PresentationRate; $hz='?'; if($q -and ($q.VerticalSyncRate.Denominator -gt 0)){ $x=[Math]::Floor($q.VerticalSyncRate.Numerator / $q.VerticalSyncRate.Denominator + 0.5); if(($x -ge 0) -and ($x -le 9999)){ $hz=[string]$x } }; $o+=('S '+$hz) } } } finally { $m.Dispose() } } catch { $o+='E' }; if($o.Count -eq 0){ $o=@('N') }; $t=$f+'.tmp'; $o | Out-File -LiteralPath $t -Encoding ASCII; Move-Item -LiteralPath $t -Destination $f -Force"
set "PT_HZ_RES="
goto :eof

:DetectRefresh
rem  Runs on every menu draw, so it must stay cheap: after the first call, no process and no wait.
if not defined HZSTATE call :ProbeRefresh
if not "!HZSTATE!"=="pending" goto :eof
if exist "!_hzres!" goto _hzCollect
set /a _hzdraws+=1
rem  No answer yet. Give up after 10 draws if the worker never created its .run marker, else after
rem  30. A later answer still replaces unknown; the give-up is logged once.
set "_hzlim=10"
if exist "!_hzres!.run" set "_hzlim=30"
if !_hzdraws! LSS !_hzlim! goto :eof
if "!REFRESH!"=="unknown" goto :eof
set "REFRESH=unknown"
set "REFRESH_ALL=unknown"
set "_hzwhy=it never started"
if exist "!_hzres!.run" set "_hzwhy=it started but has not finished"
set "_hzlog=Display refresh rate: no answer from the worker after !_hzdraws! menu draws - !_hzwhy!"
call :LogVar _hzlog
goto :eof

:_hzCollect
call :_hzParse
del "!_hzres!" "!_hzres!.run" >nul 2>&1
set "HZSTATE=done"
if defined _hzold del "!_hzold!" "!_hzold!.run" "!_hzold!.tmp" >nul 2>&1
set "_hzold="
set "_hzlog=Display refresh rate: !REFRESH_ALL! (header: !REFRESH!) - !_hzwhy!"
call :LogVar _hzlog
goto :eof

:_hzParse
rem  Turns the worker's answer file into REFRESH / REFRESH_ALL and sets _hzwhy for the log:
rem  R = remote, E or N or no usable rate = unknown, else the rates joined by / plus Hz.
rem  0 and 1 mean hardware default and show as ?. The header shows two rates plus +N, at most 14
rem  columns; Status shows eight. The file is in user-writable TEMP, so any record the worker
rem  never writes makes it all unknown. Reject any exclamation mark: delayed expansion drops it.
set "_hzbad=" & set "_hzr=" & set "_hze=" & set "_hzn=" & set "_hzsn=0" & set "_hzrecs=0"
set "_hzhdr=" & set "_hzall=" & set "_hzsep=" & set "_hzallq=1" & set "_hzwhy=malformed answer"
if not exist "!_hzres!" set "_hzwhy=no answer file" & goto _hzUnknown
(findstr /l /c:"^!" <"!_hzres!") >nul 2>&1
if errorlevel 2 set "_hzwhy=the answer could not be checked" & goto _hzUnknown
if not errorlevel 1 goto _hzUnknown
for /f "usebackq tokens=1-3" %%A in ("!_hzres!") do (
    set "_hzt1=%%A" & set "_hzt2=%%B" & set "_hzt3=%%C"
    if not defined _hzbad call :_hzRec
)
if defined _hzbad goto _hzUnknown
if defined _hzn if !_hzrecs! GTR 1 goto _hzUnknown
rem  Remote wins over a failed read: the worker notes the session before it reads the displays.
if defined _hzr set "REFRESH=remote" & set "REFRESH_ALL=remote" & set "_hzwhy=remote session" & goto :eof
if defined _hze set "_hzwhy=the worker failed" & goto _hzUnknown
if defined _hzn set "_hzwhy=no display on the desktop" & goto _hzUnknown
if !_hzsn! EQU 0 set "_hzwhy=empty answer" & goto _hzUnknown
for /l %%I in (1,1,%_hzsn%) do call :_hzJoin %%I
if defined _hzallq set "_hzwhy=Windows gave no usable rate" & goto _hzUnknown
set "REFRESH=!_hzhdr!Hz"
set "REFRESH_ALL=!_hzall!Hz"
set /a _hzmore=_hzsn-2
if !_hzmore! GTR 0 set "REFRESH=!REFRESH!+!_hzmore!"
set /a _hzmore=_hzsn-8
if !_hzmore! GTR 0 set "REFRESH_ALL=!REFRESH_ALL!+!_hzmore!"
set "_hzwhy=measured"
goto :eof

:_hzUnknown
set "REFRESH=unknown"
set "REFRESH_ALL=unknown"
goto :eof

:_hzRec
rem  One record in _hzt1.._hzt3, not call arguments: call would re-parse user-writable text.
set /a _hzrecs+=1
if defined _hzt3 set "_hzbad=1" & goto :eof
if "!_hzt1!"=="R" if not defined _hzt2 if not defined _hzr set "_hzr=1" & goto :eof
if "!_hzt1!"=="E" if not defined _hzt2 if not defined _hze set "_hze=1" & goto :eof
if "!_hzt1!"=="N" if not defined _hzt2 set "_hzn=1" & goto :eof
if not "!_hzt1!"=="S" set "_hzbad=1" & goto :eof
set "_hzv=!_hzt2!"
if not defined _hzv set "_hzbad=1" & goto :eof
if "!_hzv!"=="?" goto _hzRecKeep
rem  1-4 digits, no leading zero. eol=0 so a leading semicolon is not skipped; read late.
set "_hzx="
for /f "eol=0 delims=0123456789" %%x in ("!_hzv!") do set "_hzx=1"
if defined _hzx set "_hzbad=1" & goto :eof
if not "!_hzv:~4!"=="" set "_hzbad=1" & goto :eof
if not "!_hzv!"=="0" if "!_hzv:~0,1!"=="0" set "_hzbad=1" & goto :eof
if "!_hzv!"=="0" set "_hzv=?"
if "!_hzv!"=="1" set "_hzv=?"

:_hzRecKeep
if !_hzsn! GEQ 64 set "_hzbad=1" & goto :eof
set /a _hzsn+=1
set "_hzs[!_hzsn!]=!_hzv!"
goto :eof

:_hzJoin
rem  %1 = a position in the list (a counter, never file data).
set "_hzq=!_hzs[%~1]!"
if not "!_hzq!"=="?" set "_hzallq="
if %~1 LEQ 2 set "_hzhdr=!_hzhdr!!_hzsep!!_hzq!"
if %~1 LEQ 8 set "_hzall=!_hzall!!_hzsep!!_hzq!"
set "_hzsep=/"
goto :eof

:_hzShow
rem  Display section of Status: the session's value, never a new measurement. Drives nothing.
echo [Display]  (shown for information - no tweak or advisory uses it)
echo   Refresh rate  = !REFRESH_ALL!
if "!REFRESH!"=="pending" echo                   Still being measured in the background - the main menu shows it once it lands.
if "!REFRESH!"=="remote" echo                   A remote session: its displays are virtual, so no rate is shown.
if "!REFRESH!"=="unknown" echo                   Windows gave no rate, or the measurement could not run - the log says which.
if "!REFRESH!"=="pending" goto :eof
if "!REFRESH!"=="remote" goto :eof
if "!REFRESH!"=="unknown" goto :eof
echo                   The current mode's rate in whole hertz, as Windows reports it, one per display
echo                   in the order Windows lists them ^(a 59.94 Hz mode shows as 60^).
echo                   Measured once per launch: a rate changed since then shows after a restart.
echo                   VRR, G-SYNC, FreeSync or Dynamic Refresh Rate can run a panel below it.
if not "!REFRESH_ALL:?=!"=="!REFRESH_ALL!" echo                   A ? is a display Windows gave no usable rate for.
goto :eof

:DiskAdvisory
rem  SysMain advisory: warns only, never blocks or changes a default. Warns unless an SSD is
rem  confirmed; a confirmed SSD gets a positive line, so it differs from a probe that never ran.
if /i "%SYSDISK%"=="ssd" (
    echo   [i] Windows disk: SSD - SysMain has little to offer here, so turning it off is reasonable.
    goto :eof
)
if /i "%SYSDISK%"=="hdd" (
    echo   [ADVISORY] The Windows disk looks like a mechanical HDD - SysMain helps there; leave it on.
    goto :eof
)
echo   [ADVISORY] Could not identify the Windows disk type - if it is a mechanical HDD,
echo              leave SysMain enabled; it mainly helps spinning disks.
goto :eof

:VerboseStatusNote
rem  Windows ignores verbosestatus while DisableStatusMessages is nonzero in the same key; say so.
setlocal EnableDelayedExpansion
set "_dsm="
for /f "delims=" %%L in ('reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" /v "DisableStatusMessages" 2^>nul ^| findstr /I /C:"REG_DWORD"') do set "_dsm=%%L"
rem  Parse the last token with set /a, not findstr: a substring match reads 0x10 as 0x1.
set "_dsmon="
set "_dsmtok="
if defined _dsm for %%a in (!_dsm!) do set "_dsmtok=%%a"
set "_dsmval=0"
if defined _dsmtok set /a _dsmval=_dsmtok 2>nul
if not "!_dsmval!"=="0" set "_dsmon=1"
if defined _dsmon (
    echo   [i] DisableStatusMessages=1 is set and OVERRIDES verbose status: Windows shows no boot
    echo       messages until it is cleared. verbosestatus is written and backed up, but stays dormant.
) else (
    echo   [i] Verbose messages will appear at the next startup/logon. To turn them off,
    echo       restore this value from the Backups menu or set verbosestatus back to 0.
)
endlocal & goto :eof
rem =====================================================================================
rem  PRIVACY HELPERS: extra telemetry tasks, and the DiagTrack firewall block
rem =====================================================================================
:DisableTelemetryTasks
rem  Disables a vetted set of telemetry tasks, each by its full path \Microsoft\Windows\<folder>\<name>
rem  through Get-ScheduledTask -TaskPath -TaskName: a name alone is not unique (Device, Proxy), so a
rem  task of another vendor, or in another Microsoft folder, that shares one is never touched. A task
rem  this build lacks (24H2 dropped the CEIP ones) counts as not on this build, never as a failure.
rem  Reports found / disabled / checked, so absent and failed stay distinct; a worker that answered
rem  nothing is a [FAIL], never 'none present'. Keep the list equal to PT_TL_TASKS.
rem  Only the DiskDiagnostic DataCollector, never the Resolver: that one warns of a dying disk.
set "_tkres=!TEMP!\pt_tasks_%RANDOM%.txt"
del "!_tkres!" >nul 2>&1
set "PT_TK_RES=!_tkres!"
set "PT_TK_NAMES=\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser|\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser Exp|\Microsoft\Windows\Application Experience\ProgramDataUpdater|\Microsoft\Windows\Customer Experience Improvement Program\Consolidator|\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip|\Microsoft\Windows\Windows Error Reporting\QueueReporting|\Microsoft\Windows\Application Experience\MareBackup|\Microsoft\Windows\Application Experience\StartupAppTask|\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector|\Microsoft\Windows\Maps\MapsToastTask|\Microsoft\Windows\Customer Experience Improvement Program\KernelCeipTask|\Microsoft\Windows\Application Experience\AitAgent|\Microsoft\Windows\Autochk\Proxy|\Microsoft\Windows\Device Information\Device|\Microsoft\Windows\Device Information\Device User|\Microsoft\Windows\Feedback\Siuf\DmClient|\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; $names=@($env:PT_TK_NAMES -split '\|'); $found=0; $ok=0; $err=0; foreach($n in $names){ if($n){ $i=$n.LastIndexOf('\'); try{ $ts=@(Get-ScheduledTask -TaskPath $n.Substring(0,$i+1) -TaskName $n.Substring($i+1) -ErrorAction Stop) }catch{ if($_.CategoryInfo.Category -ne 'ObjectNotFound'){ $err++ }; $ts=@() }; foreach($t in $ts){ $found++; try{ Disable-ScheduledTask -InputObject $t -ErrorAction Stop | Out-Null; $ok++ }catch{} } } }; (''+$found+' '+$ok+' '+$names.Count+' '+$err) | Out-File -LiteralPath $env:PT_TK_RES -Encoding ASCII"
set "PT_TK_RES=" & set "PT_TK_NAMES="
if not exist "!_tkres!" (
    echo         [FAIL] Extra telemetry tasks: PowerShell returned no answer - nothing was checked.
    call :Log "FAIL: TASKS extra - no worker answer"
    set /a _FAILS+=1
    goto :eof
)
set "_tkf=0" & set "_tko=0" & set "_tkn=0" & set "_tke=0"
if exist "!_tkres!" for /f "usebackq tokens=1,2,3,4" %%a in ("!_tkres!") do ( set "_tkf=%%a" & set "_tko=%%b" & set "_tkn=%%c" & set "_tke=%%d" )
del "!_tkres!" >nul 2>&1
rem  A lookup that failed for another reason than "no such task" means Task Scheduler did not
rem  answer: those tasks were not checked, which is not "none exist".
if not "!_tke!"=="0" (
    echo         [FAIL] Extra telemetry tasks: Task Scheduler did not answer for !_tke! of !_tkn! - those were not checked.
    call :Log "FAIL: TASKS extra - !_tke! of !_tkn! lookups failed"
    set /a _FAILS+=1
)
if "!_tkf!"=="0" if not "!_tke!"=="0" goto :eof
if "!_tkf!"=="0" (
    echo   [SKIP] Extra telemetry tasks: none of the !_tkn! are on this build.
    call :Log "TASKS extra: none of !_tkn! on this build"
    goto :eof
)
if "!_tko!"=="0" (
    set "_why=run as Administrator"
    if not "%_ELEV%"=="0" set "_why=Windows or a policy protects them, see the log"
    echo         [FAIL] Extra telemetry tasks: found !_tkf! but disabled none - !_why!.
    call :Log "FAIL: TASKS extra found=!_tkf! disabled=0"
    set /a _FAILS+=1
    goto :eof
)
if !_tko! LSS !_tkf! (
    echo   [WARN] Extra telemetry tasks: disabled !_tko! of !_tkf! found - the rest refused, see the log.
    call :Log "WARN: TASKS extra found=!_tkf! disabled=!_tko!"
    set /a _FAILS+=1
    goto :eof
)
echo   [OK] Extra telemetry tasks: disabled !_tko! of !_tkf! found.
rem  The rest of the list is not on this build: Windows 10-era tasks, or ones Windows has removed.
set /a "_tka=_tkn-_tkf-_tke" 2>nul
if !_tka! GTR 0 echo        The other !_tka! of the !_tkn! are not on this build - nothing to disable there.
call :Log "OK: TASKS extra found=!_tkf! disabled=!_tko! not on this build=!_tka!"
goto :eof

:DisableNvidiaTelemetryTasks
rem  Disables NvTmRep* / NvTmMon* tasks BY NAME PREFIX (NvTmRepOnLogon_ runs the same reporter at
rem  every logon): driver updates change their folder path.
rem  NvDriverUpdateCheckDaily_ is not telemetry and is left alone. First writes an undo
rem  Telemetry_nvidia_*.bat - the Backups revert menu lists Telemetry_*.bat - that re-enables only
rem  the tasks that were enabled; a failed write warns but does not block.
set "_nvres=!TEMP!\pt_nvtasks_%RANDOM%.txt"
del "!_nvres!" >nul 2>&1
set "_nvundo="
if exist "!BACKUP_DIR!\" set "_fnT=!BACKUP_DIR!\Telemetry_nvidia_?.bat" & call :FreshName _nvundo
set "PT_NV_RES=!_nvres!"
set "PT_NV_UNDO=!_nvundo!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; $q=[char]34; try{ $all=@(Get-ScheduledTask -ErrorAction Stop) }catch{ 'E 0 0' | Out-File -LiteralPath $env:PT_NV_RES -Encoding ASCII; exit 2 }; $ts=@($all | Where-Object { $_.TaskName -match '^(NvTmRep|NvTmMon)' }); $found=$ts.Count; $ok=0; $wrote=0; if($found -gt 0 -and $env:PT_NV_UNDO){ $L=@('@echo off','setlocal',('set '+$q+'PT_OK=0'+$q),('set '+$q+'PT_FAIL=0'+$q),'rem  Sincript NVIDIA telemetry tasks undo.','rem  Re-enables the NVIDIA telemetry scheduled tasks that were enabled before sincript','rem  disabled them - only those. Read from Get-ScheduledTask, so nothing here depends on','rem  the display language. Safe to run more than once - from sincript or an elevated prompt.',''); foreach($t in $ts){ $f=$t.TaskPath+$t.TaskName; if($t.State -eq 'Disabled'){ $L+=('rem  task '+$f+' was already disabled when this file was written - left alone') } else { $L+=('call :pt_do schtasks /Change /TN '+$q+$f+$q+' /Enable') } }; $L+=@('',('if '+$q+'%%PT_FAIL%%'+$q+'=='+$q+'0'+$q+' echo [OK] Restored %%PT_OK%% item(s).'),('if not '+$q+'%%PT_FAIL%%'+$q+'=='+$q+'0'+$q+' echo [WARN] %%PT_OK%% restored, %%PT_FAIL%% FAILED - see the [FAIL] lines above.'),('if not '+$q+'%%PT_FAIL%%'+$q+'=='+$q+'0'+$q+' echo        Re-run this file from an elevated prompt.'),('if '+$q+'%%~1'+$q+'=='+$q+$q+' pause'),'exit /b %%PT_FAIL%%','','rem  Flat on purpose: no ( ) block, so nothing here depends on delayed expansion.',':pt_do','%%*','if errorlevel 1 goto :pt_bad','set /a PT_OK+=1','exit /b',':pt_bad','set /a PT_FAIL+=1','echo   [FAIL] %%*','exit /b'); if(@($L | Where-Object { $_ -like 'call :pt_*' }).Count -eq 0){ $wrote=2 } else { Set-Content -LiteralPath $env:PT_NV_UNDO -Value $L -Encoding ASCII; if(Test-Path -LiteralPath $env:PT_NV_UNDO){ $wrote=1 } } }; foreach($t in $ts){ try{ Disable-ScheduledTask -InputObject $t -ErrorAction Stop | Out-Null; $ok++ }catch{} }; (''+$found+' '+$ok+' '+$wrote) | Out-File -LiteralPath $env:PT_NV_RES -Encoding ASCII"
set "PT_NV_RES=" & set "PT_NV_UNDO="
if not exist "!_nvres!" (
    echo         [FAIL] NVIDIA telemetry tasks: PowerShell returned no answer - nothing was checked.
    call :Log "FAIL: TASKS nvidia - no worker answer"
    set /a _FAILS+=1
    goto :eof
)
set "_nvf=0" & set "_nvo=0" & set "_nvw=0"
if exist "!_nvres!" for /f "usebackq tokens=1,2,3" %%a in ("!_nvres!") do ( set "_nvf=%%a" & set "_nvo=%%b" & set "_nvw=%%c" )
del "!_nvres!" >nul 2>&1
rem  E: the task list itself could not be read, which is not "none found".
if "!_nvf!"=="E" (
    echo         [FAIL] NVIDIA telemetry tasks: Task Scheduler did not answer - nothing was checked.
    call :Log "FAIL: TASKS nvidia - the task list could not be read"
    set /a _FAILS+=1
    goto :eof
)
if "!_nvf!"=="0" (
    echo   [SKIP] NVIDIA telemetry tasks: none found on this system.
    call :Log "TASKS nvidia: none present"
    goto :eof
)
if "!_nvw!"=="1" echo   [i] NVIDIA tasks undo file: !_nvundo!
if "!_nvw!"=="1" (set "_LOGMSG=NVIDIA tasks backup -> !_nvundo!" & call :LogVar _LOGMSG)
if "!_nvw!"=="2" echo   [i] The NVIDIA telemetry tasks were already disabled - no undo file needed.
rem  Counted: a change with no way back is not an [OK].
if "!_nvw!"=="0" echo   [WARN] No undo file could be written for the NVIDIA tasks. Task Scheduler can
if "!_nvw!"=="0" echo          re-enable them by hand.
if "!_nvw!"=="0" call :CfaHint
if "!_nvw!"=="0" set /a _FAILS+=1
if "!_nvo!"=="0" (
    set "_why=run as Administrator"
    if not "%_ELEV%"=="0" set "_why=Windows or a policy protects them, see the log"
    echo         [FAIL] NVIDIA telemetry tasks: found !_nvf! but disabled none - !_why!.
    call :Log "FAIL: TASKS nvidia found=!_nvf! disabled=0"
    set /a _FAILS+=1
    goto :eof
)
if !_nvo! LSS !_nvf! (
    echo   [WARN] NVIDIA telemetry tasks: disabled !_nvo! of !_nvf! found - the rest refused, see the log.
    call :Log "WARN: TASKS nvidia found=!_nvf! disabled=!_nvo!"
    set /a _FAILS+=1
    goto :eof
)
echo   [OK] NVIDIA telemetry tasks: disabled !_nvo! of !_nvf! found.
call :Log "OK: TASKS nvidia found=!_nvf! disabled=!_nvo!"
goto :eof

:DiagTrackFirewall
rem  Flips Windows' own DiagTrack firewall rule group from Allow to Block: nothing to name or clean.
rem  Covers an update re-enabling the service. Undo in elevated PowerShell with:
rem  Set-NetFirewallRule -Group DiagTrack -Action Allow
set "_fwres=!TEMP!\pt_fw_%RANDOM%.txt"
del "!_fwres!" >nul 2>&1
set "PT_FW_RES=!_fwres!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; $r=@(); try{ $r=@(Get-NetFirewallRule -Group DiagTrack -ErrorAction Stop) }catch{ if($_.CategoryInfo.Category -ne 'ObjectNotFound'){ 'E 0' | Out-File -LiteralPath $env:PT_FW_RES -Encoding ASCII; exit 2 } }; $n=0; foreach($x in $r){ try{ Set-NetFirewallRule -InputObject $x -Enabled True -Action Block -ErrorAction Stop; $n++ }catch{} }; (''+$n+' '+$r.Count) | Out-File -LiteralPath $env:PT_FW_RES -Encoding ASCII"
set "PT_FW_RES="
if not exist "!_fwres!" (
    echo         [FAIL] Telemetry firewall: PowerShell returned no answer - nothing was checked.
    call :Log "FAIL: FW DiagTrack - no worker answer"
    set /a _FAILS+=1
    goto :eof
)
set "_fwn=0" & set "_fwc=0"
if exist "!_fwres!" for /f "usebackq tokens=1,2" %%a in ("!_fwres!") do ( set "_fwn=%%a" & set "_fwc=%%b" )
del "!_fwres!" >nul 2>&1
rem  E: the query itself failed (ObjectNotFound, the only "no such group" answer, is not E).
if "!_fwn!"=="E" (
    echo         [FAIL] Telemetry firewall: Windows Firewall did not answer - nothing was blocked.
    echo                Its service may be stopped or disabled.
    call :Log "FAIL: FW DiagTrack - firewall query failed"
    set /a _FAILS+=1
    goto :eof
)
if "!_fwc!"=="0" (
    echo   [SKIP] Telemetry firewall: this Windows has no DiagTrack rule group - nothing to block.
    call :Log "FW DiagTrack: no rules present"
    goto :eof
)
if "!_fwn!"=="0" (
    set "_why=run as Administrator"
    if not "%_ELEV%"=="0" set "_why=Windows or a policy protects them, see the log"
    echo         [FAIL] Telemetry firewall: found !_fwc! rule^(s^) but changed none - !_why!.
    call :Log "FAIL: FW DiagTrack found=!_fwc! blocked=0"
    set /a _FAILS+=1
    goto :eof
)
echo   [OK] Telemetry firewall: blocked !_fwn! of !_fwc! DiagTrack rule^(s^).
call :Log "OK: FW DiagTrack found=!_fwc! blocked=!_fwn!"
goto :eof
rem =====================================================================================
rem  HELPER: snapshot system-drive free space into _FREE_BYTES / _FREE_HUMAN
rem =====================================================================================
:FreeSpaceSnap
set "_FREE_BYTES="
set "_FREE_HUMAN="
rem  Per-call file name: runs twice per cleanup, and another sincript window may run at once.
set "_freef=!TEMP!\pt_free_%RANDOM%%RANDOM%.txt"
set "PT_FREEF=!_freef!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; $letter=if($env:SystemDrive){$env:SystemDrive.Substring(0,1)}else{'C'}; $d=Get-CimInstance Win32_LogicalDisk -Filter ('DeviceID='''+$letter+':'''); if(-not $d -or $null -eq $d.FreeSpace){exit 1}; $b=[int64]$d.FreeSpace; $t=[int64]$d.Size; $line=('{0}|{1:F1} GB free of {2:F1} GB on {3}:' -f $b,($b/1GB),($t/1GB),$letter); $line | Out-File -LiteralPath $env:PT_FREEF -Encoding ASCII"
set "PT_FREEF="
if not exist "!_freef!" goto :eof
for /f "usebackq tokens=1,* delims=|" %%A in ("!_freef!") do (
    set "_FREE_BYTES=%%A"
    set "_FREE_HUMAN=%%B"
)
del "!_freef!" >nul 2>&1
goto :eof
rem  HELPER: print free-space delta from _FREE_BEFORE / _FREE_AFTER byte strings
rem =====================================================================================
:FreeSpaceReport
rem  PT_FSUSE=1 from the caller: a drop is the action's own (decompressing, reserving), not other activity.
if not defined _FREE_BEFORE goto _fsFail
if not defined _FREE_AFTER goto _fsFail
set "PT_FB=%_FREE_BEFORE%"
set "PT_FA=%_FREE_AFTER%"
set "_freedf=!TEMP!\pt_freed_%RANDOM%%RANDOM%.txt"
set "PT_FREEDF=!_freedf!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; try{ $b=[int64]$env:PT_FB; $a=[int64]$env:PT_FA; $d=$a-$b; if($d -ge 1048576){ $s='  [Disk] Freed about '+[math]::Round($d/1MB,1)+' MB  now '+[math]::Round($a/1GB,1)+' GB free.' } elseif($d -le -1048576){ $w=if($env:PT_FSUSE){' - this action uses space'}else{'  other activity'}; $s='  [Disk] Free space dropped about '+[math]::Round((-$d)/1MB,1)+' MB'+$w+'; now '+[math]::Round($a/1GB,1)+' GB free.' } else { $s='  [Disk] No measurable change  now '+[math]::Round($a/1GB,1)+' GB free.' }; $s | Out-File -LiteralPath $env:PT_FREEDF -Encoding ASCII }catch{ exit 1 }"
set "PT_FB=" & set "PT_FA=" & set "PT_FREEDF=" & set "PT_FSUSE="
if exist "!_freedf!" (
    type "!_freedf!"
    del "!_freedf!" >nul 2>&1
) else (
    echo   [Disk] Could not measure free-space change.
)
goto :eof

:_fsFail
set "PT_FSUSE="
echo   [Disk] Could not measure free space.
goto :eof
rem =====================================================================================
rem  HELPER: [Page file] section of :Status - READ-ONLY
rem =====================================================================================
:PageFileStatus
rem  Shows page-file setting, use, RAM, commit and crash-dump type; ADVISORY only for a documented
rem  problem. Strictly read-only: a test fails if other code names a page-file or dump value.
rem  Sources are locale-free: registry values and WMI numbers.
rem  GetPerformanceInfo needs a slow C# compile, so it runs only when no page file can grow. For a
rem  user who is not an administrator, with a temp path outside the ANSI code page, the compile fails
rem  and the commit advisory is left out: this read-only worker makes no temp folder of its own.
rem  A system-managed page file is never judged small; unreadable or unparsable states not at all.
rem  The worker classifies, this script only prints. Records: a tag, then bar-separated fields,
rem  each non-empty - a dash when unknown - as for /f collapses empty fields. Fields keep only
rem  letters, digits and a few inert characters, so nothing printed reaches cmd as syntax.
echo [Page file]  ^(shown only - sincript never changes the page file or the crash-dump type^)
set "_pgfres=!TEMP!\pt_pgf_%RANDOM%%RANDOM%.txt"
del "!_pgfres!" >nul 2>&1
set "PT_PGF_RES=!_pgfres!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue';$o=New-Object Collections.Generic.List[string];$av=New-Object Collections.Generic.List[string];function Cl($v,$n){$s=(([string]$v) -replace '[^A-Za-z0-9 :.?_\\-]','').Trim();if($s.Length -gt $n){$s=$s.Substring(0,$n).Trim()};if($s -eq ''){$s='-'};$s};function Nm($v){if($null -eq $v){return '-'};try{$d=[double]$v}catch{return '-'};if($d -lt 0 -or $d -gt 99999999){return '-'};[string][int64][math]::Floor($d)};$sd='C';if($env:SystemDrive -match '^([A-Za-z]):'){$sd=$Matches[1].ToUpper()};$rk='HKLM:\SYSTEM\CurrentControlSet\Control\';$cfg='unreadable';$es=@();$mm=$null;try{$mm=Get-ItemProperty -LiteralPath ($rk+'Session Manager\Memory Management') -ErrorAction Stop}catch{$mm=$null};if($mm){$pv=$mm.PSObject.Properties['PagingFiles'];if(-not $pv){$cfg='absent'}else{foreach($e in @($pv.Value)){$t=([string]$e).Trim();if($t -eq ''){continue};$x=[pscustomobject]@{D='-';K='unrec';I=[int64]0;X=[int64]0;R=(Cl $t 40)};$m=[regex]::Match($t,'^([A-Za-z?]):\\[^\\\s]+(?:\s+(\d{1,8})\s+(\d{1,8}))?$');if($m.Success){$x.D=$m.Groups[1].Value.ToUpper();$z=$m.Groups[2].Success;if($z){$i=[int64]$m.Groups[2].Value;$j=[int64]$m.Groups[3].Value};if($x.D -eq '?'){if(-not $z -or ($i -eq 0 -and $j -eq 0)){$x.K='auto'}}elseif($z){if($i -eq 0 -and $j -eq 0){$x.K='sys'}elseif($i -ge 1 -and $j -ge $i){$x.K='custom';$x.I=$i;$x.X=$j}}}elseif($t -match '^([A-Za-z]):'){$x.D=$Matches[1].ToUpper()};$es+=$x};if($es.Count -eq 0){$cfg='none'}elseif($es.Count -eq 1 -and $es[0].K -eq 'auto'){$cfg='auto'}else{$cfg='list'}}};$us=@();$src='unknown';$ud=0;try{$w=@(Get-CimInstance -ClassName Win32_PageFileUsage -ErrorAction Stop);$src='wmi';foreach($u in $w){$n=[string]$u.Name;$d='-';if($n -match '^([A-Za-z]):'){$d=$Matches[1].ToUpper()};$us+=[pscustomobject]@{N=(Cl $n 30);D=$d;A=(Nm $u.AllocatedBaseSize);C=(Nm $u.CurrentUsage);P=(Nm $u.PeakUsage);T=($u.TempPageFile -eq $true)}}}catch{$us=@();if($mm){$ev=$mm.PSObject.Properties['ExistingPageFiles'];if($ev){$src='reg';foreach($e in @($ev.Value)){$t=([string]$e).Trim() -replace '^\\\?\?\\','';if($t -eq ''){continue};$d='-';if($t -match '^([A-Za-z]):'){$d=$Matches[1].ToUpper()};$us+=[pscustomobject]@{N=(Cl $t 30);D=$d;A='-';C='-';P='-';T=$false}}}}};if($src -eq 'wmi' -and $us.Count -eq 0 -and $mm){$ev=$mm.PSObject.Properties['ExistingPageFiles'];if($ev){foreach($e in @($ev.Value)){if(([string]$e).Trim() -ne ''){$ud=1}}};if($ud){$src='unknown'}};$rv='-';$ri='-';$cn='-';$cl='-';$cp='-';try{$os=Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop;if($os.TotalVisibleMemorySize -gt 0){$rv=Nm ($os.TotalVisibleMemorySize/1024)};if($os.TotalVirtualMemorySize -gt 0){$cl=Nm ($os.TotalVirtualMemorySize/1024);if($null -ne $os.FreeVirtualMemory){$cn=Nm (($os.TotalVirtualMemorySize-$os.FreeVirtualMemory)/1024)}}}catch{};try{$s=[double]0;foreach($p in @(Get-CimInstance -ClassName Win32_PhysicalMemory -ErrorAction Stop)){$s+=[double]$p.Capacity};if($s -gt 0){$ri=Nm ($s/1MB)}}catch{};$dt='R';$dr='-';$dd=0;try{$cc=Get-ItemProperty -LiteralPath ($rk+'CrashControl') -ErrorAction Stop;$dt='U';$ig=$false;$iv=$cc.PSObject.Properties['IgnorePagefileSize'];if($iv -and $iv.Value -eq 1){$ig=$true};$cv=$cc.PSObject.Properties['CrashDumpEnabled'];if($cv){$dt='X';if($cv.Value -is [int]){$v=[int64]$cv.Value;$dr=Nm $v;if(@(0,1,2,3,7) -contains $v){$dt=[string]$v};$fp=$cc.PSObject.Properties['FilterPages'];if($v -eq 1 -and $fp -and $fp.Value -is [int] -and $fp.Value -eq 1){$dt='A'}}};$dv=$cc.PSObject.Properties['DedicatedDumpFile'];if($dv -and ([string]$dv.Value).Trim() -ne ''){$dd=1}}catch{$dt='R'};$pn=0;if($cfg -eq 'none' -and $us.Count -gt 0){$pn=1};if($cfg -eq 'list' -and $src -ne 'unknown'){$ok=$true;foreach($x in $es){if($x.K -eq 'unrec' -or $x.K -eq 'auto'){$ok=$false}};foreach($u in $us){if($u.D -eq '-'){$ok=$false}};if($ok){if(((@($es|ForEach-Object{$_.D})|Sort-Object -Unique) -join '') -ne ((@($us|ForEach-Object{$_.D})|Sort-Object -Unique) -join '')){$pn=1};foreach($x in $es){if($x.K -eq 'custom'){foreach($u in $us){if($u.D -eq $x.D -and $u.A -ne '-'){if([int64]$u.A -lt $x.I -or [int64]$u.A -gt $x.X){$pn=1}}}}}}};$wn='now';if($pn -eq 1 -or $src -eq 'unknown'){$wn='next'};$don=@('1','2','3','7','A') -contains $dt;if($cfg -eq 'none'){$av.Add('ADV|none|'+$wn)};$bk=@('none','list') -contains $cfg;$bh=$false;if($cfg -eq 'list'){foreach($x in $es){if($x.D -eq '-' -or $x.D -eq '?'){$bk=$false};if($x.D -eq $sd){$bh=$true}}};if($don -and $dd -eq 0 -and $bk -and -not $bh){$av.Add('ADV|nodump|'+$sd+'|'+$wn)};if($dt -eq '1' -and $dd -eq 0 -and $rv -ne '-' -and $cfg -eq 'list'){$f1=[int64]$rv+1;$f2=[int64]$rv+257;if($f2 -le 99999999){foreach($x in $es){if($x.D -eq $sd -and $x.K -eq 'custom'){if($x.X -lt $f1){$av.Add('ADV|dumpsize|'+$sd+'|'+$f1+'|'+$x.X)}elseif($x.X -lt $f2){$av.Add('ADV|dumpshort|'+$sd+'|'+$f2+'|'+$x.X)};if($x.X -ge $f1 -and $x.I -lt $f1 -and -not $ig){$av.Add('ADV|dumpinit|'+$sd+'|'+$f1+'|'+$x.I)}}}}};$fx=$cfg -eq 'none' -and $src -ne 'unknown';if($cfg -eq 'list' -and $src -eq 'wmi'){$fx=$true;foreach($x in $es){$h=$false;if($x.K -eq 'custom'){foreach($u in $us){if($u.D -eq $x.D -and $u.A -ne '-'){if([int64]$u.A -ge $x.X){$h=$true}}}};if(-not $h){$fx=$false}}};if($fx -and $pn -eq 0){try{if(-not ('PTPf.N' -as [type])){$q=[char]34;if([Text.Encoding]::Default.GetString([Text.Encoding]::Default.GetBytes([IO.Path]::GetTempPath())) -ne [IO.Path]::GetTempPath()){$env:TMP=$env:SystemRoot+'\Temp';$env:TEMP=$env:TMP};Add-Type -TypeDefinition ('using System.Runtime.InteropServices;namespace PTPf{public static class N{[DllImport('+$q+'kernel32.dll'+$q+',EntryPoint='+$q+'K32GetPerformanceInfo'+$q+')]public static extern bool GPI([Out] byte[] b,int cb);}}')};$z=[IntPtr]::Size;$b=New-Object byte[] (@(56,104)[[int]($z -eq 8)]);if([PTPf.N]::GPI($b,$b.Length)){$r={param($i)if($z -eq 8){[double][BitConverter]::ToUInt64($b,8+8*$i)}else{[double][BitConverter]::ToUInt32($b,4+4*$i)}};$g=(& $r 9)/1MB;$cn=Nm ((& $r 0)*$g);$cl=Nm ((& $r 1)*$g);$cp=Nm ((& $r 2)*$g)}}catch{};if($cp -ne '-' -and $cl -ne '-'){if([int64]$cl -gt 0 -and [int64]$cp*10 -ge [int64]$cl*9){$av.Add('ADV|commit|'+$cp+'|'+$cl)}}};if(@($us|Where-Object{$_.T}).Count -gt 0){$av.Add('ADV|temp')};if($mm){$cs=$mm.PSObject.Properties['ClearPageFileAtShutdown'];if($cs -and $cs.Value -is [int] -and $cs.Value -eq 1){$av.Add('ADV|clear')}};if($cfg -eq 'list'){foreach($x in $es){if($x.K -eq 'custom'){$o.Add('SET|custom|'+$x.D+'|'+$x.I+'|'+$x.X)}elseif($x.K -eq 'sys'){$o.Add('SET|sys|'+$x.D)}elseif($x.K -eq 'auto'){$o.Add('SET|auto')}else{$o.Add('SET|unrec|'+$x.R)}}}else{$o.Add('SET|'+$cfg)};if($src -eq 'unknown'){if($ud){$o.Add('USE|disagree')}else{$o.Add('USE|unknown')}}elseif($us.Count -eq 0){$o.Add('USE|none')}else{foreach($u in $us){$o.Add('USE|'+$u.N+'|'+$u.A+'|'+$u.C+'|'+$u.P)}};$o.Add('MEM|'+$rv+'|'+$ri+'|'+$cn+'|'+$cl+'|'+$cp);$o.Add('DMP|'+$dt+'|'+$dd+'|'+$dr);if($pn -eq 1){$o.Add('PND|1')};foreach($a in $av){$o.Add($a)};$o.Add('END|ok');$o|Out-File -LiteralPath $env:PT_PGF_RES -Encoding ASCII"
set "PT_PGF_RES="
call :_pgfShow
del "!_pgfres!" >nul 2>&1
goto :eof

:_pgfShow
rem  Prints nothing unless the worker's END record is present: a partial file gives a wrong verdict.
set "_pgfok="
if exist "!_pgfres!" (findstr /b /l /c:"END|ok" <"!_pgfres!") >nul 2>&1 && set "_pgfok=1"
if not defined _pgfok goto _pgfNone
set "_pgfadv="
for /f "usebackq tokens=1-6 delims=|" %%a in ("!_pgfres!") do (
    set "_pgft=%%a" & set "_pgf1=%%b" & set "_pgf2=%%c" & set "_pgf3=%%d" & set "_pgf4=%%e" & set "_pgf5=%%f"
    call :_pgfRec
)
if not defined _pgfadv goto :eof
echo   [i] sincript does not change the page file size or the crash-dump type. Both are in
echo       SystemPropertiesAdvanced: Performance Settings ^> Advanced ^> Virtual memory, and
echo       Startup and Recovery for the crash-dump type.
goto :eof

:_pgfNone
echo   Could not read the page-file state - PowerShell or WMI did not answer. Nothing was judged.
goto :eof

:_pgfRec
rem  One record: each branch prints fixed text around its fields; an unknown tag prints nothing.
rem  Keep lines within 98 columns for a 30-character name and 8-digit numbers.
if "!_pgft!"=="SET" goto _pgfSet
if "!_pgft!"=="USE" goto _pgfUse
if "!_pgft!"=="MEM" goto _pgfMem
if "!_pgft!"=="DMP" goto _pgfDmp
if "!_pgft!"=="PND" goto _pgfPnd
if "!_pgft!"=="ADV" goto _pgfAdv
goto :eof

:_pgfSet
if "!_pgf1!"=="auto" echo   Setting   : system-managed - Windows picks the drive and the size ^(the default^)
if "!_pgf1!"=="none" echo   Setting   : NO page file
if "!_pgf1!"=="sys" echo   Setting   : !_pgf2!: system-managed size
if "!_pgf1!"=="custom" if "!_pgf3!"=="!_pgf4!" echo   Setting   : !_pgf2!: custom, fixed at !_pgf3! MB
if "!_pgf1!"=="custom" if not "!_pgf3!"=="!_pgf4!" echo   Setting   : !_pgf2!: custom, !_pgf3! MB, can grow to !_pgf4! MB
if "!_pgf1!"=="unrec" echo   Setting   : unrecognised entry "!_pgf2!" - not judged
if "!_pgf1!"=="absent" echo   Setting   : unrecognised - the registry holds no PagingFiles value; not judged
if "!_pgf1!"=="unreadable" echo   Setting   : could not be read from the registry - not judged
goto :eof

:_pgfUse
if "!_pgf1!"=="none" echo   In use    : none right now
if "!_pgf1!"=="unknown" echo   In use    : could not be read - WMI and the registry both failed
if "!_pgf1!"=="disagree" echo   In use    : unknown - WMI lists none, but the registry lists a page file in use
if "!_pgf1!"=="none" goto :eof
if "!_pgf1!"=="unknown" goto :eof
if "!_pgf1!"=="disagree" goto :eof
if "!_pgf2!"=="-" echo   In use    : !_pgf1!  ^(size not available - WMI did not answer^)
if not "!_pgf2!"=="-" echo   In use    : !_pgf1!  !_pgf2! MB, !_pgf3! MB used, peak !_pgf4! MB
goto :eof

:_pgfMem
if "!_pgf1!"=="-" if "!_pgf2!"=="-" echo   RAM       : not available
if "!_pgf1!"=="-" if not "!_pgf2!"=="-" echo   RAM       : !_pgf2! MB installed ^(how much of it Windows can use is not available^)
if not "!_pgf1!"=="-" if "!_pgf2!"=="-" echo   RAM       : !_pgf1! MB usable by Windows
if not "!_pgf1!"=="-" if not "!_pgf2!"=="-" echo   RAM       : !_pgf1! MB usable by Windows, !_pgf2! MB installed
if "!_pgf4!"=="-" echo   Committed : not available
if "!_pgf4!"=="-" goto :eof
if "!_pgf3!"=="-" echo   Committed : the limit is !_pgf4! MB ^(RAM plus page files^); the amount in use is not available
if "!_pgf3!"=="-" goto :eof
if "!_pgf5!"=="-" echo   Committed : !_pgf3! MB of a !_pgf4! MB limit ^(RAM plus page files^)
if not "!_pgf5!"=="-" echo   Committed : !_pgf3! MB of a !_pgf4! MB limit ^(RAM plus page files^), peak !_pgf5! MB
goto :eof

:_pgfDmp
if "!_pgf1!"=="0" echo   Crash dump: off - Windows writes no memory dump after a blue screen
if "!_pgf1!"=="1" echo   Crash dump: complete memory dump ^(CrashDumpEnabled=1^)
if "!_pgf1!"=="2" echo   Crash dump: kernel memory dump ^(CrashDumpEnabled=2^)
if "!_pgf1!"=="3" echo   Crash dump: small memory dump ^(CrashDumpEnabled=3^)
if "!_pgf1!"=="7" echo   Crash dump: automatic memory dump, the Windows default ^(CrashDumpEnabled=7^)
if "!_pgf1!"=="A" echo   Crash dump: active memory dump ^(CrashDumpEnabled=1 with FilterPages=1^)
if "!_pgf1!"=="X" if "!_pgf3!"=="-" echo   Crash dump: CrashDumpEnabled holds an unrecognised value - not judged
if "!_pgf1!"=="X" if not "!_pgf3!"=="-" echo   Crash dump: unrecognised value CrashDumpEnabled=!_pgf3! - not judged
if "!_pgf1!"=="U" echo   Crash dump: CrashDumpEnabled is not set - not judged
if "!_pgf1!"=="R" echo   Crash dump: the CrashControl key could not be read - not judged
if "!_pgf2!"=="1" echo               plus a dedicated dump file ^(DedicatedDumpFile is set^)
goto :eof

:_pgfPnd
echo   [i] The setting differs from the page file^(s^) in use: a change is waiting for a restart,
echo       or Windows could not create a configured file. The figures above are for the files in use.
goto :eof

:_pgfAdv
if "!_pgf1!"=="none" goto _pgfAdvNone
if "!_pgf1!"=="nodump" goto _pgfAdvNoDump
if "!_pgf1!"=="dumpsize" goto _pgfAdvDumpSize
if "!_pgf1!"=="dumpshort" goto _pgfAdvDumpShort
if "!_pgf1!"=="dumpinit" goto _pgfAdvDumpInit
if "!_pgf1!"=="commit" goto _pgfAdvCommit
if "!_pgf1!"=="temp" goto _pgfAdvTemp
if "!_pgf1!"=="clear" goto _pgfAdvClear
goto :eof

:_pgfAdvNone
set "_pgfadv=1"
if "!_pgf2!"=="next" goto _pgfAdvNoneNext
echo   [ADVISORY] No page file: Windows caps committed memory just below your RAM. Programs that
echo              reach the cap can fail, freeze or crash - even while RAM does not look full,
echo              because memory counts as committed before it is used. Windows' default is a
echo              system-managed page file.
goto :eof

:_pgfAdvNoneNext
echo   [ADVISORY] After the next restart there will be NO page file. Windows then caps committed
echo              memory just below your RAM, and programs that reach the cap can fail, freeze
echo              or crash - even while RAM does not look full, because memory counts as
echo              committed before it is used. Windows' default is a system-managed page file.
goto :eof

:_pgfAdvNoDump
set "_pgfadv=1"
if "!_pgf3!"=="next" goto _pgfAdvNoDumpNext
echo   [ADVISORY] Crash dumps are on, but the Windows drive !_pgf2!: has no page file and there is
echo              no dedicated dump file, so after a blue screen no memory dump can be written.
goto :eof

:_pgfAdvNoDumpNext
echo   [ADVISORY] Crash dumps are on, but after the next restart the Windows drive !_pgf2!: will
echo              have no page file, and there is no dedicated dump file - from then on, no memory
echo              dump can be written after a blue screen.
goto :eof

:_pgfAdvDumpSize
set "_pgfadv=1"
echo   [ADVISORY] The page file on !_pgf2!: is set to at most !_pgf4! MB, but a complete memory dump
echo              needs at least !_pgf3! MB there ^(RAM plus 1 MB^), so with this setting it cannot
echo              be written after a blue screen.
goto :eof

:_pgfAdvDumpShort
set "_pgfadv=1"
echo   [ADVISORY] The page file on !_pgf2!: is set to at most !_pgf4! MB. Microsoft sizes it at
echo              !_pgf3! MB for a complete memory dump ^(RAM plus 257 MB: a 1 MB header and up to
echo              256 MB of driver data^), so with this setting the dump may be cut short.
goto :eof

:_pgfAdvDumpInit
set "_pgfadv=1"
echo   [ADVISORY] The page file on !_pgf2!: starts at !_pgf4! MB, below the !_pgf3! MB a complete
echo              memory dump needs ^(RAM plus 1 MB^). Microsoft documents ^(for Windows Vista and
echo              Server 2008^) that no dump is written then. Set its initial size to !_pgf3! MB or
echo              more, or IgnorePagefileSize=1 under CrashControl.
goto :eof

:_pgfAdvCommit
set "_pgfadv=1"
echo   [ADVISORY] Since the last restart, committed memory peaked at !_pgf2! MB - 90%% or more of
echo              its !_pgf3! MB limit - and that limit cannot grow: no page file, or fixed ones at
echo              their maximum. Committed memory is reserved, not RAM in use, so it can hit the
echo              limit with RAM half free; then programs fail to get memory and Windows warns of
echo              low virtual memory. A system-managed page file would grow at this 90%% mark.
goto :eof

:_pgfAdvTemp
set "_pgfadv=1"
echo   [ADVISORY] Windows is running on a TEMPORARY page file, which it creates usually because
echo              there is no permanent one. Check the setting above.
goto :eof

:_pgfAdvClear
echo   [ADVISORY] Windows wipes the page file at every shutdown ^(ClearPageFileAtShutdown=1^),
echo              which Microsoft documents as making shutdown slower, more so with a large page
echo              file. It is a security setting someone may have chosen. Performance tweaks
echo              offers to turn it off; it is also in secpol.msc ^> Local Policies ^> Security
echo              Options ^> Shutdown: Clear virtual memory pagefile.
goto :eof
rem  HELPER: prove a cleanup root before anything is deleted under it
rem =====================================================================================
:CleanRoot
rem  Arg 1 = env variable NAME, read late. Sets _cleanNAME=1 only if its value is defined, an
rem  existing folder, not a drive root and its own full path; otherwise prints why, and gated
rem  deletes are skipped.
set "_crv=!%~1!"
if not defined _crv (
    echo   [SKIP] %~1 is not set in this environment - nothing under it was touched.
    call :Log "SKIP cleanup root %~1: undefined or empty"
    goto :eof
)
if not exist "!_crv!\" (
    echo   [SKIP] %~1 does not point at a folder that exists ^(!_crv!^) - nothing under it
    echo          was touched.
    set "_LOGMSG=SKIP cleanup root %~1: not a directory: !_crv!" & call :LogVar _LOGMSG
    goto :eof
)
if "!_crv:~3!"=="" (
    echo   [SKIP] %~1 is a drive root ^(!_crv!^) - refusing to delete from the root of a
    echo          drive. Nothing under it was touched.
    set "_LOGMSG=SKIP cleanup root %~1: drive root: !_crv!" & call :LogVar _LOGMSG
    goto :eof
)
rem  A . or .. climbs above the folder it names - C:\Windows\.. is C:\ - and the tests above read
rem  only the text: the value must be its own full path as cmd reads it, compared without case.
rem  cmd keeps a short 8.3 name as it is, so the usual short TEMP passes. It starts refused, so a
rem  value the for does not pass once (a wildcard) stays refused.
set "_crdot=1"
for %%A in ("!_crv!") do if /i "%%~fA"=="%%~A" set "_crdot="
if defined _crdot (
    echo   [SKIP] %~1 is not a plain full path ^(!_crv!^) - a . or .. in it can lead above
    echo          the folder it names, up to the drive root. Nothing under it was touched.
    set "_LOGMSG=SKIP cleanup root %~1: not a plain full path: !_crv!" & call :LogVar _LOGMSG
    goto :eof
)
set "_clean%~1=1"
goto :eof

:RunVar
rem  Arg 1 = NAME of a variable holding one command, no pipes or redirects. Like :Run, for paths
rem  under the user profile: call would re-parse them. Two setlocals: the shared exit ends both.
setlocal EnableDelayedExpansion
setlocal EnableDelayedExpansion
set "_cmd=!%~1!"
set "_runlate=1"
goto _runBody

:Run
rem %1 = full command line (echoed, logged, run via cmd /s /c)
rem Read with delayed expansion off, then only late, to keep special chars. Profile paths: :RunVar.
rem Returns only _runrc, the exit code, and _FAILS across the endlocal.
setlocal DisableDelayedExpansion
set "_cmd=%~1"
setlocal EnableDelayedExpansion
rem  Collapse the doubled quotes callers use, or cmd /s /c splits the path at its first space.
set "_cmd=!_cmd:""="!"
set "_runlate="

:_runBody
rem  Log a quote-stripped copy, by name via :LogVar: a call argument would lose a percent sign.
set "_cmdlog=!_cmd:"=!"
echo   ^> !_cmd!
set "_runlog=EXEC: !_cmdlog!"
call :LogVar _runlog
if defined _runlate goto _runLate
rem  The child reads nul: a tool that asks a question (net stop, about a dependent service) would
rem  otherwise wait on a prompt the >nul hides, and take the next key typed as its answer.
cmd /s /c "!_cmd!" <nul >nul 2>&1
goto _runRc

:_runLate
cmd /d /v:on /s /c "^!_cmd^!" <nul >nul 2>&1

:_runRc
rem  Compare the saved code with 0: if errorlevel 1 misses negative HRESULT exit codes.
set "_runrc=%errorlevel%"
if not "%_runrc%"=="0" (
    set "_runlog=FAIL: !_cmdlog!"
    call :LogVar _runlog
    rem  Tally only tracked actions run unelevated; elevated nonzero exits are usually benign.
    if defined _RUNTRACK if "%_ELEV%"=="0" set /a _FAILS+=1
) else ( set "_runlog=OK: !_cmdlog!" & call :LogVar _runlog )
endlocal & endlocal & set "_runrc=%_runrc%" & set "_FAILS=%_FAILS%"
goto :eof

:RunMust
rem  Arg 1 = a fixed command whose failure means the action failed (never user text: call parses it
rem  again). Shown and counted elevated too; :Run itself counts only tracked unelevated failures,
rem  since most elevated nonzero exits are benign.
call :Run %1
if "!_runrc!"=="0" goto :eof
echo         [FAIL] %~1 - exit !_runrc!
if defined _RUNTRACK if "%_ELEV%"=="0" goto :eof
set /a _FAILS+=1
goto :eof

:RunLive
rem  Arg 1 = full command line. Like :Run, but output streams to the console, for DISM or SFC.
setlocal DisableDelayedExpansion
set "_cmd=%~1"
setlocal EnableDelayedExpansion
rem  Collapse the doubled quotes callers use, or cmd /s /c splits the path at its first space.
set "_cmd=!_cmd:""="!"
set "_cmdlog=!_cmd:"=!"
echo   ^> !_cmd!
set "_runlog=EXEC: !_cmdlog!"
call :LogVar _runlog
cmd /s /c "!_cmd!"
rem  Compare the saved code with 0: if errorlevel 1 misses negative HRESULT exit codes.
set "_runrc=%errorlevel%"
if not "%_runrc%"=="0" (
    set "_runlog=FAIL: !_cmdlog!"
    call :LogVar _runlog
    if defined _RUNTRACK if "%_ELEV%"=="0" set /a _FAILS+=1
) else ( set "_runlog=OK: !_cmdlog!" & call :LogVar _runlog )
endlocal & endlocal & set "_runrc=%_runrc%" & set "_FAILS=%_FAILS%"
goto :eof

:Summary
rem Arg 1 = success phrase: [OK] if _FAILS is 0, else [WARN] with the count or _SUMCAUSE.
rem Keep it goto-only, no if/else block: a closing paren in the phrase would end it early.
if not defined _FAILS set "_FAILS=0"
if not defined _ELEV set "_ELEV=1"
rem  Echo the phrase late from a variable, so an ampersand in it stays text.
set "_sumtext=%~1"
if not "%_FAILS%"=="0" goto _sum_warn
echo [OK] !_sumtext!
goto _sum_done

:_sum_warn
if defined _SUMCAUSE goto _sum_cause
echo [WARN] !_sumtext! -- %_FAILS% change(s) could NOT be applied. See the [FAIL] / [WARN] line(s) above.
if defined _SUMNOTE echo        !_SUMNOTE!
if "%_ELEV%"=="0" goto _sum_notelev
if not defined _SUMNOTE echo        This window is elevated: a failed registry write there means the key is
if not defined _SUMNOTE echo        protected or held by Windows. See the log.
goto _sum_done

:_sum_cause
echo [WARN] !_sumtext!
echo        !_SUMCAUSE!
goto _sum_done

:_sum_notelev
echo        This window is NOT elevated - close it and use Run as administrator, then retry.

:_sum_done
rem  Tracking, cause and note are per action: clear them so a later action cannot inherit them.
set "_RUNTRACK="
set "_SUMCAUSE="
set "_SUMNOTE="
goto :eof

:VmDetect
rem  VM = the platform that matched (QEMU, VMware, VirtualBox, Hyper-V, ...), "no" when none did,
rem  "unknown" when the key could not be read. The strings are the firmware's own; a physical PC's
rem  never carry these words. The dump stays in a file: findstr /C: tests each word literally and
rem  the values never pass through a for /f, so an odd character in them is harmless. Xen is
rem  matched by its product name "HVM domU", not by the three letters, which a real model name
rem  could contain.
set "VM=unknown"
set "_vmf=!TEMP!\pt_vm_%RANDOM%%RANDOM%.txt"
reg query "HKLM\HARDWARE\DESCRIPTION\System\BIOS" >"!_vmf!" 2>nul
if not exist "!_vmf!" exit /b
for %%z in ("!_vmf!") do if %%~zz EQU 0 (del "!_vmf!" >nul 2>&1 & exit /b)
set "VM=no"
for %%w in (QEMU KVM VMware VirtualBox innotek "Virtual Machine" "HVM domU" Parallels Bochs bhyve Nutanix OpenStack "Google Compute" "Amazon EC2" "Apple Virtualization") do if "!VM!"=="no" (findstr /I /C:%%w <"!_vmf!") >nul 2>&1 && set "VM=%%~w"
if "!VM!"=="Virtual Machine" set "VM=Hyper-V"
if "!VM!"=="HVM domU" set "VM=Xen"
if "!VM!"=="innotek" set "VM=VirtualBox"
del "!_vmf!" >nul 2>&1
exit /b

:LaptopAdvisory
rem  Warning-only laptop and undervolt advisory: never blocks or changes a default or preset.
rem  %1 = timer for the timer-resolution screen, bcd for the BCD timer tweaks; otherwise the undervolt
rem  text is the power plan's.
call :DetectUndervolt
if /i not "%MACHINE%"=="laptop" goto _lapUv
echo   [ADVISORY] This machine looks like a laptop - this action typically costs battery
echo              life / heat there for little gain. It stays your call.

:_lapUv
if not defined UVTOOL goto :eof
if /i "%~1"=="timer" goto _lapUvTimer
if /i "%~1"=="bcd" goto _lapUvBcd
echo   [ADVISORY] !UVTOOL! is installed, so this machine may be UNDERVOLTED. Sustained
echo              maximum clocks are where an otherwise-stable undervolt fails, and it shows up
echo              as an uncorrectable machine check ^(bugcheck 0x124^), not as a software crash.
echo              If you are undervolted, prefer High Performance or Balanced over Ultimate.
goto :eof

:_lapUvTimer
echo   [ADVISORY] !UVTOOL! is installed, so this machine may be UNDERVOLTED.
echo              A raised timer resolution wakes the CPU far more often ^(2000 times a second
echo              at 0.5 ms^) and can keep it out of power-saving states - not how it idled when
echo              the undervolt was tested. If crashes or WHEA hardware errors follow, remove the
echo              timer resolution first ^(option 7^) and retest; System tools ^> 3 lists WHEA errors.
goto :eof

:_lapUvBcd
echo   [ADVISORY] !UVTOOL! is installed, so this machine may be UNDERVOLTED.
echo              These boot options change how the system timer ticks, which can change how the
echo              CPU idles - not how it ran when the undervolt was tested. If crashes or WHEA
echo              hardware errors follow, undo them first ^(option 4^) and retest.
goto :eof

:DesktopAdvisory
if /i not "%MACHINE%"=="desktop" goto :eof
echo   [ADVISORY] This machine looks like a desktop - this option mainly helps some laptops
echo              and can hurt desktop performance.
goto :eof

:RestartNote
rem  With Fast Startup on, Shut down hibernates the kernel, so a change that needs a reboot loads
rem  only on Restart (Microsoft: Fast Startup does not apply to Restart). Silent when Fast Startup
rem  is off, or cannot run because hibernation is off. Unreadable values count as on.
set "_fsv=" & set "_fsp=" & set "_fsh="
for /f "tokens=1,3" %%a in ('reg query "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power" /v HiberbootEnabled 2^>nul') do if /i "%%a"=="HiberbootEnabled" set "_fsv=%%b"
for /f "tokens=1,3" %%a in ('reg query "HKLM\SOFTWARE\Policies\Microsoft\Windows\System" /v HiberbootEnabled 2^>nul') do if /i "%%a"=="HiberbootEnabled" set "_fsp=%%b"
for /f "tokens=1,3" %%a in ('reg query "HKLM\SYSTEM\CurrentControlSet\Control\Power" /v HibernateEnabled 2^>nul') do if /i "%%a"=="HibernateEnabled" set "_fsh=%%b"
if /i "!_fsh!"=="0x0" goto :eof
if /i not "!_fsp!"=="0x1" if /i "!_fsv!"=="0x0" goto :eof
echo      Use Restart, not Shut down: with Fast Startup on, Shut down and power on do not
echo      reload Windows, so the change waits for a real restart.
goto :eof

:ApplyDns
rem %1 = friendly name ; uses %DNSSRV% as the PowerShell address list.
echo Setting %~1 DNS on every physical adapter...
call :Log "DNS -> %~1 : %DNSSRV%"
set "_dnsres=!TEMP!\pt_dnsres_%RANDOM%.txt"
del "!_dnsres!" >nul 2>&1
set "PT_DNSRES=!_dnsres!"
start "" /min /wait powershell -NoProfile -Command "$ok=0;$fail=0;try{ $ad=@(Get-NetAdapter -Physical -ErrorAction Stop) }catch{ 'E 0' | Out-File -LiteralPath $env:PT_DNSRES -Encoding ASCII; exit 2 }; $ad | ForEach-Object { try { Set-DnsClientServerAddress -InterfaceIndex $_.ifIndex -ServerAddresses @(%DNSSRV%) -ErrorAction Stop; $ok++ } catch { $fail++ } }; ('' + $ok + ' ' + $fail) | Out-File -LiteralPath $env:PT_DNSRES -Encoding ASCII; if($ok -gt 0){exit 0}else{exit 1}"
set "_dnsrc=%errorlevel%"
set "PT_DNSRES="
ipconfig /flushdns >nul 2>&1
call :DnsResult "%_dnsrc%" "%~1 DNS applied"
if "%_dnsrc%"=="0" echo      Verify under Backups ^& status ^> Show current status.
goto :eof

:DnsResult
rem %1 = PS child exit code (0 = at least one adapter changed) ; %2 = success phrase.
rem  Reads the "ok fail" counts the child left in %_dnsres% and prints an honest line.
set "_phrase=%~2"
set "_okN=0" & set "_failN=0"
if exist "!_dnsres!" for /f "usebackq tokens=1,2" %%a in ("!_dnsres!") do ( set "_okN=%%a" & set "_failN=%%b" )
del "!_dnsres!" >nul 2>&1
rem  E: the adapter list itself could not be read - not a missing adapter, not an elevation issue.
if "!_okN!"=="E" (
    echo [ERROR] !_phrase!: the network adapters could not be listed - Windows Management
    echo         Instrumentation ^(WMI^) did not answer, so nothing was changed.
    call :Log "FAIL: DNS - !_phrase! - the adapters could not be listed"
    set /a _FAILS+=1
    goto :eof
)
if "%~1"=="0" (
    echo [OK] !_phrase! on !_okN! adapter^(s^), !_failN! failed.
    call :Log "OK: DNS - !_phrase! ok=!_okN! fail=!_failN!"
) else (
    echo [ERROR] !_phrase!: it failed on every physical adapter. Make sure this window is
    echo         elevated and that this PC has a physical network adapter, then try again.
    call :Log "FAIL: DNS - !_phrase! changed no adapters (fail=!_failN!)"
    rem  Count it, so :Summary and the exit code do not report success.
    set /a _FAILS+=1
)
goto :eof

:ShowReg
rem %1 = key ; %2 = value name ; prints "value = data" or "(not set)"
set "_found="
set "_srd="
for /f "tokens=2,*" %%a in ('reg query "%~1" /v "%~2" 2^>nul ^| findstr /I /C:"%~2"') do (set "_srd=%%b" & set "_found=1")
if not defined _found echo   %~2 = (not set)
if defined _found echo   %~2 = !_srd!
goto :eof

:SafeRegAdd
rem %1=Key %2=Value %3=Type %4=Data %5=Description.
rem Backs up only the single value being changed, not the whole key, to keep backups small.
setlocal EnableDelayedExpansion
set "_key=%~1"
set "_val=%~2"
set "_type=%~3"
set "_data=%~4"
set "_desc=%~5"
echo   [REG] !_desc!
set "_ln="
for /f "delims=" %%L in ('reg query "!_key!" /v "!_val!" 2^>nul ^| findstr /I /C:"REG_"') do set "_ln=%%L"
rem  Skip backup and write if the value already equals the target, so the original undo survives.
if not defined _ln goto _sraDoWrite
if /i "!_type!"=="REG_DWORD" goto _sraIdemDword
if /i "!_type!"=="REG_SZ" goto _sraIdemSz
if /i "!_type!"=="REG_MULTI_SZ" goto _sraIdemMulti
goto _sraDoWrite

:_sraIdemDword
rem  Require type REG_DWORD before comparing numbers. set /a saturates values above 2147483647,
rem  so when both sides saturate compare the raw text; write large values as 0x hex at call sites.
set "_td=REG_!_ln:*REG_=!"
for /f "tokens=1,*" %%a in ("!_td!") do ( set "_rt=%%a" & set "_rd=%%b" )
if /i not "!_rt!"=="REG_DWORD" goto _sraDoWrite
for %%a in (!_ln!) do set "_curtok=%%a"
set /a _curdec=_curtok 2>nul
set /a _tgtdec=_data 2>nul
if "!_curdec!"=="2147483647" if "!_tgtdec!"=="2147483647" (
    if /i not "!_curtok!"=="!_data!" goto _sraDoWrite
    echo   [SKIP] !_desc! - already set.
    endlocal & goto :eof
)
if not "!_curdec!"=="!_tgtdec!" goto _sraDoWrite
echo   [SKIP] !_desc! - already set.
endlocal & goto :eof

:_sraIdemSz
set "_td=REG_!_ln:*REG_=!"
set "_rd="
for /f "tokens=1,*" %%a in ("!_td!") do ( set "_rt=%%a" & set "_rd=%%b" )
if /i not "!_rt!"=="REG_SZ" goto _sraDoWrite
if not defined _rd set "_rd="
if not "!_rd!"=="!_data!" goto _sraDoWrite
echo   [SKIP] !_desc! - already set.
endlocal & goto :eof

:_sraIdemMulti
rem  reg query shows the strings joined by \0, the notation the call site passes in /d too.
set "_td=REG_!_ln:*REG_=!"
set "_rd="
for /f "tokens=1,*" %%a in ("!_td!") do ( set "_rt=%%a" & set "_rd=%%b" )
if /i not "!_rt!"=="REG_MULTI_SZ" goto _sraDoWrite
if not defined _rd set "_rd="
if not "!_rd!"=="!_data!" goto _sraDoWrite
echo   [SKIP] !_desc! - already set.
endlocal & goto :eof

:_sraDoWrite
if defined PRESET_MODE goto _sraJson
rem  ----- manual mode: back up ONLY this single value to its own .reg file -----
set "_safe=!_key:\=_!"
set "_safe=!_safe::=!"
set "_safe=!_safe: =_!"
set "_safe=!_safe:/=_!"
call :_BakPrep
if errorlevel 2 (
    echo         [FAIL] "!_desc!" was NOT applied - its key or value name has letters outside ASCII,
    echo                which a .reg backup cannot record: the undo would name another key.
    call :Log "  FAIL backup !_key! !_val! - name outside ASCII, write aborted"
    endlocal & set /a _FAILS+=1 & exit /b 1
)
rem  expand the hive short name to the full name a .reg file requires
set "_rk=!_key!"
set "_rk=!_rk:HKLM\=HKEY_LOCAL_MACHINE\!"
set "_rk=!_rk:HKCU\=HKEY_CURRENT_USER\!"
set "_rk=!_rk:HKCR\=HKEY_CLASSES_ROOT\!"
set "_rk=!_rk:HKU\=HKEY_USERS\!"
set "_rk=!_rk:HKCC\=HKEY_CURRENT_CONFIG\!"
call :_BakWrite 2>nul
rem  Header plus the value's line is at least four lines; anything less is not an undo. A prior
rem  value the file cannot hold is in it as a comment, which this count takes for a value line:
rem  :BackupValueLine names it in _bkNo, and :_sraApply says before the write that it is only noted.
set "_bkn=0"
rem  The child reads _bkp itself; given the path, it would expand a variable reference in it.
if exist "!_bkp!" for /f %%c in ('find /c /v "" ^< "%%_bkp%%"') do set "_bkn=%%c"
if !_bkn! LSS 4 del "!_bkp!" >nul 2>&1
rem  No complete backup on disk: refuse the live write.
if not exist "!_bkp!" (
    echo         [FAIL] "!_desc!" was NOT applied - could not write a per-value backup ^(AV / Controlled Folder Access / disk full^).
    call :Log "  FAIL backup !_key! !_val! - write aborted"
    endlocal & set /a _FAILS+=1 & exit /b 1
)
goto _sraApply

:_sraJson
rem  ----- preset mode: append this value's prior state to the JSON backup -----
if not exist "!PRESET_JSON_TMP!" (
    echo         [FAIL] "!_desc!" was NOT applied - preset JSON backup is missing or unwritable.
    call :Log "  FAIL preset backup !_key! !_val! - write aborted"
    endlocal & set /a _FAILS+=1 & exit /b 1
)
call :BackupValueJson
if errorlevel 2 (
    echo         [FAIL] "!_desc!" was NOT applied - its key or value name has letters outside ASCII,
    echo                which the preset JSON backup cannot record: the undo would name another key.
    call :Log "  FAIL preset backup !_key! !_val! - name outside ASCII, write aborted"
    endlocal & set /a _FAILS+=1 & exit /b 1
)
if errorlevel 1 (
    echo         [FAIL] "!_desc!" was NOT applied - its line in the preset JSON backup could not be written.
    call :Log "  FAIL preset backup !_key! !_val! - JSON line not written"
    endlocal & set /a _FAILS+=1 & exit /b 1
)

:_sraApply
rem  _bkNo: the backup just written holds the old value as a note only. Said here, before the write.
if defined _bkNo (
    echo         [WARN] "!_desc!": the old value ^(!_bkNo!^) is only noted in the backup, which cannot
    echo                put it back - only a full registry backup or restore point made before now can.
    call :Log "  WARN backup !_key! !_val! - old value !_bkNo!, only noted, not restorable"
)
call :Log "REGADD !_key! !_val!=!_data! (!_desc!)"
set "_rc=0"
reg add "!_key!" /v "!_val!" /t !_type! /d "!_data!" /f >nul 2>&1
if errorlevel 1 set "_rc=1"
if "!_rc!"=="1" echo         [FAIL] "!_desc!" was NOT applied - run as Administrator, or the key is protected.
if "!_rc!"=="1" ( call :Log "  FAIL regadd !_key! !_val!" ) else ( call :Log "  OK regadd !_key! !_val!" )
endlocal & set /a _FAILS+=%_rc% & exit /b %_rc%

:SafeRegDelete
rem %1=Key %2=Value %3=Description. Backs up the single value (same as SafeRegAdd), then deletes it.
rem A value that is already absent prints [SKIP] and sets _SRD_ABSENT for the caller.
set "_SRD_ABSENT="
setlocal EnableDelayedExpansion
set "_key=%~1"
set "_val=%~2"
set "_desc=%~3"
echo   [REG] !_desc!
set "_ln="
for /f "delims=" %%L in ('reg query "!_key!" /v "!_val!" 2^>nul ^| findstr /I /C:"REG_"') do set "_ln=%%L"
if not defined _ln (
    echo   [SKIP] !_desc! - the value is not set, nothing to remove.
    call :Log "REGDEL !_key! !_val! (already absent)"
    endlocal & set "_SRD_ABSENT=1" & goto :eof
)
if defined PRESET_MODE goto _srdJson
set "_safe=!_key:\=_!"
set "_safe=!_safe::=!"
set "_safe=!_safe: =_!"
set "_safe=!_safe:/=_!"
call :_BakPrep
if errorlevel 2 (
    echo         [FAIL] "!_desc!" was NOT applied - its key or value name has letters outside ASCII,
    echo                which a .reg backup cannot record: the undo would name another key.
    call :Log "  FAIL backup !_key! !_val! - name outside ASCII, write aborted"
    endlocal & set /a _FAILS+=1 & exit /b 1
)
set "_rk=!_key!"
set "_rk=!_rk:HKLM\=HKEY_LOCAL_MACHINE\!"
set "_rk=!_rk:HKCU\=HKEY_CURRENT_USER\!"
set "_rk=!_rk:HKCR\=HKEY_CLASSES_ROOT\!"
set "_rk=!_rk:HKU\=HKEY_USERS\!"
set "_rk=!_rk:HKCC\=HKEY_CURRENT_CONFIG\!"
call :_BakWrite 2>nul
rem  Header plus the value's line is at least four lines; anything less is not an undo.
set "_bkn=0"
rem  The child reads _bkp itself, as in :SafeRegAdd.
if exist "!_bkp!" for /f %%c in ('find /c /v "" ^< "%%_bkp%%"') do set "_bkn=%%c"
if !_bkn! LSS 4 del "!_bkp!" >nul 2>&1
if not exist "!_bkp!" (
    echo         [FAIL] "!_desc!" was NOT applied - could not write a per-value backup ^(AV / Controlled Folder Access / disk full^).
    call :Log "  FAIL backup !_key! !_val! - write aborted"
    endlocal & set /a _FAILS+=1 & exit /b 1
)
goto _srdApply

:_srdJson
if not exist "!PRESET_JSON_TMP!" (
    echo         [FAIL] "!_desc!" was NOT applied - preset JSON backup is missing or unwritable.
    call :Log "  FAIL preset backup !_key! !_val! - write aborted"
    endlocal & set /a _FAILS+=1 & exit /b 1
)
call :BackupValueJson
if errorlevel 2 (
    echo         [FAIL] "!_desc!" was NOT removed - its key or value name has letters outside ASCII,
    echo                which the preset JSON backup cannot record: the undo would name another key.
    call :Log "  FAIL preset backup !_key! !_val! - name outside ASCII, write aborted"
    endlocal & set /a _FAILS+=1 & exit /b 1
)
if errorlevel 1 (
    echo         [FAIL] "!_desc!" was NOT removed - its line in the preset JSON backup could not be written.
    call :Log "  FAIL preset backup !_key! !_val! - JSON line not written"
    endlocal & set /a _FAILS+=1 & exit /b 1
)

:_srdApply
rem  _bkNo, as in :_sraApply: the removed value is only noted in the backup, said before it goes.
if defined _bkNo (
    echo         [WARN] "!_desc!": the old value ^(!_bkNo!^) is only noted in the backup, which cannot
    echo                put it back - only a full registry backup or restore point made before now can.
    call :Log "  WARN backup !_key! !_val! - old value !_bkNo!, only noted, not restorable"
)
call :Log "REGDEL !_key! !_val! (!_desc!)"
set "_rc=0"
reg delete "!_key!" /v "!_val!" /f >nul 2>&1
if errorlevel 1 set "_rc=1"
if "!_rc!"=="1" echo         [FAIL] "!_desc!" was NOT applied - run as Administrator, or the key is protected.
if "!_rc!"=="1" ( call :Log "  FAIL regdel !_key! !_val!" ) else ( call :Log "  OK regdel !_key! !_val!" )
endlocal & set /a _FAILS+=%_rc% & exit /b %_rc%

:_BakPrep
rem  In the caller's setlocal (_key, _val, _safe). A .reg file is read as ANSI, so a key path or value
rem  name outside ASCII would restore into another key: exit 2. Else sets _bkp to a name not taken
rem  yet - two windows started in the same second draw the same %RANDOM% values.
set "_naData=" & set "_rd=!_key!!_val!"
call :NonAsciiCheck
set "_rd="
if defined _naData exit /b 2
set "_fnT=!BACKUP_DIR!\!_safe!_?.reg" & call :FreshName _bkp
exit /b 0

:FreshName
rem  %1 = the variable to set; _fnT = the path with ? where the number goes (no path holds a ?);
rem  _fnU = a suffix whose file must be free too (the preset .json's .tmp). Draws until no file or
rem  folder has the name: windows started in the same second draw the same %RANDOM% values, and a
rem  backup must never replace another one.
set "_fnR=!RANDOM!!RANDOM!"
for %%R in (!_fnR!) do set "_fnX=!_fnT:?=%%R!"
if exist "!_fnX!" goto FreshName
if defined _fnU if exist "!_fnX!!_fnU!" goto FreshName
set "%~1=!_fnX!"
set "_fnT=" & set "_fnU=" & set "_fnR=" & set "_fnX="
goto :eof

:_BakWrite
rem  The .reg header and the value's prior state, into !_bkp!; runs in the caller's setlocal.
rem  Called with 2>nul: an unwritable folder fails once, at the caller's check, not as raw errors.
> "!_bkp!" echo Windows Registry Editor Version 5.00
>>"!_bkp!" echo.
>>"!_bkp!" echo [!_rk!]
call :BackupValueLine
goto :eof

:BackupValueLine
rem  appends the prior state of ONE value to !_bkp! (runs inside SafeRegAdd's setlocal scope). A
rem  prior value this file cannot hold goes in as a comment and is named in _bkNo for the caller.
set "_bkNo="
if not defined _ln (
    >>"!_bkp!" echo "!_val!"=-
    goto :eof
)
set "_td=REG_!_ln:*REG_=!"
set "_rd="
for /f "tokens=1,*" %%a in ("!_td!") do ( set "_rt=%%a" & set "_rd=%%b" )
if /i "!_rt!"=="REG_MULTI_SZ" goto _bvlMulti
rem  Non-ASCII data would restore as mojibake from an ANSI .reg; flag it and decline below.
set "_naData="
if defined _rd call :NonAsciiCheck
if /i "!_rt!"=="REG_DWORD" (
    set "_hx=0000000!_rd:~2!"
    >>"!_bkp!" echo "!_val!"=dword:!_hx:~-8!
    goto :eof
)
if /i "!_rt!"=="REG_SZ" (
    if defined _naData (
        set "_bkNo=REG_SZ text outside ASCII"
        >>"!_bkp!" echo ; original value was REG_SZ with non-ASCII data - not auto-restorable from this file - use the full registry backup or a restore point
        goto :eof
    )
    rem  Guard on defined _rd: substitution on an undefined var returns the pattern itself.
    set "_sd="
    if defined _rd set "_sd=!_rd:\=\\!"
    if defined _rd set "_sd=!_sd:"=\"!"
    >>"!_bkp!" echo "!_val!"="!_sd!"
    goto :eof
)
set "_bkNo=!_rt!"
>>"!_bkp!" echo ; original value was !_rt! = !_rd!
>>"!_bkp!" echo ; not auto-restorable from this file - use the full registry backup or a restore point
goto :eof

:_bvlMulti
rem  hex(7), as regedit exports it: the strings in UTF-16LE, each ended by 00,00, then one more pair
rem  (the canonical shape, which reg add writes too), 25 bytes a line. Read from the registry itself,
rem  since reg query's text cannot show an empty string. A worker that writes nothing leaves the file
rem  under four lines, which the caller refuses.
set "PT_BK_KEY=!_key!" & set "PT_BK_VAL=!_val!" & set "PT_BK_FILE=!_bkp!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $k=$env:PT_BK_KEY; foreach($p in @(@('HKLM\','HKEY_LOCAL_MACHINE\'),@('HKCU\','HKEY_CURRENT_USER\'),@('HKU\','HKEY_USERS\'),@('HKCR\','HKEY_CLASSES_ROOT\'),@('HKCC\','HKEY_CURRENT_CONFIG\'))){ if($k.StartsWith($p[0])){ $k=$p[1]+$k.Substring($p[0].Length) } }; $n=$env:PT_BK_VAL; $v=@((Get-ItemProperty -LiteralPath ('Registry::'+$k) -Name $n).$n); $b=New-Object System.Collections.Generic.List[byte]; foreach($s in $v){ $b.AddRange([Text.Encoding]::Unicode.GetBytes([string]$s)); $b.Add(0); $b.Add(0) }; $b.Add(0); $b.Add(0); $h=@($b | ForEach-Object { $_.ToString('x2') }); $l=New-Object System.Collections.Generic.List[string]; for($i=0; $i -lt $h.Count; $i+=25){ $l.Add(($h[$i..([Math]::Min($i+24,$h.Count-1))]) -join ',') }; Add-Content -LiteralPath $env:PT_BK_FILE -Value ([char]34+$n+[char]34+'=hex(7):'+($l -join (','+[char]92+[char]13+[char]10+'  '))) -Encoding ASCII"
set "PT_BK_KEY=" & set "PT_BK_VAL=" & set "PT_BK_FILE="
goto :eof

:RpState
rem  _rpst = on, off or unknown: is System Protection on for the system drive? Enable-ComputerRestore
rem  runs before a restore point and that setting stays, so callers say it before the question.
rem  The protected-volume list is not documented: it is the value System Properties keeps under
rem  SPP\Clients, so a failed read is "unknown", never "off".
set "_rpst=unknown"
set "_rpsf=!TEMP!\pt_rpst_%RANDOM%%RANDOM%.txt"
set "PT_RPST=!_rpsf!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $s='unknown'; try{ $v=(Get-CimInstance -ClassName Win32_Volume -Filter ('DriveLetter='+[char]39+$env:SystemDrive+[char]39)).DeviceID; $k=Get-Item -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SPP\Clients'; $l=@($k.GetValue('{09F7EDC5-294E-4180-AF6A-FB0E6A0E9513}')); if($v){ $s='off'; foreach($e in $l){ if([string]$e -like ($v+'*')){ $s='on' } } } }catch{}; $s | Out-File -LiteralPath $env:PT_RPST -Encoding ASCII"
set "PT_RPST="
if exist "!_rpsf!" set /p "_rpst=" <"!_rpsf!"
del "!_rpsf!" >nul 2>&1
goto :eof

:RpNote
rem  Says, before a restore-point question, when a restore point would turn System Protection on.
call :RpState
if /i "!_rpst!"=="off" echo   System Protection is OFF for %SystemDrive%: a restore point turns it on, and it stays on.
if /i "!_rpst!"=="unknown" echo   Could not tell if System Protection is on for %SystemDrive%; if off, a restore point turns it on.
goto :eof

:CreateRestorePoint
echo Creating a System Restore Point (may take a moment)...
rem  The state is read again here, for the log: the command line reaches this with no question.
call :RpState
if /i "!_rpst!"=="off" echo   Turning System Protection on for %SystemDrive% so the point can be made.
call :Log "Creating restore point - System Protection for %SystemDrive% was !_rpst! before"
set "_rpf=!TEMP!\pt_rp_%RANDOM%%RANDOM%.txt"
set "PT_RPF=!_rpf!"
rem  Compare the newest restore point before and after: a skipped one is only a warning.
start "" /min /wait powershell -NoProfile -Command "& { $bn=0; $b=@(Get-ComputerRestorePoint -ErrorAction SilentlyContinue); if ($b.Count -gt 0) { $bn=($b | Select-Object -Last 1).SequenceNumber }; $err=$null; try { Enable-ComputerRestore -Drive '%SystemDrive%\' -ErrorAction SilentlyContinue; Checkpoint-Computer -Description 'PerfTweaks' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop -WarningAction SilentlyContinue } catch { $err=$_.Exception.Message }; if ($err) { 'Restore point FAILED: ' + $err } else { $an=0; $a=@(Get-ComputerRestorePoint -ErrorAction SilentlyContinue); if ($a.Count -gt 0) { $an=($a | Select-Object -Last 1).SequenceNumber }; if ($an -gt $bn) { 'Restore point created.' } else { 'NO restore point was created - Windows skips one within 24 hours of the last, or System Protection could not be turned on for ' + $env:SystemDrive + '. Continuing without it.' } } } | ForEach-Object { [IO.File]::WriteAllLines($env:PT_RPF,[string[]]@($_),(New-Object Text.UTF8Encoding $false)) }"
set "PT_RPF="
rem  UTF-8 file, shown under UTF-8: the failure reason is in the display language.
call :Utf8On
if exist "!_rpf!" type "!_rpf!"
call :Utf8Off
del "!_rpf!" >nul 2>&1
goto :eof

:CreateRegBackup
echo Exporting HKLM and HKCU (this can take a minute)...
call :Log "Full registry export"
rem  Verify both exports; they share one stamp, drawn until neither file has it, so /y never
rem  overwrites an older pair.
:_rbDraw
set "_rbStamp=!RANDOM!!RANDOM!"
if exist "!BACKUP_DIR!\FullReg_HKLM_!_rbStamp!.reg" goto _rbDraw
if exist "!BACKUP_DIR!\FullReg_HKCU_!_rbStamp!.reg" goto _rbDraw
set "_rbHKLM=!BACKUP_DIR!\FullReg_HKLM_%_rbStamp%.reg"
set "_rbHKCU=!BACKUP_DIR!\FullReg_HKCU_%_rbStamp%.reg"
set "_rbOK=1"
reg export HKLM "!_rbHKLM!" /y >nul 2>&1
if errorlevel 1 set "_rbOK=0"
if not exist "!_rbHKLM!" set "_rbOK=0"
reg export HKCU "!_rbHKCU!" /y >nul 2>&1
if errorlevel 1 set "_rbOK=0"
if not exist "!_rbHKCU!" set "_rbOK=0"
if "%_rbOK%"=="1" (
    echo [OK] Saved to !BACKUP_DIR!
    set "_LOGMSG=OK: full registry export -> !_rbHKLM! , !_rbHKCU!" & call :LogVar _LOGMSG
) else (
    echo [ERROR] Full registry backup FAILED or is incomplete - do NOT rely on it.
    echo         Make sure this window is elevated and that the folder is writable:
    echo         !BACKUP_DIR!
    call :Log "FAIL: full registry export (HKLM and/or HKCU missing or errored)"
)
goto :eof

:InstallAsarInto
rem Arg 1 = Discord, DiscordPTB or DiscordCanary. Source is the caller's _SRC, read late, not
rem passed as an arg, so paths with an exclamation mark survive.
setlocal EnableDelayedExpansion
set "_base=!LOCALAPPDATA!\%~1"
set "_flav=%~1"
set "_asrc=!_SRC!"
set "_resdir="
rem  Pick the highest-version app-* folder with resources; a plain dir sort misorders versions.
set "PT_OABASE=!_base!"
set "_oares=!TEMP!\pt_oares_%RANDOM%.txt"
del "!_oares!" >nul 2>&1
set "PT_OARES=!_oares!"
start "" /min /wait powershell -NoProfile -Command "$b=$env:PT_OABASE;$d=Get-ChildItem -LiteralPath $b -Directory -Filter 'app-*' -ErrorAction SilentlyContinue | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'resources') } | Sort-Object { try{[version]($_.Name -replace '^app-','')}catch{[version]'0.0'} } -Descending | Select-Object -First 1; if($d){ $d.Name | Out-File -LiteralPath $env:PT_OARES -Encoding ASCII }"
set "PT_OABASE=" & set "PT_OARES="
rem  Only the ASCII folder name comes back; a non-ASCII profile path would not survive the file.
set "_appdir="
if exist "!_oares!" for /f "usebackq delims=" %%A in ("!_oares!") do set "_resdir=!_base!\%%A\resources" & set "_appdir=%%A"
del "!_oares!" >nul 2>&1
if not defined _resdir ( echo [SKIP] %_flav%: no app-*\resources folder. & endlocal & goto :eof )
set "_target=app.asar"
if exist "!_resdir!\_app.asar"     set "_target=_app.asar"
if exist "!_resdir!\app.orig.asar" set "_target=app.orig.asar"
if exist "!_resdir!\app.asar.orig" set "_target=app.asar.orig"
echo [%_flav%] Target: "!_resdir!\!_target!"
rem  Back up the original beside the .asar and in the backup folder; report which one landed.
set "_localbak=!_resdir!\!_target!.bak"
rem  One write-once copy per Discord version: each update ships a new app-* folder.
set "_docbak=!BACKUP_DIR!\%_flav%_!_appdir!_!_target!.bak"
set "_hadorig=0"
set "_bakloc="
if exist "!_resdir!\!_target!" (
    set "_hadorig=1"
    rem  Write-once: re-runs are expected after Discord updates, and only the first copy is stock.
    if not exist "!_localbak!" copy /y "!_resdir!\!_target!" "!_localbak!" >nul 2>&1
    if not exist "!_docbak!"   copy /y "!_resdir!\!_target!" "!_docbak!"  >nul 2>&1
    if exist "!_localbak!" set "_bakloc=local"
    if not exist "!_localbak!" if exist "!_docbak!" set "_bakloc=doc"
)
rem  An original with no landed backup: refuse the write rather than overwrite it.
if "!_hadorig!"=="1" if not defined _bakloc (
    echo [FAIL] %_flav%: NOT installed - no backup of the original could be saved. Discord's
    echo        folder and the backup folder were both blocked ^(antivirus / Controlled Folder
    echo        Access^). The existing .asar is untouched; allow writes to either and re-run.
    call :Log "ABORT: OpenAsar %_flav% - no backup landed, asar left intact"
    endlocal & set /a _OAFAIL+=1 & goto :eof
)
copy /y "!_asrc!" "!_resdir!\!_target!" >nul
if errorlevel 1 (
    echo [WARN] %_flav%: copy failed ^(file in use? quit Discord fully and re-run^).
    endlocal & set /a _OAFAIL+=1
    goto :eof
)
if "!_bakloc!"=="local" echo [OK] %_flav%: OpenAsar installed. Original backed up beside the .asar as "!_target!.bak".
if "!_bakloc!"=="doc" (
    echo [OK] %_flav%: OpenAsar installed, but the backup could NOT be written into Discord's
    echo      folder ^(often blocked by antivirus / Controlled Folder Access^). The original is
    echo      safe in the backup folder - to revert, copy it back over the .asar:
    echo        from: "!_docbak!"
    echo        to:   "!_resdir!\!_target!"
)
if not defined _bakloc if "!_hadorig!"=="1" (
    echo [WARN] %_flav%: OpenAsar installed, but NO backup of the original could be saved
    echo        ^(both Discord's folder and the backup folder were blocked^). To revert,
    echo        reinstall Discord - then allow writes and re-run if you want a backup.
)
if not defined _bakloc if "!_hadorig!"=="0" echo [OK] %_flav%: OpenAsar installed. ^(No previous .asar to back up.^)
endlocal & set "_DONE=1" & goto :eof
rem =====================================================================================
rem  PRESETS  -  auto-apply groups of tweaks; registry changes saved to ONE JSON backup
rem =====================================================================================
:MenuPresets
cls
call :Logo
echo !_cAccent!!_lIn!!_ruleH:~0,3!!_lOut! !_cEm!AUTO-APPLY PRESETS !_cAccent!!_lIn!!_ruleH:~0,75!!_lOut!!_cReset!
call :Tip presets
echo  A preset applies a group of tweaks at once and saves ONE JSON backup of the registry
echo  values it changes. Not in the JSON, each with its own way back: power plan and telemetry
echo  services - Backups ^& status; DNS - Network ^> DNS ^> 4 ^(DHCP, not your old servers^);
echo  BCD timers - Advanced ^> 4 ^(Windows defaults^); OpenAsar - its .bak. TCP tuning and memory
echo  compression have no in-app undo, and the cleanup deletes files for good.
echo !_cMuted!!_lIn!!_ruleL:~0,98!!_lOut!!_cReset!
echo    !_cAccent! 1.!_cReset!  !_cEm!Light!_cReset!     temp cleanup, privacy, TCP tweaks, DNS!_cReset!
echo    !_cAccent! 2.!_cReset!  !_cEm!Moderate!_cReset!  recommended safe set + power plan + OpenAsar!_cReset!
echo    !_cAccent! 3.!_cReset!  !_cEm!Heavy!_cReset!     most tweaks; NO repair / NO stack reset / NO debloat / NO mitigations!_cReset!
echo    !_cAccent! 4.!_cReset!  !_cEm!Custom!_cReset!    load a user preset from the sincript_presets folder!_cReset!
echo    !_cAccent! 5.!_cReset!  !_cEm!Restore from a preset backup (JSON)!_cReset!
echo    !_cAccent! 0.!_cReset!  !_cEm!Back!_cReset!
if defined _PK if not defined _PKWAIT if not exist "!_PKDIR!\ready" set "_PK="
if not defined _PK if defined _ruleBtyped set "_ruleB=!_ruleBtyped!"
echo !_ruleB!

:MenuPresets_ask
set "sel="
if defined _AN call :AnimGo
call :Pick
if defined _AN call :AnimStop
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto MenuPresets_ask
if "!sel!"=="1" goto PresetLight
if "!sel!"=="2" goto PresetModerate
if "!sel!"=="3" goto PresetHeavy
if "!sel!"=="4" goto PresetCustom
if "!sel!"=="5" goto RestorePresetJson
if "!sel!"=="0" goto MainMenu
goto MenuPresets
rem ---------- preset capture helpers ----------
:PresetBegin
rem %1 = preset label used in the backup filename
set "_pname=%~1"
set "_PWBAK_FILE=" & set "_PWBAKFAIL="
set "_TLBAK_FILE="
rem  Reset the global _PWPLAN so each preset uses its own plan; :PresetCustom may set it again.
set "_PWPLAN="
rem  Reset the tally per preset; _RUNTRACK stays unset, as cleanup delete failures are benign.
set "_FAILS=0"
set "_fnT=!BACKUP_DIR!\Preset_%_pname%_?.json" & set "_fnU=.tmp" & call :FreshName PRESET_JSON
set "PRESET_JSON_TMP=!PRESET_JSON!.tmp"
call :_pbTouch 2>nul
if not exist "!PRESET_JSON_TMP!" (
    echo [ERROR] Could not create the preset JSON backup in "!BACKUP_DIR!".
    echo         Aborting so registry changes are NOT applied without an undo file.
    call :Log "ABORT: preset begin - JSON temp not writable"
    set "PRESET_JSON="
    set "PRESET_JSON_TMP="
    rem  The menu callers clear the screen at once; a command-line run must never wait.
    if not defined _CLIANY call :Pause
    exit /b 1
)
set "PRESET_MODE=1"
call :Log "PRESET begin: %_pname%"
echo.
echo Applying preset "%_pname%" - registry changes are being captured to one JSON backup.
echo.
goto :eof

:_pbTouch
rem  One call down, so the caller's 2>nul also hides cmd's own error for a failed redirect.
break>"!PRESET_JSON_TMP!"
goto :eof

:PresetEnd
rem  Turn the captured JSONL temp into a proper JSON array, then drop the temp.
set "PRESET_MODE="
set "_LOGMSG=PRESET end -> !PRESET_JSON!" & call :LogVar _LOGMSG
set "PT_TMP=!PRESET_JSON_TMP!"
set "PT_FINAL=!PRESET_JSON!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop';try{$t=$env:PT_TMP;$f=$env:PT_FINAL;if(Test-Path -LiteralPath $t){$o=@(Get-Content -LiteralPath $t | Where-Object {$_ -match '\S'});Set-Content -LiteralPath $f -Value ('['+($o -join ',')+']') -Encoding ASCII}else{Set-Content -LiteralPath $f -Value '[]' -Encoding ASCII};exit 0}catch{exit 1}"
set "_pendrc=%errorlevel%"
rem  The temp file is the only copy of the captured values: keep it unless conversion succeeded.
if not "%_pendrc%"=="0" goto _presetEndKeep
if not exist "!PRESET_JSON!" goto _presetEndKeep
del "!PRESET_JSON_TMP!" >nul 2>&1
set "PRESET_LAST=!PRESET_JSON!"
goto _presetEndClear

:_presetEndKeep
echo [WARN] The preset undo file could not be written. The captured values are still in:
echo          !PRESET_JSON_TMP!
echo        Keep that file: Backups ^& status ^> Restore from a preset backup completes it next time.
call :CfaHint
call :Log "FAIL: preset end - JSON conversion failed, temp kept"
set "_SUMNOTE=One of them is the preset undo file, which was not written - keep the .tmp named above."
set /a _FAILS+=1
rem  Otherwise the "Registry backup:" line after this names the PREVIOUS preset's file.
set "PRESET_LAST="

:_presetEndClear
set "PT_TMP="
set "PT_FINAL="
set "PRESET_JSON="
set "PRESET_JSON_TMP="
goto :eof

:PresetDnsChoice
rem  Interactive DNS picker for built-in presets; lists and logs the current servers first.
echo.
set "_SCDLOG=1"
call :ShowCurrentDns
echo  1-3 replace them on every physical adapter; only DHCP ^(Network ^> DNS ^> 4^) goes back.
rem  Rows since round 7, asked through :Pick with 4 (skip) as Enter's default, what Enter alone meant before.
echo  DNS for this preset:
echo     1.  Cloudflare
echo     2.  Google
echo     3.  Quad9
echo     4.  Skip ^(leave as-is, keeps them^)
set "_dc="
call :Pick 4
set "_dc=!sel!"
if "!_dc!"=="1" goto _pdnscf
if "!_dc!"=="2" goto _pdnsgg
if "!_dc!"=="3" goto _pdnsq9
echo  Leaving DNS unchanged.
goto :eof

:_pdnscf
set "DNSSRV='1.1.1.1','1.0.0.1','2606:4700:4700::1111','2606:4700:4700::1001'"
call :ApplyDns "Cloudflare"
goto :eof

:_pdnsgg
set "DNSSRV='8.8.8.8','8.8.4.4','2001:4860:4860::8888','2001:4860:4860::8844'"
call :ApplyDns "Google"
goto :eof

:_pdnsq9
set "DNSSRV='9.9.9.9','149.112.112.112','2620:fe::fe','2620:fe::9'"
call :ApplyDns "Quad9"
goto :eof

:PresetDnsByName
rem %1 = cloudflare | google | quad9 | a literal IPv4   (used by custom presets, no prompt)
rem  Clear first: DNSSRV is global, and a leftover list would be applied instead.
set "DNSSRV="
if /i "%~1"=="cloudflare" set "DNSSRV='1.1.1.1','1.0.0.1','2606:4700:4700::1111','2606:4700:4700::1001'"
if /i "%~1"=="google"     set "DNSSRV='8.8.8.8','8.8.4.4','2001:4860:4860::8888','2001:4860:4860::8844'"
if /i "%~1"=="quad9"      set "DNSSRV='9.9.9.9','149.112.112.112','2620:fe::fe','2620:fe::9'"
rem  Anything else reaching here is a literal IPv4 that :PChkDns already validated.
if not defined DNSSRV set "DNSSRV='%~1'"
call :ApplyDns "%~1"
goto :eof
rem ---------- returnable tweak wrappers (reused by heavy + custom presets) ----------
:DoSysResp
rem  10 is the lowest value Windows honours: below 10 it clamps to 20, the default.
call :SafeRegAdd "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" "SystemResponsiveness" REG_DWORD 10 "SystemResponsiveness 10"
goto :eof

:DoNetThrottleOff
call :SafeRegAdd "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" "NetworkThrottlingIndex" REG_DWORD 0xffffffff "Network throttling off"
goto :eof

:DoWin32_42
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl" "Win32PrioritySeparation" REG_DWORD 42 "Win32PrioritySeparation = 42 (0x2A, short fixed quantum)"
goto :eof

:DoWin32_38
rem  0x26 = short variable quantum with a strong foreground boost, as the Programs setting writes.
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl" "Win32PrioritySeparation" REG_DWORD 38 "Win32PrioritySeparation = 38 (0x26, short variable quantum, foreground)"
goto :eof

:DoWin32_26
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl" "Win32PrioritySeparation" REG_DWORD 26 "Win32PrioritySeparation = 26 (0x1A)"
goto :eof

:DoWin32_2
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl" "Win32PrioritySeparation" REG_DWORD 2 "Win32PrioritySeparation default (2)"
goto :eof

:DoLargeCacheOn
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" "LargeSystemCache" REG_DWORD 1 "LargeSystemCache on"
goto :eof

:DoGameModeOff
call :SafeRegAdd "HKCU\Software\Microsoft\GameBar" "AutoGameModeEnabled" REG_DWORD 0 "Game Mode off"
call :SafeRegAdd "HKCU\Software\Microsoft\GameBar" "AllowAutoGameMode" REG_DWORD 0 "Auto Game Mode off"
goto :eof

:DoGameBarOff
rem  Overlay / Game Bar chrome only - GameDVR recording is already off in :DoPerformanceCore.
call :SafeRegAdd "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\GameDVR" "AppCaptureEnabled" REG_DWORD 0 "Game Bar app capture off"
call :SafeRegAdd "HKCU\Software\Microsoft\GameBar" "UseNexusForGameBarEnabled" REG_DWORD 0 "Game Bar Nexus off"
call :SafeRegAdd "HKCU\Software\Microsoft\GameBar" "ShowStartupPanel" REG_DWORD 0 "Game Bar startup panel off"
goto :eof

:DoEdgeNudgesOff
rem  Documented Edge ADMX policies (HKLM\SOFTWARE\Policies\Microsoft\Edge). Edge only.
rem  Since Edge 116 the sidebar and shopping policies are not applied to a profile signed in with a
rem  Microsoft account (each policy page says so); the first-run one applies everywhere.
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Edge" "HubsSidebarEnabled" REG_DWORD 0 "Edge hubs sidebar off (not for a Microsoft-account profile)"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Edge" "EdgeShoppingAssistantEnabled" REG_DWORD 0 "Edge shopping assistant off (not for a Microsoft-account profile)"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Edge" "HideFirstRunExperience" REG_DWORD 1 "Edge first-run experience hidden"
rem  StartupBoostEnabled (Edge 88 and later) and BackgroundModeEnabled (Edge 77 and later) at 0:
rem  Edge is no longer started at sign-in, nor kept running once its last window closes, so its
rem  background extensions and web-app notifications stop with it. Both apply without a restart,
rem  and on a PC that no organization manages too.
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Edge" "StartupBoostEnabled" REG_DWORD 0 "Edge Startup Boost off"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Edge" "BackgroundModeEnabled" REG_DWORD 0 "Edge background mode off (extensions and notifications stop on close)"
rem  Any policy under this key makes Edge say it is managed by your organization: one line says
rem  where that comes from, after the writes, on the Privacy screen and in a preset run alike.
echo   [i] While these Edge policies are set, Edge says it is managed by your organization.
goto :eof

:DoRecallOff
rem  Opt-in only: on a Copilot+ PC both policies delete every snapshot Recall has saved, and
rem  AllowRecallEnablement=0 also removes Recall after a restart. Merging the .reg backups restores
rem  the policies, not the snapshots; Recall comes back with Enable-WindowsOptionalFeature.
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI" "DisableAIDataAnalysis" REG_DWORD 1 "Recall snapshots off (deletes the saved ones)"
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI" "AllowRecallEnablement" REG_DWORD 0 "Recall removed (after a restart)"
rem  Unverified: no ADMX defines this; DisableAIDataAnalysis above is the documented control.
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI" "TurnOffSavingSnapshots" REG_DWORD 1 "Recall snapshots off (unverified)"
goto :eof

:DoOneDriveSyncOff
rem  Opt-in only: this policy stops all OneDrive sync, maybe of the folder holding the undo files.
call :SafeRegAdd "HKLM\SOFTWARE\Policies\Microsoft\Windows\OneDrive" "DisableFileSyncNGSC" REG_DWORD 1 "OneDrive file sync blocked (policy)"
goto :eof

:DoIpv6Off
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters" "DisabledComponents" REG_DWORD 255 "Disable IPv6 (0xFF)"
goto :eof

:DoNvmeFlags
rem  Presets (Heavy, nvme_flags=1) look the controllers up here and write what the menu writes, with no
rem  question of their own: the Heavy screen, the custom preset's confirmation and the command line's
rem  advisory say a disk may switch driver, and :NvmeWrite writes nothing where that is unsafe.
call :NvmeCtlList
call :NvmeWrite
goto :eof

:DoBcdTimers
call :Run "bcdedit /deletevalue useplatformclock"
call :RunMust "bcdedit /set useplatformtick yes"
call :RunMust "bcdedit /set disabledynamictick yes"
call :RunMust "bcdedit /set tscsyncpolicy enhanced"
goto :eof

:DoMemCompressOff
echo   ^> Disabling memory compression and page combining (separate window)...
call :Log "EXEC-PS (isolated): Disable-MMAgent (preset)"
rem  One try per switch, as in :MemCompress - the exit code says which one failed.
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $e=0; try{ Disable-MMAgent -MemoryCompression }catch{ $e+=1 }; try{ Disable-MMAgent -PageCombining }catch{ $e+=2 }; exit $e"
set "_mmrc=%errorlevel%"
if "%_mmrc%"=="0" (
    call :Log "OK: Disable-MMAgent (preset)"
) else if "%_mmrc%"=="1" (
    echo         [FAIL] Memory compression was NOT disabled ^(page combining was^).
    call :Log "FAIL: Disable-MMAgent -MemoryCompression (preset)"
    set /a _FAILS+=1
) else if "%_mmrc%"=="2" (
    echo         [FAIL] Page combining was NOT disabled ^(memory compression was^).
    call :Log "FAIL: Disable-MMAgent -PageCombining (preset)"
    set /a _FAILS+=1
) else (
    echo         [FAIL] Memory compression / page combining was NOT disabled.
    call :Log "FAIL: Disable-MMAgent (preset)"
    set /a _FAILS+=2
)
goto :eof

:DoGpuTelemetryOff
rem  Branch on the per-vendor flags, not GPU, so a machine with both gets both.
if defined GPU_AMD call :SafeRegAdd "HKLM\SOFTWARE\AMD\CN" "UserExperienceProgram" REG_DWORD 0 "AMD User Experience Program opt-out"
if not defined GPU_NV goto :eof
call :DisableNvidiaTelemetryTasks
call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Services\nvlddmkm\Global\Startup" "SendTelemetryData" REG_DWORD 0 "NVIDIA telemetry off"
call :SafeRegAdd "HKLM\SOFTWARE\NVIDIA Corporation\NvControlPanel2\Client" "OptInOrOutPreference" REG_DWORD 0 "NVIDIA opt-out"
goto :eof

:DoNagleOff
for /f "tokens=*" %%K in ('reg query "HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces" 2^>nul ^| findstr /R /C:"HKEY_LOCAL_MACHINE"') do (
    call :SafeRegAdd "%%K" "TcpAckFrequency" REG_DWORD 1 "Nagle: TcpAckFrequency"
    call :SafeRegAdd "%%K" "TCPNoDelay" REG_DWORD 1 "Nagle: TCPNoDelay"
    call :SafeRegAdd "%%K" "TcpDelAckTicks" REG_DWORD 0 "Nagle: TcpDelAckTicks"
)
goto :eof

:DoOpenAsarSilent
rem  Non-interactive OpenAsar install for presets: bundled app.asar, else the latest nightly.
set "_SRC="
if exist "!SCRIPT_DIR!app.asar" set "_SRC=!SCRIPT_DIR!app.asar"
if defined _SRC goto _oasInstall
echo   ^> OpenAsar: no bundled app.asar found - downloading the latest nightly...
call :Log "PRESET OpenAsar: downloading nightly"
set "_OADL=!TEMP!\openasar_nightly_%RANDOM%%RANDOM%.asar"
set "PT_OA=!_OADL!"
start "" /min /wait powershell -NoProfile -Command "try{Invoke-WebRequest -Uri 'https://github.com/GooseMod/OpenAsar/releases/download/nightly/app.asar' -OutFile $env:PT_OA -UseBasicParsing}catch{exit 1}"
rem  Capture the exit code before del, which resets errorlevel.
set "_dlrc=%errorlevel%"
set "PT_OA="
if not "%_dlrc%"=="0" del "!_OADL!" >nul 2>&1
if not "%_dlrc%"=="0" goto _oasDlFail
if not exist "!_OADL!" goto _oasDlFail
set "_SRC=!_OADL!"
goto _oasInstall

:_oasDlFail
echo [ERROR] OpenAsar download failed - skipping. Put app.asar next to the script and retry.
call :Log "PRESET OpenAsar: download failed"
rem  Counted: an unattended run shows only :Summary and the exit code.
set /a _FAILS+=1
set "_OADL="
goto :eof

:_oasInstall
call :OaCheckSrc || goto _oasBadSrc
echo   ^> Installing OpenAsar into Discord (closing Discord first)...
set "_LOGMSG=PRESET OpenAsar install from !_SRC!" & call :LogVar _LOGMSG
call :OaRunning
taskkill /f /im Discord.exe       >nul 2>&1
taskkill /f /im DiscordPTB.exe    >nul 2>&1
taskkill /f /im DiscordCanary.exe >nul 2>&1
rem  ping, not timeout: timeout exits at once when stdin is redirected.
ping -n 3 127.0.0.1 >nul 2>&1
set "_DONE=0"
set "_OAFAIL=0"
for %%F in (Discord DiscordPTB DiscordCanary) do if exist "!LocalAppData!\%%F\" call :InstallAsarInto "%%F"
if defined _OADL if exist "!_OADL!" del /f /q "!_OADL!" >nul 2>&1
set "_OADL="
if "%_DONE%"=="0" if "%_OAFAIL%"=="0" echo [SKIP] OpenAsar: no Discord install with a resources\app.asar found.
if "%_DONE%"=="0" if not "%_OAFAIL%"=="0" echo [WARN] OpenAsar: %_OAFAIL% Discord install^(s^) were found and NONE could be updated - see the lines above.
if not "%_OAFAIL%"=="0" echo   [WARN] %_OAFAIL% Discord install^(s^) could NOT be updated - see above.
rem  Count them: unattended runs only show :Summary and the exit code.
if not "%_OAFAIL%"=="0" set /a _FAILS+=%_OAFAIL%
call :OaRelaunch
goto :eof

:_oasBadSrc
echo [ERROR] OpenAsar: !_SRC! is not an asar archive - skipped, Discord was not touched.
set "_LOGMSG=PRESET OpenAsar: source is not an asar - !_SRC!" & call :LogVar _LOGMSG
set /a _FAILS+=1
if defined _OADL del /f /q "!_OADL!" >nul 2>&1
set "_OADL="
goto :eof

:OaCheckSrc
rem  In: _SRC. exit 0 when it is an asar archive: an asar starts with the 4-byte little-endian size
rem  of its header-size field, which is always 4. An empty file, or a web page a proxy or captive
rem  portal served instead of the download, fails before Discord is closed.
set "PT_ASRC=!_SRC!"
start "" /min /wait powershell -NoProfile -Command "try{ $s=[IO.File]::OpenRead($env:PT_ASRC); try{ $h=New-Object byte[] 8; $n=$s.Read($h,0,8); $ok=($s.Length -gt 16 -and $n -eq 8 -and $h[0] -eq 4 -and $h[1] -eq 0 -and $h[2] -eq 0 -and $h[3] -eq 0) }finally{ $s.Close() }; if($ok){ exit 0 }; exit 1 }catch{ exit 1 }"
set "_oacrc=%errorlevel%"
set "PT_ASRC="
exit /b %_oacrc%

:OaRunning
rem  Out: _oarun = the Discord flavours running now, so only those are started again afterwards.
set "_oarun="
for %%P in (Discord DiscordPTB DiscordCanary) do tasklist /fi "imagename eq %%P.exe" /nh 2>nul | find /i "%%P.exe" >nul && set "_oarun=!_oarun! %%P"
goto :eof

:OaRelaunch
rem  Starts again the flavours in _oarun through their Start menu shortcuts, by way of Explorer, so
rem  they run as the signed-in user and not with this window's administrator rights.
if not defined _oarun (
    echo Discord was not running, so it was not started again.
    goto :eof
)
set "_oalnk=!APPDATA!\Microsoft\Windows\Start Menu\Programs\Discord Inc"
for %%P in (!_oarun!) do (
    set "_oal="
    if /i "%%P"=="Discord" set "_oal=!_oalnk!\Discord.lnk"
    if /i "%%P"=="DiscordPTB" set "_oal=!_oalnk!\Discord PTB.lnk"
    if /i "%%P"=="DiscordCanary" set "_oal=!_oalnk!\Discord Canary.lnk"
    if exist "!_oal!" (
        echo Reopening %%P...
        start "" explorer.exe "!_oal!"
    ) else (
        echo   [i] Start %%P again yourself - it was closed for the install.
    )
)
goto :eof
rem =====================================================================================
rem  PRESET BODIES - what each built-in preset applies, shared by the menu and /preset: so they
rem  cannot drift. Callers own :PresetBegin, :PresetEnd, :Summary and any DNS choice.
rem =====================================================================================
:PresetBodyLight
call :DoCleanupCore
rem  After the cleanup, whose in-use deletes fail harmlessly: count a failed sc, netsh or powercfg.
set "_RUNTRACK=1"
call :DoPrivacyCore
call :DoNetworkCore
goto :eof

:PresetBodyModerate
call :DoCleanupCore
set "_RUNTRACK=1"
call :DoPrivacyCore
call :DoPerformanceCore
call :DoPowerCore
call :DoNetworkCore
goto :eof

:PresetBodyHeavy
call :DoCleanupCore
set "_RUNTRACK=1"
call :DoPrivacyCore
call :DoPerformanceCore
call :DoPowerCore
call :DoNetworkCore
call :DoSysResp
call :DoNetThrottleOff
call :DoWin32_42
call :DoGameModeOff
call :DoNagleOff
call :DoIpv6Off
call :DoNvmeFlags
call :DoGpuTelemetryOff
call :DoBcdTimers
call :DoMemCompressOff
goto :eof
rem =====================================================================================
rem  PRESET: LIGHT
rem =====================================================================================
:PresetLight
cls
call :Logo
echo ========================================  PRESET: LIGHT  =========================================
echo  Applies: temp/log cleanup, privacy ^& telemetry hardening, TCP tuning, and a DNS
echo  choice. Registry changes go into ONE JSON backup, the telemetry services into their own
echo  undo file. The TCP tuning is not saved, DNS can only go back to DHCP, and the cleanup
echo  deletes files for good.
echo ==================================================================================================
set "_c="
set "_askQ=Apply the LIGHT preset? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuPresets
call :PresetBegin light
if errorlevel 1 goto MenuPresets
call :PresetBodyLight
call :PresetDnsChoice
call :PresetEnd
echo.
call :Summary "LIGHT preset applied."
if defined PRESET_LAST (echo      Registry backup: !PRESET_LAST!) else (echo      Registry backup: none - it could not be written, see the [WARN] above.)
echo      Reboot recommended.
call :RestartNote
call :Pause
goto MenuPresets
rem =====================================================================================
rem  PRESET: MODERATE  (the recommended safe set + power + OpenAsar)
rem =====================================================================================
:PresetModerate
cls
call :Logo
echo =======================================  PRESET: MODERATE  =======================================
echo  Applies the recommended safe set - cleanup, privacy, performance, power and network
echo  core tweaks - then offers to install OpenAsar. Registry changes go into ONE JSON backup.
echo ==================================================================================================
call :LaptopAdvisory
set "_c="
set "_askQ=Apply the MODERATE preset? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuPresets
rem  The restore point is asked after the go-ahead: a side question is not the Y, and declining
rem  the change must not leave a restore point or System Protection switched on behind it.
call :RpNote
set "_rp=Y"
set "_askQ=Create a System Restore Point first? (Y/N): "
call :Ask _rp Y
if /i "!_rp!"=="Y" call :CreateRestorePoint
call :PresetBegin moderate
if errorlevel 1 goto MenuPresets
call :PresetBodyModerate
call :PresetEnd
echo.
call :Summary "MODERATE preset applied."
if defined PRESET_LAST (echo      Registry backup: !PRESET_LAST!) else (echo      Registry backup: none - it could not be written, see the [WARN] above.)
echo.
set "_oa="
set "_askQ=Also install OpenAsar into Discord now? (Y/N): "
call :Ask _oa
if /i "!_oa!"=="Y" call :DoOpenAsarSilent
echo.
echo Reboot recommended.
call :RestartNote
call :Pause
goto MenuPresets
rem =====================================================================================
rem  PRESET: HEAVY  (aggressive; no mitigations / repair / reset / debloat)
rem =====================================================================================
:PresetHeavy
cls
call :Logo
echo ========================================  PRESET: HEAVY  =========================================
echo  Aggressive. Applies the safe set PLUS: SystemResponsiveness=10,
echo  network throttling off, Win32PrioritySeparation=42, Game Mode off, Nagle/ACK off,
echo  IPv6 off, NVMe flags plus the per-controller native NVMe switch ^(if a disk switches, Windows
echo  may not start and BitLocker may ask for its key; see the README^), GPU telemetry off
echo  ^(if applicable^), BCD timer tweaks and memory compression off. It does NOT touch CPU
echo  mitigations, system repair, the network-stack reset, or debloat. Registry changes go into ONE
echo  JSON backup. Outside it: BCD
echo  timers go back to defaults ^(Advanced ^> 4^), DNS only to DHCP, TCP tuning and memory
echo  compression have no in-app undo ^(Enable-MMAgent -MemoryCompression -PageCombining^),
echo  and the cleanup deletes files for good.
echo  A REBOOT is required afterwards.
echo ==================================================================================================
call :LaptopAdvisory
set "_c="
set "_askQ=Apply the HEAVY preset? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuPresets
rem  The restore point is asked after the go-ahead: a side question is not the Y, and declining
rem  the change must not leave a restore point or System Protection switched on behind it.
call :RpNote
set "_rp=Y"
set "_askQ=Create a System Restore Point first? (strongly recommended) (Y/N): "
call :Ask _rp Y
if /i "!_rp!"=="Y" call :CreateRestorePoint
call :PresetBegin heavy
if errorlevel 1 goto MenuPresets
call :PresetBodyHeavy
call :PresetDnsChoice
call :PresetEnd
echo.
call :Summary "HEAVY preset applied."
if defined PRESET_LAST (echo      Registry backup: !PRESET_LAST!) else (echo      Registry backup: none - it could not be written, see the [WARN] above.)
echo      REBOOT required for the timer / IPv6 / memory-compression changes to take hold.
echo.
echo  Tip: to also enable a higher timer resolution, use  Apps ^& files ^> Apply timer
echo       resolution  (it needs the bundled SetTimerResolution.exe).
call :RestartNote
call :Pause
goto MenuPresets
rem =====================================================================================
rem  PRESET: CUSTOM  (load a key=value file from sincript_presets\)
rem =====================================================================================
:PresetCustom
cls
call :Logo
echo ========================================  CUSTOM PRESET  =========================================
set "_pdir=!SCRIPT_DIR!sincript_presets"
if not exist "!_pdir!\" (
    echo  No "sincript_presets" folder was found next to the script.
    echo  Create it and add a text file named e.g.  mypreset.preset  with lines like:
    echo      cleanup=1
    echo      privacy=1
    echo      dns=cloudflare
    echo  See the Sincript README, section Custom presets, for the full list of keys.
    echo.
    call :Pause
    goto MenuPresets
)
rem  The names stay in a file, shown and picked with delayed expansion off: a FOR copy under it
rem  drops a "!" and every "^", so a name like Hi!There.preset pointed at a file that is not there.
rem  The picked line comes back through set /p, which takes it as it is.
set "_pn=0"
set "_plist=!TEMP!\sincript_presets_%RANDOM%%RANDOM%.txt"
rem  Written, shown and picked with the console on UTF-8: in the console code page a name in another
rem  alphabet would come back as "?" and name no file.
call :Utf8On
dir /b /a-d /on "!_pdir!\*.preset" >"!_plist!" 2>nul
call :Utf8Off
for /f %%n in ('find /c /v "" ^< "%%_plist%%" 2^>nul') do set "_pn=%%n"
if "%_pn%"=="0" (
    del "!_plist!" >nul 2>&1
    echo  The "sincript_presets" folder has no *.preset files yet.
    echo  Add a text file named e.g.  mypreset.preset  - see the README for the key list.
    echo.
    call :Pause
    goto MenuPresets
)
echo  Available preset files in sincript_presets\:
call :Utf8On
setlocal DisableDelayedExpansion
for /f "tokens=1* delims=:" %%a in ('^(findstr /n /r "." ^<"%%_plist%%"^) 2^>nul') do echo     %%a.  %%b
endlocal
call :Utf8Off
echo     0.  Back
echo ==================================================================================================

:PresetCustom_ask
set "sel="
call :Pick
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto PresetCustom_ask
if "!sel!"=="0" (del "!_plist!" >nul 2>&1 & goto MenuPresets)
rem  The reply goes in as a FOR variable, so it is never parsed as code.
set "_pshow="
set "_ppick=!TEMP!\sincript_pick_%RANDOM%%RANDOM%.txt"
del "!_ppick!" >nul 2>&1
call :Utf8On
for /f "delims=" %%o in ("!_ppick!") do for /f "delims=" %%r in ("!sel!") do (
    setlocal DisableDelayedExpansion
    for /f "tokens=1* delims=:" %%a in ('^(findstr /n /r "." ^<"%%_plist%%"^) 2^>nul') do if "%%a"=="%%r" >"%%o" echo(%%b
    endlocal
)
if exist "!_ppick!" set /p "_pshow=" <"!_ppick!"
call :Utf8Off
del "!_ppick!" >nul 2>&1
if not defined _pshow goto PresetCustom_ask
del "!_plist!" >nul 2>&1
set "_pfile=!_pdir!\!_pshow!"
rem  The backup name drops the extension; ! ^ and spaces become _ with delayed expansion off.
setlocal DisableDelayedExpansion
set "_pb=%_pshow:~0,-7%"
set "_pb=%_pb:!=_%"
set "_pb=%_pb:^=_%"
set "_pb=%_pb: =_%"
endlocal & set "_pbase=%_pb%"
rem  And %: call :PresetBegin "custom_..." expands a %NAME% pair in it a second time.
set "_pbase=!_pbase:%%=_!"
rem  A "!" on a directive line would be dropped by the line loop below, so it is refused.
call :PresetBangCheck
if errorlevel 2 (
    echo.
    echo [ERROR] Could not read !_pshow! - nothing was applied.
    call :Pause
    goto MenuPresets
)
if errorlevel 1 (
    echo.
    echo [ERROR] !_pshow! has an exclamation mark on a directive line. sincript cannot read that
    echo         character from a preset - remove it, then pick the file again.
    call :Pause
    goto MenuPresets
)
rem ---- validate: read each key=value once, record valid directives, collect problems ----
set "_perr=0"
set "_pgood=0"
set "_perrfile=!TEMP!\sincript_preset_err_%RANDOM%.txt"
break>"!_perrfile!"
rem  Clear every directive global, or it leaks into the next preset. Sync with :PresetCheckLine.
for %%K in (CLEANUP PRIVACY PERFORMANCE POWER PWTIMEOUTS PWPLAN NETWORK OPENASAR GAMEMODE GAMEBAR RAWINPUT EDGE ONEDRIVE RECALL SYSRESP NETTHROTTLE LARGECACHE MINPROC BCDTIMERS IPV6 MEMCOMPRESS NVME GPUTEL NAGLE WIN32 DNS MINAGE) do set "_P_%%K="
rem  Assign from FOR variables, not call arguments, so quotes or parens in the file stay data.
rem  Through type, which converts a UTF-16 file that has a BOM; :PresetCheckLine drops a UTF-8 one.
set "_pfirst=1"
for /f "eol=# tokens=1,* delims==" %%A in ('type "%%_pfile%%" 2^>nul') do (
    set "_k=%%A"
    set "_v=%%B"
    call :PresetCheckLine
)
set "_pfirst="
rem  power_plan only picks the plan power=1 switches to.
if defined _P_PWPLAN if not defined _P_POWER call :PChkPlanAlone
if defined _P_MINAGE if not defined _P_CLEANUP call :PChkMinageAlone
cls
call :Logo
echo ========================================  CUSTOM PRESET  =========================================
rem  Late-expanded: an ampersand is legal in a file name.
echo  Preset file:            !_pshow!
echo  Recognized directives:  %_pgood%
echo  Problems:               %_perr%
if %_perr% gtr 0 (
    echo --------------------------------------------------------------------------------------------------
    type "!_perrfile!"
)
del "!_perrfile!" >nul 2>&1
echo ==================================================================================================
if %_pgood% geq 1 goto _pcHaveValid
echo [ABORT] No valid directives found - nothing to apply.
if %_perr% gtr 0 echo         Check the file against the key list in the README.
if %_perr% equ 0 echo         The file has no directive lines, or is not plain text: save it as ANSI or UTF-8.
call :Pause
goto MenuPresets

:_pcHaveValid
rem  dns= replaces typed-in servers, which no undo keeps: list and log them before the question.
if not defined _P_DNS goto _pcAsk
set "_SCDLOG=1"
call :ShowCurrentDns
echo  dns=!_P_DNS! replaces them on every physical adapter. Only DHCP ^(Network ^> DNS ^> 4^)
echo  goes back, and not to these servers.

:_pcAsk
rem  Picking the file is not the go-ahead: ask, naming the problems when there are some.
if defined _P_NVME echo  [WARN] nvme_flags=1 also writes EnableNVMeInterface: where a disk switches to Windows' native
if defined _P_NVME echo         NVMe driver, Windows may not start and BitLocker may ask for its key. See the README.
if %_perr% lss 1 goto _pcAskClean
set "_cc="
set "_askQ=Apply the valid directives and skip the problems? (Y/N): "
call :Ask _cc
goto _pcReady

:_pcAskClean
set "_cc="
set "_askQ=Apply these %_pgood% directive(s)? (Y/N): "
call :Ask _cc

:_pcReady
if /i not "!_cc!"=="Y" goto MenuPresets
call :RpNote
set "_rp=Y"
set "_askQ=Create a System Restore Point first? (Y/N): "
call :Ask _rp Y
if /i "!_rp!"=="Y" call :CreateRestorePoint
rem  Quoted and late-expanded: the file name may hold an ampersand.
call :PresetBegin "custom_!_pbase!"
if errorlevel 1 goto MenuPresets
call :PresetApplyDirectives
call :PresetEnd
echo.
call :Summary "Custom preset applied."
if defined PRESET_LAST (echo      Registry backup: !PRESET_LAST!) else (echo      Registry backup: none - it could not be written, see the [WARN] above.)
echo      Reboot recommended.
call :RestartNote
call :Pause
goto MenuPresets

:PresetApplyDirectives
rem  Applies the recorded _P_* directives, shared with /preset:. Caller owns begin, end, summary.
rem  cleanup_minage replaces the age floors of this preset's cleanup only: cleared straight after.
set "_clminage=" & if defined _P_MINAGE set "_clminage=!_P_MINAGE!"
if defined _P_CLEANUP     call :DoCleanupCore
set "_clminage="
rem  After the cleanup, whose in-use deletes fail harmlessly: count a failed sc, netsh or powercfg.
set "_RUNTRACK=1"
if defined _P_PRIVACY     call :DoPrivacyCore
if defined _P_PERFORMANCE call :DoPerformanceCore
rem  power_plan only picks which plan; set it before the cores so :DoPowerPlanSwitch sees it.
if defined _P_PWPLAN      set "_PWPLAN=%_P_PWPLAN%"
if defined _P_POWER       call :DoPowerCore
rem  power=1 includes the timeouts, except on balanced, which puts the plan back without them:
rem  there the standalone key still applies.
if defined _P_PWTIMEOUTS if not defined _P_POWER call :DoPowerTimeouts
if defined _P_PWTIMEOUTS if defined _P_POWER if /i "%_PWPLAN%"=="balanced" call :DoPowerTimeouts
if defined _P_NETWORK     call :DoNetworkCore
if defined _P_SYSRESP     call :DoSysResp
if defined _P_NETTHROTTLE call :DoNetThrottleOff
if defined _P_LARGECACHE  call :DoLargeCacheOn
if defined _P_GAMEMODE    call :DoGameModeOff
if defined _P_GAMEBAR     call :DoGameBarOff
if defined _P_RAWINPUT    call :DoRawInputThrottle
if defined _P_EDGE        call :DoEdgeNudgesOff
if defined _P_ONEDRIVE    call :DoOneDriveSyncOff
if defined _P_RECALL      call :DoRecallOff
if "%_P_WIN32%"=="42"     call :DoWin32_42
if "%_P_WIN32%"=="38"     call :DoWin32_38
if "%_P_WIN32%"=="26"     call :DoWin32_26
if "%_P_WIN32%"=="2"      call :DoWin32_2
if defined _P_MINPROC     call :SetMinProcState
if defined _P_NAGLE       call :DoNagleOff
if defined _P_IPV6        call :DoIpv6Off
if defined _P_NVME        call :DoNvmeFlags
if defined _P_GPUTEL      call :DoGpuTelemetryOff
if defined _P_BCDTIMERS   call :DoBcdTimers
if defined _P_MEMCOMPRESS call :DoMemCompressOff
if defined _P_OPENASAR    call :DoOpenAsarSilent
if defined _P_DNS         call :PresetDnsByName "%_P_DNS%"
goto :eof

:PresetCheckLine
rem  Takes no arguments: reads _k and _v late, so the user's text never meets parse-time expansion.
if defined _pfirst call :PresetBomStrip
if not defined _k goto :eof
if "!_k:~0,1!"==";" goto :eof
rem  Only a first line that held a BOM gets here starting with #: eol=# skips the others.
if "!_k:~0,1!"=="#" goto :eof
if defined _v if "!_v:~-1!"==" " set "_v=!_v:~0,-1!"
set "_match="
if /i "!_k!"=="cleanup"               ( set "_match=1" & call :PVok CLEANUP 1 )
if /i "!_k!"=="cleanup_minage"        ( set "_match=1" & call :PChkMinage )
if /i "!_k!"=="privacy"               ( set "_match=1" & call :PVok PRIVACY 1 )
if /i "!_k!"=="performance"           ( set "_match=1" & call :PVok PERFORMANCE 1 )
if /i "!_k!"=="power"                 ( set "_match=1" & call :PVok POWER 1 )
if /i "!_k!"=="power_timeouts"        ( set "_match=1" & call :PVok PWTIMEOUTS 1 )
if /i "!_k!"=="network"               ( set "_match=1" & call :PVok NETWORK 1 )
if /i "!_k!"=="openasar"              ( set "_match=1" & call :PVok OPENASAR 1 )
if /i "!_k!"=="gamemode_off"          ( set "_match=1" & call :PVok GAMEMODE 1 )
if /i "!_k!"=="gamebar_off"           ( set "_match=1" & call :PVok GAMEBAR 1 )
if /i "!_k!"=="rawinput_throttle"     ( set "_match=1" & call :PVok RAWINPUT 1 )
if /i "!_k!"=="edge_nudges_off"       ( set "_match=1" & call :PVok EDGE 1 )
if /i "!_k!"=="onedrive_off"          ( set "_match=1" & call :PVok ONEDRIVE 1 )
if /i "!_k!"=="recall_off"            ( set "_match=1" & call :PVok RECALL 1 )
rem  0 was the old value, which Windows treats as its default 20: read it as 10, the lowest that acts.
if /i "!_k!"=="systemresponsiveness" if "!_v!"=="0" set "_v=10"
if /i "!_k!"=="systemresponsiveness"  ( set "_match=1" & call :PVok SYSRESP 10 )
if /i "!_k!"=="networkthrottling_off" ( set "_match=1" & call :PVok NETTHROTTLE 1 )
if /i "!_k!"=="largesystemcache"      ( set "_match=1" & call :PVok LARGECACHE 1 )
if /i "!_k!"=="minprocstate5"         ( set "_match=1" & call :PVok MINPROC 1 )
if /i "!_k!"=="bcdtimers"             ( set "_match=1" & call :PVok BCDTIMERS 1 )
if /i "!_k!"=="ipv6_off"              ( set "_match=1" & call :PVok IPV6 1 )
if /i "!_k!"=="memcompress_off"       ( set "_match=1" & call :PVok MEMCOMPRESS 1 )
if /i "!_k!"=="nvme_flags"            ( set "_match=1" & call :PVok NVME 1 )
if /i "!_k!"=="gpu_telemetry_off"     ( set "_match=1" & call :PVok GPUTEL 1 )
if /i "!_k!"=="nagle_off"             ( set "_match=1" & call :PVok NAGLE 1 )
if /i "!_k!"=="win32priority"         ( set "_match=1" & call :PChkWin32 )
if /i "!_k!"=="dns"                   ( set "_match=1" & call :PChkDns )
if /i "!_k!"=="power_plan"            ( set "_match=1" & call :PChkPlan )
if defined _match goto :eof
>>"!_perrfile!" echo   ignored - unknown key: !_k!
set /a _perr+=1
goto :eof

:PVok
rem %1 = directive var name   %2 = expected value (1 or 0). Reads !_k! / !_v! from the caller.
rem Flat, not if/else: the user's value must never sit inside a parenthesised block.
if "!_v!"=="%~2" goto _pvOk
>>"!_perrfile!" echo   bad value "!_v!" for key !_k! ^(expected %~2^)
set /a _perr+=1
goto :eof

:_pvOk
set "_P_%~1=1"
set /a _pgood+=1
goto :eof

:PChkWin32
if "!_v!"=="42" ( set "_P_WIN32=42" & set /a _pgood+=1 & goto :eof )
if "!_v!"=="38" ( set "_P_WIN32=38" & set /a _pgood+=1 & goto :eof )
if "!_v!"=="26" ( set "_P_WIN32=26" & set /a _pgood+=1 & goto :eof )
if "!_v!"=="2"  ( set "_P_WIN32=2"  & set /a _pgood+=1 & goto :eof )
>>"!_perrfile!" echo   bad value "!_v!" for key win32priority (use 42, 38, 26 or 2)
set /a _perr+=1
goto :eof

:PChkPlan
rem  Explicit plan for custom presets; without it power=1 means Ultimate, a poor fit on laptops.
rem  Not counted as a directive: it only picks the plan for power=1 (see :PChkPlanAlone).
if /i "!_v!"=="ultimate" ( set "_P_PWPLAN=ultimate" & goto :eof )
if /i "!_v!"=="high"     ( set "_P_PWPLAN=high"     & goto :eof )
if /i "!_v!"=="balanced" ( set "_P_PWPLAN=balanced" & goto :eof )
>>"!_perrfile!" echo   bad value "!_v!" for key power_plan (use ultimate, high or balanced)
set /a _perr+=1
goto :eof

:PChkPlanAlone
rem  After the read: power_plan without power=1 changes nothing, so it is a problem, not a directive.
>>"!_perrfile!" echo   power_plan=!_P_PWPLAN! does nothing without power=1 - add power=1, or remove it
set /a _perr+=1
set "_P_PWPLAN="
goto :eof

:PresetBomStrip
rem  First line only. A UTF-8 BOM reads as three characters in front of the first key (one on a
rem  UTF-8 console); no key starts with a character outside printable ASCII, so up to three go.
set "_pfirst=" & set "_pbn=0"

:_pbsNext
if not defined _k goto :eof
set "_rd=!_k:~0,1!" & set "_naData="
call :NonAsciiCheck
set "_rd="
if not defined _naData goto :eof
set "_naData="
set "_k=!_k:~1!"
set /a _pbn+=1
if !_pbn! lss 3 goto _pbsNext
goto :eof

:PChkDns
if /i "!_v!"=="cloudflare" ( set "_P_DNS=cloudflare" & set /a _pgood+=1 & goto :eof )
if /i "!_v!"=="google"     ( set "_P_DNS=google"     & set /a _pgood+=1 & goto :eof )
if /i "!_v!"=="quad9"      ( set "_P_DNS=quad9"      & set /a _pgood+=1 & goto :eof )
rem  Also accept a literal IPv4, checked by the same validator as the interactive DNS screen.
set "_IPCHK=!_v!"
call :_ip4_ok && ( set "_P_DNS=!_v!" & set /a _pgood+=1 & goto :eof )
>>"!_perrfile!" echo   bad value "!_v!" for key dns (use cloudflare, google, quad9 or an IPv4 address)
set /a _perr+=1
goto :eof
rem =====================================================================================
rem  RESTORE from a preset JSON backup (registry values only)
rem =====================================================================================
:RestorePresetJson
cls
call :Logo
echo =============================  Restore from a preset backup (JSON)  ==============================
echo  Restores the registry values a preset changed, from one of its JSON backups.
echo  Not in the JSON, each with its own way back: power plan and telemetry services -
echo  Backups ^& status; DNS - Network ^> DNS ^> 4 ^(DHCP, not your old servers^); BCD timers -
echo  Advanced ^> 4 ^(Windows defaults^); OpenAsar - its .bak. TCP tuning and memory compression
echo  have no in-app undo, and the cleanup deletes files for good.
echo ==================================================================================================
rem  A preset stopped before its end (window closed, Ctrl+C, a crash) left its only undo in a .json.tmp
rem  of JSON lines. Turn each into the .json it was going to be, so it is listed below.
if exist "!BACKUP_DIR!\Preset_*.json.tmp" call :PresetRecoverTmp
set "_rn=0"
set "_rlist=!TEMP!\pt_rlist_%RANDOM%%RANDOM%.txt"
rem  UTF-8 for the read: a name in another alphabet would come back as "?" and name no file.
call :Utf8On
rem  The for /f child reads BACKUP_DIR itself: given the value, it would expand a variable reference in it.
rem  The names go through a file, written with delayed expansion off and read back with set /p, which
rem  takes each as it is: a FOR copy under delayed expansion drops a "!" and every "^".
for %%o in ("!_rlist!") do (
    setlocal DisableDelayedExpansion
    type nul >"%%~o"
    for /f "delims=" %%F in ('dir /b /o-d "%%BACKUP_DIR%%\Preset_*.json" 2^>nul') do >>"%%~o" echo(%%F
    endlocal
)
for /f %%n in ('find /c /v "" ^< "%%_rlist%%" 2^>nul') do set "_rn=%%n"
<"!_rlist!" (for /l %%I in (1,1,!_rn!) do set "_rnm[%%I]=" & set /p "_rnm[%%I]=")
call :Utf8Off
del "!_rlist!" >nul 2>&1
for /l %%I in (1,1,!_rn!) do set "_rf[%%I]=!BACKUP_DIR!\!_rnm[%%I]!"
if "%_rn%"=="0" (
    echo  No preset JSON backups were found in:
    echo     !BACKUP_DIR!
    echo.
    call :Pause
    goto MenuBackups
)
echo  Preset backups (newest first):
set "_lpArr=_rnm" & set "_lpN=%_rn%" & set "_lpFrom=1"
call :ListPage
echo     0.  Back
echo ==================================================================================================
goto RestorePresetJson_ask

:PresetRecoverTmp
rem  In: BACKUP_DIR. Completes every Preset_*.json.tmp whose .json does not exist yet: the lines
rem  become one JSON array, as :PresetEnd writes it, and the temp goes only when that landed.
set "_prt=0"
set "_prtf=!TEMP!\pt_prt_%RANDOM%%RANDOM%.txt"
set "PT_DIR=!BACKUP_DIR!"
set "PT_OUT=!_prtf!"
del "!_prtf!" >nul 2>&1
start "" /min /wait powershell -NoProfile -Command "$n=0; foreach($t in @(Get-ChildItem -LiteralPath $env:PT_DIR -Filter 'Preset_*.json.tmp' -File -ErrorAction SilentlyContinue)){ $f=$t.FullName.Substring(0,$t.FullName.Length-4); if(Test-Path -LiteralPath $f){ continue }; try{ $o=@(Get-Content -LiteralPath $t.FullName -ErrorAction Stop | Where-Object { $_ -match '\S' }); Set-Content -LiteralPath $f -Value ('['+($o -join ',')+']') -Encoding ASCII -ErrorAction Stop; Remove-Item -LiteralPath $t.FullName -ErrorAction Stop; $n++ }catch{} }; Set-Content -LiteralPath $env:PT_OUT -Value $n -Encoding ASCII"
set "PT_DIR=" & set "PT_OUT="
if exist "!_prtf!" set /p "_prt=" <"!_prtf!"
del "!_prtf!" >nul 2>&1
if not "!_prt!"=="0" echo  [i] !_prt! preset backup^(s^) left by an interrupted run were completed - listed below.
if not "!_prt!"=="0" call :Log "Completed !_prt! interrupted preset backup(s)"
goto :eof

:RestorePresetJson_ask
set "sel="
call :Pick
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto RestorePresetJson_ask
if "!sel!"=="0" goto MenuBackups
if /i "!sel!"=="M" goto _rpjMore
set "_rfile="
for /l %%I in (1,1,%_rn%) do if "!sel!"=="%%I" set "_rfile=!_rf[%%I]!"
if not defined _rfile goto RestorePresetJson_ask
echo.
echo  About to restore registry values from:
echo     !_rfile!
set "_cc="
set "_askQ=Proceed with the restore? (Y/N): "
call :Ask _cc
if /i not "!_cc!"=="Y" goto MenuBackups
set "_LOGMSG=PRESET restore from !_rfile!" & call :LogVar _LOGMSG
set "PT_FILE=!_rfile!"
set "_prres=!TEMP!\pt_prres_%RANDOM%.txt"
del "!_prres!" >nul 2>&1
set "PT_PRRES=!_prres!"
rem  The child writes ok, fail, unreadable, not-restorable and item counts; an already-absent
rem  value counts as restored. A read error must stop it: SilentlyContinue alone skips the catch.
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue';$p=$env:PT_FILE;$ok=0;$fail=0;$skip=0;try{$raw=Get-Content -Raw -LiteralPath $p -ErrorAction Stop; if($null -eq $raw -or $raw -notmatch '\S'){throw 'empty'}; $items=$raw | ConvertFrom-Json -ErrorAction Stop}catch{'0 0 1 0 0'|Out-File -LiteralPath $env:PT_PRRES -Encoding ASCII;exit 2};$all=@($items | Where-Object { $null -ne $_ });foreach($it in $all){ if(-not $it.present){ reg delete $it.key /v $it.name /f 2>$null | Out-Null; if($LASTEXITCODE -eq 0){$ok++}else{ reg query $it.key /v $it.name 2>$null | Out-Null; if($LASTEXITCODE -ne 0){$ok++}else{$fail++} } } elseif($it.oldtype -eq 'REG_DWORD'){ reg add $it.key /v $it.name /t REG_DWORD /d $it.olddata /f 2>$null | Out-Null; if($LASTEXITCODE -eq 0){$ok++}else{$fail++} } elseif($it.oldtype -eq 'REG_SZ' -and $it.restorable -ne $false){ $rk=$it.key -replace '^HKLM\\','HKLM:\' -replace '^HKCU\\','HKCU:\' -replace '^HKCR\\','Registry::HKEY_CLASSES_ROOT\' -replace '^HKU\\','Registry::HKEY_USERS\' -replace '^HKCC\\','Registry::HKEY_CURRENT_CONFIG\'; try{ if(-not (Test-Path -LiteralPath $rk)){New-Item -Path $rk -Force -ErrorAction Stop|Out-Null}; Set-ItemProperty -LiteralPath $rk -Name $it.name -Value ([string]$it.olddata) -Type String -ErrorAction Stop; $ok++ }catch{$fail++} } else { $skip++ } }; (''+$ok+' '+$fail+' 0 '+$skip+' '+$all.Count)|Out-File -LiteralPath $env:PT_PRRES -Encoding ASCII; if($fail -gt 0){exit 1}else{exit 0}"
set "_prrc=%errorlevel%"
set "PT_FILE=" & set "PT_PRRES="
set "_okN=0" & set "_failN=0" & set "_badjson=0" & set "_skipN=0" & set "_allN="
if exist "!_prres!" for /f "usebackq tokens=1-5" %%a in ("!_prres!") do ( set "_okN=%%a" & set "_failN=%%b" & set "_badjson=%%c" & set "_skipN=%%d" & set "_allN=%%e" )
del "!_prres!" >nul 2>&1
echo.
if not defined _allN (
    echo [ERROR] PowerShell returned no answer - nothing was checked or restored.
    set "_LOGMSG=FAIL: preset restore - no worker answer !_rfile!" & call :LogVar _LOGMSG
) else if "!_badjson!"=="1" (
    echo [ERROR] That backup file could not be read ^(missing, locked, empty or not valid JSON^).
    echo         Nothing was changed.
    set "_LOGMSG=FAIL: preset restore - unreadable !_rfile!" & call :LogVar _LOGMSG
) else if "!_allN!"=="0" (
    echo [SKIP] That backup holds no values - the preset did not change any registry value.
    call :Log "SKIP: preset restore - the backup holds no values"
) else if "!_prrc!!_skipN!"=="00" (
    echo [OK] Restore finished: !_okN! value^(s^) put back, 0 failed. A reboot is recommended.
    call :RestartNote
    call :Log "OK: preset restore ok=!_okN! fail=!_failN!"
) else if "!_prrc!"=="0" (
    echo [WARN] Restore finished: !_okN! put back, but !_skipN! value^(s^) this file cannot restore
    echo        ^(a type or text it does not hold^) - use the full registry backup or a restore point.
    call :RestartNote
    call :Log "WARN: preset restore ok=!_okN! notrestorable=!_skipN!"
) else (
    echo [WARN] Restore incomplete: !_okN! restored, !_failN! FAILED ^(not elevated, or a protected key^).
    echo        Re-run elevated if HKLM values did not restore. Details are in the log.
    call :Log "FAIL: preset restore ok=!_okN! fail=!_failN!"
)
echo      Not restored here: power plan, telemetry services, DNS, BCD timers, TCP, memory compression.
call :Pause
goto MenuBackups

:_rpjMore
echo --------------------------------------------------------------------------------------------------
call :ListPage
echo     0.  Back
goto RestorePresetJson_ask
rem =====================================================================================
rem  RESTORE a single per-value .reg backup (re-import one of the tiny tweak backups)
rem =====================================================================================
:RestoreRegBackup
cls
call :Logo
echo =============================  Restore a single value backup (.reg)  =============================
echo  Re-imports one of the small per-value .reg backups this script writes before each
echo  registry tweak - the same files you can also double-click in the backup folder.
echo  Full-registry exports (FullReg_*.reg) are not listed here; import those manually.
echo ==================================================================================================
set "_qn=0" & set "_qall=0"
set "_rlist=!TEMP!\pt_rlist_%RANDOM%%RANDOM%.txt"
rem  Value backups first, then the whole-key exports (network reset, PATH editor), marked: importing
rem  one brings back the whole key. No pipe, and BACKUP_DIR read by the child: each side of a pipe
rem  would parse the path again. UTF-8 for the read, so a name in another alphabet stays a file name.
rem  The names go through a file and come back with set /p, which keeps a "!" and every "^".
call :Utf8On
for %%o in ("!_rlist!") do (
    setlocal DisableDelayedExpansion
    type nul >"%%~o"
    for /f "delims=" %%F in ('dir /b /a-d /o-d "%%BACKUP_DIR%%\*.reg" 2^>nul') do >>"%%~o" echo(%%F
    endlocal
)
for /f %%n in ('find /c /v "" ^< "%%_rlist%%" 2^>nul') do set "_qall=%%n"
<"!_rlist!" (for /l %%I in (1,1,!_qall!) do set "_qa[%%I]=" & set /p "_qa[%%I]=")
call :Utf8Off
del "!_rlist!" >nul 2>&1
for %%P in (1 2) do for /l %%I in (1,1,!_qall!) do (
    set "_qx=!_qa[%%I]!"
    set "_qk=1"
    if /i "!_qx:~0,9!"=="NetReset_" set "_qk=2"
    if not "!_qx:_Environment_=!"=="!_qx!" set "_qk=2"
    if /i "!_qx:~0,8!"=="FullReg_" set "_qk=0"
    if "!_qk!"=="%%P" (
        set /a _qn+=1
        set "_qf[!_qn!]=!BACKUP_DIR!\!_qx!"
        set "_qnm[!_qn!]=!_qx!"
        set "_qls[!_qn!]=!_qx!"
        set "_qwk[!_qn!]="
        if "%%P"=="2" set "_qls[!_qn!]=!_qx!   - whole key" & set "_qwk[!_qn!]=1"
    )
)
if "%_qn%"=="0" (
    echo  No per-value .reg backups were found in:
    echo     !BACKUP_DIR!
    echo.
    call :Pause
    goto MenuBackups
)
echo  Value backups (newest first), then whole-key exports:
set "_lpArr=_qls" & set "_lpN=%_qn%" & set "_lpFrom=1"
call :ListPage
echo     0.  Back
echo ==================================================================================================

:RestoreRegBackup_ask
set "sel="
call :Pick
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto RestoreRegBackup_ask
if "!sel!"=="0" goto MenuBackups
if /i "!sel!"=="M" goto _rrbMore
set "_qfile="
set "_qshow="
set "_qwhole="
for /l %%I in (1,1,%_qn%) do if "!sel!"=="%%I" set "_qfile=!_qf[%%I]!" & set "_qwhole=!_qwk[%%I]!"
for /l %%I in (1,1,%_qn%) do if "!sel!"=="%%I" set "_qshow=!_qnm[%%I]!"
if not defined _qfile goto RestoreRegBackup_ask
if defined _qwhole goto _rrbWhole
echo.
echo  This backup will put the following value(s) back to their saved state:
echo --------------------------------------------------------------------------------------------------
type "!_qfile!"
echo --------------------------------------------------------------------------------------------------
echo  A line like  "Name"=-  means the value did not exist before and will be removed.

:_rrbImport
set "_cc="
set "_askQ=Import this .reg backup now? (Y/N): "
call :Ask _cc
if /i not "!_cc!"=="Y" goto MenuBackups
rem  The name read late and logged by name: a percent read would lose its "!", "^" and percent signs.
echo   ^> Importing "!_qshow!"...
set "_LOGMSG=Backup import from !_qshow!" & call :LogVar _LOGMSG
reg import "!_qfile!" >nul 2>&1
if errorlevel 1 (
    echo [WARN] Import reported an error - check the log for details.
    set "_LOGMSG=  FAIL backup import !_qshow!" & call :LogVar _LOGMSG
) else (
    echo [OK] Backup imported. A sign out/in or reboot may be needed for some values.
    call :RestartNote
    set "_LOGMSG=  OK backup import !_qshow!" & call :LogVar _LOGMSG
)
call :Pause
goto MenuBackups

:_rrbMore
echo --------------------------------------------------------------------------------------------------
call :ListPage
echo     0.  Back
goto RestoreRegBackup_ask

:_rrbWhole
rem  A whole-key export runs to hundreds of lines: count it instead of typing it into the screen.
set "_qkeys=0" & set "_qlines=0"
for /f "delims=" %%L in ('type "%%_qfile%%" 2^>nul') do (
    set /a _qlines+=1
    set "_ql=%%L"
    if "!_ql:~0,1!"=="[" set /a _qkeys+=1
)
echo.
echo  !_qshow! is a whole-key export ^(!_qkeys! key^(s^), !_qlines! lines^), not one value.
echo  Importing it puts back every value it holds, including what the network reset or the
echo  PATH edit was meant to change. Open it in Notepad first if you are not sure.
goto _rrbImport

:ListPage
rem  One page of a numbered list. In: _lpArr = the array of lines (_lpArr[1..]), _lpN = how many,
rem  _lpFrom = the first number on the page, moved on to the next page (or back to 1). After mode con
rem  a classic console keeps no scrollback, so a long list would push entries off the screen for good:
rem  18 a page, the numbers stay, M shows the next page.
set /a "_lpTo=_lpFrom+17"
if !_lpTo! gtr !_lpN! set "_lpTo=!_lpN!"
for %%A in (!_lpArr!) do for /l %%I in (!_lpFrom!,1,!_lpTo!) do echo     %%I.  !%%A[%%I]!
if !_lpN! gtr 18 echo     M.  More ^(!_lpFrom!-!_lpTo! of !_lpN! shown^)
set /a "_lpFrom=_lpTo+1"
if !_lpFrom! gtr !_lpN! set "_lpFrom=1"
goto :eof
rem =====================================================================================
rem  MANAGE / open the backup folder (summary, open in Explorer, prune old full exports)
rem =====================================================================================
:RestorePowerBackup
cls
call :Logo
echo ==============================  Revert power settings (undo file)  ===============================
echo  Runs one of the PowerPlan_*.bat undo files sincript writes before it changes your
echo  power scheme or its sleep / disk timeouts. Each one re-activates the scheme that was
echo  current then, with its timeouts and minimum processor state. Hibernation is in it too if
echo  the Power screen turned it off - unless the file says it could not read it or that its earlier
echo  state is unknown, or the file predates this version: then run
echo  powercfg /hibernate on  ^(elevated^).
echo  CPU power throttling is NOT in it: Backups ^& status ^> Restore a single value backup
echo  ^(the ...Control_Power_PowerThrottling_*.reg file^).
echo ==================================================================================================
set "_pn=0"
set "_rlist=!TEMP!\pt_rlist_%RANDOM%%RANDOM%.txt"
rem  Oldest first: each visit writes a new file holding the state of that moment, so the
rem  oldest one holds the state before sincript's first change. The names go through a file and
rem  come back with set /p, which keeps a "!" and every "^"; UTF-8 keeps another alphabet's letters.
call :Utf8On
for %%o in ("!_rlist!") do (
    setlocal DisableDelayedExpansion
    type nul >"%%~o"
    for /f "delims=" %%F in ('dir /b /a-d /od "%%BACKUP_DIR%%\PowerPlan_*.bat" 2^>nul') do >>"%%~o" echo(%%F
    endlocal
)
for /f %%n in ('find /c /v "" ^< "%%_rlist%%" 2^>nul') do set "_pn=%%n"
<"!_rlist!" (for /l %%I in (1,1,!_pn!) do set "_pnm[%%I]=" & set /p "_pnm[%%I]=")
call :Utf8Off
del "!_rlist!" >nul 2>&1
for /l %%I in (1,1,!_pn!) do (
    set "_pf[%%I]=!BACKUP_DIR!\!_pnm[%%I]!"
    for %%G in ("!_pf[%%I]!") do set "_pdt[%%I]=%%~tG"
)
if "%_pn%"=="0" (
    echo  No power-settings backups were found in:
    echo     !BACKUP_DIR!
    echo.
    echo  One is written automatically the next time you use the Power plan menu.
    call :Pause
    goto MenuBackups
)
echo  Power backups (oldest first - the top one is from before the first change):
for /l %%I in (1,1,%_pn%) do set "_pls[%%I]=!_pnm[%%I]!   !_pdt[%%I]!"
set "_lpArr=_pls" & set "_lpN=%_pn%" & set "_lpFrom=1"
call :ListPage
echo     0.  Back
echo ==================================================================================================

:RestorePowerBackup_ask
set "sel="
call :Pick
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto RestorePowerBackup_ask
if "!sel!"=="0" goto MenuBackups
if /i "!sel!"=="M" goto _rpbMore
set "_pfile="
for /l %%I in (1,1,%_pn%) do if "!sel!"=="%%I" set "_pfile=!_pf[%%I]!"
if not defined _pfile goto RestorePowerBackup_ask
echo.
echo  About to run:
echo     !_pfile!
set "_cc="
set "_askQ=Proceed? (Y/N): "
call :Ask _cc
if /i not "!_cc!"=="Y" goto MenuBackups
rem  Leave _RUNTRACK clear: nothing here goes through :Run, and only :Summary would clear it.
set "_FAILS=0" & set "_RUNTRACK="
set "_LOGMSG=POWER revert from !_pfile!" & call :LogVar _LOGMSG
rem  Child cmd, not call, so a syntax error in the file cannot end sincript; /q skips its pause.
rem  /v:off: the file is written for plain expansion, not delayed. The child reads _pfile itself:
rem  given the path, it would expand a variable reference in it and not find the file.
cmd /d /v:off /s /c ""%%_pfile%%" /q"
if errorlevel 1 (
    echo [WARN] The undo file reported a failure. Run it elevated, or open Control Panel ^>
    echo        Power Options and set the plan back by hand.
    set "_LOGMSG=FAIL: power revert !_pfile!" & call :LogVar _LOGMSG
) else (
    echo [OK] Power settings restored from the backup.
    set "_LOGMSG=OK: power revert !_pfile!" & call :LogVar _LOGMSG
)
echo.
echo  Current plan now:
for /f "tokens=*" %%i in ('powercfg /getactivescheme') do echo    %%i
call :Pause
goto MenuBackups

:_rpbMore
echo --------------------------------------------------------------------------------------------------
call :ListPage
echo     0.  Back
goto RestorePowerBackup_ask
rem =====================================================================================
rem  ACTION: revert telemetry services + scheduled tasks (undo file)
rem =====================================================================================
:RestoreTelemetryBackup
cls
call :Logo
echo =========================  Undo files: telemetry, maintenance, startup  ==========================
echo  Runs one of the Telemetry_*.bat undo files sincript writes before Privacy disables the
echo  telemetry services and tasks or, on its own question, the two diagnostics services
echo  (Telemetry_diag_*), or before GPU telemetry disables NVIDIA's (Telemetry_nvidia_*).
echo  Each one restores the earlier service start types, starts the services that were running
echo  and re-enables the tasks that were enabled, leaving alone anything you had disabled yourself.
echo  Maintenance_*.bat undoes Leftover task fixes. Startup_*.bat puts that startup task back.
echo  Registry_undo.bat puts the local Group Policy file back.
echo ==================================================================================================
set "_tn=0"
set "_rlist=!TEMP!\pt_rlist_%RANDOM%%RANDOM%.txt"
rem  Oldest first: each capture writes a file holding the state of that moment, so of each kind the
rem  oldest holds the state before sincript's first change. The names go through a file and come back
rem  with set /p, which keeps a "!" and every "^"; UTF-8 keeps another alphabet's letters. Each line
rem  says how much it restores (its call :pt_ lines); the find child reads the whole path itself.
call :Utf8On
for %%o in ("!_rlist!") do (
    setlocal DisableDelayedExpansion
    type nul >"%%~o"
    for /f "delims=" %%F in ('dir /b /a-d /od "%%BACKUP_DIR%%\Telemetry_*.bat" "%%BACKUP_DIR%%\Maintenance_*.bat" "%%BACKUP_DIR%%\Startup_*.bat" "%%BACKUP_DIR%%\Registry_undo.bat" 2^>nul') do >>"%%~o" echo(%%F
    endlocal
)
for /f %%n in ('find /c /v "" ^< "%%_rlist%%" 2^>nul') do set "_tn=%%n"
<"!_rlist!" (for /l %%I in (1,1,!_tn!) do set "_tnm[%%I]=" & set /p "_tnm[%%I]=")
call :Utf8Off
del "!_rlist!" >nul 2>&1
for /l %%I in (1,1,!_tn!) do (
    set "_tf[%%I]=!BACKUP_DIR!\!_tnm[%%I]!"
    for %%G in ("!_tf[%%I]!") do set "_tdt[%%I]=%%~tG"
    set "_trn[%%I]=0"
    set "_tcur=!_tf[%%I]!"
    for /f %%c in ('find /c "all :pt_" ^< "%%_tcur%%" 2^>nul') do set "_trn[%%I]=%%c"
)
set "_tcur="
if "%_tn%"=="0" (
    echo  No undo file for telemetry, maintenance or startup was found in:
    echo     !BACKUP_DIR!
    echo.
    echo  Privacy, the Leftover check and the startup manager each write one before a change.
    call :Pause
    goto MenuBackups
)
echo  Telemetry backups, oldest first. Of each kind - Windows ^(Telemetry_^), diagnostics
echo  ^(Telemetry_diag_^) and NVIDIA ^(Telemetry_nvidia_^) - the oldest is from before sincript's
echo  first change. Maintenance_ undoes a Leftover fix. Startup_ puts a task back:
for /l %%I in (1,1,%_tn%) do set "_tls[%%I]=!_tnm[%%I]!   !_tdt[%%I]!   restores !_trn[%%I]!"
set "_lpArr=_tls" & set "_lpN=%_tn%" & set "_lpFrom=1"
call :ListPage
echo     0.  Back
echo ==================================================================================================

:RestoreTelemetryBackup_ask
set "sel="
call :Pick
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto RestoreTelemetryBackup_ask
if "!sel!"=="0" goto MenuBackups
if /i "!sel!"=="M" goto _rtbMore
set "_tfile=" & set "_tcnt="
for /l %%I in (1,1,%_tn%) do if "!sel!"=="%%I" set "_tfile=!_tf[%%I]!" & set "_tcnt=!_trn[%%I]!"
if not defined _tfile goto RestoreTelemetryBackup_ask
if "!_tcnt!"=="0" (
    echo.
    echo [i] That file restores nothing: everything in it was already disabled when it was written.
    echo     Pick an older one, or put the services back in services.msc and the tasks in Task Scheduler.
    goto RestoreTelemetryBackup_ask
)
echo.
echo  About to run:
echo     !_tfile!
set "_cc="
set "_askQ=Proceed? (Y/N): "
call :Ask _cc
if /i not "!_cc!"=="Y" goto MenuBackups
rem  Leave _RUNTRACK clear: nothing here goes through :Run, and only :Summary would clear it.
set "_FAILS=0" & set "_RUNTRACK="
set "_LOGMSG=TELEMETRY revert from !_tfile!" & call :LogVar _LOGMSG
rem  Child cmd, not call, so a syntax error in the file cannot end sincript; /q skips its pause.
rem  /v:off: the file is written for plain expansion, not delayed. The child reads _tfile itself.
cmd /d /v:off /s /c ""%%_tfile%%" /q"
if errorlevel 1 (
    echo [WARN] The undo file reported a failure. Re-run it from an elevated prompt, or put the
    echo        services back in services.msc and the tasks back in Task Scheduler.
    set "_LOGMSG=FAIL: telemetry revert !_tfile!" & call :LogVar _LOGMSG
) else (
    echo [OK] The undo file ran without a failure - its own line above says what it restored.
    set "_LOGMSG=OK: telemetry revert !_tfile!" & call :LogVar _LOGMSG
)
echo.
call :Pause
goto MenuBackups

:_rtbMore
echo --------------------------------------------------------------------------------------------------
call :ListPage
echo     0.  Back
goto RestoreTelemetryBackup_ask

:ManageBackups
cls
call :Logo
echo =====================================  Manage backup folder  =====================================
echo  Everything this script backs up lives in one folder. Per-value .reg files and preset .json
echo  files are the precise undo data and are left untouched here; only the large full-registry
echo  exports, one pair per full registry backup, can be pruned - the newest pair is always kept.
echo ==================================================================================================
set "_cntAllReg=0"
for %%Z in ("!BACKUP_DIR!\*.reg") do set /a _cntAllReg+=1
set "_cntFull=0" & set "_kbFull=0"
for %%Z in ("!BACKUP_DIR!\FullReg_*.reg") do call :_mbAddFull "%%~zZ"
rem  Convert once, keeping a tenth of a MB, so small totals do not read as 0 MB.
set /a _mbW=_kbFull/1024
set /a _mbF=(_kbFull*10/1024)%%10
set "_mbFull=!_mbW!.!_mbF!"
set "_cntWhole=0"
for %%Z in ("!BACKUP_DIR!\NetReset_*.reg" "!BACKUP_DIR!\*_Environment_*.reg") do set /a _cntWhole+=1
set /a _cntVal=_cntAllReg-_cntFull-_cntWhole
if !_cntVal! lss 0 set "_cntVal=0"
set "_cntJson=0"
for %%Z in ("!BACKUP_DIR!\Preset_*.json") do set /a _cntJson+=1
set "_cntBat=0"
for %%Z in ("!BACKUP_DIR!\PowerPlan_*.bat" "!BACKUP_DIR!\Telemetry_*.bat" "!BACKUP_DIR!\Maintenance_*.bat" "!BACKUP_DIR!\Startup_*.bat" "!BACKUP_DIR!\Services_*.bat" "!BACKUP_DIR!\Registry_undo.bat") do set /a _cntBat+=1
set "_cntHosts=0"
for %%Z in ("!BACKUP_DIR!\hosts_*.bak") do set /a _cntHosts+=1
set "_cntSteam=0"
for %%Z in ("!BACKUP_DIR!\Steam_localconfig_*.vdf") do set /a _cntSteam+=1
set "_cntLog=0"
for %%Z in ("!BACKUP_DIR!\PerfTweaks_*.log") do set /a _cntLog+=1
set "_cntCrash=0"
for %%Z in ("!BACKUP_DIR!\CrashReport_*.txt" "!BACKUP_DIR!\Leftovers_*.txt" "!BACKUP_DIR!\Screen_*.txt") do set /a _cntCrash+=1
echo  Folder:  !BACKUP_DIR!
if exist "!LOGFILE!" (echo  Log now: !LOGFILE!) else (echo  Log now: none - no log file could be written this session)
echo --------------------------------------------------------------------------------------------------
echo   Per-value .reg backups ^(single-value undo^) : !_cntVal!
echo   Whole-key exports ^(network reset, PATH^)     : !_cntWhole!
echo   Full registry exports  ^(HKLM/HKCU^)         : !_cntFull!   ^(~!_mbFull! MB^)
echo   Preset backups ^(.json^)                     : !_cntJson!
echo   Undo scripts ^(.bat: power/svc/task/pol^)    : !_cntBat!
echo   hosts ^(.bak^) / Steam settings ^(.vdf^)       : !_cntHosts! / !_cntSteam!
echo   Logs ^(.log^) / Saved reports ^(.txt^)         : !_cntLog! / !_cntCrash!
echo ==================================================================================================
set "_c="
set "_askQ=Open this folder in Explorer now? (Y/N): "
call :Ask _c
if /i "!_c!"=="Y" start "" "!BACKUP_DIR!"
if !_cntFull! leq 2 goto _mbDone
echo.
echo  You have !_cntFull! full registry exports ^(~!_mbFull! MB^). Pruning keeps only the newest
echo  of each hive. An older one may be the only copy of values from before later changes -
echo  keep it if you may want those back.
set "_c2="
set "_askQ=Delete the older full exports, keeping the newest of each hive? (Y/N): "
call :Ask _c2
if /i not "!_c2!"=="Y" goto _mbDone
set "_keepL=0" & set "_keepU=0" & set "_keepO=0" & set "_delN=0" & set "_delFail=0"
for /f "delims=" %%F in ('dir /b /a-d /o-d "%%BACKUP_DIR%%\FullReg_*.reg" 2^>nul') do call :_mbPrune "%%F"
call :Log "MANAGE pruned !_delN! old full registry exports, !_delFail! could not be deleted"
if "!_delFail!"=="0" echo  [OK] Deleted !_delN! older full export^(s^); kept the newest HKLM and HKCU export.
if not "!_delFail!"=="0" echo  [WARN] Deleted !_delN! older full export^(s^), but !_delFail! could not be deleted - in use or read-only.

:_mbDone
echo.
call :Pause
goto MenuBackups

:_mbAddFull
rem  %1 = file size in bytes of one full export; updates the running count + KB total.
rem  Sums KB: bytes overflow set /a and per-file MB drops small files.
rem  Size goes via a variable: set /a caps an oversized variable but errors on a literal.
set /a _cntFull+=1
set "_fsz=%~1"
if not defined _fsz set "_fsz=0"
set /a _kbFull+=_fsz/1024
goto :eof

:_mbPrune
rem  %1 = bare filename, caller feeds them newest-first.
rem  Keep the newest per hive. Flat gotos: a closing paren in the name would end a block early.
set "_prN=%~1"
if /i not "!_prN:FullReg_HKLM_=!"=="!_prN!" goto _mbPruneHKLM
if /i not "!_prN:FullReg_HKCU_=!"=="!_prN!" goto _mbPruneHKCU
if !_keepO! geq 2 goto _mbPruneDel
set /a _keepO+=1
goto :eof

:_mbPruneHKLM
if !_keepL! geq 1 goto _mbPruneDel
set /a _keepL+=1
goto :eof

:_mbPruneHKCU
if !_keepU! geq 1 goto _mbPruneDel
set /a _keepU+=1
goto :eof

:_mbPruneDel
del /f /q "!BACKUP_DIR!\!_prN!" >nul 2>&1
rem  Count a file as deleted only if it is gone; del sets no useful exit code here.
if not exist "!BACKUP_DIR!\!_prN!" set /a _delN+=1
if exist "!BACKUP_DIR!\!_prN!" set /a _delFail+=1
goto :eof
rem =====================================================================================
rem  JSON value backup (called by SafeRegAdd when a preset is being applied)
rem =====================================================================================
:BackupValueJson
rem  Appends ONE JSON object (the value's prior state) to !PRESET_JSON_TMP!; exit 1 when it did not
rem  land (the file did not grow), so the caller refuses the write as it does without a .reg backup.
rem  Exit 2, with nothing written, when the key or value name has letters outside ASCII: :PresetEnd
rem  writes the JSON as ASCII, so the record would name another key - what :_BakPrep refuses for a
rem  .reg. A prior value the JSON cannot hold is recorded as "restorable":false and named in _bkNo.
rem  Runs inside SafeRegAdd's setlocal, so !_key! !_val! !_ln! are in scope.
set "_bkNo=" & set "_naData=" & set "_rd=!_key!!_val!"
call :NonAsciiCheck
set "_rd="
if defined _naData exit /b 2
set "_jsz0=0" & set "_jsz1=0"
for %%F in ("!PRESET_JSON_TMP!") do set "_jsz0=%%~zF"
rem  One call down, so 2>nul also hides cmd's own error for a failed redirect.
call :_bvjWrite 2>nul
for %%F in ("!PRESET_JSON_TMP!") do set "_jsz1=%%~zF"
if not defined _jsz0 set "_jsz0=0"
if not defined _jsz1 set "_jsz1=0"
if !_jsz1! GTR !_jsz0! exit /b 0
exit /b 1

:_bvjWrite
set "_jk=!_key:\=\\!"
set "_jv=!_val:\=\\!"
if not defined _ln goto _bvjAbsent
set "_td=REG_!_ln:*REG_=!"
set "_rd="
for /f "tokens=1,*" %%a in ("!_td!") do ( set "_rt=%%a" & set "_rd=%%b" )
set "_naData="
if defined _rd call :NonAsciiCheck
if /i "!_rt!"=="REG_DWORD" goto _bvjDword
if /i "!_rt!"=="REG_SZ" goto _bvjSz
set "_bkNo=!_rt!"
>>"!PRESET_JSON_TMP!" echo {"key":"!_jk!","name":"!_jv!","present":true,"oldtype":"!_rt!","restorable":false}
goto :eof

:_bvjAbsent
>>"!PRESET_JSON_TMP!" echo {"key":"!_jk!","name":"!_jv!","present":false}
goto :eof

:_bvjDword
>>"!PRESET_JSON_TMP!" echo {"key":"!_jk!","name":"!_jv!","present":true,"oldtype":"REG_DWORD","olddata":"!_rd!"}
goto :eof

:_bvjSz
rem  Escape for JSON: backslash first, then quote. Guard on defined _rd: an empty REG_SZ leaves
rem  _rd undefined, and substitution would write the pattern itself, breaking the JSON.
if defined _naData (
    set "_bkNo=REG_SZ text outside ASCII"
    >>"!PRESET_JSON_TMP!" echo {"key":"!_jk!","name":"!_jv!","present":true,"oldtype":"REG_SZ","restorable":false}
    goto :eof
)
set "_sz="
if defined _rd set "_sz=!_rd:\=\\!"
if defined _rd set "_sz=!_sz:"=\"!"
>>"!PRESET_JSON_TMP!" echo {"key":"!_jk!","name":"!_jv!","present":true,"oldtype":"REG_SZ","olddata":"!_sz!"}
goto :eof
rem =====================================================================================
rem  PRIVACY: the two diagnostics services, asked on their own (PRIV-02)
rem =====================================================================================
:DoDiagSvcOff
rem  The Diagnostic Execution Service (diagsvc) and the Diagnostics Hub Standard Collector, which
rem  Visual Studio's Diagnostic Tools and profiler need. Both start only on demand, so this is
rem  completeness, not speed: asked on the Privacy screen, in no preset. Which ones are installed is
rem  decided once, here: only those are captured, into a Telemetry_diag_<n>.bat of their own that
rem  Backups & status > 7 runs, and only those are changed - none when that file could not be
rem  written, since an opt-in change has no reason to go ahead without its way back.
set "_dgsvc="
for %%s in (diagsvc diagnosticshub.standardcollector.service) do call :_dsvHas %%s
if not defined _dgsvc goto :eof
call :TelemetryBackup diag _dgsvc
if not "!_tldiag!"=="ok" goto _dsvNoUndo
for %%s in (!_dgsvc!) do call :_dsvOff %%s
goto :eof

:_dsvNoUndo
echo         [FAIL] Diagnostics services NOT disabled - no undo file could be written for them.
call :Log "FAIL: diagnostics services not changed - no undo file"
set "_SUMNOTE=One of them is the diagnostics services, left as they are - no undo file could be written."
set /a _FAILS+=1
goto :eof

:_dsvHas
rem  %1 = service name, added to _dgsvc when installed. An installed service's key holds a Type
rem  value; a tweak tool can leave a key with only Start behind, which sc cannot configure and an
rem  undo file must not "restore", so that one counts as not installed: neither captured nor changed.
set "_dsvt="
for /f "tokens=1,2" %%a in ('reg query "HKLM\SYSTEM\CurrentControlSet\Services\%~1" /v Type 2^>nul') do if /i "%%a"=="Type" set "_dsvt=%%b"
if not defined _dsvt echo   [SKIP] %~1 is not installed on this PC.
if not defined _dsvt goto :eof
if defined _dgsvc set "_dgsvc=!_dgsvc! %~1"
if not defined _dgsvc set "_dgsvc=%~1"
goto :eof

:_dsvOff
rem  %1 = an installed service (:_dsvHas). sc config is the change and counts elevated too
rem  (:RunMust); sc stop exits 1062 for a service that is not running, so it goes through :Run.
call :RunMust "sc config %~1 start= disabled"
call :Run "sc stop %~1"
goto :eof
rem =====================================================================================
rem  SUBMENU: Steam (Apps & files > 5) - SteamLight, client settings, web-view switches
rem =====================================================================================
:MenuSteam
cls
call :Logo
echo !_cAccent!!_lIn!!_ruleH:~0,3!!_lOut! !_cEm!STEAM !_cAccent!!_lIn!!_ruleH:~0,88!!_lOut!!_cReset!
call :Tip apps
echo  2 to 4 change Steam's own settings, so Steam must be closed for them ^(tray icon ^> Exit^).
echo    !_cAccent! 1.!_cReset!  !_cEm!Install SteamLight!_cReset!             lightweight Steam launcher + desktop shortcut!_cReset!
echo    !_cAccent! 2.!_cReset!  !_cEm!Steam client settings!_cReset!          per account: library, overlay, Remote Play, friends!_cReset!
echo    !_cAccent! 3.!_cReset!  !_cEm!Steam web-view switches!_cReset!        smooth scrolling; GPU web views, video decoding!_cReset!
echo    !_cAccent! 4.!_cReset!  !_cEm!Restore Steam client settings!_cReset!  put back a copy of an account's settings file!_cReset!
echo    !_cAccent! 0.!_cReset!  !_cEm!Back!_cReset!
if defined _PK if not defined _PKWAIT if not exist "!_PKDIR!\ready" set "_PK="
if not defined _PK if defined _ruleBtyped set "_ruleB=!_ruleBtyped!"
echo !_ruleB!

:MenuSteam_ask
set "sel="
if defined _AN call :AnimGo
call :Pick
if defined _AN call :AnimStop
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto MenuSteam_ask
if "!sel!"=="1" goto SteamLight
if "!sel!"=="2" goto SteamSettings
if "!sel!"=="3" goto SteamWebView
if "!sel!"=="4" goto SteamRestore
if "!sel!"=="0" goto MenuApps
goto MenuSteam
rem =====================================================================================
rem  ACTION: Steam client settings (per Steam account: its localconfig.vdf, copied first)
rem =====================================================================================
:SteamSettings
cls
call :Logo
echo ====================================  Steam client settings  =====================================
echo  Per Steam account on this PC: a lighter library, and the overlay, Remote Play and the friends
echo  sign-in turned off if you choose. They make the Steam client itself lighter; they do not raise
echo  frame rates in games. One question per setting, default No; one already as wanted is skipped.
echo  The account's localconfig.vdf is copied first: once beside it, never overwritten later, and on
echo  every run to the backup folder. Steam menu option 4 puts a copy back.
echo ==================================================================================================
call :FindSteamDir
if errorlevel 1 goto MenuSteam
call :SteamClosed
if errorlevel 1 goto MenuSteam
call :_stmLoad
if "!_stmcnt!"=="0" (
    echo [ERROR] The list of Steam settings is missing from this copy of sincript - nothing was changed.
    call :Pause
    goto MenuSteam
)
call :SteamPickAccount
set "_stmpk=!errorlevel!"
if "!_stmpk!"=="2" goto ExitScript
if not "!_stmpk!"=="0" goto MenuSteam
echo.
echo  Steam account !_stmid! - each setting as its settings file holds it now:
set "_stmres=!TEMP!\pt_steamvdf_!RANDOM!!RANDOM!.txt"
del "!_stmres!" >nul 2>&1
call :SteamVdfWorker read
set "_stmrn=0" & set "_stmerr="
if exist "!_stmres!" for /f "usebackq tokens=1-3" %%a in ("!_stmres!") do (
    if "%%a"=="R" set /a _stmrn+=1
    if "%%a"=="R" set "_stmv[%%b]=%%c"
    if "%%a"=="E" set "_stmerr=%%b"
)
del "!_stmres!" >nul 2>&1
if "!_stmrn!"=="!_stmcnt!" goto _stmAskAll
call :_stmWhy
echo [ERROR] Account !_stmid!'s settings file could not be read: !_stmwhy!.
echo         Nothing was changed.
set "_LOGMSG=FAIL: Steam settings read, account !_stmid! - !_stmwhy!" & call :LogVar _LOGMSG
call :Pause
goto MenuSteam

:_stmAskAll
set "_stmset=" & set "_stmyes=0"
for /l %%i in (1,1,!_stmcnt!) do call :_stmAsk %%i
echo.
if "!_stmyes!"=="0" (
    echo   Nothing was changed.
    call :Pause
    goto MenuSteam
)
rem  Steam may have been started while the questions waited.
call :SteamClosed
if errorlevel 1 goto MenuSteam
call :SteamVdfBackup
if errorlevel 1 (
    echo [ERROR] No copy of account !_stmid!'s settings file could be written, beside it or in the
    echo         backup folder - aborting, so it is not changed without one. Nothing was changed.
    call :Log "ABORT: Steam settings - no copy of localconfig.vdf landed"
    call :Pause
    goto MenuSteam
)
rem  Name only a copy that is there: the one beside the file can fail while this run's copy lands.
if exist "!_stmpr!" echo   [i] The copy kept beside it: !_stmpr!
if not exist "!_stmpr!" echo   [WARN] No copy could be kept beside it - this run's copy in the backup folder is the only one.
if defined _stmsnap echo   [i] This run's copy: !_stmsnap!
set "_FAILS=0" & set "_RUNTRACK=1"
set "_stmset=!_stmset:~1!"
set "_stmres=!TEMP!\pt_steamvdf_!RANDOM!!RANDOM!.txt"
del "!_stmres!" >nul 2>&1
call :SteamVdfWorker write
set "_stmk=" & set "_stmval="
if exist "!_stmres!" for /f "usebackq tokens=1,2" %%a in ("!_stmres!") do set "_stmk=%%a" & set "_stmval=%%b"
del "!_stmres!" >nul 2>&1
if "!_stmk!"=="W" goto _stmWritten
if "!_stmk!"=="A" goto _stmAlready
set "_stmerr=!_stmval!"
call :_stmWhy
echo   [FAIL] Account !_stmid!'s settings were not changed as asked: !_stmwhy!.
set /a _FAILS+=1
set "_LOGMSG=FAIL: Steam settings write, account !_stmid! - !_stmwhy!" & call :LogVar _LOGMSG
goto _stmDone

:_stmAlready
rem  The file changed between the read and the write: nothing was attempted, so no [OK] either.
echo   [SKIP] The file already held every value chosen - nothing was written.
call :Log "STEAM settings: already as chosen, nothing written"
set "_RUNTRACK="
call :Pause
goto MenuSteam

:_stmWritten
echo   [i] !_stmval! setting^(s^) written to account !_stmid!'s localconfig.vdf, then read back.
set "_LOGMSG=STEAM settings: !_stmval! written for account !_stmid! to !_stmf!" & call :LogVar _LOGMSG

:_stmDone
rem  Set right before :Summary, which clears it: its own note on a [WARN] speaks of registry keys.
set "_SUMNOTE=This is Steam's settings file, not the registry: the [FAIL] above names the reason."
call :Summary "Steam client settings changed for account !_stmid!"
if "!_FAILS!"=="0" echo      Start Steam again to use them.
call :Pause
goto MenuSteam

:_stmAsk
rem  Arg 1 = a ::STEAMCFG~ row. Shows that setting as the chosen account's file holds it and asks only
rem  when it is not as wanted yet; a Y adds "path=value" to _stmset for the writer. Anything but Y is No.
set "_stmcv=!_stmv[%~1]!"
set "_stmev=!_stmcv!"
if "!_stmcv!"=="-" set "_stmev=!_stmd[%~1]!"
set "_stmw=off"
if "!_stmev!"=="1" set "_stmw=on"
if "!_stmcv!"=="-" set "_stmw=!_stmw!, Steam's default - the file does not set it"
if "!_stmcv!"=="?" goto _stmaOdd
if "!_stmev!"=="!_stmt[%~1]!" goto _stmaSkip
echo.
echo   !_stml[%~1]!: now !_stmw!
if not "!_stmnt[%~1]!"=="-" echo   !_stmnt[%~1]!
set "_stmans="
set "_askQ=  !_stmq[%~1]!? (Y/N): "
call :Ask _stmans
if /i not "!_stmans!"=="Y" goto :eof
set "_stmset=!_stmset!|!_stmp[%~1]!=!_stmt[%~1]!"
set /a _stmyes+=1
goto :eof

:_stmaSkip
echo   [SKIP] !_stml[%~1]!: already !_stmw!.
goto :eof

:_stmaOdd
echo   [SKIP] !_stml[%~1]!: the file holds a value sincript does not know - left as it is.
goto :eof

:_stmLoad
rem  The ::STEAMCFG~ rows at the end of this file, one per setting: its key path in localconfig.vdf, the
rem  value asked for, Steam's default when the key is absent, a label, the question, and a note shown
rem  before it (- for none). Into _stmp _stmt _stmd _stml _stmq _stmnt [1..n], n into _stmcnt, and the
rem  paths, | between, into _stmkeys for the reader. Read like :_tipLoad, as redirected input.
set "_stmcnt=0" & set "_stmkeys="
for /f "tokens=2-7 delims=~" %%a in ('^(findstr /b /c:"::STEAMCFG~" ^<"%%_SELFPATH%%"^) 2^>nul') do (
    set /a _stmcnt+=1
    set "_stmp[!_stmcnt!]=%%a"
    set "_stmt[!_stmcnt!]=%%b"
    set "_stmd[!_stmcnt!]=%%c"
    set "_stml[!_stmcnt!]=%%d"
    set "_stmq[!_stmcnt!]=%%e"
    set "_stmnt[!_stmcnt!]=%%f"
    set "_stmkeys=!_stmkeys!|%%a"
)
if defined _stmkeys set "_stmkeys=!_stmkeys:~1!"
goto :eof

:SteamPickAccount
rem  Lists the Steam accounts that have a localconfig.vdf, the most recently used first, and sets _stmid
rem  and _stmf for the one picked, with no question when there is one. Returns 0 = picked, 1 = none or
rem  Back (any reason printed and held), 2 = input closed: the caller goes to :ExitScript. A called
rem  routine never jumps to a menu itself.
set "_stmid=" & set "_stmf="
set "_stmres=!TEMP!\pt_steamvdf_!RANDOM!!RANDOM!.txt"
del "!_stmres!" >nul 2>&1
call :SteamVdfWorker list
set "_stmacc=0" & set "_stmnone=" & set "_stmerr="
if exist "!_stmres!" for /f "usebackq tokens=1-4" %%a in ("!_stmres!") do (
    if "%%a"=="N" set "_stmnone=1"
    if "%%a"=="E" set "_stmerr=%%b"
    if "%%a"=="L" set /a _stmacc+=1
    if "%%a"=="L" set "_stmac[!_stmacc!]=%%b" & set "_stmacd[!_stmacc!]=%%c %%d"
)
del "!_stmres!" >nul 2>&1
if "!_stmacc!"=="0" if "!_stmerr!"=="read" (
    echo [ERROR] The Steam accounts could not be listed - this folder could not be read:
    echo         "!_STEAMDIR!\userdata"
    call :Pause
    exit /b 1
)
if "!_stmacc!"=="0" if not defined _stmnone (
    echo [ERROR] The Steam accounts could not be listed ^(PowerShell blocked or unavailable^).
    call :Pause
    exit /b 1
)
if "!_stmacc!"=="0" (
    echo [i] No Steam account has signed in on this PC yet, so there is nothing to change here.
    call :Pause
    exit /b 1
)
set "_stmid=!_stmac[1]!"
if "!_stmacc!"=="1" goto _stmPicked
echo.
echo  Steam accounts on this PC, the most recently used first ^(the number is the account's folder^):
for /l %%I in (1,1,!_stmacc!) do echo     %%I.  Account !_stmac[%%I]!   settings last saved !_stmacd[%%I]!
echo     0.  Back

:_stmPick
set "sel="
call :Pick
if not defined sel call :NoInput || exit /b 2
if not defined sel goto _stmPick
if "!sel!"=="0" exit /b 1
set "_stmid="
for /l %%I in (1,1,!_stmacc!) do if "!sel!"=="%%I" set "_stmid=!_stmac[%%I]!"
if not defined _stmid goto _stmPick

:_stmPicked
set "_stmf=!_STEAMDIR!\userdata\!_stmid!\config\localconfig.vdf"
exit /b 0

:SteamVdfBackup
rem  In: _stmf, _stmid. Copies the account's localconfig.vdf before a change, twice: beside it, once
rem  (localconfig.vdf.sincript.bak, the state before sincript's first change - a later run must never
rem  copy its own change over that one), and on every run to the backup folder under a name no other
rem  file has. Either is enough, as for hosts: the one beside the file is the better undo. A copy that
rem  failed is removed, so a half-written file is never taken for one. Out: _stmpr, _stmsnap, each empty
rem  when that copy is not there, so the screen and the log name only a copy that is. Returns 1 when
rem  neither copy is there.
set "_stmpr=!_stmf!.sincript.bak"
set "_stmbk=0"
if not exist "!_stmpr!" copy /y "!_stmf!" "!_stmpr!" >nul 2>&1 || del /f /q "!_stmpr!" >nul 2>&1
if exist "!_stmpr!" set "_stmbk=1"
if not exist "!_stmpr!" set "_stmpr="
set "_fnT=!BACKUP_DIR!\Steam_localconfig_!_stmid!_?.vdf" & call :FreshName _stmsnap
copy /y "!_stmf!" "!_stmsnap!" >nul 2>&1 || (del /f /q "!_stmsnap!" >nul 2>&1 & set "_stmsnap=")
if defined _stmsnap set "_stmbk=1"
if "!_stmbk!"=="0" exit /b 1
set "_LOGMSG=STEAM settings copies: !_stmpr! / !_stmsnap!" & call :LogVar _LOGMSG
exit /b 0

:_stmWhy
rem  _stmerr, the worker's reason, into words in _stmwhy. No answer at all is a failure as well.
set "_stmwhy=the settings worker gave no answer - PowerShell blocked or unavailable"
if "!_stmerr!"=="read" set "_stmwhy=the file could not be read"
if "!_stmerr!"=="enc" set "_stmwhy=it is not plain UTF-8 text, so it is left exactly as it is"
if "!_stmerr!"=="shape" set "_stmwhy=it is not laid out the way Steam writes it, so it is left exactly as it is"
if "!_stmerr!"=="busy" set "_stmwhy=Steam was started meanwhile - exit it, then run this again"
if "!_stmerr!"=="io" set "_stmwhy=the new file could not be put in place - read-only, or held by another program"
if "!_stmerr!"=="verify" set "_stmwhy=the file could not be read back, or did not hold the new values - option 4 puts a copy back"
goto :eof
rem =====================================================================================
rem  ACTION: Steam web-view switches (HKCU\Software\Valve\Steam, each value backed up)
rem =====================================================================================
:SteamWebView
cls
call :Logo
echo ===================================  Steam web-view switches  ====================================
echo  Steam draws its store, library and community pages in a built-in browser. Smooth scrolling off
echo  makes those pages scroll in steps instead of gliding, which saves a little drawing work.
echo  GPU-accelerated web views and hardware video decoding are only shown: turning them off moves
echo  work onto the CPU, so sincript offers nothing but to turn them back on when they are off.
echo  This Windows account's values ^(HKCU^), each backed up as a .reg file first.
echo ==================================================================================================
reg query "HKCU\Software\Valve\Steam" >nul 2>&1
if errorlevel 1 (
    echo [i] Steam has not run under this Windows account, so it has no web-view settings here.
    call :Pause
    goto MenuSteam
)
call :SteamClosed
if errorlevel 1 goto MenuSteam
call :_stwRead SmoothScrollWebViews _stwss
call :_stwRead GPUAccelWebViewsV3 _stwgpu
call :_stwRead H264HWAccel _stwh264
call :_stwWord _stwss
echo   Smooth scrolling in web pages:     !_stww!
call :_stwWord _stwgpu
echo   GPU-accelerated web views:         !_stww!
call :_stwWord _stwh264
echo   Hardware video decoding:           !_stww!
echo.
set "_FAILS=0" & set "_RUNTRACK=1"
set "_stwn=0" & set "_stwq2="
if "!_stwss!"=="0x0" echo   [SKIP] Smooth scrolling is already off.
if "!_stwss!"=="?" echo   [SKIP] Smooth scrolling is set, but not as a number - left as it is.
set "_stwq1="
if not "!_stwss!"=="0x0" if not "!_stwss!"=="?" set "_askQ=Turn off smooth scrolling in Steam's web views? (Y/N): " & call :Ask _stwq1
if /i "!_stwq1!"=="Y" call :SafeRegAdd "HKCU\Software\Valve\Steam" "SmoothScrollWebViews" REG_DWORD 0 "Steam web views: smooth scrolling off"
if /i "!_stwq1!"=="Y" set /a _stwn+=1
if not "!_stwgpu!"=="0x0" goto _stwH264
echo.
echo   GPU-accelerated web views are OFF: Steam draws its pages on the CPU, which can make it sluggish.
set "_stwq2="
set "_askQ=Turn GPU-accelerated web views back on? (Y/N): "
call :Ask _stwq2
if /i "!_stwq2!"=="Y" call :SafeRegAdd "HKCU\Software\Valve\Steam" "GPUAccelWebViewsV3" REG_DWORD 1 "Steam web views: GPU acceleration back on"
if /i "!_stwq2!"=="Y" set /a _stwn+=1

:_stwH264
if not "!_stwh264!"=="0x0" goto _stwEnd
echo.
echo   Hardware video decoding is OFF: videos in Steam are decoded on the CPU.
if "!_stwgpu!"=="0x0" if /i not "!_stwq2!"=="Y" echo   It works only while GPU-accelerated web views are on.
set "_stwq3="
set "_askQ=Turn hardware video decoding back on? (Y/N): "
call :Ask _stwq3
if /i "!_stwq3!"=="Y" call :SafeRegAdd "HKCU\Software\Valve\Steam" "H264HWAccel" REG_DWORD 1 "Steam web views: hardware video decoding back on"
if /i "!_stwq3!"=="Y" set /a _stwn+=1

:_stwEnd
echo.
if "!_stwn!"=="0" (
    echo   Nothing was changed.
    set "_RUNTRACK="
    call :Pause
    goto MenuSteam
)
call :Summary "Steam web-view switches written"
if "!_FAILS!"=="0" echo      Start Steam again to use them. Each value's .reg backup undoes it: Backups ^& status ^> 5.
call :Pause
goto MenuSteam

:_stwRead
rem  %1 = a value name under HKCU\Software\Valve\Steam, %2 = the variable to set: its REG_DWORD data
rem  (0x0, 0x1, ...), - when absent, ? for another type - a type-blind read takes a REG_SZ 0x1 for a DWORD.
set "%~2=-"
for /f "tokens=1-3" %%a in ('reg query "HKCU\Software\Valve\Steam" /v %~1 2^>nul') do if /i "%%a"=="%~1" set "%~2=?" & if /i "%%b"=="REG_DWORD" set "%~2=%%c"
goto :eof

:_stwWord
rem  %1 = the NAME of a variable :_stwRead set; the words for it into _stww.
set "_stww=!%~1!"
if "!_stww!"=="0x0" set "_stww=off"
if "!_stww!"=="0x1" set "_stww=on"
if "!_stww!"=="-" set "_stww=not set - Steam's default"
if "!_stww!"=="?" set "_stww=set, but not as a number - left alone"
goto :eof
rem =====================================================================================
rem  ACTION: Restore Steam client settings (a copy of one account's localconfig.vdf)
rem =====================================================================================
:SteamRestore
set "_stbre="

:_stbHead
cls
call :Logo
echo ================================  Restore Steam client settings  =================================
echo  Puts back a copy of one Steam account's localconfig.vdf that Steam client settings made before
echo  changing it. A copy is the WHOLE file as it was then: what Steam saved in it since - per-game
echo  launch options, library and chat preferences - goes back to that day too. The copy kept beside
echo  the file holds the state before sincript's first change; the backup folder holds one per run.
echo  The file it replaces is copied to the backup folder first. Steam must be closed.
echo ==================================================================================================
if defined _stbre goto _stbCopies
call :FindSteamDir
if errorlevel 1 goto MenuSteam
call :SteamClosed
if errorlevel 1 goto MenuSteam
call :SteamPickAccount
set "_stmpk=!errorlevel!"
if "!_stmpk!"=="2" goto ExitScript
if not "!_stmpk!"=="0" goto MenuSteam
rem  More than one account: their rows stand above, and the click helper would take one of them for a copy at
rem  the pick below (R4). The screen is drawn again first, without them.
set "_stbre=1"
if not "!_stmacc!"=="1" goto _stbHead

:_stbCopies
rem  The copies, the one beside the file first (the state before sincript's first change), then the
rem  backup folder's oldest first by creation time - copy keeps the last-write time - since the newest
rem  is the state this script's own last change left. The names go through a file and come back with
rem  set /p, which keeps a "!" and every "^" (a name copied through a FOR variable under delayed
rem  expansion loses them). Each line shows the time Steam last saved that state.
set "_stbn=0"
set "_stbpr=!_stmf!.sincript.bak"
if exist "!_stbpr!" set "_stbn=1" & set "_stbf[1]=!_stbpr!"
if exist "!_stbpr!" for %%G in ("!_stbpr!") do set "_stbls[1]=the copy kept beside the file   %%~tG"
set "_stblist=!TEMP!\pt_rlist_!RANDOM!!RANDOM!.txt"
for %%o in ("!_stblist!") do (
    setlocal DisableDelayedExpansion
    type nul >"%%~o"
    for /f "delims=" %%F in ('dir /b /a-d /od /tc "%%BACKUP_DIR%%\Steam_localconfig_%%_stmid%%_*.vdf" 2^>nul') do >>"%%~o" echo(%%F
    endlocal
)
set "_stbk=0"
for /f %%n in ('find /c /v "" ^< "%%_stblist%%" 2^>nul') do set "_stbk=%%n"
<"!_stblist!" (for /l %%I in (1,1,!_stbk!) do set "_stbnm[%%I]=" & set /p "_stbnm[%%I]=")
del "!_stblist!" >nul 2>&1
for /l %%I in (1,1,!_stbk!) do (
    set /a _stbn+=1
    set "_stbf[!_stbn!]=!BACKUP_DIR!\!_stbnm[%%I]!"
    for %%G in ("!BACKUP_DIR!\!_stbnm[%%I]!") do set "_stbls[!_stbn!]=!_stbnm[%%I]!   %%~tG"
)
if "!_stbn!"=="0" (
    echo [i] There is no copy of account !_stmid!'s settings file yet: Steam client settings makes one
    echo     before its first change.
    call :Pause
    goto MenuSteam
)
echo.
echo  Copies of account !_stmid!'s settings file - the one kept beside it first, then oldest first:
set "_lpArr=_stbls" & set "_lpN=!_stbn!" & set "_lpFrom=1"
call :ListPage
echo     0.  Back
echo ==================================================================================================

:_stbPick
set "sel="
call :Pick
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto _stbPick
if "!sel!"=="0" goto MenuSteam
if /i "!sel!"=="M" goto _stbMore
set "_stbsrc="
for /l %%I in (1,1,!_stbn!) do if "!sel!"=="%%I" set "_stbsrc=!_stbf[%%I]!"
if not defined _stbsrc goto _stbPick
echo.
echo  About to put back:  !_stbsrc!
echo  It replaces that account's whole settings file, which is copied to the backup folder first.
set "_c="
set "_askQ=Put this copy back? (Y/N): "
call :Ask _c
if /i not "!_c!"=="Y" goto MenuSteam
rem  Steam may have been started while the list waited.
call :SteamClosed
if errorlevel 1 goto MenuSteam
set "_FAILS=0" & set "_RUNTRACK=1"
call :SteamPutBack
set "_stbrc=!errorlevel!"
if "!_stbrc!"=="1" (
    echo [ERROR] The current settings file could not be copied to the backup folder first - aborting,
    echo         so it is not overwritten without a copy. Nothing was changed.
    call :Log "ABORT: Steam restore - no copy of the current localconfig.vdf landed"
    set "_RUNTRACK="
    call :Pause
    goto MenuSteam
)
if "!_stbrc!"=="2" echo   [FAIL] The copy could not be put in place ^(a read-only file, or held by another program^).
if "!_stbrc!"=="2" set /a _FAILS+=1
rem  A put-back that failed replaced nothing: the saved file is then named as the state before.
if "!_stbrc!"=="0" echo   [i] The file it replaced is saved as !_stbsnap!
if "!_stbrc!"=="2" echo   [i] The settings file as it was before is saved as !_stbsnap!
set "_LOGMSG=STEAM restore, account !_stmid!: !_stbsrc! - exit !_stbrc!, the file as it was before in !_stbsnap!" & call :LogVar _LOGMSG
set "_SUMNOTE=This is Steam's settings file, not the registry: the [FAIL] above names the reason."
call :Summary "Account !_stmid!'s Steam settings put back from the copy"
if "!_FAILS!"=="0" echo      Start Steam again to use them.
call :Pause
goto MenuSteam

:_stbMore
echo --------------------------------------------------------------------------------------------------
call :ListPage
echo     0.  Back
goto _stbPick

:SteamPutBack
rem  In: _stbsrc (the copy), _stmf (the account's localconfig.vdf), _stmid. The live file is copied to the
rem  backup folder first, as Restore hosts does, so what Steam saved since survives in that copy; a
rem  failed copy is removed and the restore refused. The copy over the live file is compared byte for
rem  byte afterwards. Returns 0 = put back, 1 = refused, nothing changed, 2 = the copy did not land.
set "_fnT=!BACKUP_DIR!\Steam_localconfig_!_stmid!_?.vdf" & call :FreshName _stbsnap
copy /y "!_stmf!" "!_stbsnap!" >nul 2>&1 || (del /f /q "!_stbsnap!" >nul 2>&1 & set "_stbsnap=")
if not defined _stbsnap exit /b 1
copy /y "!_stbsrc!" "!_stmf!" >nul 2>&1
set "_stbrc=!errorlevel!"
if "!_stbrc!"=="0" fc /b "!_stbsrc!" "!_stmf!" >nul 2>&1 || set "_stbrc=1"
if not "!_stbrc!"=="0" exit /b 2
exit /b 0
rem =====================================================================================
rem  HELPERS: Steam
rem =====================================================================================
:FindSteamDir
rem  _STEAMDIR = the Steam install folder from the registry, machine-wide first, then per-user; shared
rem  by SteamLight and the Steam client settings. Returns 0 with steam.exe in it. Otherwise prints why,
rem  holds the message, and returns 1: the caller goes back to its menu.
set "_STEAMDIR="
rem  UTF-8 for the read: the pipe would turn letters outside the console code page into "?".
call :Utf8On
rem  Read with delayed expansion off, or a "!" in the folder is lost and another folder can match.
rem  The value comes back through a file: set /p takes it as it is.
set "PT_SLF=!TEMP!\PerfTweaks_steam_%RANDOM%%RANDOM%.txt"
del "!PT_SLF!" >nul 2>&1
for /f "delims=" %%o in ("!PT_SLF!") do (
    setlocal DisableDelayedExpansion
    for /f "tokens=2,*" %%a in ('reg query "HKLM\SOFTWARE\WOW6432Node\Valve\Steam" /v InstallPath 2^>nul ^| findstr /I "InstallPath"') do >"%%o" echo(%%b
    if not exist "%%o" for /f "tokens=2,*" %%a in ('reg query "HKLM\SOFTWARE\Valve\Steam" /v InstallPath 2^>nul ^| findstr /I "InstallPath"') do >"%%o" echo(%%b
    if not exist "%%o" for /f "tokens=2,*" %%a in ('reg query "HKCU\Software\Valve\Steam" /v SteamPath 2^>nul ^| findstr /I "SteamPath"') do >"%%o" echo(%%b
    endlocal
)
if exist "!PT_SLF!" set /p "_STEAMDIR=" <"!PT_SLF!"
del "!PT_SLF!" >nul 2>&1
set "PT_SLF="
call :Utf8Off
if defined _STEAMDIR set "_STEAMDIR=!_STEAMDIR:/=\!"
if not defined _STEAMDIR goto _fsdNone
if exist "!_STEAMDIR!\steam.exe" exit /b 0
echo [ERROR] Found a Steam path but no steam.exe there:
echo         "!_STEAMDIR!"
call :Pause
exit /b 1

:_fsdNone
echo [ERROR] Could not find Steam in the registry. Is Steam installed?
call :Pause
exit /b 1

:SteamClosed
rem  Steam holds localconfig.vdf and writes its settings back from memory while it runs, so a change
rem  made then is lost. Returns 0 when steam.exe is not running; else says why, holds it and returns 1.
rem  tasklist exits 0 whether or not a task matched and says "none" in the display language, so the
rem  image name in its CSV row is the test; no answer at all means nobody can tell, which refuses too.
set "_stmst=unknown"
set "_stmrf=!TEMP!\pt_steamrun_!RANDOM!!RANDOM!.txt"
tasklist /fi "imagename eq steam.exe" /fo csv /nh <nul >"!_stmrf!" 2>nul
set "_stmrc=!errorlevel!"
if "!_stmrc!"=="0" if exist "!_stmrf!" for %%z in ("!_stmrf!") do if %%~zz GTR 0 set "_stmst=closed"
if "!_stmst!"=="closed" (find /i "steam.exe" <"!_stmrf!") >nul 2>&1 && set "_stmst=running"
del "!_stmrf!" >nul 2>&1
if "!_stmst!"=="closed" exit /b 0
if "!_stmst!"=="running" echo   [SKIP] Steam is running. Exit it first ^(tray icon ^> Exit^), then run this again.
if "!_stmst!"=="unknown" echo [ERROR] Could not tell whether Steam is running ^(tasklist did not answer^) - nothing was changed.
call :Pause
exit /b 1

:SteamVdfWorker
rem  %1 = list, read or write. One PowerShell worker for Steam's localconfig.vdf, Valve's KeyValues text.
rem  list: the account folders under <Steam>\userdata that hold one, newest first - "L id date time",
rem  or "N" for none. read: the value of each _stmkeys path - "R n code", code 0, 1, - for absent or ?
rem  for anything else; the file also holds friends and sign-in data, so no value is ever printed.
rem  write: each _stmset path=value, replaced in place or inserted before its block's closing brace
rem  (blocks made when missing), with the file's own line endings and indent, everything else byte for
rem  byte - "W n" written, "A" already so. It refuses a file that is not UTF-8 or not shaped as Steam
rem  writes it, and refuses to write while steam.exe runs; it writes a temp file beside the original,
rem  checks it, swaps it in with File.Replace and reads it back. Failures: "E reason". Answer: _stmres.
set "PT_SV_MODE=%~1"
set "PT_SV_DIR=!_STEAMDIR!"
set "PT_SV_FILE=!_stmf!"
set "PT_SV_KEYS=!_stmkeys!"
set "PT_SV_SET=!_stmset!"
set "PT_SV_RES=!_stmres!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $q=[char]34; $tb=[string][char]9; $svtok=New-Object regex(('\G\s*('+$q+'(?:[^'+$q+'\\]|\\.)*'+$q+'|[{}]|//[^\n]*|\S)'),'Singleline'); $svskip=New-Object regex(('\G\{(?>'+$q+'(?:[^'+$q+'\\]|\\.)*'+$q+'|//[^\n]*|[^{}'+$q+'/]+|/|\{(?<d>)|\}(?<-d>))*(?(d)[^\s\S])\}'),'Singleline'); function SvAns($a){ [IO.File]::WriteAllLines($env:PT_SV_RES,[string[]]@($a)) }; function SvWant($ps){ $h=@{}; foreach($p in $ps){ $s=''; foreach($a in $p.Split('\')){ if($s.Length -gt 0){ $s+='\' }; $s+=$a.ToLowerInvariant(); $h[$s]=1 } }; return $h }; function SvParse($t,$wt){ $vl=@{}; $bk=@{}; $pre=New-Object Collections.Generic.List[string]; $cur=''; $pend=$null; $pos=0; while($true){ $mt=$svtok.Match($t,$pos); if(-not $mt.Success){ break }; $g=$mt.Groups[1]; $v=$g.Value; $pos=$mt.Index+$mt.Length; if($v.StartsWith('//')){ continue }; if($null -eq $pend){ if($v -eq '}'){ if($pre.Count -eq 0){ throw 'shape' }; if($wt.ContainsKey($cur)){ if(-not $bk.ContainsKey($cur)){ $bk[$cur]=New-Object Collections.Generic.List[int] }; $bk[$cur].Add($g.Index) }; $cur=$pre[$pre.Count-1]; $pre.RemoveAt($pre.Count-1); continue }; if($v.Length -lt 2 -or $v[0] -ne $q -or $v[$v.Length-1] -ne $q){ throw 'shape' }; $pend=$v.Substring(1,$v.Length-2).ToLowerInvariant(); continue }; if($v -eq '{'){ if($cur.Length -gt 0){ $np=$cur+'\'+$pend }else{ $np=$pend }; $pend=$null; if($wt.ContainsKey($np)){ $pre.Add($cur); $cur=$np; continue }; $sk=$svskip.Match($t,$g.Index); if(-not $sk.Success){ throw 'shape' }; $pos=$sk.Index+$sk.Length; continue }; if($v.Length -lt 2 -or $v[0] -ne $q -or $v[$v.Length-1] -ne $q){ throw 'shape' }; if($cur.Length -gt 0){ $fp=$cur+'\'+$pend }else{ $fp=$pend }; if($wt.ContainsKey($fp)){ if(-not $vl.ContainsKey($fp)){ $vl[$fp]=New-Object Collections.Generic.List[object] }; $vl[$fp].Add(@($g.Index,$g.Length,$v.Substring(1,$v.Length-2))) }; $pend=$null }; if($pre.Count -ne 0 -or $null -ne $pend){ throw 'shape' }; return @($vl,$bk) }; try{ $m=$env:PT_SV_MODE; if($m -eq 'list'){ $o=@(); try{ $ud=[IO.Path]::Combine($env:PT_SV_DIR,'userdata'); if([IO.Directory]::Exists($ud)){ foreach($dr in [IO.Directory]::GetDirectories($ud)){ $nm=[IO.Path]::GetFileName($dr); $lf=[IO.Path]::Combine($dr,'config','localconfig.vdf'); if($nm -match '\A[0-9]{1,10}\z' -and [IO.File]::Exists($lf)){ $o+=,(New-Object PSObject -Property @{I=$nm;T=[IO.File]::GetLastWriteTime($lf)}) } } } }catch{ throw 'read' }; if($o.Count -eq 0){ SvAns 'N'; exit 0 }; $ci=[Globalization.CultureInfo]::InvariantCulture; SvAns @($o | Sort-Object T -Descending | ForEach-Object { 'L '+$_.I+' '+$_.T.ToString('yyyy-MM-dd HH:mm',$ci) }); exit 0 }; $f=$env:PT_SV_FILE; try{ $b=[IO.File]::ReadAllBytes($f) }catch{ throw 'read' }; if($b.Length -eq 0){ throw 'read' }; $o0=0; $bom=($b.Length -ge 3 -and $b[0] -eq 239 -and $b[1] -eq 187 -and $b[2] -eq 191); if($bom){ $o0=3 }; $enc=New-Object Text.UTF8Encoding($false,$true); try{ $t=$enc.GetString($b,$o0,$b.Length-$o0) }catch{ throw 'enc' }; if([Convert]::ToBase64String($enc.GetBytes($t)) -cne [Convert]::ToBase64String($b,$o0,$b.Length-$o0)){ throw 'enc' }; if($m -eq 'read'){ $wt=SvWant @($env:PT_SV_KEYS -split '\|') }else{ $wt=SvWant @(@($env:PT_SV_SET -split '\|') | ForEach-Object { $_.Split('=')[0] }) }; $r=SvParse $t $wt; $vl=$r[0]; $bk=$r[1]; if($m -eq 'read'){ $out=@(); $i=0; foreach($p in ($env:PT_SV_KEYS -split '\|')){ $i++; $lp=$p.ToLowerInvariant(); $c='-'; if($vl.ContainsKey($lp)){ $c='?'; $e=$vl[$lp]; if($e.Count -eq 1 -and ($e[0][2] -ceq '0' -or $e[0][2] -ceq '1')){ $c=$e[0][2] } }; $out+=('R '+$i+' '+$c) }; SvAns $out; exit 0 }; if($m -ne 'write'){ throw 'shape' }; if(@(Get-Process -Name steam -ErrorAction SilentlyContinue).Count -gt 0){ throw 'busy' }; $ed=@(); $mk=@{}; $w=0; $i=0; foreach($e in ($env:PT_SV_SET -split '\|')){ $i++; $kv=$e.Split('='); $pt=$kv[0]; $val=$kv[1]; $lp=$pt.ToLowerInvariant(); if($vl.ContainsKey($lp)){ $oc=$vl[$lp]; if($oc.Count -ne 1){ throw 'shape' }; if($oc[0][2] -cne $val){ $ed+=,@($oc[0][0],$oc[0][1],($q+$val+$q),$i); $w++ }; continue }; $pa=$pt.Split('\'); $dp=$pa.Count-1; $hv=0; for($x=$dp;$x -ge 1;$x--){ if($bk.ContainsKey((($pa[0..($x-1)]) -join '\').ToLowerInvariant())){ $hv=$x; break } }; if($hv -lt 1){ throw 'shape' }; $bl=$bk[(($pa[0..($hv-1)]) -join '\').ToLowerInvariant()]; if($bl.Count -ne 1){ throw 'shape' }; for($x=$hv;$x -lt $dp;$x++){ $cp=(($pa[0..$x]) -join '\').ToLowerInvariant(); if($mk.ContainsKey($cp)){ throw 'shape' }; $mk[$cp]=1 }; $cb=$bl[0]; $ls=$t.LastIndexOf([char]10,$cb)+1; $ind=$t.Substring($ls,$cb-$ls); if($ind.Trim().Length -ne 0){ throw 'shape' }; $eol=[string][char]10; if($ls -ge 2 -and $t[$ls-2] -eq [char]13){ $eol=[string][char]13+[char]10 }; $s=''; for($x=$hv;$x -lt $dp;$x++){ $ix=$ind+($tb*($x-$hv+1)); $s+=$ix+$q+$pa[$x]+$q+$eol+$ix+'{'+$eol }; $s+=$ind+($tb*($dp-$hv+1))+$q+$pa[$dp]+$q+$tb+$tb+$q+$val+$q+$eol; for($x=$dp-1;$x -ge $hv;$x--){ $s+=$ind+($tb*($x-$hv+1))+'}'+$eol }; $ed+=,@($ls,0,$s,$i); $w++ }; if($w -eq 0){ SvAns 'A'; exit 3 }; $n2=$t; foreach($x in @($ed | Sort-Object @{Expression={$_[0]};Descending=$true},@{Expression={$_[3]};Descending=$true})){ $n2=$n2.Substring(0,$x[0])+$x[2]+$n2.Substring($x[0]+$x[1]) }; $vv=(SvParse $n2 $wt)[0]; foreach($e in ($env:PT_SV_SET -split '\|')){ $kv=$e.Split('='); $oc=$vv[$kv[0].ToLowerInvariant()]; if($null -eq $oc -or $oc.Count -ne 1 -or $oc[0][2] -cne $kv[1]){ throw 'verify' } }; $mo=New-Object IO.MemoryStream; if($bom){ $mo.Write([byte[]](239,187,191),0,3) }; $eb=$enc.GetBytes($n2); $mo.Write($eb,0,$eb.Length); $nb=$mo.ToArray(); $tmp=$f+'.sincript.tmp'; try{ [IO.File]::WriteAllBytes($tmp,$nb); [IO.File]::Replace($tmp,$f,[NullString]::Value) }catch{ try{ [IO.File]::Delete($tmp) }catch{}; throw 'io' }; $rb=$null; try{ $rb=[IO.File]::ReadAllBytes($f) }catch{ throw 'verify' }; if([Convert]::ToBase64String($rb) -cne [Convert]::ToBase64String($nb)){ throw 'verify' }; SvAns ('W '+$w); exit 0 }catch{ $em=[string]$_.Exception.Message; if(@('read','enc','shape','busy','io','verify') -notcontains $em){ $em='shape' }; try{ SvAns ('E '+$em) }catch{}; exit 1 }"
set "_stmwrc=%errorlevel%"
set "PT_SV_MODE=" & set "PT_SV_DIR=" & set "PT_SV_FILE=" & set "PT_SV_KEYS=" & set "PT_SV_SET=" & set "PT_SV_RES="
exit /b %_stmwrc%
rem =====================================================================================
rem  HELPER: clean one folder - never through a link, and only files past their age floor
rem =====================================================================================
:CleanWorker
rem  CLEAN-01. In, through the environment, so that a "%", "!" or "^" in a profile path reaches the
rem  worker as it is: PT_CL_ROOT = the folder, set from a variable by NAME, its root proven by
rem  :CleanRoot; PT_CL_AGE = days: a file goes only when its last write and its creation are both at
rem  least that old (0 = any age); PT_CL_MASK = file masks split by | (default *; PowerShell -like,
rem  so *.* wants a dot); PT_CL_NOREC=1 = that folder only; PT_CL_SKIP = folders directly in it to
rem  leave alone, split by |; PT_CL_HIDDEN=1 = hidden and system files too (without it they stay, as
rem  del without /a left them); PT_CL_DRYRUN=1 = count, delete nothing. Out: _cln files, _clb bytes,
rem  _clmb MB, _cll links removed, _clk in use or protected, _cly too new, _clu folders not
rem  readable; _clyoung and _clfail add up across calls; every PT_CL_* is cleared, so set them for
rem  each call. The cleanup runs elevated in folders Users can write (SystemRoot\Temp): a junction
rem  planted where a line names a sub-folder (Temp\CBS) made del delete another folder's files, and
rem  what del /s does with a link inside is not documented. So the worker never enters a link: a
rem  junction or symbolic link is removed as the link (any other reparse point - a compressed,
rem  deduplicated or cloud file - is a file, with its floor). Each folder is held as the current
rem  directory while it is listed and emptied, so neither it nor a folder above it can be renamed or
rem  swapped for a link meanwhile, and it is checked for a link before and after it is held. Files
rem  go first, then the folders it emptied, deepest first (with a mask, no folders), never the root.
rem  A root that is a link, a drive root, not a full path, or has a . or .. in it (C:\Windows\.. is
rem  C:\) is refused, here and in the worker. Always exit 0; [FAIL] and _FAILS only for no answer or
rem  no age.
set "_cln=0" & set "_clb=0" & set "_clmb=0.0" & set "_cll=0" & set "_clk=0" & set "_cly=0" & set "_clu=0"
if not defined PT_CL_ROOT goto _clwRoot
if "!PT_CL_ROOT:~2!"=="" goto _clwRoot
if "!PT_CL_ROOT:~2!"=="\" goto _clwRoot
rem  cmd's own full path of the folder must be the folder: a . or .. folds away there, a short 8.3
rem  name does not. It starts refused, so a value the for does not pass once (a wildcard) stays so.
set "_clnf=1"
for %%A in ("!PT_CL_ROOT!") do if /i "%%~fA"=="%%~A" set "_clnf="
if defined _clnf goto _clwRoot
rem  The age is checked without a pipe; eol=0 closes the semicolon hole.
set "_clbad="
if not defined PT_CL_AGE set "_clbad=1"
if defined PT_CL_AGE for /f "eol=0 delims=0123456789" %%x in ("!PT_CL_AGE!") do set "_clbad=1"
if defined PT_CL_AGE if not "!PT_CL_AGE:~4!"=="" set "_clbad=1"
if defined _clbad goto _clwBadAge
set "_cldesc=files"
if defined PT_CL_MASK if not "!PT_CL_MASK!"=="*" set "_cldesc=!PT_CL_MASK!"
if "!PT_CL_AGE!"=="0" set "_cldesc=!_cldesc!, any age"
if not "!PT_CL_AGE!"=="0" set "_cldesc=!_cldesc! !PT_CL_AGE!+ days old"
if "!PT_CL_HIDDEN!"=="1" set "_cldesc=!_cldesc!, hidden and system ones too"
if "!PT_CL_NOREC!"=="1" set "_cldesc=!_cldesc!, not its sub-folders"
if defined PT_CL_SKIP set "_cldesc=!_cldesc!, except !PT_CL_SKIP!"
set "_clverb=clean"
if "!PT_CL_DRYRUN!"=="1" set "_clverb=count, deleting nothing,"
echo   ^> !_clverb! "!PT_CL_ROOT!" - !_cldesc!
set "_clres=!TEMP!\pt_cl_%RANDOM%%RANDOM%.txt"
del "!_clres!" >nul 2>&1
set "PT_CL_RES=!_clres!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; try{ if(-not $env:PT_CL_RES){ exit 1 }; $r=[string]$env:PT_CL_ROOT; $RP=[IO.FileAttributes]::ReparsePoint; $HS=[IO.FileAttributes]::Hidden -bor [IO.FileAttributes]::System; $age=[string]$env:PT_CL_AGE; if($age -notmatch '^[0-9]{1,4}$'){ exit 1 }; $age=[int]$age; $lim=[DateTime]::Now.AddDays(-$age); $dry=($env:PT_CL_DRYRUN -eq '1'); $top=($env:PT_CL_NOREC -eq '1'); $hid=($env:PT_CL_HIDDEN -eq '1'); $so=[StringSplitOptions]::RemoveEmptyEntries; $m=@(([string]$env:PT_CL_MASK).Split([char[]]'|',$so)); $all=($m.Count -eq 0 -or ($m.Count -eq 1 -and $m[0] -eq '*')); $skp=@(([string]$env:PT_CL_SKIP).Split([char[]]'|',$so)); $n=0; $b=[int64]0; $l=0; $k=0; $y=0; $u=0; $st='OK'; if($r -notmatch '^([A-Za-z]:\\[^\\]|\\\\[^\\?.])'){ $st='ROOT' } else { $r=$r.TrimEnd([char[]]'\/'); $f=''; try{ $f=[IO.Path]::GetFullPath($r) }catch{}; if($f -eq '' -or @($f.Split([char[]]'\',$so)).Count -ne @($r.Split([char[]]'\/',$so)).Count){ $st='ROOT' } else { $r=$f; if([IO.Path]::GetPathRoot($r).TrimEnd('\') -eq $r.TrimEnd('\')){ $st='ROOT' } elseif(-not [IO.Directory]::Exists($r)){ $st='MISSING' } elseif(([IO.File]::GetAttributes($r) -band $RP) -ne 0){ $st='LINK' } } }; if($st -eq 'OK'){ $c0=[Environment]::CurrentDirectory; $stk=New-Object System.Collections.Stack; $stk.Push($r); $dirs=New-Object System.Collections.Generic.List[string]; $tch=@{}; while($stk.Count -gt 0){ $d=[string]$stk.Pop(); if($d -ne $r){ try{ if(([IO.File]::GetAttributes($d) -band $RP) -ne 0){ continue } }catch{ $u++; continue } }; try{ [Environment]::CurrentDirectory=$d; $sw=(([IO.File]::GetAttributes($d) -band $RP) -ne 0) }catch{ if($d -eq $r){ $st='DENIED'; break }; $u++; continue }; if($sw){ if($d -eq $r){ $st='LINK'; break }; continue }; try{ $e=[IO.DirectoryInfo]::new($d).GetFileSystemInfos() }catch{ if($d -eq $r){ $st='DENIED'; break }; $u++; continue }; foreach($i in $e){ $isl=(($i.Attributes -band $RP) -ne 0); $isd=($i -is [IO.DirectoryInfo]); if($isd -and -not $isl){ if($top -or ($d -eq $r -and $skp -contains $i.Name)){ continue }; $stk.Push($i.FullName); $dirs.Add($i.FullName); continue }; if(-not $hid -and ($i.Attributes -band $HS) -ne 0){ continue }; if($isd){ if($top -or -not $all){ continue }; if($dry){ $l++ } else { try{ [IO.Directory]::Delete($i.FullName); $l++; $tch[$d]=1 }catch{ $k++ } }; continue }; if(-not $all){ $hit=$false; foreach($p in $m){ if($i.Name -like $p){ $hit=$true } }; if(-not $hit){ continue } }; $lk=$false; if($isl){ try{ $lk=([string]$i.LinkType -eq 'SymbolicLink') }catch{} }; if($lk){ if($dry){ $l++ } else { try{ $i.Delete(); $l++; $tch[$d]=1 }catch{ $k++ } }; continue }; $t=$i.LastWriteTime; if($i.CreationTime -gt $t){ $t=$i.CreationTime }; if($age -gt 0 -and $t -gt $lim){ $y++; continue }; $len=$i.Length; if($dry){ $n++; $b+=$len; continue }; $ro=$i.IsReadOnly; try{ if($ro){ $i.IsReadOnly=$false }; $i.Delete(); $n++; $b+=$len; $tch[$d]=1 }catch{ $k++; if($ro){ try{ $i.IsReadOnly=$true }catch{} } } } }; try{ [Environment]::CurrentDirectory=$c0 }catch{}; if($st -eq 'OK' -and $all -and -not $dry){ for($j=$dirs.Count-1; $j -ge 0; $j--){ $x=$dirs[$j]; if($tch.ContainsKey($x)){ try{ [IO.Directory]::Delete($x); $pp=[IO.Path]::GetDirectoryName($x); $tch[$pp]=1 }catch{} } } } }; $mb=([Math]::Round($b/1MB,1)).ToString('0.0',[Globalization.CultureInfo]::InvariantCulture); [IO.File]::WriteAllText($env:PT_CL_RES, ($st+' '+$n+' '+$b+' '+$l+' '+$k+' '+$y+' '+$u+' '+$mb), [Text.Encoding]::ASCII) }catch{ exit 1 }"
set "PT_CL_RES="
set "_clst="
if exist "!_clres!" for /f "usebackq tokens=1-8" %%a in ("!_clres!") do if not "%%h"=="" (
    set "_clst=%%a" & set "_cln=%%b" & set "_clb=%%c" & set "_cll=%%d"
    set "_clk=%%e" & set "_cly=%%f" & set "_clu=%%g" & set "_clmb=%%h"
)
del "!_clres!" >nul 2>&1
if "!_clst!"=="OK" goto _clwOk
if "!_clst!"=="LINK" goto _clwLink
if "!_clst!"=="MISSING" goto _clwMissing
if "!_clst!"=="ROOT" goto _clwRoot
if "!_clst!"=="DENIED" goto _clwDenied
rem  No answer, or one that is not the worker's: nothing is known about what it deleted.
echo   [FAIL] "!PT_CL_ROOT!": the cleanup worker did not report back - what it deleted there is
echo          not known.
set /a _FAILS+=1
set /a _clfail+=1
set "_cllog=FAIL clean !PT_CL_ROOT!: the worker did not report back"
call :LogVar _cllog
goto _clwEnd

:_clwOk
set /a _clyoung+=_cly
set "_cllw=removed without following them"
if "!PT_CL_DRYRUN!"=="1" set "_cllw=to remove"
set "_clmsg=    !_cln! file(s) deleted, !_clmb! MB"
if "!PT_CL_DRYRUN!"=="1" set "_clmsg=    !_cln! file(s) to delete, !_clmb! MB"
if not "!_clk!"=="0" set "_clmsg=!_clmsg!; !_clk! in use or protected"
if not "!_cly!"=="0" set "_clmsg=!_clmsg!; !_cly! too new, kept"
if not "!_cll!"=="0" set "_clmsg=!_clmsg!; !_cll! link(s) !_cllw!"
if not "!_clu!"=="0" set "_clmsg=!_clmsg!; !_clu! folder(s) could not be read"
echo !_clmsg!
set "_cllog=CLEAN !PT_CL_ROOT!: !_cln! files (!_clb! bytes), !_cll! links, !_clk! in use, !_cly! too new, !_clu! unreadable - !_cldesc!"
call :LogVar _cllog
goto _clwEnd

:_clwLink
echo   [SKIP] "!PT_CL_ROOT!" is a link ^(a junction or symbolic link^) - it was not followed,
echo          so nothing under it was touched.
set "_cllog=SKIP clean !PT_CL_ROOT!: the folder is a link - not followed"
call :LogVar _cllog
goto _clwEnd

:_clwMissing
echo   [SKIP] "!PT_CL_ROOT!" is not there - nothing to clean.
set "_cllog=SKIP clean !PT_CL_ROOT!: not there"
call :LogVar _cllog
goto _clwEnd

:_clwRoot
echo   [SKIP] "!PT_CL_ROOT!" is a drive root, not a full path, or has . or .. in it - nothing
echo          was touched.
set "_cllog=SKIP clean [!PT_CL_ROOT!]: a drive root, not a full path, or . or .. in it"
call :LogVar _cllog
goto _clwEnd

:_clwDenied
echo   [SKIP] "!PT_CL_ROOT!" could not be read - nothing was touched. Without Administrator
echo          rights that is expected for the Windows folders.
set "_cllog=SKIP clean !PT_CL_ROOT!: could not be read"
call :LogVar _cllog
goto _clwEnd

:_clwBadAge
echo   [FAIL] "!PT_CL_ROOT!": no age floor was given - nothing was deleted there.
set /a _FAILS+=1
set /a _clfail+=1
set "_cllog=FAIL clean !PT_CL_ROOT!: no valid age [!PT_CL_AGE!]"
call :LogVar _cllog

:_clwEnd
set "PT_CL_ROOT=" & set "PT_CL_AGE=" & set "PT_CL_MASK=" & set "PT_CL_NOREC=" & set "PT_CL_SKIP=" & set "PT_CL_HIDDEN=" & set "PT_CL_DRYRUN="
exit /b 0

:WerReportDirs
rem  %1 = NAME of a proven root. ReportArchive and ReportQueue: a child folder goes when no file
rem  in it is newer than the floor (7 days, or cleanup_minage). A link is named and not followed.
if not defined _clean%~1 goto :eof
set "PT_WR_ROOT=!%~1!"
if "!PT_WR_ROOT:~-1!"=="\" set "PT_WR_ROOT=!PT_WR_ROOT:~0,-1!"
set "PT_WR_AGE=7"
if defined _clminage set "PT_WR_AGE=!_clminage!"
set "PT_WR_RES=!TEMP!\pt_wr_%RANDOM%%RANDOM%.txt"
del "!PT_WR_RES!" >nul 2>&1
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $root=$env:PT_WR_ROOT; $age=7; $n=0; if([int]::TryParse([string]$env:PT_WR_AGE,[ref]$n) -and $n -ge 0 -and $n -le 30){ $age=$n }; $cut=[DateTime]::UtcNow.AddDays(-$age); $rp=[IO.FileAttributes]::ReparsePoint; $o=New-Object Collections.Generic.List[string]; foreach($q in @('Microsoft\Windows\WER\ReportArchive','Microsoft\Windows\WER\ReportQueue')){ $d=Join-Path $root $q; try{ if(-not [IO.Directory]::Exists($d)){ continue }; if(([IO.File]::GetAttributes($d) -band $rp) -ne 0){ continue }; $subs=@([IO.Directory]::GetDirectories($d)) }catch{ continue }; foreach($s in $subs){ $name=([IO.Path]::GetFileName($s) -replace '[^\x20-\x7e]','?') -replace '[\x21\x22\x25\x26\x3c\x3e\x5e\x7c]','?'; try{ if(([IO.File]::GetAttributes($s) -band $rp) -ne 0){ $o.Add('LINK|'+$name); continue } }catch{ $o.Add('FAIL|'+$name); continue }; $new=$false; $stk=New-Object Collections.Stack; $stk.Push($s); while($stk.Count -gt 0 -and -not $new){ $cur=[string]$stk.Pop(); try{ foreach($f in @([IO.Directory]::GetFiles($cur))){ if($age -gt 0 -and ([IO.File]::GetLastWriteTimeUtc($f) -gt $cut -or [IO.File]::GetCreationTimeUtc($f) -gt $cut)){ $new=$true; break } }; if(-not $new){ foreach($sub in @([IO.Directory]::GetDirectories($cur))){ if(([IO.File]::GetAttributes($sub) -band $rp) -ne 0){ $o.Add('LINK|'+$name); $new=$true; break } else { $stk.Push($sub) } } } }catch{ $o.Add('FAIL|'+$name); $new=$true } }; if($new){ continue }; try{ [IO.Directory]::Delete($s,$true); $o.Add('GONE|'+$name) }catch{ $o.Add('FAIL|'+$name) } } }; if($o.Count -eq 0){ [IO.File]::WriteAllText($env:PT_WR_RES,'') } else { Set-Content -LiteralPath $env:PT_WR_RES -Value @($o) -Encoding ASCII }"
set "PT_WR_ROOT=" & set "PT_WR_AGE="
if not exist "!PT_WR_RES!" (
    echo   [FAIL] The report-folder check could not run.
    set /a _FAILS+=1
    set "PT_WR_RES="
    goto :eof
)
for /f "usebackq tokens=1,* delims=|" %%a in ("!PT_WR_RES!") do (
    if "%%a"=="GONE" echo   [i] Removed report folder %%b - every file in it was past the age floor.
    if "%%a"=="LINK" echo   [SKIP] Report folder %%b is a link - not followed.
    if "%%a"=="FAIL" echo   [FAIL] Report folder %%b could not be removed.
    if "%%a"=="FAIL" set /a _FAILS+=1
    if "%%a"=="FAIL" set /a _clfail+=1
)
del "!PT_WR_RES!" >nul 2>&1
set "PT_WR_RES="
goto :eof

:_clAged
rem  CLEAN-02: one folder for :CleanWorker, with its age floor. Arg 1 = NAME of the root variable
rem  (TEMP, LocalAppData, SystemRoot, ...), read late so that a "%" or "!" in a profile path survives;
rem  arg 2 = the sub-folder under it, or - for the root itself; arg 3 = the floor in days; arg 4 =
rem  masks split by | (optional, default *); arg 5 = norec for that folder only. A caller's
rem  PT_CL_SKIP and PT_CL_HIDDEN go along. cleanup_minage from a custom preset (_clminage) replaces
rem  the floor. A folder that is not there is skipped quietly: most PCs have no Minidump, many no
rem  CrashDumps.
set "PT_CL_ROOT=!%~1!"
if not defined PT_CL_ROOT goto _claNone
if "!PT_CL_ROOT:~-1!"=="\" set "PT_CL_ROOT=!PT_CL_ROOT:~0,-1!"
if not "%~2"=="-" set "PT_CL_ROOT=!PT_CL_ROOT!\%~2"
rem  A folder by its attribute, on a path with no trailing backslash: if exist "x\" also answers for
rem  a plain file in some sandboxes.
set "_cla="
for %%F in ("!PT_CL_ROOT!") do set "_cla=%%~aF"
if not defined _cla goto _claNone
if not "!_cla:~0,1!"=="d" goto _claNone
set "PT_CL_AGE=%~3"
if defined _clminage set "PT_CL_AGE=!_clminage!"
set "PT_CL_MASK=%~4"
set "PT_CL_NOREC="
if /i "%~5"=="norec" set "PT_CL_NOREC=1"
set "PT_CL_DRYRUN="
call :CleanWorker
goto :eof

:_claNone
set "_cllog=SKIP clean [!PT_CL_ROOT!]: not there"
call :LogVar _cllog
set "PT_CL_ROOT=" & set "PT_CL_SKIP=" & set "PT_CL_HIDDEN="
goto :eof
rem =====================================================================================
rem  PRESET KEY cleanup_minage - custom presets only
rem =====================================================================================
:PChkMinage
rem  cleanup_minage=N: every age floor of cleanup=1 becomes N days, 0 = any age (the cleanup as it was
rem  before the floors). 0 to 30, compared as text: set /a reads a leading zero as octal. Like
rem  power_plan it only shapes another key, so it is not counted as a directive.
set "_pmok="
for /l %%n in (0,1,30) do if "!_v!"=="%%n" set "_pmok=1"
if defined _pmok ( set "_P_MINAGE=!_v!" & goto :eof )
>>"!_perrfile!" echo   bad value "!_v!" for key cleanup_minage (use 0 to 30 days)
set /a _perr+=1
goto :eof

:PChkMinageAlone
rem  After the read: cleanup_minage without cleanup=1 changes nothing, so it is a problem, not a directive.
>>"!_perrfile!" echo   cleanup_minage=!_P_MINAGE! does nothing without cleanup=1 - add cleanup=1, or remove it
set /a _perr+=1
set "_P_MINAGE="
goto :eof
rem ---------- background mouse input throttle (Performance knob, key rawinput_throttle) ----------
:RawInputIntro
rem  The Performance knob's explanation and its rows (round 7), printed only where :RawInputGate passes.
rem  It returns the gate's answer, so the choice after it is asked only there. Two lines, as the screen's
rem  other knobs; the rates, the KB and the measurement behind them are in the README.
call :RawInputGate || exit /b 1
echo     Background overlays, RGB and macro tools get mouse input less often and may lag;
echo     the game in front keeps its full rate. Both values are undocumented.
echo   Background mouse input:
echo     1.  Every 20 ms
echo     2.  Windows default
echo     N.  Leave unchanged
exit /b 0

:RawInputGate
rem  errorlevel 0 where Windows has the background Raw Input throttle: build 22631 (23H2) and
rem  later, and 22621 to 22630 from revision 1928 on (KB5027303, June 2023). Windows 10 and older
rem  Windows 11 builds ignore its two values, so the Performance question is not asked there and
rem  the preset key skips them. The revision (UBR) counts only when it reads as a REG_DWORD.
set "_riUbr="
if not defined WIN_BUILD goto _rigNo
if !WIN_BUILD! GEQ 22631 exit /b 0
if !WIN_BUILD! LSS 22621 goto _rigNo
for /f "tokens=1-3" %%a in ('reg query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v UBR 2^>nul') do if /i "%%a"=="UBR" if /i "%%b"=="REG_DWORD" set /a "_riUbr=%%c" 2>nul
if not defined _riUbr goto _rigNo
if !_riUbr! GEQ 1928 exit /b 0

:_rigNo
echo   [i] Background mouse input throttling needs Windows 11 build 22621.1928 or later - skipped.
exit /b 1

:DoRawInputThrottle
rem  The Performance knob's 1 and the preset key rawinput_throttle. Programs that take mouse input
rem  in the background (RIDEV_INPUTSINK) then get it every 20 ms, about 50 times a second, instead
rem  of Windows 11's own cap (about 125, BoosterX's measurement on 24H2); the foreground app keeps
rem  the full rate and the mouse's polling rate is untouched. Microsoft describes the cap (KB5027303
rem  and the blog post it links), not these values. Per user (HKCU), so no elevation. As for every
rem  HKCU knob, an interactive window that runs as another account was warned at start-up; a
rem  command-line run is not checked. The note follows only when both values were written or
rem  already set.
call :RawInputGate || goto :eof
call :SafeRegAdd "HKCU\Control Panel\Mouse" "RawMouseThrottleEnabled" REG_DWORD 1 "Background mouse input throttle on (undocumented value)" || goto :eof
call :SafeRegAdd "HKCU\Control Panel\Mouse" "RawMouseThrottleDuration" REG_DWORD 20 "Background mouse input every 20 ms (undocumented value)" || goto :eof
echo     Restart the programs that read the mouse in the background, or sign out and back in.
goto :eof

:RawInputDefault
rem  The knob's 2: both values deleted, which is the Windows default. Each is backed up first, and
rem  one that is not set is a [SKIP]; the note follows only a delete that happened.
set "_riDel="
call :SafeRegDelete "HKCU\Control Panel\Mouse" "RawMouseThrottleEnabled" "Background mouse input throttle removed" && if not defined _SRD_ABSENT set "_riDel=1"
call :SafeRegDelete "HKCU\Control Panel\Mouse" "RawMouseThrottleDuration" "Background mouse input interval removed" && if not defined _SRD_ABSENT set "_riDel=1"
if defined _riDel echo     Restart the programs that read the mouse in the background, or sign out and back in.
goto :eof
rem =====================================================================================
rem  Leftover settings check: services grouped by symptom (the ::SVCFIX~ rows at the end)
rem =====================================================================================
:_lcSvcGroups
rem  Services other tools often disable, grouped by what then stops working, so each fix is asked
rem  per symptom. The rows are read from this file as redirected input, as :_tipLoad reads the
rem  hints: findstr cannot open a file named on its command line whose path leaves the ANSI code page.
set "_lcgn=0" & set "_lcgf=0" & set "_lcgo=0" & set "_lcgrows=0" & set "_lcgx=0" & set "_lcglast=" & set "_lcghd=" & set "_lcgrp=" & set "_lcgun="
for /f "tokens=2-5 delims=~" %%a in ('^(findstr /b /c:"::SVCFIX~" ^<"%%_SELFPATH%%"^) 2^>nul') do call :_lcSvcRow "%%a" %%b %%c %%d
if "!_lcgrows!"=="0" echo   [i] The service table could not be read - these services were not checked.
if "!_lcgrows!"=="0" set "_lcgun=1"
if "!_lcgrows!"=="0" goto :eof
if "!_lcgf!"=="0" if "!_lcgo!"=="0" echo   [OK] No service in these groups is disabled.
if "!_lcgf!"=="0" if not "!_lcgo!"=="0" echo   [OK] No other service in these groups is disabled.
goto :eof

:_lcSvcRow
rem  %1 = symptom group (quoted), %2 = service, %3 = Windows start type, or old/build/new where a build
rem  changed it (3/26100/2: Manual before build 26100, Automatic from it), %4 = 1 when Windows delays
rem  the automatic start, ro for a Defender service only Windows Security may change. Only Disabled
rem  is reported, a REG_DWORD 4; a missing service is skipped. A service that sincript's own undo
rem  files show it disabled is sincript's change, not a leftover: :_lcOwned is asked before a finding.
set /a _lcgrows+=1
if /i not "!_lcglast!"=="%~1" set "_lcghd=" & set "_lcgx=0" & set "_lcgrp="
set "_lcglast=%~1"
set "_lcrs=%~2" & set "_lcrty=" & set "_lcrst="
for /f "tokens=1-3" %%k in ('reg query "HKLM\SYSTEM\CurrentControlSet\Services\!_lcrs!" /v Start 2^>nul') do if /i "%%k"=="Start" set "_lcrty=%%l" & set "_lcrst=%%m"
if /i not "!_lcrty!"=="REG_DWORD" goto :eof
if /i not "!_lcrst!"=="0x4" goto :eof
set "_lcty="
for /f "tokens=1-3" %%k in ('reg query "HKLM\SYSTEM\CurrentControlSet\Services\!_lcrs!" /v Type 2^>nul') do if /i "%%k"=="Type" set "_lcty=%%l"
if /i not "!_lcty!"=="REG_DWORD" goto :eof
if not defined _lcghd echo   %~1:
set "_lcghd=1"
call :_lcOwned service %~2 && goto _lcSvcRowOwn
set /a _lcn+=1, _lcgf+=1
set "_lcrd=%~3"
for /f "tokens=1-3 delims=/" %%p in ("%~3") do if not "%%r"=="" set "_lcrd=%%p" & if defined WIN_BUILD if !WIN_BUILD! GEQ %%q set "_lcrd=%%r"
set "_lctn=Manual"
if "!_lcrd!"=="1" set "_lctn=System"
if "!_lcrd!"=="2" set "_lctn=Automatic"
if "%~4"=="1" set "_lctn=Automatic (delayed start)"
if /i "%~4"=="ro" goto _lcSvcRowRo
echo     [ADVISORY] %~2 is Disabled; default: !_lctn!.
if not "!_lcgx!"=="0" goto _lcSvcRowFile
set /a _lcgn+=1
set "_lcgx=!_lcgn!"
for %%x in (!_lcgx!) do set "_lcg%%x=%~1" & set "_lcgl%%x=" & set "_lcgd%%x=" & set "_lcgp%%x=" & set "_lcgr%%x=!_lcgrp!"

:_lcSvcRowFile
for %%x in (!_lcgx!) do set "_lcgl%%x=!_lcgl%%x! %~2:!_lcrd!:%~4" & set "_lcgd%%x=!_lcgd%%x! %~2"
if /i "%~2"=="Spooler" for %%x in (!_lcgx!) do set "_lcgp%%x=1"
goto :eof

:_lcSvcRowRo
echo     [ADVISORY] %~2 is Disabled; Windows Security ^> Virus ^& threat protection turns it on.
set "_lcgrp=1"
if not "!_lcgx!"=="0" for %%x in (!_lcgx!) do set "_lcgr%%x=1"
goto :eof

:_lcSvcRowOwn
set /a _lcgo+=1
echo     [i] %~2 is Disabled: set by sincript - its undo is in Backups ^& status.
goto :eof

:_lcSvcFixGroup
rem  %1 = index into _lcg1.._lcgN. One question per group: Y puts each Disabled service's start type
rem  back, and DelayedAutostart 1 where Windows delays the start, through :SafeRegAdd (a .reg backup
rem  of each value). It starts no service: Windows starts them after the restart, or when needed.
echo.
if defined _lcgp%~1 echo   The Print Spooler may be off on purpose ^(PrintNightmare^): turn it on only if this PC prints.
if defined _lcgr%~1 echo   The Defender service stays as it is: Windows Security ^> Virus ^& threat protection turns it on.
echo   !_lcg%~1!:!_lcgd%~1!
set "_c="
set "_askQ=Set these services back to their Windows start type? (Y/N): "
call :Ask _c
if /i "!_c!"=="S" call :YnSkip
if defined _ynskip goto :eof
if /i not "!_c!"=="Y" goto :eof
set "_lcdid=1"
for %%e in (!_lcgl%~1!) do for /f "tokens=1-3 delims=:" %%a in ("%%e") do call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Services\%%a" "Start" REG_DWORD %%b "%%a start type back to %%b"
for %%e in (!_lcgl%~1!) do for /f "tokens=1-3 delims=:" %%a in ("%%e") do if "%%c"=="1" call :SafeRegAdd "HKLM\SYSTEM\CurrentControlSet\Services\%%a" "DelayedAutostart" REG_DWORD 1 "%%a delayed start back on"
goto :eof
rem =====================================================================================
rem  LEFTOVER CHECK: drift sections - maintenance, Windows Update, Windows Security, excluded
rem  tweaks, scheduler and memory values other tools leave behind
rem =====================================================================================
:_lcDrift
rem  Called by :LeftoverCheck. One read-only worker answers every ::LCV~ row at the end of this file:
rem  the registry, the machine Group Policy file (a policy set there is removed with the value), Task
rem  Scheduler by full task path, Defender's own status, the registered antivirus and the hosts file.
rem  :_lcVal judges each answer. A row the worker could not read is said so and sets _lxpart - it is
rem  never judged as fine. Fixes are queued per section (_lxq_<section>) for :_lcDrFix.
set "_lxc=0" & set "_lxcur=" & set "_lxstop=" & set "_lxpart=" & set "_lxwsus=" & set "_lxtamp="
set "_lxpolrdy=" & set "_lxpolsaid="
for %%t in (mnt wu sec exc sch mem) do set "_lxq_%%t="
rem  The rows go to findstr as redirected input, as in :_tipLoad.
for /f "tokens=1-9 delims=~" %%a in ('^(findstr /b /c:"::LCV~" ^<"%%_SELFPATH%%"^) 2^>nul') do (
    set /a _lxc+=1
    set "_lxs[!_lxc!]=%%b" & set "_lxr[!_lxc!]=%%c" & set "_lxf[!_lxc!]=%%d" & set "_lxk[!_lxc!]=%%e"
    set "_lxn[!_lxc!]=%%f" & set "_lxd[!_lxc!]=%%g" & set "_lxo[!_lxc!]=%%h" & set "_lxl[!_lxc!]=%%i"
    set "_lxa[!_lxc!]=" & set "_lxv[!_lxc!]=" & set "_lxe[!_lxc!]=" & set "_lxg[!_lxc!]=" & set "_lxgp_!_lxc!="
)
if "!_lxc!"=="0" goto _lcDrUnread
rem  Task Scheduler and Defender answer slowly the first time: say so, or the pause reads as a hang.
echo.
echo  Reading maintenance, update, security, scheduler and memory settings - a few seconds...
set "_lxres=!TEMP!\pt_lcd_%RANDOM%%RANDOM%.txt"
del "!_lxres!" >nul 2>&1
set "PT_LCD_RES=!_lxres!" & set "PT_LCD_SELF=!_SELFPATH!"
set "PT_LCD_HOSTS=!SystemRoot!\System32\drivers\etc\hosts"
rem  From a 32-bit window System32 redirects to SysWOW64, so Sysnative is used there, as :WuDrvGpCheck does.
set "PT_LCD_POL=!SystemRoot!\System32\GroupPolicy\Machine\Registry.pol"
if defined PROCESSOR_ARCHITEW6432 set "PT_LCD_POL=!SystemRoot!\Sysnative\GroupPolicy\Machine\Registry.pol"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $o=New-Object System.Collections.Generic.List[string]; $U=[Text.Encoding]::Unicode; $L=[Text.Encoding]::GetEncoding(28591); $c=[StringComparison]::OrdinalIgnoreCase; try{ $rows=@([IO.File]::ReadAllLines($env:PT_LCD_SELF) | Where-Object { $_.StartsWith('::LCV~') }); if($rows.Count -eq 0){ throw 'no rows' }; $pol=$null; $pu=$false; try{ $pol=$L.GetString([IO.File]::ReadAllBytes($env:PT_LCD_POL)) }catch [IO.FileNotFoundException]{ }catch [IO.DirectoryNotFoundException]{ }catch{ $pu=$true }; $i=0; foreach($r in $rows){ $i++; $f=$r.Split('~'); $ru=$f[2]; $k=$f[4]; $n=$f[5]; $st='err'; $d='-'; $e='-'; $g='-'; try{ if($ru -eq 'task'){ if($null -eq $tk){ $tk=@{}; try{ foreach($z in @(Get-ScheduledTask -TaskPath '\Microsoft\Windows\*' -ErrorAction Stop)){ $tk[[string]$z.TaskPath+[string]$z.TaskName]=[string]$z.State } }catch{ $tk=$false } }; if($tk -is [hashtable]){ if($tk.ContainsKey($k)){ $st='task'; $d=$tk[$k] } else { $st='absent' } } } elseif($ru -eq 'hosts'){ $m=0; if(Test-Path -LiteralPath $env:PT_LCD_HOSTS){ foreach($h in [IO.File]::ReadAllLines($env:PT_LCD_HOSTS)){ $h=($h -replace '#.*$','').Trim(); if(-not $h){ continue }; foreach($w in @($h -split '\s+' | Select-Object -Skip 1)){ $w=$w.ToLowerInvariant().TrimEnd('.'); foreach($dm in @('windowsupdate.com','windowsupdate.microsoft.com','update.microsoft.com','delivery.mp.microsoft.com')){ if($w -eq $dm -or $w.EndsWith('.'+$dm)){ $m++; break } } } } }; $st='hosts'; $d=[string]$m } elseif($ru -eq 'avprod'){ $a=@(Get-CimInstance -Namespace root\SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction Stop | Where-Object { $_.displayName -and -not ([string]$_.pathToSignedProductExe).StartsWith('windowsdefender:',$c) }); $st='av'; $d=[string]$a.Count; if($a.Count -gt 0){ $e=([string]$a[0].displayName -replace '[^A-Za-z0-9 .:/_-]','?') } } elseif($ru -eq 'mpstat'){ $s=Get-MpComputerStatus -ErrorAction Stop; if($null -eq $s -or $null -eq $s.AMServiceEnabled -or $null -eq $s.AntivirusEnabled -or $null -eq $s.RealTimeProtectionEnabled){ throw 'no status' }; $st='mp'; $d=[string][int][bool]$s.RealTimeProtectionEnabled; $e=[string][int][bool]$s.IsTamperProtected; $g=([string][int][bool]$s.AMServiceEnabled)+([string][int][bool]$s.AntivirusEnabled) } else{ $p='Registry::HKEY_LOCAL_MACHINE\'+$k.Substring(5); if(-not (Test-Path -LiteralPath $p)){ $st='nokey' } else { $x=Get-Item -LiteralPath $p; if($ru -eq 'pause'){ $b=$null; foreach($q in @('PauseUpdatesExpiryTime','PauseFeatureUpdatesEndTime','PauseQualityUpdatesEndTime')){ $s=$x.GetValue($q); if($s){ try{ $t=[DateTime]::Parse([string]$s,[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]'AdjustToUniversal,AssumeUniversal'); if($t -gt [DateTime]::UtcNow -and ($null -eq $b -or $t -gt $b)){ $b=$t } }catch{ } } }; $st='pause'; if($b){ $d=$b.ToString('yyyy-MM-dd',[Globalization.CultureInfo]::InvariantCulture) } } else{ $v=$x.GetValue($n,$null,'DoNotExpandEnvironmentNames'); if($null -eq $v){ $st='absent' } else { $vk=[string]$x.GetValueKind($n); if($vk -eq 'DWord'){ $st='dw'; $d=[string]([int64]$v -band 4294967295) } elseif($vk -eq 'String' -or $vk -eq 'ExpandString'){ $st='sz'; $d=([string]$v -replace '[^A-Za-z0-9 .:/_-]','?'); if(-not $d){ $d='empty' } } else { $st='other'; $d=$vk } }; if($ru -eq 'svc'){ if($null -eq $x.GetValue('Type')){ $st='absent'; $d='-' } else { $y=$x.GetValue('DelayedAutostart'); if($null -ne $y){ $e=[string]$y } } }; if($k.StartsWith('HKLM\SOFTWARE\Policies\',$c)){ if($pu){ $g='u' } elseif($pol){ $kk='['+$k.Substring(5)+[char]0+';'; $a1=$pol.LastIndexOf($L.GetString($U.GetBytes($kk+$n+[char]0+';')),$c); $a2=[Math]::Max($pol.LastIndexOf($L.GetString($U.GetBytes($kk+'**del.'+$n+[char]0+';')),$c),$pol.LastIndexOf($L.GetString($U.GetBytes($kk+'**delvals')),$c)); if($a1 -ge 0 -and $a1 -gt $a2){ $g='G' } } } } } } }catch{ $st='err' }; $o.Add('V|'+$i+'|'+$st+'|'+$d+'|'+$e+'|'+$g) }; $o.Add('END|ok|'+$i) }catch{ $o.Clear(); $o.Add('ERR|unread') }; Set-Content -LiteralPath $env:PT_LCD_RES -Value $o -Encoding ASCII"
set "PT_LCD_RES=" & set "PT_LCD_SELF=" & set "PT_LCD_HOSTS=" & set "PT_LCD_POL="
set "_lxend="
if exist "!_lxres!" for /f "usebackq tokens=1-6 delims=|" %%a in ("!_lxres!") do (
    if "%%a"=="END" set "_lxend=%%c"
    if "%%a"=="V" set "_lxa[%%b]=%%c" & set "_lxv[%%b]=%%d" & set "_lxe[%%b]=%%e" & set "_lxg[%%b]=%%f"
)
del "!_lxres!" >nul 2>&1
rem  The worker ends with END|ok|<rows it answered>; anything else is no answer at all.
if not "!_lxend!"=="!_lxc!" goto _lcDrUnread
for /l %%i in (1,1,!_lxc!) do call :_lcVal %%i
call :_lcDrHead -
goto :eof

:_lcDrUnread
echo.
echo  [Maintenance, Windows Update, Windows Security, excluded tweaks, scheduler, memory]
echo   [i] These settings could not be read - the worker gave no answer, so nothing is judged here.
set "_lxpart=1"
goto :eof

:_lcVal
rem  %1 = a row number. Judges the worker's answer for that ::LCV~ row and prints at most one finding.
rem  Rules: nz = a DWORD other than 0 (nzrt: a Real-Time Protection policy), any = present at all,
rem  eqN = the DWORD N, ne = present but not the Windows default, miss = gone, want = gone or
rem  changed where the key exists, usewu / wsus = the private update server, sresp = MMCSS's CPU
rem  reserve, w32ps = processor scheduling, info1 = 1 (reported only), svc = Disabled, task =
rem  disabled, pause / hosts / avprod / mpstat = Windows Update's pause, the hosts file, a registered
rem  antivirus, Defender's own status. A finding asks :_lcOwned before it is called a leftover.
if not "!_lxs[%~1]!"=="!_lxcur!" call :_lcDrHead !_lxs[%~1]!
if defined _lxstop goto :eof
set "_lxi=%~1" & set "_lxru=!_lxr[%~1]!" & set "_lxst=!_lxa[%~1]!" & set "_lxda=!_lxv[%~1]!" & set "_lxky=!_lxk[%~1]!"
set "_lxnm=!_lxn[%~1]!" & set "_lxdf=!_lxd[%~1]!" & set "_lxlb=!_lxl[%~1]!" & set "_lxex=!_lxe[%~1]!"
if not defined _lxst goto _lcvErr
if "!_lxst!"=="err" goto _lcvErr
rem  The commonest rules first: most rows end two lines below their test.
if "!_lxru!"=="nz" goto _lcv_nz
if "!_lxru!"=="task" goto _lcv_task
if "!_lxru!"=="svc" goto _lcv_svc
if "!_lxru!"=="any" goto _lcvPresent
if "!_lxru:~0,2!"=="eq" goto _lcv_eq
if "!_lxru!"=="nzrt" goto _lcv_nz
if "!_lxru!"=="usewu" goto _lcv_usewu
if "!_lxru!"=="wsus" goto _lcv_wsus
if "!_lxru!"=="ne" goto _lcv_ne
if "!_lxru!"=="miss" goto _lcv_miss
if "!_lxru!"=="want" goto _lcv_want
if "!_lxru!"=="info1" goto _lcv_info1
if "!_lxru!"=="sresp" goto _lcv_sresp
if "!_lxru!"=="w32ps" goto _lcv_w32ps
if "!_lxru!"=="pause" goto _lcv_pause
if "!_lxru!"=="hosts" goto _lcv_hosts
if "!_lxru!"=="avprod" goto _lcv_avprod
if "!_lxru!"=="mpstat" goto _lcv_mpstat
echo   [i] !_lxnm!: this check has no rule named !_lxru! - not judged.
goto :eof

:_lcv_nz
if "!_lxst!"=="dw" if "!_lxda!"=="0" goto :eof
goto _lcvPresent

:_lcv_usewu
rem  UseWUServer=1 sends Windows Update to the server in WUServer: the two rows after it follow it.
if "!_lxst!"=="dw" if "!_lxda!"=="0" goto :eof
if "!_lxst!"=="dw" set "_lxwsus=1"
goto _lcvPresent

:_lcv_wsus
if not defined _lxwsus goto :eof
goto _lcvPresent

:_lcv_eq
if not "!_lxst!"=="dw" goto :eof
if "!_lxda!"=="!_lxru:~2!" goto _lcvHit
goto :eof

:_lcv_ne
if "!_lxst!"=="dw" if "!_lxda!"=="!_lxdf!" goto :eof
goto _lcvPresent

:_lcv_miss
if "!_lxst!"=="absent" goto _lcvHit
goto :eof

:_lcv_want
rem  Only where the key exists: some builds ship without it, and a fix never creates it.
if "!_lxst!"=="nokey" goto :eof
if "!_lxst!"=="absent" goto _lcvHit
if "!_lxst!"=="dw" if "!_lxda!"=="!_lxdf!" goto :eof
if "!_lxst!"=="sz" if /i "!_lxda!"=="!_lxdf!" goto :eof
goto _lcvHit

:_lcv_info1
if "!_lxst!"=="dw" if "!_lxda!"=="1" goto _lcvHit
goto :eof

:_lcv_sresp
rem  Microsoft (MMCSS): values below 10 and above 100 count as 20, and 100 turns MMCSS off. A
rem  missing value: stock Windows has 20, and BoosterX measured MMCSS stopping without it (one build).
if "!_lxst!"=="nokey" goto :eof
if "!_lxst!"=="absent" goto _lcvHit
if not "!_lxst!"=="dw" goto _lcvHit
if "!_lxda!"=="100" goto _lcvHit
rem  set /a saturates a value above 2147483647 to that number instead of failing, which is still above 100.
set /a "_lxn1=_lxda" 2>nul
if !_lxn1! GEQ 10 if !_lxn1! LEQ 100 goto :eof
echo   [i] SystemResponsiveness = !_lxda!: no effect - Windows uses 20 below 10 and above 100.
goto :eof

:_lcv_w32ps
rem  The low six bits, as Windows reads them. 24, 20, 40 and 36 (0x18, 0x14, 0x28, 0x24) were the
rem  slowest in BoosterX's click-to-photon tests; sincript's own 42, 38, 26 and 2 are none of them.
if not "!_lxst!"=="dw" goto :eof
set /a "_lxn1=_lxda & 63" 2>nul
for %%w in (24 20 40 36) do if "!_lxn1!"=="%%w" goto _lcvHit
goto :eof

:_lcv_svc
if not "!_lxst!"=="dw" goto :eof
if "!_lxda!"=="4" goto _lcvHit
goto :eof

:_lcv_task
if not "!_lxst!"=="task" goto :eof
if /i "!_lxda!"=="Disabled" goto _lcvHit
goto :eof

:_lcv_pause
if not "!_lxst!"=="pause" goto :eof
if "!_lxda!"=="-" goto :eof
goto _lcvHit

:_lcv_hosts
if not "!_lxst!"=="hosts" goto :eof
if "!_lxda!"=="0" goto :eof
goto _lcvHit

:_lcv_avprod
rem  Another maker's antivirus is registered: Defender steps back by design, so the section only
rem  says so (an empty list, as on a PC whose Security Center is off, is not that). The name has a
rem  line of its own, cut at 59 characters: product names run to 30 and more.
if not "!_lxst!"=="av" goto :eof
if "!_lxda!"=="0" goto :eof
echo   [i] Another antivirus is registered: !_lxex:~0,59!
echo       Microsoft Defender steps back by design, so this section reports nothing more.
set "_lxstop=1"
goto :eof

:_lcv_mpstat
rem  _lxg holds two flags: the antimalware service runs, then its antivirus engine is on.
if not "!_lxst!"=="mp" goto :eof
set "_lxtamp=!_lxex!"
if not "!_lxg[%_lxi%]!"=="11" goto _lcvHit
if "!_lxda!"=="0" goto _lcvHit
set "_lxw1=on"
if "!_lxex!"=="0" set "_lxw1=off"
echo   [i] Microsoft Defender: real-time protection on, Tamper Protection !_lxw1!.
goto :eof

:_lcvErr
rem  Named by its value name; a service by its label, a task by its path under \Microsoft\Windows\
rem  (the full path would not fit the line).
set "_lxw1=!_lxnm!"
if "!_lxnm!"=="-" set "_lxw1=!_lxlb!"
if "!_lxru!"=="svc" set "_lxw1=!_lxlb!"
if "!_lxru!"=="task" set "_lxw1=Task !_lxky:\Microsoft\Windows\=!"
echo   [i] !_lxw1!: could not be read - not judged.
rem  Defender's status and the antivirus list are context, not leftovers: unread, they spoil no [OK].
if "!_lxru!"=="mpstat" goto :eof
if "!_lxru!"=="avprod" goto :eof
set "_lxpart=1" & set "_lxsu=1"
goto :eof

:_lcvPresent
if "!_lxst!"=="absent" goto :eof
if "!_lxst!"=="nokey" goto :eof

:_lcvHit
rem  Ownership first: sincript's own change is never reported as a leftover. Tasks and services count
rem  on a hit, since sincript's undo files name only what it disabled. A value counts only when it is
rem  one the row's own column says sincript writes: a per-value backup shows that sincript wrote the
rem  value, not which value, so a leftover that came back after sincript's own fix still counts.
if "!_lxru!"=="task" call :_lcOwned task "!_lxky!" && goto _lcvOwnTask
if "!_lxru!"=="svc" goto _lcvOwnSvc
if "!_lxnm!"=="-" goto _lcvLeft
call :_lcOwned value "!_lxky!" "!_lxnm!" || goto _lcvLeft
if not "!_lxst!"=="dw" goto _lcvLeft
rem  The own column lists values with /. A for set splits a !x:a=b! at its = before expanding it,
rem  so the list is made ready in a set first.
set "_lxow=!_lxo[%_lxi%]!"
set "_lxow=!_lxow:/= !"
for %%w in (!_lxow!) do if "%%w"=="!_lxda!" goto _lcvOwnVal
goto _lcvLeft

:_lcvOwnSvc
for %%k in ("!_lxky!") do set "_lxsv=%%~nxk"
call :_lcOwned service !_lxsv! || goto _lcvLeft
echo   [i] !_lxlb! is Disabled: set by sincript.
goto :eof

:_lcvOwnTask
echo   [i] Task !_lxky:\Microsoft\Windows\=! is disabled: set by sincript.
goto :eof

:_lcvOwnVal
echo   [i] !_lxnm! = !_lxda!: set by sincript.
goto :eof

:_lcvLeft
set /a _lcn+=1, _lxsn+=1
set "_lxfx=!_lxf[%_lxi%]!"
if "!_lxru!"=="task" goto _lcvShowTask
if "!_lxru!"=="svc" goto _lcvShowSvc
if "!_lxru!"=="pause" goto _lcvShowPause
if "!_lxru!"=="hosts" goto _lcvShowHosts
if "!_lxru!"=="mpstat" goto _lcvShowMp
if "!_lxru!"=="w32ps" goto _lcvShowW32
if "!_lxru!"=="sresp" if "!_lxst!"=="absent" goto _lcvShowSresp
if "!_lxru!"=="sresp" if "!_lxst!"=="dw" goto _lcvShowSresp
set "_lxshow=!_lxda!"
if "!_lxst!"=="absent" set "_lxshow=not set"
if "!_lxst!"=="sz" set "_lxshow="!_lxda!""
if "!_lxst!"=="other" set "_lxshow=a !_lxda! value"
set "_lxdft=!_lxdf!"
if "!_lxdf!"=="-" set "_lxdft=not set"
echo   [ADVISORY] !_lxnm! = !_lxshow!
echo              !_lxlb!; Windows default: !_lxdft!.
if "!_lxru!"=="nzrt" if "!_lxtamp!"=="1" echo              Tamper Protection is on, so Defender ignores it; removing it is safe.
goto _lcvQueue

:_lcvShowTask
echo   [i] Task !_lxky:\Microsoft\Windows\=! is disabled.
echo       !_lxlb!; Windows normally runs it.
goto _lcvQueue

:_lcvShowSvc
set "_lxdft=Manual"
if "!_lxdf!"=="2" set "_lxdft=Automatic"
if "!_lxdf!"=="2d" set "_lxdft=Automatic (delayed start)"
if "!_lxdf!"=="3v" goto _lcvShowSvcVar
echo   [ADVISORY] !_lxlb! is Disabled; default: !_lxdft!.
if "!_lxfx:~0,2!"=="ro" call :_lcSvcReadOnly !_lxfx!
goto _lcvQueue

:_lcvShowSvcVar
echo   [ADVISORY] !_lxlb! is Disabled.
echo              Its default differs by build; the fix sets Manual, so Windows starts it when needed.
goto _lcvQueue

:_lcvShowSresp
if "!_lxst!"=="absent" echo   [ADVISORY] SystemResponsiveness = not set
if "!_lxst!"=="absent" echo              Stock Windows has 20; BoosterX measured MMCSS stopping without it ^(one build^).
if "!_lxst!"=="dw" echo   [ADVISORY] SystemResponsiveness = !_lxda!
if "!_lxst!"=="dw" echo              Microsoft: 100 turns MMCSS off. Default: 20.
goto _lcvQueue

:_lcvShowW32
echo   [ADVISORY] Win32PrioritySeparation = !_lxda!
echo              One of the slowest for input lag in BoosterX's tests; Windows default: 2.
echo              System Properties' Background services choice writes 24; a fix here writes 2.
goto _lcvQueue

:_lcvShowPause
echo   [ADVISORY] Windows Update is paused until !_lxda!.
echo              Resume it in Settings ^> Windows Update - removing the pause by hand is not reliable.
goto _lcvQueue

:_lcvShowHosts
echo   [ADVISORY] The hosts file maps !_lxda! Windows Update name^(s^).
echo              Remove those lines ^(Notepad as administrator^), or Apps ^& files ^> 4 resets it.
goto _lcvQueue

:_lcvShowMp
rem  Whole values only: the service off wins (00 or 01), then the antivirus engine off (10).
set "_lxw2=real-time protection is off"
if "!_lxg[%_lxi%]!"=="10" set "_lxw2=Antivirus is turned off"
if "!_lxg[%_lxi%]!"=="00" set "_lxw2=Antivirus is not running"
if "!_lxg[%_lxi%]!"=="01" set "_lxw2=Antivirus is not running"
echo   [ADVISORY] Microsoft Defender !_lxw2!.
echo              Windows Security ^> Virus ^& threat protection turns it back on.
goto _lcvQueue

:_lcvQueue
rem  Reported only: rows without a fix, protected services, a policy the Group Policy Editor holds
rem  (removed with the value, except on a managed PC) or that could not be checked (file unreadable: u), every row of
rem  a managed PC's Windows Update and Windows Security sections, and any policy on a managed PC.
if "!_lxfx!"=="-" goto :eof
if "!_lxfx:~0,2!"=="ro" goto :eof
if "!_lxg[%_lxi%]!"=="G" goto _lcvGp
if "!_lxg[%_lxi%]!"=="u" goto _lcvGpU
if defined _lxro goto :eof
if not defined MANAGED goto _lcvQAdd
if /i not "!_lxky:~0,23!"=="HKLM\SOFTWARE\Policies\" goto _lcvQAdd
echo              This PC is managed ^(!MANAGED!^): its policies are reported here, not changed.
goto :eof

:_lcvQAdd
set "_lxq_!_lxcur!=!_lxq_%_lxcur%! !_lxi!"
goto :eof

:_lcvGp
if defined MANAGED goto _lcvGpSay
if defined _lxro goto _lcvGpSay
echo              Local Group Policy sets this. The fix removes that entry, after a copy.
set "_lxgp_!_lxi!=1"
goto _lcvQAdd
:_lcvGpSay
echo              Set by the Group Policy Editor ^(gpedit.msc^): change it there, or it comes back.
goto :eof

:_lcvGpU
echo              Could not tell whether Group Policy holds it ^(Registry.pol unreadable^) - left as is.
goto :eof

:_lcDrHead
rem  %1 = the section of the next row, or - after the last one. Closes the section before it with its
rem  [OK] line when nothing there was flagged and every row was read, then prints the next title. On a
rem  managed PC (MANAGED, from the start-up probe) Windows Update and Windows Security only report.
if defined _lxcur if not defined _lxstop if not defined _lxsu if "!_lxsn!"=="0" echo   [OK] !_lxok!
set "_lxcur=%~1" & set "_lxsn=0" & set "_lxstop=" & set "_lxro=" & set "_lxok=" & set "_lxsu="
if "%~1"=="-" goto :eof
echo.
if "%~1"=="mnt" echo  [Maintenance]
if "%~1"=="wu" echo  [Windows Update]
if "%~1"=="sec" echo  [Windows Security]
if "%~1"=="exc" echo  [Excluded tweaks left behind]
if "%~1"=="sch" echo  [Scheduler]
if "%~1"=="mem" echo  [Memory / kernel]
if "%~1"=="mnt" set "_lxok=No leftover here stops Windows maintenance, TRIM or the disk checks."
if "%~1"=="wu" set "_lxok=No leftover here blocks Windows Update."
if "%~1"=="sec" set "_lxok=No leftover policy or disabled service weakens Windows Security."
if "%~1"=="exc" set "_lxok=None of the tweaks sincript leaves out was left behind."
if "%~1"=="sch" set "_lxok=No scheduler or MMCSS leftover needs fixing."
if "%~1"=="mem" set "_lxok=No memory-manager or kernel leftover needs fixing."
if not defined MANAGED goto :eof
if "%~1"=="wu" set "_lxro=1"
if "%~1"=="sec" set "_lxro=1"
if defined _lxro echo   [i] This PC is managed ^(!MANAGED!^): this section only reports - its owner sets these.
goto :eof

:_lcSvcReadOnly
rem  %1 = ro1 (Microsoft Defender) or ro2 (Windows Update Medic). These service keys are protected:
rem  sincript never writes them; it says where Windows puts them back.
if "%~1"=="ro1" echo              Protected - Windows Security ^> Virus ^& threat protection, or Cleanup ^& repair ^> 2.
if "%~1"=="ro2" echo              Protected - the Windows Update troubleshooter, or DISM in Cleanup ^& repair ^> 2.
goto :eof

:_lcDrFix
rem  Fix phase of the drift sections, from :LeftoverCheck: one question per section that has something
rem  queued, default N. Values go through :SafeRegAdd / :SafeRegDelete (a .reg backup each: Backups
rem  and status, option 5); tasks only after their undo file landed (option 7).
for %%t in (mnt wu sec exc sch mem) do if defined _lxq_%%t call :_lcDrFixSec %%t
goto :eof

:_lcDrFixSec
if defined _ynskip goto :eof
set "_lxnm="
for %%r in (!_lxq_%~1!) do set "_lxnm=!_lxnm! !_lxn[%%r]!"
if defined _lxnm echo   Queued:!_lxnm!
if "%~1"=="mnt" set "_c=" & set "_askQ=Turn Windows maintenance, TRIM and the tasks above back on? (Y/N): " & call :Ask _c
if "%~1"=="wu" set "_c=" & set "_askQ=Lift the Windows Update blocks listed above? (Y/N): " & call :Ask _c
if "%~1"=="sec" set "_c=" & set "_askQ=Remove the Windows Security leftovers listed above? (Y/N): " & call :Ask _c
if "%~1"=="exc" set "_c=" & set "_askQ=Remove the left-behind tweaks that sincript leaves out? (Y/N): " & call :Ask _c
if "%~1"=="sch" set "_c=" & set "_askQ=Put the scheduler values above back to the Windows defaults? (Y/N): " & call :Ask _c
if "%~1"=="mem" set "_c=" & set "_askQ=Put the memory and kernel values above back to the defaults? (Y/N): " & call :Ask _c
if /i "!_c!"=="S" call :YnSkip
if defined _ynskip goto :eof
if /i not "!_c!"=="Y" goto :eof
set "_lxtq=" & set "_lxopen="
for %%r in (!_lxq_%~1!) do call :_lcDrFixRow %%r
if defined _lxtq call :_lcTaskFix
if "%~1"=="wu" echo   [i] A metered connection still holds back updates: Windows Update honours that setting.
if not defined _lxopen goto :eof
call :Run "start ms-settings:windowsupdate"
if not "!_runrc!"=="0" echo   [FAIL] Settings did not open - resume updates in Settings ^> Windows Update.
if not "!_runrc!"=="0" set /a _FAILS+=1
if "!_runrc!"=="0" echo      Settings is open on Windows Update: choose Resume updates there.
goto :eof

:_lcDrFixRow
rem  %1 = a queued row: removes the value, writes the Windows default, restores a service's start type
rem  (and its delayed start), or keeps a task / the Settings page for after the values.
set "_lxfx=!_lxf[%~1]!" & set "_lxky=!_lxk[%~1]!" & set "_lxnm=!_lxn[%~1]!" & set "_lxdf=!_lxd[%~1]!"
if defined _lxgp_%~1 call :_lcPolDel
if defined _lxgp_%~1 if not "!_lxprc!"=="0" goto :eof
if "!_lxfx!"=="task" set "_lxtq=!_lxtq! %~1"
if "!_lxfx!"=="open" set "_lxopen=1"
if "!_lxfx!"=="del" call :SafeRegDelete "!_lxky!" "!_lxnm!" "!_lxnm! removed (Windows does not set it)" && set "_lcdid=1"
if "!_lxfx!"=="setd" call :SafeRegAdd "!_lxky!" "!_lxnm!" REG_DWORD !_lxdf! "!_lxnm! back to !_lxdf! (Windows default)" && set "_lcdid=1"
if "!_lxfx!"=="sets" call :SafeRegAdd "!_lxky!" "!_lxnm!" REG_SZ "!_lxdf!" "!_lxnm! back to !_lxdf! (Windows default)" && set "_lcdid=1"
if not "!_lxfx!"=="svc" goto :eof
for %%k in ("!_lxky!") do set "_lxsv=%%~nxk"
set "_lxsd=!_lxdf:~0,1!"
call :SafeRegAdd "!_lxky!" "Start" REG_DWORD !_lxsd! "!_lxsv! start type back to !_lxsd!" && set "_lcdid=1"
if "!_lxdf!"=="2d" call :SafeRegAdd "!_lxky!" "DelayedAutostart" REG_DWORD 1 "!_lxsv! delayed start back on"
goto :eof

:_lcPolDel
rem  A row the local Group Policy file sets. Copy the file once, write the undo bat once, then
rem  append a **del. entry so the next refresh does not put the value back. The registry change
rem  runs only after that. A managed PC never gets here.
set "_lxprc=1"
if "!_ELEV!"=="0" echo   [FAIL] !_lxnm! was left. This window is not elevated.
if "!_ELEV!"=="0" set /a _FAILS+=1 & goto :eof
if not exist "!BACKUP_DIR!\" echo   [FAIL] !_lxnm! was left. There is no backup folder.
if not exist "!BACKUP_DIR!\" set /a _FAILS+=1 & goto :eof
set "_lxpk=!_lxky!"
if /i "!_lxpk:~0,5!"=="HKLM\" set "_lxpk=!_lxpk:~5!"
set "_lxps=!SystemRoot!\System32\GroupPolicy\Machine\Registry.pol"
if defined PROCESSOR_ARCHITEW6432 set "_lxps=!SystemRoot!\Sysnative\GroupPolicy\Machine\Registry.pol"
if defined _lxpolrdy goto _lcPolAdd
call :_lcPolPrep
if not "!_lxprc!"=="0" goto :eof

:_lcPolAdd
call :_lcPolGo add
if not "!_lxprc!"=="0" goto _lcPolFail
if not defined _lxpolsaid echo   Undo: Backups ^& status ^> 7 ^(Registry_undo.bat^).
set "_lxpolsaid=1"
set "_lcdid=1"
echo   [OK] !_lxnm! removed from the local Group Policy.
set "_lxprc=0"
goto :eof

:_lcPolFail
echo   [FAIL] !_lxnm! was left in the local Group Policy.
set /a _FAILS+=1
set "_lxprc=1"
goto :eof

:_lcPolPrep
call :_lcPolGo bak
if not "!_lxprc!"=="0" goto _lcPolFail
call :_lcPolBat
if exist "!BACKUP_DIR!\Registry_undo.bat" set "_lxpolrdy=1" & set "_lxprc=0" & goto :eof
echo   [FAIL] !_lxnm! was left: the undo file was not written.
set /a _FAILS+=1
set "_lxprc=1"
goto :eof

:_lcPolGo
set "PT_POL_DO=%~1" & set "PT_POL_SRC=!_lxps!" & set "PT_POL_KEY=!_lxpk!"
set "PT_POL_NAME=!_lxnm!" & set "PT_POL_BAK=!BACKUP_DIR!\Registry.pol.bak"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $do=$env:PT_POL_DO; $p=$env:PT_POL_SRC; $k=$env:PT_POL_KEY; $n=$env:PT_POL_NAME; $bak=$env:PT_POL_BAK; if(($do -ne 'bak' -and $do -ne 'add' -and $do -ne 'set') -or -not $p -or -not $k -or -not $n -or -not $bak){ exit 2 }; if(-not $k.StartsWith('SOFTWARE\Policies\',[StringComparison]::OrdinalIgnoreCase)){ exit 3 }; try { $b=[IO.File]::ReadAllBytes($p) } catch { exit 5 }; if($b.Length -lt 8 -or $b[0] -ne 80 -or $b[1] -ne 82 -or $b[2] -ne 101 -or $b[3] -ne 103){ exit 3 }; if($do -eq 'bak'){ if(-not (Test-Path -LiteralPath $bak)){ try { [IO.File]::Copy($p,$bak,$false) } catch { exit 4 } }; exit 0 }; if(-not (Test-Path -LiteralPath $bak)){ exit 4 }; $U=[Text.Encoding]::Unicode; $bb=New-Object Collections.Generic.List[byte]; $pre='['+$k+[char]0+';'; if($do -eq 'add'){ $pre=$pre+'**del.' }; $pre=$pre+$n+[char]0+';'; $bb.AddRange($U.GetBytes($pre)); $ty=[uint32]1; $sz=[uint32]4; if($do -eq 'set'){ $ty=[uint32]4 }; $bb.AddRange([BitConverter]::GetBytes($ty)); $bb.AddRange($U.GetBytes(';')); $bb.AddRange([BitConverter]::GetBytes($sz)); $bb.AddRange($U.GetBytes(';')); if($do -eq 'set'){ $bb.AddRange([BitConverter]::GetBytes([uint32]1)) } else { $bb.AddRange($U.GetBytes(' '+[char]0)) }; $bb.AddRange($U.GetBytes(']')); $fs=$null; try { $fs=[IO.File]::Open($p,'Append','Write','Read'); $fs.Write($bb.ToArray(),0,$bb.Count) } catch { if($fs){ $fs.Dispose() }; exit 5 }; if($fs){ $fs.Dispose() }; exit 0"
set "_lxprc=%errorlevel%"
set "PT_POL_DO=" & set "PT_POL_SRC=" & set "PT_POL_KEY=" & set "PT_POL_NAME=" & set "PT_POL_BAK="
goto :eof

:_lcPolBat
set "_lxpb=!BACKUP_DIR!\Registry_undo.bat"
> "!_lxpb!" echo @echo off
>> "!_lxpb!" echo setlocal
>> "!_lxpb!" echo rem  Puts the local Group Policy file back as it was before the first removal (all :pt_pol).
>> "!_lxpb!" echo copy /y "%%~dp0Registry.pol.bak" "!_lxps!" ^>nul
>> "!_lxpb!" echo set "_polrc=%%errorlevel%%"
>> "!_lxpb!" echo if "%%_polrc%%"=="0" echo [OK] Restored 1 item(s).
>> "!_lxpb!" echo if not "%%_polrc%%"=="0" echo   [FAIL] copy Registry.pol.bak
>> "!_lxpb!" echo if not "%%_polrc%%"=="0" echo [WARN] 0 restored, 1 FAILED.
>> "!_lxpb!" echo if "%%~1"=="" pause
>> "!_lxpb!" echo exit /b %%_polrc%%
(findstr /l /c:"Registry.pol.bak" <"!_lxpb!") >nul 2>&1
if errorlevel 1 del "!_lxpb!" >nul 2>&1
goto :eof

:_lcTaskFix
rem  The tasks go back on only after their undo file landed. schtasks takes the full task path, so a
rem  task of another maker that shares a name is never touched.
set "_lxtl="
for %%r in (!_lxtq!) do set "_lxtl=!_lxtl!|!_lxk[%%r]!"
set "_lxtl=!_lxtl:~1!"
call :_lcTaskUndo
if "!_lxtrc!"=="3" echo   [i] Those tasks are no longer disabled - nothing to turn on.
if "!_lxtrc!"=="3" goto :eof
if "!_lxtrc!"=="2" echo   [FAIL] Task Scheduler did not answer, so no undo file could be made - no task was turned on.
if "!_lxtrc!"=="2" set /a _FAILS+=1
if "!_lxtrc!"=="2" goto :eof
if not defined _lxtub goto _lcTfNone
echo   [BACKUP] Task states -^> !_lxtub!
echo   Undo: Backups ^& status ^> 7 ^(this Maintenance_ file^).
set "_LOGMSG=MAINTENANCE task undo -> !_lxtub!" & call :LogVar _LOGMSG
for %%r in (!_lxtq!) do call :_lcTaskOne %%r
goto :eof

:_lcTfNone
echo   [FAIL] The task undo file could not be written - the tasks were left as they are.
call :CfaHint
set /a _FAILS+=1
goto :eof

:_lcTaskOne
set "_lxcmd=schtasks /Change /TN "!_lxk[%~1]!" /Enable"
call :RunVar _lxcmd
if "!_runrc!"=="0" set "_lcdid=1" & goto :eof
set "_lxp=!_lxk[%~1]!"
for %%t in ("!_lxp!") do set "_lxtn=%%~nxt" & set "_lxpar=%%~pt"
for %%t in ("!_lxpar!.") do set "_lxfol=%%~nxt"
echo   [FAIL] Task !_lxfol!\!_lxtn! could not be turned on ^(exit !_runrc!^).
set /a _FAILS+=1
goto :eof

:_lcTaskUndo
rem  Writes Maintenance_<n>.bat in the Telemetry_<n>.bat layout: one schtasks /Disable through :pt_do
rem  for each task in PT_LCT_TASKS that is disabled right now, and an honest [OK] / [WARN] count.
rem  _lxtrc: 0 = written, 3 = none of them is disabled (no file), 2 = Task Scheduler did not answer
rem  (no file: the states would be missing). _lxtub stays set only when the file landed.
set "_lxtub=" & set "_lxtrc=1"
if not exist "!BACKUP_DIR!\" goto :eof
set "_fnT=!BACKUP_DIR!\Maintenance_?.bat" & call :FreshName _lxtub
set "PT_LCT_UNDO=!_lxtub!" & set "PT_LCT_TASKS=!_lxtl!"
start "" /min /wait powershell -NoProfile -Command "$q=[char]34; $L=@('@echo off','setlocal',('set '+$q+'PT_OK=0'+$q),('set '+$q+'PT_FAIL=0'+$q),'rem  Sincript maintenance-task undo, written by the Leftover settings check.','rem  Disables again the scheduled tasks that check turned back on, each one only if it was','rem  disabled when this file was written. Read from Get-ScheduledTask by full task path, so','rem  nothing here depends on the display language. Safe to run more than once - from sincript','rem  (Backups and status, option 7) or an elevated prompt.',''); $n=0; $tk=@{}; try{ foreach($z in @(Get-ScheduledTask -TaskPath '\Microsoft\Windows\*' -ErrorAction Stop)){ $tk[[string]$z.TaskPath+[string]$z.TaskName]=[string]$z.State } }catch{ exit 2 }; foreach($p in @($env:PT_LCT_TASKS -split '\|')){ if(-not $tk.ContainsKey($p)){ $L+=('rem  task '+$p+' is not on this build') } elseif($tk[$p] -eq 'Disabled'){ $L+=('call :pt_do schtasks /Change /TN '+$q+$p+$q+' /Disable'); $n++ } else { $L+=('rem  task '+$p+' was not disabled when this file was written - left alone') } }; $L+=@('',('if '+$q+'%%PT_FAIL%%'+$q+'=='+$q+'0'+$q+' echo [OK] Restored %%PT_OK%% item(s).'),('if not '+$q+'%%PT_FAIL%%'+$q+'=='+$q+'0'+$q+' echo [WARN] %%PT_OK%% restored, %%PT_FAIL%% FAILED - see the [FAIL] lines above.'),('if not '+$q+'%%PT_FAIL%%'+$q+'=='+$q+'0'+$q+' echo        Re-run this file from an elevated prompt.'),('if '+$q+'%%~1'+$q+'=='+$q+$q+' pause'),'exit /b %%PT_FAIL%%','','rem  Flat on purpose: no ( ) block, so nothing here depends on delayed expansion.',':pt_do','%%*','if errorlevel 1 goto :pt_bad','set /a PT_OK+=1','exit /b',':pt_bad','set /a PT_FAIL+=1','echo   [FAIL] %%*','exit /b'); if($n -eq 0){ exit 3 }; Set-Content -LiteralPath $env:PT_LCT_UNDO -Value $L -Encoding ASCII"
set "_lxtrc=%errorlevel%"
set "PT_LCT_UNDO=" & set "PT_LCT_TASKS="
if not "!_lxtrc!"=="0" set "_lxtub="
if defined _lxtub if not exist "!_lxtub!" set "_lxtub="
goto :eof
rem =====================================================================================
rem  SERVICES: a group disabled behind a dependency check and an undo file (PRIV-01)
rem =====================================================================================
:SvcGroupOff
rem  %1 = NAME of a variable holding service names separated by |, %2 = a label for the screen and
rem  the log. By name: a service name can hold spaces and brackets (Intel's "Intel(R) SUR QC SAM"),
rem  and call would parse it a second time. Refused: the ::SVCREFUSE~ rows (every core service of
rem  the Leftover check, the protection and the update services), drivers, protected services and
rem  per-user copies. Every other service that needs one of them, directly or through another, is
rem  listed, and the user is asked once more. The Services_<n>.bat undo file is written BEFORE any
rem  change: each start type as it was (delayed-auto kept), and a start for what was running. Then
rem  sc config start= disabled, and sc stop for what runs. A per-user template is changed with sc
rem  config, as Microsoft documents; its copies running now (<name>_<id>) are stopped, and the
rem  template applies from the next sign-in. Counts _svfound _svchanged _svabsent _sverr. Exit 0:
rem  the change step ran, each failure counted in _FAILS; exit 1: declined, nothing to change, or no
rem  undo file - nothing was changed. %3 = S from a screen that says S skips the rest: S at the
rem  dependency question then declines and calls :YnSkip, and the caller checks _ynskip right after
rem  the call. Without it S there is a plain No.
set "_svchanged=0" & set "_sverr=0" & set "_svabsent=0" & set "_svfound=0"
set "_sglabel=%~2"
set "_sgskip=%~3"
if "!_ELEV!"=="0" goto _sgNoAdmin
if not exist "!BACKUP_DIR!\" goto _sgNoFolder
call :_svRefuseLoad || goto _sgNoRefuse
rem  The names by position: the worker answers by position, so no name comes back through its file.
set "_sgn=0"
set "_sgl=!%~1!"

:_sgSplit
set "_sgx=" & set "_sgr="
if defined _sgl for /f "eol=| tokens=1,* delims=|" %%a in ("!_sgl!") do set "_sgx=%%a" & set "_sgr=%%b"
if not defined _sgx goto _sgSplitDone
set /a _sgn+=1
set "_sgq!_sgn!=!_sgx!"
set "_sgl=!_sgr!"
goto _sgSplit

:_sgSplitDone
if "!_sgn!"=="0" goto _sgNone
set "_fnT=!TEMP!\pt_sg_?.txt" & call :FreshName _sgres
set "_fnT=!BACKUP_DIR!\Services_?.bat" & call :FreshName _sgbak
set "PT_SG_LIST=!%~1!" & set "PT_SG_REFUSE=!_svrefuse!" & set "PT_SG_LABEL=!_sglabel!"
set "PT_SG_BAK=!_sgbak!" & set "PT_SG_RES=!_sgres!"
echo   Checking the services and what needs them ^(a few seconds, no input accepted^)...
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; if(-not $env:PT_SG_RES -or -not $env:PT_SG_BAK){ exit 2 }; $q=[char]34; $o=New-Object System.Collections.Generic.List[string]; $sts=@{}; function SgKw($k){ if($null -eq $k){ return '' }; $s=$k.GetValue('Start'); if($null -eq $s){ return '' }; switch([int]$s){ 0{ return 'boot' } 1{ return 'system' } 2{ if([int]$k.GetValue('DelayedAutostart') -eq 1){ return 'delayed-auto' }; return 'auto' } 3{ return 'demand' } 4{ return 'disabled' } }; return '' }; function SgRun($n){ if($sts.ContainsKey($n)){ if($sts[$n] -eq 'Running'){ return 1 }; return 0 }; try{ if([string](Get-Service -Name ([Management.Automation.WildcardPattern]::Escape($n)) -ErrorAction Stop).Status -eq 'Running'){ return 1 } }catch{}; return 0 }; try{ $all=@{}; foreach($k in @(Get-ChildItem -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services' -ErrorAction SilentlyContinue)){ $all[$k.PSChildName]=$k }; if($all.Count -eq 0){ throw 'no services' }; foreach($x in @(Get-Service -ErrorAction SilentlyContinue)){ if([string]$x.Name){ $sts[[string]$x.Name]=[string]$x.Status } }; $rev=@{}; foreach($m in @($all.Keys)){ foreach($d in @($all[$m].GetValue('DependOnService'))){ if($d){ $d=[string]$d; if(-not $rev.ContainsKey($d)){ $rev[$d]=New-Object System.Collections.ArrayList }; [void]$rev[$d].Add($m) } } }; $ref=@{}; foreach($p in @([string]$env:PT_SG_REFUSE -split '\|')){ $i=$p.IndexOf('='); if($i -gt 0){ $ref[$p.Substring(0,$i)]=$p.Substring($i+1) } }; if($ref.Count -eq 0){ throw 'no refuse list' }; $req=@([string]$env:PT_SG_LIST -split '\|' | Where-Object { $_ -ne '' }); $grp=@{}; foreach($r in $req){ $grp[$r]=1 }; $lb=([string]$env:PT_SG_LABEL -replace '[^\x20-\x7e]','').Replace([string][char]37,''); $L=@('@echo off','setlocal',('set '+$q+'PT_OK=0'+$q),('set '+$q+'PT_FAIL=0'+$q),('rem  Sincript services undo: '+$lb+'.'),'rem  Puts back the start type each service had before sincript disabled it, and starts the','rem  ones that were running - each only if it was in that state beforehand. Read from the','rem  registry, so nothing here depends on the display language. Safe to run more than once -','rem  from sincript (Backups and status, Revert service changes) or an elevated prompt.',''); $chg=0; $tpls=0; for($i=0; $i -lt $req.Count; $i++){ $n=$req[$i]; $x=$i+1; if($n -match '[^\x20-\x7e]' -or $n -match '[\x21\x22\x25\x26\x2a\x3c\x3d\x3e\x3f\x5e\x7c\x7e]'){ $o.Add('REF|'+$x+'|odd'); continue }; if($ref.ContainsKey($n)){ $o.Add('REF|'+$x+'|'+$ref[$n]); continue }; $k=$all[$n]; if($null -eq $k -or $null -eq $k.GetValue('Type')){ $o.Add('ABS|'+$x); continue }; $ty=[int]$k.GetValue('Type'); if(($ty -band 0x80) -ne 0){ $o.Add('REF|'+$x+'|instance'); continue }; if(($ty -band 0x30) -eq 0){ $o.Add('REF|'+$x+'|driver'); continue }; if([int]$k.GetValue('LaunchProtected') -gt 0){ $o.Add('REF|'+$x+'|protected'); continue }; $kw=SgKw $k; if($kw -eq 'disabled'){ $o.Add('OFF|'+$x); continue }; if($kw -ne 'auto' -and $kw -ne 'delayed-auto' -and $kw -ne 'demand'){ $o.Add('REF|'+$x+'|start'); continue }; $tpl=0; if(($ty -band 0x40) -ne 0){ $tpl=1 }; $run=0; if($tpl -eq 0){ $run=SgRun $n }; $o.Add('CHG|'+$x+'|'+$kw+'|'+$run+'|'+$tpl); if($tpl -eq 1){ $pre=$n+'_'; foreach($m in @($all.Keys | Sort-Object)){ if($m.Length -gt $pre.Length -and $m.StartsWith($pre,[StringComparison]::OrdinalIgnoreCase)){ $h=$m.Substring($pre.Length); if($h -match '^[0-9a-fA-F]{1,16}$'){ $o.Add('INST|'+$x+'|'+$h+'|'+(SgRun $m)) } } } }; $seen=@{}; $todo=New-Object System.Collections.Queue; $todo.Enqueue($n); try{ foreach($d in @((Get-Service -Name ([Management.Automation.WildcardPattern]::Escape($n)) -ErrorAction Stop).DependentServices)){ if([string]$d.Name){ $seen[[string]$d.Name]=1 } } }catch{}; while($todo.Count -gt 0){ $c=$todo.Dequeue(); if($rev.ContainsKey($c)){ foreach($d in $rev[$c]){ if(-not $seen.ContainsKey($d)){ $seen[$d]=1; $todo.Enqueue($d) } } } }; $dl=New-Object System.Collections.Generic.List[string]; $dl2=New-Object System.Collections.Generic.List[string]; foreach($d in @($seen.Keys | Sort-Object)){ $b=$d -replace '_[0-9a-fA-F]+$',''; if($grp.ContainsKey($d) -or $grp.ContainsKey($b) -or $d -eq $n){ continue }; $dk=SgKw $all[$d]; if($dk -eq 'disabled'){ continue }; if($dk -eq ''){ $dk='unknown' }; $dr=SgRun $d; $rec='DEP|'+$x+'|'+(($d -replace '[^\x20-\x7e]','?') -replace '[\x21\x22\x25\x26\x3c\x3e\x5e\x7c]','?')+'|'+$dk+'|'+$dr; if($dr -eq 1 -or $dk -eq 'auto' -or $dk -eq 'delayed-auto'){ $dl.Add($rec) } else { $dl2.Add($rec) } }; foreach($r in $dl){ $o.Add($r) }; foreach($r in $dl2){ $o.Add($r) }; $nm=$n; if($n -match '[ (),;]'){ $nm=$q+$n+$q }; $L+=('rem  '+$n+': start type before sincript'); $L+=('call :pt_do sc config '+$nm+' start= '+$kw); if($tpl -eq 1){ $tpls++; $L+=('rem  '+$n+' is a per-user service template: Windows makes its per-user copy from it at the next sign-in') } elseif($run -eq 1){ $L+=('rem  '+$n+' was running at the time, so start it again'); $L+=('call :pt_start '+$nm) }; $chg++ }; if($chg -eq 0){ $o.Add('END|none') } else { $L+=@('',('if '+$q+'%%PT_FAIL%%'+$q+'=='+$q+'0'+$q+' echo [OK] Restored %%PT_OK%% item(s).'),('if not '+$q+'%%PT_FAIL%%'+$q+'=='+$q+'0'+$q+' echo [WARN] %%PT_OK%% restored, %%PT_FAIL%% FAILED - see the [FAIL] lines above.'),('if not '+$q+'%%PT_FAIL%%'+$q+'=='+$q+'0'+$q+' echo        Re-run this file from an elevated prompt.')); if($tpls -gt 0){ $L+='echo [i] Per-user services start again after you sign out and back in.' }; $L+=@(('if '+$q+'%%~1'+$q+'=='+$q+$q+' pause'),'exit /b %%PT_FAIL%%','','rem  Flat on purpose: no ( ) block, so nothing here depends on delayed expansion.',':pt_do','%%*','if errorlevel 1 goto :pt_bad','set /a PT_OK+=1','exit /b',':pt_bad','set /a PT_FAIL+=1','echo   [FAIL] %%*','exit /b','','rem  sc start exits 1056 for a service that is already running, which is the state wanted.',':pt_start','sc start %%1',('set '+$q+'PT_RC=%%errorlevel%%'+$q),('if '+$q+'%%PT_RC%%'+$q+'=='+$q+'1056'+$q+' goto :pt_started'),('if not '+$q+'%%PT_RC%%'+$q+'=='+$q+'0'+$q+' goto :pt_nostart'),':pt_started','set /a PT_OK+=1','exit /b 0',':pt_nostart','set /a PT_FAIL+=1','echo   [FAIL] sc start %%1 - exit %%PT_RC%%','exit /b'); try{ Set-Content -LiteralPath $env:PT_SG_BAK -Value $L -Encoding ASCII }catch{}; if(Test-Path -LiteralPath $env:PT_SG_BAK){ $o.Add('END|ok') } else { $o.Add('END|nobak') } } }catch{ $o.Clear(); $o.Add('END|error') }; $o | Out-File -LiteralPath $env:PT_SG_RES -Encoding ASCII"
set "PT_SG_LIST=" & set "PT_SG_REFUSE=" & set "PT_SG_LABEL=" & set "PT_SG_BAK=" & set "PT_SG_RES="
if not exist "!_sgres!" goto _sgNoAnswer
set "_sgend=" & set "_sgbad=" & set "_sgcn=0" & set "_sgin=0" & set "_sgdn=0" & set "_sgref=0"
rem  The answer lies in TEMP, which any process of this user can write: delayed expansion would drop
rem  a "!", so an answer holding one is refused, like any record outside the format.
(findstr /l /c:"^!" <"!_sgres!") >nul 2>&1
if not errorlevel 1 set "_sgbad=1"
if errorlevel 2 set "_sgbad=1"
for /f "usebackq tokens=1-5 delims=|" %%a in ("!_sgres!") do (
    set "_sgt1=%%a" & set "_sgt2=%%b" & set "_sgt3=%%c" & set "_sgt4=%%d" & set "_sgt5=%%e"
    if not defined _sgbad call :_sgRec
)
del "!_sgres!" >nul 2>&1
if not defined _sgend set "_sgbad=1"
if defined _sgbad goto _sgBadAnswer
if "!_sgend!"=="error" goto _sgListFail
set /a _svfound=_sgn-_svabsent
for /l %%i in (1,1,!_sgref!) do call :_sgShowRef %%i
if "!_sgend!"=="none" if "!_sgcn!"=="0" goto _sgNothing
if "!_sgcn!"=="0" goto _sgBadAnswer
if "!_sgend!"=="nobak" goto _sgNoBak
if not "!_sgend!"=="ok" goto _sgBadAnswer
rem  The undo file must be there and hold a restore line (call :pt_do) before anything changes.
if not exist "!_sgbak!" goto _sgNoBak
(findstr /c:"all :pt_do " <"!_sgbak!") >nul 2>&1 || goto _sgNoBak
if "!_sgdn!"=="0" goto _sgGo
echo   Other services need these, directly or through another one:
rem  The worker lists first the ones set to start or running now; a screen holds about a dozen.
for /l %%i in (1,1,!_sgdn!) do if %%i LEQ 12 call :_sgShowDep %%i
set /a _sgx=_sgdn-12
if !_sgx! GTR 0 echo          ... and !_sgx! more ^(System tools ^> 5 shows what needs a service^).
echo   With these disabled, the services above fail to start or stop working.
set "_c="
set "_askQ=Disable them anyway? (Y/N): "
call :Ask _c
if /i "!_c!"=="S" if /i "!_sgskip!"=="S" call :YnSkip
if /i not "!_c!"=="Y" goto _sgDeclined

:_sgGo
echo   [BACKUP] Services -^> !_sgbak!
echo            Undo: Backups ^& status ^> Revert service changes.
set "_LOGMSG=SERVICES backup -> !_sgbak!" & call :LogVar _LOGMSG
for /l %%i in (1,1,!_sgcn!) do call :_sgOne %%i
if "!_svchanged!"=="0" goto _sgAllFailed
if not "!_sverr!"=="0" echo   [WARN] !_sglabel!: disabled !_svchanged! of !_sgcn!; see the [FAIL] lines.
if "!_sverr!"=="0" echo   [OK] !_sglabel!: disabled !_svchanged!.
call :RestartNote
call :Log "SERVICES !_sglabel!: changed=!_svchanged! failed=!_sverr! found=!_svfound! absent=!_svabsent!"
exit /b 0

:_sgDeclined
del "!_sgbak!" >nul 2>&1
if exist "!_sgbak!" echo   [i] The unused undo file could not be removed: !_sgbak!
echo   [i] Nothing was changed.
call :Log "SERVICES !_sglabel!: declined at the dependency check"
exit /b 1

:_sgNothing
echo   [i] !_sglabel!: nothing to change, so no undo file was needed.
call :Log "SERVICES !_sglabel!: nothing to change"
exit /b 1

:_sgNone
echo   [SKIP] !_sglabel!: no service was named.
exit /b 1

:_sgAllFailed
rem  Nothing changed, so the undo file would claim changes sincript never made - the Leftover
rem  check reads these files to tell its own work from a leftover - and it goes.
del "!_sgbak!" >nul 2>&1
echo         [FAIL] Windows refused every change - nothing was disabled. See the log.
call :Log "FAIL: SERVICES !_sglabel! - Windows refused every change"
exit /b 0

:_sgNoAdmin
echo         [FAIL] Changing services needs Administrator - nothing was changed.
call :Log "FAIL: SERVICES !_sglabel! - not elevated"
set /a _FAILS+=1
exit /b 1

:_sgNoFolder
echo         [FAIL] There is no backup folder for the undo file - nothing was changed.
call :Log "FAIL: SERVICES !_sglabel! - no backup folder"
set /a _FAILS+=1
exit /b 1

:_sgNoRefuse
echo         [FAIL] The list of services never to disable could not be read - nothing was changed.
call :Log "FAIL: SERVICES !_sglabel! - no ::SVCREFUSE~ row read"
set /a _FAILS+=1
exit /b 1

:_sgNoAnswer
echo         [FAIL] PowerShell returned no answer - nothing was checked or changed.
del "!_sgbak!" >nul 2>&1
call :Log "FAIL: SERVICES !_sglabel! - no worker answer"
set /a _FAILS+=1
exit /b 1

:_sgListFail
echo         [FAIL] The service list could not be read - nothing was changed.
del "!_sgbak!" >nul 2>&1
call :Log "FAIL: SERVICES !_sglabel! - the service list could not be read"
set /a _FAILS+=1
exit /b 1

:_sgBadAnswer
echo         [FAIL] The worker's answer is not in its format - nothing was changed.
del "!_sgbak!" >nul 2>&1
call :Log "FAIL: SERVICES !_sglabel! - malformed worker answer"
set /a _FAILS+=1
exit /b 1

:_sgNoBak
echo         [FAIL] The undo file could not be written - nothing was changed.
call :CfaHint
del "!_sgbak!" >nul 2>&1
call :Log "FAIL: SERVICES !_sglabel! - undo file not written"
set /a _FAILS+=1
exit /b 1

:_sgRec
rem  One answer record in _sgt1.._sgt5, never call arguments: call would parse what the worker
rem  wrote a second time. Every record but END names a service by its position, 1 to _sgn.
if "!_sgt1!"=="END" set "_sgend=!_sgt2!" & goto :eof
if defined _sgend set "_sgbad=1" & goto :eof
set "_sgi=!_sgt2!"
if not defined _sgi set "_sgbad=1" & goto :eof
set "_sgnd="
for /f "eol=0 delims=0123456789" %%x in ("!_sgi!") do set "_sgnd=1"
if defined _sgnd set "_sgbad=1" & goto :eof
if "!_sgi:~0,1!"=="0" set "_sgbad=1" & goto :eof
if not "!_sgi:~3!"=="" set "_sgbad=1" & goto :eof
if !_sgi! GTR !_sgn! set "_sgbad=1" & goto :eof
if "!_sgt1!"=="CHG" goto _sgRecChg
if "!_sgt1!"=="INST" goto _sgRecInst
if "!_sgt1!"=="DEP" goto _sgRecDep
if "!_sgt1!"=="REF" goto _sgRecRef
if "!_sgt1!"=="OFF" set "_sgt3=off" & goto _sgRecRef
if "!_sgt1!"=="ABS" set /a _svabsent+=1 & set "_sgt3=absent" & goto _sgRecRef
set "_sgbad=1"
goto :eof

:_sgRecChg
rem  CHG|i|start type before|running 1/0|per-user template 1/0
set /a _sgcn+=1
set "_sgc!_sgcn!=!_sgi!"
set "_sgcr!_sgcn!=!_sgt4!"
set "_sgct!_sgcn!=!_sgt5!"
goto :eof

:_sgRecInst
rem  INST|i|hex id|running 1/0: the per-user copy <name>_<id> of template i. The name is put together
rem  here, so the file can add no more than a hex id to it.
set "_sgh=!_sgt3!"
if not defined _sgh set "_sgbad=1" & goto :eof
set "_sgnd="
for /f "eol=0 delims=0123456789abcdefABCDEF" %%x in ("!_sgh!") do set "_sgnd=1"
if defined _sgnd set "_sgbad=1" & goto :eof
if not "!_sgh:~16!"=="" set "_sgbad=1" & goto :eof
set /a _sgin+=1
set "_sgip!_sgin!=!_sgi!"
set "_sgiv!_sgin!=!_sgq%_sgi%!_!_sgh!"
set "_sgir!_sgin!=!_sgt4!"
goto :eof

:_sgRecDep
rem  DEP|i|name|start type|running 1/0: shown, never acted on.
if !_sgdn! GEQ 200 goto :eof
set /a _sgdn+=1
set "_sgdp!_sgdn!=!_sgi!"
set "_sgdv!_sgdn!=!_sgt3!"
set "_sgdk!_sgdn!=!_sgt4!"
set "_sgdr!_sgdn!=!_sgt5!"
goto :eof

:_sgRecRef
rem  REF|i|why, OFF|i (why off) or ABS|i (why absent): left alone, and said so.
set /a _sgref+=1
set "_sgrf!_sgref!=!_sgi!"
set "_sgrw!_sgref!=!_sgt3!"
goto :eof

:_sgShowRef
rem  %1 = a position in the left-alone list (a counter, never file data).
set "_sgx=!_sgrf%~1!"
for %%x in (!_sgx!) do set "_sgv=!_sgq%%x!"
set "_sgw=!_sgrw%~1!"
if "!_sgw!"=="absent" echo   [i] !_sgv! is not on this PC.
if "!_sgw!"=="absent" goto :eof
if "!_sgw!"=="off" echo   [SKIP] !_sgv!: already disabled.
if "!_sgw!"=="off" goto :eof
set "_sgwhy=sincript does not disable it"
if "!_sgw!"=="core" set "_sgwhy=Windows needs it to run"
if "!_sgw!"=="prot" set "_sgwhy=it protects this PC"
if "!_sgw!"=="upd" set "_sgwhy=Windows Update and installers need it"
if "!_sgw!"=="driver" set "_sgwhy=it is a driver"
if "!_sgw!"=="instance" set "_sgwhy=it is a per-user copy; its template is what to change"
if "!_sgw!"=="protected" set "_sgwhy=Windows protects it and refuses changes"
if "!_sgw!"=="odd" set "_sgwhy=its name holds characters an undo file cannot carry"
if "!_sgw!"=="start" set "_sgwhy=its start type is not one an undo file can put back"
echo   [SKIP] !_sgv!: !_sgwhy!.
goto :eof

:_sgShowDep
rem  %1 = a position in the dependents list (a counter, never file data).
set "_sgx=!_sgdp%~1!"
for %%x in (!_sgx!) do set "_sgv=!_sgq%%x!"
set "_sgk=!_sgdk%~1!"
set "_sgtag=[i]   "
set "_sgkn=Manual"
if "!_sgk!"=="auto" set "_sgkn=Automatic" & set "_sgtag=[WARN]"
if "!_sgk!"=="delayed-auto" set "_sgkn=Automatic, delayed" & set "_sgtag=[WARN]"
if "!_sgk!"=="boot" set "_sgkn=Boot" & set "_sgtag=[WARN]"
if "!_sgk!"=="system" set "_sgkn=System" & set "_sgtag=[WARN]"
if "!_sgk!"=="unknown" set "_sgkn=start type unknown"
set "_sgst=not running"
if "!_sgdr%~1!"=="1" set "_sgst=running now" & set "_sgtag=[WARN]"
echo   !_sgtag! !_sgdv%~1! needs !_sgv! ^(!_sgkn!, !_sgst!^)
goto :eof

:_sgOne
rem  %1 = a position in the change list (a counter, never file data). The command reaches sc through
rem  :RunVar, by name, so brackets and spaces in the service name stay data.
set "_sgx=!_sgc%~1!"
for %%x in (!_sgx!) do set "_sgv=!_sgq%%x!"
set "_sgcmd=sc config "!_sgv!" start= disabled"
call :RunVar _sgcmd
if not "!_runrc!"=="0" goto _sgOneFail
set /a _svchanged+=1
if "!_sgct%~1!"=="1" goto _sgOneInst
if not "!_sgcr%~1!"=="1" goto :eof
set "_sgcmd=sc stop "!_sgv!""
call :RunVar _sgcmd
if not "!_runrc!"=="0" echo   [i] !_sgv! did not stop now ^(exit !_runrc!^) - it stays off from the next start.
goto :eof

:_sgOneInst
rem  A template's copies that run now are stopped, so the change shows before the next sign-in.
for /l %%k in (1,1,!_sgin!) do if "!_sgip%%k!"=="!_sgx!" if "!_sgir%%k!"=="1" call :_sgStop %%k
goto :eof

:_sgOneFail
set /a _sverr+=1
set /a _FAILS+=1
echo         [FAIL] !_sgv!: sc config refused it ^(exit !_runrc!^) - left as it was.
set "_LOGMSG=FAIL: SERVICES !_sgv! - start type not changed, exit !_runrc!" & call :LogVar _LOGMSG
goto :eof

:_sgStop
rem  %1 = a position in the per-user copies list (a counter, never file data).
set "_sgcmd=sc stop "!_sgiv%~1!""
call :RunVar _sgcmd
if not "!_runrc!"=="0" echo   [i] !_sgiv%~1! did not stop now ^(exit !_runrc!^) - Windows ends it at sign-out.
goto :eof

:_svRefuseLoad
rem  The ::SVCREFUSE~name~kind rows at the end of this file into _svrefuse as |name=kind|..., once a
rem  session; kind is core, prot or upd. errorlevel 1 when no row was read: then nothing is disabled.
rem  The file goes to findstr as redirected input, as :_tipLoad reads it, for a path in any alphabet.
if defined _svrefuse exit /b 0
for /f "tokens=2,3 delims=~" %%a in ('^(findstr /b /c:"::SVCREFUSE~" ^<"%%_SELFPATH%%"^) 2^>nul') do set "_svrefuse=!_svrefuse!|%%a=%%b"
if not defined _svrefuse exit /b 1
exit /b 0
rem =====================================================================================
rem  ACTION: what depends on a service (System tools > 5, read-only)
rem =====================================================================================
:SvcDepends
cls
call :Logo
echo ==================================  What depends on a service  ===================================
echo  Read-only: what one service needs to run, and which services need it - directly, or through
echo  another service. Nothing is changed here. Type the name services.msc shows under Properties
echo  ^> Service name ^(Spooler, say^), or the display name exactly ^(Print Spooler^).
echo ==================================================================================================
set "_svdn="
set /p "_svdn=Service name (Enter = back): "
if not defined _svdn goto MenuTools
set "_svdn=!_svdn:"=!"
if not defined _svdn goto SvcDepends
if "!_svdn: =!"=="" goto SvcDepends
call :_svRefuseLoad
set "_fnT=!TEMP!\pt_svd_?.txt" & call :FreshName _svdres
set "PT_SVD_NAME=!_svdn!" & set "PT_SVD_REFUSE=!_svrefuse!" & set "PT_SVD_RES=!_svdres!"
echo   Reading the services ^(a few seconds, no input accepted^)...
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; if(-not $env:PT_SVD_RES){ exit 2 }; function Wu8($p){ [IO.File]::WriteAllLines($p,[string[]]@($input),(New-Object Text.UTF8Encoding $false)) }; function SdKw($k){ if($null -eq $k){ return 'not on this PC' }; $s=$k.GetValue('Start'); if($null -eq $s){ return 'unknown' }; switch([int]$s){ 0{ return 'Boot' } 1{ return 'System' } 2{ if([int]$k.GetValue('DelayedAutostart') -eq 1){ return 'Automatic, delayed' }; return 'Automatic' } 3{ return 'Manual' } 4{ return 'Disabled' } }; return 'unknown' }; $sts=@{}; function SdSt($n){ if($sts.ContainsKey($n)){ return $sts[$n] }; try{ return [string](Get-Service -Name ([Management.Automation.WildcardPattern]::Escape($n)) -ErrorAction Stop).Status }catch{ return '-' } }; $o=New-Object System.Collections.Generic.List[string]; try{ $all=@{}; foreach($k in @(Get-ChildItem -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services' -ErrorAction SilentlyContinue)){ $all[$k.PSChildName]=$k }; if($all.Count -eq 0){ throw 'no services' }; foreach($x in @(Get-Service -ErrorAction SilentlyContinue)){ if([string]$x.Name){ $sts[[string]$x.Name]=[string]$x.Status } }; $n=([string]$env:PT_SVD_NAME).Trim(); $k=$all[$n]; if($null -eq $k -or $null -eq $k.GetValue('Type')){ $g=@(Get-Service -DisplayName ([Management.Automation.WildcardPattern]::Escape($n)) -ErrorAction SilentlyContinue); if($g.Count -eq 1){ $k=$all[[string]$g[0].Name] } }; if($null -eq $k -or $null -eq $k.GetValue('Type')){ $o.Add('  [i] No service is named '+$n+'. Type its service name, or its display name exactly.') } else { $n=$k.PSChildName; $ty=[int]$k.GetValue('Type'); $dn=''; try{ $dn=[string](Get-Service -Name ([Management.Automation.WildcardPattern]::Escape($n)) -ErrorAction Stop).DisplayName }catch{}; $o.Add('  '+$n+'   '+$dn); $o.Add('  Start type: '+(SdKw $k)+'    State: '+(SdSt $n)); $why=@{core='Windows needs it to run';prot='it protects this PC';upd='Windows Update and installers need it'}; foreach($p in @([string]$env:PT_SVD_REFUSE -split '\|')){ $i=$p.IndexOf('='); if($i -gt 0 -and $p.Substring(0,$i) -eq $n){ $o.Add('  [i] sincript never disables it: '+$why[$p.Substring($i+1)]+'.') } }; if(($ty -band 0x80) -ne 0){ $o.Add('  [i] A per-user copy: Windows makes it from its template at sign-in and removes it at sign-out.') } elseif(($ty -band 0x40) -ne 0){ $o.Add('  [i] A per-user service template: each signed-in user runs a copy, its name plus an id.') }; if(($ty -band 0x30) -eq 0){ $o.Add('  [i] A driver, not a service program.') }; $o.Add(''); $o.Add('  It needs these to run:'); $need=@(@($k.GetValue('DependOnService')) | Where-Object { $_ }); $grpn=@(@($k.GetValue('DependOnGroup')) | Where-Object { $_ }); foreach($d in $need){ $o.Add(('    {0,-40} {1,-20} {2}' -f [string]$d,(SdKw $all[[string]$d]),(SdSt ([string]$d)))) }; foreach($gn in $grpn){ $o.Add('    the load-order group '+$gn) }; if($need.Count -eq 0 -and $grpn.Count -eq 0){ $o.Add('    nothing') }; $rev=@{}; foreach($m in @($all.Keys)){ foreach($d in @($all[$m].GetValue('DependOnService'))){ if($d){ $d=[string]$d; if(-not $rev.ContainsKey($d)){ $rev[$d]=New-Object System.Collections.ArrayList }; [void]$rev[$d].Add($m) } } }; $dir=@{}; if($rev.ContainsKey($n)){ foreach($d in $rev[$n]){ $dir[$d]=1 } }; $seen=@{}; $todo=New-Object System.Collections.Queue; $todo.Enqueue($n); while($todo.Count -gt 0){ $c=$todo.Dequeue(); if($rev.ContainsKey($c)){ foreach($d in $rev[$c]){ if(-not $seen.ContainsKey($d) -and $d -ne $n){ $seen[$d]=1; $todo.Enqueue($d) } } } }; try{ foreach($d in @((Get-Service -Name ([Management.Automation.WildcardPattern]::Escape($n)) -ErrorAction Stop).DependentServices)){ if([string]$d.Name -and -not $seen.ContainsKey([string]$d.Name)){ $seen[[string]$d.Name]=1 } } }catch{}; $o.Add(''); $o.Add('  These need it - directly, or through another service (*):'); $rows=New-Object System.Collections.Generic.List[string]; $more=0; foreach($d in @($seen.Keys | Sort-Object)){ if($dir.ContainsKey($d)){ $rows.Add(('    {0,-40} {1,-20} {2}' -f $d,(SdKw $all[$d]),(SdSt $d))) } }; foreach($d in @($seen.Keys | Sort-Object)){ if(-not $dir.ContainsKey($d)){ $w=SdKw $all[$d]; $t=SdSt $d; if($t -eq 'Running' -or $w -like 'Automatic*'){ $rows.Add(('  * {0,-40} {1,-20} {2}' -f $d,$w,$t)) } else { $more++ } } }; if($rows.Count -eq 0 -and $more -eq 0){ $o.Add('    nothing') } else { foreach($r in @($rows | Select-Object -First 12)){ $o.Add($r) }; if($rows.Count -gt 12){ $more+=$rows.Count-12 }; if($more -gt 0){ $o.Add('    ... and '+$more+' more: services.msc lists them all, on the Dependencies tab.') }; $o.Add(''); $o.Add('  Disabling it would stop the ones not set to Disabled from starting or working.') } } }catch{ $o.Clear(); $o.Add('  [FAIL] The service list could not be read - nothing is shown.') }; $o | Wu8 $env:PT_SVD_RES"
set "PT_SVD_NAME=" & set "PT_SVD_REFUSE=" & set "PT_SVD_RES="
echo.
if not exist "!_svdres!" goto _svdNoAnswer
for %%F in ("!_svdres!") do if %%~zF EQU 0 goto _svdNoAnswer
call :Utf8On
type "!_svdres!"
call :Utf8Off
del "!_svdres!" >nul 2>&1
echo.
call :Pause
goto SvcDepends

:_svdNoAnswer
echo   [FAIL] PowerShell returned no answer - nothing could be read.
del "!_svdres!" >nul 2>&1
call :Pause
goto SvcDepends
rem =====================================================================================
rem  ACTION: revert service changes (Backups & status > 9, from a Services_*.bat undo file)
rem =====================================================================================
:RestoreServicesBackup
cls
call :Logo
echo =======================  Revert service changes (from a Services backup)  ========================
echo  Runs one of the Services_*.bat undo files sincript writes before it disables services: the
echo  per-user sync services ^(Privacy^) and the Intel / AMD usage-report services ^(Advanced^).
echo  Each one puts back the start type every service had and starts the ones that were running;
echo  a service that was already disabled is not in it. Per-user services return at the next sign-in.
echo ==================================================================================================
set "_rsvn=0"
set "_rlist=!TEMP!\pt_rlist_%RANDOM%%RANDOM%.txt"
rem  Oldest first: each change writes a file holding the state of that moment, so the oldest holds the
rem  state before sincript's first change. The names go through a file and come back with set /p,
rem  which keeps a "!" and every "^"; UTF-8 keeps another alphabet's letters. Each line says how much it
rem  restores (its call :pt_ lines); the find child reads the whole path itself.
call :Utf8On
for %%o in ("!_rlist!") do (
    setlocal DisableDelayedExpansion
    type nul >"%%~o"
    for /f "delims=" %%F in ('dir /b /a-d /od "%%BACKUP_DIR%%\Services_*.bat" 2^>nul') do >>"%%~o" echo(%%F
    endlocal
)
for /f %%n in ('find /c /v "" ^< "%%_rlist%%" 2^>nul') do set "_rsvn=%%n"
<"!_rlist!" (for /l %%I in (1,1,!_rsvn!) do set "_rsvnm[%%I]=" & set /p "_rsvnm[%%I]=")
call :Utf8Off
del "!_rlist!" >nul 2>&1
for /l %%I in (1,1,!_rsvn!) do (
    set "_rsvf[%%I]=!BACKUP_DIR!\!_rsvnm[%%I]!"
    for %%G in ("!_rsvf[%%I]!") do set "_rsvdt[%%I]=%%~tG"
    set "_rsvrn[%%I]=0"
    set "_rsvcur=!_rsvf[%%I]!"
    for /f %%c in ('find /c "all :pt_" ^< "%%_rsvcur%%" 2^>nul') do set "_rsvrn[%%I]=%%c"
)
set "_rsvcur="
if "%_rsvn%"=="0" (
    echo  No service backups were found in:
    echo     !BACKUP_DIR!
    echo.
    echo  One is written automatically the next time sincript disables a group of services.
    call :Pause
    goto MenuBackups
)
echo  Service backups, oldest first - the oldest is from before sincript's first change:
for /l %%I in (1,1,%_rsvn%) do set "_rsvls[%%I]=!_rsvnm[%%I]!   !_rsvdt[%%I]!   restores !_rsvrn[%%I]!"
set "_lpArr=_rsvls" & set "_lpN=%_rsvn%" & set "_lpFrom=1"
call :ListPage
echo     0.  Back
echo ==================================================================================================

:RestoreServicesBackup_ask
set "sel="
call :Pick
if not defined sel call :NoInput || goto ExitScript
if not defined sel goto RestoreServicesBackup_ask
if "!sel!"=="0" goto MenuBackups
if /i "!sel!"=="M" goto _rsvMore
set "_rsvfile=" & set "_rsvcnt="
for /l %%I in (1,1,%_rsvn%) do if "!sel!"=="%%I" set "_rsvfile=!_rsvf[%%I]!" & set "_rsvcnt=!_rsvrn[%%I]!"
if not defined _rsvfile goto RestoreServicesBackup_ask
if "!_rsvcnt!"=="0" (
    echo.
    echo [i] That file restores nothing. Pick another one, or set the services back in services.msc.
    goto RestoreServicesBackup_ask
)
echo.
echo  About to run:
echo     !_rsvfile!
set "_cc="
set "_askQ=Proceed? (Y/N): "
call :Ask _cc
if /i not "!_cc!"=="Y" goto MenuBackups
rem  Leave _RUNTRACK clear: nothing here goes through :Run, and only :Summary would clear it.
set "_FAILS=0" & set "_RUNTRACK="
set "_LOGMSG=SERVICES revert from !_rsvfile!" & call :LogVar _LOGMSG
rem  Child cmd, not call, so a syntax error in the file cannot end sincript; /q skips its pause.
rem  /v:off: the file is written for plain expansion, not delayed. The child reads _rsvfile itself.
cmd /d /v:off /s /c ""%%_rsvfile%%" /q"
if errorlevel 1 (
    echo [WARN] The undo file reported a failure. Re-run it from an elevated prompt, or set the
    echo        services back in services.msc.
    set "_LOGMSG=FAIL: services revert !_rsvfile!" & call :LogVar _LOGMSG
) else (
    echo [OK] The undo file ran without a failure - its own line above says what it restored.
    set "_LOGMSG=OK: services revert !_rsvfile!" & call :LogVar _LOGMSG
)
echo.
call :Pause
goto MenuBackups

:_rsvMore
echo --------------------------------------------------------------------------------------------------
call :ListPage
echo     0.  Back
goto RestoreServicesBackup_ask
rem =====================================================================================
rem  PROBE: is this PC managed by an organization? (PRIV-46; warning-only)
rem =====================================================================================
:MgmtCheck
rem  MANAGED = domain, entra or mdm - the first that holds - or empty; MANAGED_ALL = every kind found,
rem  joined by +, or none. Nothing is blocked on it. It also decides which Leftover findings are
rem  start: a PowerShell start costs 2-3 s, and Win32_ComputerSystem.PartOfDomain took 3.4 s here.
set "MANAGED=" & set "MANAGED_ALL=" & set "_mgDom=" & set "_mgEnt=" & set "_mgMdm="
rem  Domain: Group Policy keeps the PC's Active Directory name (CN=...,DC=...) in its machine state;
rem  outside a domain it is empty. A PC joined since its last policy refresh does not show it yet.
set "_mgv="
for /f "tokens=1,2,*" %%a in ('reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Group Policy\State\Machine" /v Distinguished-Name 2^>nul') do if /i "%%a"=="Distinguished-Name" if /i "%%b"=="REG_SZ" set "_mgv=%%c"
if defined _mgv set "_mgDom=1"
rem  Entra ID: a joined PC, a hybrid-joined one too, has a subkey per join under JoinInfo.
for /f "delims=" %%k in ('reg query "HKLM\SYSTEM\CurrentControlSet\Control\CloudDomainJoin\JoinInfo" 2^>nul') do (set "_mgk=%%k" & if not "!_mgk:\JoinInfo\=!"=="!_mgk!" set "_mgEnt=1")
rem  MDM: an enrolment with a server behind it - a DiscoveryServiceFullURL and EnrollmentState 1.
rem  Windows 11 keeps enrolments of its own (ProviderID Local_Management, Local, Cloud and Deploy
rem  Authority, state 1) with no URL, so a ProviderID alone would call every PC managed.
set "_mgkey=" & set "_mgkid="
for /f "tokens=1,2,*" %%a in ('reg query "HKLM\SOFTWARE\Microsoft\Enrollments" /s /v DiscoveryServiceFullURL 2^>nul') do (set "_mgt1=%%a" & set "_mgt2=%%b" & set "_mgt3=%%c" & call :_mgEnr)
if defined _mgDom set "MANAGED_ALL=!MANAGED_ALL!+domain"
if defined _mgEnt set "MANAGED_ALL=!MANAGED_ALL!+entra"
if defined _mgMdm set "MANAGED_ALL=!MANAGED_ALL!+mdm"
if defined MANAGED_ALL set "MANAGED_ALL=!MANAGED_ALL:~1!"
if not defined MANAGED_ALL set "MANAGED_ALL=none"
if defined _mgMdm set "MANAGED=mdm"
if defined _mgEnt set "MANAGED=entra"
if defined _mgDom set "MANAGED=domain"
call :Log "Management (domain / Entra ID / MDM): !MANAGED_ALL!"
goto :eof

:_mgEnr
rem  One line of the Enrollments search in _mgt1.._mgt3: an enrolment's key, or that key's URL.
if defined _mgMdm goto :eof
if not defined _mgt1 goto :eof
set "_mgr=!_mgt1:*\Microsoft\Enrollments\=!"
if not "!_mgr!"=="!_mgt1!" goto _mgEnrKey
if /i not "!_mgt1!"=="DiscoveryServiceFullURL" goto :eof
if /i not "!_mgt2!"=="REG_SZ" goto :eof
if not defined _mgt3 goto :eof
if not defined _mgkey goto :eof
set "_mgs="
for /f "tokens=1-3" %%a in ('reg query "!_mgkey!" /v EnrollmentState 2^>nul') do if /i "%%a"=="EnrollmentState" if /i "%%b"=="REG_DWORD" set "_mgs=%%c"
if /i "!_mgs!"=="0x1" set "_mgMdm=1"
goto :eof

:_mgEnrKey
rem  Only an enrolment's own key, one level below Enrollments: deeper keys hold other data.
set "_mgkey=" & set "_mgkid="
if not defined _mgr goto :eof
if not "!_mgr:\=!"=="!_mgr!" goto :eof
set "_mgkey=!_mgt1!" & set "_mgkid=!_mgr!"
goto :eof

:MgmtAdvisory
rem  Before a service change: warning only, never a block; silent when :MgmtCheck found nothing.
rem  The question after it keeps its default, No.
if not defined MANAGED goto :eof
if "!MANAGED!"=="domain" echo   [ADVISORY] Domain-joined PC: its IT policies may need these services. Enter answers No.
if "!MANAGED!"=="entra" echo   [ADVISORY] Entra ID-joined PC: its IT policies may need these services. Enter answers No.
if "!MANAGED!"=="mdm" echo   [ADVISORY] Work or school MDM enrolment: its policies may need these services. Enter answers No.
goto :eof

:MgmtShow
rem  Status: what :MgmtCheck found at start-up. It drives the [ADVISORY] before service
rem  changes, and which Leftover findings are offered for a fix.
echo [Management]  (drives the [ADVISORY] before service changes and Leftover fixes)
if not defined MANAGED echo   None found in the registry.
if defined _mgDom echo   Domain   = joined to an Active Directory domain ^(Group Policy names the PC^)
if defined _mgEnt echo   Entra ID = joined to Microsoft Entra ID
if defined _mgMdm echo   MDM      = enrolled in device management by a work or school account
goto :eof
rem =====================================================================================
rem  HELPERS: Manage startup programs - the pager, the task worker and the service worker
rem =====================================================================================
:_suPage
rem  One page of the startup list: 11 rows from _suFrom, a section heading above each section's first
rem  row on the page, and an M line while there is more. After mode con a classic console keeps no
rem  scrollback, so a long list would push the first entries off the screen for good (as :ListPage).
set /a "_suTo=_suFrom+10"
if !_suTo! gtr !_sn! set "_suTo=!_sn!"
set "_suPrev="
for /l %%I in (!_suFrom!,1,!_suTo!) do (
    if not "!_skd[%%I]!"=="!_suPrev!" (
        if "!_skd[%%I]!"=="A" echo  [Run keys and Startup folders]
        if "!_skd[%%I]!"=="T" echo  [Scheduled tasks that run at sign-in or at boot, outside \Microsoft\]
        if "!_skd[%%I]!"=="S" echo  [Services that are not part of Windows or of Microsoft software]
    )
    set "_suPrev=!_skd[%%I]!"
    call :_suShow %%I
)
if !_sn! gtr 11 echo     M.  More ^(!_suFrom!-!_suTo! of !_sn! shown^)
set /a "_suFrom=_suTo+1"
if !_suFrom! gtr !_sn! set "_suFrom=1"
goto :eof

:StartupTaskWorker
rem  %1 = list | toggle   %2 = 1-based index into the task list (toggle; ignored for list).
rem  PowerShell worker, minimized. Scheduled tasks outside \Microsoft\ with an enabled sign-in or
rem  boot trigger (one switched off in Task Scheduler fires at neither), in a fixed sorted order,
rem  read from Get-ScheduledTask, never from localized text; a Task Scheduler that did not answer
rem  is 0 in the status file, not an empty list. A task is switched by index only while a SHA-256
rem  fingerprint of the task list (each task's path, name and state) matches the one shown (exit 3
rem  otherwise), and only after its Startup_<n>.bat undo file landed; the new state is read back.
rem  Names never pass through cmd. Exit 0 switched, 1 refused or not confirmed, 2 undo file not
rem  written, 3 list changed, 4 nothing can record the undo (no backup folder, or a name an undo
rem  file cannot hold).
set "PT_ST_MODE=%~1"
set "PT_ST_IDX=%~2"
set "PT_ST_LIST=!_stlist!"
set "PT_ST_STAT=!_ststat!"
set "PT_ST_RES=!_sures!"
set "PT_ST_SIG=!_stsigf!"
set "PT_ST_SIGIN=!_stsigv!"
set "PT_ST_UNDO=!_suundo!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; function Wu8($p){ [IO.File]::WriteAllLines($p,[string[]]@($input),(New-Object Text.UTF8Encoding $false)) }; function StDn($s){ ([string]$s) -replace '[\x00-\x1f\x7f]','?' -replace '[\x21\x22\x25\x26\x3c\x3e\x5e\x7c]','?' }; function StSt($t){ if([string]$t.State -eq 'Disabled'){ 'Disabled' } else { 'Enabled' } }; $tok=1; $TL=@(); try{ $all=@(Get-ScheduledTask -ErrorAction Stop) }catch{ if($_.CategoryInfo.Category -ne 'ObjectNotFound'){ $tok=0 }; $all=@() }; foreach($t in @($all | Sort-Object TaskPath,TaskName)){ if([string]$t.TaskPath -like '\Microsoft\*'){ continue }; $k=@($t.Triggers | ForEach-Object { if($_ -and $_.Enabled -ne $false){ [string]$_.CimClass.CimClassName } }); $lg=$k -contains 'MSFT_TaskLogonTrigger'; $bt=$k -contains 'MSFT_TaskBootTrigger'; if($lg -or $bt){ $TL+=,@($t,$lg,$bt) } }; $sg=[BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::Unicode.GetBytes((($TL | ForEach-Object { [string]$_[0].TaskPath+[string]$_[0].TaskName+'='+(StSt $_[0]) }) -join ';')))).Replace('-',''); if($env:PT_ST_MODE -eq 'toggle'){ if($tok -eq 0){ 'Task Scheduler did not answer, so nothing was changed.' | Wu8 $env:PT_ST_RES; exit 1 }; if(-not $env:PT_ST_SIGIN -or $env:PT_ST_SIGIN -ne $sg){ 'The task list changed since it was displayed, or it could not be checked. Nothing was modified. The refreshed list is shown below; pick again.' | Wu8 $env:PT_ST_RES; exit 3 }; $n=0; try{ $n=[int]$env:PT_ST_IDX }catch{ $n=0 }; if($n -lt 1 -or $n -gt $TL.Count){ 'Entry not found - the task list changed. Nothing was modified.' | Wu8 $env:PT_ST_RES; exit 3 }; $x=$TL[$n-1][0]; $f=[string]$x.TaskPath+[string]$x.TaskName; $cur=StSt $x; if($f -cnotmatch '^[\x20-\x7e]+$' -or $f -match '[\x21\x22\x25\x5e]'){ ((StDn $f)+' : its name holds a character an undo file cannot record, so nothing was changed. Use Task Scheduler for this one.') | Wu8 $env:PT_ST_RES; exit 4 }; if(-not $env:PT_ST_UNDO){ 'There is no backup folder for the undo file, so nothing was changed.' | Wu8 $env:PT_ST_RES; exit 4 }; $q=[char]34; $ua='/Disable'; $want='Enabled'; if($cur -eq 'Enabled'){ $ua='/Enable'; $want='Disabled' }; $L=@('@echo off','setlocal',('set '+$q+'PT_OK=0'+$q),('set '+$q+'PT_FAIL=0'+$q),'rem  Sincript startup manager undo.','rem  Puts the scheduled task below back the way it was before Manage startup programs','rem  switched it. Safe to run more than once; run it from an elevated Command Prompt.','',('rem  task '+$f+' was '+$cur.ToLower()+' before sincript switched it'),('call :pt_do schtasks /Change /TN '+$q+$f+$q+' '+$ua),'',('if '+$q+'%%PT_FAIL%%'+$q+'=='+$q+'0'+$q+' echo [OK] Restored %%PT_OK%% item(s).'),('if not '+$q+'%%PT_FAIL%%'+$q+'=='+$q+'0'+$q+' echo [WARN] %%PT_OK%% restored, %%PT_FAIL%% FAILED - see the [FAIL] lines above.'),('if not '+$q+'%%PT_FAIL%%'+$q+'=='+$q+'0'+$q+' echo        Re-run this file from an elevated prompt.'),('if '+$q+'%%~1'+$q+'=='+$q+$q+' pause'),'exit /b %%PT_FAIL%%','','rem  Flat on purpose: no ( ) block, so nothing here depends on delayed expansion.',':pt_do','%%*','if errorlevel 1 goto :pt_bad','set /a PT_OK+=1','exit /b',':pt_bad','set /a PT_FAIL+=1','echo   [FAIL] %%*','exit /b'); Set-Content -LiteralPath $env:PT_ST_UNDO -Value $L -Encoding ASCII; if(-not (Test-Path -LiteralPath $env:PT_ST_UNDO)){ 'Could not write the undo file, so the task was NOT changed.' | Wu8 $env:PT_ST_RES; exit 2 }; try{ if($cur -eq 'Enabled'){ $null=Disable-ScheduledTask -InputObject $x -ErrorAction Stop } else { $null=Enable-ScheduledTask -InputObject $x -ErrorAction Stop } }catch{ $em=$_.Exception.Message; try{ [IO.File]::Delete($env:PT_ST_UNDO) }catch{}; ('Task Scheduler refused the change, so nothing was changed: '+$em) | Wu8 $env:PT_ST_RES; exit 1 }; $now=''; try{ $y=@(Get-ScheduledTask -ErrorAction Stop | Where-Object { [string]$_.TaskPath -eq [string]$x.TaskPath -and [string]$_.TaskName -eq [string]$x.TaskName }); if($y.Count -eq 1){ $now=StSt $y[0] } }catch{}; if($now -ne $want){ ((StDn $f)+' : the change did not read back as done - look at the task in Task Scheduler. The undo file is kept: '+$env:PT_ST_UNDO) | Wu8 $env:PT_ST_RES; exit 1 }; (((StDn $f)+' : '+$cur+' -> '+$want),('Undo file: '+$env:PT_ST_UNDO)) | Wu8 $env:PT_ST_RES; exit 0 }; $R=New-Object System.Collections.Generic.List[string]; $i=0; foreach($e in $TL){ $i++; $t=$e[0]; $src='Task-Boot'; if($e[1] -and $e[2]){ $src='Task-Logon+Boot' } elseif($e[1]){ $src='Task-Logon' }; $tg='-'; if([string]$t.TaskName -match 'updat'){ $tg='U' }; $pre=''; if($tg -eq 'U'){ $pre='[updater] ' }; $R.Add('T|'+$i+'|'+(StSt $t)+'|'+$src+'|'+$tg+'|-|-|'+$pre+(StDn ([string]$t.TaskPath+[string]$t.TaskName))) }; if($env:PT_ST_LIST){ $R | Wu8 $env:PT_ST_LIST }; if($env:PT_ST_SIG){ $sg | Out-File -LiteralPath $env:PT_ST_SIG -Encoding ASCII }; if($env:PT_ST_STAT){ (''+$tok+' '+$TL.Count) | Out-File -LiteralPath $env:PT_ST_STAT -Encoding ASCII }; exit 0"
set "_stxrc=%errorlevel%"
set "PT_ST_MODE=" & set "PT_ST_IDX=" & set "PT_ST_LIST=" & set "PT_ST_STAT=" & set "PT_ST_RES="
set "PT_ST_SIG=" & set "PT_ST_SIGIN=" & set "PT_ST_UNDO="
exit /b %_stxrc%

:StartupSvcWorker
rem  PowerShell worker, minimized; reads only. Appends to the startup list the services set to
rem  Automatic whose program lies outside SystemRoot and is neither Microsoft's (company name or
rem  folder) nor a registered security product's, that are not protected (LaunchProtected) and not
rem  in the ::SVCREFUSE~ rows - plus the ones sincript's own per-value .reg backups show it moved off
rem  Automatic, so they can be switched back. Start is read from the registry, which is what the
rem  next start uses. A service name reaches cmd only when it holds no character cmd or the
rem  registry wrapper would change; otherwise its row carries - and is shown, not offered.
set "PT_SV_LIST=!_stlist!"
set "PT_SV_STAT=!_svstat!"
set "PT_SV_BAK=!BACKUP_DIR!"
rem  Never offered: the ::SVCREFUSE~ rows, the one list :SvcGroupOff and :SvcDepends refuse by too,
rem  handed over as :_svRefuseLoad keeps it (name=kind). With no row read the worker lists nothing
rem  and answers status 0, which the screen shows as a service list it could not read.
call :_svRefuseLoad
set "PT_SV_REFUSE=!_svrefuse!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; function Wa8($p){ [IO.File]::AppendAllLines($p,[string[]]@($input),(New-Object Text.UTF8Encoding $false)) }; function StDn($s){ ([string]$s) -replace '[\x00-\x1f\x7f]','?' -replace '[\x21\x22\x25\x26\x3c\x3e\x5e\x7c]','?' }; function StEx($p){ $p=[Environment]::ExpandEnvironmentVariables(([string]$p).Trim()).Replace('/','\'); if($p.StartsWith([string][char]34)){ $i=$p.IndexOf([char]34,1); if($i -gt 0){ $p=$p.Substring(1,$i-1) } } else { $m=[regex]::Match($p,'(?i)^.+?\.(exe|dll|sys)(?=\s|$)'); if($m.Success){ $p=$m.Value } }; if($p.StartsWith('\??\')){ $p=$p.Substring(4) }; if($p -match '(?i)^\\SystemRoot\\'){ $p=$env:SystemRoot+$p.Substring(11) } elseif($p -match '(?i)^system32\\'){ $p=$env:SystemRoot+'\'+$p }; $p }; $sok=1; $SL=New-Object System.Collections.Generic.List[string]; $ref=@(([string]$env:PT_SV_REFUSE) -split '\|' | ForEach-Object { ($_ -split '=')[0] } | Where-Object { $_ }); $mv=@{}; $bd=[string]$env:PT_SV_BAK; if($bd -and (Test-Path -LiteralPath $bd)){ foreach($f in @(Get-ChildItem -LiteralPath $bd -Filter 'HKLM_SYSTEM_CurrentControlSet_Services_*.reg' -File)){ $ls=@([IO.File]::ReadAllLines($f.FullName)); $ks=@($ls | Where-Object { $_ -match '^\[HKEY_LOCAL_MACHINE\\SYSTEM\\CurrentControlSet\\Services\\[^\\\]]+\]$' }); if($ks.Count -eq 1 -and @($ls | Where-Object { $_ -match '^\x22Start\x22=dword:00000002$' }).Count -ge 1){ $mv[$ks[0].Substring(54,$ks[0].Length-55)]=1 } }; foreach($f in @(Get-ChildItem -LiteralPath $bd -Filter 'Services_*.bat' -File)){ foreach($l in @([IO.File]::ReadAllLines($f.FullName))){ if($l -match '^call :pt_do sc config (?:\x22([^\x22]+)\x22|(\S+)) start= (auto|delayed-auto)$'){ $s=$matches[1]; if(-not $s){ $s=$matches[2] }; $mv[$s]=1 } } } }; $ws=@(); if($ref.Count -eq 0){ $sok=0 } else { try{ $ws=@(Get-CimInstance -ClassName Win32_Service -ErrorAction Stop) }catch{ $sok=0; $ws=@() } }; $av=New-Object System.Collections.Generic.List[string]; foreach($c in @('AntiVirusProduct','AntiSpywareProduct','FirewallProduct')){ try{ foreach($p in @(Get-CimInstance -Namespace root\SecurityCenter2 -ClassName $c -ErrorAction Stop)){ foreach($z in @($p.pathToSignedProductExe,$p.pathToSignedReportingExe)){ try{ $e=StEx $z; if($e -match '^[A-Za-z]:\\'){ $av.Add([IO.Path]::GetDirectoryName($e)) } }catch{} } } }catch{} }; foreach($w in @($ws | Sort-Object DisplayName)){ $n=[string]$w.Name; if(-not $n -or ($ref -contains $n)){ continue }; if([string]$w.StartMode -ne 'Auto' -and -not $mv.ContainsKey($n)){ continue }; $rp=Get-ItemProperty -LiteralPath ('HKLM:\SYSTEM\CurrentControlSet\Services\'+$n); if($null -eq $rp -or $null -eq $rp.Start){ continue }; $st=[int]$rp.Start; if(-not ($st -eq 2 -or (($st -eq 3 -or $st -eq 4) -and $mv.ContainsKey($n)))){ continue }; if([int]$rp.LaunchProtected -gt 0){ continue }; $ex=StEx $w.PathName; if(-not $ex){ $ex=StEx $rp.ImagePath }; if(-not $ex){ continue }; if($ex.StartsWith($env:SystemRoot+'\',[StringComparison]::OrdinalIgnoreCase)){ continue }; if($ex -match '(?i)\\Microsoft[^\\]*\\|\\Windows Defender[^\\]*\\'){ continue }; $co=''; try{ $co=[string](Get-Item -LiteralPath $ex -ErrorAction Stop).VersionInfo.CompanyName }catch{}; if($co -like 'Microsoft*'){ continue }; $sec=$false; foreach($d in $av){ if($d -and $ex.StartsWith($d+'\',[StringComparison]::OrdinalIgnoreCase)){ $sec=$true } }; if($sec){ continue }; $dn=[string]$w.DisplayName; if(-not $dn){ $dn=$n }; $tg='-'; if(($n+' '+$dn) -match 'updat'){ $tg='U' }; $sn='-'; if($n -cmatch '^[A-Za-z0-9 _.()+{}#@$,-]+$'){ $sn=$n }; $sw='Automatic'; if($st -eq 3){ $sw='Manual' } elseif($st -eq 4){ $sw='Disabled' } elseif([int]$rp.DelayedAutostart -eq 1){ $sw='Auto-delay' }; $pre=''; if($tg -eq 'U'){ $pre='[updater] ' }; if($st -ne 2){ $pre=$pre+'[was Automatic] ' }; $SL.Add('S|'+($SL.Count+1)+'|'+$sw+'|Service|'+$tg+'|'+$sn+'|0x'+$st+'|'+$pre+(StDn $dn)) }; if($env:PT_SV_LIST){ $SL | Wa8 $env:PT_SV_LIST }; if($env:PT_SV_STAT){ (''+$sok+' '+$SL.Count) | Out-File -LiteralPath $env:PT_SV_STAT -Encoding ASCII }; exit 0"
set "PT_SV_LIST=" & set "PT_SV_STAT=" & set "PT_SV_BAK=" & set "PT_SV_REFUSE="
goto :eof
rem =====================================================================================
rem  HELPER: browser caches for Cleanup - caches only, never while the browser runs
rem =====================================================================================
:BrowserFind
rem  CLEAN-09. _bcany=1 when a browser of the ::BCACHE~ rows keeps its data under this profile, so
rem  Cleanup asks only then. AppData is proven here, as the core proved LocalAppData: an unset root
rem  would put the browser's folder at the drive root.
set "_bcany=" & set "_cleanAppData="
call :CleanRoot AppData
for /f "tokens=4,5 delims=~" %%a in ('^(findstr /b /c:"::BCACHE~" ^<"%%_SELFPATH%%"^) 2^>nul') do if not defined _bcany call :_bcHas %%a "%%b"
if defined _bcany goto :eof
set "_bcmode=any"
call :_bcScan
goto :eof

:_bcHas
rem  %1 = NAME of the root variable, %2 = the browser's folder under it.
if not defined _clean%~1 goto :eof
set "_bcroot=!%~1!\%~2"
set "_bca="
for %%F in ("!_bcroot!") do set "_bca=%%~aF"
if defined _bca if "!_bca:~0,1!"=="d" set "_bcany=1"
goto :eof

:BrowserCaches
rem  CLEAN-09. Empties the browsers' caches and nothing else: the ::BCDIR~ folders of each ::BCACHE~
rem  row, each handed to :CleanWorker by name. A profile folder itself is never handed over, so the
rem  history, cookies, passwords, sessions, site data and extensions beside the caches are never
rem  reached. Caches go at any age, crash reports from 7 days. A running browser holds and rewrites
rem  its caches, so it is skipped, and so is one tasklist gave no answer for. Never in presets.
for /f "delims==" %%v in ('set _bcst_ 2^>nul') do set "%%v="
for /f "delims==" %%v in ('set _bcsd_ 2^>nul') do set "%%v="
set "_bcn=0" & set "_bcskip=0" & set "_bcodd=0" & set "_bcdN=0"
for /f "tokens=2-5 delims=~" %%a in ('^(findstr /b /c:"::BCDIR~" ^<"%%_SELFPATH%%"^) 2^>nul') do (
    set /a "_bcdN+=1"
    set "_bcdL_!_bcdN!=%%a" & set "_bcdW_!_bcdN!=%%b" & set "_bcdF_!_bcdN!=%%c" & set "_bcdA_!_bcdN!=%%d"
)
if "!_bcdN!"=="0" goto _bcNoTable
for /f "tokens=2-6 delims=~" %%a in ('^(findstr /b /c:"::BCACHE~" ^<"%%_SELFPATH%%"^) 2^>nul') do call :_bcRow %%a "%%b" %%c "%%d" %%e
set "_bcmode=clean"
call :_bcScan
if not "!_bcodd!"=="0" echo   [SKIP] !_bcodd! profile folder^(s^) with an exclamation mark in the name were left alone.
if "!_bcn!!_bcskip!!_bcodd!"=="000" echo   [i] No browser cache folder was found - nothing to clear.
set "_bclog=Browser caches: !_bcn! folder(s) to the cleanup worker, !_bcskip! browser(s) skipped, !_bcodd! profile folder(s) left alone"
call :LogVar _bclog
goto :eof

:_bcNoTable
rem  Without its folder list nothing is cleared: a [FAIL], and no [OK] at the end of Cleanup.
echo   [FAIL] The list of browser cache folders could not be read - no browser cache was cleared.
set /a _FAILS+=1
set /a _clfail+=1
set "_bclog=FAIL browser caches: the ::BCDIR~ rows could not be read"
call :LogVar _bclog
goto :eof

:_bcRow
rem  One ::BCACHE~ row: %1 = the browser's process, %2 = its name, %3 = NAME of the root variable,
rem  %4 = its folder under that root, %5 = the folder's layout. tasklist runs once per browser.
if not defined _clean%~3 goto :eof
set "_bcroot=!%~3!\%~4"
set "_bca="
for %%F in ("!_bcroot!") do set "_bca=%%~aF"
if not defined _bca goto :eof
if not "!_bca:~0,1!"=="d" goto :eof
if not defined _bcst_%~1 call :_bcRunning %~1
if not "!_bcst_%~1!"=="closed" goto _bcRowSkip
if /i "%~5"=="chromium" goto _bcRowChrom
if /i "%~5"=="opera" goto _bcRowOpera
if /i "%~5"=="firefox" goto _bcRowFox
rem  Any other layout but crash is nobody's: it must not fall through to a whole-folder clean.
if /i not "%~5"=="crash" goto :eof
set "_bcbase=!_bcroot!"
call :_bcDirs crash top
goto :eof

:_bcRowChrom
rem  A Chromium User Data folder: its own GPU caches and crash reports, then each profile in it.
set "_bcbase=!_bcroot!"
call :_bcDirs chromium top
for /d %%u in ("!_bcroot!\*") do set "_bcpn=%%~nxu" & call :_bcProfile chromium
goto :eof

:_bcRowOpera
rem  Opera keeps one profile in each Opera* folder (Opera Stable, Opera GX Stable).
for /d %%u in ("!_bcroot!\Opera*") do set "_bcpn=%%~nxu" & call :_bcProfile opera
goto :eof

:_bcRowFox
for /d %%u in ("!_bcroot!\*") do set "_bcpn=%%~nxu" & call :_bcProfile firefox
goto :eof

:_bcRowSkip
rem  Said once per browser and Cleanup: Opera and Firefox have two rows.
set "_bckey=%~2"
set "_bckey=!_bckey: =_!"
if defined _bcsd_!_bckey! goto :eof
set /a _bcskip+=1
set "_bclog=SKIP browser caches %~2: !_bcst_%~1!"
call :LogVar _bclog
if defined _bcshown goto _bcSaid
if "!_bcst_%~1!"=="unknown" echo   [WARN] Could not tell whether %~2 is running - its caches were left alone.
if "!_bcst_%~1!"=="running" if /i "%~1"=="msedge.exe" echo   [SKIP] Close Edge first. Startup Boost or background mode may keep it running: see Privacy.
if "!_bcst_%~1!"=="running" if /i not "%~1"=="msedge.exe" echo   [SKIP] Close %~2 first - its caches were left alone.

:_bcSaid
set "_bcsd_!_bckey!=1"
goto :eof

:_bcProfile
rem  %1 = layout; _bcpn = a folder name just listed in _bcroot. A Chromium User Data folder holds more
rem  than profiles: only Default, Guest Profile and Profile N are. A ! in a listed name is lost in
rem  that copy, so a profile folder that is not there now is counted, never guessed at.
if /i not "%~1"=="chromium" goto _bcProfGo
if /i "!_bcpn!"=="Default" goto _bcProfGo
if /i "!_bcpn!"=="Guest Profile" goto _bcProfGo
if /i not "!_bcpn:~0,8!"=="Profile " goto :eof

:_bcProfGo
set "_bcbase=!_bcroot!\!_bcpn!"
set "_bca="
for %%F in ("!_bcbase!") do set "_bca=%%~aF"
if not defined _bca set /a _bcodd+=1
if not defined _bca goto :eof
if not "!_bca:~0,1!"=="d" goto :eof
if /i "%~1"=="firefox" call :_bcDirs firefox profile
if /i "%~1"=="firefox" goto :eof
call :_bcDirs chromium profile
if /i "%~1"=="opera" call :_bcDirs chromium top
goto :eof

:_bcDirs
rem  %1 = layout, %2 = profile or top: every ::BCDIR~ row of that kind, under _bcbase.
for /l %%i in (1,1,!_bcdN!) do if /i "!_bcdL_%%i!"=="%~1" if /i "!_bcdW_%%i!"=="%~2" call :_bcDir %%i
goto :eof

:_bcDir
rem  %1 = a ::BCDIR~ row's number: its folder under _bcbase (- = _bcbase itself) goes to :_clAged by
rem  name, with the row's floor, when it is there.
set "_bcdir=!_bcbase!"
if not "!_bcdF_%~1!"=="-" set "_bcdir=!_bcbase!\!_bcdF_%~1!"
set "_bca="
for %%F in ("!_bcdir!") do set "_bca=%%~aF"
if not defined _bca goto :eof
if not "!_bca:~0,1!"=="d" goto :eof
set /a _bcn+=1
call :_clAged _bcdir - !_bcdA_%~1!
goto :eof

:_bcRunning
rem  %1 = a browser's process; _bcst_<process> = closed, running or unknown. tasklist exits 0
rem  whether or not a task matched and says "none" in the display language, so the image name in
rem  its CSV row is the test; no answer at all is unknown, which skips the browser as well.
set "_bcst_%~1=unknown"
set "_bcrf=!TEMP!\pt_bcrun_!RANDOM!!RANDOM!.txt"
tasklist /fi "imagename eq %~1" /fo csv /nh <nul >"!_bcrf!" 2>nul
set "_bcrc=!errorlevel!"
if "!_bcrc!"=="0" if exist "!_bcrf!" for %%z in ("!_bcrf!") do if %%~zz GTR 0 set "_bcst_%~1=closed"
if "!_bcst_%~1!"=="closed" (find /i "%~1" <"!_bcrf!") >nul 2>&1 && set "_bcst_%~1=running"
del "!_bcrf!" >nul 2>&1
goto :eof

:BrowserShow
rem  Printed once, above the single question: every browser found, and which are still running.
for /f "delims==" %%v in ('set _bcsh_ 2^>nul') do set "%%v="
for /f "delims==" %%v in ('set _bcst_ 2^>nul') do set "%%v="
for /f "delims==" %%v in ('set _bcsd_ 2^>nul') do set "%%v="
set "_bcshown=1"
echo   Found:
for /f "tokens=2-6 delims=~" %%a in ('^(findstr /b /c:"::BCACHE~" ^<"%%_SELFPATH%%"^) 2^>nul') do call :_bcShowRow %%a "%%b" %%c "%%d" %%e
set "_bcmode=show"
call :_bcScan
goto :eof

:_bcShowRow
if not defined _clean%~3 goto :eof
set "_bcroot=!%~3!\%~4"
set "_bca="
for %%F in ("!_bcroot!") do set "_bca=%%~aF"
if not defined _bca goto :eof
if not "!_bca:~0,1!"=="d" goto :eof
set "_bckey=%~2"
set "_bckey=!_bckey: =_!"
if defined _bcsh_!_bckey! goto :eof
set "_bcsh_!_bckey!=1"
if not defined _bcst_%~1 call :_bcRunning %~1
if "!_bcst_%~1!"=="running" if /i "%~1"=="msedge.exe" echo   [SKIP] Close Edge first. Startup Boost or background mode may keep it running: see Privacy.
if "!_bcst_%~1!"=="running" if /i not "%~1"=="msedge.exe" echo   [SKIP] Close %~2 first - its caches were left alone.
if "!_bcst_%~1!"=="unknown" echo   [WARN] Could not tell whether %~2 is running - its caches were left alone.
if "!_bcst_%~1!"=="closed" echo   %~2
goto :eof

:_bcScan
rem  Chromium User Data, Opera Software and Firefox Profiles the ::BCACHE~ rows do not already name.
rem  _bcmode: any sets _bcany, show prints, clean hands the cache folders to the worker.
if /i "%_bcmode%"=="clean" if "!_bcdN!"=="0" goto :eof
set "_bckN=0"
call :_bcKnownLoad
if defined _cleanLocalAppData for /d %%v in ("!LocalAppData!\*") do set "_bcvd=%%v" & set "_bcvn=%%~nxv" & call :_bcConsider
if defined _cleanAppData if exist "!AppData!\Opera Software\" set "_bcod=!AppData!\Opera Software" & set "_bcon=Opera" & call :_bcOffer opera
goto :eof

:_bcKnownLoad
for /f "tokens=4,5 delims=~" %%a in ('^(findstr /b /c:"::BCACHE~" ^<"%%_SELFPATH%%"^) 2^>nul') do call :_bcKnownAdd %%a "%%b"
goto :eof

:_bcKnownAdd
if not defined %~1 goto :eof
set /a "_bckN+=1"
set "_bckp=!%~1!\%~2"
set "_bck_!_bckN!=!_bckp!"
goto :eof

:_bcConsider
if exist "!_bcvd!\User Data\" set "_bcod=!_bcvd!\User Data" & set "_bcon=!_bcvn!" & call :_bcOffer chromium
for /d %%p in ("!_bcvd!\*") do if exist "%%p\User Data\" set "_bcod=%%p\User Data" & set "_bcon=%%~nxp" & call :_bcOffer chromium
if exist "!_bcvd!\Profiles\" set "_bcod=!_bcvd!\Profiles" & set "_bcon=!_bcvn!" & call :_bcOffer firefox
for /d %%p in ("!_bcvd!\*") do if exist "%%p\Profiles\" set "_bcod=%%p\Profiles" & set "_bcon=%%~nxp" & call :_bcOffer firefox
if /i "!_bcvn!"=="Opera Software" set "_bcod=!_bcvd!" & set "_bcon=Opera" & call :_bcOffer opera
goto :eof

:_bcOffer
call :_bcIsKnown
if defined _bcknow goto :eof
call :_bcProve "%~1"
if not defined _bcok goto :eof
if /i "%_bcmode%"=="any" set "_bcany=1" & goto :eof
call :_bcResolve
if not defined _bcpr goto _bcNoExe
if /i "%_bcmode%"=="show" goto _bcOfferShow
if not defined _bcst_%_bcpr% call :_bcRunning %_bcpr%
if not "!_bcst_%_bcpr%!"=="closed" goto _bcOfferSkip
set "_bcroot=!_bcod!"
if /i "%~1"=="chromium" call :_bcLayChrom
if /i "%~1"=="opera" call :_bcLayOpera
if /i "%~1"=="firefox" call :_bcLayFox
goto :eof

:_bcNoExe
if /i "%_bcmode%"=="show" echo   [SKIP] !_bcon!: running check not possible - left alone.
if /i "%_bcmode%"=="show" goto :eof
set /a _bcskip+=1
set "_bclog=SKIP browser caches !_bcon!: noexe"
call :LogVar _bclog
if defined _bcshown goto :eof
echo   [SKIP] !_bcon!: running check not possible - left alone.
goto :eof

:_bcOfferShow
if not defined _bcst_%_bcpr% call :_bcRunning %_bcpr%
if "!_bcst_%_bcpr%!"=="running" echo   [SKIP] Close !_bcnm! first - its caches were left alone.
if "!_bcst_%_bcpr%!"=="unknown" echo   [WARN] Could not tell whether !_bcnm! is running - its caches were left alone.
if "!_bcst_%_bcpr%!"=="closed" echo   !_bcnm!
goto :eof

:_bcOfferSkip
set "_bckey=!_bcnm!"
set "_bckey=!_bckey: =_!"
if defined _bcsd_!_bckey! goto :eof
set /a _bcskip+=1
set "_bclog=SKIP browser caches !_bcnm!: !_bcst_%_bcpr%!"
call :LogVar _bclog
if not defined _bcshown if "!_bcst_%_bcpr%!"=="unknown" echo   [WARN] Could not tell whether !_bcnm! is running - its caches were left alone.
if not defined _bcshown if "!_bcst_%_bcpr%!"=="running" echo   [SKIP] Close !_bcnm! first - its caches were left alone.
set "_bcsd_!_bckey!=1"
goto :eof

:_bcLayChrom
set "_bcbase=!_bcroot!"
call :_bcDirs chromium top
for /d %%u in ("!_bcroot!\*") do set "_bcpn=%%~nxu" & call :_bcProfile chromium
goto :eof

:_bcLayOpera
for /d %%u in ("!_bcroot!\Opera*") do set "_bcpn=%%~nxu" & call :_bcProfile opera
goto :eof

:_bcLayFox
for /d %%u in ("!_bcroot!\*") do set "_bcpn=%%~nxu" & call :_bcProfile firefox
goto :eof

:_bcIsKnown
set "_bcknow="
if "!_bckN!"=="0" goto :eof
for /l %%i in (1,1,!_bckN!) do if /i "!_bck_%%i!"=="!_bcod!" set "_bcknow=1"
goto :eof

:_bcProve
set "_bcok="
if /i "%~1"=="chromium" if exist "!_bcod!\Default\Cache\" set "_bcok=1"
if /i "%~1"=="chromium" if exist "!_bcod!\Default\Code Cache\" set "_bcok=1"
if /i "%~1"=="chromium" if exist "!_bcod!\ShaderCache\" set "_bcok=1"
if /i "%~1"=="firefox" for /d %%u in ("!_bcod!\*") do if exist "%%u\cache2\" set "_bcok=1"
if /i "%~1"=="opera" for /d %%u in ("!_bcod!\Opera*") do if exist "%%u\Cache\" set "_bcok=1"
if /i "%~1"=="opera" for /d %%u in ("!_bcod!\Opera*") do if exist "%%u\Code Cache\" set "_bcok=1"
if /i "%~1"=="opera" for /d %%u in ("!_bcod!\Opera*") do if exist "%%u\ShaderCache\" set "_bcok=1"
goto :eof

:_bcResolve
set "_bcpr=" & set "_bcnm=!_bcon!" & set "_bcwant=!_bcon!"
for /f "tokens=2-5 delims=~" %%a in ('^(findstr /b /c:"::BCACHE~" ^<"%%_SELFPATH%%"^) 2^>nul') do call :_bcResolveOne %%a "%%b" %%c "%%d"
if defined _bcpr goto :eof
call :_bcExeDir
goto :eof

:_bcResolveOne
if defined _bcpr goto :eof
if not defined %~3 goto :eof
set "_bckp=!%~3!\%~4"
if /i not "!_bckp!"=="!_bcod!" goto :eof
set "_bcpr=%~1"
set "_bcnm=%~2"
goto :eof

:_bcExeDir
set "_bcpr="
for %%e in ("!_bcod!\..\Application\*.exe") do call :_bcExeOne "%%~nxe"
goto :eof

:_bcExeOne
if /i "%~1"=="chrome_proxy.exe" goto :eof
if /i "%~1"=="chrome_pwa_launcher.exe" goto :eof
if /i "%~1"=="notification_helper.exe" goto :eof
if /i "%~1"=="chromedriver.exe" goto :eof
if /i "%~1"=="thorium_shell.exe" goto :eof
if /i "%~1"=="pak_mingw32.exe" goto :eof
if /i "%~1"=="pak_mingw64.exe" goto :eof
if /i "%_bcpr%"=="%_bcwant%.exe" goto :eof
if /i "%~n1"=="%_bcwant%" set "_bcpr=%~1" & goto :eof
if not defined _bcpr set "_bcpr=%~1"
goto :eof
rem =====================================================================================
rem  HELPER: the Windows Update download cache - only the services that ran are started again
rem =====================================================================================
:WuCacheProbe
rem  CLEAN-06, before Cleanup asks. errorlevel 0 = the cache holds files and nothing holds it, their
rem  size in MB in _wumb; 1 = not asked. An update that waits for a restart or is being installed,
rem  and a cache folder that is a link or cannot be read, get one [SKIP] line, an empty cache an [i]
rem  line and no answer a [FAIL]. The size is what :CleanWorker would delete there.
set "_wumb="
call :WuSvcWorker probe
if not "!_wuk!"=="P" goto _wupFail
if "!_wup!"=="ok" goto _wupOk
if "!_wup!"=="missing" goto _wupNone
if "!_wup!"=="reboot" goto _wupWhy
if "!_wup!"=="install" goto _wupWhy
if "!_wup!"=="link" goto _wupWhy
if "!_wup!"=="denied" goto _wupWhy
goto _wupFail

:_wupOk
if "!_wupn!"=="0" goto _wupNone
set "_wumb=!_wupmb!"
exit /b 0

:_wupNone
echo   [i] The Windows Update download cache holds no files - nothing to clear.
exit /b 1

:_wupWhy
call :_wuWhy !_wup!
exit /b 1

:_wupFail
echo   [FAIL] Windows Update cache: the worker did not report its size back - not offered.
set /a _FAILS+=1
set /a _clfail+=1
exit /b 1

:WuCacheClean
rem  CLEAN-06 with ARCH-23 merged: the Download folder of SoftwareDistribution, and nothing else of
rem  Cleanup & repair > 3 - no renames, no catroot2, CryptSvc, msiserver or BITS queue. The worker
rem  writes which of wuauserv and bits run before it stops either one, and stops none while an
rem  update waits for a restart or is being installed, while one is starting or stopping, while a
rem  service that needs one runs, or while one runs set to Disabled, as it could not start again.
rem  Afterwards only those that ran are started again: Cleanup starts none that was stopped. Both
rem  also start by themselves whenever Windows needs them.
echo   ^> Windows Update cache: stopping wuauserv and bits where they run ^(up to two minutes^)...
call :WuSvcWorker stop
if not defined _wub1 goto _wucNoAns
set "_wulog=WU download cache: before wuauserv=!_wub1! bits=!_wub2!, stop: !_wur! !_wurx!"
call :LogVar _wulog
set "_wurun="
if "!_wub1!"=="R" set "_wurun=wuauserv"
if "!_wub2!"=="R" set "_wurun=!_wurun!|bits"
if "!_wur!"=="ok" goto _wucGo
if "!_wur!"=="reboot" goto _wucWhy
if "!_wur!"=="install" goto _wucWhy
if "!_wur!"=="busy" goto _wucWhy
if "!_wur!"=="dep" goto _wucWhy
if "!_wur!"=="disabled" goto _wucWhy
rem  A service did not stop, or the worker ended early: it may have stopped one already, so the ones
rem  that ran are started again, and nothing is deleted. Each [FAIL] of this step also counts in
rem  _clfail, so the Cleanup screen ends in [WARN], not [OK].
if "!_wur!"=="nostop" echo   [FAIL] Windows Update cache: !_wurx! did not stop - nothing was deleted.
if not "!_wur!"=="nostop" echo   [FAIL] Windows Update cache: the service worker did not finish - nothing was deleted.
set /a _FAILS+=1
set /a _clfail+=1
goto _wucBack

:_wucWhy
call :_wuWhy !_wur!
goto :eof

:_wucGo
call :_clAged SystemRoot SoftwareDistribution\Download 0

:_wucBack
echo   ^> Windows Update cache: putting wuauserv and bits back ^(up to four minutes^)...
set "PT_WU_RUN=!_wurun!"
call :WuSvcWorker start
if not defined _wun1 goto _wucNoBack
set "_wulog=WU download cache: after wuauserv=!_wun1! bits=!_wun2!"
call :LogVar _wulog
set "_wubad="
if "!_wub1!"=="R" if not "!_wun1!"=="R" set "_wubad=!_wubad! wuauserv"
if "!_wub2!"=="R" if not "!_wun2!"=="R" set "_wubad=!_wubad! bits"
if defined _wubad goto _wucBad
rem  As found only when each one is: one found stopped that Windows started meanwhile is named so.
set "_wumsg=" & set "_wuoth="
call :_wuSay wuauserv _wub1 _wun1
call :_wuSay bits _wub2 _wun2
if defined _wuoth echo   [OK] Windows Update and BITS: !_wumsg!.
if not defined _wuoth echo   [OK] Windows Update and BITS as found: !_wumsg!.
goto :eof

:_wucBad
echo   [FAIL] Not running again:!_wubad! - started on demand by Windows, or at a restart.
set /a _FAILS+=1
set /a _clfail+=1
goto :eof

:_wucNoBack
echo   [FAIL] Windows Update cache: no answer on starting them again - check wuauserv and bits.
set /a _FAILS+=1
set /a _clfail+=1
goto :eof

:_wucNoAns
echo   [FAIL] Windows Update cache: the service worker did not answer - nothing was changed.
set /a _FAILS+=1
set /a _clfail+=1
goto :eof

:_wuWhy
rem  Arg 1 = the worker's reason. One line that says why the cache is left alone.
if "%~1"=="reboot" echo   [SKIP] Windows Update cache: an update waits for a restart - restart Windows first.
if "%~1"=="install" echo   [SKIP] Windows Update cache: Windows is installing or servicing ^(TiWorker runs^).
if "%~1"=="busy" echo   [SKIP] Windows Update cache: wuauserv or bits is starting or stopping - try again soon.
if "%~1"=="dep" echo   [SKIP] Windows Update cache: a service that needs wuauserv or bits is running.
if "%~1"=="disabled" echo   [SKIP] Windows Update cache: wuauserv or bits runs but is set to Disabled.
if "%~1"=="link" echo   [SKIP] Windows Update cache: its folder is a link - it was not followed.
if "%~1"=="denied" echo   [SKIP] Windows Update cache: its folder could not be read.
goto :eof

:_wuSay
rem  Arg 1 = a service; arg 2 and 3 = NAMES of the variables with its state before (R, S or A) and
rem  after. Adds what became of it to _wumsg. Cleanup starts only those that ran, so one found
rem  stopped that runs or is starting now was started by Windows meanwhile: that one sets _wuoth.
set "_wuto=!%~2!"
if "!%~2!"=="S" if "!%~3!"=="R" set "_wuto=W"
if "!%~2!"=="S" if "!%~3!"=="P" set "_wuto=W"
if defined _wumsg set "_wumsg=!_wumsg!, "
if "!_wuto!"=="R" set "_wumsg=!_wumsg!%~1 running again"
if "!_wuto!"=="S" set "_wumsg=!_wumsg!%~1 left stopped"
if "!_wuto!"=="W" set "_wumsg=!_wumsg!%~1 started by Windows" & set "_wuoth=1"
if "!_wuto!"=="A" set "_wumsg=!_wumsg!%~1 not on this PC"
goto :eof

:WuSvcWorker
rem  Arg 1 = probe, stop or start. One PowerShell worker for the Windows Update download cache; it
rem  answers one line per fact in PT_WU_RES, read back here. probe: P state files MB - state ok,
rem  missing, link, denied, reboot (Windows Update's RebootRequired, servicing's RebootPending or
rem  WinSxS\pending.xml) or install (TiWorker runs); files and MB as :CleanWorker counts them, no
rem  hidden or system file and no link, never through one. stop: first B wuauserv bits - R running,
rem  S stopped, P starting or stopping, A not there - written before anything changes; then S ok,
rem  S reboot / install / busy / dep / disabled with nothing stopped, or S nostop and the service.
rem  It waits up to a minute for each stop. start: starts those of PT_WU_RUN that do not run, bits
rem  first, waits up to a minute each and answers T wuauserv bits with what runs then. The states
rem  come from Get-Service objects, never from sc or net text, which Windows translates. The
rem  Windows folder goes in PT_WU_SYS, from SystemRoot, which the caller has proven.
if /i "%~1"=="probe" set "_wuk=" & set "_wup=" & set "_wupn=" & set "_wupmb="
if /i "%~1"=="stop" set "_wub1=" & set "_wub2=" & set "_wur=" & set "_wurx="
if /i "%~1"=="start" set "_wun1=" & set "_wun2="
set "PT_WU_MODE=%~1"
set "PT_WU_SYS=!SystemRoot!"
set "_wures=!TEMP!\pt_wu_%RANDOM%%RANDOM%.txt"
del "!_wures!" >nul 2>&1
set "PT_WU_RES=!_wures!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; try{ if(-not $env:PT_WU_RES -or -not $env:PT_WU_SYS){ exit 1 }; $m=[string]$env:PT_WU_MODE; $so=[StringSplitOptions]::RemoveEmptyEntries; $sv=@('wuauserv','bits'); $RP=[IO.FileAttributes]::ReparsePoint; $HS=[IO.FileAttributes]::Hidden -bor [IO.FileAttributes]::System; function WuOut($t){ [IO.File]::AppendAllText($env:PT_WU_RES, ($t+[Environment]::NewLine), [Text.Encoding]::ASCII) }; function WuHold{ if(Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'){ return 'reboot' }; if(Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending'){ return 'reboot' }; if([IO.File]::Exists([IO.Path]::Combine($env:PT_WU_SYS,'WinSxS','pending.xml'))){ return 'reboot' }; if(@(Get-Process -Name TiWorker -ErrorAction SilentlyContinue).Count -gt 0){ return 'install' }; return '' }; function WuSvc($n){ try{ return (Get-Service -Name $n -ErrorAction Stop) }catch{ if($_.CategoryInfo.Category -eq 'ObjectNotFound'){ return $null }; throw } }; function WuLet($s){ if($null -eq $s){ return 'A' }; $x=[string]$s.Status; if($x -eq 'Running'){ return 'R' }; if($x -eq 'Stopped'){ return 'S' }; return 'P' }; if($m -eq 'probe'){ $h=WuHold; $d=[IO.Path]::Combine($env:PT_WU_SYS,'SoftwareDistribution','Download'); $st='ok'; $n=0; $b=[int64]0; if(-not [IO.Directory]::Exists($d)){ $st='missing' } elseif(([IO.File]::GetAttributes($d) -band $RP) -ne 0){ $st='link' } else { $stk=New-Object System.Collections.Stack; $stk.Push($d); while($stk.Count -gt 0){ $f=[string]$stk.Pop(); try{ $e=[IO.DirectoryInfo]::new($f).GetFileSystemInfos() }catch{ if($f -eq $d){ $st='denied'; break }; continue }; foreach($i in $e){ $isl=(($i.Attributes -band $RP) -ne 0); if($i -is [IO.DirectoryInfo]){ if(-not $isl){ $stk.Push($i.FullName) }; continue }; if(($i.Attributes -band $HS) -ne 0){ continue }; if($isl){ $lk=$false; try{ $lk=([string]$i.LinkType -eq 'SymbolicLink') }catch{}; if($lk){ continue } }; $n++; $b+=$i.Length } } }; if($st -eq 'ok' -and $h -ne ''){ $st=$h }; WuOut ('P '+$st+' '+$n+' '+([Math]::Round($b/1MB,1)).ToString('0.0',[Globalization.CultureInfo]::InvariantCulture)); exit 0 }; if($m -eq 'stop'){ $o=@{}; $l=@{}; foreach($n in $sv){ $o[$n]=WuSvc $n; $l[$n]=WuLet $o[$n] }; WuOut ('B '+$l['wuauserv']+' '+$l['bits']); $h=WuHold; if($h -ne ''){ WuOut ('S '+$h); exit 0 }; foreach($n in $sv){ if($l[$n] -eq 'P'){ WuOut 'S busy'; exit 0 } }; foreach($n in $sv){ if($l[$n] -eq 'R'){ if(@($o[$n].DependentServices | Where-Object { [string]$_.Status -ne 'Stopped' }).Count -gt 0){ WuOut 'S dep'; exit 0 }; if([string]$o[$n].StartType -eq 'Disabled' -or ([string]$o[$n].StartType -eq '' -and [string](Get-ItemProperty -LiteralPath ('HKLM:\SYSTEM\CurrentControlSet\Services\'+$n) -ErrorAction SilentlyContinue).Start -eq '4')){ WuOut 'S disabled'; exit 0 } } }; foreach($n in $sv){ if($l[$n] -eq 'R'){ try{ $o[$n].Stop(); $o[$n].WaitForStatus('Stopped',[TimeSpan]::FromSeconds(60)) }catch{ WuOut ('S nostop '+$n); exit 0 } } }; WuOut 'S ok'; exit 0 }; if($m -eq 'start'){ $w=@(([string]$env:PT_WU_RUN).Split([char[]]'|',$so)); foreach($n in @('bits','wuauserv')){ if($w -contains $n){ try{ $s=WuSvc $n; if($null -ne $s){ if([string]$s.Status -eq 'StopPending'){ $s.WaitForStatus('Stopped',[TimeSpan]::FromSeconds(60)) }; $s.Refresh(); if([string]$s.Status -eq 'Stopped'){ $s.Start() }; $s.WaitForStatus('Running',[TimeSpan]::FromSeconds(60)) } }catch{} } }; $a='T'; foreach($n in $sv){ $a+=' '+(WuLet (WuSvc $n)) }; WuOut $a; exit 0 }; exit 1 }catch{ exit 1 }"
set "PT_WU_MODE=" & set "PT_WU_SYS=" & set "PT_WU_RES=" & set "PT_WU_RUN="
if exist "!_wures!" for /f "usebackq tokens=1-4" %%a in ("!_wures!") do (
    if "%%a"=="P" if not "%%d"=="" set "_wuk=P" & set "_wup=%%b" & set "_wupn=%%c" & set "_wupmb=%%d"
    if "%%a"=="B" if not "%%c"=="" set "_wub1=%%b" & set "_wub2=%%c"
    if "%%a"=="S" set "_wur=%%b" & set "_wurx=%%c"
    if "%%a"=="T" if not "%%c"=="" set "_wun1=%%b" & set "_wun2=%%c"
)
del "!_wures!" >nul 2>&1
goto :eof
rem =====================================================================================
rem  HELPER: the memory dumps - MEMORY.DMP and LiveKernelReports, sizes first
rem =====================================================================================
:DumpSizes
rem  CLEAN-04, before Cleanup asks. Arg 1, 2 = NAMES of the variables for the MB of the crash dump
rem  file and of LiveKernelReports' dumps, 0.0 when there is none; also _dmpn (1 = the dump file is
rem  there), _lkrn (dump files in LiveKernelReports), _dmpdir and _dmpname (where it is) and
rem  _dmpdesc (what the question names). The dump file is CrashControl's DumpFile, MEMORY.DMP in
rem  SystemRoot when it is not set, offered only as a plain .dmp path in a folder below a drive root
rem  and never the dedicated dump file, which Windows keeps like a page file. The counts are what
rem  :CleanWorker would delete: no hidden or system file, no link, LiveKernelReports by its masks.
rem  errorlevel 0 = something to delete; 1 = nothing, or a [FAIL] line says the worker did not answer.
rem  The Windows folder goes in PT_DS_SYS, from SystemRoot, which the caller has proven.
set "%~1=0.0" & set "%~2=0.0" & set "_dmpn=0" & set "_lkrn=0" & set "_dmpdir=" & set "_dmpname=" & set "_dmpdesc=" & set "_dmpst="
set "_dsres=!TEMP!\pt_ds_%RANDOM%%RANDOM%.txt"
del "!_dsres!" >nul 2>&1
set "PT_DS_RES=!_dsres!"
set "PT_DS_SYS=!SystemRoot!"
start "" /min /wait powershell -NoProfile -Command "$ErrorActionPreference='Stop'; try{ if(-not $env:PT_DS_RES -or -not $env:PT_DS_SYS){ exit 1 }; $RP=[IO.FileAttributes]::ReparsePoint; $HS=[IO.FileAttributes]::Hidden -bor [IO.FileAttributes]::System; $ci=[Globalization.CultureInfo]::InvariantCulture; $ms=@('*.dmp','*.hdmp','*.mdmp','*.wer','*.xml','*.tmp'); $ds='ok'; $dn=0; $db=[int64]0; $dir='-'; $nm='-'; $df=''; $dd=''; try{ $cc=Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl' -ErrorAction Stop; $pv=$cc.PSObject.Properties['DumpFile']; if($pv){ $df=([string]$pv.Value).Trim() }; $pv=$cc.PSObject.Properties['DedicatedDumpFile']; if($pv){ $dd=([string]$pv.Value).Trim() } }catch{ $ds='unread' }; if($ds -eq 'ok'){ if($df -eq ''){ $df=[IO.Path]::Combine($env:PT_DS_SYS,'MEMORY.DMP') }; $df=[Environment]::ExpandEnvironmentVariables($df); $fp=''; try{ $fp=[IO.Path]::GetFullPath($df) }catch{}; $dx=''; if($dd -ne ''){ $dx=[Environment]::ExpandEnvironmentVariables($dd); try{ $dx=[IO.Path]::GetFullPath($dx) }catch{} }; $pd=''; try{ $pd=[IO.Path]::GetDirectoryName($fp) }catch{}; $so=[StringSplitOptions]::RemoveEmptyEntries; if($fp -eq '' -or $df -notmatch '^[A-Za-z]:\\' -or @($fp.Split([char[]]'\',$so)).Count -ne @($df.Split([char[]]'\/',$so)).Count -or $fp -notmatch '^[A-Za-z]:\\[A-Za-z0-9 _.()~#@$+,\\-]+\.dmp$' -or ($dx -ne '' -and $dx -eq $fp) -or ([string]$pd).Length -le 3 -or [IO.Directory]::Exists($fp)){ $ds='path' } else { $dir=$pd; $nm=[IO.Path]::GetFileName($fp); if([IO.File]::Exists($fp)){ $a=[IO.File]::GetAttributes($fp); if(($a -band $HS) -eq 0){ $dn=1; if(($a -band $RP) -eq 0){ $db=(New-Object IO.FileInfo $fp).Length } } } } }; $ln=0; $lb=[int64]0; $lr=[IO.Path]::Combine($env:PT_DS_SYS,'LiveKernelReports'); if([IO.Directory]::Exists($lr)){ if(([IO.File]::GetAttributes($lr) -band $RP) -eq 0){ $stk=New-Object System.Collections.Stack; $stk.Push($lr); while($stk.Count -gt 0){ $f=[string]$stk.Pop(); try{ $e=[IO.DirectoryInfo]::new($f).GetFileSystemInfos() }catch{ continue }; foreach($i in $e){ $isl=(($i.Attributes -band $RP) -ne 0); if($i -is [IO.DirectoryInfo]){ if(-not $isl){ $stk.Push($i.FullName) }; continue }; if(($i.Attributes -band $HS) -ne 0){ continue }; $hit=$false; foreach($p in $ms){ if($i.Name -like $p){ $hit=$true } }; if(-not $hit){ continue }; if($isl){ $lk=$false; try{ $lk=([string]$i.LinkType -eq 'SymbolicLink') }catch{}; if($lk){ continue } }; $ln++; $lb+=$i.Length } } } }; [IO.File]::WriteAllText($env:PT_DS_RES, ('D|'+$ds+'|'+$dn+'|'+([Math]::Round($db/1MB,1)).ToString('0.0',$ci)+'|'+$ln+'|'+([Math]::Round($lb/1MB,1)).ToString('0.0',$ci)+'|'+$dir+'|'+$nm), [Text.Encoding]::ASCII); exit 0 }catch{ exit 1 }"
set "PT_DS_RES=" & set "PT_DS_SYS="
if exist "!_dsres!" for /f "usebackq tokens=1-8 delims=|" %%a in ("!_dsres!") do if "%%a"=="D" if not "%%h"=="" (
    set "_dmpst=%%b" & set "_dmpn=%%c" & set "%~1=%%d" & set "_lkrn=%%e" & set "%~2=%%f"
    set "_dmpdir=%%g" & set "_dmpname=%%h"
)
del "!_dsres!" >nul 2>&1
if not defined _dmpst goto _dsFail
if not "!_dmpst!"=="ok" echo   [i] MEMORY.DMP is not offered: CrashControl's DumpFile is unreadable or no plain .dmp path.
if not "!_dmpst!"=="ok" set "_dmpn=0"
if "!_dmpn!"=="1" set "_dmpdesc=!_dmpname! !%~1! MB"
if "!_dmpn!"=="1" set "_dspre=!SystemRoot!\"
if "!_dmpn!"=="1" for /f "delims=" %%a in ("!_dspre!") do set "_dstmp=!_dmpdir:%%a=!"
if "!_dmpn!"=="1" if /i not "!_dmpdir!"=="!SystemRoot!" if /i "!_dstmp!"=="!_dmpdir!" set "_dmpdesc=!_dmpdir!\!_dmpname! !%~1! MB"
if "!_lkrn!"=="0" goto _dsDesc
if defined _dmpdesc set "_dmpdesc=!_dmpdesc!, "
set "_dmpdesc=!_dmpdesc!LiveKernelReports !%~2! MB in !_lkrn! file(s)"

:_dsDesc
if not defined _dmpdesc exit /b 1
exit /b 0

:_dsFail
echo   [FAIL] Memory dumps: the worker did not report their sizes back - not offered.
set /a _FAILS+=1
set /a _clfail+=1
exit /b 1

:DumpClean
rem  CLEAN-04, the answer was Y: LiveKernelReports by its masks and the dump file by its own name,
rem  both through :CleanWorker at any age - the question showed their sizes - so a link is removed as
rem  the link, never followed, and a file in use, as a dump still being written after a crash, is
rem  counted and kept. The dump file goes only by its own name: with no name the worker would take
rem  every file in that folder.
if not "!_lkrn!"=="0" call :_clAged SystemRoot LiveKernelReports 0 "*.dmp|*.hdmp|*.mdmp|*.wer|*.xml|*.tmp"
if not "!_dmpn!"=="1" goto :eof
if not defined _dmpname goto :eof
set "PT_CL_ROOT=!_dmpdir!"
set "PT_CL_MASK=!_dmpname!"
set "PT_CL_AGE=0" & set "PT_CL_NOREC=1" & set "PT_CL_SKIP=" & set "PT_CL_HIDDEN=" & set "PT_CL_DRYRUN="
call :CleanWorker
goto :eof
rem =====================================================================================
rem  HINT TEXTS for :Tip - ::TIP~topic~first line~second line, 91 characters a line at most,
rem  no ! % ^ & | < > " or ~. Each was checked against Microsoft's documentation in October 2026.
rem =====================================================================================
::TIP~cleanup~The StartComponentCleanup task keeps old component versions for at least 30 days and stops~after 1 hour; DISM /StartComponentCleanup skips both limits.
::TIP~cleanup~DISM /Online /Cleanup-Image /StartComponentCleanup /ResetBase makes every installed update~permanent; updates installed later can still be uninstalled.
::TIP~cleanup~Explorer overstates WinSxS size since most files there are hard links shared with Windows;~DISM /Online /Cleanup-Image /AnalyzeComponentStore shows the real overhead.
::TIP~cleanup~DISM /CheckHealth only reports whether a failed process already flagged the image as~corrupt; /ScanHealth runs the full scan and takes several minutes.
::TIP~cleanup~DISM /RestoreHealth uses Windows Update as its repair source by default; add /Source with a~mounted image's Windows folder plus /LimitAccess to keep it offline.
::TIP~cleanup~If SFC says it could not perform the requested operation, run it in Safe Mode and check~that C:\Windows\WinSxS\Temp holds PendingDeletes and PendingRenames folders.
::TIP~cleanup~Since Windows 10 version 2004, DISM /Online /Get-ReservedStorageState shows if reserved~storage is on; it can't be disabled while a servicing operation is using it.
::TIP~cleanup~After a feature update you get 10 days to go back; DISM /Online /Set-OSUninstallWindow~/Value:30 extends it, and values outside 2 to 60 fall back to 10.
::TIP~cleanup~compact.exe /CompactOS:query shows whether Windows runs from compressed files;~/CompactOS:always compresses the OS binaries and /CompactOS:never undoes it.
::TIP~cleanup~Storage Sense cleans only the system drive and its settings are per user; it runs only~after you have been signed in and online for more than 10 minutes.
::TIP~cleanup~cleanmgr /sageset:5 saves your Disk Cleanup choices in the registry; cleanmgr /sagerun:5~replays them on every drive, so it suits a scheduled task.
::TIP~cleanup~Delivery Optimization keeps cached update files for up to 3 days by default and caps its~cache at 20 percent of the free space on the drive.
::TIP~cleanup~On a standard account, run Add-AppxPackage -Register from a non-elevated PowerShell;~elevating with an admin's credentials registers the app to that admin instead.
::TIP~cleanup~Windows 11 22H2 with the Feb 2024 update or later: Settings, System, Recovery, Fix problems~using Windows Update reinstalls the current version, keeping apps and files.
::TIP~network~With one DNS server set, Windows sends the query at 0, 1, 2, 4 and 8 seconds and gives up~at 10, so a dead DNS server can stall a lookup for 10 seconds.
::TIP~network~Windows waits up to 1 second for the first DNS server before asking the second; a not-found~(Name Error) answer from the first ends the lookup with no retry.
::TIP~network~nslookup asks only the first DNS server and skips the hosts file and DNS cache, so it can~fail while apps resolve fine; Resolve-DnsName uses the normal path.
::TIP~network~A trailing dot, as in host.contoso.com., marks a DNS name as fully qualified, so Windows~skips the suffix search list that adds a query per suffix.
::TIP~network~Windows sends DNS, LLMNR and NetBIOS queries in parallel on all networks; the policy Turn~off smart multi-homed name resolution tries DNS first, then LLMNR, then NetBIOS.
::TIP~network~ipconfig /displaydns also lists hosts file entries: the DNS Client preloads them into its~cache, which answers a lookup before any DNS server is asked.
::TIP~network~Windows 11: netsh dnsclient add encryption server=IP dohtemplate=URL autoupgrade=yes~udpfallback=no sends that server's queries over DoH, with no fallback to plain DNS.
::TIP~network~Outgoing connections use ports 49152 to 65535, 16384 in all; netsh int ipv4 show~dynamicport tcp shows the range, and the smallest range allowed is 255 ports.
::TIP~network~The TcpWindowSize registry value under Tcpip\Parameters is ignored; the receive window~comes from autotuning, which netsh int tcp show global reports.
::TIP~network~netsh int ip reset overwrites the Tcpip\Parameters and DHCP\Parameters registry keys, the~same effect as removing and reinstalling TCP/IP; restart afterwards.
::TIP~network~netsh winsock show catalog lists every Winsock provider, netsh winsock remove provider ID~drops a single LSP, and netsh winsock reset removes all custom LSPs.
::TIP~network~Since Windows 10 version 2004: pktmon start -c captures packets, pktmon counters shows~packet and drop counts per driver, and pktmon etl2txt turns the .etl log into text.
::TIP~network~From an admin prompt, netsh wlan show wlanreport builds an HTML report of the last 3 days~of Wi-Fi sessions, with disconnect reasons, and prints where it saved it.
::TIP~apps~Since Windows 10 version 2004, timeBeginPeriod no longer changes the timer resolution~globally; only processes that call it are guaranteed the higher resolution.
::TIP~apps~Windows 11: by default, a process that owns a window loses its guaranteed high timer~resolution while it is minimized, fully covered, or otherwise invisible and silent.
::TIP~apps~Since Windows 10 version 1607, LongPathsEnabled=1 lifts the 260-character MAX_PATH limit~only for apps whose manifest declares longPathAware; others are unaffected.
::TIP~apps~Each process reads LongPathsEnabled once, at its first affected file call, and never~rereads it; restart running apps, or reboot, after changing the value.
::TIP~apps~Windows may hold back programs in the Run key and the Startup folder until they are less~likely to slow the desktop, so their start time is not guaranteed.
::TIP~apps~Run and RunOnce entries are skipped in Safe Mode; prefixing a RunOnce value name with an~asterisk forces that program to run even in Safe Mode.
::TIP~apps~If you disable a Store or MSIX app's startup task in Task Manager, the app cannot switch it~back on programmatically; it stays off until you re-enable it.
::TIP~apps~Remove-AppxProvisionedPackage only stops an app installing for new user accounts; existing~accounts keep it until you also run Remove-AppxPackage -AllUsers.
::TIP~apps~Windows 11 24H2+, Enterprise and Education: policy Remove Default Microsoft Store packages~from the system removes chosen inbox apps at sign-in and blocks reinstalls.
::TIP~apps~The python and python3 commands that open the Microsoft Store are App Installer aliases;~switch those entries off in Manage app execution aliases to remove them.
::TIP~apps~winget export -o apps.json lists installed apps found in a winget source; winget import -i~apps.json installs them all. Unmatched apps are left out with a warning.
::TIP~advanced~FeatureSettingsOverride=1 with FeatureSettingsOverrideMask=3 turns off only the Spectre v2~fix; Override=3 also turns off Meltdown, MDS and L1TF fixes. Restart to apply.
::TIP~advanced~Windows client: on AMD and ARM CPUs, user-to-kernel protection for Spectre v2~(CVE-2017-5715) is off by default, while it is on by default for Intel CPUs.
::TIP~advanced~Microsoft's BCDEdit reference marks useplatformclock, useplatformtick, disabledynamictick~and tscsyncpolicy as for debugging only; boot option changes need a restart.
::TIP~advanced~When QueryPerformanceCounter runs on HPET or the ACPI PM timer instead of the TSC, each~call needs a kernel transition and costs about 0.8 to 1.0 microseconds.
::TIP~advanced~bcdedit /set {current} bootmenupolicy Legacy brings back the F8 Advanced options menu that~the default Standard policy ignores; onetimeadvancedoptions on does it once.
::TIP~advanced~Microsoft advises preferring IPv4 (DisabledComponents 0x20) over disabling IPv6; disabling~with 0xFFFFFFFF instead of 0xFF adds a 5-second startup delay.
::TIP~advanced~Since Windows 10 version 1607, Pro and up: Do not include drivers with Windows Updates~blocks drivers in quality updates only; feature updates can still install drivers.
::TIP~advanced~Realtime priority preempts even OS threads: a realtime process that runs for more than a~brief interval can stop disk caches flushing and freeze the mouse.
::TIP~advanced~Idle CPU priority does not stop a process slowing the PC with disk and memory use;~background mode also lowers those, but a process can only enter it for itself.
::TIP~advanced~Delete-on-reboot jobs in PendingFileRenameOperations run right after AUTOCHK, before paging~files are created; a folder is removed only if it is empty by then.
::TIP~advanced~chkntfs /x excludes drives from the boot-time disk check, but each /x replaces the previous~one, so list every drive in one command; chkntfs /d restores defaults.
::TIP~advanced~To read past chkdsk results, filter the Event Viewer log Windows Logs, Application by the~event sources Chkdsk and Wininit.
::TIP~backups~Apps and scripts get no new restore point if one was made in the last 24 hours; DWORD~SystemRestorePointCreationFrequency (minutes, 0 = no limit) changes that.
::TIP~backups~Started from normal Windows, System Restore first saves a restore point, so a wrong pick~can be reverted with Undo System Restore.
::TIP~backups~Windows 10: restoring a point from before an update can stop with 0xc000021a; in WinRE~Startup Settings, pick Disable driver signature enforcement (F7) to let it finish.
::TIP~backups~systempropertiesprotection.exe opens the System Protection tab directly, where you can~check whether C: is protected, turn it on and set the disk space cap.
::TIP~backups~vssadmin list shadowstorage shows how much space restore points may use; lowering it with~vssadmin resize shadowstorage can delete existing shadow copies.
::TIP~backups~Since Windows 10 1803 RegBack hives are 0 KB; set DWORD EnablePeriodicBackup=1 in~HKLM\System\CurrentControlSet\Control\Session Manager\Configuration Manager and reboot.
::TIP~backups~reg restore puts a reg save .hiv back and replaces the key's contents; importing a reg~export .reg file only merges, so values added since stay.
::TIP~backups~File History backs up hourly by default, and its default retention policy is disabled, so~previous versions are kept until you clean them up or change it.
::TIP~backups~FhManagew.exe -cleanup 30 deletes File History versions older than 30 days, but always~keeps the newest version of every file still in the backup scope.
::TIP~backups~WinRE starts on its own after two failed boots in a row, or after two unexpected shutdowns~or reboots within two minutes of boot completing.
::TIP~backups~powercfg /import needs a full path to the .pow file and gives the plan a new GUID unless~you pass one as the second argument; powercfg /list shows it.
::TIP~tools~Kernel-Power 41 stores BugcheckCode in decimal: 159 is stop code 0x9F. Convert it to hex~before looking it up; 0 means no stop code was recorded.
::TIP~tools~Kernel-Power 41: nonzero PowerButtonTimestamp means the power button was held; all zeros~point to power loss, a hard hang or a crash with no dump file (volmgr event 46).
::TIP~tools~When a hardware error forces a restart, WHEA-Logger writes it to the System log only after~the next boot, from an error record saved before the reset.
::TIP~tools~After a crash with a too-small system-managed pagefile, Automatic memory dump grows it to~at least RAM size for 4 weeks; delete CrashControl\LastCrashTime to undo it.
::TIP~tools~USB keyboards: set CrashOnCtrlScroll=1 in the kbdhid\Parameters service key and reboot;~right Ctrl plus Scroll Lock twice then forces bug check 0xE2, even on most hangs.
::TIP~tools~Local app crash dumps are off by default; adding HKLM\SOFTWARE\Microsoft\Windows\Windows~Error Reporting\LocalDumps keeps up to 10 minidumps in AppData\Local\CrashDumps.
::TIP~tools~perfmon /rel opens Reliability Monitor directly, and perfmon /report runs the System~Diagnostics collector and shows its report when it finishes.
::TIP~tools~setx cuts any value past 1024 characters and saves the cut text, so setx PATH with a long~PATH loses entries; new values reach only newly opened windows.
::TIP~tools~cmd runs a program from the current folder before searching PATH; defining the variable~NoDefaultCurrentDirectoryInExePath, any value, makes it search PATH only.
::TIP~tools~openfiles /query shows locally opened files only after openfiles /local on and a restart;~that flag tracks local file handles and can slow the PC, so turn it off after.
::TIP~tools~bcdedit /set bootlog yes makes every boot write C:\Windows\ntbtlog.txt, a list of loaded~and unloaded drivers; set it back to no when done.
::TIP~tools~The UAC slider at Never notify keeps UAC on: admins are auto-approved, standard users~denied. Only turning off Run all administrators in Admin Approval Mode disables it.
::TIP~tools~Drive letters mapped in a normal window are missing in an elevated one, since each UAC~token has its own logon session; use the UNC path or map the drive again there.
::TIP~presets~Fast Startup never applies to Restart: Restart always runs a full boot cycle, so after~installing a driver use Restart rather than Shut down.
::TIP~presets~shutdown /s /t 0 does a full shutdown even with Fast Startup on; shutdown /s /hybrid /t 0~does a Fast Startup shutdown instead.
::TIP~presets~A full hiberfil.sys defaults to 40 percent of RAM; powercfg /h /type reduced cuts it to 20~percent, keeping Fast Startup but dropping hibernate and hybrid sleep.
::TIP~presets~Since Windows 11 24H2, Energy saver replaces Battery saver; it can run while plugged in,~and while on it locks the power mode and turns off transparency effects.
::TIP~presets~powercfg /energy observes the system for 60 seconds by default (/duration changes it) and~saves an HTML report in the current folder; run it with no apps open.
::TIP~presets~powercfg /requests lists the apps and drivers keeping the display on or blocking sleep;~powercfg /requestsoverride process NAME.exe display system overrides them.
::TIP~presets~Power mode only works with Balanced or a plan derived from it; with High performance or~Power saver active, Windows 11 locks it and Windows 10 hides the slider.
::TIP~presets~In powercfg aliases, SCHEME_MIN means minimum power savings: powercfg /setactive SCHEME_MIN~selects High performance, and SCHEME_MAX selects Power saver.
::TIP~presets~Modern Standby PCs only allow Balanced or plans derived from it; powercfg /a shows Standby~(S0 Low Power Idle) when the PC uses Modern Standby.
::TIP~presets~AllowTelemetry 0 (Diagnostic data off) only works on Enterprise, Education and Server~editions; on other editions Windows treats it as 1, Required.
::TIP~presets~Game Mode can switch the CPU to a GameMode power profile while a game runs, but on laptops~that profile exists only if the OEM provisioned it.
::TIP~presets~Delete diagnostic data (Settings, Diagnostics and feedback) erases this device's data at~Microsoft, not your Microsoft account data, and does not stop new uploads.
::TIP~presets~Since Windows 10 version 1703, PCs with more than 3.5 GB of RAM run most services in their~own svchost.exe, so Task Manager lists dozens of Service Host entries.
::TIP~presets~Per-user services like BcastDVRUserService_18f113 are recreated at each sign-in; to disable~one, set Start=4 on its template in HKLM\SYSTEM\CurrentControlSet\Services.
::TIP~presets~sc config NAME start= delayed-auto sets Automatic (Delayed Start); the space after start=~is mandatory, without it the command fails.
::TIP~presets~Since Windows 10 version 2004, Hardware-accelerated GPU scheduling (Settings, System,~Display, Graphics) only shows up if the GPU and a WDDM 2.7 driver support it.
::TIP~presets~Windows 11: Optimizations for windowed games moves DirectX 10 and 11 windowed and~borderless games to flip-model presentation; turning on Auto HDR forces it on.
rem ---- ::STEAMCFG~ rows: Steam client settings - key path~value asked~default~label~question~note ----
::STEAMCFG~UserLocalConfigStore\LibraryLowPerfMode~1~0~Low performance mode for the library~Turn on low performance mode for the library, with fewer animations~-
::STEAMCFG~UserLocalConfigStore\LibraryLowBandwidthMode~1~0~Low bandwidth mode for the library~Turn on low bandwidth mode for the library~Low bandwidth: the library fetches less from the network; game downloads keep their speed.
::STEAMCFG~UserLocalConfigStore\LibraryDisableCommunityContent~1~0~Hide community content in the library~Hide community content in the library's game pages~-
::STEAMCFG~UserLocalConfigStore\Software\Valve\Steam\SmallMode~1~0~Small mode for the library~Switch the library to small mode, a compact list of games~Small mode only changes the look; the View menu in Steam switches it back.
::STEAMCFG~UserLocalConfigStore\system\EnableGameOverlay~0~1~Steam Overlay in games~Turn the Steam Overlay off in games~Overlay off: no in-game Steam chat, web browser or other overlay features.
::STEAMCFG~UserLocalConfigStore\streaming_v2\EnableStreaming~0~1~Remote Play~Turn Remote Play off~Remote Play off: no streaming of your games to or from this PC, Remote Play Together included.
::STEAMCFG~UserLocalConfigStore\friends\SignIntoFriends~0~1~Signing in to friends when Steam starts~Stop signing in to friends when Steam starts~Friends sign-in off: chat and the friends list stay offline until you sign in yourself.
rem ---- ::SVCFIX~ rows: services by symptom for the Leftover settings check ----
rem  Read by :_lcSvcGroups. Fields: symptom group, service, Windows start type (1 System, 2 Automatic,
rem  3 Manual), then 1 when Windows delays the automatic start, 0 when it does not, ro for a Microsoft
rem  Defender service that only Windows Security may change (reported, never written). The rows of a
rem  group stay together. Start types as Windows 11 24H2 ships them, read from its component manifests;
rem  where an earlier build ships another type, old/build/new: 3/26100/2 is Manual before build 26100
rem  and Automatic from it. No row for DoSvc or UsoSvc: their start type and delayed start vary by build.
::SVCFIX~No sound~Audiosrv~2~0
::SVCFIX~No sound~AudioEndpointBuilder~2~0
::SVCFIX~Bluetooth devices missing~bthserv~3~0
::SVCFIX~Bluetooth devices missing~BTAGService~3~0
::SVCFIX~Bluetooth devices missing~BthAvctpSvc~3~0
::SVCFIX~Bluetooth devices missing~BluetoothUserService~3~0
::SVCFIX~Game Pass will not sign in~XblAuthManager~3~0
::SVCFIX~Game Pass will not sign in~XblGameSave~3~0
::SVCFIX~Game Pass will not sign in~XboxNetApiSvc~3~0
::SVCFIX~Game Pass will not sign in~XboxGipSvc~3~0
::SVCFIX~Game Pass will not sign in~IKEEXT~3~0
::SVCFIX~Game Pass will not sign in~iphlpsvc~2~0
::SVCFIX~Printing fails~Spooler~2~0
::SVCFIX~Store will not install apps~ClipSVC~3~0
::SVCFIX~Store will not install apps~AppXSvc~3/26100/2~0
::SVCFIX~Store will not install apps~InstallService~3~0
::SVCFIX~Store will not install apps~wlidsvc~3~0
::SVCFIX~VPN will not connect~RasMan~3~0
::SVCFIX~VPN will not connect~TapiSrv~3~0
::SVCFIX~VPN will not connect~SstpSvc~3~0
::SVCFIX~Data usage page empty~DusmSvc~2~0
::SVCFIX~Data usage page empty~DPS~2~0
::SVCFIX~Camera or microphone blocked~camsvc~3/26100/2~0
::SVCFIX~Camera or microphone blocked~FrameServer~3~0
::SVCFIX~AutoPlay or ISO mounting fails~ShellHWDetection~2~0
::SVCFIX~Wi-Fi missing~WlanSvc~3~0
::SVCFIX~Wi-Fi missing~Wcmsvc~2~0
::SVCFIX~Network file sharing fails~LanmanServer~2~0
::SVCFIX~Network file sharing fails~LanmanWorkstation~2~0
::SVCFIX~No notifications~WpnService~2~0
::SVCFIX~Clock does not sync~W32Time~3~0
::SVCFIX~Efficiency mode missing~bam~1~0
rem ---- ::LCV~ rows: what the Leftover settings check reads in its drift sections (:_lcDrift) ----
rem  ::LCV~section~rule~fix~key or task path~value name~Windows default~sincript's own value~label
rem  Sections mnt wu sec exc sch mem, in this order; rules as named in :_lcVal. Fix: del removes the
rem  value, setd / sets write the Windows default as a DWORD / string, svc restores the start type
rem  (2d = Automatic, delayed start; 3v = Manual here, the shipped default varies by build), task turns
rem  the task back on, open opens Settings, ro1 / ro2 and - only report. Windows default - = not set.
rem  Own: the values sincript itself writes there (a hit in its backups then reads as its choice),
rem  all for tasks and services, - for none. No ! % ^ & | < > " in a row, no empty field.
::LCV~mnt~nz~del~HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\Maintenance~MaintenanceDisabled~-~-~Automatic Maintenance switched off
::LCV~mnt~eq0~del~HKLM\SOFTWARE\Policies\Microsoft\Windows\ScheduledDiagnostics~EnabledExecution~-~-~Scheduled diagnostics switched off by policy
::LCV~mnt~nz~setd~HKLM\SYSTEM\CurrentControlSet\Control\FileSystem~DisableDeleteNotification~0~-~TRIM no longer sent to SSDs (NTFS)
::LCV~mnt~svc~svc~HKLM\SYSTEM\CurrentControlSet\Services\defragsvc~Start~3~all~Optimize drives (defragsvc)
::LCV~mnt~task~task~\Microsoft\Windows\Defrag\ScheduledDefrag~-~Ready~all~Weekly SSD re-TRIM and HDD defrag (skipped on battery by design)
::LCV~mnt~task~task~\Microsoft\Windows\DiskCleanup\SilentCleanup~-~Ready~all~Disk Cleanup when free space runs low
::LCV~mnt~task~task~\Microsoft\Windows\Servicing\StartComponentCleanup~-~Ready~all~Component store (WinSxS) cleanup
::LCV~mnt~task~task~\Microsoft\Windows\Chkdsk\ProactiveScan~-~Ready~all~NTFS volume health scan
::LCV~mnt~task~task~\Microsoft\Windows\Diagnosis\Scheduled~-~Ready~all~Scheduled maintenance troubleshooting
::LCV~mnt~task~task~\Microsoft\Windows\MemoryDiagnostic\ProcessMemoryDiagnosticEvents~-~Ready~all~Schedules a memory test after system errors
::LCV~mnt~task~task~\Microsoft\Windows\Data Integrity Scan\Data Integrity Scan~-~Ready~all~Scans fault-tolerant volumes for hidden corruption
::LCV~wu~nz~del~HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate~DisableWindowsUpdateAccess~-~-~Windows Update blocked by policy
::LCV~wu~nz~del~HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate~DoNotConnectToWindowsUpdateInternetLocations~-~-~Update servers on the internet blocked by policy
::LCV~wu~nz~del~HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate~SetDisableUXWUAccess~-~-~Windows Update controls hidden by policy
::LCV~wu~usewu~del~HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU~UseWUServer~-~-~Updates taken from the private server below
::LCV~wu~wsus~del~HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate~WUServer~-~-~Private update server (WSUS)
::LCV~wu~wsus~del~HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate~WUStatusServer~-~-~Private update reporting server (WSUS)
::LCV~wu~nz~del~HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU~NoAutoUpdate~-~-~Automatic updates switched off by policy
::LCV~wu~pause~open~HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings~PauseUpdatesExpiryTime~-~-~Update pause
::LCV~wu~svc~svc~HKLM\SYSTEM\CurrentControlSet\Services\wuauserv~Start~3~all~Windows Update (wuauserv)
::LCV~wu~svc~svc~HKLM\SYSTEM\CurrentControlSet\Services\UsoSvc~Start~3v~all~Update Orchestrator Service (UsoSvc)
::LCV~wu~svc~svc~HKLM\SYSTEM\CurrentControlSet\Services\DoSvc~Start~3v~all~Delivery Optimization (DoSvc)
::LCV~wu~svc~ro2~HKLM\SYSTEM\CurrentControlSet\Services\WaaSMedicSvc~Start~3~all~Windows Update Medic Service (WaaSMedicSvc)
::LCV~wu~task~task~\Microsoft\Windows\WindowsUpdate\Scheduled Start~-~Ready~all~Starts Windows Update for its scheduled scans
::LCV~wu~hosts~-~-~-~-~-~The hosts file
::LCV~sec~avprod~-~-~-~-~-~Registered antivirus list
::LCV~sec~mpstat~-~-~-~-~-~Microsoft Defender status
::LCV~sec~nz~del~HKLM\SOFTWARE\Policies\Microsoft\Windows Defender~DisableAntiSpyware~-~-~Old Defender off switch, ignored since platform 4.18.2108
::LCV~sec~nz~del~HKLM\SOFTWARE\Policies\Microsoft\Windows Defender~DisableAntiVirus~-~-~Old antivirus off switch, ignored since platform 4.18.2108
::LCV~sec~nzrt~del~HKLM\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection~DisableRealtimeMonitoring~-~-~Real-time protection switched off by policy
::LCV~sec~nzrt~del~HKLM\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection~DisableBehaviorMonitoring~-~-~Behavior monitoring switched off by policy
::LCV~sec~nzrt~del~HKLM\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection~DisableOnAccessProtection~-~-~Scanning files on access switched off by policy
::LCV~sec~nzrt~del~HKLM\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection~DisableScanOnRealtimeEnable~-~-~Scanning started programs switched off by policy
::LCV~sec~svc~svc~HKLM\SYSTEM\CurrentControlSet\Services\wscsvc~Start~2d~all~Security Center (wscsvc)
::LCV~sec~svc~svc~HKLM\SYSTEM\CurrentControlSet\Services\SecurityHealthService~Start~3~all~Windows Security Service (SecurityHealthService)
::LCV~sec~svc~ro1~HKLM\SYSTEM\CurrentControlSet\Services\WinDefend~Start~2~all~Microsoft Defender Antivirus Service (WinDefend)
::LCV~sec~svc~ro1~HKLM\SYSTEM\CurrentControlSet\Services\WdNisSvc~Start~3~all~Defender Network Inspection Service (WdNisSvc)
::LCV~exc~ne~setd~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters~EnablePrefetcher~3~-~Prefetcher changed (SysMain itself is a separate choice)
::LCV~exc~ne~setd~HKLM\SYSTEM\CurrentControlSet\Control~SvcHostSplitThresholdInKB~3670016~-~Service host grouping changed - some PC makers set it
::LCV~exc~eq30000~del~HKLM\SYSTEM\CurrentControlSet\Control~ServicesPipeTimeout~-~-~Service start timeout set to its own default - no effect
::LCV~sch~sresp~setd~HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile~SystemResponsiveness~20~-~CPU share MMCSS keeps for background work
::LCV~sch~nz~del~HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile~NoLazyMode~-~-~MMCSS kept in its full cycle, never idle
::LCV~sch~any~del~HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile~LazyModeTimeout~-~-~MMCSS idle-mode timeout
::LCV~sch~any~del~HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games~Priority When Yielded~-~-~Games task priority while yielding
::LCV~sch~miss~setd~HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games~Priority~2~-~Games task priority gone - MMCSS then uses 1 (BoosterX)
::LCV~sch~miss~sets~HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games~Scheduling Category~Medium~-~Games task category gone - MMCSS then uses Low (BoosterX)
::LCV~sch~want~setd~HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Window Manager~Priority~5~-~Window Manager task priority
::LCV~sch~want~sets~HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Window Manager~Scheduling Category~Medium~-~Window Manager task category
::LCV~sch~any~del~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel~MaxDynamicTickDuration~-~-~Longest tick-free stretch (100 ns units)
::LCV~sch~any~del~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel~EnablePerCpuClockTickScheduling~-~-~Per-processor clock tick scheduling
::LCV~sch~any~del~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel~ForceForegroundBoostDecay~-~-~Foreground boost decay forced
::LCV~sch~any~del~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel~SchedulerAssistThreadFlagOverride~-~-~Scheduler assist thread flags overridden
::LCV~sch~eq0~del~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel~DisableLowQosTimerResolution~-~-~Background work may raise the timer resolution
::LCV~sch~any~del~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\I/O System~PassiveIntRealTimeWorkerPriority~-~-~Real-time priority for passive interrupt work
::LCV~sch~w32ps~setd~HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl~Win32PrioritySeparation~2~-~Processor scheduling
::LCV~mem~nz~setd~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management~DisablePagingExecutive~0~-~Kernel kept out of the page file (costs RAM)
::LCV~mem~nz~setd~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management~SecondLevelDataCache~0~-~CPU cache size override (Windows reads it itself)
::LCV~mem~nz~setd~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management~NonPagedPoolSize~0~-~Fixed non-paged pool size
::LCV~mem~nz~setd~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management~PagedPoolSize~0~-~Fixed paged pool size
::LCV~mem~nz~setd~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management~SystemPages~0~-~Fixed number of system page-table entries
::LCV~mem~nz~del~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management~IoPageLockLimit~-~-~I/O page lock limit (XP era)
::LCV~mem~nz~del~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management~PoolUsageMaximum~-~-~Pool trimming threshold
::LCV~mem~nz~del~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management~MaxLazyWritePages~-~-~Lazy writer page limit
::LCV~mem~nz~del~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management~LargeWriteSize~-~-~Large write size
::LCV~mem~nz~del~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management~CacheUnmapBehindLengthInMB~-~-~File cache unmap-behind length
::LCV~mem~nz~del~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management~EnableAsyncLazywrite~-~-~Asynchronous lazy writes
::LCV~mem~nz~del~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager~ModifiedWriteMaximum~-~-~Modified page writer limit
::LCV~mem~nz~del~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Configuration Manager~RegistryLazyFlushInterval~-~-~Registry flush delay - more data lost on a power cut
::LCV~mem~nz~setd~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager~HeapDeCommitFreeBlockThreshold~0~-~Heap decommit threshold
::LCV~mem~nz~setd~HKLM\SYSTEM\CurrentControlSet\Control\FileSystem~NtfsMemoryUsage~0~-~NTFS memory use
::LCV~mem~any~del~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel~DpcWatchdogPeriod~-~-~DPC watchdog period (0 turns the 0x133 check off)
::LCV~mem~eq0~del~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel~ThreadDpcEnable~-~-~Threaded DPCs switched off
::LCV~mem~nz~setd~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Executive~AdditionalCriticalWorkerThreads~0~-~Extra critical worker threads
::LCV~mem~nz~setd~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Executive~AdditionalDelayedWorkerThreads~0~-~Extra delayed worker threads
::LCV~mem~info1~-~HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management~LargeSystemCache~0~1~Large file cache (a Performance opt-in) - reported only
rem ---- ::SVCREFUSE~ rows: services :SvcGroupOff never disables - name~kind (core, prot or upd) ----
rem  Every core service of the Leftover check (:_lcSvcAll; a test keeps it inside this list), the ones
rem  Windows cannot run without, the update services and the protection services. The one list:
rem  :SvcDepends says of these that sincript never disables them, and the startup manager's service
rem  worker (:StartupSvcWorker) never offers them.
::SVCREFUSE~Dnscache~core
::SVCREFUSE~Dhcp~core
::SVCREFUSE~nsi~core
::SVCREFUSE~NlaSvc~core
::SVCREFUSE~BFE~prot
::SVCREFUSE~MpsSvc~prot
::SVCREFUSE~EventLog~core
::SVCREFUSE~Schedule~core
::SVCREFUSE~Winmgmt~core
::SVCREFUSE~SystemEventsBroker~core
::SVCREFUSE~BrokerInfrastructure~core
::SVCREFUSE~Appinfo~core
::SVCREFUSE~BITS~upd
::SVCREFUSE~msiserver~upd
::SVCREFUSE~TrustedInstaller~upd
::SVCREFUSE~RpcSs~core
::SVCREFUSE~RpcEptMapper~core
::SVCREFUSE~DcomLaunch~core
::SVCREFUSE~PlugPlay~core
::SVCREFUSE~LSM~core
::SVCREFUSE~SamSs~core
::SVCREFUSE~Power~core
::SVCREFUSE~ProfSvc~core
::SVCREFUSE~gpsvc~core
::SVCREFUSE~CoreMessagingRegistrar~core
::SVCREFUSE~UserManager~core
::SVCREFUSE~StateRepository~core
::SVCREFUSE~CryptSvc~core
::SVCREFUSE~EventSystem~core
::SVCREFUSE~Audiosrv~core
::SVCREFUSE~AudioEndpointBuilder~core
::SVCREFUSE~wuauserv~upd
::SVCREFUSE~UsoSvc~upd
::SVCREFUSE~WaaSMedicSvc~upd
::SVCREFUSE~WinDefend~prot
::SVCREFUSE~WdNisSvc~prot
::SVCREFUSE~WdBoot~prot
::SVCREFUSE~WdFilter~prot
::SVCREFUSE~Sense~prot
::SVCREFUSE~MDCoreSvc~prot
::SVCREFUSE~SecurityHealthService~prot
::SVCREFUSE~wscsvc~prot
::SVCREFUSE~SgrmBroker~prot
::SVCREFUSE~webthreatdefsvc~prot
::SVCREFUSE~webthreatdefusersvc~prot
rem ---- ::BCACHE~ rows: browsers whose caches Cleanup clears - process~name~root~folder~layout ----
rem  Read by :BrowserFind and :BrowserCaches. root = NAME of the variable that holds the folder's
rem  parent, read late; layout: chromium = a User Data folder with the profiles Default, Guest Profile
rem  and Profile N; opera = a folder whose Opera* folders are one profile each; firefox = a Profiles
rem  folder; crash = a folder that holds only crash reports and is emptied itself, which is why
rem  Firefox's Crash Reports is the only row with it. No ! % ^ & | < > " in a row.
::BCACHE~chrome.exe~Chrome~LocalAppData~Google\Chrome\User Data~chromium
::BCACHE~msedge.exe~Edge~LocalAppData~Microsoft\Edge\User Data~chromium
::BCACHE~brave.exe~Brave~LocalAppData~BraveSoftware\Brave-Browser\User Data~chromium
::BCACHE~vivaldi.exe~Vivaldi~LocalAppData~Vivaldi\User Data~chromium
::BCACHE~opera.exe~Opera~AppData~Opera Software~opera
::BCACHE~opera.exe~Opera~LocalAppData~Opera Software~opera
::BCACHE~firefox.exe~Firefox~LocalAppData~Mozilla\Firefox\Profiles~firefox
::BCACHE~firefox.exe~Firefox~AppData~Mozilla\Firefox\Crash Reports~crash
::BCACHE~thorium.exe~Thorium~LocalAppData~Thorium\User Data~chromium
::BCACHE~chrome.exe~Chromium~LocalAppData~Chromium\User Data~chromium
::BCACHE~chrome.exe~Chrome Beta~LocalAppData~Google\Chrome Beta\User Data~chromium
::BCACHE~chrome.exe~Chrome Dev~LocalAppData~Google\Chrome Dev\User Data~chromium
::BCACHE~chrome.exe~Chrome Canary~LocalAppData~Google\Chrome SxS\User Data~chromium
::BCACHE~msedge.exe~Edge Beta~LocalAppData~Microsoft\Edge Beta\User Data~chromium
::BCACHE~msedge.exe~Edge Dev~LocalAppData~Microsoft\Edge Dev\User Data~chromium
::BCACHE~msedge.exe~Edge Canary~LocalAppData~Microsoft\Edge SxS\User Data~chromium
::BCACHE~brave.exe~Brave Beta~LocalAppData~BraveSoftware\Brave-Browser-Beta\User Data~chromium
::BCACHE~vivaldi.exe~Vivaldi Snapshot~LocalAppData~Vivaldi Snapshot\User Data~chromium
::BCACHE~chrome.exe~Supermium~LocalAppData~Supermium\User Data~chromium
::BCACHE~chrome.exe~Ungoogled~LocalAppData~ungoogled-chromium\User Data~chromium
::BCACHE~chrome.exe~Cent~LocalAppData~CentBrowser\User Data~chromium
::BCACHE~browser.exe~Yandex~LocalAppData~Yandex\YandexBrowser\User Data~chromium
::BCACHE~arc.exe~Arc~LocalAppData~Arc\User Data~chromium
::BCACHE~whale.exe~Whale~LocalAppData~Naver\Naver Whale\User Data~chromium
::BCACHE~waterfox.exe~Waterfox~LocalAppData~Waterfox\Profiles~firefox
::BCACHE~librewolf.exe~LibreWolf~LocalAppData~librewolf\Profiles~firefox
::BCACHE~floorp.exe~Floorp~LocalAppData~Floorp\Profiles~firefox
::BCACHE~zen.exe~Zen~LocalAppData~zen\Profiles~firefox
rem ---- ::BCDIR~ rows: the only folders :BrowserCaches empties - layout~where~folder~days ----
rem  where: profile = in each profile folder, top = in the row's folder itself; folder - = that folder
rem  itself. Caches at any age (0), crash reports from 7 days. Opera uses the chromium rows. Never a
rem  folder that holds history, cookies, passwords, sessions, site data or extensions.
::BCDIR~chromium~profile~Cache~0
::BCDIR~chromium~profile~Code Cache~0
::BCDIR~chromium~profile~GPUCache~0
::BCDIR~chromium~profile~Media Cache~0
::BCDIR~chromium~profile~DawnGraphiteCache~0
::BCDIR~chromium~profile~DawnWebGPUCache~0
::BCDIR~chromium~top~ShaderCache~0
::BCDIR~chromium~top~GrShaderCache~0
::BCDIR~chromium~top~GraphiteDawnCache~0
::BCDIR~chromium~top~GPUPersistentCache~0
::BCDIR~chromium~top~component_crx_cache~0
::BCDIR~chromium~top~extensions_crx_cache~0
::BCDIR~chromium~top~Crashpad\reports~7
::BCDIR~chromium~top~Crash Reports~7
::BCDIR~firefox~profile~cache2~0
::BCDIR~firefox~profile~jumpListCache~0
::BCDIR~firefox~profile~OfflineCache~0
::BCDIR~crash~top~-~7
rem =====================================================================================
rem  CLICK PICKER for :Pick - ::PK~<C# 5 line>, dev/picker/PtPick.cs line for line,
rem  read from %_SELFPATH% by :PickInit: ASCII, under 200 chars, no % and no trailing ^.
rem =====================================================================================
::PK~using System;
::PK~using System.Collections.Generic;
::PK~using System.Diagnostics;
::PK~using System.Globalization;
::PK~using System.IO;
::PK~using System.IO.Pipes;
::PK~using System.Runtime.InteropServices;
::PK~using System.Security.AccessControl;
::PK~using System.Security.Principal;
::PK~using System.Text;
::PK~using System.Text.RegularExpressions;
::PK~
::PK~// Standalone prototype. Environment: PT_PK_SOURCE, PT_PK_PREFIX, PT_PK_PIPE, PT_PK_DIR,
::PK~// optional PT_PK_FEED, PT_PK_LOG, PT_PK_SAVE and PT_PK_CLIPFILE; PT_PK_FAULT,
::PK~// PT_PK_AGES, PT_PK_VTLOG and PT_PK_NEAR are for tests only.
::PK~public static class PtPick
::PK~{
::PK~    [StructLayout(LayoutKind.Sequential)]
::PK~    struct Coord { public short X, Y; }
::PK~    [StructLayout(LayoutKind.Sequential)]
::PK~    struct Rect { public short L, T, R, B; }
::PK~    [StructLayout(LayoutKind.Sequential)]
::PK~    struct Screen { public Coord Size, Cursor; public ushort Attr; public Rect Win; public Coord Max; }
::PK~    [StructLayout(LayoutKind.Sequential)]
::PK~    struct BasicInfo { public IntPtr Reserved, Peb, R1, R2, Pid, Parent; }
::PK~    [StructLayout(LayoutKind.Explicit, Size = 20)]
::PK~    struct Record
::PK~    {
::PK~        [FieldOffset(0)] public ushort Type;
::PK~        [FieldOffset(4)] public int KeyDown;
::PK~        [FieldOffset(8)] public ushort Repeat;
::PK~        [FieldOffset(10)] public ushort Key;
::PK~        [FieldOffset(14)] public ushort Ch;
::PK~        [FieldOffset(16)] public uint KeyState;
::PK~        [FieldOffset(4)] public short X;
::PK~        [FieldOffset(6)] public short Y;
::PK~        [FieldOffset(8)] public uint Buttons;
::PK~        [FieldOffset(16)] public uint Flags;
::PK~    }
::PK~    [StructLayout(LayoutKind.Explicit, Size = 4, CharSet = CharSet.Unicode)]
::PK~    struct Cell
::PK~    {
::PK~        [FieldOffset(0)] public char Ch;
::PK~        [FieldOffset(2)] public ushort Attr;
::PK~    }
::PK~    sealed class Row
::PK~    {
::PK~        public int Y;
::PK~        public string Answer, Label, Text;
::PK~        public ushort[] Colors;
::PK~    }
::PK~    sealed class AskBtn
::PK~    {
::PK~        public int X, Y;
::PK~        public string Answer, Text, Normal, Hot;
::PK~    }
::PK~    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
::PK~    static extern IntPtr CreateFileW(string name, uint access, uint share, IntPtr sa, uint disp, uint flags, IntPtr template);
::PK~    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr handle);
::PK~    [DllImport("kernel32.dll")] static extern bool GetConsoleMode(IntPtr handle, out uint mode);
::PK~    [DllImport("kernel32.dll")] static extern bool SetConsoleMode(IntPtr handle, uint mode);
::PK~    [DllImport("kernel32.dll")] static extern bool GetConsoleScreenBufferInfo(IntPtr handle, out Screen info);
::PK~    [DllImport("kernel32.dll")] static extern bool SetConsoleCursorPosition(IntPtr handle, Coord at);
::PK~    [DllImport("kernel32.dll")] static extern bool GetNumberOfConsoleInputEvents(IntPtr handle, out uint count);
::PK~    [DllImport("kernel32.dll")] static extern uint WaitForSingleObject(IntPtr handle, uint ms);
::PK~    [DllImport("kernel32.dll")] static extern bool ReadConsoleInputW(IntPtr handle, [Out] Record[] data, uint size, out uint read);
::PK~    [DllImport("kernel32.dll")] static extern bool PeekConsoleInputW(IntPtr handle, [Out] Record[] data, uint size, out uint read);
::PK~    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
::PK~    static extern bool ReadConsoleOutputCharacterW(IntPtr handle, [Out] char[] data, uint size, Coord at, out uint read);
::PK~    [DllImport("kernel32.dll")]
::PK~    static extern bool ReadConsoleOutputAttribute(IntPtr handle, [Out] ushort[] data, uint size, Coord at, out uint read);
::PK~    [DllImport("kernel32.dll")]
::PK~    static extern bool WriteConsoleOutputAttribute(IntPtr handle, ushort[] data, uint size, Coord at, out uint written);
::PK~    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
::PK~    static extern bool ReadConsoleOutputW(IntPtr handle, [Out] Cell[] data, Coord size, Coord at, ref Rect region);
::PK~    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
::PK~    static extern bool WriteConsoleW(IntPtr handle, string text, uint size, out uint written, IntPtr reserved);
::PK~    [DllImport("kernel32.dll")] static extern IntPtr GetConsoleWindow();
::PK~    [DllImport("kernel32.dll")] static extern bool GetNamedPipeClientProcessId(IntPtr pipe, out uint clientPid);
::PK~    [DllImport("kernel32.dll")] static extern IntPtr GlobalAlloc(uint flags, UIntPtr bytes);
::PK~    [DllImport("kernel32.dll")] static extern IntPtr GlobalLock(IntPtr mem);
::PK~    [DllImport("kernel32.dll")] static extern bool GlobalUnlock(IntPtr mem);
::PK~    [DllImport("kernel32.dll")] static extern IntPtr GlobalFree(IntPtr mem);
::PK~    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
::PK~    static extern int GetClassNameW(IntPtr window, StringBuilder text, int size);
::PK~    [DllImport("user32.dll")] static extern uint GetDoubleClickTime();
::PK~    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
::PK~    [DllImport("user32.dll")] static extern bool OpenClipboard(IntPtr window);
::PK~    [DllImport("user32.dll")] static extern bool EmptyClipboard();
::PK~    [DllImport("user32.dll")] static extern IntPtr SetClipboardData(uint format, IntPtr mem);
::PK~    [DllImport("user32.dll")] static extern bool CloseClipboard();
::PK~    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
::PK~    static extern IntPtr CreateWindowExW(uint exStyle, string kind, string name, uint style, int x, int y, int width, int height,
::PK~        IntPtr parent, IntPtr menu, IntPtr instance, IntPtr param);
::PK~    [DllImport("user32.dll")] static extern bool DestroyWindow(IntPtr window);
::PK~    [DllImport("ntdll.dll")]
::PK~    static extern int NtQueryInformationProcess(IntPtr process, int kind, out BasicInfo info, int size, out int returned);
::PK~
::PK~    const string Esc = "\u001b";
::PK~    static IntPtr input, output;
::PK~    static uint initialInput;
::PK~    static Process parent;
::PK~    static string directory, logPath, saveDir, clipFile, fault, agesPath;
::PK~    static readonly Stopwatch clock = Stopwatch.StartNew();
::PK~    static long lastRelease = -10000;
::PK~    static uint nearFloor;
::PK~    static PipeSecurity pipeSecurity;
::PK~    static NamedPipeServerStream[] gatePipes;
::PK~    static IAsyncResult[] gateWait;
::PK~    static string[] gateNames;
::PK~    static int lastX, lastY, quickX, quickY, armX, armY;
::PK~    // acted: a click has acted in this helper's life. btnPlace: where the question's buttons went.
::PK~    static bool acted;
::PK~    static string btnPlace = "none";
::PK~    static long quickAt = -10000;
::PK~    static bool askRedo;
::PK~    static bool previousLeft;
::PK~    static bool previousAny;
::PK~    static Screen screen;
::PK~    static Coord hintOrigin, hintSize;
::PK~    static int hintCells;
::PK~    static List<Row> rows;
::PK~    static int hot = -1;
::PK~    static int rowsWinW = -1;
::PK~    static FileStream feed;
::PK~    static IAsyncResult feedWrite;
::PK~    static readonly Queue<byte[]> feedEdges = new Queue<byte[]>();
::PK~    static byte[] feedMove;
::PK~    static long feedAt = -100, faultAt;
::PK~    static long clicks;
::PK~    static int pointerX, pointerY, pointerButton;
::PK~    static int promptX, promptY, typeX, typeY, askPressed = -1, askHot = -1;
::PK~    static int wheelX, wheelY, wheelN, typedN;
::PK~    static long buttonsAt;
::PK~    static bool askHanded;
::PK~    static bool winFocused = true;
::PK~    static bool armed;
::PK~    static string heldAnswer;
::PK~    static long heldUntil, heldRelease, noteAt;
::PK~    static int heldAge, heldX, heldY, armedAge;
::PK~    static bool pendingWrap;
::PK~    static string typedBuf = "";
::PK~    static string pressNote = "";
::PK~    // The pick round's Enter default as the pick log shows it: the token, none (no enter file) or bad (unreadable).
::PK~    static string enterNote = "none";
::PK~    static List<AskBtn> askBtns = new List<AskBtn>();
::PK~    static readonly List<int> typedX = new List<int>();
::PK~    static readonly List<int> typedY = new List<int>();
::PK~
::PK~    static void Check(bool ok) { if (!ok) throw new IOException("Console operation failed"); }
::PK~    static Coord At(int x, int y) { Coord c; c.X = (short)x; c.Y = (short)y; return c; }
::PK~    static bool Stopping() { return parent.HasExited || !Directory.Exists(directory) || File.Exists(Path.Combine(directory, "quit")); }
::PK~    static void Write(string text)
::PK~    {
::PK~        uint written;
::PK~        Check(WriteConsoleW(output, text, (uint)text.Length, out written, IntPtr.Zero) && written == text.Length);
::PK~    }
::PK~    // A lit row's paint is cosmetic: a failed or short write is ignored, so it never ends the helper.
::PK~    static void Paint(string text)
::PK~    {
::PK~        uint written;
::PK~        WriteConsoleW(output, text, (uint)text.Length, out written, IntPtr.Zero);
::PK~        string vt = Environment.GetEnvironmentVariable("PT_PK_VTLOG");
::PK~        if (!String.IsNullOrEmpty(vt)) { try { File.AppendAllText(vt, text); } catch { } }
::PK~    }
::PK~    static string Sgr(int foreground)
::PK~    {
::PK~        switch (foreground)
::PK~        {
::PK~            case 15: return "0;1";
::PK~            case 13: return "0;95";
::PK~            case 8: return "0;90";
::PK~            case 6: return "0;33";
::PK~            case 2: return "0;32";
::PK~            default: return "0";
::PK~        }
::PK~    }
::PK~    static string NormalText(string text, ushort[] attrs)
::PK~    {
::PK~        StringBuilder normal = new StringBuilder();
::PK~        string previous = null;
::PK~        for (int x = 0; x < text.Length; x++)
::PK~        {
::PK~            string sgr = Sgr(x < attrs.Length ? attrs[x] & 15 : 7);
::PK~            if (sgr != previous) normal.Append(Esc + "[" + sgr + "m");
::PK~            normal.Append(text[x]); previous = sgr;
::PK~        }
::PK~        return normal.ToString();
::PK~    }
::PK~    // Reads the buffer line from the window's left edge, not only the window: rows read while a widen is still
::PK~    // under way then hold the whole line. Nothing changes until every read has worked.
::PK~    static void FindRows()
::PK~    {
::PK~        Check(GetConsoleScreenBufferInfo(output, out screen));
::PK~        List<Row> found = new List<Row>();
::PK~        int width = Math.Min(98, screen.Size.X - screen.Win.L);
::PK~        char[] chars = new char[width];
::PK~        ushort[] attrs = new ushort[width];
::PK~        for (int y = screen.Win.T; y <= screen.Win.B; y++)
::PK~        {
::PK~            uint got;
::PK~            Check(ReadConsoleOutputCharacterW(output, chars, (uint)width, At(screen.Win.L, y), out got));
::PK~            string text = new string(chars).Replace('\0', ' ');
::PK~            List<int> at = TokenAt(text);
::PK~            if (at.Count != 1 || GapBefore(text, at[0]) != 0) continue;
::PK~            string token; int used;
::PK~            if (!ReadToken(text, at[0], out token, out used)) continue;
::PK~            Check(ReadConsoleOutputAttribute(output, attrs, (uint)width, At(screen.Win.L, y), out got));
::PK~            Row row = new Row();
::PK~            row.Y = y; row.Answer = token;
::PK~            row.Label = text.Substring(at[0] + used).Trim();
::PK~            row.Text = text; row.Colors = (ushort[])attrs.Clone();
::PK~            found.Add(row);
::PK~        }
::PK~        rows = found;
::PK~        hot = -1;
::PK~        rowsWinW = screen.Win.R - screen.Win.L + 1;
::PK~    }
::PK~    static void ResizeRows()
::PK~    {
::PK~        // Re-read on every resize. Repaint only a row that was hot, and only
::PK~        // its attributes: a character in the last cell marks the line wrapped,
::PK~        // and a later widen joins the next line onto it. Cells past the saved
::PK~        // colours keep the attributes the console reflowed.
::PK~        Row highlighted = null;
::PK~        if (hot >= 0 && rows != null && hot < rows.Count) highlighted = rows[hot];
::PK~        FindRows();
::PK~        if (highlighted == null || highlighted.Colors == null) return;
::PK~        for (int i = 0; i < rows.Count; i++)
::PK~        {
::PK~            Row row = rows[i];
::PK~            if (row.Answer != highlighted.Answer || row.Colors == null) continue;
::PK~            int n = row.Colors.Length;
::PK~            if (highlighted.Colors.Length < n) n = highlighted.Colors.Length;
::PK~            for (int x = 0; x < n; x++) row.Colors[x] = highlighted.Colors[x];
::PK~            string text = row.Text == null ? "" : row.Text;
::PK~            // A widen gives the cells past the old width the line's last attribute, lit when the row was lit to its last
::PK~            // cell. Past the text they take the last saved colour; rejoined text keeps the colours read now.
::PK~            for (int x = Math.Max(n, text.TrimEnd(' ').Length); n > 0 && x < row.Colors.Length; x++) row.Colors[x] = highlighted.Colors[n - 1];
::PK~            Draw(i, false);
::PK~            RestoreTail(row, highlighted);
::PK~            break;
::PK~        }
::PK~    }
::PK~    // A narrowing wraps a lit row's tail onto the lines below it. Where the old text still continues there,
::PK~    // put its colours back on the cells Draw lit: the text FindRows read on the row's own line. Only when
::PK~    // nothing of the row follows those cells did the row end inside the old window, and only then has the
::PK~    // console filled the rest of the line with the lit attribute, so only then repaint the rest of it too.
::PK~    static void RestoreTail(Row row, Row old)
::PK~    {
::PK~        string full = old.Text == null ? "" : old.Text.TrimEnd(' ');
::PK~        if (full.Length == 0 || old.Colors == null || old.Colors.Length < full.Length) return;
::PK~        if (!GetConsoleScreenBufferInfo(output, out screen)) return;
::PK~        int w = screen.Win.R - screen.Win.L + 1;
::PK~        for (int from = w, y = row.Y + 1; from < full.Length && y < screen.Size.Y; from += w, y++)
::PK~        {
::PK~            int seg = Math.Min(w, full.Length - from);
::PK~            char[] now = new char[w];
::PK~            uint got;
::PK~            if (!ReadConsoleOutputCharacterW(output, now, (uint)w, At(screen.Win.L, y), out got)) return;
::PK~            string cells = new string(now, 0, (int)got).Replace('\0', ' ');
::PK~            if (cells.Length < seg || cells.Substring(0, seg) != full.Substring(from, seg)) return;
::PK~            bool ended = cells.Substring(seg).Trim(' ').Length == 0;
::PK~            int span = ended ? w : seg;
::PK~            ushort[] attrs = new ushort[span];
::PK~            for (int x = 0; x < span; x++) attrs[x] = old.Colors[Math.Min(from + x, full.Length - 1)];
::PK~            if (ClassicHost())
::PK~            {
::PK~                uint wrote;
::PK~                WriteConsoleOutputAttribute(output, attrs, (uint)span, At(screen.Win.L, y), out wrote);
::PK~                continue;
::PK~            }
::PK~            int line = y - screen.Win.T + 1;
::PK~            if (line < 1 || line > screen.Win.B - screen.Win.T + 1) return;
::PK~            string body = NormalText(full.Substring(from, seg), attrs) + Esc + "[0m" + (ended && seg < w ? Esc + "[K" : "");
::PK~            Paint(Esc + "7" + Esc + "[" + line + ";1H" + body + Esc + "8");
::PK~        }
::PK~    }
::PK~    static int hostKind;
::PK~    static bool ClassicHost()
::PK~    {
::PK~        if (hostKind == 0)
::PK~        {
::PK~            StringBuilder host = new StringBuilder(256);
::PK~            GetClassNameW(GetConsoleWindow(), host, 256);
::PK~            hostKind = host.ToString() == "ConsoleWindowClass" ? 1 : 2;
::PK~        }
::PK~        return hostKind == 1;
::PK~    }
::PK~    // A line is marked wrapped, and a later widen joins the next line onto it, when the classic console
::PK~    // gets a character in the last cell, or ConPTY an attribute there. So the classic console paints
::PK~    // attributes only and every other host paints VT text. Either lights the row's text as FindRows read it
::PK~    // on the row's own line, never a wrapped continuation, up to the window's last cell.
::PK~    static void Draw(int index, bool highlighted)
::PK~    {
::PK~        Row row = rows[index];
::PK~        if (!GetConsoleScreenBufferInfo(output, out screen)) return;
::PK~        int winW = screen.Win.R - screen.Win.L + 1;
::PK~        string text = row.Text == null ? "" : row.Text;
::PK~        bool classic = ClassicHost();
::PK~        int n = text.TrimEnd(' ').Length;
::PK~        if (n > winW) n = winW;
::PK~        if (n < 1 || row.Y < 0 || row.Y >= screen.Size.Y) return;
::PK~        // Rows read before a resize that is still queued can name a line that now holds other text.
::PK~        char[] now = new char[n];
::PK~        uint got;
::PK~        if (!ReadConsoleOutputCharacterW(output, now, (uint)n, At(screen.Win.L, row.Y), out got)) return;
::PK~        if (new string(now, 0, (int)got).Replace('\0', ' ') != text.Substring(0, n)) return;
::PK~        if (!classic)
::PK~        {
::PK~            int line = row.Y - screen.Win.T + 1;
::PK~            if (line < 1 || line > screen.Win.B - screen.Win.T + 1) return;
::PK~            string s = text.Substring(0, n);
::PK~            string body = highlighted ? Esc + "[0;97;45m" + s : NormalText(s, row.Colors == null ? new ushort[0] : row.Colors);
::PK~            // ESC[K erases to the end of the buffer line, which a widen read halfway makes wider than the window.
::PK~            int lineW = screen.Size.X - screen.Win.L;
::PK~            string rest = !highlighted && n < lineW && Blank(row.Y, n, lineW) ? Esc + "[K" : "";
::PK~            Paint(Esc + "7" + Esc + "[" + line + ";1H" + body + Esc + "[0m" + rest + Esc + "8");
::PK~            return;
::PK~        }
::PK~        ushort[] attrs = new ushort[n];
::PK~        if (highlighted)
::PK~        {
::PK~            for (int x = 0; x < n; x++) attrs[x] = 0x5F;
::PK~        }
::PK~        else
::PK~        {
::PK~            ushort[] colors = row.Colors;
::PK~            ushort fill = colors != null && colors.Length > 0 ? colors[colors.Length - 1] : (ushort)7;
::PK~            n = screen.Size.X - screen.Win.L;
::PK~            attrs = new ushort[n];
::PK~            for (int x = 0; x < n; x++)
::PK~                attrs[x] = colors != null && x < colors.Length ? colors[x] : fill;
::PK~        }
::PK~        uint wrote;
::PK~        int x0 = screen.Win.L;
::PK~        WriteConsoleOutputAttribute(output, attrs, (uint)n, At(x0, row.Y), out wrote);
::PK~    }
::PK~    // True when line y holds only blanks from window column from up to column to. Draw lights at most the
::PK~    // window's width, so while a widen is under way the rest of the buffer line can still hold the row's own text.
::PK~    static bool Blank(int y, int from, int to)
::PK~    {
::PK~        if (from >= to) return true;
::PK~        char[] cells = new char[to - from];
::PK~        uint got;
::PK~        if (!ReadConsoleOutputCharacterW(output, cells, (uint)(to - from), At(screen.Win.L + from, y), out got)) return false;
::PK~        return new string(cells, 0, (int)got).Replace('\0', ' ').Trim(' ').Length == 0;
::PK~    }
::PK~    // A widen's buffer-size record can be read while the window is still the old width. FindRows reads the
::PK~    // whole buffer line, so the rows already hold the row's text: this re-read when the width changed is defensive.
::PK~    // Un-paint first: a re-read would take the lit cells as the row's colours.
::PK~    static void Highlight(int index)
::PK~    {
::PK~        if (rowsWinW >= 0 && GetConsoleScreenBufferInfo(output, out screen))
::PK~        {
::PK~            int w = screen.Win.R - screen.Win.L + 1;
::PK~            if (w != rowsWinW)
::PK~            {
::PK~                if (hot >= 0) Draw(hot, false);
::PK~                string keep = null;
::PK~                if (index >= 0 && rows != null && index < rows.Count) keep = rows[index].Answer;
::PK~                List<Row> before = rows;
::PK~                // The re-read serves the paint: if the screen cannot be read, keep the rows and light nothing.
::PK~                try { FindRows(); }
::PK~                catch (IOException) { rows = before; hot = -1; return; }
::PK~                index = -1;
::PK~                if (keep != null)
::PK~                    for (int i = 0; i < rows.Count; i++)
::PK~                        if (rows[i].Answer == keep) { index = i; break; }
::PK~            }
::PK~        }
::PK~        if (index == hot) return;
::PK~        if (hot >= 0) Draw(hot, false);
::PK~        hot = index;
::PK~        if (hot >= 0) Draw(hot, true);
::PK~    }
::PK~    static int Hit(Record r)
::PK~    {
::PK~        if (r.X < screen.Win.L || r.X > screen.Win.R) return -1;
::PK~        for (int i = 0; i < rows.Count; i++) if (rows[i].Y == r.Y) return i;
::PK~        return -1;
::PK~    }
::PK~    static void DisableFeed()
::PK~    {
::PK~        // Dispose can wait for an outstanding write. Never do that on the input/answer path.
::PK~        FileStream abandoned = feed;
::PK~        feed = null; feedWrite = null; feedEdges.Clear(); feedMove = null;
::PK~        if (abandoned != null) System.Threading.ThreadPool.QueueUserWorkItem(delegate { try { abandoned.Dispose(); } catch { } });
::PK~    }
::PK~    static void PumpFeed()
::PK~    {
::PK~        if (feed == null) return;
::PK~        try
::PK~        {
::PK~            if (feedWrite != null)
::PK~            {
::PK~                if (!feedWrite.IsCompleted) return;
::PK~                feed.EndWrite(feedWrite); feedWrite = null;
::PK~            }
::PK~            byte[] data = null;
::PK~            if (feedEdges.Count > 0) data = feedEdges.Dequeue();
::PK~            else if (feedMove != null && clock.ElapsedMilliseconds - feedAt >= 50) { data = feedMove; feedMove = null; }
::PK~            if (data == null) return;
::PK~            feed.Position = 0;
::PK~            feedWrite = feed.BeginWrite(data, 0, data.Length, null, null);
::PK~            feedAt = clock.ElapsedMilliseconds;
::PK~        }
::PK~        catch { DisableFeed(); }
::PK~    }
::PK~    static void Pointer(Record r, bool press, bool release)
::PK~    {
::PK~        if (press) clicks++;
::PK~        pointerX = r.X - screen.Win.L; pointerY = r.Y - screen.Win.T;
::PK~        pointerButton = (r.Buttons & 1) != 0 ? 1 : 0;
::PK~        if (feed == null) return;
::PK~        string text = pointerX + " " + pointerY + " " + pointerButton + " " + clicks;
::PK~        byte[] data = Encoding.ASCII.GetBytes(text.PadRight(32) + "\r\n");
::PK~        if (press || release) { feedMove = null; feedEdges.Enqueue(data); }
::PK~        else feedMove = data;
::PK~        PumpFeed();
::PK~    }
::PK~    // Between rounds QuickEdit (0x40) and mouse input (0x10) stay off. Mouse input without QuickEdit makes a ConPTY
::PK~    // terminal keep the mouse for the program: its wheel stops scrolling the tab. A raw mode set by a child (0) stays.
::PK~    static void KeepNoQuick()
::PK~    {
::PK~        uint mode;
::PK~        Check(GetConsoleMode(input, out mode));
::PK~        if ((mode & 0x50) != 0) Check(SetConsoleMode(input, (mode | 0x80) & ~0x50u));
::PK~    }
::PK~    static void Log(uint inMode, uint outMode, int[] count, string method, bool waiting, bool handedBack, string copyLog, string saveLog, int fin, int fout)
::PK~    {
::PK~        if (String.IsNullOrEmpty(logPath)) return;
::PK~        try
::PK~        {
::PK~            StringBuilder host = new StringBuilder(256);
::PK~            GetClassNameW(GetConsoleWindow(), host, 256);
::PK~            string text = "host=" + host + " in=0x" + inMode.ToString("x") + " out=0x" + outMode.ToString("x");
::PK~            text += " initial=0x" + initialInput.ToString("x");
::PK~            text += waiting ? " round=wait" : " round=pick";
::PK~            string[] kinds = { "key", "mouse", "resize", "focus", "other", "move", "press", "release", "double", "wheel", "queuedMouse",
::PK~                "queuedKey" };
::PK~            for (int i = 0; i < kinds.Length; i++) text += " " + kinds[i] + "=" + count[i];
::PK~            if (waiting) text += (handedBack ? " handback=1" : " handback=0") + " copy=" + copyLog + " save=" + saveLog;
::PK~            text += " fin=" + fin + " fout=" + fout + " presses=" + pressNote;
::PK~            if (!waiting) text += " enter=" + enterNote;
::PK~            File.AppendAllText(logPath, text + " answer=" + method + "\r\n", Encoding.ASCII);
::PK~        }
::PK~        catch { }
::PK~    }
::PK~    static bool Modifier(ushort key)
::PK~    {
::PK~        return key == 16 || key == 17 || key == 18 || key == 20 || key == 91 || key == 92 ||
::PK~            key == 144 || key == 145 || (key >= 160 && key <= 165);
::PK~    }
::PK~    // Cells on screen: East Asian wide and fullwidth characters and surrogate pairs take two.
::PK~    static int CharCells(string text, int i)
::PK~    {
::PK~        char ch = text[i];
::PK~        if (char.IsHighSurrogate(ch) && i + 1 < text.Length && char.IsLowSurrogate(text[i + 1])) return 2;
::PK~        if ((ch >= 0x1100 && ch <= 0x115F) || (ch >= 0x2E80 && ch <= 0xA4CF && ch != 0x303F) || (ch >= 0xAC00 && ch <= 0xD7A3) ||
::PK~            (ch >= 0xF900 && ch <= 0xFAFF) || (ch >= 0xFE30 && ch <= 0xFE4F) || (ch >= 0xFF00 && ch <= 0xFF60) ||
::PK~            (ch >= 0xFFE0 && ch <= 0xFFE6)) return 2;
::PK~        return 1;
::PK~    }
::PK~    static int CharLength(string text, int i)
::PK~    {
::PK~        return char.IsHighSurrogate(text[i]) && i + 1 < text.Length && char.IsLowSurrogate(text[i + 1]) ? 2 : 1;
::PK~    }
::PK~    static int Cells(string text)
::PK~    {
::PK~        int cells = 0;
::PK~        for (int i = 0; i < text.Length; i += CharLength(text, i)) cells += CharCells(text, i);
::PK~        return cells;
::PK~    }
::PK~    // The longest start of text that fits in room cells, never half a surrogate pair.
::PK~    static string Fit(string text, int room)
::PK~    {
::PK~        int cells = 0, i = 0;
::PK~        while (i < text.Length && cells + CharCells(text, i) <= room) { cells += CharCells(text, i); i += CharLength(text, i); }
::PK~        return text.Substring(0, i);
::PK~    }
::PK~    // The cursor sits right after the hint. A resize can rewrap its row, so find the hint's start from the cursor.
::PK~    static void FindHint()
::PK~    {
::PK~        Check(GetConsoleScreenBufferInfo(output, out screen));
::PK~        int width = Math.Max(1, (int)screen.Size.X);
::PK~        long at = Math.Max(0L, (long)screen.Cursor.Y * width + screen.Cursor.X - hintCells), row = at / width;
::PK~        hintOrigin = At((int)(at - row * width), (int)Math.Max(0L, Math.Min(row, (long)screen.Size.Y - 1)));
::PK~        hintSize = screen.Size;
::PK~    }
::PK~    static bool Resized() { return screen.Size.X != hintSize.X || screen.Size.Y != hintSize.Y; }
::PK~    static int PrepareHintRow(bool redraw)
::PK~    {
::PK~        Check(GetConsoleScreenBufferInfo(output, out screen));
::PK~        if (!redraw) hintOrigin = screen.Cursor;
::PK~        else
::PK~        {
::PK~            // A resize the round got no record of (the mouse handed back) is caught here.
::PK~            if (Resized()) FindHint();
::PK~            // Never end the helper over a cell the console no longer has: draw on the cursor's row.
::PK~            if (!SetConsoleCursorPosition(output, hintOrigin))
::PK~            {
::PK~                hintOrigin = At(Math.Max(0, screen.Cursor.X - hintCells), screen.Cursor.Y);
::PK~                SetConsoleCursorPosition(output, hintOrigin);
::PK~            }
::PK~            Write(Esc + "[0J");
::PK~            Check(GetConsoleScreenBufferInfo(output, out screen));
::PK~        }
::PK~        // Reserve the last cell: writing it can wrap, including at the bottom of the buffer.
::PK~        return Math.Max(0, screen.Win.R - hintOrigin.X);
::PK~    }
::PK~    static void DrawHint(string text)
::PK~    {
::PK~        Write(Esc + "[0;90m" + text + Esc + "[0m");
::PK~        hintCells = Cells(text); hintSize = screen.Size;
::PK~    }
::PK~    static void WaitHint(bool handedBack, bool redraw)
::PK~    {
::PK~        int room = PrepareHintRow(redraw);
::PK~        string hint;
::PK~        if (handedBack)
::PK~        {
::PK~            hint = "Press any key to continue.   The mouse scrolls and selects.   C = copy   F = save";
::PK~            if (room < hint.Length) hint = "Press any key.   Mouse scrolls/selects.   C = copy   F = save";
::PK~            if (room < hint.Length) hint = "Press any key.   C = copy   F = save";
::PK~            if (room < hint.Length) hint = "Press any key.";
::PK~        }
::PK~        else
::PK~        {
::PK~            hint = "Click or press any key to continue.   C = copy this screen   F = save it to a file";
::PK~            if (room < hint.Length) hint = "Click or press any key.   C = copy   F = save";
::PK~            if (room < hint.Length) hint = "Click/key. C=copy F=save";
::PK~            if (room < hint.Length) hint = "Click or key.";
::PK~        }
::PK~        if (room < hint.Length) hint = "Key...";
::PK~        if (room < hint.Length) hint = hint.Substring(0, room);
::PK~        DrawHint(hint);
::PK~    }
::PK~    // Fits by cells, not UTF-16 length: a folder name with wide characters must not wrap the row.
::PK~    static void WaitStatus(List<string> options, int room)
::PK~    {
::PK~        string chosen = null;
::PK~        foreach (string option in options) if (Cells(option) <= room) { chosen = option; break; }
::PK~        DrawHint(chosen ?? Fit(options[options.Count - 1], room));
::PK~    }
::PK~    static string ScreenText()
::PK~    {
::PK~        Check(GetConsoleScreenBufferInfo(output, out screen));
::PK~        if (Resized()) FindHint();
::PK~        int width = screen.Win.R - screen.Win.L + 1;
::PK~        int bottom = Math.Min((int)screen.Win.B, (int)hintOrigin.Y - 1);
::PK~        if (width <= 0 || bottom < screen.Win.T) return "";
::PK~        Cell[] row = new Cell[width];
::PK~        Coord size = At(width, 1), zero = At(0, 0);
::PK~        List<string> lines = new List<string>();
::PK~        for (int y = screen.Win.T; y <= bottom; y++)
::PK~        {
::PK~            Rect region;
::PK~            region.L = screen.Win.L; region.T = (short)y;
::PK~            region.R = screen.Win.R; region.B = (short)y;
::PK~            Check(ReadConsoleOutputW(output, row, size, zero, ref region));
::PK~            StringBuilder line = new StringBuilder(width);
::PK~            for (int x = 0; x < width; x++)
::PK~            {
::PK~                if ((row[x].Attr & 0x0200) != 0) continue;
::PK~                char ch = row[x].Ch;
::PK~                line.Append(ch == '\0' ? ' ' : ch);
::PK~            }
::PK~            lines.Add(line.ToString().TrimEnd(' '));
::PK~        }
::PK~        while (lines.Count > 0 && lines[lines.Count - 1].Length == 0) lines.RemoveAt(lines.Count - 1);
::PK~        return String.Join("\r\n", lines.ToArray());
::PK~    }
::PK~    static string ShortWhy(Exception ex, string fallback)
::PK~    {
::PK~        if (ex is UnauthorizedAccessException) return "access denied";
::PK~        if (ex is DirectoryNotFoundException) return "folder missing";
::PK~        if (ex is PathTooLongException) return "path too long";
::PK~        if (ex.HResult == unchecked((int)0x80070070) || ex.HResult == unchecked((int)0x80070027)) return "disk full";
::PK~        return fallback;
::PK~    }
::PK~    // The text is ready before the clipboard opens, and a message-only window of the helper's own owns it: after
::PK~    // OpenClipboard(NULL), EmptyClipboard leaves no owner and SetClipboardData may fail.
::PK~    static bool WriteSystemClipboard(string text, out string why)
::PK~    {
::PK~        why = "clipboard unavailable";
::PK~        IntPtr mem = GlobalAlloc(2, new UIntPtr((uint)((text.Length + 1) * 2)));
::PK~        if (mem == IntPtr.Zero) return false;
::PK~        IntPtr owner = IntPtr.Zero;
::PK~        bool opened = false, placed = false;
::PK~        try
::PK~        {
::PK~            IntPtr ptr = GlobalLock(mem);
::PK~            if (ptr == IntPtr.Zero) return false;
::PK~            try
::PK~            {
::PK~                if (text.Length > 0) Marshal.Copy(text.ToCharArray(), 0, ptr, text.Length);
::PK~                Marshal.WriteInt16(ptr, text.Length * 2, 0);
::PK~            }
::PK~            finally { GlobalUnlock(mem); }
::PK~            owner = CreateWindowExW(0, "STATIC", "", 0, 0, 0, 0, 0, new IntPtr(-3), IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);
::PK~            if (owner == IntPtr.Zero) return false;
::PK~            for (int i = 0; i < 5 && !opened; i++)
::PK~            {
::PK~                opened = OpenClipboard(owner);
::PK~                if (!opened) System.Threading.Thread.Sleep(15);
::PK~            }
::PK~            if (!opened) { why = "clipboard busy"; return false; }
::PK~            if (!EmptyClipboard()) return false;
::PK~            placed = SetClipboardData(13, mem) != IntPtr.Zero;
::PK~            if (placed) why = "";
::PK~            return placed;
::PK~        }
::PK~        finally
::PK~        {
::PK~            if (opened) CloseClipboard();
::PK~            // The block is the helper's to free until SetClipboardData succeeds; then it is the system's.
::PK~            if (!placed) GlobalFree(mem);
::PK~            if (owner != IntPtr.Zero) DestroyWindow(owner);
::PK~        }
::PK~    }
::PK~    static void DoCopy(bool handedBack, out string copyLog)
::PK~    {
::PK~        string text = ScreenText();
::PK~        string why = "";
::PK~        bool ok;
::PK~        if (!String.IsNullOrEmpty(clipFile))
::PK~        {
::PK~            try { File.WriteAllBytes(clipFile, new UTF8Encoding(false).GetBytes(text)); ok = true; }
::PK~            catch (Exception ex) { ok = false; why = ShortWhy(ex, "cannot write file"); }
::PK~            copyLog = ok ? "file:ok" : "file:fail";
::PK~        }
::PK~        else
::PK~        {
::PK~            ok = WriteSystemClipboard(text, out why);
::PK~            copyLog = ok ? "clip:ok" : "clip:fail";
::PK~        }
::PK~        int room = PrepareHintRow(true);
::PK~        string tail = handedBack ? "   Press any key to continue." : "   Click or press any key to continue.";
::PK~        string mid = handedBack ? "  Press any key." : "  Click or key.";
::PK~        List<string> opts = new List<string>();
::PK~        if (ok)
::PK~        {
::PK~            opts.Add("Copied screen to clipboard." + tail);
::PK~            opts.Add("Copied to clipboard." + mid);
::PK~            opts.Add("Copied. " + (handedBack ? "Press key." : "Click/key."));
::PK~            opts.Add("Copied.");
::PK~        }
::PK~        else
::PK~        {
::PK~            opts.Add("Could not copy (" + why + ")." + tail);
::PK~            opts.Add("Could not copy (" + why + ")." + mid);
::PK~            opts.Add("Copy failed: " + why);
::PK~            opts.Add("Copy failed.");
::PK~        }
::PK~        WaitStatus(opts, room);
::PK~    }
::PK~    static void DoSave(bool handedBack, out string saveLog)
::PK~    {
::PK~        string text = ScreenText();
::PK~        string why = "", savedName = "", dir = saveDir == null ? "" : saveDir.Trim();
::PK~        bool ok = false;
::PK~        if (dir.Length == 0) why = "no save folder";
::PK~        else
::PK~        {
::PK~            try
::PK~            {
::PK~                Directory.CreateDirectory(dir);
::PK~                // Gregorian digits whatever the user's calendar (Thai, Hijri and Persian ones count other years).
::PK~                string stamp = DateTime.Now.ToString("yyyyMMdd_HHmmss", CultureInfo.InvariantCulture);
::PK~                UTF8Encoding utf8Bom = new UTF8Encoding(true);
::PK~                byte[] bom = utf8Bom.GetPreamble(), body = utf8Bom.GetBytes(text);
::PK~                for (int n = 1; n <= 9999 && !ok && why.Length == 0; n++)
::PK~                {
::PK~                    string candidate = "Screen_" + stamp + (n == 1 ? "" : "_" + n) + ".txt";
::PK~                    string fullPath = Path.Combine(dir, candidate);
::PK~                    if (File.Exists(fullPath) || Directory.Exists(fullPath)) continue;
::PK~                    FileStream fs;
::PK~                    try { fs = new FileStream(fullPath, FileMode.CreateNew, FileAccess.Write, FileShare.Read); }
::PK~                    catch (IOException ex)
::PK~                    {
::PK~                        // Only a name taken since the check above is a collision; any other failure ends this save.
::PK~                        if (ex.HResult == unchecked((int)0x80070050) || ex.HResult == unchecked((int)0x800700B7)) continue;
::PK~                        why = ShortWhy(ex, "cannot write file"); break;
::PK~                    }
::PK~                    catch (UnauthorizedAccessException) { why = "access denied"; break; }
::PK~                    try
::PK~                    {
::PK~                        if (fault == "write") throw new IOException("PT_PK_FAULT", unchecked((int)0x80070070));
::PK~                        fs.Write(bom, 0, bom.Length);
::PK~                        if (body.Length > 0) fs.Write(body, 0, body.Length);
::PK~                        fs.Dispose();
::PK~                        savedName = candidate; ok = true;
::PK~                    }
::PK~                    catch (Exception ex)
::PK~                    {
::PK~                        // The file this call created and could not fill goes; it is never taken for a collision.
::PK~                        why = ShortWhy(ex, "cannot write file");
::PK~                        try { fs.Dispose(); } catch { }
::PK~                        try { File.Delete(fullPath); } catch { }
::PK~                    }
::PK~                }
::PK~                if (!ok && why.Length == 0) why = "cannot write file";
::PK~            }
::PK~            catch (Exception ex) { why = ShortWhy(ex, "cannot write folder"); }
::PK~        }
::PK~        saveLog = ok ? "ok" : "fail";
::PK~        int room = PrepareHintRow(true);
::PK~        string tail = handedBack ? "   Press any key to continue." : "   Click or press any key to continue.";
::PK~        string mid = handedBack ? "  Press any key." : "  Click or key.";
::PK~        List<string> opts = new List<string>();
::PK~        if (ok)
::PK~        {
::PK~            string full = Path.Combine(dir, savedName);
::PK~            opts.Add("Saved " + full + "." + tail);
::PK~            int keep1 = room - Cells("Saved ...\\" + savedName + "." + tail);
::PK~            if (keep1 >= 4 && keep1 < Cells(dir)) opts.Add("Saved " + Fit(dir, keep1) + "...\\" + savedName + "." + tail);
::PK~            opts.Add("Saved " + full + "." + mid);
::PK~            int keep2 = room - Cells("Saved ...\\" + savedName + "." + mid);
::PK~            if (keep2 >= 4 && keep2 < Cells(dir)) opts.Add("Saved " + Fit(dir, keep2) + "...\\" + savedName + "." + mid);
::PK~            opts.Add("Saved " + savedName + "." + mid);
::PK~            opts.Add("Saved " + savedName);
::PK~            opts.Add("Saved. " + (handedBack ? "Press key." : "Click/key."));
::PK~            opts.Add("Saved.");
::PK~        }
::PK~        else
::PK~        {
::PK~            opts.Add("Could not save (" + why + ")." + tail);
::PK~            opts.Add("Could not save (" + why + ")." + mid);
::PK~            opts.Add("Save failed: " + why);
::PK~            opts.Add("Save failed.");
::PK~        }
::PK~        WaitStatus(opts, room);
::PK~    }
::PK~    static int NoteAge()
::PK~    {
::PK~        int age = (int)(clock.ElapsedMilliseconds - noteAt);
::PK~        if (age < 0) age = 0;
::PK~        return age;
::PK~    }
::PK~    static void Note(string tag, int age)
::PK~    {
::PK~        if (pressNote.Length > 0) pressNote += ",";
::PK~        pressNote += age.ToString() + tag;
::PK~        // Tests set PT_PK_AGES so a later press can be aimed from this age.
::PK~        if (agesPath == null) return;
::PK~        try { File.AppendAllText(agesPath, age.ToString() + tag + "\r\n"); }
::PK~        catch { }
::PK~    }
::PK~    static void NoteFocus(bool inn)
::PK~    {
::PK~        Note(inn ? "I" : "O", NoteAge());
::PK~    }
::PK~    static void StartHeld(string answer, int age, int x, int y)
::PK~    {
::PK~        heldAnswer = answer;
::PK~        heldRelease = clock.ElapsedMilliseconds;
::PK~        heldUntil = heldRelease + 100;
::PK~        heldAge = age;
::PK~        heldX = x;
::PK~        heldY = y;
::PK~        armed = false;
::PK~    }
::PK~    static bool FinishHeld(out string answer)
::PK~    {
::PK~        answer = null;
::PK~        if (heldAnswer == null || clock.ElapsedMilliseconds < heldUntil) return false;
::PK~        answer = heldAnswer;
::PK~        Note("t", heldAge);
::PK~        // The click acts 100 ms after its release, not sooner. The double-click
::PK~        // window starts when it acts, so a second press of that click stays near.
::PK~        lastRelease = clock.ElapsedMilliseconds;
::PK~        lastX = heldX;
::PK~        lastY = heldY;
::PK~        acted = true;
::PK~        heldAnswer = null;
::PK~        return true;
::PK~    }
::PK~    static void CancelHeld()
::PK~    {
::PK~        if (heldAnswer == null) return;
::PK~        Note("a", NoteAge());
::PK~        NoteQuick(heldX, heldY);
::PK~        heldAnswer = null;
::PK~    }
::PK~    // The cell of a refused click (u), a cancelled one (a), or the classic console's
::PK~    // buttonless activating record. A later press there, inside the double-click time, does not act.
::PK~    static void NoteQuick(int x, int y)
::PK~    {
::PK~        quickAt = clock.ElapsedMilliseconds;
::PK~        quickX = x;
::PK~        quickY = y;
::PK~    }
::PK~    static bool QuickAgain(int x, int y)
::PK~    {
::PK~        int dx = x - quickX, dy = y - quickY;
::PK~        if (dx < 0) dx = -dx;
::PK~        if (dy < 0) dy = -dy;
::PK~        return clock.ElapsedMilliseconds - quickAt <= GetDoubleClickTime() && dx <= 1 && dy <= 1;
::PK~    }
::PK~    static int HoldSlice()
::PK~    {
::PK~        if (heldAnswer == null) return 25;
::PK~        long left = heldUntil - clock.ElapsedMilliseconds;
::PK~        if (left < 1) left = 1;
::PK~        if (left > 25) return 25;
::PK~        return (int)left;
::PK~    }
::PK~    // Classic consoles have a window to compare. Terminal's host window is not the console's,
::PK~    // so a Terminal round keeps winFocused and trusts the focus records.
::PK~    static void RefreshFocus()
::PK~    {
::PK~        StringBuilder host = new StringBuilder(256);
::PK~        GetClassNameW(GetConsoleWindow(), host, 256);
::PK~        if (host.ToString() != "ConsoleWindowClass") return;
::PK~        IntPtr mine = GetConsoleWindow();
::PK~        IntPtr fg = GetForegroundWindow();
::PK~        // No foreground window means the console was not switched away. A hidden
::PK~        // classic console measures fg=0, and a click there must still count.
::PK~        if (fg == IntPtr.Zero) winFocused = true;
::PK~        else winFocused = mine != IntPtr.Zero && fg == mine;
::PK~    }
::PK~    static bool PeekFocusIn()
::PK~    {
::PK~        uint n;
::PK~        if (!GetNumberOfConsoleInputEvents(input, out n) || n == 0) return false;
::PK~        int take = n > 64 ? 64 : (int)n;
::PK~        Record[] buf = new Record[take];
::PK~        uint got;
::PK~        if (!PeekConsoleInputW(input, buf, (uint)take, out got)) return false;
::PK~        for (int i = 0; i < (int)got; i++)
::PK~            if (buf[i].Type == 16 && buf[i].KeyDown != 0) return true;
::PK~        return false;
::PK~    }
::PK~    static bool PeekResize()
::PK~    {
::PK~        uint n;
::PK~        if (!GetNumberOfConsoleInputEvents(input, out n) || n == 0) return false;
::PK~        int take = n > 64 ? 64 : (int)n;
::PK~        Record[] buf = new Record[take];
::PK~        uint got;
::PK~        if (!PeekConsoleInputW(input, buf, (uint)take, out got)) return false;
::PK~        for (int i = 0; i < (int)got; i++)
::PK~            if (buf[i].Type == 4) return true;
::PK~        return false;
::PK~    }
::PK~    // A move can be read after the window has already changed, while the
::PK~    // buffer-size record is still queued behind it. Re-read before lighting.
::PK~    // True when that re-read changed the rows: their count, an answer or a line.
::PK~    static bool SettleRows()
::PK~    {
::PK~        if (!PeekResize()) return false;
::PK~        List<Row> before = rows;
::PK~        ResizeRows();
::PK~        if (before == null || before.Count != rows.Count) return true;
::PK~        for (int i = 0; i < rows.Count; i++)
::PK~            if (before[i].Answer != rows[i].Answer || before[i].Y != rows[i].Y) return true;
::PK~        return false;
::PK~    }
::PK~    // The index of the row with old's answer and line in the rows read now, or -1.
::PK~    static int RowAgain(Row old)
::PK~    {
::PK~        if (old == null || rows == null) return -1;
::PK~        for (int i = 0; i < rows.Count; i++)
::PK~            if (rows[i].Answer == old.Answer && rows[i].Y == old.Y) return i;
::PK~        return -1;
::PK~    }
::PK~    static void DropStale(ref int selected, ref int pressed)
::PK~    {
::PK~        selected = -1;
::PK~        pressed = -1;
::PK~    }
::PK~    // True means read nothing this turn. due is set when the held click acts.
::PK~    // A focus-in or a buffer-size record cancels the click and is then read.
::PK~    static bool HoldTurn(out string due)
::PK~    {
::PK~        due = null;
::PK~        if (heldAnswer == null) return false;
::PK~        if (PeekFocusIn()) { CancelHeld(); return false; }
::PK~        if (PeekResize()) { CancelHeld(); return false; }
::PK~        if (FinishHeld(out due)) return true;
::PK~        WaitForSingleObject(input, (uint)HoldSlice());
::PK~        return true;
::PK~    }
::PK~    // The Enter default (round 7, part 4a; Mari, 2026-12-03, E1(b)): :Pick writes the answer a row of its screen gives
::PK~    // into the session folder's enter file right before it opens the pipe. The pick round reads and removes it when it
::PK~    // starts, so no default outlives its round. 1 to 4 digits or one capital letter; anything else is no default.
::PK~    static string TakeEnter()
::PK~    {
::PK~        enterNote = "none";
::PK~        string path = Path.Combine(directory, "enter"), text = null;
::PK~        try { if (File.Exists(path)) { enterNote = "bad"; text = File.ReadAllText(path, Encoding.ASCII).Trim(); } }
::PK~        catch { text = null; }
::PK~        try { File.Delete(path); } catch { }
::PK~        if (text == null || !EnterToken(text)) return null;
::PK~        enterNote = text;
::PK~        return text;
::PK~    }
::PK~    static bool EnterToken(string text)
::PK~    {
::PK~        if (text.Length == 1 && text[0] >= 'A' && text[0] <= 'Z') return true;
::PK~        if (text.Length < 1 || text.Length > 4) return false;
::PK~        foreach (char c in text) if (c < '0' || c > '9') return false;
::PK~        return true;
::PK~    }
::PK~    static string Round(bool waiting)
::PK~    {
::PK~        // Enter alone answers it only where nothing is typed and no row is lit by the arrows.
::PK~        string enter = waiting ? null : TakeEnter();
::PK~        uint inMode, outMode;
::PK~        Check(GetConsoleMode(input, out inMode)); Check(GetConsoleMode(output, out outMode));
::PK~        int[] count = new int[12];
::PK~        int fin = 0, fout = 0;
::PK~        string answer = null, method = "none", typed = "", copyLog = "none", saveLog = "none";
::PK~        int pressed = -1, selected = -1, pressX = 0, pressY = 0;
::PK~        bool waitPressed = false, handedBack = false, heldC = false, heldF = false;
::PK~        long roundStart = 0;
::PK~        uint queued;
::PK~        Check(GetNumberOfConsoleInputEvents(input, out queued));
::PK~        try
::PK~        {
::PK~            Check(SetConsoleMode(output, outMode | 5));
::PK~            if (waiting)
::PK~            {
::PK~                hot = -1;
::PK~                Check(SetConsoleMode(input, 0x98));
::PK~                WaitHint(false, false);
::PK~                roundStart = clock.ElapsedMilliseconds;
::PK~            }
::PK~            else
::PK~            {
::PK~                FindRows();
::PK~                Check(SetConsoleMode(input, 0x98));
::PK~                roundStart = clock.ElapsedMilliseconds;
::PK~            }
::PK~            RefreshFocus();
::PK~            pressNote = "";
::PK~            heldAnswer = null;
::PK~            armed = false;
::PK~            previousAny = false;
::PK~            noteAt = roundStart;
::PK~            Record[] one = new Record[1];
::PK~            while (answer == null && !Stopping())
::PK~            {
::PK~                PumpFeed();
::PK~                DrainStrangers();
::PK~                string due;
::PK~                if (HoldTurn(out due))
::PK~                {
::PK~                    if (due != null) { answer = due; method = "click"; }
::PK~                    continue;
::PK~                }
::PK~                if (WaitForSingleObject(input, 25) != 0) continue;
::PK~                uint got;
::PK~                Check(ReadConsoleInputW(input, one, 1, out got));
::PK~                if (got == 0) continue;
::PK~                Record r = one[0];
::PK~                bool wasQueued = queued > 0;
::PK~                if (wasQueued) queued--;
::PK~                if (r.Type == 1)
::PK~                {
::PK~                    count[0]++;
::PK~                    char c = (char)r.Ch;
::PK~                    bool isC = c == 'c' || c == 'C' || r.Key == 67, isF = c == 'f' || c == 'F' || r.Key == 70;
::PK~                    // A held key repeats its key-down: C and F act on the first one after a key-up only.
::PK~                    if (r.KeyDown == 0) { if (isC) heldC = false; if (isF) heldF = false; continue; }
::PK~                    if (c == 3 || (r.Key == 67 && (r.KeyState & 12) != 0)) break;
::PK~                    if (waiting)
::PK~                    {
::PK~                        // Typed before the hint appeared: dropped, as pause drops it, so that a key pressed during a
::PK~                        // long action cannot dismiss its result as it appears. The pick round keeps type-ahead.
::PK~                        if (wasQueued) { count[11]++; heldC |= isC; heldF |= isF; continue; }
::PK~                        bool plainKey = (r.KeyState & 15) == 0;
::PK~                        if (plainKey && isC) { if (!heldC) DoCopy(handedBack, out copyLog); heldC = true; }
::PK~                        else if (plainKey && isF) { if (!heldF) DoSave(handedBack, out saveLog); heldF = true; }
::PK~                        else if (!Modifier(r.Key)) { answer = "key"; method = "key"; }
::PK~                        continue;
::PK~                    }
::PK~                    for (int repeat = 0; repeat < Math.Max(1, (int)r.Repeat) && answer == null; repeat++)
::PK~                    {
::PK~                        if (r.Key == 13 || c == '\r')
::PK~                        {
::PK~                            if (typed.Length > 0) { answer = typed; method = "typed"; }
::PK~                            else if (selected >= 0 && selected < rows.Count) { answer = rows[selected].Answer; method = "arrows"; }
::PK~                            else if (enter != null) { answer = enter; method = "default"; }
::PK~                        }
::PK~                        else if (r.Key == 8 || c == '\b')
::PK~                        {
::PK~                            if (typed.Length > 0) { typed = typed.Substring(0, typed.Length - 1); Write("\b \b"); }
::PK~                        }
::PK~                        else if (r.Key == 27 || c == 27)
::PK~                        {
::PK~                            if (typed.Length > 0) { Write(new string('\b', typed.Length) + new string(' ', typed.Length) +
::PK~                                new string('\b', typed.Length)); typed = ""; }
::PK~                            else foreach (Row row in rows) if (row.Answer == "0" && (row.Label == "Back" || row.Label == "Cancel")) { answer = "0"; method = "Esc"; }
::PK~                        }
::PK~                        else if ((r.Key == 38 || r.Key == 40) && rows.Count > 0)
::PK~                        {
::PK~                            if (SettleRows()) DropStale(ref selected, ref pressed);
::PK~                            if (rows.Count == 0) continue;
::PK~                            if (selected < 0) selected = r.Key == 40 ? 0 : rows.Count - 1;
::PK~                            else { selected += r.Key == 40 ? 1 : -1; if (selected < 0) selected = rows.Count - 1;
::PK~                                if (selected >= rows.Count) selected = 0; }
::PK~                            int wasW = rowsWinW;
::PK~                            Row wasPressed = pressed >= 0 && pressed < rows.Count ? rows[pressed] : null;
::PK~                            Highlight(selected);
::PK~                            // Highlight re-reads the rows when the width changed: Enter answers the row it lit,
::PK~                            // and a held press stays on its row or is dropped.
::PK~                            selected = hot;
::PK~                            if (rowsWinW != wasW) pressed = RowAgain(wasPressed);
::PK~                        }
::PK~                        else if (((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')) && typed.Length < 16)
::PK~                        { typed += c; Write(c.ToString()); }
::PK~                    }
::PK~                }
::PK~                else if (r.Type == 2)
::PK~                {
::PK~                    count[1]++;
::PK~                    if (waiting && handedBack) { previousLeft = (r.Buttons & 1) != 0; previousAny = (r.Buttons & 0xFFFF) != 0; continue; }
::PK~                    bool left = (r.Buttons & 1) != 0;
::PK~                    bool press = left && !previousLeft;
::PK~                    bool release = !left && previousLeft;
::PK~                    // Classic delivers the activating click as a focus-in, then one
::PK~                    // buttonless record on that cell. A right or middle release is
::PK~                    // the same shape once a button has been down, so only the first.
::PK~                    bool orphan = r.Buttons == 0 && r.Flags == 0 && !previousAny;
::PK~                    previousAny = (r.Buttons & 0xFFFF) != 0;
::PK~                    Pointer(r, press, release);
::PK~                    previousLeft = left;
::PK~                    if (press) count[6]++;
::PK~                    if (release) count[7]++;
::PK~                    if (r.Flags == 1) count[5]++;
::PK~                    if ((r.Flags & 2) != 0) count[8]++;
::PK~                    if ((r.Flags & 12) != 0) count[9]++;
::PK~                    if (wasQueued)
::PK~                    {
::PK~                        count[10]++;
::PK~                        if (press) Note("q", NoteAge());
::PK~                        pressed = -1; waitPressed = false; armed = false;
::PK~                        continue;
::PK~                    }
::PK~                    if (waiting)
::PK~                    {
::PK~                        if ((r.Flags & 12) != 0)
::PK~                        {
::PK~                            handedBack = true; waitPressed = false; previousLeft = false; armed = false;
::PK~                            CancelHeld();
::PK~                            uint mode = ((inMode | 0x80) & ~0x57u) | (initialInput & 0x40);
::PK~                            Check(SetConsoleMode(input, mode));
::PK~                            WaitHint(true, true);
::PK~                            continue;
::PK~                        }
::PK~                        if (press || release || orphan) Check(GetConsoleScreenBufferInfo(output, out screen));
::PK~                        int wx = r.X - screen.Win.L, wy = r.Y - screen.Win.T;
::PK~                        bool inside = r.X >= screen.Win.L && r.X <= screen.Win.R && r.Y >= screen.Win.T && r.Y <= screen.Win.B;
::PK~                        if (orphan) NoteQuick(wx, wy);
::PK~                        if (press)
::PK~                        {
::PK~                            bool near = clock.ElapsedMilliseconds - lastRelease <= NearTime() &&
::PK~                                Math.Abs(wx - lastX) <= 1 && Math.Abs(wy - lastY) <= 1;
::PK~                            bool early = clock.ElapsedMilliseconds - roundStart < 300;
::PK~                            bool flagged = (r.Flags & 2) != 0;
::PK~                            bool quick = QuickAgain(wx, wy);
::PK~                            bool take = winFocused && inside && r.Flags == 0 && r.Buttons == 1 && !near && !early && !quick;
::PK~                            if (take) { armed = true; armedAge = NoteAge(); waitPressed = true; pressX = r.X; pressY = r.Y; armX = wx; armY = wy; }
::PK~                            else
::PK~                            {
::PK~                                armed = false; waitPressed = false;
::PK~                                if (!winFocused) NoteQuick(wx, wy);
::PK~                                string tag = "x";
::PK~                                if (!winFocused) tag = "u";
::PK~                                else if (early) tag = "e";
::PK~                                else if (quick) tag = "f";
::PK~                                else if (near) tag = "n";
::PK~                                else if (flagged) tag = "f";
::PK~                                Note(tag, NoteAge());
::PK~                            }
::PK~                        }
::PK~                        if (release)
::PK~                        {
::PK~                            if (inside && r.Flags == 0 && r.Buttons == 0 && waitPressed &&
::PK~                                Math.Abs(r.X - pressX) <= 1 && Math.Abs(r.Y - pressY) <= 1)
::PK~                                StartHeld("click", armedAge, wx, wy);
::PK~                            else if (armed) Note("x", armedAge);
::PK~                            waitPressed = false; armed = false;
::PK~                        }
::PK~                        if ((r.Buttons & ~1u) != 0 || (r.Flags & 12) != 0 || (r.Flags & 3) == 2) waitPressed = false;
::PK~                        continue;
::PK~                    }
::PK~                    if (SettleRows()) DropStale(ref selected, ref pressed);
::PK~                    if (press || release || orphan) ReadScreen();
::PK~                    int item = Hit(r);
::PK~                    if (orphan) NoteQuick(r.X - screen.Win.L, r.Y - screen.Win.T);
::PK~                    if (r.Flags == 1 && item != hot)
::PK~                    {
::PK~                        int wasW = rowsWinW;
::PK~                        Row wasPressed = pressed >= 0 && pressed < rows.Count ? rows[pressed] : null;
::PK~                        Highlight(item); selected = -1;
::PK~                        // A width re-read keeps a held press on its row (same answer and line), or drops it.
::PK~                        if (rowsWinW != wasW) pressed = RowAgain(wasPressed);
::PK~                    }
::PK~                    if (press)
::PK~                    {
::PK~                        int wx = r.X - screen.Win.L, wy = r.Y - screen.Win.T;
::PK~                        bool near = clock.ElapsedMilliseconds - lastRelease <= NearTime() &&
::PK~                            Math.Abs(wx - lastX) <= 1 && Math.Abs(wy - lastY) <= 1;
::PK~                        bool flagged = (r.Flags & 2) != 0;
::PK~                        bool quick = QuickAgain(wx, wy);
::PK~                        bool take = winFocused && r.Flags == 0 && r.Buttons == 1 && !near && !quick && item >= 0;
::PK~                        if (take) { armed = true; armedAge = NoteAge(); pressed = item; armX = wx; armY = wy; }
::PK~                        else
::PK~                        {
::PK~                            armed = false; pressed = -1;
::PK~                            if (!winFocused) NoteQuick(wx, wy);
::PK~                            string tag = "x";
::PK~                            if (!winFocused) tag = "u";
::PK~                            else if (quick) tag = "f";
::PK~                            else if (near) tag = "n";
::PK~                            else if (flagged) tag = "f";
::PK~                            Note(tag, NoteAge());
::PK~                        }
::PK~                    }
::PK~                    if (release)
::PK~                    {
::PK~                        if (r.Flags == 0 && r.Buttons == 0 && pressed >= 0 && pressed == item)
::PK~                            StartHeld(rows[item].Answer, armedAge, r.X - screen.Win.L, r.Y - screen.Win.T);
::PK~                        else if (armed) Note("x", armedAge);
::PK~                        pressed = -1; armed = false;
::PK~                    }
::PK~                    // Terminal can flag a held move as double-click too; only a non-move cancels.
::PK~                    if ((r.Buttons & ~1u) != 0 || (r.Flags & 12) != 0 || (r.Flags & 3) == 2) pressed = -1;
::PK~                }
::PK~                else if (r.Type == 4)
::PK~                {
::PK~                    count[2]++;
::PK~                    if (waiting) FindHint();
::PK~                    else ResizeRows();
::PK~                    selected = -1; pressed = -1; waitPressed = false;
::PK~                    CancelHeld();
::PK~                }
::PK~                else if (r.Type == 16)
::PK~                {
::PK~                    count[3]++;
::PK~                    bool set = r.KeyDown != 0;
::PK~                    if (set) fin++; else fout++;
::PK~                    NoteFocus(set);
::PK~                    if (set)
::PK~                    {
::PK~                        string focusDue;
::PK~                        if (FinishHeld(out focusDue)) { answer = focusDue; method = "click"; }
::PK~                        else CancelHeld();
::PK~                        if (armed) { Note("a", armedAge); NoteQuick(armX, armY); armed = false; }
::PK~                        pressed = -1;
::PK~                        waitPressed = false;
::PK~                    }
::PK~                    winFocused = set;
::PK~                }
::PK~                else count[4]++;
::PK~            }
::PK~            // The answer is chosen: a failed re-read here must not lose it. The wait round lights no row.
::PK~            if (!waiting) { try { SettleRows(); } catch (IOException) { } }
::PK~            Highlight(-1);
::PK~            if (answer != null)
::PK~            {
::PK~                if (!waiting && method != "typed")
::PK~                {
::PK~                    Write(new string('\b', typed.Length) + new string(' ', typed.Length) + new string('\b', typed.Length));
::PK~                    Write(answer);
::PK~                }
::PK~                Write("\r\n");
::PK~            }
::PK~            return answer;
::PK~        }
::PK~        finally
::PK~        {
::PK~            try { Highlight(-1); }
::PK~            finally
::PK~            {
::PK~                SetConsoleMode(output, outMode);
::PK~                SetConsoleMode(input, (inMode | 0x80) & ~0x50u);
::PK~                Log(inMode, outMode, count, method, waiting, handedBack, copyLog, saveLog, fin, fout);
::PK~            }
::PK~        }
::PK~    }
::PK~    // One token at the start of the line: 3 or 4 spaces, then 1-4 digits or one capital, then ".  ".
::PK~    // The rest of the line is the label. A second token is not its own target.
::PK~    static bool ReadToken(string text, int start, out string answer, out int used)
::PK~    {
::PK~        answer = ""; used = 0;
::PK~        int i = start, digits = 0;
::PK~        while (i < text.Length && digits < 4 && text[i] >= '0' && text[i] <= '9') { digits++; i++; }
::PK~        if (digits == 0)
::PK~        {
::PK~            if (i >= text.Length || text[i] < 'A' || text[i] > 'Z') return false;
::PK~            i++;
::PK~        }
::PK~        if (i + 2 >= text.Length || text[i] != '.' || text[i + 1] != ' ' || text[i + 2] != ' ') return false;
::PK~        if (i + 3 >= text.Length || text[i + 3] == ' ') return false;
::PK~        answer = text.Substring(start, i - start);
::PK~        used = i + 3 - start;
::PK~        return true;
::PK~    }
::PK~    static List<int> TokenAt(string text)
::PK~    {
::PK~        List<int> at = new List<int>();
::PK~        int lead = 0;
::PK~        while (lead < text.Length && text[lead] == ' ') lead++;
::PK~        string answer; int used;
::PK~        if (lead >= 3 && lead <= 4 && ReadToken(text, lead, out answer, out used)) at.Add(lead);
::PK~        return at;
::PK~    }
::PK~    static int GapBefore(string text, int token)
::PK~    {
::PK~        int g = token;
::PK~        while (g > 0 && text[g - 1] == ' ') g--;
::PK~        return g;
::PK~    }
::PK~    static void ReadScreen()
::PK~    {
::PK~        Check(GetConsoleScreenBufferInfo(output, out screen));
::PK~    }
::PK~    static void SyncTypeCursor()
::PK~    {
::PK~        EnsureRoom();
::PK~        ReadScreen();
::PK~        if (typeX < screen.Win.L || typeX > screen.Win.R) return;
::PK~        if (typeY < screen.Win.T || typeY > screen.Win.B) return;
::PK~        Check(SetConsoleCursorPosition(output, At(typeX, typeY)));
::PK~    }
::PK~    // Scroll until the type cursor is inside the buffer. A prompt on the last row
::PK~    // uses OpenRowBelow; any other row scrolls from the bottom.
::PK~    static void EnsureRoom()
::PK~    {
::PK~        int guard = 0;
::PK~        ReadScreen();
::PK~        while (typeY > screen.Win.B && guard < 6)
::PK~        {
::PK~            int before = promptY;
::PK~            if (promptY >= screen.Win.B) OpenRowBelow();
::PK~            else
::PK~            {
::PK~                Check(SetConsoleCursorPosition(output, At(screen.Win.L, screen.Win.B)));
::PK~                Write("\r\n");
::PK~                promptY--;
::PK~                typeY--;
::PK~                for (int i = 0; i < typedY.Count; i++) typedY[i]--;
::PK~            }
::PK~            if (promptY == before && typeY > screen.Win.B) break;
::PK~            guard++;
::PK~            ReadScreen();
::PK~        }
::PK~    }
::PK~    static bool Seen(int x, int y)
::PK~    {
::PK~        ReadScreen();
::PK~        return x >= screen.Win.L && x <= screen.Win.R && y >= screen.Win.T && y <= screen.Win.B;
::PK~    }
::PK~    static void PlaceIf(int x, int y)
::PK~    {
::PK~        if (!Seen(x, y)) return;
::PK~        Check(SetConsoleCursorPosition(output, At(x, y)));
::PK~    }
::PK~    // Character k of the answer sits at promptX + k, wrapping at the window's right edge.
::PK~    // The cursor is not used: after a glyph in the last cell, conhost leaves it there.
::PK~    static void CellAt(int k, out int x, out int y)
::PK~    {
::PK~        ReadScreen();
::PK~        x = promptX;
::PK~        y = promptY;
::PK~        for (int i = 0; i < k; i++)
::PK~        {
::PK~            x++;
::PK~            if (x > screen.Win.R) { x = screen.Win.L; y++; }
::PK~        }
::PK~    }
::PK~    static void TakeBtn(int x, int y, string mark, string answer)
::PK~    {
::PK~        ushort[] attrs = new ushort[mark.Length];
::PK~        uint got;
::PK~        Check(ReadConsoleOutputAttribute(output, attrs, (uint)mark.Length, At(x, y), out got));
::PK~        AskBtn b = new AskBtn();
::PK~        b.X = x; b.Y = y; b.Answer = answer; b.Text = mark;
::PK~        b.Normal = NormalText(mark, attrs); b.Hot = Esc + "[0;97;45m" + mark;
::PK~        askBtns.Add(b);
::PK~    }
::PK~    // x and x+9 are the cells just written. A wide glyph earlier on the row does not move them.
::PK~    // If the write scrolled, those cells are no longer the buttons, so register nothing.
::PK~    static void RegisterButtons(int x, int y, int topBefore)
::PK~    {
::PK~        ReadScreen();
::PK~        if (screen.Win.T != topBefore) return;
::PK~        if (y < screen.Win.T || y > screen.Win.B) return;
::PK~        TakeBtn(x, y, "[ Yes ]", "Y");
::PK~        TakeBtn(x + 9, y, "[ No ]", "N");
::PK~    }
::PK~    static void DrawAsk(int index, bool hot)
::PK~    {
::PK~        if (askBtns == null || index < 0 || index >= askBtns.Count) return;
::PK~        ReadScreen();
::PK~        AskBtn b = askBtns[index];
::PK~        int col = b.X - screen.Win.L + 1;
::PK~        int row = b.Y - screen.Win.T + 1;
::PK~        if (row < 1 || col < 1) return;
::PK~        string body = hot ? b.Hot : b.Normal;
::PK~        Write(Esc + "7" + Esc + "[" + row + ";" + col + "H" + body + Esc + "[0m" + Esc + "8");
::PK~    }
::PK~    static void AskHighlight(int index)
::PK~    {
::PK~        if (index == askHot) return;
::PK~        if (askHot >= 0) DrawAsk(askHot, false);
::PK~        askHot = index;
::PK~        if (askHot >= 0) DrawAsk(askHot, true);
::PK~    }
::PK~    static int HitAsk(Record r)
::PK~    {
::PK~        if (askBtns == null) return -1;
::PK~        for (int i = 0; i < askBtns.Count; i++)
::PK~        {
::PK~            AskBtn b = askBtns[i];
::PK~            if (r.Y == b.Y && r.X >= b.X && r.X < b.X + b.Text.Length) return i;
::PK~        }
::PK~        return -1;
::PK~    }
::PK~    static bool OnButton(int x, int y)
::PK~    {
::PK~        if (askBtns == null) return false;
::PK~        foreach (AskBtn b in askBtns)
::PK~            if (y == b.Y && x >= b.X && x < b.X + b.Text.Length) return true;
::PK~        return false;
::PK~    }
::PK~    static void OpenRowBelow()
::PK~    {
::PK~        if (!Seen(promptX, promptY)) return;
::PK~        int oldY = promptY;
::PK~        Check(SetConsoleCursorPosition(output, At(promptX, promptY)));
::PK~        Write("\r\n");
::PK~        Write(Esc + "[1A");
::PK~        Write(Esc + "[" + (promptX + 1) + "G");
::PK~        ReadScreen();
::PK~        int delta = screen.Cursor.Y - oldY;
::PK~        promptX = screen.Cursor.X;
::PK~        promptY = screen.Cursor.Y;
::PK~        typeY += delta;
::PK~        for (int i = 0; i < typedY.Count; i++) typedY[i] = typedY[i] + delta;
::PK~        if (typedN == 0) { typeX = promptX; typeY = promptY; }
::PK~    }
::PK~    // Mari, 2026-12-02: no cell of [ Yes ] (x to x+6 on row y) within one cell, in each direction, of the
::PK~    // window cell where the last click acted, in any round. Compared with the window origin of this moment.
::PK~    static bool YesClear(int x, int y)
::PK~    {
::PK~        int cx = screen.Win.L + lastX, cy = screen.Win.T + lastY;
::PK~        bool near = acted && y >= cy - 1 && y <= cy + 1 && x <= cx + 1 && x + 6 >= cx - 1;
::PK~        return !near;
::PK~    }
::PK~    // The row below: Win.L + 4, else the first x right of the last click, else the last x left of it,
::PK~    // each only where the pair fits on the row and [ Yes ] keeps its distance. None: no buttons.
::PK~    // Every x here is Win.L + 3 or more: a typed answer that wraps takes at most Win.L to Win.L + 2 below.
::PK~    static string PlaceBelow(int y, out int x)
::PK~    {
::PK~        x = screen.Win.L + 4;
::PK~        if (YesClear(x, y)) return "below";
::PK~        int cx = screen.Win.L + lastX;
::PK~        x = cx + 2;
::PK~        if (x >= screen.Win.L + 3 && x + 14 <= screen.Win.R && YesClear(x, y)) return "right";
::PK~        x = cx - 8;
::PK~        if (x >= screen.Win.L + 3 && x + 14 <= screen.Win.R && YesClear(x, y)) return "left";
::PK~        return "near";
::PK~    }
::PK~    static void DrawButtons()
::PK~    {
::PK~        askBtns = new List<AskBtn>();
::PK~        askHot = -1;
::PK~        ReadScreen();
::PK~        int width = screen.Win.R - screen.Win.L + 1;
::PK~        bool same = promptX + 20 <= screen.Win.R;
::PK~        bool below = width >= 21;
::PK~        if (!same && !below && promptY >= screen.Win.B && promptX + 3 > screen.Win.R) OpenRowBelow();
::PK~        btnPlace = "none";
::PK~        int x = 0, y = 0;
::PK~        if (same && YesClear(promptX + 4, promptY)) { x = promptX + 4; y = promptY; btnPlace = "prompt"; }
::PK~        else if (below)
::PK~        {
::PK~            if (promptY >= screen.Win.B) OpenRowBelow();
::PK~            // OpenRowBelow may scroll: read the window again before the distance is measured.
::PK~            ReadScreen();
::PK~            y = promptY + 1;
::PK~            btnPlace = PlaceBelow(y, out x);
::PK~        }
::PK~        bool drawn = btnPlace != "none" && btnPlace != "near";
::PK~        if (drawn && (y < screen.Win.T || y > screen.Win.B)) btnPlace = "none";
::PK~        else if (drawn)
::PK~        {
::PK~            ReadScreen();
::PK~            int topBefore = screen.Win.T;
::PK~            Check(SetConsoleCursorPosition(output, At(x, y)));
::PK~            Write("[ Yes ]  [ No ]");
::PK~            RegisterButtons(x, y, topBefore);
::PK~        }
::PK~        buttonsAt = clock.ElapsedMilliseconds;
::PK~        noteAt = buttonsAt;
::PK~        SyncTypeCursor();
::PK~    }
::PK~    static void EraseAskChrome()
::PK~    {
::PK~        if (askBtns != null)
::PK~        {
::PK~            foreach (AskBtn b in askBtns)
::PK~            {
::PK~                if (!Seen(b.X, b.Y)) continue;
::PK~                Check(SetConsoleCursorPosition(output, At(b.X, b.Y)));
::PK~                Write(new string(' ', b.Text.Length));
::PK~            }
::PK~        }
::PK~        if (wheelN > 0 && Seen(wheelX, wheelY))
::PK~        {
::PK~            Check(SetConsoleCursorPosition(output, At(wheelX, wheelY)));
::PK~            Write(Esc + "[0m" + new string(' ', wheelN));
::PK~        }
::PK~        askBtns = new List<AskBtn>();
::PK~        wheelN = 0;
::PK~        askHot = -1;
::PK~        SyncTypeCursor();
::PK~    }
::PK~    static void DrawWheelLine()
::PK~    {
::PK~        ReadScreen();
::PK~        if (promptY >= screen.Win.B) OpenRowBelow();
::PK~        ReadScreen();
::PK~        if (promptY >= screen.Win.B) { SyncTypeCursor(); return; }
::PK~        int x = screen.Win.L + 4;
::PK~        int room = screen.Win.R - x;
::PK~        string longLine = "The mouse scrolls and selects. Type Y or N.";
::PK~        string midLine = "Mouse scrolls and selects. Type Y or N.";
::PK~        string shortLine = "Type Y or N.";
::PK~        string chosen = "";
::PK~        if (longLine.Length <= room) chosen = longLine;
::PK~        else if (midLine.Length <= room) chosen = midLine;
::PK~        else if (shortLine.Length <= room) chosen = shortLine;
::PK~        if (chosen.Length == 0) { SyncTypeCursor(); return; }
::PK~        Check(SetConsoleCursorPosition(output, At(x, promptY + 1)));
::PK~        Write(Esc + "[0;90m" + chosen + Esc + "[0m");
::PK~        wheelX = x; wheelY = promptY + 1; wheelN = chosen.Length;
::PK~        SyncTypeCursor();
::PK~    }
::PK~    static void HandBackAsk(uint inMode)
::PK~    {
::PK~        askHanded = true;
::PK~        askPressed = -1;
::PK~        AskHighlight(-1);
::PK~        EraseAskChrome();
::PK~        uint mode = ((inMode | 0x80) & ~0x57u) | (initialInput & 0x40);
::PK~        Check(SetConsoleMode(input, mode));
::PK~        DrawWheelLine();
::PK~    }
::PK~    static void ClearTypedCells()
::PK~    {
::PK~        for (int i = typedX.Count - 1; i >= 0; i--)
::PK~        {
::PK~            if (!Seen(typedX[i], typedY[i])) continue;
::PK~            Check(SetConsoleCursorPosition(output, At(typedX[i], typedY[i])));
::PK~            Write(" ");
::PK~        }
::PK~        typedX.Clear();
::PK~        typedY.Clear();
::PK~        typedN = 0;
::PK~        typedBuf = "";
::PK~        pendingWrap = false;
::PK~        typeX = promptX;
::PK~        typeY = promptY;
::PK~        SyncTypeCursor();
::PK~    }
::PK~    static bool TypeOne(char c)
::PK~    {
::PK~        int x, y;
::PK~        CellAt(typedN, out x, out y);
::PK~        typeY = y;
::PK~        if (y > screen.Win.B) { EnsureRoom(); CellAt(typedN, out x, out y); }
::PK~        if (OnButton(x, y)) return false;
::PK~        if (!Seen(x, y)) return false;
::PK~        Check(SetConsoleCursorPosition(output, At(x, y)));
::PK~        typedX.Add(x);
::PK~        typedY.Add(y);
::PK~        Write(c.ToString());
::PK~        ReadScreen();
::PK~        pendingWrap = screen.Cursor.X == x && screen.Cursor.Y == y;
::PK~        CellAt(typedN + 1, out typeX, out typeY);
::PK~        return true;
::PK~    }
::PK~    static void RebuildTyped()
::PK~    {
::PK~        typedX.Clear();
::PK~        typedY.Clear();
::PK~        for (int n = 0; n < typedN; n++)
::PK~        {
::PK~            int x, y;
::PK~            CellAt(n, out x, out y);
::PK~            typedX.Add(x);
::PK~            typedY.Add(y);
::PK~        }
::PK~        CellAt(typedN, out typeX, out typeY);
::PK~    }
::PK~    static void RememberPress(bool queued, bool early, bool near, bool flagged, bool quick, bool taken)
::PK~    {
::PK~        int age = (int)(clock.ElapsedMilliseconds - buttonsAt);
::PK~        if (age < 0) age = 0;
::PK~        string tag = "t";
::PK~        if (queued) tag = "q";
::PK~        else if (!winFocused) tag = "u";
::PK~        else if (early) tag = "e";
::PK~        else if (quick) tag = "f";
::PK~        else if (near) tag = "n";
::PK~        else if (flagged) tag = "f";
::PK~        else if (!taken) tag = "x";
::PK~        Note(tag, age);
::PK~    }
::PK~    static bool ReadCell(int x, int y, out char ch, out bool trail)
::PK~    {
::PK~        Cell[] one = new Cell[1];
::PK~        Coord size = At(1, 1), zero = At(0, 0);
::PK~        Rect region;
::PK~        region.L = (short)x;
::PK~        region.T = (short)y;
::PK~        region.R = (short)x;
::PK~        region.B = (short)y;
::PK~        ch = ' ';
::PK~        trail = false;
::PK~        if (!ReadConsoleOutputW(output, one, size, zero, ref region)) return false;
::PK~        trail = (one[0].Attr & 0x0200) != 0;
::PK~        char c = one[0].Ch;
::PK~        ch = c == '\0' ? ' ' : c;
::PK~        return true;
::PK~    }
::PK~    // One typed cell back. A trailing half (0x0200) is not its own cell.
::PK~    // Past column 0, the previous cell is the last non-blank of the row above.
::PK~    static bool StepBack(ref int x, ref int y)
::PK~    {
::PK~        ReadScreen();
::PK~        if (x > screen.Win.L)
::PK~        {
::PK~            x--;
::PK~            char ch;
::PK~            bool trail;
::PK~            if (!ReadCell(x, y, out ch, out trail)) return false;
::PK~            if (!trail) return true;
::PK~            if (x <= screen.Win.L) return false;
::PK~            x--;
::PK~            return true;
::PK~        }
::PK~        y--;
::PK~        if (y < screen.Win.T) return false;
::PK~        int width = screen.Win.R - screen.Win.L + 1;
::PK~        if (width < 1) return false;
::PK~        Cell[] row = new Cell[width];
::PK~        Coord size = At(width, 1), zero = At(0, 0);
::PK~        Rect region;
::PK~        region.L = screen.Win.L;
::PK~        region.T = (short)y;
::PK~        region.R = screen.Win.R;
::PK~        region.B = (short)y;
::PK~        if (!ReadConsoleOutputW(output, row, size, zero, ref region)) return false;
::PK~        int last = -1;
::PK~        for (int i = width - 1; i >= 0; i--)
::PK~        {
::PK~            if ((row[i].Attr & 0x0200) != 0) continue;
::PK~            char c = row[i].Ch;
::PK~            if (c != '\0' && c != ' ') { last = i; break; }
::PK~        }
::PK~        if (last < 0) return false;
::PK~        x = screen.Win.L + last;
::PK~        return true;
::PK~    }
::PK~    static bool AfterCursor(int x, int y, int cx, int cy)
::PK~    {
::PK~        return y > cy || (y == cy && x > cx);
::PK~    }
::PK~    // Walk back typedN cells from the cursor. The match must be those cells,
::PK~    // and it must not end after the cursor. A pending wrap starts on the cursor.
::PK~    static bool LocateTyped(int cx, int cy, out int px, out int py)
::PK~    {
::PK~        px = promptX;
::PK~        py = promptY;
::PK~        ReadScreen();
::PK~        if (typedN < 1 || typedBuf.Length < typedN) return false;
::PK~        int x = cx, y = cy;
::PK~        if (!pendingWrap && !StepBack(ref x, ref y)) return false;
::PK~        char ch;
::PK~        bool trail;
::PK~        if (!ReadCell(x, y, out ch, out trail) || trail) return false;
::PK~        if (AfterCursor(x, y, cx, cy)) return false;
::PK~        if (!pendingWrap && x == cx && y == cy) return false;
::PK~        char[] got = new char[typedN];
::PK~        got[typedN - 1] = ch;
::PK~        for (int i = typedN - 2; i >= 0; i--)
::PK~        {
::PK~            if (!StepBack(ref x, ref y)) return false;
::PK~            if (!ReadCell(x, y, out ch, out trail) || trail) return false;
::PK~            got[i] = ch;
::PK~        }
::PK~        for (int i = 0; i < typedN; i++)
::PK~            if (got[i] != typedBuf[i]) return false;
::PK~        px = x;
::PK~        py = y;
::PK~        return true;
::PK~    }
::PK~    static void ForgetTyped()
::PK~    {
::PK~        typedX.Clear();
::PK~        typedY.Clear();
::PK~        typedN = 0;
::PK~        typedBuf = "";
::PK~        pendingWrap = false;
::PK~    }
::PK~    static void ResizeAsk()
::PK~    {
::PK~        askRedo = false;
::PK~        askPressed = -1;
::PK~        askHot = -1;
::PK~        ReadScreen();
::PK~        int px = 0, py = 0;
::PK~        bool found = typedN > 0 && LocateTyped(screen.Cursor.X, screen.Cursor.Y, out px, out py);
::PK~        if (!found)
::PK~        {
::PK~            // A miss ends the round: the caller answers -redo and :Ask prints the
::PK~            // question again. Nothing typed still takes the prompt from the cursor.
::PK~            bool missed = typedN > 0;
::PK~            ForgetTyped();
::PK~            Write(Esc + "[0J");
::PK~            askBtns = new List<AskBtn>();
::PK~            wheelN = 0;
::PK~            ReadScreen();
::PK~            promptX = screen.Cursor.X;
::PK~            promptY = screen.Cursor.Y;
::PK~            typeX = promptX;
::PK~            typeY = promptY;
::PK~            if (missed) { askRedo = true; return; }
::PK~        }
::PK~        else
::PK~        {
::PK~            promptX = px;
::PK~            promptY = py;
::PK~            int ex, ey;
::PK~            CellAt(typedN, out ex, out ey);
::PK~            typeX = ex;
::PK~            typeY = ey;
::PK~            EnsureRoom();
::PK~            CellAt(typedN, out ex, out ey);
::PK~            PlaceIf(ex, ey);
::PK~            Write(Esc + "[0J");
::PK~            askBtns = new List<AskBtn>();
::PK~            wheelN = 0;
::PK~            RebuildTyped();
::PK~            for (int n = 0; n < typedN && n < typedBuf.Length; n++)
::PK~            {
::PK~                PlaceIf(typedX[n], typedY[n]);
::PK~                Write(typedBuf[n].ToString());
::PK~            }
::PK~            pendingWrap = false;
::PK~            CellAt(typedN, out typeX, out typeY);
::PK~        }
::PK~        if (askHanded) DrawWheelLine();
::PK~        else DrawButtons();
::PK~    }
::PK~    static void ShowAskAnswer(string pipe, string method)
::PK~    {
::PK~        if (method == "redo") { EraseAskChrome(); return; }
::PK~        if (method == "click" || method == "esc")
::PK~        {
::PK~            ClearTypedCells();
::PK~            PlaceIf(promptX, promptY);
::PK~            Write(pipe);
::PK~            CellAt(1, out typeX, out typeY);
::PK~            EnsureRoom();
::PK~        }
::PK~        else if (method == "empty")
::PK~        {
::PK~            typeX = promptX;
::PK~            typeY = promptY;
::PK~        }
::PK~        EraseAskChrome();
::PK~        Write("\r\n");
::PK~    }
::PK~    static void WipeAsk()
::PK~    {
::PK~        ClearTypedCells();
::PK~        EraseAskChrome();
::PK~    }
::PK~    static void LogAsk(uint inMode, uint outMode, int[] count, string method, bool handed, int fin, int fout)
::PK~    {
::PK~        if (String.IsNullOrEmpty(logPath)) return;
::PK~        try
::PK~        {
::PK~            StringBuilder host = new StringBuilder(256);
::PK~            GetClassNameW(GetConsoleWindow(), host, 256);
::PK~            string text = "host=" + host + " in=0x" + inMode.ToString("x");
::PK~            text += " out=0x" + outMode.ToString("x");
::PK~            text += " initial=0x" + initialInput.ToString("x") + " round=ask";
::PK~            string[] kinds = { "key", "mouse", "resize", "focus", "other", "move", "press", "release",
::PK~                "double", "wheel", "queuedMouse", "queuedKey" };
::PK~            for (int i = 0; i < kinds.Length; i++) text += " " + kinds[i] + "=" + count[i];
::PK~            text += handed ? " handback=1" : " handback=0";
::PK~            text += " fin=" + fin + " fout=" + fout + " buttons=" + btnPlace + " presses=" + pressNote + " answer=" + method;
::PK~            File.AppendAllText(logPath, text + "\r\n", Encoding.ASCII);
::PK~        }
::PK~        catch { }
::PK~    }
::PK~    // The near window is the double-click time. Tests may lengthen it, never shorten it, with PT_PK_NEAR (ms).
::PK~    static uint NearTime()
::PK~    {
::PK~        uint d = GetDoubleClickTime();
::PK~        return nearFloor > d ? nearFloor : d;
::PK~    }
::PK~    static bool NearAsk(Record r)
::PK~    {
::PK~        int dx = r.X - screen.Win.L - lastX;
::PK~        int dy = r.Y - screen.Win.T - lastY;
::PK~        if (dx < 0) dx = -dx;
::PK~        if (dy < 0) dy = -dy;
::PK~        return clock.ElapsedMilliseconds - lastRelease <= NearTime() && dx <= 1 && dy <= 1;
::PK~    }
::PK~    // Question round. Not a mode of Round: it never runs the pick round's key loop.
::PK~    // set /p keeps keys typed before it starts (measured 2026-11-18), so queued keys are kept.
::PK~    // A queued click is dropped. Enter with nothing typed answers -nil.
::PK~    // A missed walk answers -redo, and the caller prints the question again.
::PK~    static string RoundAsk()
::PK~    {
::PK~        uint inMode, outMode;
::PK~        Check(GetConsoleMode(input, out inMode));
::PK~        Check(GetConsoleMode(output, out outMode));
::PK~        int[] count = new int[12];
::PK~        string pipe = null, method = "none", typed = "";
::PK~        typedX.Clear(); typedY.Clear(); typedN = 0; typedBuf = ""; pendingWrap = false;
::PK~        askPressed = -1; askHot = -1; askHanded = false; wheelN = 0;
::PK~        pressNote = ""; heldAnswer = null; armed = false;
::PK~        previousAny = false;
::PK~        RefreshFocus();
::PK~        bool cancel = false;
::PK~        int fin = 0, fout = 0;
::PK~        uint queued;
::PK~        Check(GetNumberOfConsoleInputEvents(input, out queued));
::PK~        try
::PK~        {
::PK~            Check(SetConsoleMode(output, outMode | 5));
::PK~            Check(SetConsoleMode(input, 0x98));
::PK~            ReadScreen();
::PK~            promptX = screen.Cursor.X;
::PK~            promptY = screen.Cursor.Y;
::PK~            typeX = promptX;
::PK~            typeY = promptY;
::PK~            DrawButtons();
::PK~            Record[] one = new Record[1];
::PK~            while (pipe == null && !cancel && !Stopping())
::PK~            {
::PK~                PumpFeed();
::PK~                DrainStrangers();
::PK~                string due;
::PK~                if (HoldTurn(out due))
::PK~                {
::PK~                    if (due != null) { pipe = due; method = "click"; }
::PK~                    continue;
::PK~                }
::PK~                if (WaitForSingleObject(input, 25) != 0) continue;
::PK~                uint got;
::PK~                Check(ReadConsoleInputW(input, one, 1, out got));
::PK~                if (got == 0) continue;
::PK~                Record r = one[0];
::PK~                bool wasQueued = queued > 0;
::PK~                if (wasQueued) queued--;
::PK~                if (r.Type == 1)
::PK~                {
::PK~                    count[0]++;
::PK~                    if (r.KeyDown == 0) continue;
::PK~                    char c = (char)r.Ch;
::PK~                    if (wasQueued) count[11]++;
::PK~                    // A queued Esc does what set /p does: it clears typed text and never answers.
::PK~                    if (wasQueued && (r.Key == 27 || c == 27))
::PK~                    {
::PK~                        if (typed.Length > 0) { ClearTypedCells(); typed = ""; typedBuf = ""; }
::PK~                        continue;
::PK~                    }
::PK~                    if (c == 3 || (r.Key == 67 && (r.KeyState & 12) != 0)) { cancel = true; break; }
::PK~                    int repeat = r.Repeat < 1 ? 1 : (int)r.Repeat;
::PK~                    for (int n = 0; n < repeat && pipe == null; n++)
::PK~                    {
::PK~                        if (r.Key == 13 || c == '\r')
::PK~                        {
::PK~                            if (typed.Length > 0) { pipe = typed; method = "typed"; }
::PK~                            else { pipe = "-nil"; method = "empty"; }
::PK~                        }
::PK~                        else if (r.Key == 8 || c == '\b')
::PK~                        {
::PK~                            if (typed.Length > 0 && typedX.Count > 0)
::PK~                            {
::PK~                                typed = typed.Substring(0, typed.Length - 1);
::PK~                                typedN = typed.Length;
::PK~                                typedBuf = typed;
::PK~                                pendingWrap = false;
::PK~                                int last = typedX.Count - 1;
::PK~                                typeX = typedX[last]; typeY = typedY[last];
::PK~                                if (Seen(typeX, typeY))
::PK~                                {
::PK~                                    Check(SetConsoleCursorPosition(output, At(typeX, typeY)));
::PK~                                    Write(" ");
::PK~                                }
::PK~                                typedX.RemoveAt(last); typedY.RemoveAt(last);
::PK~                                SyncTypeCursor();
::PK~                            }
::PK~                            else if (typed.Length > 0) { typed = ""; typedN = 0; typedBuf = ""; pendingWrap = false; }
::PK~                        }
::PK~                        else if (r.Key == 27 || c == 27)
::PK~                        {
::PK~                            if (typed.Length > 0) { ClearTypedCells(); typed = ""; typedBuf = ""; }
::PK~                            else { pipe = "N"; method = "esc"; }
::PK~                        }
::PK~                        else if (c >= ' ' && c <= '~' && typed.Length < 3)
::PK~                        {
::PK~                            if (TypeOne(c)) { typed += c; typedN = typed.Length; typedBuf = typed; }
::PK~                        }
::PK~                    }
::PK~                }
::PK~                else if (r.Type == 2)
::PK~                {
::PK~                    count[1]++;
::PK~                    bool left = (r.Buttons & 1) != 0;
::PK~                    bool press = left && !previousLeft;
::PK~                    bool release = !left && previousLeft;
::PK~                    bool orphan = r.Buttons == 0 && r.Flags == 0 && !previousAny;
::PK~                    previousAny = (r.Buttons & 0xFFFF) != 0;
::PK~                    Pointer(r, press, release);
::PK~                    previousLeft = left;
::PK~                    if (press) count[6]++;
::PK~                    if (release) count[7]++;
::PK~                    if (r.Flags == 1) count[5]++;
::PK~                    if ((r.Flags & 2) != 0) count[8]++;
::PK~                    if ((r.Flags & 12) != 0) count[9]++;
::PK~                    if (wasQueued)
::PK~                    {
::PK~                        count[10]++;
::PK~                        if (press) RememberPress(true, false, false, false, false, false);
::PK~                        askPressed = -1;
::PK~                        armed = false;
::PK~                        continue;
::PK~                    }
::PK~                    if ((r.Flags & 12) != 0)
::PK~                    {
::PK~                        if (!askHanded) HandBackAsk(inMode);
::PK~                        askPressed = -1;
::PK~                        armed = false;
::PK~                        CancelHeld();
::PK~                        continue;
::PK~                    }
::PK~                    if (askHanded) continue;
::PK~                    if (press || release || orphan) ReadScreen();
::PK~                    if (orphan) NoteQuick(r.X - screen.Win.L, r.Y - screen.Win.T);
::PK~                    if ((r.Flags & 1) != 0)
::PK~                    {
::PK~                        int hit = HitAsk(r);
::PK~                        if (askPressed >= 0 && hit != askPressed) askPressed = -1;
::PK~                        else if (askPressed < 0) AskHighlight(hit);
::PK~                    }
::PK~                    if (press)
::PK~                    {
::PK~                        bool early = clock.ElapsedMilliseconds - buttonsAt < 300;
::PK~                        bool near = NearAsk(r);
::PK~                        bool flagged = (r.Flags & 2) != 0;
::PK~                        int wx = r.X - screen.Win.L, wy = r.Y - screen.Win.T;
::PK~                        bool quick = QuickAgain(wx, wy);
::PK~                        int hit = HitAsk(r);
::PK~                        bool take = winFocused && !early && !near && !quick;
::PK~                        take = take && r.Flags == 0 && r.Buttons == 1 && hit >= 0;
::PK~                        if (take) { armed = true; armedAge = NoteAge(); askPressed = hit; armX = wx; armY = wy; }
::PK~                        else
::PK~                        {
::PK~                            if (!winFocused) NoteQuick(wx, wy);
::PK~                            RememberPress(false, early, near, flagged, quick, false);
::PK~                            armed = false; askPressed = -1;
::PK~                        }
::PK~                    }
::PK~                    if (release && askPressed >= 0 && HitAsk(r) == askPressed && r.Flags == 0)
::PK~                    {
::PK~                        StartHeld(askBtns[askPressed].Answer, armedAge, r.X - screen.Win.L, r.Y - screen.Win.T);
::PK~                        askPressed = -1;
::PK~                    }
::PK~                    else if (release)
::PK~                    {
::PK~                        if (armed) Note("x", armedAge);
::PK~                        armed = false;
::PK~                        askPressed = -1;
::PK~                    }
::PK~                    if ((r.Buttons & ~1u) != 0) askPressed = -1;
::PK~                }
::PK~                else if (r.Type == 4)
::PK~                {
::PK~                    count[2]++;
::PK~                    // A resize recorded before the question was drawn already happened. Acting on it
::PK~                    // erases the prompt. A resize while the round runs (Y16) is not queued.
::PK~                    if (!wasQueued)
::PK~                    {
::PK~                        ResizeAsk();
::PK~                        typed = typedBuf;
::PK~                        if (askRedo) { pipe = "-redo"; method = "redo"; }
::PK~                    }
::PK~                }
::PK~                else if (r.Type == 16)
::PK~                {
::PK~                    count[3]++;
::PK~                    bool set = r.KeyDown != 0;
::PK~                    if (set) fin++; else fout++;
::PK~                    NoteFocus(set);
::PK~                    if (set)
::PK~                    {
::PK~                        string focusDue;
::PK~                        if (FinishHeld(out focusDue)) { pipe = focusDue; method = "click"; }
::PK~                        else CancelHeld();
::PK~                        if (armed) { Note("a", armedAge); NoteQuick(armX, armY); armed = false; }
::PK~                        askPressed = -1;
::PK~                    }
::PK~                    winFocused = set;
::PK~                }
::PK~                else count[4]++;
::PK~            }
::PK~            try
::PK~            {
::PK~                if (cancel) WipeAsk();
::PK~                else if (pipe != null) ShowAskAnswer(pipe, method);
::PK~            }
::PK~            catch { method = "none"; pipe = null; }
::PK~            return cancel ? null : pipe;
::PK~        }
::PK~        finally
::PK~        {
::PK~            try { AskHighlight(-1); }
::PK~            finally
::PK~            {
::PK~                SetConsoleMode(output, outMode);
::PK~                SetConsoleMode(input, (inMode | 0x80) & ~0x50u);
::PK~                LogAsk(inMode, outMode, count, method, askHanded, fin, fout);
::PK~            }
::PK~        }
::PK~    }
::PK~    static bool ParentClient(NamedPipeServerStream pipe)
::PK~    {
::PK~        uint clientPid;
::PK~        try
::PK~        {
::PK~            return GetNamedPipeClientProcessId(pipe.SafePipeHandle.DangerousGetHandle(), out clientPid)
::PK~                && clientPid == (uint)parent.Id;
::PK~        }
::PK~        catch { return false; }
::PK~    }
::PK~    // A second client can connect while a round is in progress. The accept loop is inside that
::PK~    // round, so the round itself has to refuse the stranger or the read waits until the round ends.
::PK~    static void DrainStrangers()
::PK~    {
::PK~        if (gateWait == null) return;
::PK~        for (int i = 0; i < gateWait.Length; i++)
::PK~        {
::PK~            if (gateWait[i] == null || !gateWait[i].IsCompleted) continue;
::PK~            NamedPipeServerStream extra = gatePipes[i];
::PK~            IAsyncResult wait = gateWait[i];
::PK~            gatePipes[i] = null;
::PK~            gateWait[i] = null;
::PK~            try { extra.EndWaitForConnection(wait); }
::PK~            catch
::PK~            {
::PK~                try { extra.Dispose(); } catch { }
::PK~                try { gatePipes[i] = Listen(gateNames[i], out gateWait[i]); } catch { }
::PK~                continue;
::PK~            }
::PK~            try { wait.AsyncWaitHandle.Close(); } catch { }
::PK~            // The parent is blocked on the active pipe, so this connection cannot be its prompt.
::PK~            try { extra.Dispose(); } catch { }
::PK~            try { gatePipes[i] = Listen(gateNames[i], out gateWait[i]); } catch { }
::PK~        }
::PK~    }
::PK~    static NamedPipeServerStream Listen(string name, out IAsyncResult pending)
::PK~    {
::PK~        NamedPipeServerStream pipe = new NamedPipeServerStream(name, PipeDirection.Out, 16,
::PK~            PipeTransmissionMode.Byte, PipeOptions.Asynchronous, 0, 1024, pipeSecurity);
::PK~        try { pending = pipe.BeginWaitForConnection(null, null); return pipe; }
::PK~        catch { pipe.Dispose(); throw; }
::PK~    }
::PK~    static void WriteFailed()
::PK~    {
::PK~        try
::PK~        {
::PK~            if (String.IsNullOrEmpty(directory)) return;
::PK~            string readyPath = Path.Combine(directory, "ready");
::PK~            if (File.Exists(readyPath)) return;
::PK~            string failedPath = Path.Combine(directory, "failed");
::PK~            if (!File.Exists(failedPath)) File.WriteAllText(failedPath, "", Encoding.ASCII);
::PK~        }
::PK~        catch { }
::PK~    }
::PK~    public static void Serve()
::PK~    {
::PK~        NamedPipeServerStream active = null;
::PK~        FileStream ready = null;
::PK~        bool inputSaved = false;
::PK~        directory = Environment.GetEnvironmentVariable("PT_PK_DIR");
::PK~        logPath = Environment.GetEnvironmentVariable("PT_PK_LOG");
::PK~        saveDir = Environment.GetEnvironmentVariable("PT_PK_SAVE");
::PK~        clipFile = Environment.GetEnvironmentVariable("PT_PK_CLIPFILE");
::PK~        fault = Environment.GetEnvironmentVariable("PT_PK_FAULT");
::PK~        agesPath = Environment.GetEnvironmentVariable("PT_PK_AGES");
::PK~        if (agesPath != null && agesPath.Length == 0) agesPath = null;
::PK~        uint.TryParse(Environment.GetEnvironmentVariable("PT_PK_NEAR"), out nearFloor);
::PK~        try
::PK~        {
::PK~            if (fault == "start") throw new InvalidOperationException("PT_PK_FAULT");
::PK~            BasicInfo info; int returned;
::PK~            Check(NtQueryInformationProcess(Process.GetCurrentProcess().Handle, 0, out info,
::PK~                Marshal.SizeOf(typeof(BasicInfo)), out returned) == 0);
::PK~            parent = Process.GetProcessById(info.Parent.ToInt32());
::PK~            input = CreateFileW("CONIN$", 0xC0000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
::PK~            output = CreateFileW("CONOUT$", 0xC0000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
::PK~            Check(GetConsoleMode(input, out initialInput)); inputSaved = true;
::PK~            // QuickEdit and mouse input stay off for the helper's whole life; Serve's finally restores initialInput.
::PK~            Check(SetConsoleMode(input, (initialInput | 0x80) & ~0x50u));
::PK~            string feedPath = Environment.GetEnvironmentVariable("PT_PK_FEED");
::PK~            if (!String.IsNullOrEmpty(feedPath))
::PK~            {
::PK~                try { feed = new FileStream(feedPath, FileMode.Create, FileAccess.Write, FileShare.ReadWrite, 1, true); }
::PK~                catch { feed = null; }
::PK~            }
::PK~            pipeSecurity = new PipeSecurity();
::PK~            using (WindowsIdentity id = WindowsIdentity.GetCurrent())
::PK~                pipeSecurity.AddAccessRule(new PipeAccessRule(id.User, PipeAccessRights.FullControl, AccessControlType.Allow));
::PK~            string name = Environment.GetEnvironmentVariable("PT_PK_PIPE");
::PK~            gateNames = new string[] { name, name + "w", name + "y" };
::PK~            gatePipes = new NamedPipeServerStream[3];
::PK~            gateWait = new IAsyncResult[3];
::PK~            for (int i = 0; i < gatePipes.Length; i++) gatePipes[i] = Listen(gateNames[i], out gateWait[i]);
::PK~            // Keep ready visible to cmd, but let Windows remove it even if this process is killed.
::PK~            ready = new FileStream(Path.Combine(directory, "ready"), FileMode.CreateNew,
::PK~                FileAccess.Write, FileShare.ReadWrite, 4096, FileOptions.DeleteOnClose);
::PK~            byte[] pid = Encoding.ASCII.GetBytes(Process.GetCurrentProcess().Id.ToString());
::PK~            ready.Write(pid, 0, pid.Length); ready.Flush();
::PK~            while (!Stopping())
::PK~            {
::PK~                if (faultAt > 0 && clock.ElapsedMilliseconds >= faultAt) throw new InvalidOperationException("PT_PK_FAULT");
::PK~                KeepNoQuick(); PumpFeed();
::PK~                int wait = (feedWrite != null || feedEdges.Count > 0 || feedMove != null) ? 25 : 75;
::PK~                System.Threading.WaitHandle[] handles = { gateWait[0].AsyncWaitHandle, gateWait[1].AsyncWaitHandle, gateWait[2].AsyncWaitHandle };
::PK~                int index = System.Threading.WaitHandle.WaitAny(handles, wait);
::PK~                if (index == System.Threading.WaitHandle.WaitTimeout) continue;
::PK~                active = gatePipes[index]; gatePipes[index] = null;
::PK~                active.EndWaitForConnection(gateWait[index]); gateWait[index].AsyncWaitHandle.Close();
::PK~                gateWait[index] = null;
::PK~                gatePipes[index] = Listen(gateNames[index], out gateWait[index]);
::PK~                bool valid = ParentClient(active);
::PK~                string answer = null;
::PK~                if (valid)
::PK~                {
::PK~                    if (index == 2) answer = RoundAsk();
::PK~                    else answer = Round(index == 1);
::PK~                }
::PK~                if (!String.IsNullOrEmpty(answer))
::PK~                {
::PK~                    byte[] data = Encoding.ASCII.GetBytes(answer + "\r\n");
::PK~                    active.Write(data, 0, data.Length); active.Flush();
::PK~                }
::PK~                active.Dispose(); active = null;
::PK~                // Ctrl+C disables the helper in batch. End the process and restore immediately.
::PK~                if (valid && answer == null) break;
::PK~                // Tests only: PT_PK_FAULT=serve ends the helper by an exception a second after its first round.
::PK~                if (fault == "serve" && faultAt == 0) faultAt = clock.ElapsedMilliseconds + 1000;
::PK~            }
::PK~        }
::PK~        catch
::PK~        {
::PK~            if (ready == null) WriteFailed();
::PK~        }
::PK~        finally
::PK~        {
::PK~            if (inputSaved) SetConsoleMode(input, initialInput);
::PK~            if (active != null) active.Dispose();
::PK~            if (gatePipes != null)
::PK~            {
::PK~                for (int i = 0; i < gatePipes.Length; i++)
::PK~                {
::PK~                    if (gatePipes[i] != null) gatePipes[i].Dispose();
::PK~                    if (gateWait[i] != null) gateWait[i].AsyncWaitHandle.Close();
::PK~                }
::PK~            }
::PK~            DisableFeed();
::PK~            if (input != IntPtr.Zero) CloseHandle(input);
::PK~            if (output != IntPtr.Zero) CloseHandle(output);
::PK~            if (parent != null) parent.Dispose();
::PK~            // Release last: batch may remove the session folder as soon as ready disappears.
::PK~            if (ready != null) ready.Dispose();
::PK~        }
::PK~    }
::PK~}

