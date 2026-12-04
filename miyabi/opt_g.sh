#!/bin/bash
#PBS -l select=1
#PBS -l walltime=14:00
#PBS -W group_list=gt81
#PBS -q lecture-g
#PBS -j oe
#PBS -N lbm3d_opt

# bottleneck ablation, before/after of the two optimisations, and the 72-core grid sweep (3 runs each)
cd "${PBS_O_WORKDIR}"
R=..
export OMP_PLACES=cores OMP_PROC_BIND=close
hostname
echo "== ablation and optimisation, 128^3 cavity, 300 steps"
for v in base nocoll nostream opt; do
  for r in 1 2 3; do echo -n "$v cpu72 run $r: "; $R/build_$v/lbm3d t128.txt 0 -threads=72 | grep "time loop"; done
  echo -n "$v cpu1: "; $R/build_$v/lbm3d t128.txt 0 -threads=1 | grep "time loop"
  for r in 1 2 3; do echo -n "$v gpu256 run $r: "; $R/build_$v/lbm3d sg256.txt 0 -gpu | grep "time loop"; done
done
for r in 2 3; do for v in base opt; do echo -n "$v cpu1 run $r: "; $R/build_$v/lbm3d t128.txt 0 -threads=1 | grep "time loop"; done; done
echo "== 72-core grid sweep"
for v in base opt; do for n in 128 192 256 320 384 512; do for r in 1 2 3; do
  echo -n "$v sweep $n run $r: "; $R/build_$v/lbm3d sc$n.txt 0 -threads=72 | grep "time loop"
done; done; done
