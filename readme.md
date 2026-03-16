# HEIGVD - Sécurité des Réseaux - 2025

# Laboratoire n°2 - Firewall

**Travail à réaliser en équipes de deux personnes.**

Vous pouvez répondre aux questions en modifiant directement votre clone du README.md ou avec un fichier pdf que vous pourrez uploader sur votre fork.

Le rendu consiste simplement à compléter toutes les parties marquées avec la mention "LIVRABLE". Le rendu doit se faire par un `git commit` sur la branche `main`.

## Table de matières

[Introduction](#introduction)

[Echéance](#echéance)

[Topologie](#topologie)

[Adressage](#plan-dadressage)

[Cahier des charges du réseau](#cahier-des-charges-du-réseau)

[Regles de filtrage](#regles-de-filtrage)

[Installation de l’environnement virtualisé](#installation-de-lenvironnement-virtualisé)

[Tests des connections et exemple de l'application d'une règle](#tests-des-connections-et-exemple-de-lapplication-dune-règle)

[Règles pour le protocole DNS](#règles-pour-le-protocole-dns)

[Règles pour les protocoles HTTP et HTTPS](#règles-pour-les-protocoles-http-et-https)

[Règles pour le protocole ssh](#règles-pour-le-protocole-ssh)

[Règles finales](#règles-finales)

# Introduction

L’objectif principal de ce laboratoire est de familiariser les étudiants avec les pares-feu et en particulier avec `netfilter` et `nftables`, le successeur du vénérable `iptables`.
En premier, une partie théorique permet d’approfondir la rédaction de règles de filtrage.

Ensuite, la mise en oeuvre d'un pare-feu sous Linux permettra de comprendre le fonctionnement et la configuration de cet outil ainsi que la rédaction de règles de filtrage.

La [documentation nftables](https://wiki.nftables.org/wiki-nftables/index.php/Main_Page) est très complète. Vous en aurez besoin pour réaliser ce laboratoire et pour répondre à certaines questions.

La documentation contient aussi un excellent résumé pour "[apprendre nftables en 10 minutes](https://wiki.nftables.org/wiki-nftables/index.php/Quick_reference-nftables_in_10_minutes)" qui pourra vous être utile.

## Auteur·es

Ce texte se réfère au laboratoire « Pare-feu » à suivre dans le cadre du cours Sécurité des Réseaux, 2025, version 11.0.  Au cours du temps, il a été rédigé, modifié et amélioré par les co-auteurs suivants : Gilles-Etienne Vallat, Alexandre Délez, Olivia Manz, Patrick Mast, Christian Buchs, Sylvain Pasini, Vincent Pezzi, Yohan Martini, Ioana Carlson, Abraham Rubinstein, Frédéric Saam, Linus Gasser, Lucas Gianinetti, Maxime Augier et Gaby Roch.

## Echéance

Ce travail devra être rendu le vendredi après la fin de la 2ème séance de laboratoire, soit au plus tard, **le Jeudi 20 Mars 2026, à 23h50.**

# Réseaux cible

## Topologie

Durant ce laboratoire, nous allons utiliser une seule topologie réseau :

![Topologie du réseau virtualisé](figures/Topologie.png)

Notre réseau local (LAN) sera connecté à Internet (WAN) à travers d’un pare-feu. Nous placerons un serveur Web en zone démilitarisée (DMZ).

Par conséquent, nous distinguons clairement trois sous-réseaux :

- Internet (WAN), le réseau de l'école ou votre propre réseau servira de WAN,
- le réseau local (LAN),
- la zone démilitarisée (DMZ).

Ce réseau sera créé de manière virtuelle. Il sera simulé sur un seul ordinateur utilisant trois conteneurs Docker basés sur le système d’exploitation Ubuntu :

- La première machine, Firewall, fait office de pare-feu. Elle comporte trois interfaces réseaux. Afin que ce poste puisse servir de pare-feu dans notre réseau, nftables sera utilisé.
- La seconde machine, Client\_In\_LAN, fait office de client dans le réseau local (LAN).
- La dernière machine, Server\_In\_DMZ, fait office de serveur Web en (DMZ).

Nous allons utiliser les trois interfaces réseaux de la machine Firewall afin de pouvoir connecter le LAN et la DMZ à Internet (WAN). Les machines Client\_In\_LAN et Server\_In\_DMZ comportent chacune une interfaces réseau eth0.

## Plan d'adressage

Afin de bien spécifier le réseau, il est nécessaire d’avoir un plan d'adressage précis. C'est la liste des réseaux que vous utiliserez, comprenant pour chaque interface l'adresse IP ainsi que le masque de sous-réseau.
Pour ce laboratoire, nous vous imposons le plan d’adressage suivant :

- Le réseau "LAN" &rarr; 192.168.100.0/24
- Le réseau "DMZ" &rarr; 192.168.200.0/24
- Le réseau "WAN" sera défini par le NAT interne du réseau Docker

Les adresses IP sont définies dans le schéma ci-dessous :

![Plan d'adressage](figures/Plan.png)

## Cahier des charges du réseau

Avant de configurer les règles, il est primordial de connaître les besoins de notre réseau. Ceci afin de laisser passer les flux légitimes lors de la rédaction des règles.

Le but du **LAN** est de fournir aux utilisateurs de votre réseau un accès à Internet et à certains services de base uniquement en empêchant les connexions provenant de l'extérieur. Il faudra tout de même laisser entrer les paquets répondant aux requêtes de notre LAN. Une seule machine est présente sur ce réseau. Il s’agit de la machine dont le nom est **Client\_In\_LAN**. (il est très facile de rajouter des machines supplémentaires sur le LAN utilisant Docker).

La **DMZ** est un réseau réservé aux serveurs que l'on veut rendre accessibles depuis l'extérieur et l’intérieur de notre réseau. Par exemple, si nous voulons publier un site web que l'on héberge, il faut accepter des connexions sur le serveur web; dans ce cas, nous ne pouvons pas le placer dans le LAN, car cela constituerait un risque. Nous accepterons donc les connexions entrantes dans la DMZ, mais seulement pour les services que l'on désire offrir. Le serveur Web situé dans la DMZ est simulé par la machine **Server\_In\_DMZ**.

Le **WAN** n'est que l'accès à Internet. Il est connecté au réseau de l'école ou à votre propre à travers le système de réseau fourni par Docker.

Pour établir la table de filtrage, voici les **conditions à respecter** dans le cadre de ce laboratoire :

1. Les **serveurs DNS** utilisés par les postes dans le LAN sont situés sur le WAN. Les services DNS utilisent les ports UDP 53 et TCP 53.
2. Laisser passer les **PING** uniquement du LAN au WAN et du LAN à la DMZ. La DMZ ne doit pas pouvoir contacter le LAN. Le ping utilise le protocole ICMP (echo request et echo reply).
3. Les clients du **LAN** doivent pouvoir ouvrir des connexions HTTP pour accéder au web. Le protocole HTTP utilise les ports TCP 80 et typiquement aussi le 8080.
4. Les clients du **LAN** doivent pouvoir ouvrir des connexions HTTPS pour accéder au web. Le protocole HTTPS utilise le port TCP 443.
5. Le serveur **web en DMZ** doit être atteignable par le WAN et le LAN et n'utilise que le port 80.
6. Le serveur de la DMZ peut être commandé à distance par **ssh** depuis votre client du LAN **uniquement**. Le service ssh utilise le port TCP 22.
7. Le firewall peut être configuré à distance par **ssh** depuis votre client du LAN **uniquement**.
8. **Toute autre action est par défaut interdite**.

# Regles de filtrage

a) En suivant la méthodologie vue en classe, établir la table de filtrage avec précision en spécifiant la source et la destination, le type de trafic (TCP/UDP/ICMP/any), les ports sources et destinations ainsi que l'action désirée (<b>Accept</b> ou <b>Drop</b>, éventuellement <b>Reject</b>).
Pour cette partie, écrivez les règles en prenant en compte que vous allez mettre en place un Firewall <b>stateless</b>.

_Pour l'autorisation d'accès (**Accept**), il s'agit d'être le plus précis possible lors de la définition de la source et la destination : si l'accès ne concerne qu'une seule machine (ou un groupe), il faut préciser son adresse IP ou son nom (si vous ne pouvez pas encore la déterminer), et non la zone.
Appliquer le principe inverse (être le plus large possible) lorsqu'il faut refuser (**Drop**) une connexion._

_Lors de la définition d'une zone, spécifier l'adresse du sous-réseau IP avec son masque (par exemple, "/24" correspond à 255.255.255.0) ou l'interface réseau (par exemple : "interface WAN") si l'adresse du sous-réseau ne peut pas être déterminée avec précision._

---

**LIVRABLE : Remplir le tableau**

| Adresse IP source      | Adresse IP destination | Type                 | Port src    | Port dst    | Action |
|:-----------------------|:-----------------------|:---------------------|:-----------:|:-----------:|:------:|
| 192.168.100.3          | interface WAN          | UDP                  | 1024-65535  | 53          | Accept |
| interface WAN          | 192.168.100.3          | UDP                  | 53          | 1024-65535  | Accept |
| 192.168.100.3          | interface WAN          | TCP                  | 1024-65535  | 53          | Accept |
| interface WAN          | 192.168.100.3          | TCP                  | 53          | 1024-65535  | Accept |
| 192.168.100.3          | interface WAN          | ICMP echo-request    | -           | -           | Accept |
| interface WAN          | 192.168.100.3          | ICMP echo-reply      | -           | -           | Accept |
| 192.168.100.3          | 192.168.200.3          | ICMP echo-request    | -           | -           | Accept |
| 192.168.200.3          | 192.168.100.3          | ICMP echo-reply      | -           | -           | Accept |
| 192.168.100.3          | interface WAN          | TCP                  | 1024-65535  | 80          | Accept |
| interface WAN          | 192.168.100.3          | TCP                  | 80          | 1024-65535  | Accept |
| 192.168.100.3          | interface WAN          | TCP                  | 1024-65535  | 8080        | Accept |
| interface WAN          | 192.168.100.3          | TCP                  | 8080        | 1024-65535  | Accept |
| 192.168.100.3          | interface WAN          | TCP                  | 1024-65535  | 443         | Accept |
| interface WAN          | 192.168.100.3          | TCP                  | 443         | 1024-65535  | Accept |
| interface WAN          | 192.168.200.3          | TCP                  | 1024-65535  | 80          | Accept |
| 192.168.200.3          | interface WAN          | TCP                  | 80          | 1024-65535  | Accept |
| 192.168.100.3          | 192.168.200.3          | TCP                  | 1024-65535  | 80          | Accept |
| 192.168.200.3          | 192.168.100.3          | TCP                  | 80          | 1024-65535  | Accept |
| 192.168.100.3          | 192.168.200.3          | TCP                  | 1024-65535  | 22          | Accept |
| 192.168.200.3          | 192.168.100.3          | TCP                  | 22          | 1024-65535  | Accept |
| 192.168.100.3          | 192.168.100.2          | TCP                  | 1024-65535  | 22          | Accept |
| 192.168.100.2          | 192.168.100.3          | TCP                  | 22          | 1024-65535  | Accept |
| any                    | any                    | any                  | any         | any         | Drop   |
---

# Installation de l’environnement virtualisé

Ce chapitre indique comment installer l'environnement. Il se base sur des outils gratuits, téléchargeables sur internet.

## Matériel

Il est possible d’utiliser les mêmes instructions sur une version de Windows ou un système Linux ou macOS.

L'infrastructure du laboratoire est virtualisée en utilisant Docker. Chaque étudiant doit installer cet environnement sur sa propre machine. Aucune infrastructure externe n'est mise à disposition.

## Installation de Docker

Docker est un logiciel permettant de créer des conteneurs virtuels afin de simuler diverses configurations. Nous l'utiliserons pour exécuter les trois machines dont nous aurons besoin pour ce laboratoire. L’installation de Docker ne comporte pas de difficulté particulière. Une installation « par défaut » suffira. Il est possible d’utiliser une version que vous avez déjà installée. Cependant, ce laboratoire a été testé avec la version la plus récente disponible.

Vous pouvez trouver Docker pour Windows et Mac OS [ici](https://www.docker.com/products/docker-desktop).

Pour Linux, referez-vous à la [page officielle de la documentation de Docker](https://docs.docker.com/engine/install/).

## Installation de Git

Vous avez probablement déjà installé Git pour d’autres cours ou projets. Si ce n’est pas le cas, vous pouvez prendre la bonne version pour votre OS [ici](https://git-scm.com/download/).

## Démarrage de l'environnement virtuel

**Ce laboratoire utilise `docker compose`, un outil pour la gestion d'applications utilisant multiples conteneurs. Il va se charger de créer les réseaux `lan` et `dmz`, la machine Firewall, un serveur dans le réseau DMZ et une machine dans le réseau LAN et de tout interconnecter correctement. `docker compose` est compris dans l'installation de base de Docker.~~~~**

Nous allons commencer par lancer docker-compose. Il suffit de taper la commande suivante dans le répertoire racine du labo (celui qui contient le fichier `docker-compose.yml`:

```bash
docker compose up --detach
```

Le téléchargement et la génération d'images prend peu de temps.

Vous pouvez vérifier que les réseaux ont été créés avec la commande `docker network ls`. Un réseau `lan` et un réseau `dmz` devraient se trouver dans la liste. Lors de la création d'un network, docker utilise l'adresse _x.x.x.1_ comme gateway entre l'hôte et le network correspondant. C'est pourquoi vous verrez que les adresses IP des interfaces réseau de la machine _firewall_ sont en _x.x.x.2_. Vous trouverez les interfaces réseau virtuelles créées par docker pour communiquer avec les différents réseau en utilisant la command _ip address_; les interfaces en question se nomment _br-NETWORK ID_.

Les images utilisées pour les conteneurs sont basées sur l'image officielle Ubuntu. Le fichier `Dockerfile` que vous avez téléchargé contient les informations nécessaires pour la génération de l'image de base. `docker compose` l'utilise comme un modèle pour générer les conteneurs. Vous pouvez vérifier que les trois conteneurs sont crées et qu'ils fonctionnent à l'aide de la commande suivante:

```bash
docker compose ps
```

Pour que ça marche, vous devez être dans le répertoire où se trouve le docker-compose.yaml.

## Communication avec les conteneurs et configuration du firewall

Afin de simplifier vos manipulations, les conteneurs ont été configurées avec les noms suivants :

- firewall
- client\_in\_lan
- server\_in\_dmz

Pour accéder au terminal de l’une des machines, il suffit de taper :

```bash
docker compose exec <nom_de_la_machine> /bin/bash
```

Par exemple, pour ouvrir un terminal sur votre firewall :

```bash
docker compose exec firewall /bin/bash
```

Vous pouvez bien évidemment lancer des terminaux avec les trois machines en même temps, ou utiliser "Docker Desktop" pour lancer les terminaux.

## Configuration de base

La plupart de paramètres sont déjà configurés correctement sur les trois machines. Il est pourtant nécessaire de rajouter quelques commandes afin de configurer correctement le réseau pour le labo.

Pour commencez, vérifiez que les 3 interfaces du firewall sont bien configurées:

```
ip addr
```

---

**LIVRABLE : copié/collé de la configuration des interfaces du firewall

``` bash
root@firewall:/# ip addr
1: lo: <LOOPBACK,UP,LOWER_UP> mtu 65536 qdisc noqueue state UNKNOWN group default qlen 1000
    link/loopback 00:00:00:00:00:00 brd 00:00:00:00:00:00
    inet 127.0.0.1/8 scope host lo
       valid_lft forever preferred_lft forever
    inet6 ::1/128 scope host 
       valid_lft forever preferred_lft forever
2: eth0@if25: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc noqueue state UP group default 
    link/ether 72:c1:eb:88:4a:4e brd ff:ff:ff:ff:ff:ff link-netnsid 0
    inet 192.168.200.2/24 brd 192.168.200.255 scope global eth0
       valid_lft forever preferred_lft forever
3: eth1@if26: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc noqueue state UP group default 
    link/ether e6:06:1f:79:ac:61 brd ff:ff:ff:ff:ff:ff link-netnsid 0
    inet 172.20.10.2/24 brd 172.20.10.255 scope global eth1
       valid_lft forever preferred_lft forever
4: eth2@if27: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc noqueue state UP group default 
    link/ether 42:76:75:34:7a:a5 brd ff:ff:ff:ff:ff:ff link-netnsid 0
    inet 192.168.100.2/24 brd 192.168.100.255 scope global eth2
       valid_lft forever preferred_lft forever

```

On constate bien que les 3 interfaces ont été configurées.

> NOTE : je ne sais pas trop pourquoi mais je n'ai pas exactement le meme mappage des interfaces.


Le schéma sur le labo:

eth0 = WAN → 172.20.10.2

eth1 = LAN → 192.168.100.2

eth2 = DMZ → 192.168.200.2

Alors que j'ai:

eth0 = DMZ

eth1 = WAN

eth2 = LAN

Donc je vais adapter les commandes en conséquence.


---

Vous pouvez commencer par vérifier que le ping n'est pas possible actuellement entre les machines. Depuis votre Client\_in\_LAN, essayez de faire un ping sur le Server\_in\_DMZ (cela ne devrait pas fonctionner !) :

```bash
ping 192.168.200.3
```

---

**LIVRABLE : copié/collé de votre tentative de ping.**


``` bash

root@client_in_lan:/# ping 192.168.200.3
PING 192.168.200.3 (192.168.200.3) 56(84) bytes of data.
From 192.168.100.3 icmp_seq=1 Destination Host Unreachable
From 192.168.100.3 icmp_seq=2 Destination Host Unreachable
From 192.168.100.3 icmp_seq=3 Destination Host Unreachable
From 192.168.100.3 icmp_seq=4 Destination Host Unreachable
From 192.168.100.3 icmp_seq=5 Destination Host Unreachable
From 192.168.100.3 icmp_seq=6 Destination Host Unreachable
From 192.168.100.3 icmp_seq=7 Destination Host Unreachable
From 192.168.100.3 icmp_seq=8 Destination Host Unreachable
From 192.168.100.3 icmp_seq=9 Destination Host Unreachable
From 192.168.100.3 icmp_seq=10 Destination Host Unreachable
From 192.168.100.3 icmp_seq=11 Destination Host Unreachable
From 192.168.100.3 icmp_seq=12 Destination Host Unreachable
From 192.168.100.3 icmp_seq=13 Destination Host Unreachable
From 192.168.100.3 icmp_seq=14 Destination Host Unreachable
From 192.168.100.3 icmp_seq=15 Destination Host Unreachable
^C
--- 192.168.200.3 ping statistics ---
16 packets transmitted, 0 received, +15 errors, 100% packet loss, time 15394ms
pipe 4
root@client_in_lan:/# 


```

---

En effet, la communication entre les clients dans le LAN et les serveurs dans la DMZ doit passer à travers le Firewall. Dans certaines configurations, il est possible que le ping arrive à passer par l'interface bridge créée par Docker. **Si votre ping passe**, vous pouvez accompagner votre copié/collé du ping avec un copié/collé d'une commande traceroute qui montre que le ping ne passe pas actuellement par le Firewall mais qu'il a emprunté un autre chemin.

Il faut donc définir le Firewall comme passerelle par défaut pour le client dans le LAN et le serveur dans la DMZ.

### Configuration du client LAN

Dans un terminal de votre client, taper les commandes suivantes :

```bash
ip route del default
ip route add default via 192.168.100.2
```

### Configuration du serveur dans la DMZ

Dans un terminal de votre serveur dans DMZ, taper les commandes suivantes :

```bash
ip route del default
ip route add default via 192.168.200.2

service nginx start
service ssh start
```

Les deux dernières commandes démarrent les services Web et SSH du serveur.

La communication devrait maintenant être possible entre les deux machines à travers le Firewall. Faites un nouveau test de ping, cette fois-ci depuis le serveur vers le client :

```bash
ping 192.168.100.3
```

---

**LIVRABLES : copié/collé des routes des deux machines et de votre nouvelle tentative de ping.**


Le ping :

``` bash
root@server_in_dmz:/# ping 192.168.100.3
PING 192.168.100.3 (192.168.100.3) 56(84) bytes of data.
64 bytes from 192.168.100.3: icmp_seq=1 ttl=63 time=0.195 ms
64 bytes from 192.168.100.3: icmp_seq=2 ttl=63 time=0.072 ms
64 bytes from 192.168.100.3: icmp_seq=3 ttl=63 time=0.078 ms
64 bytes from 192.168.100.3: icmp_seq=4 ttl=63 time=0.072 ms
64 bytes from 192.168.100.3: icmp_seq=5 ttl=63 time=0.084 ms
64 bytes from 192.168.100.3: icmp_seq=6 ttl=63 time=0.060 ms
^C
--- 192.168.100.3 ping statistics ---
6 packets transmitted, 6 received, 0% packet loss, time 5104ms
rtt min/avg/max/mdev = 0.060/0.093/0.195/0.045 ms
```

Les routes :

``` bash
# Serveur
root@server_in_dmz:/# ip route
default via 192.168.200.2 dev eth0 
192.168.200.0/24 dev eth0 proto kernel scope link src 192.168.200.3 

#Client
default via 192.168.100.2 dev eth0 
192.168.100.0/24 dev eth0 proto kernel scope link src 192.168.100.3 
root@client_in_lan:/# 


```



---

La communication est maintenant possible entre les deux machines. Pourtant, si vous essayez de communiquer depuis le client ou le serveur vers internet, ça ne devrait pas encore fonctionner sans une manipulation supplémentaire au niveau du firewall ou sans un service de redirection ICMP. Vous pouvez le vérifier avec un ping depuis le client ou le serveur vers une adresse Internet.

Par exemple :

```bash
ping 8.8.8.8
```

Si votre ping passe mais que la réponse contient un _Redirect Host_, ceci indique que votre ping est passé grâce à la redirection ICMP, mais que vous n'arrivez pas encore à contacter internet à travers le Firewall. Ceci est donc aussi valable pour l'instant et accepté comme résultat.

---

**LIVRABLE : copié/collé de votre ping vers internet. Un ping qui ne passe pas ou des réponses contenant des _Redirect Host_ sont acceptés.**


Le ping est "infini", il ne passe pas
``` bash
root@client_in_lan:/# ping 8.8.8.8
PING 8.8.8.8 (8.8.8.8) 56(84) bytes of data.
^C
--- 8.8.8.8 ping statistics ---
65 packets transmitted, 0 received, 100% packet loss, time 65552ms

root@client_in_lan:/# 

```



---

### Configuration réseau du firewall

On va fournir une route vers internet à travers le firewall aux deux réseaux connectés. Pour cela, on va se servir des premières commandes `nftables` :

```bash
nft add table fw_nat
nft 'add chain fw_nat postrouting { type nat hook postrouting priority 100 ; }'
nft add rule fw_nat postrouting meta oifname "eth1" masquerade

# Note : j'utilise eth1 en conséquence de mon mappage d'interface.
```

La dernière commande `nftables` définit une règle dans le tableau NAT qui permet la redirection de ports et donc, l'accès à l'Internet pour les deux autres machines à travers l'interface eth0 qui est connectée au WAN.

b) Quelle est l'utilité de la première commande ?

---

**Réponse :** Cette commande permet de crée une table nftable appelé "fw_nat". Brièvement, une table permet d'organiser les règles de filtrage et dans ce cas les règles pour notre nat.

---

c) Quelle est l'utilité de la deuxième commande ? Expliquer chacun des paramètres.

---

**Réponse :** Cette commande crée une chaine apelée "postrouting" dans la table fw_nat. Cette chaine sera utilisé pour appliquer les règles NAT après la décision de routage, juste avant que les paquets quittent la machine

- add chain : on crée la nouvelle chaine dans une table ntables
- fw_nat : nom de la table ou l'on crée la chaine
- postrouting : nom de la chaine
- type nat : indique que cette chaine est utiliése pour le nat
- hook postrouting : indique à quel moment du traitement du paquet lea chaine est appelée -> après décision de routage
- priority 100 : a priorité indique l’ordre d’exécution de cette chaîne par rapport aux autres chaînes utilisant le même hook.


---

Vérifiez que la connexion à internet soit maintenant possible depuis les deux autres machines ou qu'elle n'utilise plus de reditection. Pas besoin d'une copie de la sortie de la commande mais assurez vous que les pings passent sans besoin de redirection de host avant de continuer.

Lancez `tcpdump` sur le firewall:

```bash
tcpdump -n -i any 
```

puis faites un ping vers internet depuis le client:

```bash
ping 8.8.8.8
```

---

**LIVRABLE : copié/collé de la sortie de tcpdump montrant un ping du client vers Internet, et la réponse correspondante.

``` bash
root@firewall:/# tcpdump -n -i any
tcpdump: data link type LINUX_SLL2
tcpdump: verbose output suppressed, use -v[v]... for full protocol decode
listening on any, link-type LINUX_SLL2 (Linux cooked v2), snapshot length 262144 bytes
09:02:35.745149 eth2  In  IP 192.168.100.3 > 8.8.8.8: ICMP echo request, id 5, seq 1, length 64
09:02:35.745172 eth1  Out IP 192.168.100.3 > 8.8.8.8: ICMP echo request, id 5, seq 1, length 64
09:02:36.760789 eth2  In  IP 192.168.100.3 > 8.8.8.8: ICMP echo request, id 5, seq 2, length 64
09:02:36.760807 eth1  Out IP 192.168.100.3 > 8.8.8.8: ICMP echo request, id 5, seq 2, length 64
09:02:37.784444 eth2  In  IP 192.168.100.3 > 8.8.8.8: ICMP echo request, id 5, seq 3, length 64
09:02:37.784457 eth1  Out IP 192.168.100.3 > 8.8.8.8: ICMP echo request, id 5, seq 3, length 64
09:02:38.808612 eth2  In  IP 192.168.100.3 > 8.8.8.8: ICMP echo request, id 5, seq 4, length 64
09:02:38.808631 eth1  Out IP 192.168.100.3 > 8.8.8.8: ICMP echo request, id 5, seq 4, length 64
09:02:39.832670 eth2  In  IP 192.168.100.3 > 8.8.8.8: ICMP echo request, id 5, seq 5, length 64
09:02:39.832688 eth1  Out IP 192.168.100.3 > 8.8.8.8: ICMP echo request, id 5, seq 5, length 64
09:02:40.856827 eth2  In  IP 192.168.100.3 > 8.8.8.8: ICMP echo request, id 5, seq 6, length 64
09:02:40.856843 eth1  Out IP 192.168.100.3 > 8.8.8.8: ICMP echo request, id 5, seq 6, length 64
09:02:40.984466 eth2  In  ARP, Request who-has 192.168.100.2 tell 192.168.100.3, length 28
09:02:40.984485 eth2  Out ARP, Reply 192.168.100.2 is-at 42:76:75:34:7a:a5, length 28



# Client :
root@client_in_lan:/# ping 8.8.8.8
PING 8.8.8.8 (8.8.8.8) 56(84) bytes of data.
64 bytes from 8.8.8.8: icmp_seq=1 ttl=114 time=13.3 ms
64 bytes from 8.8.8.8: icmp_seq=2 ttl=114 time=12.4 ms
64 bytes from 8.8.8.8: icmp_seq=3 ttl=114 time=12.9 ms
64 bytes from 8.8.8.8: icmp_seq=4 ttl=114 time=12.0 ms
64 bytes from 8.8.8.8: icmp_seq=5 ttl=114 time=12.6 ms
64 bytes from 8.8.8.8: icmp_seq=6 ttl=114 time=12.4 ms
64 bytes from 8.8.8.8: icmp_seq=7 ttl=114 time=13.8 ms
64 bytes from 8.8.8.8: icmp_seq=8 ttl=114 time=30.7 ms
64 bytes from 8.8.8.8: icmp_seq=9 ttl=114 time=15.4 ms
64 bytes from 8.8.8.8: icmp_seq=10 ttl=114 time=12.6 ms
64 bytes from 8.8.8.8: icmp_seq=11 ttl=114 time=12.7 ms
64 bytes from 8.8.8.8: icmp_seq=12 ttl=114 time=16.7 ms
64 bytes from 8.8.8.8: icmp_seq=13 ttl=114 time=13.1 ms
64 bytes from 8.8.8.8: icmp_seq=14 ttl=114 time=13.5 ms
64 bytes from 8.8.8.8: icmp_seq=15 ttl=114 time=9.25 ms
64 bytes from 8.8.8.8: icmp_seq=16 ttl=114 time=12.4 ms
64 bytes from 8.8.8.8: icmp_seq=17 ttl=114 time=15.9 ms
64 bytes from 8.8.8.8: icmp_seq=18 ttl=114 time=30.5 ms
64 bytes from 8.8.8.8: icmp_seq=19 ttl=114 time=8.22 ms
^C
--- 8.8.8.8 ping statistics ---
19 packets transmitted, 19 received, 0% packet loss, time 18029ms
rtt min/avg/max/mdev = 8.224/14.761/30.676/5.746 ms



```



---

Dans la sortie de `tcpdump`, prenez une ligne représentant un paquet ICMP, et indiquez la signification de chaque champ.

---

**Réponse :**


prenon :
``` bash
09:02:35.745149 eth2 In IP 192.168.100.3 > 8.8.8.8: ICMP echo request, id 5, seq 1, length 64
```

- 09:02:35.745149 : heure exacte
- eth2 interface capturée
- In direction du paquet -> entrant
- IP : protocol utilisé
- 192.168.100.3 : adresse ip source
- ">" : indique la direction de la comunication (source -> dest)
- 8.8.8.8 : ip dest
- ICMP echo request : type de message
- id 5 : id ICMP pour associer les requetes et les reponses d'un meme ping
- seq 1 : premet d'identifier l'ordre des paquets ping
- length 64 : taille du pquet ICMP


---

# Manipulations

## Création de règles

Une règle permet d’autoriser ou d’interdire une connexion. `nftables` met à disposition plusieurs options pour la création de ces règles. En particulier, on peut définir les politiques par défaut, des règles de filtrage pour le firewall ou des fonctionnalités de translation d’adresses (nat). **Vous devriez configurer vos politiques en premier.**

`nftables` vous permet la configuration de pare-feux avec et sans état. **Pour ce laboratoire, vous devez commencer par utiliser le mode sans état. Puis à partir de l'étape _Règles pour le protocole DNS_, vous devez utiliser le mode avec état.**

Chaque règle doit être tapée sur une ligne séparée. Référez-vous à la théorie et appuyez-vous sur des informations trouvées sur internet pour traduire votre tableau de règles de filtrage en commandes `nftables`. Les règles prennent effet immédiatement après avoir appuyé sur \<enter\>. Vous pouvez donc les tester au fur et à mesure que vous les configurez.

## Sauvegarde et récupération des règles

**Important** : Les règles de filtrage définies avec `nftables` ne sont pas persistantes (par défaut, elles sont perdues après chaque redémarrage de la machine firewall). Il existe pourtant de manières de sauvegarder votre config.

d) Faire une recherche et expliquer une méthode de rendre la config de votre firewall persistente.

---

**Réponse :** On peut par exemple exporter les règles actuelle en faisant : `nft list ruleset > /etc/nftables.conf` et activer le service : `systemctl enable nftables` qui au démarage du système va charger automatiquement le fichier `/etc/nftables.conf`

---

&rarr; Note : Puisque vous travaillez depuis un terminal natif de votre machin hôte, vous pouvez facilement copier/coller les règles dans un fichier local. Vous pouvez ensuite les utiliser pour reconfigurer votre firewall en cas de besoin.

e) Quelle commande affiche toutes les règles de filtrage en vigueur ?

---

**Réponse :** `nft list ruleset`

---

f) Quelle commande est utilisée pour effacer toutes les règles de filtrage en vigueur ?

---

**Réponse :** `nft flush ruleset`

---

g) Quelle commande est utilisée pour effacer les chaines ?

---

**Réponse :** toute les chaines d'une table : `nft flush table NOM_TABLE`, une chaine spécifique : `nft delete chain NOM_TABLE NOM_CHAINE`

---

---

## Tests des connections et exemple de l'application d'une règle

Pour chaque manipulation, il est important de **garder les règles déjà créées**. Les nouvelles règles s'ajoutent à celles qui existent déjà.

Pour commencer sur une base fonctionnelle, nous allons configurer le pare-feu pour accepter le **ping** dans certains cas. Cela va permettre de tester la connectivité du réseau.

Le but est de configurer les règles pour que le pare-feu accepte

- les ping depuis le LAN sur les machines de la DMZ,
- les ping depuis le LAN sur le WAN,

Ceci correspond a la **condition 2** du cahier des charges.

Commandes nftables :

---

```bash
LIVRABLE : Commandes nftables

# Policy de base
nft add table ip fw_filter

# Chaîne forward
nft 'add chain ip fw_filter forward { type filter hook forward priority 0; policy drop; }'

# ping LAN -> DMZ
nft add rule ip fw_filter forward iif "eth2" oif "eth0" ip saddr 192.168.100.3 ip daddr 192.168.200.3 icmp type echo-request accept

# réponse ping DMZ -> LAN
nft add rule ip fw_filter forward iif "eth0" oif "eth2" ip saddr 192.168.200.3 ip daddr 192.168.100.3 icmp type echo-reply accept

# ping LAN -> WAN
nft add rule ip fw_filter forward iif "eth2" oif "eth1" ip saddr 192.168.100.3 icmp type echo-request accept

# réponse ping WAN -> LAN
nft add rule ip fw_filter forward iif "eth1" oif "eth2" ip daddr 192.168.100.3 icmp type echo-reply accept

```

---

### Questions

h) Afin de tester la connexion entre le client (Client_in_LAN) et le WAN, tapez la commande suivante depuis le client :

```bash
ping 8.8.8.8
```

Faire un copié/collé du ping. (voir plus bas dans livrable)

Vérifiez aussi la route entre votre client et le service `8.8.8.8`. Elle devrait partir de votre client et traverser votre Firewall :

```bash
traceroute -I 8.8.8.8
```

---
**LIVRABLE : copié/collé du traceroute et de votre ping vers l'Internet. Il ne devrait pas y avoir des _Redirect Host_ dans les réponses au ping !**


```
# ping
PING 8.8.8.8 (8.8.8.8) 56(84) bytes of data.
64 bytes from 8.8.8.8: icmp_seq=1 ttl=114 time=13.2 ms
64 bytes from 8.8.8.8: icmp_seq=2 ttl=114 time=12.6 ms
64 bytes from 8.8.8.8: icmp_seq=3 ttl=114 time=13.5 ms
^C
--- 8.8.8.8 ping statistics ---
3 packets transmitted, 3 received, 0% packet loss, time 2001ms
rtt min/avg/max/mdev = 12.583/13.086/13.512/0.383 ms
root@client_in_lan:/# 


# traceroot
root@client_in_lan:/# traceroute -I 8.8.8.8
traceroute to 8.8.8.8 (8.8.8.8), 30 hops max, 60 byte packets
 1  192.168.100.2 (192.168.100.2)  0.074 ms  0.013 ms  0.011 ms
 2  * * *
 3  * * *
 4  * * *
 5  * * *
 6  * * *
 7  * * *
 8  * * *
 9  * * *
10  * * *
11  8.8.8.8 (8.8.8.8)  11.474 ms  11.456 ms  11.437 ms
root@client_in_lan:/# 


```


---

i) Analysez le résultat de la commande traceroute. Que se passe-t-il lors du premier saut ?

---

**Réponse :** Lors du premier saut, le paquet est envoyé à la passerele par défault du réseau local -> 192.168.100.2

---

j) Testez ensuite toutes les règles, depuis le Client_in_LAN puis depuis le serveur Web (Server_in_DMZ) et remplir le tableau suivant :


> NOTE IMPORTANTE : de ce que je comprends, on n'a pas encore implémenté toute les policy surtout la "interdiction par défault". Donc je remplis le tableau en conséquence.


| De Client\_in\_LAN à | OK/KO | Commentaires et explications                              |
| :---                 |:-----:|:----------------------------------------------------------|
| Interface DMZ du FW  |  OK   | Pas encore de règle sur l'input alors lw firewall réponse |
| Interface LAN du FW  |  OK   | Pas encore de règle sur l'input alors lw firewall réponse |
| Serveur DMZ          |  OK   | Autorisé par la règle ICMP LAN → DMZ echo-request et la règle DMZ → LAN echo-reply.                                                          |
| Serveur WAN          |  OK   | Autorisé par la règle ICMP LAN → WAN echo-request et WAN → LAN echo-reply                                                          |

| De Server\_in\_DMZ à | OK/KO | Commentaires et explications                                                   |
| :---                 |:-----:|:-------------------------------------------------------------------------------|
| Interface DMZ du FW  |  OK   | Le trafic vers le firewall lui-même passe par input, qui n’est pas filtré ici. |
| Interface LAN du FW  |  OK   | Meme raison que au dessus                                                      |
| Client LAN           |  KO   | Interdit par les règles du firewall : seule la communication LAN → DMZ         |
| Serveur WAN          |  KO   | Aucune règle n’autorise ICMP DMZ → WAN, et la policy drop de la chaîne forward bloque donc le trafic.                                                                               |

## Règles pour le protocole DNS

k) Si un ping est effectué sur un serveur externe en utilisant en argument un nom DNS, le client ne pourra pas le résoudre. Le démontrer à l'aide d'un copié/collé, par exemple avec la commande suivante :

```bash
ping www.google.com
```

- Faire un copié/collé du ping.

---

**LIVRABLE : copié/collé de votre ping.**

```
root@client_in_lan:/# ping www.google.com
ping: www.google.com: Temporary failure in name resolution
root@client_in_lan:/# 

```

---

- Créer et appliquer la règle adéquate pour que la **condition 1 du cahier des charges** soit respectée.

Commandes nftables :

---

```bash
LIVRABLE : Commandes nftables

nft add rule ip fw_filter forward ct state established,related accept

nft add rule ip fw_filter forward iif "eth2" oif "eth1" udp dport 53 ct state new accept
nft add rule ip fw_filter forward iif "eth2" oif "eth1" tcp dport 53 ct state new accept

```

---

l) Tester en réitérant la commande ping sur le serveur de test (Google ou autre) :

---

**LIVRABLE : copié/collé de votre ping.**

```
root@client_in_lan:/# ping www.google.com
PING www.google.com (192.178.170.104) 56(84) bytes of data.
64 bytes from ii-in-f104.1e100.net (192.178.170.104): icmp_seq=1 ttl=110 time=9.22 ms
64 bytes from ii-in-f104.1e100.net (192.178.170.104): icmp_seq=2 ttl=110 time=115 ms
64 bytes from ii-in-f104.1e100.net (192.178.170.104): icmp_seq=3 ttl=110 time=7.78 ms
64 bytes from ii-in-f104.1e100.net (192.178.170.104): icmp_seq=4 ttl=110 time=13.3 ms
64 bytes from ii-in-f104.1e100.net (192.178.170.104): icmp_seq=5 ttl=110 time=13.3 ms
^C
--- www.google.com ping statistics ---
5 packets transmitted, 5 received, 0% packet loss, time 4006ms
rtt min/avg/max/mdev = 7.779/31.807/115.409/41.858 ms
root@client_in_lan:/# 


```

---

m) Remarques (sur le message du premier ping)?

---
**Réponse**

**LIVRABLE : Votre réponse ici...** :

Dans le premier ping, on voit : "ping: www.google.com: Temporary failure in name resolution" ce qui indique que nous n'arrivons pas à résoudre le nom de domaine.

Dans le deuxième ping, on voit la résolution du nom de domaine www.google.com en 192.178.170.104 

---

## Règles pour les protocoles HTTP et HTTPS

Créer et appliquer les règles adéquates pour que les **conditions 3 et 4 du cahier des charges** soient respectées. Tester que les règles soient fonctionnelles en utilisant wget depuis le Client\_in\_LAN pour télécharger une ressource depuis un site Web de votre choix (sur le WAN). Par exemple :

```bash
curl https://srx-lab2.fledg.re/
```

- Créer et appliquer les règles adéquates avec des commandes nftables.

Commandes nftables :

---

```bash
LIVRABLE : Commandes nftables

nft add rule ip fw_filter forward iif "eth2" oif "eth1" ip saddr 192.168.100.3 tcp dport 80 ct state new accept
nft add rule ip fw_filter forward iif "eth2" oif "eth1" ip saddr 192.168.100.3 tcp dport 8080 ct state new accept
nft add rule ip fw_filter forward iif "eth2" oif "eth1" ip saddr 192.168.100.3 tcp dport 443 ct state new accept

```

---

- Créer et appliquer les règles adéquates avec des commandes nftables pour que la **condition 5 du cahier des charges** soit respectée.

Commandes nftables :

---

```bash
LIVRABLE : Commandes nftables

nft add rule ip fw_filter forward iif "eth1" oif "eth0" ip daddr 192.168.200.3 tcp dport 80 ct state new accept
nft add rule ip fw_filter forward iif "eth2" oif "eth0" ip daddr 192.168.200.3 tcp dport 80 ct state new accept

```

---

n) Tester l’accès à ce serveur depuis le LAN utilisant utilisant wget (ne pas oublier les copiés/collés des sorties de commande).

---

**LIVRABLE : copiés/collés**

``` bash

# HTTPS
root@client_in_lan:/# curl https://srx-lab2.fledg.re/
404 page not found
root@client_in_lan:/# curl https://example.com/      
<!doctype html><html lang="en"><head><title>Example Domain</title><meta name="viewport" content="width=device-width, initial-scale=1"><style>body{background:#eee;width:60vw;margin:15vh auto;font-family:system-ui,sans-serif}h1{font-size:1.5em}div{opacity:0.8}a:link,a:visited{color:#348}</style></head><body><div><h1>Example Domain</h1><p>This domain is for use in documentation examples without needing permission. Avoid use in operations.</p><p><a href="https://iana.org/domains/example">Learn more</a></p></div></body></html>
root@client_in_lan:/# 


#HTTP
root@client_in_lan:/# wget http://192.168.200.3
--2026-03-16 10:41:45--  http://192.168.200.3/
Connecting to 192.168.200.3:80... connected.
HTTP request sent, awaiting response... 200 OK
Length: 612 [text/html]
Saving to: 'index.html'

index.html                                    100%[=================================================================================================>]     612  --.-KB/s    in 0s      

2026-03-16 10:41:45 (107 MB/s) - 'index.html' saved [612/612]

root@client_in_lan:/# 


# forcer le port 8080

root@client_in_lan:/# curl http://example.com:8080
^C
root@client_in_lan:/# curl -v http://example.com:8080
*   Trying 104.18.27.120:8080...
* Connected to example.com (104.18.27.120) port 8080 (#0)
> GET / HTTP/1.1
> Host: example.com:8080
> User-Agent: curl/7.81.0
> Accept: */*
> 

Je n'ai pas de connexion avec  http://example.com surement parce qu'il n'ecoute pas ce port particulier


```

---

## Règles pour le protocole ssh

o) Créer et appliquer la règle adéquate pour que les <b>conditions 6 et 7 du cahier des charges</b> soient respectées.

Commandes nftables :

---

```bash
LIVRABLE : Commandes nftables

nft add rule ip fw_filter forward iif "eth2" oif "eth0" ip saddr 192.168.100.3 ip daddr 192.168.200.3 tcp dport 22 ct state new accept
nft 'add chain ip fw_filter input { type filter hook input priority 0; policy drop; }'
nft add rule ip fw_filter input ct state established,related accept
nft add rule ip fw_filter input iif "lo" accept
nft add rule ip fw_filter input iif "eth2" ip saddr 192.168.100.3 tcp dport 22 ct state new accept

```

---

Depuis le client dans le LAN, tester l’accès avec la commande suivante :

```bash
ssh 192.168.200.3

```

---

**LIVRABLE : copié/collé de votre connexion ssh.**


``` bash

# DMZ

root@client_in_lan:/# ssh 192.168.200.3
Welcome to Ubuntu 22.04.5 LTS (GNU/Linux 6.17.0-14-generic x86_64)

 * Documentation:  https://help.ubuntu.com
 * Management:     https://landscape.canonical.com
 * Support:        https://ubuntu.com/pro

This system has been minimized by removing packages and content that are
not required on a system that users do not log into.

To restore this content, you can run the 'unminimize' command.
Last login: Mon Mar 16 10:46:35 2026 from 192.168.100.3
root@server_in_dmz:~# 



# Au firewall

root@client_in_lan:/# ssh 192.168.100.2
Welcome to Ubuntu 22.04.5 LTS (GNU/Linux 6.17.0-14-generic x86_64)

 * Documentation:  https://help.ubuntu.com
 * Management:     https://landscape.canonical.com
 * Support:        https://ubuntu.com/pro

This system has been minimized by removing packages and content that are
not required on a system that users do not log into.

To restore this content, you can run the 'unminimize' command.
Last login: Mon Mar 16 11:13:26 2026 from 192.168.100.3
root@firewall:~# 


```



---

p) Expliquer l'utilité de <b>ssh</b> sur un serveur.
Bonus: expliquez comment les trois machines se font confiance pour les connections ssh.

---
**Réponse**

**LIVRABLE : Votre réponse ici...**

SSH (Secure Shell) permet d’accéder à distance à un serveur de manière sécurisée.
Il permet d’exécuter des commandes, administrer le système, transférer des fichiers et gérer les services du serveur via une connexion chiffrée.


Bonus : Les machines se font confiance grâce au mécanisme de clés d’hôte SSH. Lors de la première connexion, la clé publique du serveur est enregistrée dans le fichier known_hosts du client. Lors des connexions suivantes, cette clé est vérifiée pour s’assurer que l’on communique bien avec le bon serveur.


---

q) En général, à quoi faut-il particulièrement faire attention lors de l'écriture des règles du pare-feu pour ce type de connexion ?

---
**Réponse**

**LIVRABLE : Votre réponse ici...**

Lors de l’écriture des règles pour SSH, il est important de restreindre l’accès uniquement aux machines autorisées.
Il faut éviter d’ouvrir le port 22 à tout Internet. Donc dans ce labo on ouvre uniquement à la machine "client_in_lan"



---

## Règles finales

A présent, vous devriez avoir le matériel nécessaire afin de reproduire la table de filtrage que vous avez conçue au début de ce laboratoire.

r) Insérer le copié/collé avec toutes vos règles nftables

---

**LIVRABLE : copié/collé avec toutes vos règles.**



```
root@firewall:/# nft list ruleset
table ip fw_nat {
	chain postrouting {
		type nat hook postrouting priority srcnat; policy accept;
		oifname "eth1" masquerade
	}
}
table ip fw_filter {
	chain forward {
		type filter hook forward priority filter; policy drop;
		iif "eth2" oif "eth0" ip saddr 192.168.100.3 ip daddr 192.168.200.3 icmp type echo-request accept
		iif "eth0" oif "eth2" ip saddr 192.168.200.3 ip daddr 192.168.100.3 icmp type echo-reply accept
		iif "eth2" oif "eth1" ip saddr 192.168.100.3 icmp type echo-request accept
		iif "eth1" oif "eth2" ip daddr 192.168.100.3 icmp type echo-reply accept
		ct state established,related accept
		iif "eth2" oif "eth1" ip saddr 192.168.100.3 udp dport 53 ct state new accept
		iif "eth2" oif "eth1" ip saddr 192.168.100.3 tcp dport 53 ct state new accept
		iif "eth2" oif "eth1" ip saddr 192.168.100.3 tcp dport 80 ct state new accept
		iif "eth2" oif "eth1" ip saddr 192.168.100.3 tcp dport 8080 ct state new accept
		iif "eth2" oif "eth1" ip saddr 192.168.100.3 tcp dport 443 ct state new accept
		iif "eth1" oif "eth0" ip daddr 192.168.200.3 tcp dport 80 ct state new accept
		iif "eth2" oif "eth0" ip daddr 192.168.200.3 tcp dport 80 ct state new accept
		iif "eth2" oif "eth0" ip saddr 192.168.100.3 ip daddr 192.168.200.3 tcp dport 22 ct state new accept
	}

	chain input {
		type filter hook input priority filter; policy drop;
		iif "eth2" ip saddr 192.168.100.3 tcp dport 22 ct state new accept
		iif "eth2" ip saddr 192.168.100.3 icmp type echo-request accept
		ct state established,related accept
		iif "lo" accept
	}
}

```

---
