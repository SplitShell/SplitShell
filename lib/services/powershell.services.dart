import 'dart:convert';

/// Avvio di Windows PowerShell con le tabelle intere.
///
/// PowerShell adatta le tabelle alla larghezza del pannello: accorcia i valori con `...` e
/// toglie le colonne che non ci stanno (es. `Name` in `dir`). È il testo stesso ad arrivare
/// tagliato, quindi il terminale non può recuperarlo: qui si cambia il modo in cui viene scritto.
/// Le tabelle escono larghe quanto serve e ci pensa il terminale a mandarle a capo.
class PowerShellService
{
	PowerShellService._();

	/// Argomenti da aggiungere a quelli della shell. Il profilo dell'utente viene caricato prima.
	/// Il testo è codificato: niente file, quindi niente blocchi dei criteri di esecuzione.
	static List<String> get fullTablesArguments => ['-NoExit', '-EncodedCommand', _encode(_script)];

	/// PowerShell vuole Base64 di UTF-16 little endian.
	static String _encode(String script)
	{
		return base64Encode([for (final unit in script.codeUnits) ...[unit & 0xff, unit >> 8]]);
	}

	/// Sostituisce `Out-Default`, il comando che PowerShell usa per mostrare i risultati.
	/// Solo gli oggetti mostrati come tabella vengono raccolti e scritti per intero;
	/// tutto il resto (testo, errori, elenchi, programmi) passa all'originale così com'è.
	static const _script = r'''
$global:FormatEnumerationLimit = -1
# Anche le tabelle chieste a mano (`| ft`) sono larghe quanto il contenuto.
$global:PSDefaultParameterValues['Format-Table:AutoSize'] = $true
$global:__SplitShellViews = @{}

# Nome della tabella con cui si mostra un oggetto, o '' se non e' una tabella.
function global:__SplitShellView($o) {
	if ($null -eq $o) { return '' }
	$b = $o.PSObject.BaseObject
	if ($b -is [string] -or $b -is [ValueType] -or $b -is [System.Management.Automation.ErrorRecord] -or $b -is [System.Management.Automation.InformationalRecord]) { return '' }
	$names = $o.PSObject.TypeNames
	if ($b -is [System.Collections.IDictionary]) { return 'dictionary' }
	$custom = $names[0] -like '*PSCustomObject' -or $names[0] -like 'Selected.*'
	# Oggetti di `select`: contano le proprieta', non il tipo di partenza.
	$key = if ($custom) { 'custom|' + (@($o.PSObject.Properties | ForEach-Object Name) -join '|') } else { $names -join '|' }
	if (-not $global:__SplitShellViews.ContainsKey($key)) {
		$view = $null
		foreach ($name in $names) {
			$data = @(Get-FormatData -TypeName ($name -replace '^Deserialized\.', ''))
			if ($data.Count -eq 0) { continue }
			$first = @($data[0].FormatViewDefinition)[0]
			$view = ''
			if ($first.Control -is [System.Management.Automation.TableControl]) { $view = 'view:' + $first.Name }
			break
		}
		if ($null -eq $view) {
			# Nessun formato: PowerShell usa una tabella fino a 4 proprieta'.
			$shown = @($o.PSObject.Properties).Count
			$standard = $o.PSStandardMembers.DefaultDisplayPropertySet.ReferencedPropertyNames
			if ($standard) { $shown = @($standard).Count }
			$view = ''
			if ($shown -ge 1 -and $shown -le 4) { $view = 'auto:' + $key }
		}
		$global:__SplitShellViews[$key] = $view
	}
	$global:__SplitShellViews[$key]
}

function global:Out-Default {
	[CmdletBinding()]
	param([switch]$Transcript, [Parameter(ValueFromPipeline = $true)][psobject]$InputObject)
	# Niente blocco `begin`: gira prima del comando dell'utente e cambierebbe il suo `$?`.
	process {
		if (-not $out) {
			$out = { Microsoft.PowerShell.Core\Out-Default }.GetSteppablePipeline()
			$out.Begin($true)
			$rows = New-Object System.Collections.ArrayList
			$current = ''
			$formatted = $false
			$clock = [System.Diagnostics.Stopwatch]::StartNew()
			$flush = {
				if ($rows.Count -gt 0) {
					$table = $rows.ToArray()
					if ($current -ne 'format') { $table = $table | Format-Table -AutoSize }
					$table | Out-String -Stream -Width 8192 | ForEach-Object { $out.Process($_.TrimEnd()) }
					$rows.Clear()
				}
			}
		}
		$view = ''
		$type = if ($null -ne $InputObject) { $InputObject.PSObject.BaseObject.GetType() }
		if ($type -and $type.Namespace -eq 'Microsoft.PowerShell.Commands.Internal.Format') {
			# Gia' formattato (`| ft`, `| fl`...): si allargano solo le tabelle.
			if ($type.Name -eq 'FormatStartData') { $formatted = $InputObject.shapeInfo.GetType().Name -eq 'TableHeaderInfo' }
			if ($formatted) { $view = 'format' }
		}
		else { try { $view = __SplitShellView $InputObject } catch { } }
		if ($rows.Count -gt 0 -and ($view -ne $current -or ($view -ne 'format' -and $clock.ElapsedMilliseconds -gt 1000))) { . $flush }
		if ($view) {
			if ($rows.Count -eq 0) { $clock.Restart() }
			$current = $view
			[void]$rows.Add($InputObject)
		}
		else { $out.Process($InputObject) }
	}
	end {
		$ok = $?
		if ($out) {
			. $flush
			$out.End()
		}
		# Il prompt legge `$?` dall'ultima istruzione: se il comando era fallito, si fallisce in silenzio.
		if (-not $ok) { Get-Item -LiteralPath 'Variable:\__SplitShellFailed' -ErrorAction Ignore }
	}
}
''';
}
