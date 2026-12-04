#!/bin/bash
#PBS -l select=1
#PBS -l walltime=14:00
#PBS -W group_list=gt81
#PBS -q lecture-g
#PBS -j oe
#PBS -N lbm3d_bench

# GH200 node: GPU benchmarks, GPU validation, CPU (Grace, 72 cores) thread scaling
cd "${PBS_O_WORKDIR}"
R=..
echo "== node"; hostname; nvidia-smi --query-gpu=name,memory.total,clocks.max.sm,clocks.max.mem --format=csv,noheader; lscpu | grep -E "Model name|^CPU\(s\)"
echo "== GPU benchmarks"
for c in b128 b256 b512; do $R/build/lbm3d $c.txt 0 -gpu | grep -E "lattice|memory|time loop"; done
echo "== GPU validation"
mkdir -p out_q2d
$R/build/lbm3d $R/data/cavity_q2d_re100.txt 4 -periodic-z -gpu -out=out_q2d | tail -1
python3 $R/scripts/check_cavity.py out_q2d | grep largest
$R/build/lbm3d $R/data/cylinder_re20.txt 8 -periodic-z -no-vtk -gpu | tail -2
echo "== CPU scaling 256^3, 50 steps"
export OMP_PLACES=cores OMP_PROC_BIND=close
for b in build build_gcc; do
  for t in 1 2 4 8 16 32 64 72; do
    echo -n "$b threads $t: "; $R/$b/lbm3d c256.txt 0 -threads=$t | grep "time loop"
  done
done
