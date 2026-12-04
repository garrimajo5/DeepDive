Get-Process | Sort-Object CPU -Descending | Select-Object -First 8 Name, Id,
	@{N='CPU_s';E={[int]$_.CPU}}, @{N='WS_MB';E={[int]($_.WorkingSet64/1MB)}} | Format-Table -AutoSize
