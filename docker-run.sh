#!/bin/bash
# docker-run.sh - 通用 Docker CUDA 环境启动脚本

set -e  # 遇到错误立即退出

# === 获取当前用户信息 ===
CURRENT_USER=$(whoami)
CURRENT_UID=$(id -u)
CURRENT_GID=$(id -g)
CURRENT_HOME=$(eval echo "~$CURRENT_USER")

echo "=========================================="
echo "Docker CUDA 环境启动脚本"
echo "=========================================="
echo "当前用户: $CURRENT_USER"
echo "用户 ID: $CURRENT_UID"
echo "组 ID: $CURRENT_GID"
echo "家目录: $CURRENT_HOME"
echo ""

# === 脚本配置 ===
CONTAINER_NAME="${CURRENT_USER}_cuda_ubuntu22"
IMAGE_NAME="cuda_ubuntu22_generic"
CONTAINER_HOSTNAME="${CURRENT_USER}-cuda-ubuntu22"

# === 颜色定义 ===
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# === 检查 conda 环境 ===
check_conda() {
    echo -e "${BLUE}[INFO] 检查 conda 环境...${NC}"
    
    # 尝试多种可能的 conda 路径
    CONDA_PATHS=(
        "$CURRENT_HOME/miniconda3"
        "$CURRENT_HOME/anaconda3"
        "$CURRENT_HOME/conda"
        "$CURRENT_HOME/.conda"
    )
    
    CONDA_PATH=""
    for path in "${CONDA_PATHS[@]}"; do
        if [ -d "$path" ]; then
            CONDA_PATH="$path"
            echo -e "${GREEN}[OK] 找到 conda: $CONDA_PATH${NC}"
            break
        fi
    done
    
    if [ -z "$CONDA_PATH" ]; then
        echo -e "${YELLOW}[WARN] 未找到 conda 安装目录${NC}"
        echo -e "${BLUE}[INFO] 将在容器内创建 ~/miniconda3 目录${NC}"
        CONDA_PATH="$CURRENT_HOME/miniconda3"
    fi
    
    # 检查 conda 命令
    if command -v conda &> /dev/null; then
        echo -e "${GREEN}[OK] conda 命令可用${NC}"
        echo "conda 环境列表:"
        conda env list
    else
        echo -e "${YELLOW}[WARN] conda 命令不可用${NC}"
    fi
    
    echo ""
}

# === 检查 CUDA 环境 ===
check_cuda() {
    echo -e "${BLUE}[INFO] 检查 CUDA 环境...${NC}"
    if command -v nvidia-smi &> /dev/null; then
        echo -e "${GREEN}[OK] NVIDIA 驱动可用${NC}"
        nvidia-smi --query-gpu=name,driver_version,memory.total --format=csv
    else
        echo -e "${YELLOW}[WARN] NVIDIA 驱动未检测到${NC}"
    fi
    echo ""
}

# === 检查挂载目录 ===
check_mounts() {
    echo -e "${BLUE}[INFO] 检查数据挂载目录...${NC}"
    MOUNT_PATHS=(
        "/data/megastore/SHARE"
        "/data/megastore/Datasets"
        "/data/megastore/Projects"
        "/mnt/nas/Datasets"
        "/mnt/nas/Datasets2"
    )
    
    for path in "${MOUNT_PATHS[@]}"; do
        if [ -d "$path" ]; then
            echo -e "${GREEN}[OK] $path${NC}"
        else
            echo -e "${YELLOW}[WARN] $path (未找到)${NC}"
        fi
    done
    echo ""
}

# === 构建容器 ===
build_image() {
    echo -e "${BLUE}[INFO] 构建 Docker 镜像...${NC}"
    
    # 检查 Dockerfile 是否存在
    if [ ! -f "Dockerfile" ]; then
        echo -e "${RED}[ERROR] Dockerfile 不存在${NC}"
        exit 1
    fi
    
    # 构建镜像
    docker build \
        --build-arg BUILD_DATE=$(date -u +'%Y-%m-%dT%H:%M:%SZ') \
        --build-arg VERSION="1.0.0" \
        -t $IMAGE_NAME \
        -f Dockerfile .
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}[OK] 镜像构建完成: $IMAGE_NAME${NC}"
    else
        echo -e "${RED}[ERROR] 镜像构建失败${NC}"
        exit 1
    fi
}

# === 启动容器 ===
start_container() {
    echo -e "${BLUE}[INFO] 启动 Docker 容器...${NC}"
    echo "容器名称: $CONTAINER_NAME"
    echo "主机名: $CONTAINER_HOSTNAME"
    
    # 创建用户工作目录
    USER_WORKSPACE="$CURRENT_HOME/docker_workspace"
    mkdir -p "$USER_WORKSPACE"
    echo -e "${GREEN}[OK] 工作目录: $USER_WORKSPACE${NC}"
    
    # 检查容器是否已存在
    if [ "$(docker ps -aq -f name=$CONTAINER_NAME)" ]; then
        echo -e "${YELLOW}[WARN] 容器已存在，停止并移除...${NC}"
        docker stop $CONTAINER_NAME >/dev/null 2>&1
        docker rm $CONTAINER_NAME >/dev/null 2>&1
    fi
    
    # 构建挂载参数
    MOUNT_ARGS=(
        # conda 安装目录
        -v "$CURRENT_HOME/miniconda3:$CURRENT_HOME/miniconda3"
        -v "$CURRENT_HOME/anaconda3:$CURRENT_HOME/anaconda3"
        -v "$CURRENT_HOME/.conda:$CURRENT_HOME/.conda"
        
        # 工作空间
        -v "$USER_WORKSPACE:/workspace"
        -v "$USER_WORKSPACE:$CURRENT_HOME/workspace"
        
        # SSH 配置
        -v "$CURRENT_HOME/.ssh:$CURRENT_HOME/.ssh:ro"
        
        # 配置文件
        -v "$CURRENT_HOME/.bashrc:$CURRENT_HOME/.bashrc:ro"
        -v "$CURRENT_HOME/.gitconfig:$CURRENT_HOME/.gitconfig:ro"
        -v "$CURRENT_HOME/.vimrc:$CURRENT_HOME/.vimrc:ro"
    )
    
    # 添加数据目录挂载
    DATA_MOUNTS=(
        "/data/megastore/SHARE"
        "/data/megastore/Datasets"
        "/data/megastore/Projects"
        "/mnt/nas/Datasets"
        "/mnt/nas/Datasets2"
    )
    
    for mount in "${DATA_MOUNTS[@]}"; do
        if [ -d "$mount" ]; then
            MOUNT_ARGS+=(-v "$mount:$mount")
        fi
    done
    
    # 启动容器
    echo -e "${BLUE}[INFO] 正在启动容器...${NC}"
    
    docker run -itd \
        --name $CONTAINER_NAME \
        --hostname $CONTAINER_HOSTNAME \
        --gpus all \
        --shm-size=16g \
        --ulimit memlock=-1 \
        --ulimit stack=67108864 \
        --user $CURRENT_UID:$CURRENT_GID \
        --network host \
        -p 8888:8888 \
        -p 6006:6006 \
        -p 7860:7860 \
        -p 8501:8501 \
        -e DISPLAY=$DISPLAY \
        -e DOCKER_USER=$CURRENT_USER \
        -e DOCKER_UID=$CURRENT_UID \
        -e DOCKER_GID=$CURRENT_GID \
        -e USER=$CURRENT_USER \
        -e HOME=$CURRENT_HOME \
        -e NVIDIA_VISIBLE_DEVICES=all \
        -e NVIDIA_DRIVER_CAPABILITIES=all \
        -v /tmp/.X11-unix:/tmp/.X11-unix \
        -v /var/run/docker.sock:/var/run/docker.sock \
        "${MOUNT_ARGS[@]}" \
        --restart unless-stopped \
        --ipc=host \
        $IMAGE_NAME
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}[OK] 容器已启动: $CONTAINER_NAME${NC}"
    else
        echo -e "${RED}[ERROR] 容器启动失败${NC}"
        exit 1
    fi
}

# === 配置容器环境 ===
setup_container() {
    echo -e "${BLUE}[INFO] 配置容器环境...${NC}"
    
    # 复制环境配置脚本到容器
    if [ -f "setup-user-env.sh" ]; then
        docker cp setup-user-env.sh $CONTAINER_NAME:/tmp/setup-user-env.sh
        docker exec $CONTAINER_NAME chmod +x /tmp/setup-user-env.sh
        
        # 执行环境配置
        echo -e "${BLUE}[INFO] 执行环境配置脚本...${NC}"
        docker exec $CONTAINER_NAME /tmp/setup-user-env.sh
    fi
    
    # 复制 CUDA 兼容性修复脚本
    if [ -f "fix-cuda-compatibility.sh" ]; then
        docker cp fix-cuda-compatibility.sh $CONTAINER_NAME:/tmp/fix-cuda-compatibility.sh
        docker exec $CONTAINER_NAME chmod +x /tmp/fix-cuda-compatibility.sh
    fi
    
    echo -e "${GREEN}[OK] 容器环境配置完成${NC}"
}

# === 显示使用说明 ===
show_usage() {
    echo ""
    echo "=========================================="
    echo "使用说明"
    echo "=========================================="
    echo "1. 进入容器: ${GREEN}docker exec -it $CONTAINER_NAME bash${NC}"
    echo "2. 快捷进入: ${GREEN}./enter-container.sh${NC}"
    echo "3. 管理容器: ${GREEN}./docker-manage.sh${NC}"
    echo "4. 安装软件: ${GREEN}./container-admin.sh install ffmpeg${NC}"
    echo ""
    echo "容器内已自动配置:"
    echo "  - 用户: $CURRENT_USER (UID: $CURRENT_UID)"
    echo "  - 家目录: $CURRENT_HOME"
    echo "  - Conda 环境: 自动检测并可用"
    echo "  - CUDA 12.8.1 + cuDNN"
    echo "  - sudo 权限: 已配置"
    echo ""
    echo "快速测试:"
    echo "  ${BLUE}docker exec $CONTAINER_NAME whoami${NC}"
    echo "  ${BLUE}docker exec $CONTAINER_NAME conda env list${NC}"
    echo "  ${BLUE}docker exec $CONTAINER_NAME nvidia-smi${NC}"
    echo "  ${BLUE}docker exec $CONTAINER_NAME sudo apt update${NC}"
    echo ""
    echo "=========================================="
}

# === 主执行流程 ===
main() {
    # 显示欢迎信息
    echo -e "${BLUE}[INFO] 开始 Docker CUDA 环境设置${NC}"
    
    # 执行检查
    check_conda
    check_cuda
    check_mounts
    
    # 检查镜像是否存在
    if [[ "$(docker images -q $IMAGE_NAME 2>/dev/null)" == "" ]]; then
        build_image
    else
        echo -e "${GREEN}[OK] 镜像已存在: $IMAGE_NAME${NC}"
    fi
    
    # 启动容器
    start_container
    
    # 配置容器环境
    setup_container
    
    # 显示使用说明
    show_usage
}

# 执行主函数
main