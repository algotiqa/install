#!/bin/sh

clean() {
	name=$1
	rm -f  $name/config/*.*
	rm -f  $name/journal/*.bin
	rm -f  $name/log/*.log
	rm -f  $name/*.sql
	rm -rf $name/staging/*
	rm -rf $name/default
	sudo rm -rf $name/datastore
	sudo rm -rf $name/database
}

. ./.env

echo "Using: $NAME"

podman container rm -f $NAME-gateway
podman container rm -f $NAME-gui
podman container rm -f $NAME-inventory-server
podman container rm -f $NAME-data-collector
podman container rm -f $NAME-portfolio-trader
podman container rm -f $NAME-system-adapter
podman container rm -f $NAME-storage-manager
podman container rm -f $NAME-event-store
podman container rm -f $NAME-keycloak
podman container rm -f $NAME-rabbitmq

podman container rm -f $NAME-inventory-db
podman container rm -f $NAME-collector-db
podman container rm -f $NAME-collector-data
podman container rm -f $NAME-portfolio-db
podman container rm -f $NAME-event-db
podman container rm -f $NAME-keycloak-db

clean data-collector
clean event-store
clean gateway
clean inventory-server
clean keycloak
clean portfolio-trader
clean storage-manager
clean system-adapter

rm -f keycloak/import/algotiqa-realm.json

rm -rf gui
rm -f *.key
rm -f *.crt
rm -f *.srl
rm -f *.p12
