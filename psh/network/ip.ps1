function ip($cmd,$iface) {
	if( 'address'.StartsWith( $cmd ) ) {
		ipaddr($iface)
	} elseif( 'link'.StartsWith( $cmd ) ) {
		iplink($iface)
	} elseif( 'route'.StartsWith( $cmd ) ) {
		$dest=$iface
		iproute($dest)
	}
}
function iplink($iface) {
	if( $iface ) {
		Get-NetAdapter | ? InterfaceAlias -Match "$iface" | select InterfaceAlias , Status , MacAddress , MtuSize , Virtual , ifDesc , LinkSpeed | Format-Table
	} else {
		Get-NetAdapter | select InterfaceAlias , Status , MacAddress , MtuSize , Virtual , ifDesc , LinkSpeed | Format-Table
	}
}
function ipaddr($iface) {
	if( $iface ) {
		Get-NetIPAddress | ? InterfaceAlias -Match "$iface" | ? { $_.InterfaceAlias -NotMatch "Bluetooth" -and $_.InterfaceAlias -NotMatch "Local Area Connection*" } | ? IPAddress -NotMatch '^169.254.' | select InterfaceAlias , IPAddress , PrefixLength
	} else {
		Get-NetIPAddress | ? { $_.InterfaceAlias -NotMatch "Bluetooth" -and $_.InterfaceAlias -NotMatch "Local Area Connection*" } | ? IPAddress -NotMatch '^169.254.' | select InterfaceAlias , IPAddress , PrefixLength
	}
}
function iproute($dest) {
	if( $dest ) {
		Find-NetRoute -RemoteIPAddress $dest | Select-Object DestinationPrefix , NextHop , InterfaceAlias , ifIndex , InterfaceMetric , RouteMetric -Last 1 | Format-Table
	} else {
		Get-NetRoute -AddressFamily IPv4 | ? { $_.DestinationPrefix -notmatch "224.0.0.0/4|255/32|127.0.0.1/32" } | Select DestinationPrefix,NextHop,InterfaceAlias,ifIndex,InterfaceMetric,RouteMetric | Format-Table
	}
}
ip @args
