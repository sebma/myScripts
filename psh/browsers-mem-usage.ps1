Get-Process |
Where-Object { $_.ProcessName -in 'brave' , 'chrome', 'falkon' , 'firefox' , 'librewolf' ,  'msedge' , 'opera', 'qutebrowser' } |
Group-Object ProcessName |
ForEach-Object {
	[PSCustomObject]@{
		Browser = $_.Name
		RAM_GB = [math]::Round(
			(($_.Group | Measure-Object WorkingSet64 -Sum).Sum / 1GB),2)
	}
} |
Sort-Object RAM_GB -Descending
