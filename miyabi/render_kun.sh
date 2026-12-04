#!/bin/bash
#PBS -l select=1
#PBS -l walltime=14:00
#PBS -W group_list=gt81
#PBS -q lecture-mig
#PBS -j oe
#PBS -N lbm3d_render

# bird s-eye GIF of the figure case (CPU only, numpy + scipy + Pillow from the python module)
cd "${PBS_O_WORKDIR}"
module load python/3.11.15
python3 ../scripts/render3D.py kun_out --yslice 24 --zslice-from 150 --azim 40 --elev 28 \
        --px 1.6 --fps 14 -o kun_flow_miyabi.gif --still kun_last_miyabi.png | tail -2
