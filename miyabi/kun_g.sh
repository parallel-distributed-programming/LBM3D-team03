#!/bin/bash
#PBS -l select=1
#PBS -l walltime=14:00
#PBS -W group_list=gt81
#PBS -q lecture-g
#PBS -j oe
#PBS -N lbm3d_kun

# figure case (448 x 192 x 192, Re 1000, 60000 steps, 120 frames) on one GH200
cd "${PBS_O_WORKDIR}"
hostname
../build/lbm3d ../data/kun.txt 120 -gpu -out=kun_out
du -sh kun_out
