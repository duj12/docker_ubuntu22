#!/bin/bash
# docker-manage.sh - Docker 容器管理工具

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 获取当前用户容器
CURRENT_USER=$(whoami)
CONTAINER_NAME="${CURRENT_USER}_cuda_ubuntu22"

# 显示菜单
show_menu() {
    clear
    echo -e "${BLUE}==========================================${NC}"
    echo -e "${BLUE}   Docker CUDA 容器管理工具${NC}"
    echo -e "${BLUE}==========================================${NC}"
    echo -e "当前用户: ${GREEN}$CURRENT_USER${NC}"
    echo -e "容器名称: ${GREEN}$CONTAINER_NAME${NC}"
    echo -e "${BLUE}==========================================${NC}"
    echo -e "${GREEN}1.${NC} 创建/重启我的容器"
    echo -e "${GREEN}2.${NC} 进入我的容器"
    echo -e "${GREEN}3.${NC} 停止我的容器"
    echo -e "${GREEN}4.${NC} 删除我的容器"
    echo -e "${GREEN}5.${NC} 查看容器状态"
    echo -e "${GREEN}6.${NC} 查看容器日志"
    echo -e "${GREEN}7.${NC} 查看资源使用"
    echo -e "${GREEN}8.${NC} 重启容器"
    echo -e "${GREEN}9.${NC} 更新容器配置"
    echo -e "${GREEN}10.${NC} 查看所有用户容器"
    echo -e "${GREEN}11.${NC} 容器权限管理"
    echo -e "${GREEN}12.${NC} 退出"
    echo -e "${BLUE}==========================================${NC}"
}

# 检查容器是否存在
check_container_exists() {
    if [ "$(docker ps -aq -f name=$CONTAINER_NAME)" ]; then
        return 0
    else
        return 1
    fi
}

# 检查容器是否运行
check_container_running() {
    if [ "$(docker ps -q -f name=$CONTAINER_NAME)" ]; then
        return 0
    else
        return 1
    fi
}

# 1. 创建/重启容器
create_container() {
    echo -e "${BLUE}[INFO] 创建/重启容器...${NC}"
    
    if check_container_exists; then
        echo -e "${YELLOW}[WARN] 容器已存在，停止并移除...${NC}"
        docker stop $CONTAINER_NAME >/dev/null 2>&1
        docker rm $CONTAINER_NAME >/dev/null 2>&1
    fi
    
    # 运行 docker-run.sh
    if [ -f "docker-run.sh" ]; then
        bash docker-run.sh
    else
        echo -e "${RED}[ERROR] docker-run.sh 不存在${NC}"
        return 1
    fi
    
    read -p "按 Enter 键继续..."
}

# 2. 进入容器
enter_container() {
    if check_container_running; then
        echo -e "${BLUE}[INFO] 进入容器 $CONTAINER_NAME...${NC}"
        docker exec -it $CONTAINER_NAME bash
    else
        echo -e "${RED}[ERROR] 容器未运行${NC}"
        read -p "是否启动容器? (y/n): " choice
        if [[ $choice =~ ^[Yy]$ ]]; then
            docker start $CONTAINER_NAME
            sleep 2
            docker exec -it $CONTAINER_NAME bash
        fi
    fi
}

# 3. 停止容器
stop_container() {
    if check_container_running; then
        echo -e "${BLUE}[INFO] 停止容器 $CONTAINER_NAME...${NC}"
        docker stop $CONTAINER_NAME
        echo -e "${GREEN}[OK] 容器已停止${NC}"
    else
        echo -e "${YELLOW}[WARN] 容器未运行${NC}"
    fi
    read -p "按 Enter 键继续..."
}

# 4. 删除容器
remove_container() {
    if check_container_exists; then
        echo -e "${YELLOW}[WARN] 确认删除容器 $CONTAINER_NAME?${NC}"
        read -p "这将删除所有容器数据 (y/n): " choice
        if [[ $choice =~ ^[Yy]$ ]]; then
            docker stop $CONTAINER_NAME >/dev/null 2>&1
            docker rm $CONTAINER_NAME >/dev/null 2>&1
            echo -e "${GREEN}[OK] 容器已删除${NC}"
        fi
    else
        echo -e "${YELLOW}[WARN] 容器不存在${NC}"
    fi
    read -p "按 Enter 键继续..."
}

# 5. 查看容器状态
show_container_status() {
    clear
    echo -e "${BLUE}==========================================${NC}"
    echo -e "${BLUE}  容器状态: $CONTAINER_NAME${NC}"
    echo -e "${BLUE}==========================================${NC}"
    
    if check_container_exists; then
        # 显示容器信息
        echo -e "${BLUE}[容器信息]${NC}"
        docker ps -a --format "table {{.Names}}\t{{.Status}}\t{{.Image}}\t{{.Ports}}" | grep -E "(NAMES|$CONTAINER_NAME)"
        echo ""
        
        # 显示运行状态
        if check_container_running; then
            echo -e "${GREEN}[状态] 正在运行${NC}"
            
            # 显示资源使用
            echo -e "${BLUE}[资源使用]${NC}"
            docker stats $CONTAINER_NAME --no-stream --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.NetIO}}\t{{.BlockIO}}"
            echo ""
            
            # 显示用户信息
            echo -e "${BLUE}[用户信息]${NC}"
            docker exec $CONTAINER_NAME bash -c "
                echo '用户: \$(whoami)'
                echo 'UID: \$(id -u)'
                echo 'GID: \$(id -g)'
                echo '家目录: \$HOME'
            "
            echo ""
            
            # 显示 conda 环境
            echo -e "${BLUE}[Conda 环境]${NC}"
            docker exec $CONTAINER_NAME bash -c "conda env list 2>/dev/null || echo 'conda 未找到'"
            echo ""
            
            # 显示 CUDA 信息
            echo -e "${BLUE}[CUDA 信息]${NC}"
            docker exec $CONTAINER_NAME bash -c "nvidia-smi --query-gpu=name,driver_version,memory.total --format=csv,noheader 2>/dev/null || echo 'CUDA 不可用'"
            
        else
            echo -e "${YELLOW}[状态] 已停止${NC}"
        fi
    else
        echo -e "${RED}[ERROR] 容器不存在${NC}"
    fi
    
    echo ""
    read -p "按 Enter 键继续..."
}

# 6. 查看容器日志
show_container_logs() {
    if check_container_exists; then
        echo -e "${BLUE}[INFO] 显示容器日志 (最后50行)...${NC}"
        docker logs --tail 50 $CONTAINER_NAME
        echo ""
        
        echo -e "${BLUE}==========================================${NC}"
        echo -e "${GREEN}1.${NC} 实时查看日志"
        echo -e "${GREEN}2.${NC} 查看全部日志"
        echo -e "${GREEN}3.${NC} 返回"
        echo -e "${BLUE}==========================================${NC}"
        
        read -p "请选择: " log_choice
        
        case $log_choice in
            1)
                echo -e "${BLUE}[INFO] 开始实时日志查看 (Ctrl+C 退出)...${NC}"
                docker logs -f $CONTAINER_NAME
                ;;
            2)
                echo -e "${BLUE}[INFO] 显示全部日志...${NC}"
                docker logs $CONTAINER_NAME
                ;;
        esac
    else
        echo -e "${RED}[ERROR] 容器不存在${NC}"
    fi
    read -p "按 Enter 键继续..."
}

# 7. 查看资源使用
show_resource_usage() {
    if check_container_running; then
        echo -e "${BLUE}[INFO] 容器资源使用情况...${NC}"
        echo -e "${YELLOW}[提示] 按 Ctrl+C 退出${NC}"
        docker stats $CONTAINER_NAME
    else
        echo -e "${RED}[ERROR] 容器未运行${NC}"
        read -p "按 Enter 键继续..."
    fi
}

# 8. 重启容器
restart_container() {
    if check_container_exists; then
        echo -e "${BLUE}[INFO] 重启容器 $CONTAINER_NAME...${NC}"
        docker restart $CONTAINER_NAME
        echo -e "${GREEN}[OK] 容器已重启${NC}"
    else
        echo -e "${RED}[ERROR] 容器不存在${NC}"
    fi
    read -p "按 Enter 键继续..."
}

# 9. 更新容器配置
update_container_config() {
    if check_container_running; then
        echo -e "${BLUE}[INFO] 更新容器配置...${NC}"
        
        # 复制并执行配置脚本
        if [ -f "setup-user-env.sh" ]; then
            docker cp setup-user-env.sh $CONTAINER_NAME:/tmp/setup-user-env.sh
            docker exec $CONTAINER_NAME chmod +x /tmp/setup-user-env.sh
            docker exec $CONTAINER_NAME /tmp/setup-user-env.sh
            echo -e "${GREEN}[OK] 容器配置已更新${NC}"
        else
            echo -e "${RED}[ERROR] setup-user-env.sh 不存在${NC}"
        fi
    else
        echo -e "${RED}[ERROR] 容器未运行${NC}"
    fi
    read -p "按 Enter 键继续..."
}

# 10. 查看所有用户容器
list_all_containers() {
    echo -e "${BLUE}[INFO] 所有用户容器...${NC}"
    echo -e "${BLUE}==========================================${NC}"
    docker ps -a --format "table {{.Names}}\t{{.Status}}\t{{.Image}}\t{{.CreatedAt}}\t{{.Ports}}" | head -20
    echo ""
    
    # 统计信息
    total=$(docker ps -aq | wc -l)
    running=$(docker ps -q | wc -l)
    echo -e "容器总数: ${GREEN}$total${NC}"
    echo -e "运行中: ${GREEN}$running${NC}"
    echo -e "已停止: ${RED}$((total - running))${NC}"
    
    read -p "按 Enter 键继续..."
}

# 11. 容器权限管理
manage_permissions() {
    if [ -f "container-admin.sh" ]; then
        echo -e "${BLUE}[INFO] 启动容器权限管理...${NC}"
        ./container-admin.sh
    else
        echo -e "${RED}[ERROR] container-admin.sh 不存在${NC}"
        read -p "按 Enter 键继续..."
    fi
}

# 主循环
main() {
    while true; do
        show_menu
        read -p "请选择操作 (1-12): " choice
        
        case $choice in
            1) create_container ;;
            2) enter_container ;;
            3) stop_container ;;
            4) remove_container ;;
            5) show_container_status ;;
            6) show_container_logs ;;
            7) show_resource_usage ;;
            8) restart_container ;;
            9) update_container_config ;;
            10) list_all_containers ;;
            11) manage_permissions ;;
            12)
                echo -e "${GREEN}[INFO] 退出管理工具${NC}"
                exit 0
                ;;
            *)
                echo -e "${RED}[ERROR] 无效选择${NC}"
                read -p "按 Enter 键继续..."
                ;;
        esac
    done
}

# 执行主函数
main