#!/bin/bash
# install.sh - 一键安装脚本（修改版）

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}==========================================${NC}"
echo -e "${BLUE}  Docker CUDA 环境一键安装${NC}"
echo -e "${BLUE}==========================================${NC}"
echo ""

# 检查系统
check_system() {
    echo -e "${BLUE}[INFO] 检查系统环境...${NC}"
    
    # 检查操作系统
    if [ -f /etc/os-release ]; then
        . /etc/os-release
        echo -e "操作系统: ${GREEN}$PRETTY_NAME${NC}"
        
        if [[ $ID != "ubuntu" ]]; then
            echo -e "${YELLOW}[WARN] 此脚本主要针对 Ubuntu 系统${NC}"
        fi
    else
        echo -e "${YELLOW}[WARN] 无法检测操作系统${NC}"
    fi
    
    # 检查内核版本
    KERNEL_VERSION=$(uname -r)
    echo -e "内核版本: ${GREEN}$KERNEL_VERSION${NC}"
    
    # 检查内存
    MEMORY_TOTAL=$(free -h | grep Mem | awk '{print $2}')
    echo -e "内存总量: ${GREEN}$MEMORY_TOTAL${NC}"
    
    # 检查磁盘空间
    DISK_SPACE=$(df -h / | awk 'NR==2 {print $4}')
    echo -e "根目录可用空间: ${GREEN}$DISK_SPACE${NC}"
    
    echo ""
}

# 检查 Docker 是否安装
check_docker() {
    echo -e "${BLUE}[INFO] 检查 Docker...${NC}"
    
    if command -v docker &> /dev/null; then
        DOCKER_VERSION=$(docker --version | cut -d' ' -f3 | sed 's/,//')
        echo -e "${GREEN}[OK] Docker 已安装: $DOCKER_VERSION${NC}"
        
        # 检查 Docker 服务状态
        if systemctl is-active --quiet docker; then
            echo -e "${GREEN}[OK] Docker 服务正在运行${NC}"
        else
            echo -e "${YELLOW}[WARN] Docker 服务未运行${NC}"
            sudo systemctl start docker
            echo -e "${GREEN}[OK] Docker 服务已启动${NC}"
        fi
        
        # 检查用户是否在 docker 组
        if groups $USER | grep -q docker; then
            echo -e "${GREEN}[OK] 用户已在 docker 组${NC}"
        else
            echo -e "${YELLOW}[WARN] 用户不在 docker 组${NC}"
            echo -e "${BLUE}[INFO] 将用户添加到 docker 组...${NC}"
            sudo usermod -aG docker $USER
            echo -e "${GREEN}[OK] 用户已添加到 docker 组${NC}"
            echo -e "${YELLOW}[注意] 需要重新登录或运行: newgrp docker${NC}"
        fi
    else
        echo -e "${YELLOW}[WARN] Docker 未安装${NC}"
        install_docker
    fi
    
    echo ""
}

# 安装 Docker
install_docker() {
    echo -e "${BLUE}[INFO] 安装 Docker...${NC}"
    
    read -p "是否安装 Docker? (y/n): " choice
    if [[ ! $choice =~ ^[Yy]$ ]]; then
        echo -e "${YELLOW}[WARN] 跳过 Docker 安装${NC}"
        return
    fi
    
    echo -e "${BLUE}[INFO] 开始安装 Docker...${NC}"
    
    # 卸载旧版本
    sudo apt-get remove -y docker docker-engine docker.io containerd runc
    
    # 安装依赖
    sudo apt-get update
    sudo apt-get install -y \
        apt-transport-https \
        ca-certificates \
        curl \
        gnupg \
        lsb-release
    
    # 添加 Docker GPG 密钥
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg
    
    # 添加 Docker 仓库
    echo \
      "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu \
      $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
    
    # 安装 Docker
    sudo apt-get update
    sudo apt-get install -y docker-ce docker-ce-cli containerd.io
    
    # 启动 Docker 服务
    sudo systemctl enable docker
    sudo systemctl start docker
    
    # 添加用户到 docker 组
    sudo usermod -aG docker $USER
    
    echo -e "${GREEN}[OK] Docker 安装完成${NC}"
    echo -e "${YELLOW}[注意] 需要重新登录或运行: newgrp docker${NC}"
}

# 检查 NVIDIA Docker 运行时
check_nvidia_docker() {
    echo -e "${BLUE}[INFO] 检查 NVIDIA Container Toolkit...${NC}"
    
    if command -v nvidia-smi &> /dev/null; then
        echo -e "${GREEN}[OK] NVIDIA 驱动已安装${NC}"
        
        # 检查 NVIDIA Container Toolkit
        if dpkg -l | grep -q nvidia-container-toolkit; then
            echo -e "${GREEN}[OK] NVIDIA Container Toolkit 已安装${NC}"
        else
            echo -e "${YELLOW}[WARN] NVIDIA Container Toolkit 未安装${NC}"
            install_nvidia_docker
        fi
    else
        echo -e "${YELLOW}[WARN] NVIDIA 驱动未检测到${NC}"
        echo -e "${BLUE}[INFO] 请先安装 NVIDIA 驱动${NC}"
        echo "参考: https://www.nvidia.com/Download/index.aspx"
        echo ""
        
        read -p "是否继续安装其他组件? (y/n): " choice
        if [[ ! $choice =~ ^[Yy]$ ]]; then
            exit 1
        fi
    fi
    
    echo ""
}

# 安装 NVIDIA Docker 运行时
install_nvidia_docker() {
    echo -e "${BLUE}[INFO] 安装 NVIDIA Container Toolkit...${NC}"
    
    read -p "是否安装 NVIDIA Container Toolkit? (y/n): " choice
    if [[ ! $choice =~ ^[Yy]$ ]]; then
        echo -e "${YELLOW}[WARN] 跳过 NVIDIA Container Toolkit 安装${NC}"
        echo -e "${RED}[ERROR] 没有 NVIDIA Container Toolkit，GPU 将不可用${NC}"
        return
    fi
    
    # 添加 NVIDIA 仓库
    distribution=$(. /etc/os-release;echo $ID$VERSION_ID)
    curl -s -L https://nvidia.github.io/nvidia-docker/gpgkey | sudo apt-key add -
    curl -s -L https://nvidia.github.io/nvidia-docker/$distribution/nvidia-docker.list | \
        sudo tee /etc/apt/sources.list.d/nvidia-docker.list
    
    # 安装 NVIDIA Container Toolkit
    sudo apt-get update
    sudo apt-get install -y nvidia-container-toolkit
    
    # 重启 Docker
    sudo systemctl restart docker
    
    echo -e "${GREEN}[OK] NVIDIA Container Toolkit 安装完成${NC}"
}

# 检查 Conda - 修改为只检查当前用户目录下的miniconda3
check_conda() {
    echo -e "${BLUE}[INFO] 检查 Conda...${NC}"
    
    # 只检查当前用户目录下的miniconda3
    USER_CONDA_PATH="$HOME/miniconda3"
    
    # 检查conda是否在PATH中并且路径在用户目录下
    if command -v conda &> /dev/null; then
        # 获取conda实际路径
        CONDA_BIN_PATH=$(which conda)
        CONDA_INSTALL_DIR=$(dirname "$(dirname "$CONDA_BIN_PATH")")
        
        # 检查是否在用户目录下
        if [[ "$CONDA_INSTALL_DIR" == "$USER_CONDA_PATH" ]]; then
            CONDA_VERSION=$(conda --version | cut -d' ' -f2)
            echo -e "${GREEN}[OK] Conda 已安装（用户目录）: $CONDA_VERSION${NC}"
            echo -e "${GREEN}[INFO] Conda 路径: $USER_CONDA_PATH${NC}"
            return 0
        else
            echo -e "${YELLOW}[WARN] 检测到conda在其他位置: $CONDA_INSTALL_DIR${NC}"
            echo -e "${BLUE}[INFO] 本脚本要求conda安装在用户目录: $USER_CONDA_PATH${NC}"
            
            read -p "是否在用户目录重新安装 Miniconda? (y/n): " choice
            if [[ $choice =~ ^[Yy]$ ]]; then
                install_miniconda
            else
                echo -e "${YELLOW}[WARN] 跳过 Conda 安装${NC}"
                echo -e "${RED}[注意] Docker容器将无法使用conda环境${NC}"
                return 1
            fi
        fi
    else
        # 直接检查用户目录下是否有miniconda3
        if [ -d "$USER_CONDA_PATH" ] && [ -f "$USER_CONDA_PATH/bin/conda" ]; then
            # 虽然conda不在PATH中，但用户目录下存在
            echo -e "${GREEN}[OK] 检测到用户目录下有conda安装${NC}"
            echo -e "${BLUE}[INFO] 请将conda添加到PATH或重新安装${NC}"
            
            read -p "是否将conda添加到PATH? (y/n): " choice
            if [[ $choice =~ ^[Yy]$ ]]; then
                echo "export PATH=\"$USER_CONDA_PATH/bin:\$PATH\"" >> ~/.bashrc
                source ~/.bashrc
                echo -e "${GREEN}[OK] conda已添加到PATH${NC}"
                CONDA_VERSION=$($USER_CONDA_PATH/bin/conda --version 2>/dev/null | cut -d' ' -f2 || echo "未知")
                echo -e "${GREEN}[OK] Conda版本: $CONDA_VERSION${NC}"
            else
                read -p "是否重新安装 Miniconda? (y/n): " reinstall
                if [[ $reinstall =~ ^[Yy]$ ]]; then
                    install_miniconda
                else
                    echo -e "${YELLOW}[WARN] 跳过 Conda 安装${NC}"
                    echo -e "${RED}[注意] Docker容器将无法使用conda环境${NC}"
                    return 1
                fi
            fi
        else
            echo -e "${YELLOW}[WARN] 未在用户目录找到conda安装${NC}"
            echo -e "${BLUE}[INFO] 将在用户目录安装 Miniconda: $USER_CONDA_PATH${NC}"
            
            read -p "是否安装 Miniconda? (y/n): " choice
            if [[ $choice =~ ^[Yy]$ ]]; then
                install_miniconda
            else
                echo -e "${YELLOW}[WARN] 跳过 Conda 安装${NC}"
                echo -e "${RED}[注意] Docker容器将无法使用conda环境${NC}"
                return 1
            fi
        fi
    fi
    
    echo ""
}

# 安装 Miniconda - 强制安装到用户目录
install_miniconda() {
    echo -e "${BLUE}[INFO] 安装 Miniconda...${NC}"
    
    # 检查是否已经存在
    if [ -d "$HOME/miniconda3" ]; then
        echo -e "${YELLOW}[WARN] 用户目录已存在miniconda3${NC}"
        read -p "是否备份并重新安装? (y/n): " backup_choice
        
        if [[ $backup_choice =~ ^[Yy]$ ]]; then
            BACKUP_PATH="$HOME/miniconda3_backup_$(date +%Y%m%d_%H%M%S)"
            echo "备份到: $BACKUP_PATH"
            mv "$HOME/miniconda3" "$BACKUP_PATH"
        else
            echo -e "${YELLOW}[WARN] 使用现有安装${NC}"
            
            # 初始化现有安装
            if [ -f "$HOME/miniconda3/bin/conda" ]; then
                echo "初始化现有conda..."
                $HOME/miniconda3/bin/conda init bash
                echo -e "${GREEN}[OK] Miniconda 初始化完成${NC}"
                echo -e "${YELLOW}[注意] 需要重新打开终端或运行: source ~/.bashrc${NC}"
            fi
            return
        fi
    fi
    
    # 下载 Miniconda
    echo "下载 Miniconda..."
    wget https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh -O /tmp/miniconda.sh
    
    # 安装 Miniconda 到用户目录
    echo "安装 Miniconda 到用户目录..."
    bash /tmp/miniconda.sh -b -p $HOME/miniconda3
    
    # 初始化 Conda
    echo "初始化 Conda..."
    $HOME/miniconda3/bin/conda init bash
    
    # 配置conda不自动激活base环境
    $HOME/miniconda3/bin/conda config --set auto_activate_base false
    
    # 清理
    rm /tmp/miniconda.sh
    
    echo -e "${GREEN}[OK] Miniconda 安装完成${NC}"
    echo -e "${GREEN}[INFO] Miniconda 安装路径: $HOME/miniconda3${NC}"
    echo -e "${YELLOW}[注意] 需要重新打开终端或运行: source ~/.bashrc${NC}"
}

# 安装项目文件
install_project_files() {
    echo -e "${BLUE}[INFO] 安装项目文件...${NC}"
    
    # 创建项目目录
    PROJECT_DIR="$HOME/docker-cuda-ubuntu22"
    mkdir -p $PROJECT_DIR
    
    # 复制文件到项目目录
    SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
    
    if [ "$SCRIPT_DIR" != "$PROJECT_DIR" ]; then
        echo -e "${BLUE}[INFO] 复制文件到 $PROJECT_DIR...${NC}"
        
        # 复制所有脚本文件
        cp -f $SCRIPT_DIR/Dockerfile $PROJECT_DIR/ 2>/dev/null || true
        cp -f $SCRIPT_DIR/*.sh $PROJECT_DIR/ 2>/dev/null || true
        cp -f $SCRIPT_DIR/*.yml $PROJECT_DIR/ 2>/dev/null || true
        cp -f $SCRIPT_DIR/*.py $PROJECT_DIR/ 2>/dev/null || true
        
        # 复制 examples 目录
        if [ -d "$SCRIPT_DIR/examples" ]; then
            cp -rf $SCRIPT_DIR/examples $PROJECT_DIR/
        fi
        
        # 复制 config 目录
        if [ -d "$SCRIPT_DIR/config" ]; then
            cp -rf $SCRIPT_DIR/config $PROJECT_DIR/
        fi
    fi
    
    cd $PROJECT_DIR
    
    # 给脚本执行权限
    chmod +x *.sh
    
    # 创建工作目录
    mkdir -p $HOME/docker_workspace
    
    echo -e "${GREEN}[OK] 项目文件安装完成${NC}"
    echo -e "项目目录: ${GREEN}$PROJECT_DIR${NC}"
    echo ""
}

# 测试安装
test_installation() {
    echo -e "${BLUE}[INFO] 测试安装...${NC}"
    
    # 测试 Docker
    echo -e "${BLUE}[INFO] 测试 Docker...${NC}"
    if docker run --rm hello-world &> /dev/null; then
        echo -e "${GREEN}[OK] Docker 测试通过${NC}"
    else
        echo -e "${RED}[ERROR] Docker 测试失败${NC}"
    fi
    
    # 测试 NVIDIA Docker
    echo -e "${BLUE}[INFO] 测试 NVIDIA Docker...${NC}"
    if docker run --rm --gpus all nvidia/cuda:11.0-base nvidia-smi &> /dev/null; then
        echo -e "${GREEN}[OK] NVIDIA Docker 测试通过${NC}"
    else
        echo -e "${YELLOW}[WARN] NVIDIA Docker 测试失败${NC}"
        echo -e "${BLUE}[INFO] GPU 可能不可用，但 CPU 模式仍可用${NC}"
    fi
    
    # 测试 Conda
    echo -e "${BLUE}[INFO] 测试 Conda...${NC}"
    if command -v conda &> /dev/null; then
        CONDA_PATH=$(dirname "$(dirname "$(which conda)")")
        if [[ "$CONDA_PATH" == "$HOME/miniconda3" ]]; then
            echo -e "${GREEN}[OK] Conda 测试通过（用户目录）${NC}"
            echo "Conda版本: $(conda --version)"
        else
            echo -e "${YELLOW}[WARN] Conda 不在用户目录: $CONDA_PATH${NC}"
        fi
    else
        echo -e "${YELLOW}[WARN] Conda 命令未找到${NC}"
    fi
    
    echo ""
}

# 显示使用说明
show_usage() {
    echo -e "${BLUE}==========================================${NC}"
    echo -e "${GREEN}✅ 安装完成！${NC}"
    echo -e "${BLUE}==========================================${NC}"
    echo ""
    echo -e "${GREEN}使用方法:${NC}"
    echo "  1. 进入项目目录: ${BLUE}cd ~/docker-cuda-ubuntu22${NC}"
    echo "  2. 创建容器: ${BLUE}./docker-run.sh${NC}"
    echo "  3. 进入容器: ${BLUE}./enter-container.sh${NC}"
    echo "  4. 管理容器: ${BLUE}./docker-manage.sh${NC}"
    echo "  5. 安装软件: ${BLUE}./container-admin.sh install ffmpeg${NC}"
    echo ""
    echo -e "${GREEN}容器特性:${NC}"
    echo "  - Ubuntu 22.04 LTS"
    echo "  - CUDA 12.8.1 + cuDNN"
    echo "  - 自动挂载用户目录的 Conda 环境"
    echo "  - 支持多用户独立容器"
    echo "  - sudo 权限已配置"
    echo "  - 持久化存储"
    echo ""
    echo -e "${GREEN}数据目录:${NC}"
    echo "  - 工作目录: ${BLUE}~/docker_workspace${NC}"
    echo "  - 项目目录: ${BLUE}~/docker-cuda-ubuntu22${NC}"
    echo "  - Conda 环境: ${BLUE}~/miniconda3${NC}"
    echo ""
    echo -e "${YELLOW}重要说明:${NC}"
    echo "  1. Conda 必须安装在用户目录: ${BLUE}~/miniconda3${NC}"
    echo "  2. 如果conda安装在其他位置，脚本会提示重新安装"
    echo "  3. Docker容器会自动挂载用户目录下的conda"
    echo ""
    echo -e "${YELLOW}注意事项:${NC}"
    echo "  1. 首次使用需要运行 ./docker-run.sh 创建容器"
    echo "  2. 如果用户不在 docker 组，需要重新登录"
    echo "  3. 确保 NVIDIA 驱动版本与 CUDA 12.8.1 兼容"
    echo "  4. 容器内可以使用 sudo 安装系统软件包"
    echo ""
    echo -e "${BLUE}==========================================${NC}"
    echo -e "更多信息请查看 README.md"
    echo -e "${BLUE}==========================================${NC}"
}

# 主执行
main() {
    echo -e "${BLUE}[INFO] 开始 Docker CUDA 环境安装...${NC}"
    echo ""
    
    # 执行检查
    check_system
    check_docker
    check_nvidia_docker
    
    # 检查conda（强制要求用户目录安装）
    echo -e "${BLUE}==========================================${NC}"
    echo -e "${BLUE}  Conda 安装检查${NC}"
    echo -e "${BLUE}==========================================${NC}"
    echo -e "${YELLOW}[注意] 本脚本要求conda必须安装在用户目录: ~/miniconda3${NC}"
    echo -e "${YELLOW}[注意] 如果conda安装在其他位置，请重新安装${NC}"
    echo ""
    check_conda
    
    # 安装项目文件
    install_project_files
    
    # 测试安装
    test_installation
    
    # 显示使用说明
    show_usage
}

# 执行主函数
main