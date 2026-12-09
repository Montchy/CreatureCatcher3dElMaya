# Creature Catcher 

## 1. General World Structure

### 1.1 World(s)

#### 1.1.1 Over world 

#### 1.1.2 Housing World

##### 1.1.2.1 Housing Server 

##### 1.1.2.2 InHouse (eigene Szene pro Spieler)

## 2. System Architecture

### 2.1 Database 

### 2.2 Networking (Client)

### 2.3 Server 

### 2.4 Admin Dashboard

### 2.5 Accounting 

## 3. Overall Systems (Outside programming)

### 3.1 Grundlage

#### 3.1.1 Godot 4

Die Engine auf der wir unser Projekt verwirklichen. Kann auch am Handy installiert werden! 

Ist komplett Open Source und man kann alles kommerziell ohne Angaben verwenden - auch nicht wenn man ein viral gehendes Spiel veröffentlicht hat.

#### 3.1.2 Docker + Docker Compose

Eines der wichtigsten Systeme für unser Projekt, darüber können wir die Server starten / konfigurieren und das backend isoliert in Betrieb nehmen.

Docker Compose hilft beim hosten mehrere Container gleichzeitig.

(Für besseres Verständnis von Docker, diese Begriffe anschauen: Container, Image, Blueprint)

#### 3.1.3 Git + GitHub + GitLFS

Git - Versions Verwaltung
GitHub - Gemeinsame Repositories

https://github.com/Montchy/CreatureCatcher3dElMaya

GitLFS - Versionsverwaltung mit größeren Grafik/Audio Files

### 3.2 Backend 

#### 3.2.1 Nakama - Accounting 

#### 3.2.2 PostgesSQL - DB

Die Zentrale Datenbank die Sachen wie Accounts, Inventaren oder Spielständen

#### 3.2.3 DBeaver - DB Überwachung

Visualisieren der Werte von der Datenbank - und auch verwalten (keine Ahnung wie viel man damit machen kann 🤷‍♀️)

#### 3.2.4 Postman/Bruno 

### 3.3 Server 

#### 3.3.1 Godot Headless

Dedizierte Spielserver ohne grafische Oberfläche

#### 3.3.2 ENet

Echtzeit Kommunikation (?) 

#### 3.3.3 Caddy / React (?)

Für Backend und Weboberfläche 

#### 3.3.4 Portainer (Opt)

Docker visualisierung 

### 3.4 Monitoring und Testing 

#### 3.4.1 Grafana

Grafische Übersicht über Server Auslastung 

#### 3.4.2 Prometheus 

Erfassung von Server Metriken

#### 3.4.3 Wireshark

Analyse Netzwerk - Kommunikation (das hab ich schon mal verwendet sogar oha (+ ich hasse es von ganzem Herzen <3))
 
#### 3.4.4 GUT 

Automatisierte Tests für Godot (Ur geil weil wir einfach immer testen und ausgeben werden ob man sich verbinden kann)

#### 3.4.5 GitHub Actions 

Hier werden die Automatisierten Tests noch weiter Automatisiert (ich weine gleich)

#### 3.4.6 pg_dump 

Backup von den Datenbanken (und jetzt wenn wer sagt ist useless - wir implantieren es trotzdem und irgendwann sag ich dann “hab ich doch gesagt das wir das brauchen ;)”, nein ohne Spaß wichtig








