#!/bin/bash
# container-admin.sh - 容器权限管理工具

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 获取当前用户容器
CURRENT_USER=$(whoami)
CONTAINER_NAME="${CURRENT_USER}_cuda_ubuntu22"

# 显示帮助
show_help() {
    echo -e "${BLUE}==========================================${NC}"
    echo -e "${BLUE}  容器权限管理工具${NC}"
    echo -e "${BLUE}==========================================${NC}"
    echo -e "用法: ${GREEN}$0 [命令] [参数]${NC}"
    echo ""
    echo -e "${GREEN}命令:${NC}"
    echo -e "  ${GREEN}root${NC}          以 root 身份进入容器"
    echo -e "  ${GREEN}install <包>${NC}  在容器中安装软件包"
    echo -e "  ${GREEN}update${NC}        更新容器中的包列表"
    echo -e "  ${GREEN}upgrade${NC}       升级容器中的软件包"
    echo -e "  ${GREEN}fix-perms${NC}     修复容器内权限问题"
    echo -e "  ${GREEN}add-sudo${NC}      为当前用户添加 sudo 权限"
    echo -e "  ${GREEN}check${NC}         检查容器状态和权限"
    echo -e "  ${GREEN}clean${NC}         清理容器内的缓存"
    echo -e "  ${GREEN}exec <命令>${NC}   在容器内执行命令"
    echo -e "  ${GREEN}help${NC}          显示此帮助信息"
    echo ""
    echo -e "${GREEN}示例:${NC}"
    echo -e "  ${BLUE}$0 install ffmpeg${NC}"
    echo -e "  ${BLUE}$0 install \"ffmpeg git vim\"${NC}"
    echo -e "  ${BLUE}$0 root${NC}"
    echo -e "  ${BLUE}$0 update${NC}"
    echo -e "  ${BLUE}$0 check${NC}"
    echo -e "${BLUE}==========================================${NC}"
}

# 检查容器状态
check_container() {
    if [ "$(docker ps -q -f name=$CONTAINER_NAME)" ]; then
        return 0
    else
        return 1
    fi
}

# 1. 以 root 身份进入容器
enter_root() {
    if check_container; then
        echo -e "${BLUE}[INFO] 以 root 身份进入容器 $CONTAINER_NAME...${NC}"
        docker exec -u root -it $CONTAINER_NAME bash
    else
        echo -e "${RED}[ERROR] 容器未运行${NC}"
        exit 1
    fi
}

# 2. 安装软件包
install_package() {
    if [ -z "$1" ]; then
        echo -e "${RED}[ERROR] 请指定要安装的软件包${NC}"
        echo "用法: $0 install <package-name>"
        exit 1
    fi
    
    if check_container; then
        echo -e "${BLUE}[INFO] 在容器 $CONTAINER_NAME 中安装 $1...${NC}"
        
        # 更新包列表并安装
        docker exec -u root $CONTAINER_NAME bash -c \
            "apt-get update && apt-get install -y $1"
        
        if [ $? -eq 0 ]; then
            echo -e "${GREEN}[OK] $1 安装成功${NC}"
        else
            echo -e "${RED}[ERROR] $1 安装失败${NC}"
            exit 1
        fi
    else
        echo -e "${RED}[ERROR] 容器未运行${NC}"
        exit 1
    fi
}

# 3. 更新包列表
update_packages() {
    if check_container; then
        echo -e "${BLUE}[INFO] 更新容器 $CONTAINER_NAME 的包列表...${NC}"
        
        docker exec -u root $CONTAINER_NAME apt-get update
        
        if [ $? -eq 0 ]; then
            echo -e "${GREEN}[OK] 包列表已更新${NC}"
        else
            echo -e "${RED}[ERROR] 包列表更新失败${NC}"
            exit 1
        fi
    else
        echo -e "${RED}[ERROR] 容器未运行${NC}"
        exit 1
    fi
}

# 4. 升级软件包
upgrade_packages() {
    if check_container; then
        echo -e "${BLUE}[INFO] 升级容器 $CONTAINER_NAME 中的软件包...${NC}"
        
        docker exec -u root $CONTAINER_NAME apt-get upgrade -y
        
        if [ $? -eq 0 ]; then
            echo -e "${GREEN}[OK] 软件包已升级${NC}"
        else
            echo -e "${RED}[ERROR] 软件包升级失败${NC}"
            exit 1
        fi
    else
        echo -e "${RED}[ERROR] 容器未运行${NC}"
        exit 1
    fi
}

# 5. 修复权限
fix_permissions() {
    if check_container; then
        echo -e "${BLUE}[INFO] 修复容器权限...${NC}"
        
        docker exec -u root $CONTAINER_NAME bash -c "
            # 确保用户存在
            if ! id -u $CURRENT_USER >/dev/null 2>&1; then
                echo '创建用户: $CURRENT_USER'
                groupadd -g $(id -g) $CURRENT_USER
                useradd -m -u $(id -u) -g $(id -g) -s /bin/bash $CURRENT_USER
            fi
            
            # 安装 sudo 如果不存在
            if ! command -v sudo &> /dev/null; then
                echo '安装 sudo...'
                apt-get update && apt-get install -y sudo
            fi
            
            # 添加用户到 sudo 组
            echo '添加用户到 sudo 组...'
            usermod -aG sudo $CURRENT_USER
            
            # 配置免密码 sudo
            echo '配置免密码 sudo...'
            echo '$CURRENT_USER ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/$CURRENT_USER
            chmod 0440 /etc/sudoers.d/$CURRENT_USER
            
            # 修复工作目录权限
            echo '修复工作目录权限...'
            chown -R $CURRENT_USER:$CURRENT_USER /workspace
            chown -R $CURRENT_USER:$CURRENT_USER /home/$CURRENT_USER/workspace
            
            echo '✅ 权限修复完成'
        "
        
        echo -e "${GREEN}[OK] 权限修复完成${NC}"
    else
        echo -e "${RED}[ERROR] 容器未运行${NC}"
        exit 1
    fi
}

# 6. 添加 sudo 权限
add_sudo() {
    if check_container; then
        echo -e "${BLUE}[INFO] 为用户 $CURRENT_USER 添加 sudo 权限...${NC}"
        
        docker exec -u root $CONTAINER_NAME bash -c "
            apt-get update && apt-get install -y sudo
            usermod -aG sudo $CURRENT_USER
            echo '$CURRENT_USER ALL=(ALL) NOPASSWD:ALL' >> /etc/sudoers.d/$CURRENT_USER
            chmod 0440 /etc/sudoers.d/$CURRENT_USER
        "
        
        echo -e "${GREEN}[OK] sudo 权限已添加${NC}"
    else
        echo -e "${RED}[ERROR] 容器未运行${NC}"
        exit 1
    fi
}

# 7. 检查容器状态和权限
check_status() {
    if check_container; then
        echo -e "${BLUE}[INFO] 检查容器状态和权限...${NC}"
        
        docker exec $CONTAINER_NAME bash -c "
            echo -e '\033[0;34m==========================================\033[0m'
            echo -e '\033[0;34m  容器状态检查\033[0m'
            echo -e '\033[0;34m==========================================\033[0m'
            
            echo '用户信息:'
            echo '  用户: \$(whoami)'
            echo '  UID: \$(id -u)'
            echo '  GID: \$(id -g)'
            echo '  家目录: \$HOME'
            echo ''
            
            echo '系统信息:'
            echo '  主机名: \$(hostname)'
            echo '  系统: \$(cat /etc/os-release | grep PRETTY_NAME | cut -d= -f2)'
            echo '  内核: \$(uname -r)'
            echo ''
            
            echo '权限检查:'
            if command -v sudo &> /dev/null; then
                echo '  ✅ sudo 已安装'
                sudo -n true 2>/dev/null && echo '  ✅ sudo 免密码可用' || echo '  ⚠️  sudo 需要密码'
            else
                echo '  ❌ sudo 未安装'
            fi
            
            # 检查常用工具
            echo ''
            echo '常用工具检查:'
            tools=(\"ffmpeg\" \"git\" \"vim\" \"curl\" \"wget\" \"python3\" \"pip3\" \"conda\")
            for tool in \"\${tools[@]}\"; do
                if command -v \$tool &> /dev/null; then
                    echo \"  ✅ \$tool: 已安装\"
                else
                    echo \"  ❌ \$tool: 未安装\"
                fi
            done
            
            # 检查 CUDA
            echo ''
            echo 'CUDA 检查:'
            if command -v nvidia-smi &> /dev/null; then
                echo '  ✅ NVIDIA 驱动可用'
            else
                echo '  ❌ NVIDIA 驱动不可用'
            fi
            
            if command -v nvcc &> /dev/null; then
                nvcc_version=\$(nvcc --version | grep release | awk '{print \$6}')
                echo \"  ✅ CUDA 编译器可用: \$nvcc_version\"
            else
                echo '  ❌ CUDA 编译器不可用'
            fi
            
            echo -e '\033[0;34m==========================================\033[0m'
        "
    else
        echo -e "${RED}[ERROR] 容器未运行${NC}"
        exit 1
    fi
}

# 8. 清理容器缓存
clean_container() {
    if check_container; then
        echo -e "${BLUE}[INFO] 清理容器缓存...${NC}"
        
        docker exec -u root $CONTAINER_NAME bash -c "
            echo '清理 apt 缓存...'
            apt-get clean
            apt-get autoclean
            apt-get autoremove -y
            
            echo '清理 conda 缓存...'
            if command -v conda &> /dev/null; then
                conda clean --all -y
            fi
            
            echo '清理 pip 缓存...'
            if command -v pip3 &> /dev/null; then
                pip3 cache purge
            fi
            
            echo '清理临时文件...'
            rm -rf /tmp/*
            rm -rf /var/tmp/*
            
            echo '清理日志文件...'
            find /var/log -type f -name '*.log' -delete
            
            echo '✅ 缓存清理完成'
        "
        
        echo -e "${GREEN}[OK] 容器缓存已清理${NC}"
    else
        echo -e "${RED}[ERROR] 容器未运行${NC}"
        exit 1
    fi
}

# 9. 执行命令
exec_command() {
    if [ -z "$1" ]; then
        echo -e "${RED}[ERROR] 请指定要执行的命令${NC}"
        echo "用法: $0 exec <command>"
        exit 1
    fi
    
    if check_container; then
        echo -e "${BLUE}[INFO] 在容器中执行命令: $1${NC}"
        docker exec $CONTAINER_NAME bash -c "$1"
    else
        echo -e "${RED}[ERROR] 容器未运行${NC}"
        exit 1
    fi
}

# 主逻辑
case "$1" in
    "root")
        enter_root
        ;;
    "install")
        shift
        install_package "$@"
        ;;
    "update")
        update_packages
        ;;
    "upgrade")
        upgrade_packages
        ;;
    "fix-perms")
        fix_permissions
        ;;
    "add-sudo")
        add_sudo
        ;;
    "check")
        check_status
        ;;
    "clean")
        clean_container
        ;;
    "exec")
        shift
        exec_command "$*"
        ;;
    "help"|"-h"|"--help")
        show_help
        ;;
    *)
        echo -e "${RED}[ERROR] 未知命令: $1${NC}"
        echo ""
        show_help
        exit 1
        ;;
esac