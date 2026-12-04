#!/bin/bash
#PBS -l select=1
#PBS -l walltime=14:00
#PBS -W group_list=gt81
#PBS -q lecture-g
#PBS -j oe
#PBS -N lbm3d_final

# every number of the presentation, from one node in one job (CPU speed differs between nodes)
cd "${PBS_O_WORKDIR}"
R=..
export OMP_PLACES=cores OMP_PROC_BIND=close
echo "node $(hostname)"
echo "== thread scaling, baseline, 128^3, 300 steps"
for t in 1 2 4 8 16 32 48 64 72; do echo -n "scale $t: "; $R/build_base/lbm3d t128.txt 0 -threads=$t | grep "time loop"; done
echo "== grid sweep, baseline: GPU and 72 cores (3 runs each)"
for n in 128 192 256 320 384 512; do for r in 1 2 3; do
  echo -n "gpu $n run $r: "; $R/build_base/lbm3d sg$n.txt 0 -gpu | grep "time loop"
  echo -n "cpu72 $n run $r: "; $R/build_base/lbm3d sc$n.txt 0 -threads=72 | grep "time loop"
done; done
echo "== ablation (baseline variants) and optimisation, 128^3, 300 steps"
for v in base nocoll nostream opt; do
  for r in 1 2 3; do echo -n "$v cpu72 run $r: "; $R/build_$v/lbm3d t128.txt 0 -threads=72 | grep "time loop"; done
  for r in 1 2 3; do echo -n "$v gpu128 run $r: "; $R/build_$v/lbm3d sg128.txt 0 -gpu | grep "time loop"; done
done
for v in base opt; do echo -n "$v cpu1: "; $R/build_$v/lbm3d t128.txt 0 -threads=1 | grep "time loop"; done
