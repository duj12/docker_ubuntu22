#!/bin/bash
# fix-cuda-compatibility.sh - CUDA 兼容性修复脚本

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}==========================================${NC}"
echo -e "${BLUE}  CUDA 兼容性修复脚本${NC}"
echo -e "${BLUE}==========================================${NC}"

# 检查当前激活的环境
if [ -z "$CONDA_DEFAULT_ENV" ]; then
    echo -e "${YELLOW}[WARN] 请先激活 conda 环境${NC}"
    echo "用法: conda activate <env_name>"
    echo ""
    
    # 显示可用环境
    if command -v conda &> /dev/null; then
        echo "可用的 conda 环境:"
        conda env list
        echo ""
        read -p "请输入要修复的环境名称: " env_name
        if [ -n "$env_name" ]; then
            conda activate "$env_name"
        else
            exit 1
        fi
    else
        exit 1
    fi
fi

echo -e "当前环境: ${GREEN}$CONDA_DEFAULT_ENV${NC}"
echo -e "CUDA 版本: ${GREEN}12.8.1${NC}"
echo ""

# 检查 PyTorch 是否已安装
check_pytorch() {
    echo -e "${BLUE}[INFO] 检查 PyTorch...${NC}"
    
    if python -c "import torch; print(torch.__version__)" 2>/dev/null; then
        pytorch_version=$(python -c "import torch; print(torch.__version__)")
        cuda_available=$(python -c "import torch; print(torch.cuda.is_available())")
        
        echo -e "  PyTorch 版本: ${GREEN}$pytorch_version${NC}"
        echo -e "  CUDA 可用: ${GREEN}$cuda_available${NC}"
        
        if [ "$cuda_available" = "False" ]; then
            echo -e "  ${YELLOW}[WARN] CUDA 不可用，可能需要重新安装 PyTorch${NC}"
            return 1
        else
            cuda_version=$(python -c "import torch; print(torch.version.cuda)" 2>/dev/null || echo "未知")
            echo -e "  CUDA 版本: ${GREEN}$cuda_version${NC}"
            return 0
        fi
    else
        echo -e "  ${YELLOW}[WARN] PyTorch 未安装${NC}"
        return 2
    fi
}

# 检查 TensorFlow 是否已安装
check_tensorflow() {
    echo -e "${BLUE}[INFO] 检查 TensorFlow...${NC}"
    
    if python -c "import tensorflow as tf; print(tf.__version__)" 2>/dev/null; then
        tf_version=$(python -c "import tensorflow as tf; print(tf.__version__)")
        gpu_count=$(python -c "import tensorflow as tf; print(len(tf.config.list_physical_devices('GPU')))")
        
        echo -e "  TensorFlow 版本: ${GREEN}$tf_version${NC}"
        echo -e "  GPU 数量: ${GREEN}$gpu_count${NC}"
        
        if [ "$gpu_count" -eq 0 ]; then
            echo -e "  ${YELLOW}[WARN] TensorFlow GPU 不可用${NC}"
            return 1
        else
            return 0
        fi
    else
        echo -e "  ${YELLOW}[WARN] TensorFlow 未安装${NC}"
        return 2
    fi
}

# 修复 PyTorch
fix_pytorch() {
    echo ""
    echo -e "${BLUE}[INFO] PyTorch 修复选项${NC}"
    echo "1. 重新安装 PyTorch (CUDA 12.1 兼容)"
    echo "2. 重新安装 PyTorch (CUDA 11.8 兼容)"
    echo "3. 安装 PyTorch Nightly (CUDA 12.1)"
    echo "4. 仅安装 CPU 版本"
    echo "5. 跳过 PyTorch 修复"
    echo ""
    
    read -p "请选择 (1-5): " choice
    
    case $choice in
        1)
            echo -e "${BLUE}[INFO] 安装 PyTorch (CUDA 12.1 兼容)...${NC}"
            pip uninstall torch torchvision torchaudio torchtext torchdata -y
            pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu121
            echo -e "${GREEN}[OK] PyTorch CUDA 12.1 安装完成${NC}"
            ;;
        2)
            echo -e "${BLUE}[INFO] 安装 PyTorch (CUDA 11.8 兼容)...${NC}"
            pip uninstall torch torchvision torchaudio torchtext torchdata -y
            pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu118
            echo -e "${GREEN}[OK] PyTorch CUDA 11.8 安装完成${NC}"
            ;;
        3)
            echo -e "${BLUE}[INFO] 安装 PyTorch Nightly (CUDA 12.1)...${NC}"
            pip uninstall torch torchvision torchaudio torchtext torchdata -y
            pip install --pre torch torchvision torchaudio --index-url https://download.pytorch.org/whl/nightly/cu121
            echo -e "${GREEN}[OK] PyTorch Nightly 安装完成${NC}"
            ;;
        4)
            echo -e "${BLUE}[INFO] 安装 PyTorch (CPU 版本)...${NC}"
            pip uninstall torch torchvision torchaudio torchtext torchdata -y
            pip install torch torchvision torchaudio
            echo -e "${GREEN}[OK] PyTorch CPU 版本安装完成${NC}"
            ;;
        5)
            echo -e "${YELLOW}[WARN] 跳过 PyTorch 修复${NC}"
            ;;
        *)
            echo -e "${RED}[ERROR] 无效选择${NC}"
            fix_pytorch
            ;;
    esac
}

# 修复 TensorFlow
fix_tensorflow() {
    echo ""
    echo -e "${BLUE}[INFO] TensorFlow 修复选项${NC}"
    echo "1. 安装 TensorFlow 2.15 (CUDA 12.0 兼容)"
    echo "2. 安装 TensorFlow 2.14 (CUDA 11.8 兼容)"
    echo "3. 安装 TensorFlow 2.13 (CUDA 11.8 兼容)"
    echo "4. 安装 TensorFlow CPU 版本"
    echo "5. 跳过 TensorFlow 修复"
    echo ""
    
    read -p "请选择 (1-5): " choice
    
    case $choice in
        1)
            echo -e "${BLUE}[INFO] 安装 TensorFlow 2.15 (CUDA 12.0)...${NC}"
            pip uninstall tensorflow tensorflow-gpu keras -y
            pip install tensorflow[and-cuda]==2.15.*
            echo -e "${GREEN}[OK] TensorFlow 2.15 安装完成${NC}"
            ;;
        2)
            echo -e "${BLUE}[INFO] 安装 TensorFlow 2.14 (CUDA 11.8)...${NC}"
            pip uninstall tensorflow tensorflow-gpu keras -y
            pip install tensorflow[and-cuda]==2.14.*
            echo -e "${GREEN}[OK] TensorFlow 2.14 安装完成${NC}"
            ;;
        3)
            echo -e "${BLUE}[INFO] 安装 TensorFlow 2.13 (CUDA 11.8)...${NC}"
            pip uninstall tensorflow tensorflow-gpu keras -y
            pip install tensorflow[and-cuda]==2.13.*
            echo -e "${GREEN}[OK] TensorFlow 2.13 安装完成${NC}"
            ;;
        4)
            echo -e "${BLUE}[INFO] 安装 TensorFlow CPU 版本...${NC}"
            pip uninstall tensorflow tensorflow-gpu keras -y
            pip install tensorflow
            echo -e "${GREEN}[OK] TensorFlow CPU 版本安装完成${NC}"
            ;;
        5)
            echo -e "${YELLOW}[WARN] 跳过 TensorFlow 修复${NC}"
            ;;
        *)
            echo -e "${RED}[ERROR] 无效选择${NC}"
            fix_tensorflow
            ;;
    esac
}

# 安装 CUDA 工具包
install_cuda_toolkit() {
    echo ""
    echo -e "${BLUE}[INFO] 安装 CUDA 工具包...${NC}"
    
    # 检查是否已安装
    if command -v nvcc &> /dev/null; then
        echo -e "${GREEN}[OK] CUDA 编译器已安装${NC}"
        return 0
    fi
    
    echo "1. 安装 CUDA 工具包 12.1"
    echo "2. 安装 CUDA 工具包 11.8"
    echo "3. 跳过 CUDA 工具包安装"
    echo ""
    
    read -p "请选择 (1-3): " choice
    
    case $choice in
        1)
            echo -e "${BLUE}[INFO] 安装 CUDA 工具包 12.1...${NC}"
            apt-get update && apt-get install -y cuda-toolkit-12-1
            echo -e "${GREEN}[OK] CUDA 工具包 12.1 安装完成${NC}"
            ;;
        2)
            echo -e "${BLUE}[INFO] 安装 CUDA 工具包 11.8...${NC}"
            apt-get update && apt-get install -y cuda-toolkit-11-8
            echo -e "${GREEN}[OK] CUDA 工具包 11.8 安装完成${NC}"
            ;;
        3)
            echo -e "${YELLOW}[WARN] 跳过 CUDA 工具包安装${NC}"
            ;;
        *)
            echo -e "${RED}[ERROR] 无效选择${NC}"
            install_cuda_toolkit
            ;;
    esac
}

# 检查环境变量
check_env_vars() {
    echo ""
    echo -e "${BLUE}[INFO] 检查环境变量...${NC}"
    
    # 检查 CUDA_HOME
    if [ -z "$CUDA_HOME" ]; then
        echo -e "${YELLOW}[WARN] CUDA_HOME 未设置${NC}"
        echo "export CUDA_HOME=/usr/local/cuda" >> ~/.bashrc
        echo -e "${GREEN}[OK] 已添加 CUDA_HOME 到 .bashrc${NC}"
    else
        echo -e "${GREEN}[OK] CUDA_HOME: $CUDA_HOME${NC}"
    fi
    
    # 检查 LD_LIBRARY_PATH
    if echo $LD_LIBRARY_PATH | grep -q "/usr/local/cuda/lib64"; then
        echo -e "${GREEN}[OK] LD_LIBRARY_PATH 包含 CUDA 库路径${NC}"
    else
        echo -e "${YELLOW}[WARN] LD_LIBRARY_PATH 缺少 CUDA 库路径${NC}"
        echo "export LD_LIBRARY_PATH=/usr/local/cuda/lib64:\$LD_LIBRARY_PATH" >> ~/.bashrc
        echo -e "${GREEN}[OK] 已添加 CUDA 库路径到 LD_LIBRARY_PATH${NC}"
    fi
    
    # 检查 PATH
    if echo $PATH | grep -q "/usr/local/cuda/bin"; then
        echo -e "${GREEN}[OK] PATH 包含 CUDA 二进制路径${NC}"
    else
        echo -e "${YELLOW}[WARN] PATH 缺少 CUDA 二进制路径${NC}"
        echo "export PATH=/usr/local/cuda/bin:\$PATH" >> ~/.bashrc
        echo -e "${GREEN}[OK] 已添加 CUDA 二进制路径到 PATH${NC}"
    fi
}

# 主执行
main() {
    echo -e "${BLUE}[INFO] 开始 CUDA 兼容性检查...${NC}"
    
    # 检查是否需要 root 权限
    if [ "$EUID" -ne 0 ]; then
        echo -e "${YELLOW}[WARN] 需要 root 权限安装系统包${NC}"
        echo "请使用 sudo 运行此脚本或在容器内以 root 用户运行"
        echo ""
    fi
    
    # 检查 PyTorch
    check_pytorch
    pytorch_status=$?
    
    # 检查 TensorFlow
    check_tensorflow
    tensorflow_status=$?
    
    # 根据检查结果提供修复选项
    if [ $pytorch_status -eq 1 ] || [ $pytorch_status -eq 2 ]; then
        fix_pytorch
    fi
    
    if [ $tensorflow_status -eq 1 ] || [ $tensorflow_status -eq 2 ]; then
        fix_tensorflow
    fi
    
    # 安装 CUDA 工具包（如果需要）
    if [ "$EUID" -eq 0 ]; then
        install_cuda_toolkit
    else
        echo -e "${YELLOW}[WARN] 跳过 CUDA 工具包安装（需要 root 权限）${NC}"
    fi
    
    # 检查环境变量
    check_env_vars
    
    # 创建测试脚本
    echo ""
    echo -e "${BLUE}[INFO] 创建 CUDA 测试脚本...${NC}"
    
    cat > /tmp/test_cuda_fix.py << 'TESTEOF'
import torch
import sys

print("=" * 60)
print("CUDA 兼容性测试")
print("=" * 60)

# PyTorch 测试
print("\nPyTorch 测试:")
print(f"版本: {torch.__version__}")
print(f"CUDA 可用: {torch.cuda.is_available()}")

if torch.cuda.is_available():
    print(f"CUDA 版本: {torch.version.cuda}")
    print(f"cuDNN 版本: {torch.backends.cudnn.version()}")
    print(f"设备数量: {torch.cuda.device_count()}")
    
    for i in range(torch.cuda.device_count()):
        print(f"\n设备 {i}:")
        print(f"  名称: {torch.cuda.get_device_name(i)}")
        props = torch.cuda.get_device_properties(i)
        print(f"  显存: {props.total_memory / 1024**3:.2f} GB")
        print(f"  多处理器: {props.multi_processor_count}")
        print(f"  时钟频率: {props.clock_rate} MHz")
    
    # 简单计算测试
    try:
        a = torch.randn(1000, 1000).cuda()
        b = torch.randn(1000, 1000).cuda()
        c = torch.matmul(a, b)
        print(f"\n计算测试: 成功 (结果形状: {c.shape})")
    except Exception as e:
        print(f"\n计算测试: 失败 - {e}")
else:
    print("CUDA 不可用，请检查安装")

# TensorFlow 测试
print("\n" + "=" * 60)
print("TensorFlow 测试:")
try:
    import tensorflow as tf
    print(f"版本: {tf.__version__}")
    gpus = tf.config.list_physical_devices('GPU')
    print(f"GPU 设备数: {len(gpus)}")
    
    if gpus:
        for gpu in gpus:
            print(f"设备: {gpu.name}")
            details = tf.config.experimental.get_device_details(gpu)
            if details:
                print(f"  计算能力: {details.get('compute_capability', 'N/A')}")
except ImportError:
    print("TensorFlow 未安装")
except Exception as e:
    print(f"TensorFlow 测试失败: {e}")

print("\n" + "=" * 60)
print("测试完成")
print("=" * 60)
TESTEOF
    
    echo -e "${GREEN}[OK] 测试脚本已创建: /tmp/test_cuda_fix.py${NC}"
    
    echo ""
    echo -e "${BLUE}==========================================${NC}"
    echo -e "${GREEN}✅ 修复完成！${NC}"
    echo -e "${BLUE}==========================================${NC}"
    echo ""
    echo -e "${GREEN}下一步操作:${NC}"
    echo "  1. 重新加载配置: ${BLUE}source ~/.bashrc${NC}"
    echo "  2. 运行 CUDA 测试: ${BLUE}python /tmp/test_cuda_fix.py${NC}"
    echo "  3. 验证修复结果"
    echo ""
    echo -e "${YELLOW}注意:${NC}"
    echo "  - 如果修复后仍有问题，可能需要重新创建容器"
    echo "  - 确保宿主机的 NVIDIA 驱动版本与容器 CUDA 版本兼容"
    echo "  - 某些深度学习框架可能需要特定版本的 CUDA/cuDNN"
    echo ""
}

# 执行主函数
main