#!/bin/bash
# docker-run.sh - 修复版

set -e  # 遇到错误立即退出

# === 获取当前用户信息 ===
CURRENT_USER=$(whoami)
CURRENT_UID=$(id -u)
CURRENT_GID=$(id -g)
CURRENT_HOME=$(eval echo "~$CURRENT_USER")

echo "=========================================="
echo "Docker CUDA 环境启动脚本 (修复版)"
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
        --build-arg VERSION="2.0.0" \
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
    
    # 构建挂载参数 - 修复挂载路径
    MOUNT_ARGS=(
        # conda 安装目录（使用宿主机路径）
        -v "$CURRENT_HOME/miniconda3:/host_miniconda3"
        
        # 工作空间
        -v "$USER_WORKSPACE:/workspace"
        
        # SSH 配置
        -v "$CURRENT_HOME/.ssh:/home/$CURRENT_USER/.ssh"
        
        # 配置文件
        -v "$CURRENT_HOME/.bashrc:/home/$CURRENT_USER/.bashrc"
        -v "$CURRENT_HOME/.gitconfig:/home/$CURRENT_USER/.gitconfig"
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
    
    # 启动容器 - 关键：不指定 --user 参数，让 entrypoint 处理
    echo -e "${BLUE}[INFO] 正在启动容器...${NC}"
    
    docker run -itd \
        --name $CONTAINER_NAME \
        --hostname $CONTAINER_HOSTNAME \
        --gpus all \
        --shm-size=16g \
        --ulimit memlock=-1 \
        --ulimit stack=67108864 \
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
        -e HOME=/home/$CURRENT_USER \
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

# === 快速修复脚本 ===
quick_fix() {
    echo -e "${BLUE}[INFO] 执行快速修复...${NC}"
    
    # 创建修复脚本
    cat > /tmp/fix_user.sh << 'EOF'
#!/bin/bash
echo "=== 用户修复脚本 ==="

# 获取用户信息
USER_NAME="${DOCKER_USER:-$(whoami)}"
USER_UID="${DOCKER_UID:-1000}"
USER_GID="${DOCKER_GID:-1000}"
USER_HOME="/home/$USER_NAME"

echo "用户: $USER_NAME"
echo "UID: $USER_UID"
echo "GID: $USER_GID"

# 创建组
if ! getent group $USER_GID >/dev/null; then
    echo "创建组: gid=$USER_GID"
    groupadd -g $USER_GID $USER_NAME || \
    groupadd -g $USER_GID "docker_$USER_GID" || true
fi

# 创建用户
if ! id -u $USER_NAME >/dev/null 2>&1; then
    echo "创建用户: $USER_NAME"
    useradd -m -u $USER_UID -g $USER_GID -s /bin/bash $USER_NAME || \
    useradd -m -u $USER_UID -g $USER_GID -s /bin/bash -o $USER_NAME || true
fi

# 设置家目录
if [ ! -d "$USER_HOME" ]; then
    mkdir -p $USER_HOME
fi

# 设置权限
chown -R $USER_UID:$USER_GID $USER_HOME 2>/dev/null || true
chown -R $USER_UID:$USER_GID /workspace 2>/dev/null || true

# 设置 sudo
if command -v sudo >/dev/null 2>&1; then
    echo "$USER_NAME ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/$USER_NAME
    chmod 0440 /etc/sudoers.d/$USER_NAME
fi

# 创建 conda 链接
if [ -d "/host_miniconda3" ] && [ ! -d "$USER_HOME/miniconda3" ]; then
    ln -sf /host_miniconda3 $USER_HOME/miniconda3
fi

echo "=== 修复完成 ==="
echo "当前用户: $(whoami)"
echo "用户ID: $(id -u)"
echo "组ID: $(id -g)"
EOF
    
    chmod +x /tmp/fix_user.sh
    
    # 复制到容器
    docker cp /tmp/fix_user.sh $CONTAINER_NAME:/tmp/fix_user.sh
    docker exec $CONTAINER_NAME chmod +x /tmp/fix_user.sh
    
    # 执行修复（以 root 身份）
    echo -e "${BLUE}[INFO] 在容器内执行用户修复...${NC}"
    docker exec $CONTAINER_NAME /tmp/fix_user.sh
    
    # 重启容器使修复生效
    echo -e "${BLUE}[INFO] 重启容器...${NC}"
    docker restart $CONTAINER_NAME
    
    echo -e "${GREEN}[OK] 快速修复完成${NC}"
}

# === 显示使用说明 ===
show_usage() {
    echo ""
    echo "=========================================="
    echo "使用说明"
    echo "=========================================="
    echo "1. 进入容器: ${GREEN}docker exec -it $CONTAINER_NAME bash${NC}"
    echo "2. 快捷进入: ${GREEN}./enter-container.sh${NC}"
    echo "3. 如果仍有问题，运行快速修复: ${GREEN}./fix-user.sh${NC}"
    echo ""
    echo "容器信息:"
    echo "  - 镜像: $IMAGE_NAME"
    echo "  - 主机名: $CONTAINER_HOSTNAME"
    echo "  - CUDA 12.8.1 + cuDNN"
    echo ""
}

# === 主执行流程 ===
main() {
    # 显示欢迎信息
    echo -e "${BLUE}[INFO] 开始 Docker CUDA 环境设置${NC}"
    
    # 检查镜像是否存在
    if [[ "$(docker images -q $IMAGE_NAME 2> /dev/null)" == "" ]]; then
        build_image
    else
        echo -e "${GREEN}[OK] 镜像已存在: $IMAGE_NAME${NC}"
        read -p "是否重新构建镜像? (y/n): " rebuild
        if [[ $rebuild =~ ^[Yy]$ ]]; then
            build_image
        fi
    fi
    
    # 启动容器
    start_container
    
    # 等待容器启动
    echo -e "${BLUE}[INFO] 等待容器启动...${NC}"
    sleep 3
    
    # 执行快速修复
    quick_fix
    
    # 显示使用说明
    show_usage
}

# 执行主函数
main