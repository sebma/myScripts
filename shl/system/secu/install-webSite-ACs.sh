#!/usr/bin/env bash

source <(grep -w ID_LIKE /etc/os-release)
if test -n "$ID_LIKE";then
	distribFamily=( $ID_LIKE )
else
	source <(grep -w ID /etc/os-release)
	distribFamily=$ID
fi

case $distribFamily in
	debian|alpine) acCertsDIR=/usr/local/share/ca-certificates;updateCAsCMD=update-ca-certificates;;
	rhel) acCertsDIR=/etc/pki/ca-trust/source/anchors;updateCAsCMD=update-ca-trust;;
	arch) acCertsDIR=/etc/ca-certificates/trust-source/anchors/;updateCAsCMD=update-ca-trust;;
	*) ;;
esac

test $(id -u) == 0 && sudo="" || sudo=$(type -P sudo)

if [ $distribFamily == debian ];then
	aptNoVerifyOption="Acquire::https::Verify-Peer=false"
	! which curl &>/dev/null && $sudo apt -o $aptNoVerifyOption update && $sudo apt -o $aptNoVerifyOption install -V curl -y
fi

if ! which curl &>/dev/null;then
	echo "=> ERROR: You need to install <curl> first." >&2
	exit 1
fi

if [ $# != 1 ];then
	echo "=> ERROR: Usage: $0 webSiteURL." >&2
	exit 2
fi

webSite=$1
curl -sI $webSite >/dev/null
retCode=$?
curl -I $webSite 2>&1 | egrep 'curl:|^HTTP'

fqdn=${webSite#http*://}
fqdn=${fqdn%%/*}
[[ $fqdn =~ ":" ]] && port=${fqdn#*:} && fqdn=${fqdn%:*} || port=443

type -P openssl >/dev/null && openssl s_client -connect $webSite:$port < /dev/null 2>/dev/null | grep s:.*CN.
type -P gnutls-cli >/dev/null && gnutls-cli $webSite -p $port < /dev/null | grep 'subject\s*.CN=[^,]*'
type -P curl >/dev/null && curl -sSw %{certs} $webSite | egrep '(Subject|Issuer):'

if [ $retCode == 60 ];then
#	gnutls-cli --print-cert $webSite -p $port </dev/null \
#	openssl s_client -connect $fqdn:$port -showcerts < /dev/null 2>/dev/null \
	curl -k -sSw %{certs} $webSite \
		| awk -v fqdn=$fqdn '
n && /-----BEGIN CERTIFICATE-----/ { certFileName=fqdn "-" n ".crt" }
n && certFileName { print > certFileName }
/-----END CERTIFICATE-----/ {if(n++) { close(certFileName);print certFileName;certFileName="" } }
' | while read certFileName; do
		commonName=$(openssl x509 -noout -subject -in $certFileName | grep -oP '(?<=CN=).*' | sed 's/\s/-/g')
		echo "=> commonName = $commonName"
		$sudo mv -v $certFileName $acCertsDIR/$commonName.crt
		# To test, type :
		# sudo rm $acCertsDIR/$commonName.crt -vf && sudo update-ca-certificates -f
		# and re-run this script.
	done
	$sudo $updateCAsCMD
fi
