#!/usr/bin/env bash
# Génère les clés SSH du cluster (jamais commitées : ssh/ est dans .gitignore)
set -e
cd "$(dirname "$0")/.."
mkdir -p ssh
[ -f ssh/id_rsa.mpi ] || ssh-keygen -t rsa -b 4096 -f ./ssh/id_rsa.mpi -q -N ""
