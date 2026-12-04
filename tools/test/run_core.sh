#!/bin/sh
# Vergleich: ./run_core.sh <Datei>  (Speicheradressen werden ausgeblendet)
lua5.1 test_core.lua "$1" 2>&1 | sed 's/0x[0-9a-f]*/ADDR/g'
