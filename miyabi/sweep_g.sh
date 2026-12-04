#!/bin/bash
#PBS -l select=1
#PBS -l walltime=14:00
#PBS -W group_list=gt81
#PBS -q lecture-g
#PBS -j oe
#PBS -N lbm3d_sweep

# grid sweep on one GH200 node: GPU (3 runs each) and all 72 Grace cores at the same grids,
# plus OpenMP thread scaling on the 128^3 cavity (300 steps)
cd "${PBS_O_WORKDIR}"
B=../build/lbm3d
export OMP_PLACES=cores OMP_PROC_BIND=close
hostname
for n in 128 192 256 320 384 512; do
  for r in 1 2 3; do echo -n "GPU $n run $r: "; $B sg$n.txt 0 -gpu | grep -E "time loop"; done
  echo -n "CPU72 $n: "; $B sc$n.txt 0 -threads=72 | grep -E "time loop"
  $B sg$n.txt 0 -gpu | grep -E "memory"
done
for t in 1 2 4 8 16 32 48 64 72; do echo -n "T128 threads $t: "; $B t128.txt 0 -threads=$t | grep "time loop"; done
