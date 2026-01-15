markdown
# Docker CUDA Ubuntu22 环境容器

## 📋 项目概述

这个项目提供了一个基于 Ubuntu 22.04 和 CUDA 12.8.1 的 Docker 环境容器，允许用户在保留原有 Ubuntu 18.04 系统配置的同时，使用 Ubuntu 22.04 的开发环境。容器会自动挂载宿主机的 Conda 环境和数据目录，实现无缝过渡。

### ✨ 核心特性

- **用户自适应**：自动检测当前登录用户，无需手动配置
- **环境共享**：直接使用宿主机的 Conda 环境和包
- **CUDA 支持**：完整的 CUDA 12.8.1 + cuDNN 开发环境
- **持久化存储**：容器中创建的环境和数据会保存到宿主机
- **隔离性**：每个用户拥有独立的容器实例
- **权限完整**：容器内已配置 sudo 权限，可直接安装软件
- **易用性**：提供一键启动和管理脚本

## 🚀 快速开始

### 1. 环境要求

- **操作系统**: Ubuntu 18.04 或更高版本
- **Docker**: 版本 19.03+
- **NVIDIA 驱动**: 版本 450.80.02+
- **用户权限**: 需要在 docker 用户组中

### 2. 一键安装（推荐）

```bash
# 下载并运行安装脚本
bash <(curl -s https://raw.githubusercontent.com/your-repo/docker-ubuntu22-cuda/main/install.sh)

# 克隆项目（或下载压缩包）
git clone https://github.com/your-repo/docker-ubuntu22-cuda.git
cd docker-ubuntu22-cuda

# 运行安装脚本
chmod +x install.sh
./install.sh
```

### 3. 首次使用

```bash
# 进入项目目录
cd ~/docker-cuda-ubuntu22

# 创建容器（自动检测当前用户）
./docker-run.sh

# 进入容器
./enter-container.sh
```

# 📁 项目结构
text
docker-cuda-ubuntu22/
├── Dockerfile                    # Docker镜像构建文件
├── docker-run.sh                 # 主启动脚本（自动创建容器）
├── docker-manage.sh              # 容器管理工具
├── enter-container.sh            # 容器进入脚本
├── container-admin.sh            # 容器权限管理工具
├── setup-user-env.sh             # 容器内用户环境配置脚本
├── fix-cuda-compatibility.sh     # CUDA兼容性修复脚本
├── install.sh                    # 一键安装脚本
├── docker-compose.yml            # Docker Compose配置文件
├── requirements.txt              # Python包依赖（示例）
├── config/
│   └── condarc                   # Conda配置文件模板
├── examples/
│   ├── test_environment.py       # 环境测试脚本
│   ├── pytorch-test.py          # PyTorch测试
│   ├── tensorflow-test.py       # TensorFlow测试
│   └── jupyter-setup.sh         # Jupyter配置脚本
└── README.md                     # 本文档
🔧 详细使用指南
1. 容器管理
使用管理工具（推荐）
bash
./docker-manage.sh
管理工具提供以下功能：

✅ 创建/重启容器

✅ 进入容器

✅ 停止/删除容器

✅ 查看容器状态和日志

✅ 更新容器配置

✅ 查看所有用户容器

命令行操作
bash
# 创建容器
./docker-run.sh

# 进入容器
./enter-container.sh

# 以root身份进入容器
./container-admin.sh root

# 安装软件
./container-admin.sh install ffmpeg
./container-admin.sh install "git vim htop"

# 更新软件包
./container-admin.sh update
./container-admin.sh upgrade

# 检查状态
./container-admin.sh check
2. 多用户支持
系统支持多用户同时使用：

bash
# 用户A登录
userA@server:~$ cd ~/docker-cuda-ubuntu22
userA@server:~/docker-cuda-ubuntu22$ ./docker-run.sh
# 创建容器：userA_cuda_ubuntu22

# 用户B登录（同时）
userB@server:~$ cd ~/docker-cuda-ubuntu22
userB@server:~/docker-cuda-ubuntu22$ ./docker-run.sh
# 创建容器：userB_cuda_ubuntu22

# 互不干扰，各自独立
3. 软件安装
容器内已配置 sudo 权限，可直接安装软件：

bash
# 进入容器
./enter-container.sh

# 安装系统软件
sudo apt update
sudo apt install ffmpeg git vim htop

# 或使用管理脚本
./container-admin.sh install ffmpeg
🐳 Docker 容器详情
基础镜像
名称: nvidia/cuda:12.8.1-cudnn-devel-ubuntu22.04

CUDA: 12.8.1

cuDNN: 最新版

Ubuntu: 22.04 LTS

预装软件
sudo, ffmpeg, git, vim, curl, wget

htop, tmux, tree, software-properties-common

build-essential, python3, pip3

完整的 CUDA 开发工具链

挂载目录
容器会自动挂载以下目录：

容器内路径	宿主机路径	说明
/home/<user>/miniconda3	~/miniconda3	Conda 主目录
/home/<user>/anaconda3	~/anaconda3	Anaconda 目录
/home/<user>/workspace	~/docker_workspace	工作空间
/workspace	~/docker_workspace	工作空间别名
/data/megastore/*	/data/megastore/*	数据存储
/mnt/nas/*	/mnt/nas/*	NAS 存储
~/.ssh	~/.ssh	SSH 配置
端口映射
8888: Jupyter Lab

6006: TensorBoard

7860: Gradio 应用

8501: Streamlit 应用

8080: 自定义应用

GPU 配置
--gpus all: 使用所有 GPU

--shm-size=16g: 共享内存 16GB

NVIDIA_VISIBLE_DEVICES=all: 可见所有 GPU

🔍 环境验证
1. 基本检查
bash
# 在容器内执行
whoami                    # 应显示当前用户名
conda env list            # 应显示宿主机 Conda 环境
nvidia-smi               # 应显示 GPU 信息
nvcc --version           # 应显示 CUDA 12.8.1
sudo apt update          # 应能正常更新
2. 运行测试脚本
bash
# 进入容器后自动创建的测试脚本
python /tmp/test_environment.py

# 或手动测试
python -c "import torch; print(f'PyTorch: {torch.__version__}, CUDA: {torch.cuda.is_available()}')"
python -c "import tensorflow as tf; print(f'TensorFlow: {tf.__version__}, GPU: {len(tf.config.list_physical_devices(\"GPU\"))}')"
3. 创建新环境
bash
# 在容器内创建新环境（会自动保存到宿主机）
conda create -n ubuntu22_py310 python=3.10
conda activate ubuntu22_py310

# 安装 PyTorch（CUDA 12.1 兼容）
pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu121

# 验证安装
python -c "import torch; print(torch.cuda.is_available())"
🛠️ 高级配置
1. 自定义挂载目录
编辑 docker-run.sh，在 MOUNT_ARGS 部分添加：

bash
# 添加自定义挂载
-v "/your/custom/path:/container/path"
2. 修改端口映射
编辑 docker-run.sh，修改 -p 参数：

bash
# 修改现有端口或添加新端口
-p 8899:8888    # 将 Jupyter 映射到 8899
-p 5000:5000    # 添加 Flask 应用端口
3. 配置持久化存储
默认工作目录：~/docker_workspace

所有在此目录下的文件都会保存到宿主机

容器重启后文件保持不变

支持版本控制（git）

4. 使用 Jupyter Lab
bash
# 在容器内启动 Jupyter
jupyter lab --ip=0.0.0.0 --port=8888 --no-browser --allow-root

# 在宿主机浏览器访问
http://localhost:8888
🔄 环境迁移
1. 从宿主机导入环境
bash
# 在容器内执行
conda env export -n <env_name> > environment.yml
conda env create -f environment.yml -n <new_env_name>
2. 解决兼容性问题
如果遇到 CUDA 版本不兼容：

bash
# 运行修复脚本
./fix-cuda-compatibility.sh

# 或手动重新安装
pip uninstall torch torchvision torchaudio
pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu121
3. 备份环境
bash
# 使用内置备份脚本
/tmp/backup_env.sh

# 或手动备份
conda env list | grep -v "^#" | awk '{print $1}' | xargs -I {} conda env export -n {} > {}_backup.yml
📊 性能优化
1. GPU 性能
bash
# 监控 GPU 状态
/tmp/gpu_monitor.sh

# 设置 GPU 亲和性
export CUDA_VISIBLE_DEVICES=0,1  # 仅使用 GPU 0 和 1
2. 内存优化
bash
# 配置 PyTorch 内存管理
export PYTORCH_CUDA_ALLOC_CONF=max_split_size_mb:128

# 清理内存
sudo sync && echo 3 | sudo tee /proc/sys/vm/drop_caches
3. 磁盘 I/O 优化
bash
# 使用内存盘处理临时文件
sudo mkdir /mnt/ramdisk
sudo mount -t tmpfs -o size=16g tmpfs /mnt/ramdisk
🐛 故障排除
常见问题及解决方案
1. 容器启动失败
text
错误：无法连接到 Docker 守护进程
解决：

bash
# 检查 Docker 服务状态
sudo systemctl status docker

# 重启 Docker 服务
sudo systemctl restart docker

# 将用户添加到 docker 组
sudo usermod -aG docker $USER
newgrp docker  # 立即生效或重新登录
2. GPU 不可用
text
CUDA is not available
解决：

bash
# 检查 NVIDIA 容器工具包
docker run --rm --gpus all nvidia/cuda:11.0-base nvidia-smi

# 运行修复脚本
./fix-cuda-compatibility.sh
3. Conda 环境不显示
text
conda: command not found
解决：

bash
# 重新配置环境
/tmp/setup-user-env.sh

# 或手动配置
export PATH="/home/$USER/miniconda3/bin:$PATH"
source /home/$USER/miniconda3/etc/profile.d/conda.sh
4. 权限问题
text
Permission denied
解决：

bash
# 使用权限管理工具
./container-admin.sh fix-perms

# 或手动修复
docker exec -u root <container_name> chown -R $USER:$USER /workspace
日志查看
bash
# 查看容器日志
docker logs <container_name>

# 使用管理工具查看
./docker-manage.sh
# 选择选项 6（查看容器日志）
🔧 维护与更新
1. 更新 Docker 镜像
bash
# 重新构建镜像
docker build -t cuda_ubuntu22_generic -f Dockerfile .

# 删除旧容器并重新创建
./docker-manage.sh
# 选择选项 4（删除我的容器），然后选项 1（创建/重启我的容器）
2. 备份容器配置
bash
# 使用内置备份脚本
/tmp/backup_env.sh

# 导出容器为镜像
docker commit <container_name> backup_image
docker save -o cuda_env_backup.tar backup_image
3. 清理资源
bash
# 使用管理工具清理
./container-admin.sh clean

# 清理 Docker 资源
docker system prune -a
📚 使用示例
示例 1：深度学习开发
bash
# 进入容器
./enter-container.sh

# 激活环境
conda activate dj

# 运行 PyTorch 训练
python train.py --config config.yaml --gpu 0

# 启动 TensorBoard
tensorboard --logdir=logs --port=6006 --bind_all
示例 2：Jupyter Notebook
bash
# 在容器内启动 Jupyter
jupyter lab --ip=0.0.0.0 --port=8888 --no-browser --allow-root --NotebookApp.token=''

# 访问：http://localhost:8888
示例 3：批量任务
bash
# 在容器内执行命令（不进入交互模式）
./container-admin.sh exec "python batch_process.py"

# 使用脚本批量执行
cat job_list.txt | xargs -I {} ./container-admin.sh exec "python {}"
🤝 贡献指南
1. 报告问题
使用 GitHub Issues 报告 bug

提供详细的重现步骤

包含环境信息（nvidia-smi, docker version, 等）

2. 提交改进
Fork 项目仓库

创建功能分支

提交更改

发起 Pull Request

3. 开发规范
遵循现有代码风格

添加适当的注释

更新相关文档

测试所有更改

📄 许可证
本项目采用 MIT 许可证。详见 LICENSE 文件。

🙏 致谢
NVIDIA 提供 CUDA Docker 镜像

Conda 团队提供 Python 环境管理

Docker 社区提供容器技术支持

📞 支持与联系
问题反馈: GitHub Issues

文档更新: 提交 Pull Request

功能建议: 创建 Feature Request

🎯 使用场景推荐
适合场景
Ubuntu 18.04 升级受阻：需要 Ubuntu 22.04 特性但无法升级系统

Python 包兼容性：需要更新的 Python 包和依赖

CUDA 开发：需要特定 CUDA 版本进行深度学习开发

多用户环境：多人共用服务器，需要隔离的开发环境

实验环境：需要快速创建/销毁的临时开发环境

不适合场景
性能敏感应用：对 I/O 延迟要求极高的应用

GUI 密集应用：需要完整桌面环境的图形应用

系统级开发：需要直接内核访问的系统编程

最后更新: 2024年1月14日
版本: v2.0.0
维护者: [你的名字/团队]
状态: 生产就绪 ✅