# TD1 — PPCS (MYCHP341) : bande passante MPI, Python vs C

**Étudiant :** Yahdhih ABDEL WEDOUD — M2 CHPS, UVSQ
**Cours :** Paradigmes de Programmation pour le Calcul Scientifique — J.-M. Batto (CM1, 27/11/2026)
**Question posée (CM1, diapo 63) :** *comment comparer des benchmarks en Python et en C ?*

## 1. Méthode

- **Environnement :** image Docker `jmbatto/m2chps-mpi41` (OpenMPI 4.1, mpi4py, Python 3.13 dans `/opt/venv`), 2 conteneurs `mpihead` et `mpinode`.
  Mon Mac (Apple Silicon) ne peut pas exécuter cette image amd64 : j'ai utilisé un **GitHub Codespace** (4 vCPU, 16 Go) avec Docker.
- **Réseau :** le `docker-compose.yml` du CM1 utilise un réseau *overlay* Swarm ; sur un seul hôte, je l'ai remplacé par un réseau *bridge* `10.0.1.0/24` (voir `docker-compose.yml`). Les clés SSH sont générées dans le Codespace (`.devcontainer/setup.sh`) et ne sont pas dans le dépôt.
- **Benchmark Python :** `mpi4py_benchmarks/osu_bw.py` (fourni dans l'image).
- **Benchmark C :** OSU Micro-Benchmarks 7.3 (`wget` depuis mvapich.cse.ohio-state.edu), compilé avec `mpicc` dans l'espace partagé `/usr/local/var/mpishare`, test `c/mpi/pt2pt/standard/osu_bw`.
- **Les deux tests mesurent la même chose :** bande passante point à point (rang 0 → rang 1, fenêtre de messages non bloquants), même commande de lancement :

```bash
mpirun --mca orte_base_help_aggregate 0 --mca btl_tcp_if_include 10.0.1.0/24 \
       -n 2 -host mpihead,mpinode <programme>
```

- **3 exécutions** de chaque version, alternées (C, Python, C, Python…). Le tableau donne la **moyenne** ; les sorties brutes sont dans `resultats/`.

## 2. Résultats

| Taille (octets) | Python mpi4py (Mo/s) | C OSU (Mo/s) | Ratio C/Python |
|---:|---:|---:|---:|
| 1 | 0.06 | 0.07 | 1.17 |
| 2 | 0.13 | 0.15 | 1.15 |
| 4 | 0.25 | 0.29 | 1.17 |
| 8 | 0.50 | 0.59 | 1.18 |
| 16 | 1.01 | 1.17 | 1.17 |
| 32 | 2.01 | 2.35 | 1.17 |
| 64 | 4.02 | 4.70 | 1.17 |
| 128 | 8.01 | 9.39 | 1.17 |
| 256 | 12.62 | 13.80 | 1.09 |
| 512 | 29.73 | 27.46 | 0.92 |
| 1024 | 49.63 | 54.33 | 1.09 |
| 2048 | 81.33 | 82.41 | 1.01 |
| 4096 | 145.57 | 155.57 | 1.07 |
| 8192 | 417.10 | 495.47 | 1.19 |
| 16384 | 731.33 | 902.96 | 1.23 |
| 32768 | 1052.61 | 1109.84 | 1.05 |
| 65536 | 883.08 | 920.77 | 1.04 |
| 131072 | 1356.90 | 1449.16 | 1.07 |
| 262144 | 1487.73 | 1684.73 | 1.13 |
| 524288 | 1797.76 | 1781.38 | 0.99 |
| 1048576 | 2006.03 | 2172.16 | 1.08 |
| 2097152 | 2095.32 | 2307.33 | 1.10 |
| 4194304 | 2528.79 | 2533.44 | 1.00 |

Ratio > 1 : la version C est plus rapide.

## 3. Interprétation

1. **Le C est légèrement plus rapide, mais l'écart est faible** : de 0 à 23 % selon la taille (moyenne ≈ 10 %). Python n'est pas « 10 fois plus lent » ici.
2. **Pourquoi l'écart est faible :** `mpi4py` est une fine couche au-dessus de la **même bibliothèque MPI en C**. Avec des tampons NumPy, les données ne sont pas copiées par l'interpréteur : Python ajoute seulement un **coût fixe par appel** (appel de fonction, vérification des arguments).
3. **Petits messages (1 o → 4 Ko) :** le débit est très faible pour les deux versions, car il est limité par la **latence** de chaque message (pile TCP entre deux conteneurs). Le surcoût Python par appel y est visible (≈ +17 % pour le C).
4. **Gros messages (≥ 256 Ko) :** le temps de transfert domine, le coût fixe de Python devient négligeable : les deux versions convergent vers ≈ 2,5 Go/s (ratio ≈ 1,00 à 4 Mo). Ici le **goulot d'étranglement est le transport** (TCP + copie mémoire entre conteneurs), pas le langage.
5. **Creux à 64 Ko pour les deux versions :** il vient de MPI (passage du protocole *eager* au protocole *rendez-vous* dans le transport TCP), pas du langage — preuve que les deux versions utilisent la même couche.
6. **Limites de la mesure :**
   - les deux conteneurs tournent **sur la même machine** : ce n'est pas un vrai réseau ;
   - machine virtuelle partagée (Codespace) : la variabilité est réelle (ex. C à 4 Mo : 2381 à 2732 Mo/s selon l'exécution), donc les écarts < 10 % sur les gros messages ne sont **pas significatifs** ;
   - 3 exécutions seulement.
7. **Conclusion :** pour comparer Python et C, il faut comparer **le même algorithme, la même bibliothèque MPI et la même commande de lancement**, sur plusieurs exécutions. Dans ces conditions, le langage pèse surtout sur la **latence des petits messages** ; pour les gros transferts, mpi4py atteint les performances du C.

## 4. Utilisation de l'IA (trace demandée au CM1)

- **LLM utilisé :** Claude (Anthropic), modèle Claude Opus 5.5, via Claude Code (agent qui exécute les commandes).
- **Ce que l'IA a fait :** préparation du Codespace et du compose, lancement des conteneurs, compilation d'OSU, exécution des mesures, calcul des moyennes, première rédaction de ce rapport.
- **Ce que j'ai fait / vérifié :**
  - j'ai suivi et validé chaque étape au fur et à mesure (choix du Codespace, création du dépôt, lancement des mesures, rédaction) ;
  - j'ai relu ce rapport et ce que l'IA a produit (commandes, tableau, interprétation) ;
  - j'ai relancé moi-même les commandes de mesure pour vérifier l'exactitude des résultats.
- **Prompts utilisés (résumés) :**
  1. « Regarde le TP, fais-moi un débrief rapide : ce que je dois faire, comment le faire, et comment récupérer et lancer Docker. »
  2. « Crée un dépôt privé TD1 et ouvre un Codespace pour faire les mesures. »
  3. « Rédige le README du rapport avec le tableau et l'interprétation. »

- **Démarche suivie par l'agent IA (ses propres étapes et commandes) :**
  1. *Comprendre le TP* : lecture des diapos 56-67 du CM1 (`pdftotext`, rendu des pages en image) → objectif : comparer `osu_bw` en C et `osu_bw.py` (mpi4py).
  2. *Choisir l'environnement* : vérification sur Docker Hub que `jmbatto/m2chps-mpi41` n'existe qu'en **amd64** → impossible sur Mac Apple Silicon → GitHub Codespace.
  3. *Créer le Codespace* :
     `gh repo create TD1 --private --source . --push` puis
     `gh codespace create -R Yahdhih/TD1 -m standardLinux32gb` (4 cœurs).
     1er essai en échec (la *feature* `docker-in-docker` ne s'installait pas, Codespace en mode *recovery*, diagnostiqué avec `gh codespace logs`) → passage à l'image `mcr.microsoft.com/devcontainers/universal:2` qui contient déjà Docker.
  4. *Adapter le compose du CM1* : réseau overlay Swarm remplacé par un réseau bridge `10.0.1.0/24` (même sous-réseau que la commande `mpirun` du cours), clés SSH générées dans le Codespace (`ssh-keygen`).
  5. *Lancer le cluster* : `docker compose up -d` puis `docker exec m2chps-mpi41-mpihead-1 …` pour repérer `mpirun`, `/opt/venv/bin/python3` et `~/mpi4py_benchmarks/osu_bw.py`.
  6. *Version C* : dans l'espace partagé `/usr/local/var/mpishare` : `wget` OSU 7.3, `./configure CC=mpicc CXX=mpicxx`, `make -C c/mpi/pt2pt`.
  7. *Mesures* : boucle de 3 exécutions alternées C / Python avec la même commande `mpirun … -n 2 -host mpihead,mpinode`, sorties enregistrées dans `resultats/`.
  8. *Analyse* : petit script Python qui lit les 6 fichiers, calcule la moyenne par taille et le ratio C/Python → `resultats/tableau.md` ; examen de la dispersion (ex. C à 4 Mo : 2381 → 2732 Mo/s) pour juger ce qui est significatif.
  9. *Rapport et rendu* : rédaction de ce README, arrêt du Codespace (`gh codespace stop`), push sur GitHub et sur la forge.

## 5. Reproduire

```bash
# dans le Codespace du dépôt
docker compose up -d
docker exec -it m2chps-mpi41-mpihead-1 bash
cd /usr/local/var/mpishare
wget https://mvapich.cse.ohio-state.edu/download/mvapich/osu-micro-benchmarks-7.3.tar.gz
tar xzf osu-micro-benchmarks-7.3.tar.gz && cd osu-micro-benchmarks-7.3
./configure CC=mpicc CXX=mpicxx && make -C c/mpi/pt2pt
# puis les deux mpirun ci-dessus (osu_bw C et ~/mpi4py_benchmarks/osu_bw.py)
```
