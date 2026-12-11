#!/bin/bash
code=$1; sec=$2; SP=/private/tmp/claude-504/-Users-jverzani-julia-SymJOSR-jl/48647600-a2e4-4637-8613-502ad19e1c5a/scratchpad
case $code in main) dir=$SP/base17;; cplx) dir=$SP/wcplx;; tred) dir=$SP/wtred;; back) dir=$SP/wback;; A) dir=$SP/wbackA;; B) dir=$SP/wbackB;; recip) dir=$SP/wrecip2;; inert) dir=$SP/winert;; simp) dir=$SP/wsimp;; euler) dir=$SP/weuler;; esac
cd $dir; export LIMIT=5
julia +1.13.4 --heap-size-hint=4G --project $SP/runpicks2.jl $SP/picks.tsv "$sec" $SP/w27/${code}_$sec.tsv > $SP/w27/${code}_$sec.log 2>&1
