#!/bin/sh

name=$(docker compose ps firewall --format "{{.Name}}")

docker network disconnect 0wan "$name"
docker network disconnect 1lan "$name"
docker network disconnect 2dmz "$name"
sleep 1
docker network connect 0wan "$name"
sleep 1
docker network connect 1lan "$name"
sleep 1
docker network connect 2dmz "$name"