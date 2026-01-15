#!/bin/bash
# fix-user.sh - 快速修复用户问题

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 获取当前用户容器
CURRENT_USER=$(whoami)
CONTAINER_NAME="${CURRENT_USER}_cuda_ubuntu22"

echo -e "${BLUE}==========================================${NC}"
echo -e "${BLUE}  用户问题快速修复工具${NC}"
echo -e "${BLUE}==========================================${NC}"

# 检查容器状态
check_container() {
    if [ "$(docker ps -q -f name=$CONTAINER_NAME)" ]; then
        return 0
    else
        return 1
    fi
}

# 显示当前状态
show_status() {
    echo -e "${BLUE}[INFO] 检查当前状态...${NC}"
    
    if check_container; then
        echo -e "${GREEN}[OK] 容器正在运行${NC}"
        
        # 检查容器内用户
        echo -e "${BLUE}[INFO] 容器内用户信息:${NC}"
        docker exec $CONTAINER_NAME bash -c "
            echo '当前用户: \$(whoami)'
            echo '用户ID: \$(id -u)'
            echo '组ID: \$(id -g)'
            echo ''
            echo '用户是否存在:'
            if id -u $CURRENT_USER >/dev/null 2>&1; then
                echo '  ✅ 用户 $CURRENT_USER 存在'
            else
                echo '  ❌ 用户 $CURRENT_USER 不存在'
            fi
            echo ''
            echo '家目录:'
            ls -la /home/
        "
    else
        echo -e "${RED}[ERROR] 容器未运行${NC}"
        exit 1
    fi
}

# 方法1：直接修复容器内用户
fix_container_user() {
    echo -e "${BLUE}[INFO] 方法1：直接修复容器内用户...${NC}"
    
    # 创建修复脚本
    cat > /tmp/fix_container_user.sh << 'EOF'
#!/bin/bash
set -e

USER_NAME="$1"
USER_UID="$2"
USER_GID="$3"

echo "=== 修复用户: $USER_NAME ==="

# 1. 创建组
echo "1. 创建组 (GID: $USER_GID)..."
if getent group $USER_GID >/dev/null; then
    echo "  组 $USER_GID 已存在"
    GROUP_NAME=$(getent group $USER_GID | cut -d: -f1)
    echo "  组名: $GROUP_NAME"
else
    # 尝试用用户名创建组
    if groupadd -g $USER_GID $USER_NAME 2>/dev/null; then
        echo "  ✅ 创建组成功: $USER_NAME (GID: $USER_GID)"
    else
        # 尝试用其他名称创建组
        GROUP_NAME="docker_${USER_GID}"
        if groupadd -g $USER_GID $GROUP_NAME 2>/dev/null; then
            echo "  ✅ 创建组成功: $GROUP_NAME (GID: $USER_GID)"
        else
            echo "  ⚠️  组创建失败，但继续..."
        fi
    fi
fi

# 2. 创建用户
echo "2. 创建用户 (UID: $USER_UID)..."
if id -u $USER_NAME >/dev/null 2>&1; then
    echo "  ✅ 用户 $USER_NAME 已存在"
else
    # 获取组名
    GROUP_NAME=$(getent group $USER_GID | cut -d: -f1)
    
    if [ -z "$GROUP_NAME" ]; then
        GROUP_NAME=$USER_GID
    fi
    
    # 创建用户
    if useradd -m -u $USER_UID -g $GROUP_NAME -s /bin/bash $USER_NAME 2>/dev/null; then
        echo "  ✅ 创建用户成功: $USER_NAME (UID: $USER_UID, GID: $USER_GID)"
    else
        # 尝试使用 -o 选项（允许重复 UID）
        if useradd -m -u $USER_UID -g $GROUP_NAME -s /bin/bash -o $USER_NAME 2>/dev/null; then
            echo "  ✅ 创建用户成功 (使用 -o 选项)"
        else
            echo "  ⚠️  用户创建失败，但继续..."
        fi
    fi
fi

# 3. 创建家目录
echo "3. 创建家目录..."
USER_HOME="/home/$USER_NAME"
if [ ! -d "$USER_HOME" ]; then
    mkdir -p $USER_HOME
    echo "  ✅ 创建家目录: $USER_HOME"
fi

# 4. 设置权限
echo "4. 设置权限..."
chown -R $USER_UID:$USER_GID $USER_HOME 2>/dev/null || true
chown -R $USER_UID:$USER_GID /workspace 2>/dev/null || true
echo "  ✅ 权限设置完成"

# 5. 配置 sudo
echo "5. 配置 sudo..."
if command -v sudo >/dev/null 2>&1; then
    echo "$USER_NAME ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/$USER_NAME
    chmod 0440 /etc/sudoers.d/$USER_NAME
    echo "  ✅ sudo 配置完成"
fi

# 6. 创建 conda 链接
echo "6. 链接 conda..."
if [ -d "/host_miniconda3" ] && [ ! -L "$USER_HOME/miniconda3" ]; then
    ln -sf /host_miniconda3 $USER_HOME/miniconda3
    echo "  ✅ conda 链接创建完成"
fi

# 7. 修复 bashrc
echo "7. 修复 .bashrc..."
if [ ! -f "$USER_HOME/.bashrc" ]; then
    cp /etc/skel/.bashrc $USER_HOME/.bashrc
    chown $USER_UID:$USER_GID $USER_HOME/.bashrc
    echo "  ✅ .bashrc 修复完成"
fi

echo ""
echo "=== 修复完成 ==="
echo "用户: $USER_NAME"
echo "家目录: $USER_HOME"
echo "可以正常使用了!"
EOF
    
    chmod +x /tmp/fix_container_user.sh
    
    # 复制到容器并以 root 身份执行
    docker cp /tmp/fix_container_user.sh $CONTAINER_NAME:/tmp/fix_container_user.sh
    docker exec $CONTAINER_NAME chmod +x /tmp/fix_container_user.sh
    
    echo -e "${BLUE}[INFO] 在容器内执行修复...${NC}"
    docker exec -u root $CONTAINER_NAME /tmp/fix_container_user.sh "$CURRENT_USER" "$(id -u)" "$(id -g)"
    
    echo -e "${GREEN}[OK] 容器内用户修复完成${NC}"
}

# 方法2：重新创建容器
recreate_container() {
    echo -e "${BLUE}[INFO] 方法2：重新创建容器...${NC}"
    
    read -p "是否重新创建容器? (y/n): " choice
    if [[ ! $choice =~ ^[Yy]$ ]]; then
        return
    fi
    
    # 停止并删除容器
    if check_container; then
        docker stop $CONTAINER_NAME
        docker rm $CONTAINER_NAME
    fi
    
    # 重新运行 docker-run.sh
    if [ -f "docker-run.sh" ]; then
        ./docker-run.sh
    else
        echo -e "${RED}[ERROR] docker-run.sh 不存在${NC}"
    fi
}

# 方法3：使用临时解决方案
temp_fix() {
    echo -e "${BLUE}[INFO] 方法3：临时解决方案...${NC}"
    
    cat > /tmp/temp_entrypoint.sh << 'EOF'
#!/bin/bash
# 临时入口脚本

# 设置用户环境变量
export USER=dujing
export HOME=/home/dujing
export PATH=/usr/local/cuda/bin:$PATH

# 设置 PS1 提示符
export PS1='(${CONDA_DEFAULT_ENV:-base}) \u@\h:\w\$ '

# 进入工作目录
cd /workspace

# 启动 bash
exec /bin/bash
EOF
    
    chmod +x /tmp/temp_entrypoint.sh
    docker cp /tmp/temp_entrypoint.sh $CONTAINER_NAME:/tmp/temp_entrypoint.sh
    
    echo -e "${GREEN}[OK] 临时脚本已创建${NC}"
    echo -e "${BLUE}[INFO] 使用以下命令进入容器:${NC}"
    echo "  docker exec -it $CONTAINER_NAME /tmp/temp_entrypoint.sh"
}

# 主菜单
show_menu() {
    echo ""
    echo -e "${BLUE}==========================================${NC}"
    echo -e "${BLUE}  请选择修复方法${NC}"
    echo -e "${BLUE}==========================================${NC}"
    echo -e "${GREEN}1.${NC} 显示当前状态"
    echo -e "${GREEN}2.${NC} 直接修复容器内用户 (推荐)"
    echo -e "${GREEN}3.${NC} 重新创建容器"
    echo -e "${GREEN}4.${NC} 临时解决方案"
    echo -e "${GREEN}5.${NC} 进入容器测试"
    echo -e "${GREEN}6.${NC} 退出"
    echo -e "${BLUE}==========================================${NC}"
}

# 进入容器测试
test_container() {
    echo -e "${BLUE}[INFO] 测试进入容器...${NC}"
    
    if check_container; then
        echo -e "${GREEN}[OK] 正在进入容器...${NC}"
        docker exec -it $CONTAINER_NAME bash -c "
            echo '=== 测试信息 ==='
            echo '用户: \$(whoami)'
            echo 'UID: \$(id -u)'
            echo 'GID: \$(id -g)'
            echo '家目录: \$HOME'
            echo '当前目录: \$(pwd)'
            echo ''
            echo '环境变量:'
            echo 'USER=\$USER'
            echo 'HOME=\$HOME'
            echo ''
            echo '=== 测试完成 ==='
            exec bash
        "
    else
        echo -e "${RED}[ERROR] 容器未运行${NC}"
    fi
}

# 主循环
main() {
    while true; do
        show_menu
        read -p "请选择 (1-6): " choice
        
        case $choice in
            1) show_status ;;
            2) fix_container_user ;;
            3) recreate_container ;;
            4) temp_fix ;;
            5) test_container ;;
            6)
                echo -e "${GREEN}[INFO] 退出修复工具${NC}"
                exit 0
                ;;
            *)
                echo -e "${RED}[ERROR] 无效选择${NC}"
                ;;
        esac
        
        echo ""
        read -p "按 Enter 键继续..." dummy
    done
}

# 执行主函数
main