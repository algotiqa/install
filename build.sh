#!/bin/sh

copy() {
	name=$1
  [ -e ../$name/config  ] && cp -a ../$name/config   $name
  [ -e ../$name/default ] && cp -a ../$name/default  $name
}

copy data-collector
copy event-store
copy gateway
copy inventory-server
copy portfolio-trader
copy storage-manager
copy system-adapter

cp ../environment/identity-provider/config/* keycloak/config
cp ../environment/identity-provider/algotiqa-realm.json keycloak/import
cp ../environment/certificate/browser.p12 .

find . -type f -name "server.key" -exec chmod ugo+r {} +
