# GPU 3D Lattice Boltzmann Flow Past Arbitrary Shapes

三维格子 Boltzmann（D3Q19 + TRT）流动求解器，带串行 / OpenMP / CUDA 三种后端，可以把任意封闭三角网格模型体素化后计算绕流。

本项目是在开源二维求解器 [AndreaTorti-01/Lattice-Boltzmann-Method](https://github.com/AndreaTorti-01/Lattice-Boltzmann-Method)
（D2Q9，作者 Andrea Torti、Martina Raffaelli、Marco Cioci）的基础上扩展到三维的。本仓库只包含三维部分，
不含也不依赖原二维代码；下文“和二维版本的对应关系”一节说明了两者的异同。

![sphere](docs/sphere_re300.png)

## 和二维版本的对应关系

| | 二维（原项目） | 三维（本仓库） |
|---|---|---|
| 速度模型 | D2Q9 | D3Q19 |
| 碰撞模型 | TRT（Λ = 1/4） | TRT（Λ = 1/4），参数定义相同 |
| 壁面 / 顶盖 / 入口 | Zou-He | 半程反弹（halfway bounce-back），运动壁面加动量修正 |
| 出口 | Zou-He 压力出口 | 反反弹（anti bounce-back）压力出口 |
| 障碍物 | 反弹 + 动量交换法求力 | 相同 |
| 问题类型 | 1 方腔、2 通道绕流、3 振荡小球 | 1 方腔、2 通道绕流（3 未移植） |
| CPU 数据结构 | AoS，每个格点一个对象 | SoA，两套分布函数交替 |
| 输出 | 文本 | 二进制 VTK（ParaView 可直接打开） |

三维里 Zou-He 在棱和角点上需要大量特殊处理（二维代码的角点已经是近似处理），所以边界统一换成了反弹类格式：
所有边界都在“取邻居”这一步里处理，一个函数覆盖全部情况。

## 编译

```bash
./compile.sh
```

- 找到 OpenMP 就编译并行版，找不到则是串行版（同一份代码）。
- 找到 CUDA 编译器（`nvcc`）就自动加入 GPU 后端，运行时加 `-gpu`。`nvcc` 不在 PATH 里时先
  `export PATH=/usr/local/cuda/bin:$PATH`。
- macOS（Apple clang + Homebrew libomp）：`./compile.sh -DOpenMP_ROOT=/opt/homebrew/opt/libomp`
- 双精度：加 `-DLBM3D_DOUBLE=ON`。

## 运行

```bash
./run.sh cavity3d 10              # 三维方腔，输出 10 帧并画切片图
./run.sh sphere 20 -threads=8     # 圆球绕流
./run.sh sphere 20 -gpu           # GPU
./build/lbm3d data/bench_cavity128.txt 0 -threads=4   # 帧数 0 = 不输出，只计时
```

选项：`-gpu`、`-threads=<n>`、`-periodic-z`（z 向周期，准二维，用于验证）、`-no-vtk`（只打印诊断量）、`-out=<目录>`。

输入文件格式与二维版相同，只是第二行写三个尺寸：

```
2                 问题类型
160 64 64         nx ny nz
300.0 8000 0.1    雷诺数  步数  速度（顶盖速度 / 入口峰值速度）
40 31 31          之后每行一个障碍物格点 x y z
...
```

雷诺数的定义沿用二维代码：方腔 `Re = u·ny/ν`，通道 `Re = (2/3·u)·ny/ν`。
障碍物文件用 `scripts/make_obstacle.py` 生成（圆球或沿 z 的圆柱），或者用 `scripts/voxelize.py`
把三角网格模型（3MF / STL）体素化得到，见下面“任意几何”一节。

输出在 `outputs3d/`：`frame_XXXX.vtk`（速度、密度、障碍物）、`forces.txt`（受力和 Cd/Cl/Cs）。
`scripts/plotting3D.py` 画 z、y 两个中截面的速度大小；`scripts/render3D.py` 出鸟瞰视角的动画；也可以直接用 ParaView 打开 vtk。

## 任意几何：把三维模型体素化

求解器只认“固体格点列表”。`scripts/voxelize.py` 把封闭的三角网格（3MF 或 STL，只依赖 numpy）转成这种输入文件：
沿 z 方向对每个 (x, y) 格点列做射线求交，按三角形朝向累加环绕数，环绕数非零的格点中心在模型内部，
所以互相重叠的多个封闭零件会被正确地合并。

```bash
python3 scripts/voxelize.py models/kun.3mf --info     # 列出零件和包围盒
python3 scripts/voxelize.py models/kun.3mf --move 1 4.71 134.5 1.08 --rot y-90 \
        --size 448 192 192 --height 128 --re 1000 --steps 60000 --u 0.08 \
        -o data/kun.txt --preview kun_voxels.png
```

- `--rot`：依次绕各轴旋转（度）。求解器里来流沿 +x，y 向上；z 轴朝上的模型用 `x-90`。
- `--move 零件号 dx dy dz`：先平移某个零件，用来拼装分件存放的模型。
- `--height`：模型在 y 方向占多少格；模型默认站在底面壁上、z 向居中，中心在 x = nx/4（`--xpos`、`--float` 可改）。
- `--preview`：输出三个方向的体素深度图，跑流场之前先确认形状和朝向。

模型文件放在 `models/`，该目录不进版本库。

### 算例：人物手办绕流

模型是一个分成头和身子两件打印的手办（3MF，共 39 万个三角形）。两个零件都平躺在打印板上，
量出头部颈榫和身子颈孔的位置后用 `--move` 把头装回去，再转成正面迎风。

![voxels](docs/kun_voxels.png)

448×192×192（1650 万格点，其中固体 22.7 万），Re = 1000（按通道高度；按人物宽度约 450），6 万步。
RTX 5060 上 1826 MLUPS，时间循环约 9 分钟，显存 2.4 GB。尾迹是非定常的，阻力系数在 3.64–3.76 之间摆动，
3 万步之后的平均值 Cd ≈ 3.70（以平均入口速度和迎风面积为基准；通道堵塞比 20%，且人物站在壁面边界层里，
所以这个数只对本算例有意义）。Re = 600 时流动基本定常，Cd ≈ 4.09；Re = 1500 在这个分辨率下发散。

![flow](docs/kun_flow.gif)

动画里是速度大小：水平切片在 y = 24（腿部高度），竖直切片在人物身后的中截面上。用下面的命令复现，
120 帧 vtk 共约 34 GB：

```bash
./build/lbm3d data/kun.txt 120 -gpu -out=outputs3d
python3 scripts/render3D.py outputs3d --yslice 24 --zslice-from 150 --azim 40 --elev 28 \
        --px 1.6 --fps 14 -o kun_flow.gif
```

`scripts/render3D.py` 是一个不依赖 ParaView 的鸟瞰渲染脚本（numpy + scipy + Pillow）：正交相机，
视线穿过障碍物掩码求出实体表面并做光照，两张速度切片半透明地叠在上面。

## 代码结构

| 文件 | 内容 |
|---|---|
| `include/Core3D.hpp` | `updateCell()`：单个格点的“迁移 + 边界 + 宏观量 + 碰撞”。CPU 和 GPU 编译的是同一个函数 |
| `src/Cpu3D.cpp` | 串行 / OpenMP 时间循环 |
| `src/Gpu3D.cu` | CUDA 时间循环，kernel 里只算线程下标然后调用 `updateCell()` |
| `src/Sim3D.cpp` | 读输入、格点分类、VTK 输出 |
| `tests/cuda_mock.hpp` | 没有 GPU 的机器上把 `Gpu3D.cu` 当普通 C++ 跑的替身（`-DLBM3D_CUDA_MOCK=ON`），只用来查逻辑 |

## 并行化要点

1. **SoA + 迁移碰撞融合**：`f[i*stride + cell]`，每步对每个格点从 `f` 读 19 个值、往 `fn` 写 19 个值，然后交换指针。
   读写分离，所以格点之间没有数据竞争，不需要锁，OpenMP 和 CUDA 都可以直接按格点并行。
2. **OpenMP**：`parallel for collapse(2) schedule(static)` 并行 (z, y)，x 方向保持内存连续；
   受力用 `reduction`；数组用同样的调度做 first-touch 初始化（对多路 NUMA 机器有用）。
3. **CUDA**：每个格点一个线程，block 为 32×4×4（x 方向宽，保证访存合并）；
   只在输出帧把宏观量拷回主机；受力只在输出帧用 `atomicAdd` 累加。
4. **格点分类**：预先把流体格点分成“体内”（18 个邻居都是流体，走无分支快速路径）和“近边界”。
5. **分布函数间距加 padding**：格点数是 2 的幂（如 128³）时，19 个分布数组会落在相同的 cache/TLB 组上，
   串行速度从约 30 MLUPS 掉到 9；`stride` 加了填充后恢复正常。这一条可以作为报告里的一个性能分析案例。
6. **存偏差量 `f − w`**：单精度下直接存 `f` 时总质量每步漂移约 2e-8，改存偏差后降到约 1e-11。

## 验证（Apple M3，单精度）

| 算例 | 结果 | 参考 |
|---|---|---|
| 准二维方腔 Re=100，64×64×4，`-periodic-z` | 竖直中线 u 与参考值最大相差 0.005 u_lid | Ghia et al. 1982 |
| 圆柱绕流 Re=20（Schäfer–Turek 2D-1），440×82×2，`-periodic-z`，D=20 格 | Cd = 5.619，Cl = 0.0115 | Cd 5.57–5.59，Cl 0.0104–0.0110 |
| 三维方腔 64³ | 关于 z 中面对称，误差 4e-8；20000 步质量变化 2e-7 | — |
| 1 线程 / 8 线程 / GPU 替身 | 输出的 vtk 文件逐字节相同 | — |
| 真实 GPU（RTX 5060）对 CPU，圆球绕流 | 速度相差 ≤ 5e-8，Cd 一致到 5 位 | — |

复现前两项：

```bash
./build/lbm3d data/cavity_q2d_re100.txt 4 -periodic-z -out=outputs3d
python3 scripts/check_cavity.py outputs3d
./build/lbm3d data/cylinder_re20.txt 8 -periodic-z -no-vtk
```

## 性能（Apple M3，4 性能核 + 4 能效核，128³ 方腔，100 步）

| 线程数 | MLUPS | 加速比 |
|---|---|---|
| 1 | 29 | 1.0 |
| 2 | 56 | 1.9 |
| 4 | 101 | 3.5 |
| 8 | 120 | 4.1 |

MLUPS = 每秒更新的百万格点数。8 线程里有 4 个是能效核，而且此时已接近内存带宽上限，所以不是 8 倍。

AMD Ryzen 7 9700X（8 核 16 线程），Ubuntu 24.04，g++ 13.3，同一算例，`OMP_PLACES=cores OMP_PROC_BIND=spread`：

| 线程数 | MLUPS | 加速比 |
|---|---|---|
| 1 | 24 | 1.0 |
| 2 | 48 | 2.0 |
| 4 | 93 | 3.8 |
| 8 | 157 | 6.5 |
| 16（超线程） | 146 | 6.0 |

256³（50 步）：4 线程 89，8 线程 149，16 线程 154 MLUPS。超线程基本没有收益，说明 8 核时已受内存带宽限制。
两项验证（Ghia 方腔、圆柱 Cd = 5.619）在这台机器上的结果与 M3 上相同。

### GPU：NVIDIA GeForce RTX 5060（8 GB），CUDA 13.0，驱动 580

同一台 Ryzen 7 9700X 机器，单精度，方腔算例，只计时间循环（结束前 `cudaDeviceSynchronize`），三次运行相差小于 0.1%：

| 网格 | 步数 | 显存（分布函数） | GPU MLUPS | 相对 1 线程 | 相对 8 线程 |
|---|---|---|---|---|---|
| 128³ | 2000 | 0.31 GB | 1573 | 63× | 10× |
| 256³ | 500 | 2.4 GB | 1857 | — | 12× |
| 320³ | 300 | 4.8 GB | 1887 | — | — |

对照的 CPU 数据（同样的步数）：128³ 1 线程 24.8、8 线程 152 MLUPS；256³ 8 线程 153 MLUPS。
带边界和障碍物的算例：圆球绕流 160×64×64 为 1519 MLUPS（CPU 16 线程 154）；
准二维的圆柱（440×82×2）和方腔（64×64×4）网格太小，只有 943 和 765 MLUPS。

GPU 与 CPU 的结果对比（圆球绕流，8000 步，5 帧）：速度最大相差 5e-8，密度最大相差 1.2e-7（单精度的末位，
来自 GPU 上的融合乘加），Cd 一致到 5 位有效数字。两项验证加 `-gpu` 后数值不变：方腔最大偏差 0.00491 u_lid，
圆柱 Cd = 5.619、Cl = 0.0115。

### Miyabi-G：NVIDIA GH200（东京大学 Miyabi 超算）

一个 Miyabi-G 节点是一块 GH200：Grace CPU（72 个 Arm Neoverse-V2 核）+ Hopper GPU（97871 MiB）。
登录节点没有 GPU，只用来编译；计算都通过 PBS 作业提交到计算节点（课程队列 `lecture-g`，每个作业最长 15 分钟）。
编译器是默认模块里的 NVIDIA HPC SDK 25.9（nvc++）和 CUDA 13.0，代码没有任何修改，只指定了 GPU 架构：

```bash
./compile.sh -DCMAKE_CUDA_ARCHITECTURES=90
cmake -S . -B build_gcc -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_COMPILER=g++ -DLBM3D_CUDA=OFF && cmake --build build_gcc -j
cd miyabi
qsub bench_g.sh       # GPU 基准、GPU 上的两项验证、Grace CPU 扩展性（nvc++ 和 g++ 两个版本）
qsub kun_g.sh         # 手办算例，120 帧
qsub render_kun.sh    # 等 kun_g.sh 结束后再提交：渲染 GIF（python/3.11.15 模块，不需要 matplotlib）
```

两项验证在 GH200 上的结果与其他机器相同（方腔最大偏差 0.00491 u_lid，圆柱 Cd = 5.619、Cl = 0.0115）。

GPU（单精度，方腔）：

| 网格 | 步数 | 显存 | GH200 MLUPS | RTX 5060 Laptop MLUPS |
|---|---|---|---|---|
| 128³ | 5000 | 0.3 GB | 5962 | 1587 |
| 256³ | 1000 | 2.4 GB | 7905 | 1818 |
| 512³（1.34 亿格点） | 200 | 19.5 GB | 9063 | 放不下 |

Grace CPU，256³ 方腔，50 步，`OMP_PLACES=cores OMP_PROC_BIND=close`：

| 线程数 | nvc++ MLUPS | 加速比 | 效率 | g++ 11.4 MLUPS |
|---|---|---|---|---|
| 1 | 22.7 | 1.0 | 100% | 12.5 |
| 8 | 178 | 7.9 | 98% | 98 |
| 32 | 677 | 29.9 | 93% | 379 |
| 64 | 1187 | 52.4 | 82% | 719 |
| 72 | 1275 | 56.3 | 78% | 797 |

![miyabi cpu](docs/miyabi_cpu_scaling.png)
![miyabi gpu](docs/miyabi_gpu.png)

- Grace 的内存带宽远高于桌面 / 笔记本 CPU，所以到 32 线程仍接近线性；8 核的 Ryzen 在 8 线程就到了带宽上限。
- 同一份代码，nvc++ 编出的 CPU 版本比 g++ 11.4 快 1.6–1.8 倍。
- 256³ 上 GH200 是 72 核 Grace 的 6.2 倍、RTX 5060 Laptop 的 4.3 倍。按每次更新约 153 字节估算，9063 MLUPS 约为 1.4 TB/s，
  只有 GH200 显存带宽的三分之一左右，说明 kernel 在这块卡上还没有达到带宽上限（block 尺寸等还没调）。
- 手办算例（448×192×192，Re = 1000，6 万步）：时间循环 119.0 s（8213 MLUPS），RTX 5060 上是 535.3 s，快 4.5 倍。
  阻力系数与 RTX 5060 的结果一致到 5 位有效数字（第 60000 步 Cd = 3.71397；3 万步之后平均 3.6965）。

#### 瓶颈消融和两项优化（Miyabi-G）

`Core3D.hpp` 里有三个只用于测量的编译开关（物理结果是错的）：`LBM3D_BASELINE`（优化前的代码）、
`LBM3D_ABLATE_COLLISION`（去掉碰撞，直接存迁移得到的值）、`LBM3D_ABLATE_STREAMING`（不从邻居取值，碰撞用本格点自己的值）。
同一份源码编四个版本，然后用 `miyabi/final_g.sh` 在同一个节点上测（`miyabi/opt_g.sh`、`sweep_g.sh` 是较早的单项测量）：

```bash
for v in opt: base:-DLBM3D_BASELINE nocoll:"-DLBM3D_BASELINE -DLBM3D_ABLATE_COLLISION" \
         nostream:"-DLBM3D_BASELINE -DLBM3D_ABLATE_STREAMING"; do
  n=${v%%:*}; fl=${v#*:}
  cmake -S . -B build_$n -DCMAKE_BUILD_TYPE=Release -DCMAKE_CUDA_ARCHITECTURES=90 \
        -DCMAKE_CXX_FLAGS="$fl" -DCMAKE_CUDA_FLAGS="$fl" && cmake --build build_$n -j
done
cd miyabi && qsub final_g.sh
```

两项优化（默认开启，结果与优化前逐字节相同）：

1. 19 个邻居偏移量在 `setOffsets()` 里算一次存进 `Params`，不再每个格点、每个方向重算（CPU 和 GPU 都受益）。
2. CPU 时间循环在开始前标记出内部格点（x = 1 … nx−2）全是流体的行，这些行的内部走 `updateBulk()`，
   没有逐格点的类型判断和边界分支；行两端靠墙的格点和碰到障碍物的行仍走通用的 `updateCell()`。

节点 mg0034，128³ 方腔，300 步，3 次取中位数：

| | 72 线程 | 1 线程 | GPU |
|---|---|---|---|
| 优化前（MLUPS） | 899 | 15.4 | 6079 |
| 优化后（MLUPS） | 1059 | 16.0 | 6083 |
| 提升 | +17.8% | +3.9% | 不变 |

消融（72 线程）：完整 0.702 s，去掉碰撞 0.480 s，去掉迁移 0.652 s，即碰撞占 31.6%、
迁移占 7.1%，其余（求矩、写回 19 个值、循环）占 61.3%。Grace 的内存带宽很高，
所以取 19 个输入很便宜；GPU 上碰撞几乎不花时间（约 1%）。

注意：Grace CPU 的速度在不同节点之间相差可达 30%（同样的 128³、72 线程测试，mg0047 上 1198 MLUPS，mg0017 / mg0034 上约 900），
GPU 相差约 3%。上面 Miyabi-G 一节较早的数据来自 mg0047 等其他节点，要比较请用同一个作业里的数字。

## 尚未验证 / 局限

- 三维方腔和圆球绕流没有和文献的三维基准数据定量对比。
- 显存 / 内存：单精度约 170 字节/格点（256³ 约 2.9 GB）。
- GH200 上只用到约三分之一的显存带宽，CUDA block 尺寸（32×4×4）没有针对它调优。
- 障碍物是阶梯近似；高雷诺数或速度大于约 0.1–0.2 时会发散，程序会报错退出。
