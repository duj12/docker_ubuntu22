#!/bin/bash
# setup-user-env.sh - 容器内用户环境配置脚本

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}==========================================${NC}"
echo -e "${BLUE}  用户环境自动配置${NC}"
echo -e "${BLUE}==========================================${NC}"

# 获取环境变量
USER_NAME="${DOCKER_USER:-$USER}"
USER_HOME="${HOME:-/home/$USER_NAME}"
USER_UID="${DOCKER_UID:-$(id -u)}"
USER_GID="${DOCKER_GID:-$(id -g)}"

echo -e "用户: ${GREEN}$USER_NAME${NC}"
echo -e "家目录: ${GREEN}$USER_HOME${NC}"
echo -e "UID: ${GREEN}$USER_UID${NC}, GID: ${GREEN}$USER_GID${NC}"
echo ""

# 确保用户存在
if ! id -u $USER_NAME >/dev/null 2>&1; then
    echo -e "${YELLOW}[WARN] 用户不存在，创建用户...${NC}"
    groupadd -f -g $USER_GID $USER_NAME 2>/dev/null || true
    useradd -m -u $USER_UID -g $USER_GID -s /bin/bash $USER_NAME 2>/dev/null || true
fi

# 切换到用户家目录
cd $USER_HOME

# 配置 conda 环境
setup_conda() {
    echo -e "${BLUE}[INFO] 配置 conda 环境...${NC}"
    
    # 查找 conda
    CONDA_PATHS=(
        "$USER_HOME/miniconda3"
        "$USER_HOME/anaconda3"
        "$USER_HOME/conda"
        "$USER_HOME/.conda"
    )
    
    local found_conda=""
    for path in "${CONDA_PATHS[@]}"; do
        if [ -d "$path" ]; then
            found_conda="$path"
            echo -e "${GREEN}[OK] 找到 conda: $found_conda${NC}"
            break
        fi
    done
    
    if [ -n "$found_conda" ]; then
        # 添加 conda 到 PATH
        export PATH="$found_conda/bin:$PATH"
        
        # 初始化 conda
        if [ -f "$found_conda/etc/profile.d/conda.sh" ]; then
            source "$found_conda/etc/profile.d/conda.sh"
            echo -e "${GREEN}[OK] conda 初始化成功${NC}"
        else
            export PATH="$found_conda/bin:$PATH"
            echo -e "${YELLOW}[WARN] conda.sh 不存在，手动添加 PATH${NC}"
        fi
        
        # 创建 .condarc 如果不存在
        if [ ! -f "$USER_HOME/.condarc" ]; then
            echo -e "${BLUE}[INFO] 创建 .condarc 配置文件...${NC}"
            cat > $USER_HOME/.condarc << 'CONDARCEOF'
channels:
  - defaults
  - conda-forge
  - pytorch
  - nvidia
envs_dirs:
  - $HOME/miniconda3/envs
  - $HOME/anaconda3/envs
  - $HOME/.conda/envs
auto_activate_base: false
auto_update_conda: false
auto_stack: false
notify_outdated_conda: false
report_errors: false
channel_priority: flexible
CONDARCEOF
            echo -e "${GREEN}[OK] .condarc 配置完成${NC}"
        fi
        
        # 显示环境
        echo ""
        echo -e "${BLUE}[INFO] conda 环境列表:${NC}"
        conda info --envs 2>/dev/null || echo -e "${YELLOW}[WARN] conda 命令未找到${NC}"
    else
        echo -e "${YELLOW}[WARN] 未找到 conda 安装${NC}"
        echo -e "${BLUE}[INFO] 可以在容器内安装 miniconda:${NC}"
        echo "  wget https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh"
        echo "  bash Miniconda3-latest-Linux-x86_64.sh -b -p ~/miniconda3"
        echo "  source ~/miniconda3/etc/profile.d/conda.sh"
    fi
    
    echo ""
}

# 配置 bash 环境
setup_bash() {
    echo -e "${BLUE}[INFO] 配置 bash 环境...${NC}"
    
    # 确保 .bashrc 存在
    if [ ! -f "$USER_HOME/.bashrc" ]; then
        echo -e "${YELLOW}[WARN] .bashrc 不存在，从 skel 复制...${NC}"
        cp /etc/skel/.bashrc $USER_HOME/.bashrc
        chown $USER_UID:$USER_GID $USER_HOME/.bashrc
    fi
    
    # 添加自定义配置
    if ! grep -q "Docker Ubuntu22" $USER_HOME/.bashrc; then
        echo -e "${BLUE}[INFO] 添加 Docker Ubuntu22 环境配置...${NC}"
        cat >> $USER_HOME/.bashrc << 'BASHRCEOF'

# ==========================================
# Docker Ubuntu22 环境配置
# ==========================================
export PS1='\[\e[1;32m\]\u@\h\[\e[0m\]:\[\e[1;34m\]\w\[\e[0m\]\$ '
export CUDA_HOME=/usr/local/cuda
export PATH=$CUDA_HOME/bin:$PATH
export LD_LIBRARY_PATH=$CUDA_HOME/lib64:$LD_LIBRARY_PATH
export CUDA_VISIBLE_DEVICES=0,1,2,3  # 默认使用所有 GPU

# Conda 配置
if [ -d "$HOME/miniconda3" ]; then
    export PATH="$HOME/miniconda3/bin:$PATH"
    source "$HOME/miniconda3/etc/profile.d/conda.sh" 2>/dev/null
elif [ -d "$HOME/anaconda3" ]; then
    export PATH="$HOME/anaconda3/bin:$PATH"
    source "$HOME/anaconda3/etc/profile.d/conda.sh" 2>/dev/null
fi

# Python 配置
export PYTHONDONTWRITEBYTECODE=1
export PYTHONUNBUFFERED=1
export PYTHONIOENCODING=utf-8

# 别名
alias ll='ls -la'
alias lh='ls -lah'
alias ..='cd ..'
alias ...='cd ../..'
alias c='clear'
alias gpu='nvidia-smi'
alias gpu-watch='watch -n 1 nvidia-smi'
alias ports='netstat -tulpn'
alias df='df -h'
alias du='du -h'
alias free='free -h'

# 函数
mkcd() { mkdir -p "$1" && cd "$1"; }
gpu-mem() { nvidia-smi --query-gpu=memory.used,memory.free,memory.total --format=csv; }
conda-activate() { conda activate "$1" 2>/dev/null || echo "环境 $1 不存在"; }

echo ""
echo "=== Docker CUDA 环境 ==="
echo "系统: Ubuntu 22.04"
echo "CUDA: 12.8.1"
echo "用户: $(whoami)"
echo "路径: $(pwd)"
echo "conda: $(which conda 2>/dev/null || echo '未安装')"
echo "GPU: $(nvidia-smi --query-gpu=name --format=csv,noheader 2>/dev/null | head -1 || echo '未检测到')"
echo ""
BASHRCEOF
        echo -e "${GREEN}[OK] bash 环境配置完成${NC}"
    else
        echo -e "${GREEN}[OK] bash 环境已配置${NC}"
    fi
    
    echo ""
}

# 检查 CUDA
check_cuda() {
    echo -e "${BLUE}[INFO] 检查 CUDA 环境...${NC}"
    
    if command -v nvidia-smi &> /dev/null; then
        echo -e "${GREEN}[OK] NVIDIA 驱动可用${NC}"
        echo -e "${BLUE}[INFO] GPU 信息:${NC}"
        nvidia-smi --query-gpu=index,name,memory.total,driver_version --format=csv
    else
        echo -e "${YELLOW}[WARN] NVIDIA 驱动不可用${NC}"
    fi
    
    if command -v nvcc &> /dev/null; then
        echo -e "${GREEN}[OK] CUDA 编译器可用${NC}"
        cuda_version=$(nvcc --version | grep release | awk '{print $6}')
        echo -e "${BLUE}[INFO] CUDA 版本: $cuda_version${NC}"
    else
        echo -e "${YELLOW}[WARN] CUDA 编译器不可用${NC}"
    fi
    
    echo ""
}

# 创建测试脚本
create_test_script() {
    echo -e "${BLUE}[INFO] 创建环境测试脚本...${NC}"
    
    cat > /tmp/test_environment.py << 'PYTHONEOF'
import os
import sys
import platform
import subprocess
import json

print("=" * 70)
print("环境测试脚本")
print("=" * 70)

# 系统信息
print("\n📋 系统信息:")
print(f"  操作系统: {platform.system()} {platform.release()}")
print(f"  架构: {platform.machine()}")
print(f"  主机名: {platform.node()}")
print(f"  Python版本: {sys.version}")
print(f"  用户: {os.getenv('USER', 'unknown')}")
print(f"  家目录: {os.getenv('HOME', 'unknown')}")
print(f"  工作目录: {os.getcwd()}")

# 检查 conda
print("\n🐍 Conda 信息:")
conda_paths = [
    os.path.expanduser("~/miniconda3"),
    os.path.expanduser("~/anaconda3"),
    os.path.expanduser("~/.conda"),
]
conda_found = False
for path in conda_paths:
    if os.path.exists(path):
        print(f"  ✅ Conda路径: {path}")
        conda_found = True
        break
if not conda_found:
    print("  ❌ Conda: 未找到")

# 检查 CUDA
print("\n🎮 CUDA 信息:")
try:
    # 尝试通过 nvidia-smi 获取信息
    result = subprocess.run(['nvidia-smi', '--query-gpu=name,memory.total,driver_version', 
                           '--format=csv,noheader'], capture_output=True, text=True)
    if result.returncode == 0:
        gpu_info = result.stdout.strip().split(', ')
        if gpu_info:
            print(f"  ✅ GPU: {gpu_info[0]}")
            print(f"  显存: {gpu_info[1]}")
            print(f"  驱动版本: {gpu_info[2]}")
    else:
        print("  ❌ NVIDIA驱动: 不可用")
except Exception as e:
    print(f"  ❌ NVIDIA驱动检查失败: {e}")

# 检查 PyTorch
print("\n🔥 PyTorch 信息:")
try:
    import torch
    print(f"  ✅ PyTorch版本: {torch.__version__}")
    print(f"  CUDA可用: {torch.cuda.is_available()}")
    if torch.cuda.is_available():
        print(f"  CUDA版本: {torch.version.cuda}")
        print(f"  cuDNN版本: {torch.backends.cudnn.version() if hasattr(torch.backends.cudnn, 'version') else 'N/A'}")
        print(f"  设备数量: {torch.cuda.device_count()}")
        for i in range(torch.cuda.device_count()):
            print(f"  设备{i}: {torch.cuda.get_device_name(i)}")
            print(f"    显存: {torch.cuda.get_device_properties(i).total_memory / 1024**3:.2f} GB")
except ImportError:
    print("  ❌ PyTorch: 未安装")
except Exception as e:
    print(f"  ❌ PyTorch检查失败: {e}")

# 检查 TensorFlow
print("\n📊 TensorFlow 信息:")
try:
    import tensorflow as tf
    print(f"  ✅ TensorFlow版本: {tf.__version__}")
    gpus = tf.config.list_physical_devices('GPU')
    print(f"  GPU数量: {len(gpus)}")
    if gpus:
        for i, gpu in enumerate(gpus):
            print(f"  设备{i}: {gpu.name}")
            details = tf.config.experimental.get_device_details(gpu)
            if details:
                print(f"    计算能力: {details.get('compute_capability', 'N/A')}")
except ImportError:
    print("  ❌ TensorFlow: 未安装")
except Exception as e:
    print(f"  ❌ TensorFlow检查失败: {e}")

# 检查 JAX
print("\n⚡ JAX 信息:")
try:
    import jax
    print(f"  ✅ JAX版本: {jax.__version__}")
    devices = jax.devices()
    print(f"  设备数量: {len(devices)}")
    for device in devices:
        print(f"  设备: {device.device_kind}")
        if hasattr(device, 'client'):
            print(f"    平台: {device.client.platform}")
except ImportError:
    print("  ❌ JAX: 未安装")
except Exception as e:
    print(f"  ❌ JAX检查失败: {e}")

# 检查常用库
print("\n📚 其他库信息:")
libraries = [
    ("numpy", "np"),
    ("pandas", "pd"),
    ("scipy", "sp"),
    ("sklearn", "sklearn"),
    ("matplotlib", "plt"),
    ("seaborn", "sns"),
    ("tqdm", "tqdm"),
    ("pillow", "PIL"),
    ("opencv", "cv2"),
]

for lib_name, lib_alias in libraries:
    try:
        exec(f"import {lib_name} as {lib_alias}")
        version = eval(f"{lib_alias}.__version__")
        print(f"  ✅ {lib_name}: {version}")
    except ImportError:
        print(f"  ❌ {lib_name}: 未安装")
    except AttributeError:
        print(f"  ✅ {lib_name}: 已安装")

print("\n" + "=" * 70)
print("✅ 环境检查完成")
print("=" * 70)
PYTHONEOF
    
    echo -e "${GREEN}[OK] 测试脚本已创建: /tmp/test_environment.py${NC}"
    echo -e "${BLUE}[INFO] 运行测试: ${GREEN}python /tmp/test_environment.py${NC}"
    echo ""
}

# 创建常用命令脚本
create_command_scripts() {
    echo -e "${BLUE}[INFO] 创建常用命令脚本...${NC}"
    
    # GPU 监控脚本
    cat > /tmp/gpu_monitor.sh << 'GPUEOF'
#!/bin/bash
# GPU 监控脚本

echo "GPU 监控 - 按 Ctrl+C 退出"
echo ""

# 设置刷新间隔（秒）
INTERVAL=${1:-2}

while true; do
    clear
    echo "=========================================="
    echo "GPU 状态监控 - $(date '+%Y-%m-%d %H:%M:%S')"
    echo "=========================================="
    
    # 显示 GPU 状态
    nvidia-smi --query-gpu=index,name,temperature.gpu,utilization.gpu,utilization.memory,memory.total,memory.used,memory.free --format=csv
    
    echo ""
    echo "=========================================="
    echo "进程监控:"
    nvidia-smi --query-compute-apps=pid,process_name,gpu_uuid,used_memory --format=csv
    
    echo ""
    echo "刷新间隔: ${INTERVAL}秒"
    echo "=========================================="
    
    sleep $INTERVAL
done
GPUEOF
    
    chmod +x /tmp/gpu_monitor.sh
    
    # 环境备份脚本
    cat > /tmp/backup_env.sh << 'BACKUPEOF'
#!/bin/bash
# 环境备份脚本

BACKUP_DIR="${1:-$HOME/env_backup}"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

echo "环境备份脚本"
echo "备份目录: $BACKUP_DIR/$TIMESTAMP"
echo ""

mkdir -p "$BACKUP_DIR/$TIMESTAMP"

# 备份 conda 环境
if command -v conda &> /dev/null; then
    echo "备份 conda 环境..."
    conda env list | grep -v "^#" | awk '{print $1}' | while read env_name; do
        if [ "$env_name" != "base" ]; then
            echo "  备份环境: $env_name"
            conda activate "$env_name"
            conda env export --no-builds > "$BACKUP_DIR/$TIMESTAMP/${env_name}_environment.yaml"
            pip freeze > "$BACKUP_DIR/$TIMESTAMP/${env_name}_requirements.txt"
            conda deactivate
        fi
    done
    echo "  ✅ conda 环境备份完成"
fi

# 备份 pip 全局包
echo "备份 pip 全局包..."
pip freeze > "$BACKUP_DIR/$TIMESTAMP/global_requirements.txt" 2>/dev/null || true
echo "  ✅ pip 包备份完成"

# 备份 bash 配置
echo "备份 bash 配置..."
cp ~/.bashrc "$BACKUP_DIR/$TIMESTAMP/bashrc.bak" 2>/dev/null || true
echo "  ✅ bash 配置备份完成"

echo ""
echo "✅ 备份完成!"
echo "备份文件保存在: $BACKUP_DIR/$TIMESTAMP"
BACKUPEOF
    
    chmod +x /tmp/backup_env.sh
    
    echo -e "${GREEN}[OK] 常用命令脚本已创建${NC}"
    echo ""
}

# 主执行
main() {
    echo -e "${BLUE}[INFO] 开始配置用户环境...${NC}"
    
    setup_conda
    setup_bash
    check_cuda
    create_test_script
    create_command_scripts
    
    echo -e "${BLUE}==========================================${NC}"
    echo -e "${GREEN}✅ 配置完成！${NC}"
    echo -e "${BLUE}==========================================${NC}"
    echo ""
    echo -e "${GREEN}下一步操作:${NC}"
    echo "  1. 重新加载配置: ${BLUE}source ~/.bashrc${NC}"
    echo "  2. 激活 conda 环境: ${BLUE}conda activate <env_name>${NC}"
    echo "  3. 运行环境测试: ${BLUE}python /tmp/test_environment.py${NC}"
    echo "  4. 监控 GPU: ${BLUE}/tmp/gpu_monitor.sh${NC}"
    echo "  5. 备份环境: ${BLUE}/tmp/backup_env.sh${NC}"
    echo ""
    echo -e "${GREEN}提示:${NC}"
    echo "  - 所有 conda 环境都会保存在宿主机家目录"
    echo "  - 容器重启后环境保持不变"
    echo "  - 支持多用户使用，每个用户有独立的容器"
    echo "  - 可以使用 sudo 安装系统软件包"
    echo ""
    echo -e "${BLUE}==========================================${NC}"
}

# 执行主函数
main