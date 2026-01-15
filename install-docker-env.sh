#!/bin/bash
# install-docker-env.sh - 一键安装脚本

echo "=========================================="
echo "Docker CUDA 环境一键安装"
echo "=========================================="

# 检查 Docker 是否安装
if ! command -v docker &> /dev/null; then
    echo "Docker 未安装，开始安装..."
    
    # Ubuntu Docker 安装
    sudo apt-get update
    sudo apt-get install -y \
        apt-transport-https \
        ca-certificates \
        curl \
        software-properties-common
    
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo apt-key add -
    sudo add-apt-repository \
        "deb [arch=amd64] https://download.docker.com/linux/ubuntu \
        $(lsb_release -cs) \
        stable"
    
    sudo apt-get update
    sudo apt-get install -y docker-ce docker-ce-cli containerd.io
    
    # 添加当前用户到 docker 组
    sudo usermod -aG docker $USER
    echo "✅ Docker 安装完成，请重新登录使组权限生效"
    echo "   或运行: newgrp docker"
fi

# 检查 NVIDIA Docker 运行时
if ! dpkg -l | grep -q nvidia-container-toolkit; then
    echo "安装 NVIDIA Container Toolkit..."
    
    distribution=$(. /etc/os-release;echo $ID$VERSION_ID)
    curl -s -L https://nvidia.github.io/nvidia-docker/gpgkey | sudo apt-key add -
    curl -s -L https://nvidia.github.io/nvidia-docker/$distribution/nvidia-docker.list | \
        sudo tee /etc/apt/sources.list.d/nvidia-docker.list
    
    sudo apt-get update
    sudo apt-get install -y nvidia-container-toolkit
    sudo systemctl restart docker
    echo "✅ NVIDIA Container Toolkit 安装完成"
fi

# 创建安装目录
INSTALL_DIR="$HOME/docker-cuda-env"
mkdir -p $INSTALL_DIR
cd $INSTALL_DIR

echo "下载脚本文件..."
# 这里假设脚本文件已经存在，实际使用时可以从网络下载
# 或者将脚本内容写入文件

# 给脚本执行权限
chmod +x *.sh 2>/dev/null || true

echo ""
echo "=========================================="
echo "安装完成！"
echo "=========================================="
echo ""
echo "使用方法:"
echo "1. 创建容器: ./docker-run.sh"
echo "2. 进入容器: ./enter-container.sh"
echo "3. 管理容器: ./docker-manage.sh"
echo ""
echo "特性:"
echo "  - 自动适配当前用户"
echo "  - 使用 CUDA 12.8.1 + cuDNN"
echo "  - Ubuntu 22.04 环境"
echo "  - 共享宿主机 conda 环境"
echo "  - 环境持久化"
echo ""
echo "注意: 首次使用需要运行 ./docker-run.sh 创建容器"