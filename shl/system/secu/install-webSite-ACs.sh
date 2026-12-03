#!/usr/bin/env bash

set -o nounset

ID_LIKE=""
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
	#! which curl &>/dev/null && $sudo apt -o $aptNoVerifyOption update && $sudo apt -o $aptNoVerifyOption install -V curl -y
fi

#! which curl &>/dev/null && echo "=> ERROR: You need to install <curl> first." >&2 && exit 1

if [ $# != 1 ];then
	echo "=> ERROR: Usage: $0 webSiteURL." >&2
	exit 2
fi

webSite=$1
fqdn=${webSite#http*://}
fqdn=${fqdn%%/*}
[[ $fqdn =~ ":" ]] && port=${fqdn#*:} && fqdn=${fqdn%:*} || port=443

if which curl &>/dev/null;then
	curl -sI $webSite >/dev/null
	retCode=$?
	#curl -I $webSite 2>&1 | egrep 'curl:|^HTTP'
	#curl -sSw %{certs} $webSite | egrep '(Subject|Issuer):'
	getCertsCMD="curl -k -sSw %{certs} $webSite"
elif which gnutls-cli &>/dev/null;then
	#gnutls-cli $webSite -p $port < /dev/null | grep 'subject\s*.CN=[^,]*'
	getCertsCMD="gnutls-cli --print-cert $webSite -p $port </dev/null"
elif which openssl &>/dev/null;then
	#openssl s_client -connect $webSite:$port < /dev/null 2>/dev/null | grep s:.*CN.
	openssl s_client -connect $webSite:$port < /dev/null 2>/dev/null | grep "Verify return code: 0" -q
	[ $? == 1 ] && retCode=60
	getCertsCMD="openssl s_client -connect $fqdn:$port -showcerts < /dev/null 2>/dev/null"
fi

if [ $retCode == 60 ];then
set -x
	$getCertsCMD \
		| awk -v fqdn=$fqdn '
n && /-----BEGIN CERTIFICATE-----/ { certFileName=fqdn "-" n ".crt" }
n && certFileName { print > certFileName }
/-----END CERTIFICATE-----/ {if(n++) { close(certFileName);print certFileName;certFileName="" } }
' | while read certFileName; do
		commonName=$(openssl x509 -in $certFileName -noout -subject | grep -oP '(?<=CN=).*' | sed 's/\s/-/g')
		echo "=> commonName = $commonName"
		parent_AC_URL=$(openssl x509 -in $certFileName -noout -text | sed -n 's/.*CA Issuers - URI:\(http[^ ]*\).*/\1/p')
		echo "=> parent_AC_URL = $parent_AC_URL"
		parent_AC_CommonName=$(openssl x509 -in $parent_AC_URL -noout -subject | grep -oP '(?<=CN=).*' | sed 's/\s/-/g')
		echo "=> parent_AC_CommonName = $parent_AC_CommonName"

		$sudo mv -v $certFileName $acCertsDIR/$commonName.crt
		openssl x509 -in $parent_AC_URL | $sudo openssl x509 -out $acCertsDIR/$parent_AC_CommonName.crt
set +x
		# To test, type :
		# sudo rm $acCertsDIR/$commonName.crt -vf && sudo update-ca-certificates -f
		# and re-run this script.
	done
	$sudo $updateCAsCMD
fi
