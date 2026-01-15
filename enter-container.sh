#!/bin/bash
# enter-container.sh - 修复版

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
echo -e "${BLUE}  进入 CUDA 容器${NC}"
echo -e "${BLUE}==========================================${NC}"
echo -e "用户: ${GREEN}$CURRENT_USER${NC}"
echo -e "容器: ${GREEN}$CONTAINER_NAME${NC}"
echo ""

# 检查容器状态
if [ "$(docker ps -q -f name=$CONTAINER_NAME)" ]; then
    echo -e "${GREEN}[OK] 容器正在运行${NC}"
    
    # 检查容器内用户是否存在
    echo -e "${BLUE}[INFO] 检查容器内用户配置...${NC}"
    
    # 运行用户检查
    docker exec $CONTAINER_NAME bash -c "
        if id -u $CURRENT_USER >/dev/null 2>&1; then
            echo '用户 $CURRENT_USER 存在'
            exit 0
        else
            echo '用户 $CURRENT_USER 不存在'
            exit 1
        fi
    " > /dev/null 2>&1
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}[OK] 容器内用户配置正常${NC}"
        echo -e "${BLUE}[INFO] 进入容器...${NC}"
        
        # 正常进入
        if [ $# -eq 0 ]; then
            docker exec -it $CONTAINER_NAME bash
        else
            docker exec -it $CONTAINER_NAME "$@"
        fi
    else
        echo -e "${YELLOW}[WARN] 容器内用户配置有问题${NC}"
        echo -e "${BLUE}[INFO] 使用修复模式进入...${NC}"
        
        # 使用修复模式进入
        docker exec -it $CONTAINER_NAME bash -c "
            # 临时设置用户环境
            export USER=$CURRENT_USER
            export HOME=/home/$CURRENT_USER
            export PS1='(${CONDA_DEFAULT_ENV:-base}) \u@\h:\w\$ '
            
            # 如果家目录不存在，创建它
            if [ ! -d \"\$HOME\" ]; then
                mkdir -p \$HOME
            fi
            
            cd /workspace
            echo '=== 注意 ==='
            echo '用户配置不完整，但可以临时使用'
            echo '要彻底修复，请运行: ./fix-user.sh'
            echo ''
            exec bash
        "
    fi
    
elif [ "$(docker ps -aq -f status=exited -f name=$CONTAINER_NAME)" ]; then
    echo -e "${YELLOW}[WARN] 容器已停止，启动容器...${NC}"
    docker start $CONTAINER_NAME
    sleep 2
    
    if [ "$(docker ps -q -f name=$CONTAINER_NAME)" ]; then
        echo -e "${GREEN}[OK] 容器已启动${NC}"
        echo -e "${BLUE}[INFO] 进入容器...${NC}"
        
        # 等待用户创建完成
        sleep 1
        
        if [ $# -eq 0 ]; then
            docker exec -it $CONTAINER_NAME bash
        else
            docker exec -it $CONTAINER_NAME "$@"
        fi
    else
        echo -e "${RED}[ERROR] 容器启动失败${NC}"
        docker logs $CONTAINER_NAME --tail 20
    fi
else
    echo -e "${RED}[ERROR] 容器不存在${NC}"
    echo ""
    echo "请先创建容器:"
    echo "  ${GREEN}./docker-run.sh${NC}"
    echo ""
    
    # 询问是否创建容器
    read -p "是否现在创建容器? (y/n): " choice
    if [[ $choice =~ ^[Yy]$ ]]; then
        if [ -f "docker-run.sh" ]; then
            ./docker-run.sh
        else
            echo -e "${RED}[ERROR] docker-run.sh 不存在${NC}"
            exit 1
        fi
    else
        exit 1
    fi
fi