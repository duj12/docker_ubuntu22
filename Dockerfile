# Dockerfile - 修复版
# FROM nvidia/cuda:12.8.1-cudnn-devel-ubuntu22.04
FROM harbor.xmov.ai/xmov/cuda:12.8.1-cudnn-devel-ubuntu22.04


# 设置环境变量避免交互式安装
ENV DEBIAN_FRONTEND=noninteractive

# 安装基础工具
RUN apt-get update && apt-get install -y \
    wget \
    curl \
    git \
    vim \
    nfs-common \
    cifs-utils \
    build-essential \
    libgl1-mesa-glx \
    libglib2.0-0 \
    libssl-dev \
    libffi-dev \
    libxml2-dev \
    libxslt1-dev \
    zlib1g-dev \
    sudo \
    ffmpeg \
    libsm6 \
    libxext6 \
    htop \
    tmux \
    tree \
    software-properties-common \
    apt-transport-https \
    ca-certificates \
    gnupg \
    lsb-release \
    && rm -rf /var/lib/apt/lists/*

# 创建入口脚本 - 修复用户创建问题
RUN echo '#!/bin/bash\n\
set -e\n\
\n\
# 获取用户信息\n\
USER_NAME="${DOCKER_USER:-$USER}"\n\
USER_UID="${DOCKER_UID:-$(id -u)}"\n\
USER_GID="${DOCKER_GID:-$(id -g)}"\n\
USER_HOME="/home/${USER_NAME}"\n\
\n\
echo "=== Docker Entrypoint === "\n\
echo "User: $USER_NAME"\n\
echo "UID: $USER_UID"\n\
echo "GID: $USER_GID"\n\
echo "Home: $USER_HOME"\n\
\n\
# 创建用户组（如果不存在）\n\
if ! getent group $USER_GID >/dev/null; then\n\
    echo "Creating group $USER_GID..."\n\
    groupadd -g $USER_GID $USER_NAME 2>/dev/null || \\\n\
    groupadd -g $USER_GID docker_user_$USER_GID 2>/dev/null || \\\n\
    echo "Group creation failed, but continuing..."\n\
fi\n\
\n\
# 创建用户（如果不存在）\n\
if ! id -u $USER_NAME >/dev/null 2>&1; then\n\
    echo "Creating user $USER_NAME..."\n\
    useradd -m -u $USER_UID -g $USER_GID -s /bin/bash $USER_NAME 2>/dev/null || \\\n\
    useradd -m -u $USER_UID -g $USER_GID -s /bin/bash -o $USER_NAME 2>/dev/null || \\\n\
    echo "User creation failed, but continuing..."\n\
fi\n\
\n\
# 确保家目录存在并设置权限\n\
if [ ! -d "$USER_HOME" ]; then\n\
    mkdir -p $USER_HOME\n\
fi\n\
chown -R $USER_UID:$USER_GID $USER_HOME 2>/dev/null || true\n\
\n\
# 配置 sudo 权限\n\
if command -v sudo >/dev/null 2>&1; then\n\
    echo "$USER_NAME ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/$USER_NAME\n\
    chmod 0440 /etc/sudoers.d/$USER_NAME\n\
fi\n\
\n\
# 切换到用户\n\
echo "Switching to user $USER_NAME..."\n\
export HOME=$USER_HOME\n\
export USER=$USER_NAME\n\
cd $USER_HOME\n\
\n\
# 执行命令\n\
exec gosu $USER_NAME "$@"' > /entrypoint.sh && \
    chmod +x /entrypoint.sh

# 安装 gosu（更好的 su 替代品）
RUN wget -O /usr/local/bin/gosu "https://github.com/tianon/gosu/releases/download/1.16/gosu-amd64" && \
    chmod +x /usr/local/bin/gosu

# 设置 NVIDIA 容器工具包环境变量
ENV NVIDIA_VISIBLE_DEVICES all
ENV NVIDIA_DRIVER_CAPABILITIES all

# 设置默认工作目录
WORKDIR /workspace

# 设置入口点
ENTRYPOINT ["/entrypoint.sh"]
CMD ["/bin/bash"]